import express, { Request, Response } from 'express';
import multer from 'multer';
import { execFile, type ChildProcess } from 'node:child_process';
import { promisify } from 'node:util';
import fs from 'node:fs';
import fsp from 'node:fs/promises';
import path from 'node:path';
import os from 'node:os';
import crypto from 'node:crypto';
import { createServer as createViteServer } from 'vite';
import {
  PRESETS,
  VC_VERSION,
  parseTimeToSeconds,
  type CodecId,
  type ContainerId,
  type SpeedId,
} from './src/shared/presets.js';
import { runFfmpegWithProgress, type FfmpegProgressUpdate } from './server/ffmpegRunner.js';
import { packW6wVault, inspectOrExtractW6w } from './server/w6w.js';
import { loadVcManifestFromDisk, parseVcScriptText, type VcManifest } from './server/vcParser.js';

const execFileAsync = promisify(execFile);

const PORT = 3000;
const HOST = '0.0.0.0';
const TMP_ROOT = path.join(os.tmpdir(), 'vidcompress-web');
const MAX_UPLOAD_BYTES = 250 * 1024 * 1024;
const JOB_TTL_MS = 45 * 60 * 1000;
const SERVER_CORES = Math.max(1, os.cpus().length || 2);

const ALLOWED_CODECS = new Set<CodecId>(['x265', 'x264', 'vp9', 'av1', 'hw265', 'hw264']);
const ALLOWED_CONTAINERS = new Set<ContainerId>(['mp4', 'mkv', 'webm', 'mov', 'avi', 'ts']);
const ALLOWED_SPEEDS = new Set<SpeedId>([
  'ultrafast',
  'superfast',
  'veryfast',
  'faster',
  'fast',
  'medium',
  'slow',
  'slower',
  'veryslow',
]);

fs.mkdirSync(TMP_ROOT, { recursive: true });

interface JobState {
  id: string;
  dir: string;
  status: 'queued' | 'running' | 'done' | 'error' | 'cancelled';
  progress: FfmpegProgressUpdate;
  stage?: string;
  result?: unknown;
  error?: string;
  files: Map<string, { path: string; downloadName: string; mime: string }>;
  listeners: Set<Response>;
  children: Set<ChildProcess>;
  cancelled: boolean;
  createdAt: number;
}

const jobs = new Map<string, JobState>();

function safeName(name: string, fallback: string): string {
  const base = path.basename(name || fallback).replace(/[^A-Za-z0-9._\u0600-\u06FF-]/g, '_');
  return base.slice(0, 120) || fallback;
}

function createJob(): JobState {
  const id = crypto.randomBytes(12).toString('hex');
  const dir = path.join(TMP_ROOT, id);
  fs.mkdirSync(dir, { recursive: true });
  const job: JobState = {
    id,
    dir,
    status: 'queued',
    progress: {
      percent: 0,
      outTimeSec: 0,
      totalDurationSec: 0,
      speed: '-',
      fps: 0,
      outBytes: 0,
      etaSec: null,
    },
    files: new Map(),
    listeners: new Set(),
    children: new Set(),
    cancelled: false,
    createdAt: Date.now(),
  };
  jobs.set(id, job);
  return job;
}

function emitJob(job: JobState) {
  const payload = JSON.stringify({
    id: job.id,
    status: job.status,
    stage: job.stage ?? '',
    progress: job.progress,
    result: job.status === 'done' ? job.result : undefined,
    error: job.status === 'error' ? job.error : undefined,
  });
  for (const res of job.listeners) {
    try {
      res.write(`data: ${payload}\n\n`);
      if (job.status === 'done' || job.status === 'error' || job.status === 'cancelled') {
        res.end();
      }
    } catch {
      job.listeners.delete(res);
    }
  }
  if (job.status === 'done' || job.status === 'error' || job.status === 'cancelled') {
    job.listeners.clear();
  }
}

function registerJobFile(job: JobState, key: string, filePath: string, downloadName: string): string {
  const ext = path.extname(downloadName) || path.extname(filePath);
  job.files.set(key, {
    path: filePath,
    downloadName: safeName(downloadName, `output${ext}`),
    mime: mimeForExt(ext),
  });
  return `/api/jobs/${job.id}/files/${encodeURIComponent(key)}`;
}

async function cleanupExpiredJobs() {
  const now = Date.now();
  for (const [id, job] of jobs.entries()) {
    if (now - job.createdAt > JOB_TTL_MS && job.status !== 'running') {
      jobs.delete(id);
      await fsp.rm(job.dir, { recursive: true, force: true }).catch(() => undefined);
    }
  }
}

setInterval(() => {
  void cleanupExpiredJobs();
}, 5 * 60 * 1000).unref();

function safeMediaExt(originalName: string, mimeType = ''): string {
  const raw = path.extname(originalName || '').replace(/[^A-Za-z0-9.]/g, '').toLowerCase();
  if (/^\.(mp4|m4v|mov|mkv|webm|avi|wmv|flv|ts|m2ts|3gp|mpg|mpeg|ogv|mp3|m4a|aac|wav|flac|ogg|opus|srt|ass|ssa|vtt|sub|w6w|sh|txt|jpg|jpeg|png|webp|gif)$/.test(raw)) {
    return raw;
  }
  const base = path.basename(originalName || '').toLowerCase();
  if (/^(mp4|mov|mkv|webm|avi|m4v|3gp|mp3|m4a|wav)\./.test(base)) {
    return `.${base.split('.')[0]}`;
  }
  if (mimeType.includes('mp4')) return '.mp4';
  if (mimeType.includes('webm')) return '.webm';
  if (mimeType.includes('matroska')) return '.mkv';
  if (mimeType.includes('quicktime')) return '.mov';
  if (mimeType.includes('mpeg')) return '.mp3';
  return raw && raw.length <= 6 ? raw : '.mp4';
}

const storage = multer.diskStorage({
  destination: (_req, _file, cb) => {
    const dir = path.join(TMP_ROOT, 'uploads');
    fs.mkdirSync(dir, { recursive: true });
    cb(null, dir);
  },
  filename: (_req, file, cb) => {
    const ext = safeMediaExt(file.originalname || '', file.mimetype || '');
    cb(null, `${crypto.randomBytes(12).toString('hex')}${ext}`);
  },
});

const upload = multer({
  storage,
  limits: { fileSize: MAX_UPLOAD_BYTES },
});

function removeQuiet(filePath?: string) {
  if (!filePath) return;
  void fsp.rm(filePath, { force: true }).catch(() => undefined);
}

function clampInt(val: unknown, min: number, max: number, fallback: number): number {
  const n = Number(val);
  if (!Number.isFinite(n)) return fallback;
  return Math.max(min, Math.min(max, Math.round(n)));
}

function clampNum(val: unknown, min: number, max: number, fallback: number): number {
  const n = Number(val);
  if (!Number.isFinite(n)) return fallback;
  return Math.max(min, Math.min(max, n));
}

function vp9CpuUsed(speed: SpeedId): string {
  switch (speed) {
    case 'veryslow':
      return '0';
    case 'slower':
    case 'slow':
      return '1';
    case 'medium':
      return '2';
    case 'fast':
      return '3';
    case 'faster':
    case 'veryfast':
      return '4';
    default:
      return '5';
  }
}

function mimeForExt(ext: string): string {
  const e = ext.toLowerCase().replace(/^\./, '');
  const map: Record<string, string> = {
    mp4: 'video/mp4',
    m4v: 'video/mp4',
    mkv: 'video/x-matroska',
    webm: 'video/webm',
    mov: 'video/quicktime',
    avi: 'video/x-msvideo',
    ts: 'video/mp2t',
    gif: 'image/gif',
    jpg: 'image/jpeg',
    jpeg: 'image/jpeg',
    png: 'image/png',
    webp: 'image/webp',
    mp3: 'audio/mpeg',
    m4a: 'audio/mp4',
    aac: 'audio/mp4',
    opus: 'audio/ogg',
    srt: 'text/plain; charset=utf-8',
    ass: 'text/plain; charset=utf-8',
    vtt: 'text/vtt; charset=utf-8',
    w6w: 'application/octet-stream',
  };
  return map[e] ?? 'application/octet-stream';
}

function parseFrac(frac?: string): number {
  if (!frac || !frac.includes('/')) return Number(frac) || 0;
  const [n, d] = frac.split('/').map(Number);
  return d ? n / d : 0;
}

async function detectFaststart(filePath: string): Promise<boolean | null> {
  const ext = path.extname(filePath).toLowerCase();
  if (!['.mp4', '.m4v', '.mov'].includes(ext)) return null;
  try {
    const fd = await fsp.open(filePath, 'r');
    try {
      const stat = await fd.stat();
      const readLen = Math.min(stat.size, 256 * 1024);
      const buf = Buffer.alloc(readLen);
      await fd.read(buf, 0, readLen, 0);
      const moovIdx = buf.indexOf(Buffer.from('moov'));
      const mdatIdx = buf.indexOf(Buffer.from('mdat'));
      if (moovIdx === -1) return false;
      if (mdatIdx === -1) return true;
      return moovIdx < mdatIdx;
    } finally {
      await fd.close();
    }
  } catch {
    return null;
  }
}

interface ProbeSummary {
  formatName: string;
  duration: number;
  sizeBytes: number;
  bitrate: number;
  hasFaststart: boolean | null;
  video: {
    codec: string;
    profile: string;
    pixFmt: string;
    width: number;
    height: number;
    rFrameRate: string;
    avgFrameRate: string;
    fps: number;
    isVfr: boolean;
    fieldOrder: string;
    colorTransfer: string;
    duration: number | null;
  } | null;
  audioStreams: Array<{
    index: number;
    codec: string;
    sampleRate: number;
    channels: number;
    bitrate: number;
    duration: number | null;
    language: string;
  }>;
  subtitleStreams: Array<{
    index: number;
    subIndex: number;
    codec: string;
    language: string;
    title: string;
  }>;
  problems: Array<{ severity: 'error' | 'warn' | 'info'; code: string; message: string }>;
}

async function probeMedia(filePath: string): Promise<ProbeSummary> {
  const { stdout } = await execFileAsync(
    'ffprobe',
    ['-v', 'quiet', '-print_format', 'json', '-show_format', '-show_streams', filePath],
    { maxBuffer: 10 * 1024 * 1024, timeout: 30_000 }
  );
  const raw = JSON.parse(stdout) as {
    format?: { format_name?: string; duration?: string; size?: string; bit_rate?: string };
    streams?: Array<Record<string, any>>;
  };

  const streams = raw.streams ?? [];
  const vStream = streams.find((s) => s.codec_type === 'video' && s.disposition?.attached_pic !== 1);
  const aStreams = streams.filter((s) => s.codec_type === 'audio');
  const sStreams = streams.filter((s) => s.codec_type === 'subtitle');

  const duration = Number(raw.format?.duration ?? 0) || 0;
  const sizeBytes = Number(raw.format?.size ?? 0) || (await fsp.stat(filePath)).size;
  const bitrate = Number(raw.format?.bit_rate ?? 0) || 0;
  const hasFaststart = await detectFaststart(filePath);

  const video = vStream
    ? (() => {
        const rFps = parseFrac(vStream.r_frame_rate);
        const avgFps = parseFrac(vStream.avg_frame_rate);
        const isVfr = rFps > 0 && avgFps > 0 && Math.abs(rFps - avgFps) > 0.5;
        return {
          codec: String(vStream.codec_name ?? 'unknown'),
          profile: String(vStream.profile ?? ''),
          pixFmt: String(vStream.pix_fmt ?? ''),
          width: Number(vStream.width ?? 0),
          height: Number(vStream.height ?? 0),
          rFrameRate: String(vStream.r_frame_rate ?? ''),
          avgFrameRate: String(vStream.avg_frame_rate ?? ''),
          fps: Number((avgFps || rFps).toFixed(3)),
          isVfr,
          fieldOrder: String(vStream.field_order ?? 'progressive'),
          colorTransfer: String(vStream.color_transfer ?? ''),
          duration: vStream.duration ? Number(vStream.duration) : null,
        };
      })()
    : null;

  const audioStreams = aStreams.map((a) => ({
    index: Number(a.index ?? 0),
    codec: String(a.codec_name ?? 'unknown'),
    sampleRate: Number(a.sample_rate ?? 0),
    channels: Number(a.channels ?? 0),
    bitrate: Number(a.bit_rate ?? 0),
    duration: a.duration ? Number(a.duration) : null,
    language: String(a.tags?.language ?? 'und'),
  }));

  const subtitleStreams = sStreams.map((s, subIdx) => ({
    index: Number(s.index ?? 0),
    subIndex: subIdx,
    codec: String(s.codec_name ?? 'unknown'),
    language: String(s.tags?.language ?? 'und'),
    title: String(s.tags?.title ?? ''),
  }));

  const problems: ProbeSummary['problems'] = [];
  if (video) {
    if (video.isVfr) {
      problems.push({
        severity: 'error',
        code: 'VFR',
        message: `Variable frame rate detected (r=${video.rFrameRate}, avg=${video.avgFrameRate}).`,
      });
    }
    if (video.codec !== 'h264') {
      problems.push({
        severity: 'warn',
        code: 'CODEC_TV',
        message: `Video codec is "${video.codec}". Older TVs and USB players prefer H.264.`,
      });
    }
    if (video.pixFmt && video.pixFmt !== 'yuv420p') {
      problems.push({
        severity: 'warn',
        code: 'PIX_FMT',
        message: `Pixel format is "${video.pixFmt}" (yuv420p is safest for hardware players).`,
      });
    }
    if (video.fieldOrder && !['progressive', 'unknown', ''].includes(video.fieldOrder)) {
      problems.push({
        severity: 'info',
        code: 'INTERLACED',
        message: `Interlaced scan detected (${video.fieldOrder}).`,
      });
    }
    if (['smpte2084', 'arib-std-b67'].includes(video.colorTransfer)) {
      problems.push({
        severity: 'warn',
        code: 'HDR',
        message: `HDR transfer curve detected (${video.colorTransfer}).`,
      });
    }
  }

  for (const a of audioStreams) {
    if (a.codec !== 'aac') {
      problems.push({
        severity: 'warn',
        code: 'AUDIO_CODEC',
        message: `Audio #${a.index} uses "${a.codec}" (AAC 48 kHz recommended for TVs).`,
      });
    }
    if (a.sampleRate > 0 && a.sampleRate !== 48000) {
      problems.push({
        severity: 'warn',
        code: 'SAMPLE_RATE',
        message: `Audio #${a.index} sample rate is ${a.sampleRate} Hz (48000 Hz recommended).`,
      });
    }
    if (a.duration && video?.duration && Math.abs(a.duration - video.duration) > 0.35) {
      problems.push({
        severity: 'error',
        code: 'AV_LENGTH',
        message: `A/V length mismatch: video ${video.duration.toFixed(2)}s vs audio ${a.duration.toFixed(2)}s.`,
      });
    }
  }

  if (hasFaststart === false) {
    problems.push({
      severity: 'warn',
      code: 'NO_FASTSTART',
      message: 'MP4 moov atom is not at the start of the file.',
    });
  }

  if (problems.length === 0) {
    problems.push({
      severity: 'info',
      code: 'HEALTHY',
      message: 'No common sync or TV-compatibility issues found.',
    });
  }

  return {
    formatName: String(raw.format?.format_name ?? 'unknown'),
    duration,
    sizeBytes,
    bitrate,
    hasFaststart,
    video,
    audioStreams,
    subtitleStreams,
    problems,
  };
}

let cachedDoctor: {
  version: string;
  cores: number;
  ffmpegVersion: string | null;
  ffprobeVersion: string | null;
  opensslVersion: string | null;
  encoders: Record<string, boolean>;
  filters: Record<string, boolean>;
  platform: string;
  changelog: string;
} | null = null;

async function getDoctorInfo() {
  if (cachedDoctor) return cachedDoctor;

  let ffmpegVersion: string | null = null;
  let ffprobeVersion: string | null = null;
  let opensslVersion: string | null = null;
  const encoders: Record<string, boolean> = {
    libx264: false,
    libx265: false,
    'libvpx-vp9': false,
    libsvtav1: false,
    hevc_mediacodec: false,
    h264_mediacodec: false,
    aac: false,
    libopus: false,
    libmp3lame: false,
  };
  const filters: Record<string, boolean> = {
    subtitles: false,
    delogo: false,
    vidstabdetect: false,
    vidstabtransform: false,
    deshake: false,
    perspective: false,
    cas: false,
    deband: false,
    hqdn3d: false,
    unsharp: false,
    eq: false,
    gradfun: false,
    minterpolate: false,
    ssim: false,
    yadif: false,
    cropdetect: false,
  };

  try {
    const { stdout } = await execFileAsync('ffmpeg', ['-version'], { timeout: 5000 });
    ffmpegVersion = stdout.split('\n')[0]?.trim() ?? null;
  } catch {
    ffmpegVersion = null;
  }
  try {
    const { stdout } = await execFileAsync('ffprobe', ['-version'], { timeout: 5000 });
    ffprobeVersion = stdout.split('\n')[0]?.trim() ?? null;
  } catch {
    ffprobeVersion = null;
  }
  try {
    const { stdout } = await execFileAsync('openssl', ['version'], { timeout: 5000 });
    opensslVersion = stdout.split('\n')[0]?.trim() ?? null;
  } catch {
    opensslVersion = null;
  }

  if (ffmpegVersion) {
    try {
      const { stdout } = await execFileAsync('ffmpeg', ['-hide_banner', '-encoders'], {
        maxBuffer: 4 * 1024 * 1024,
        timeout: 5000,
      });
      for (const name of Object.keys(encoders)) {
        encoders[name] = new RegExp(`\\s${name.replace(/[-/]/g, '\\$&')}\\s`).test(stdout);
      }
    } catch {
      // defaults
    }
    try {
      const { stdout } = await execFileAsync('ffmpeg', ['-hide_banner', '-filters'], {
        maxBuffer: 4 * 1024 * 1024,
        timeout: 5000,
      });
      for (const name of Object.keys(filters)) {
        filters[name] = new RegExp(`\\s${name}\\s`).test(stdout);
      }
    } catch {
      // defaults
    }
  }

  let changelog = '';
  try {
    changelog = await fsp.readFile(path.resolve('CHANGELOG.md'), 'utf-8');
  } catch {
    changelog = '';
  }

  cachedDoctor = {
    version: VC_VERSION,
    cores: SERVER_CORES,
    ffmpegVersion,
    ffprobeVersion,
    opensslVersion,
    encoders,
    filters,
    platform: `${os.platform()} ${os.arch()} · Node ${process.version}`,
    changelog,
  };
  return cachedDoctor;
}

async function detectCropFilter(inputPath: string, duration: number): Promise<string | null> {
  const seekAt = duration > 6 ? Math.min(duration * 0.25, 30) : 0;
  try {
    const { stderr } = await execFileAsync(
      'ffmpeg',
      ['-hide_banner', '-ss', seekAt.toFixed(2), '-i', inputPath, '-t', '3', '-vf', 'cropdetect=24:16:0', '-f', 'null', '-'],
      { maxBuffer: 4 * 1024 * 1024, timeout: 25_000 }
    );
    const matches = [...stderr.matchAll(/crop=(\d+:\d+:\d+:\d+)/g)];
    if (!matches.length) return null;
    const last = matches[matches.length - 1][1];
    const [cw, ch] = last.split(':').map(Number);
    if (cw > 64 && ch > 64) return `crop=${last}`;
    return null;
  } catch {
    return null;
  }
}

async function buildCompressArgs(opts: {
  inputPath: string;
  outputPath: string;
  inputProbe: ProbeSummary;
  codec: CodecId;
  crf: number;
  speed: SpeedId;
  height: number;
  fps: number;
  audioMode: string;
  audioBitrate: number;
  targetMb: number;
  format: ContainerId;
  deint: boolean;
  autocrop: boolean;
  lanczos: boolean;
  stripMeta: boolean;
  startSec: number | null;
  endSec: number | null;
  threadsPerJob: number;
  hasYadif: boolean;
}): Promise<{ args: string[]; clipDur: number }> {
  const args: string[] = ['-y', '-hide_banner'];
  if (opts.startSec !== null) args.push('-ss', String(opts.startSec));
  args.push('-i', opts.inputPath);
  if (opts.endSec !== null) {
    const len = opts.startSec !== null ? opts.endSec - opts.startSec : opts.endSec;
    args.push('-t', len.toFixed(3));
  }

  const vf: string[] = [];
  if (
    opts.deint &&
    opts.inputProbe.video &&
    !['progressive', 'unknown', ''].includes(opts.inputProbe.video.fieldOrder) &&
    opts.hasYadif
  ) {
    vf.push('yadif=0:-1:0');
  }
  if (opts.autocrop) {
    const crop = await detectCropFilter(opts.inputPath, opts.inputProbe.duration);
    if (crop) vf.push(crop);
  }
  if (opts.fps > 0) vf.push(`fps=${opts.fps}`);
  if (opts.height > 0) {
    const flags = opts.lanczos ? ':flags=lanczos' : '';
    vf.push(
      `scale='if(gt(iw,ih),-2,min(${opts.height},iw))':'if(gt(iw,ih),min(${opts.height},ih),-2)'${flags}`
    );
  }
  if (vf.length > 0) args.push('-vf', vf.join(','));

  const clipDur = Math.max(
    0.5,
    opts.endSec !== null
      ? opts.endSec - (opts.startSec ?? 0)
      : opts.inputProbe.duration - (opts.startSec ?? 0) || opts.inputProbe.duration || 10
  );

  if (opts.threadsPerJob > 0) {
    args.push('-threads', String(opts.threadsPerJob));
  }

  if (opts.codec === 'x265') {
    args.push('-c:v', 'libx265', '-preset', opts.speed, '-pix_fmt', 'yuv420p', '-tag:v', 'hvc1');
    if (opts.targetMb > 0) {
      const totalKbps = Math.floor((opts.targetMb * 8192) / clipDur);
      const audKbps = opts.audioMode === 'none' ? 0 : opts.audioBitrate;
      const vKbps = Math.max(120, totalKbps - audKbps);
      args.push('-b:v', `${vKbps}k`, '-maxrate', `${Math.round(vKbps * 1.4)}k`, '-bufsize', `${vKbps * 2}k`);
    } else {
      args.push('-crf', String(opts.crf));
    }
    const pool = opts.threadsPerJob > 0 ? `:pools=${opts.threadsPerJob}` : '';
    args.push('-x265-params', `log-level=error${pool}`);
  } else if (opts.codec === 'x264') {
    args.push('-c:v', 'libx264', '-preset', opts.speed, '-pix_fmt', 'yuv420p');
    if (opts.targetMb > 0) {
      const totalKbps = Math.floor((opts.targetMb * 8192) / clipDur);
      const audKbps = opts.audioMode === 'none' ? 0 : opts.audioBitrate;
      const vKbps = Math.max(120, totalKbps - audKbps);
      args.push('-b:v', `${vKbps}k`, '-maxrate', `${Math.round(vKbps * 1.4)}k`, '-bufsize', `${vKbps * 2}k`);
    } else {
      args.push('-crf', String(opts.crf));
    }
  } else if (opts.codec === 'vp9') {
    args.push(
      '-c:v',
      'libvpx-vp9',
      '-crf',
      String(opts.crf),
      '-b:v',
      '0',
      '-cpu-used',
      vp9CpuUsed(opts.speed),
      '-row-mt',
      '1',
      '-pix_fmt',
      'yuv420p'
    );
  }

  if (opts.audioMode === 'none') args.push('-an');
  else if (opts.audioMode === 'copy' && opts.format !== 'webm') args.push('-c:a', 'copy');
  else if (opts.format === 'webm') args.push('-c:a', 'libopus', '-b:a', `${opts.audioBitrate}k`);
  else if (opts.format === 'avi') args.push('-c:a', 'libmp3lame', '-b:a', `${opts.audioBitrate}k`);
  else args.push('-c:a', 'aac', '-b:a', `${opts.audioBitrate}k`);

  if (opts.stripMeta) args.push('-map_metadata', '-1');
  if (opts.format === 'mp4' || opts.format === 'mov') args.push('-movflags', '+faststart');
  args.push(opts.outputPath);

  return { args, clipDur };
}

function attachSse(app: express.Express) {
  app.get('/api/jobs/:jobId/events', (req: Request, res: Response) => {
    const job = jobs.get(String(req.params.jobId));
    if (!job) {
      res.status(404).end();
      return;
    }
    res.setHeader('Content-Type', 'text/event-stream');
    res.setHeader('Cache-Control', 'no-cache');
    res.setHeader('Connection', 'keep-alive');
    res.flushHeaders?.();

    const payload = JSON.stringify({
      id: job.id,
      status: job.status,
      stage: job.stage ?? '',
      progress: job.progress,
      result: job.status === 'done' ? job.result : undefined,
      error: job.status === 'error' ? job.error : undefined,
    });
    res.write(`data: ${payload}\n\n`);

    if (job.status === 'done' || job.status === 'error' || job.status === 'cancelled') {
      res.end();
      return;
    }

    job.listeners.add(res);
    req.on('close', () => {
      job.listeners.delete(res);
    });
  });

  app.post('/api/jobs/:jobId/cancel', (req: Request, res: Response) => {
    const job = jobs.get(String(req.params.jobId));
    if (!job) {
      res.status(404).json({ error: 'Job not found.' });
      return;
    }
    job.cancelled = true;
    job.status = 'cancelled';
    for (const child of job.children) {
      child.kill('SIGTERM');
    }
    emitJob(job);
    res.json({ ok: true });
  });

  app.get('/api/jobs/:jobId/files/:fileKey', (req: Request, res: Response) => {
    const job = jobs.get(String(req.params.jobId));
    if (!job) {
      res.status(404).json({ error: 'Job expired or not found.' });
      return;
    }
    const entry = job.files.get(String(req.params.fileKey));
    if (!entry) {
      res.status(404).json({ error: 'File not found.' });
      return;
    }
    const resolved = path.resolve(entry.path);
    if (!resolved.startsWith(path.resolve(job.dir) + path.sep) || !fs.existsSync(resolved)) {
      res.status(404).json({ error: 'File unavailable.' });
      return;
    }
    res.setHeader('Content-Type', entry.mime);
    if (req.query.download === '1') {
      res.setHeader('Content-Disposition', `attachment; filename="${entry.downloadName}"`);
    }
    res.sendFile(resolved);
  });
}

async function analyzeEnhancement(inputPath: string, probe: ProbeSummary) {
  const dur = Math.max(0.5, probe.duration || 1);
  const seekAt = dur > 4 ? dur * 0.35 : 0;
  let yAvg = 128;
  let satAvg = 32;
  let yLow = 10;
  let yHigh = 240;

  try {
    const { stderr } = await execFileAsync(
      'ffmpeg',
      [
        '-hide_banner',
        '-ss',
        seekAt.toFixed(2),
        '-i',
        inputPath,
        '-frames:v',
        '3',
        '-vf',
        'signalstats,metadata=print:file=-',
        '-f',
        'null',
        '-',
      ],
      { maxBuffer: 4 * 1024 * 1024, timeout: 25_000 }
    );
    const grab = (k: string) => {
      const m = stderr.match(new RegExp(`lavfi\\.signalstats\\.${k}=([0-9.]+)`));
      return m ? Number(m[1]) : null;
    };
    yAvg = grab('YAVG') ?? yAvg;
    satAvg = grab('SATAVG') ?? satAvg;
    yLow = grab('YLOW') ?? yLow;
    yHigh = grab('YHIGH') ?? yHigh;
  } catch {
    // fallback defaults
  }

  const w = probe.video?.width ?? 1280;
  const h = probe.video?.height ?? 720;
  const bitrate = probe.bitrate || 0;
  const bpp = w * h * (probe.video?.fps || 25) > 0 ? bitrate / (w * h * (probe.video?.fps || 25)) : 0.1;

  const isDark = yAvg < 95;
  const isFlatContrast = yHigh - yLow < 150;
  const isLowColor = satAvg < 18;
  const isLowBitrate = bpp > 0 && bpp < 0.065;
  const isSmall = Math.min(w, h) <= 540;

  const recommended = {
    scale: isSmall ? '2x' : 'none',
    deband: isLowBitrate,
    denoise: isLowBitrate ? 2 : 1,
    sharpen: isSmall || isLowBitrate ? 0.45 : 0.25,
    colorBoost: isDark || isFlatContrast || isLowColor,
  };

  return {
    brightness: Number(yAvg.toFixed(1)),
    contrastSpan: Number((yHigh - yLow).toFixed(1)),
    saturation: Number(satAvg.toFixed(1)),
    bitsPerPixel: Number(bpp.toFixed(3)),
    isSmall,
    isLowBitrate,
    isDark,
    isFlatContrast,
    isLowColor,
    recommended,
  };
}

async function startServer() {
  const app = express();
  app.use(express.json({ limit: '2mb' }));
  attachSse(app);

  let cachedManifest: VcManifest | null = await loadVcManifestFromDisk();

  app.get('/api/doctor', async (_req: Request, res: Response) => {
    try {
      const doctor = await getDoctorInfo();
      const presets = cachedManifest?.presets.length ? cachedManifest.presets : PRESETS;
      res.json({
        ...doctor,
        version: cachedManifest?.version ?? doctor.version,
        presets,
      });
    } catch (err) {
      res.status(500).json({ error: (err as Error).message });
    }
  });

  app.get('/api/vc-manifest', async (_req: Request, res: Response) => {
    if (!cachedManifest) cachedManifest = await loadVcManifestFromDisk();
    if (!cachedManifest) {
      res.status(404).json({ error: 'vc.sh manifest not available.' });
      return;
    }
    res.json(cachedManifest);
  });

  app.post('/api/vc-manifest/upload', upload.single('script'), async (req: Request, res: Response) => {
    const file = req.file;
    if (!file) {
      res.status(400).json({ error: 'Please upload a vc.sh file.' });
      return;
    }
    try {
      const text = await fsp.readFile(file.path, 'utf8');
      if (!text.includes('VidCompress') || !/^VERSION=/m.test(text)) {
        throw new Error('Uploaded file does not look like a valid VidCompress (vc.sh) script.');
      }
      const parsed = await parseVcScriptText(text, safeName(file.originalname, 'vc.sh'));
      // Persist uploaded vc.sh for future reloads in this runtime
      await fsp.writeFile(path.resolve('vc.sh'), text, 'utf8');
      cachedManifest = parsed;
      cachedDoctor = null;
      res.json(parsed);
    } catch (err) {
      res.status(400).json({ error: (err as Error).message });
    } finally {
      removeQuiet(file.path);
    }
  });

  app.post('/api/diagnose', upload.single('file'), async (req: Request, res: Response) => {
    const file = req.file;
    if (!file) {
      res.status(400).json({ error: 'Please upload a video file.' });
      return;
    }
    try {
      const summary = await probeMedia(file.path);
      res.json({ filename: safeName(file.originalname, 'video.mp4'), ...summary });
    } catch (err) {
      res.status(500).json({ error: `ffprobe failed: ${(err as Error).message}` });
    } finally {
      removeQuiet(file.path);
    }
  });

  // Extract a single frame as JPEG + dimensions for interactive Delogo / Frame Stabilizer canvas
  app.post('/api/preview-frame', upload.single('file'), async (req: Request, res: Response) => {
    const file = req.file;
    if (!file) {
      res.status(400).json({ error: 'Please upload a video file.' });
      return;
    }
    const job = createJob();
    try {
      const probe = await probeMedia(file.path);
      const atSec = clampNum(req.body.atSec, 0, Math.max(0, probe.duration - 0.1), Math.min(1, probe.duration * 0.1));
      const framePath = path.join(job.dir, 'preview.jpg');
      await execFileAsync(
        'ffmpeg',
        ['-y', '-hide_banner', '-ss', atSec.toFixed(2), '-i', file.path, '-frames:v', '1', '-q:v', '2', framePath],
        { timeout: 25_000 }
      );
      const url = registerJobFile(job, 'frame', framePath, 'preview.jpg');
      job.status = 'done';
      res.json({
        jobId: job.id,
        url,
        width: probe.video?.width ?? 0,
        height: probe.video?.height ?? 0,
        duration: probe.duration,
        atSec,
      });
    } catch (err) {
      res.status(500).json({ error: `Could not extract preview frame: ${(err as Error).message}` });
    } finally {
      removeQuiet(file.path);
    }
  });

  // Async Compress with real-time SSE progress & CPU thread splitting for parallel batch queues
  app.post('/api/compress/start', upload.single('file'), async (req: Request, res: Response) => {
    const file = req.file;
    if (!file) {
      res.status(400).json({ error: 'Please upload a video file.' });
      return;
    }
    const job = createJob();
    const origName = file.originalname || 'video.mp4';
    const inputPath = path.join(job.dir, `input${path.extname(origName) || '.mp4'}`);
    await fsp.rename(file.path, inputPath);

    res.json({ jobId: job.id });

    void (async () => {
      try {
        job.status = 'running';
        job.stage = 'Probing source';
        emitJob(job);

        const doctor = await getDoctorInfo();
        const inputProbe = await probeMedia(inputPath);
        const originalSize = inputProbe.sizeBytes;

        const requestedCodec = String(req.body.codec ?? 'x265') as CodecId;
        const codec: CodecId = ALLOWED_CODECS.has(requestedCodec) ? requestedCodec : 'x265';
        if (codec === 'hw265' || codec === 'hw264') {
          throw new Error('MediaCodec hardware encoding is only available on Android/Termux.');
        }
        if (codec === 'av1' && !doctor.encoders.libsvtav1) {
          throw new Error('SVT-AV1 (libsvtav1) is not installed in this container FFmpeg build.');
        }

        let format: ContainerId = ALLOWED_CONTAINERS.has(String(req.body.format) as ContainerId)
          ? (String(req.body.format) as ContainerId)
          : 'mp4';
        if (codec === 'vp9' && format === 'mp4') format = 'webm';

        const speed: SpeedId = ALLOWED_SPEEDS.has(String(req.body.speed) as SpeedId)
          ? (String(req.body.speed) as SpeedId)
          : 'fast';
        const crf = clampInt(req.body.crf, 0, 51, codec === 'x264' ? 23 : codec === 'vp9' ? 34 : 26);
        const height = clampInt(req.body.height, 0, 2160, 720);
        const fps = clampInt(req.body.fps, 0, 120, 0);
        const audioMode = ['bitrate', 'copy', 'none'].includes(String(req.body.audioMode))
          ? String(req.body.audioMode)
          : 'bitrate';
        const audioBitrate = clampInt(req.body.audioBitrate, 32, 320, 96);
        const targetMb = clampNum(req.body.targetMb, 0, 2000, 0);
        const deint = String(req.body.deint) !== 'false';
        const autocrop = String(req.body.autocrop) === 'true';
        const lanczos = String(req.body.lanczos) === 'true';
        const stripMeta = String(req.body.stripMeta) === 'true';
        const parallelJobs = clampInt(req.body.parallelJobs, 1, SERVER_CORES, 1);
        const threadsPerJob = Math.max(1, Math.ceil(SERVER_CORES / parallelJobs));

        const trimStartRaw = String(req.body.trimStart ?? '').trim();
        const trimEndRaw = String(req.body.trimEnd ?? '').trim();
        const startSec = trimStartRaw ? parseTimeToSeconds(trimStartRaw) : null;
        const endSec = trimEndRaw ? parseTimeToSeconds(trimEndRaw) : null;
        if (trimStartRaw && startSec === null) throw new Error('Invalid trim start time.');
        if (trimEndRaw && endSec === null) throw new Error('Invalid trim end time.');
        if (startSec !== null && endSec !== null && endSec <= startSec) {
          throw new Error('Trim end time must be after start time.');
        }

        const stem = safeName(path.parse(origName).name, 'video');
        const outputName = `${stem}_compressed.${format}`;
        const outputPath = path.join(job.dir, outputName);

        const { args, clipDur } = await buildCompressArgs({
          inputPath,
          outputPath,
          inputProbe,
          codec,
          crf,
          speed,
          height,
          fps,
          audioMode,
          audioBitrate,
          targetMb,
          format,
          deint,
          autocrop,
          lanczos,
          stripMeta,
          startSec,
          endSec,
          threadsPerJob,
          hasYadif: doctor.filters.yadif,
        });

        job.stage = `Encoding (${codec}, ${threadsPerJob} thread${threadsPerJob > 1 ? 's' : ''})`;
        const t0 = Date.now();
        await runFfmpegWithProgress({
          args,
          durationSec: clipDur,
          timeoutMs: 300_000,
          registerChild: (c) => job.children.add(c),
          onProgress: (p) => {
            job.progress = p;
            emitJob(job);
          },
        });
        if (job.cancelled) return;

        const elapsedSec = (Date.now() - t0) / 1000;
        const outputProbe = await probeMedia(outputPath);
        const outputSize = outputProbe.sizeBytes;
        const url = registerJobFile(job, 'output', outputPath, outputName);

        job.status = 'done';
        job.stage = 'Done';
        job.result = {
          jobId: job.id,
          sourceName: origName,
          filename: outputName,
          url,
          downloadUrl: `${url}?download=1`,
          originalSize,
          outputSize,
          savedBytes: originalSize - outputSize,
          savedPercent:
            originalSize > 0 ? Number((((originalSize - outputSize) / originalSize) * 100).toFixed(1)) : 0,
          elapsedSec: Number(elapsedSec.toFixed(1)),
          playableInBrowser: ['mp4', 'webm', 'mov'].includes(format),
          output: outputProbe,
        };
        emitJob(job);
      } catch (err) {
        if (!job.cancelled) {
          job.status = 'error';
          job.error = (err as Error).message;
          emitJob(job);
        }
      } finally {
        job.children.clear();
        removeQuiet(inputPath);
      }
    })();
  });

  // Quick size estimate (samples a short segment just like vc.sh --estimate)
  app.post('/api/compress/estimate', upload.single('file'), async (req: Request, res: Response) => {
    const file = req.file;
    if (!file) {
      res.status(400).json({ error: 'Please upload a video file.' });
      return;
    }
    const job = createJob();
    try {
      const doctor = await getDoctorInfo();
      const probe = await probeMedia(file.path);
      const sampleLen = Math.min(5, Math.max(1.5, probe.duration * 0.25));
      const startAt = probe.duration > 10 ? probe.duration * 0.3 : 0;

      const codec = (ALLOWED_CODECS.has(req.body.codec as CodecId) ? req.body.codec : 'x265') as CodecId;
      if (codec === 'hw265' || codec === 'hw264' || (codec === 'av1' && !doctor.encoders.libsvtav1)) {
        res.status(400).json({ error: `Codec "${codec}" is not available on this server.` });
        return;
      }
      const speed = (ALLOWED_SPEEDS.has(req.body.speed as SpeedId) ? req.body.speed : 'fast') as SpeedId;
      const format = (codec === 'vp9' ? 'webm' : 'mp4') as ContainerId;
      const sampleOut = path.join(job.dir, `est.${format}`);

      const { args } = await buildCompressArgs({
        inputPath: file.path,
        outputPath: sampleOut,
        inputProbe: probe,
        codec,
        crf: clampInt(req.body.crf, 0, 51, 26),
        speed,
        height: clampInt(req.body.height, 0, 2160, 720),
        fps: clampInt(req.body.fps, 0, 120, 0),
        audioMode: String(req.body.audioMode ?? 'bitrate'),
        audioBitrate: clampInt(req.body.audioBitrate, 32, 320, 96),
        targetMb: clampNum(req.body.targetMb, 0, 2000, 0),
        format,
        deint: false,
        autocrop: false,
        lanczos: String(req.body.lanczos) === 'true',
        stripMeta: false,
        startSec: startAt,
        endSec: startAt + sampleLen,
        threadsPerJob: SERVER_CORES,
        hasYadif: doctor.filters.yadif,
      });

      const t0 = Date.now();
      await runFfmpegWithProgress({ args, durationSec: sampleLen, timeoutMs: 60_000 });
      const elapsed = Math.max(0.1, (Date.now() - t0) / 1000);
      const sampleSize = (await fsp.stat(sampleOut)).size;
      const estBytes = probe.duration > 0 ? Math.round((sampleSize / sampleLen) * probe.duration) : sampleSize;
      const estTimeSec = probe.duration > 0 ? Math.round((elapsed / sampleLen) * probe.duration) : Math.round(elapsed);
      const speedX = Number((sampleLen / elapsed).toFixed(2));

      res.json({
        originalBytes: probe.sizeBytes,
        estimatedBytes: estBytes,
        savedPercent:
          probe.sizeBytes > 0 ? Number((((probe.sizeBytes - estBytes) / probe.sizeBytes) * 100).toFixed(1)) : 0,
        estimatedTimeSec: estTimeSec,
        speedX,
        sampleSec: Number(sampleLen.toFixed(1)),
      });
    } catch (err) {
      res.status(500).json({ error: `Estimate failed: ${(err as Error).message}` });
    } finally {
      removeQuiet(file.path);
      await fsp.rm(job.dir, { recursive: true, force: true }).catch(() => undefined);
      jobs.delete(job.id);
    }
  });

  // Speed Lab / Preset Race (--race / --tune) with real SSIM scoring
  app.post('/api/race', upload.single('file'), async (req: Request, res: Response) => {
    const file = req.file;
    if (!file) {
      res.status(400).json({ error: 'Please upload a video file.' });
      return;
    }
    const job = createJob();
    const inputPath = path.join(job.dir, `race_src${path.extname(file.originalname || '') || '.mp4'}`);
    await fsp.rename(file.path, inputPath);
    res.json({ jobId: job.id });

    void (async () => {
      try {
        job.status = 'running';
        const doctor = await getDoctorInfo();
        const probe = await probeMedia(inputPath);
        const goal = String(req.body.goal ?? 'balanced');
        const sampleLen = Math.min(4, Math.max(1.5, probe.duration * 0.3));
        const startAt = probe.duration > 8 ? probe.duration * 0.25 : 0;

        const candidates = PRESETS.filter((p) => {
          if (p.codec === 'x264') return doctor.encoders.libx264;
          if (p.codec === 'x265') return doctor.encoders.libx265;
          if (p.codec === 'vp9') return doctor.encoders['libvpx-vp9'];
          return false;
        }).filter((p) => p.id !== 'target');

        const results: Array<{
          preset: string;
          codec: string;
          speedX: number;
          estimatedBytes: number;
          estimatedTimeSec: number;
          savedPercent: number;
          ssim: number | null;
        }> = [];

        // Reference clip for SSIM
        const refPath = path.join(job.dir, 'ref.mp4');
        await runFfmpegWithProgress({
          args: [
            '-y',
            '-hide_banner',
            '-ss',
            startAt.toFixed(2),
            '-t',
            sampleLen.toFixed(2),
            '-i',
            inputPath,
            '-c:v',
            'libx264',
            '-crf',
            '0',
            '-preset',
            'ultrafast',
            '-an',
            refPath,
          ],
          durationSec: sampleLen,
          timeoutMs: 60_000,
          registerChild: (c) => job.children.add(c),
        });

        for (let i = 0; i < candidates.length; i++) {
          if (job.cancelled) return;
          const p = candidates[i];
          job.stage = `Racing ${p.id} (${i + 1}/${candidates.length})`;
          job.progress = {
            percent: Math.round((i / candidates.length) * 100),
            outTimeSec: i,
            totalDurationSec: candidates.length,
            speed: '-',
            fps: 0,
            outBytes: 0,
            etaSec: null,
          };
          emitJob(job);

          const outPath = path.join(job.dir, `race_${p.id}.${p.defaultExt}`);
          const { args } = await buildCompressArgs({
            inputPath,
            outputPath: outPath,
            inputProbe: probe,
            codec: p.codec,
            crf: p.crf,
            speed: p.speed,
            height: p.height,
            fps: p.fps,
            audioMode: 'bitrate',
            audioBitrate: p.audioBitrate,
            targetMb: 0,
            format: p.defaultExt,
            deint: false,
            autocrop: false,
            lanczos: false,
            stripMeta: false,
            startSec: startAt,
            endSec: startAt + sampleLen,
            threadsPerJob: SERVER_CORES,
            hasYadif: doctor.filters.yadif,
          });

          const t0 = Date.now();
          await runFfmpegWithProgress({
            args,
            durationSec: sampleLen,
            timeoutMs: 90_000,
            registerChild: (c) => job.children.add(c),
          });
          const elapsed = Math.max(0.05, (Date.now() - t0) / 1000);
          const sz = (await fsp.stat(outPath)).size;
          const estBytes = probe.duration > 0 ? Math.round((sz / sampleLen) * probe.duration) : sz;

          let ssim: number | null = null;
          if (doctor.filters.ssim && probe.video) {
            try {
              const { stderr } = await execFileAsync(
                'ffmpeg',
                [
                  '-hide_banner',
                  '-i',
                  outPath,
                  '-i',
                  refPath,
                  '-lavfi',
                  `[0:v]scale=${probe.video.width}:${probe.video.height}[d];[d][1:v]ssim`,
                  '-f',
                  'null',
                  '-',
                ],
                { maxBuffer: 4 * 1024 * 1024, timeout: 45_000 }
              );
              const m = stderr.match(/All:([0-9.]+)/);
              if (m) ssim = Number(Number(m[1]).toFixed(4));
            } catch {
              ssim = null;
            }
          }

          results.push({
            preset: p.id,
            codec: p.codec,
            speedX: Number((sampleLen / elapsed).toFixed(2)),
            estimatedBytes: estBytes,
            estimatedTimeSec: probe.duration > 0 ? Math.round((elapsed / sampleLen) * probe.duration) : Math.round(elapsed),
            savedPercent:
              probe.sizeBytes > 0 ? Number((((probe.sizeBytes - estBytes) / probe.sizeBytes) * 100).toFixed(1)) : 0,
            ssim,
          });
          removeQuiet(outPath);
        }

        // Auto-Tune recommendation based on goal
        const pick = [...results].sort((a, b) => {
          if (goal === 'speed') return b.speedX - a.speedX;
          if (goal === 'size') return a.estimatedBytes - b.estimatedBytes;
          if (goal === 'quality') return (b.ssim ?? 0) - (a.ssim ?? 0);
          const score = (x: (typeof results)[number]) =>
            (x.ssim ?? 0.92) * 100 + Math.min(x.savedPercent, 85) * 0.4 + Math.min(x.speedX, 8) * 3;
          return score(b) - score(a);
        })[0];

        job.status = 'done';
        job.progress.percent = 100;
        job.result = {
          originalBytes: probe.sizeBytes,
          duration: probe.duration,
          sampleSec: Number(sampleLen.toFixed(1)),
          goal,
          recommended: pick?.preset ?? 'balanced',
          results,
        };
        emitJob(job);
      } catch (err) {
        if (!job.cancelled) {
          job.status = 'error';
          job.error = (err as Error).message;
          emitJob(job);
        }
      } finally {
        job.children.clear();
        removeQuiet(inputPath);
      }
    })();
  });

  // Async Repair & Sync with live progress
  app.post('/api/repair/start', upload.single('file'), async (req: Request, res: Response) => {
    const file = req.file;
    if (!file) {
      res.status(400).json({ error: 'Please upload a video file.' });
      return;
    }
    const job = createJob();
    const origName = file.originalname || 'video.mp4';
    const inputPath = path.join(job.dir, `input${path.extname(origName) || '.mp4'}`);
    await fsp.rename(file.path, inputPath);
    res.json({ jobId: job.id });

    void (async () => {
      try {
        job.status = 'running';
        const probe = await probeMedia(inputPath);
        const mode = String(req.body.mode ?? 'quickfix');
        const shiftMs = clampInt(req.body.shiftMs, -60000, 60000, 0);
        const oldTv = String(req.body.oldTv) === 'true';
        const stereo = String(req.body.stereo) === 'true';
        const repairCrf = clampInt(req.body.repairCrf, 10, 35, 16);

        const stem = safeName(path.parse(origName).name, 'video');
        const suffix = mode === 'shift' ? '_shifted' : mode === 'repair' ? '_repaired' : '_quickfix';
        const outputName = `${stem}${suffix}.mp4`;
        const outputPath = path.join(job.dir, outputName);

        const args: string[] = ['-y', '-hide_banner', '-fflags', '+genpts'];
        if (mode === 'quickfix') {
          args.push('-i', inputPath, '-c', 'copy', '-movflags', '+faststart', outputPath);
        } else if (mode === 'shift') {
          const shiftSec = (shiftMs / 1000).toFixed(3);
          args.push(
            '-i',
            inputPath,
            '-itsoffset',
            shiftSec,
            '-i',
            inputPath,
            '-map',
            '0:v:0',
            '-map',
            '1:a:0?',
            '-c',
            'copy',
            '-movflags',
            '+faststart',
            outputPath
          );
        } else {
          args.push('-i', inputPath, '-c:v', 'libx264', '-preset', 'veryfast', '-crf', String(repairCrf), '-pix_fmt', 'yuv420p');
          if (oldTv) args.push('-profile:v', 'main', '-level', '4.0', '-bf', '0', '-r', '30');
          else args.push('-vsync', 'cfr');
          args.push('-c:a', 'aac', '-ar', '48000', '-b:a', stereo ? '128k' : '160k');
          if (stereo) args.push('-ac', '2');
          args.push('-af', 'aresample=async=1:first_pts=0', '-movflags', '+faststart', outputPath);
        }

        job.stage = mode === 'quickfix' ? 'Remuxing (+faststart)' : mode === 'shift' ? `Shifting audio ${shiftMs}ms` : 'Rebuilding A/V streams';
        const t0 = Date.now();
        await runFfmpegWithProgress({
          args,
          durationSec: Math.max(0.5, probe.duration),
          timeoutMs: 240_000,
          registerChild: (c) => job.children.add(c),
          onProgress: (p) => {
            job.progress = p;
            emitJob(job);
          },
        });
        if (job.cancelled) return;

        const after = await probeMedia(outputPath);
        const url = registerJobFile(job, 'output', outputPath, outputName);
        job.status = 'done';
        job.result = {
          jobId: job.id,
          mode,
          filename: outputName,
          url,
          downloadUrl: `${url}?download=1`,
          elapsedSec: Number(((Date.now() - t0) / 1000).toFixed(1)),
          outputSize: after.sizeBytes,
          after,
        };
        emitJob(job);
      } catch (err) {
        if (!job.cancelled) {
          job.status = 'error';
          job.error = (err as Error).message;
          emitJob(job);
        }
      } finally {
        job.children.clear();
        removeQuiet(inputPath);
      }
    })();
  });

  // Repair Lab: test Quick Remux, Auto-Repair, and Full Rebuild + keep best verified result
  app.post('/api/repair-lab', upload.single('file'), async (req: Request, res: Response) => {
    const file = req.file;
    if (!file) {
      res.status(400).json({ error: 'Please upload a video file.' });
      return;
    }
    const job = createJob();
    const origName = file.originalname || 'video.mp4';
    const inputPath = path.join(job.dir, `input${path.extname(origName) || '.mp4'}`);
    await fsp.rename(file.path, inputPath);
    res.json({ jobId: job.id });

    void (async () => {
      try {
        job.status = 'running';
        const probe = await probeMedia(inputPath);
        const stem = safeName(path.parse(origName).name, 'video');

        const methods = [
          {
            id: 'quickfix',
            label: 'Quick Remux (faststart)',
            args: (out: string) => ['-y', '-hide_banner', '-fflags', '+genpts', '-i', inputPath, '-c', 'copy', '-movflags', '+faststart', out],
          },
          {
            id: 'audio-fix',
            label: 'Video Copy + AAC 48kHz',
            args: (out: string) => [
              '-y',
              '-hide_banner',
              '-fflags',
              '+genpts',
              '-i',
              inputPath,
              '-c:v',
              'copy',
              '-c:a',
              'aac',
              '-ar',
              '48000',
              '-b:a',
              '160k',
              '-af',
              'aresample=async=1:first_pts=0',
              '-movflags',
              '+faststart',
              out,
            ],
          },
          {
            id: 'full-rebuild',
            label: 'Full Rebuild (H.264 CFR + AAC)',
            args: (out: string) => [
              '-y',
              '-hide_banner',
              '-fflags',
              '+genpts',
              '-i',
              inputPath,
              '-c:v',
              'libx264',
              '-preset',
              'veryfast',
              '-crf',
              '16',
              '-pix_fmt',
              'yuv420p',
              '-vsync',
              'cfr',
              '-c:a',
              'aac',
              '-ar',
              '48000',
              '-b:a',
              '160k',
              '-af',
              'aresample=async=1:first_pts=0',
              '-movflags',
              '+faststart',
              out,
            ],
          },
        ];

        const runs: Array<{
          id: string;
          label: string;
          ok: boolean;
          elapsedSec: number;
          sizeBytes: number;
          remainingIssues: number;
          url?: string;
          downloadUrl?: string;
          error?: string;
        }> = [];

        for (let i = 0; i < methods.length; i++) {
          if (job.cancelled) return;
          const m = methods[i];
          job.stage = `Testing ${m.label} (${i + 1}/${methods.length})`;
          job.progress = {
            percent: Math.round((i / methods.length) * 100),
            outTimeSec: i,
            totalDurationSec: methods.length,
            speed: '-',
            fps: 0,
            outBytes: 0,
            etaSec: null,
          };
          emitJob(job);

          const outName = `${stem}_${m.id}.mp4`;
          const outPath = path.join(job.dir, outName);
          const t0 = Date.now();
          try {
            await runFfmpegWithProgress({
              args: m.args(outPath),
              durationSec: Math.max(0.5, probe.duration),
              timeoutMs: 180_000,
              registerChild: (c) => job.children.add(c),
            });
            const after = await probeMedia(outPath);
            const issues = after.problems.filter((p) => p.code !== 'HEALTHY').length;
            const url = registerJobFile(job, m.id, outPath, outName);
            runs.push({
              id: m.id,
              label: m.label,
              ok: true,
              elapsedSec: Number(((Date.now() - t0) / 1000).toFixed(1)),
              sizeBytes: after.sizeBytes,
              remainingIssues: issues,
              url,
              downloadUrl: `${url}?download=1`,
            });
          } catch (err) {
            runs.push({
              id: m.id,
              label: m.label,
              ok: false,
              elapsedSec: Number(((Date.now() - t0) / 1000).toFixed(1)),
              sizeBytes: 0,
              remainingIssues: 99,
              error: (err as Error).message,
            });
          }
        }

        const best = [...runs].filter((r) => r.ok).sort((a, b) => a.remainingIssues - b.remainingIssues || a.elapsedSec - b.elapsedSec)[0];
        job.status = 'done';
        job.progress.percent = 100;
        job.result = { bestId: best?.id ?? null, runs };
        emitJob(job);
      } catch (err) {
        if (!job.cancelled) {
          job.status = 'error';
          job.error = (err as Error).message;
          emitJob(job);
        }
      } finally {
        job.children.clear();
        removeQuiet(inputPath);
      }
    })();
  });

  // Subtitles: inspect / extract / remove / embed / burn
  app.post('/api/subtitles/inspect', upload.single('video'), async (req: Request, res: Response) => {
    const file = req.file;
    if (!file) {
      res.status(400).json({ error: 'Please upload a video file.' });
      return;
    }
    try {
      const probe = await probeMedia(file.path);
      res.json({ tracks: probe.subtitleStreams });
    } catch (err) {
      res.status(500).json({ error: (err as Error).message });
    } finally {
      removeQuiet(file.path);
    }
  });

  app.post('/api/subtitles/extract', upload.single('video'), async (req: Request, res: Response) => {
    const file = req.file;
    if (!file) {
      res.status(400).json({ error: 'Please upload a video file.' });
      return;
    }
    const job = createJob();
    try {
      const subIndex = clampInt(req.body.subIndex, 0, 20, 0);
      const stem = safeName(path.parse(file.originalname || 'video').name, 'video');
      const outputName = `${stem}_track${subIndex}.srt`;
      const outputPath = path.join(job.dir, outputName);
      await execFileAsync(
        'ffmpeg',
        ['-y', '-hide_banner', '-i', file.path, '-map', `0:s:${subIndex}`, outputPath],
        { timeout: 60_000 }
      );
      const url = registerJobFile(job, 'srt', outputPath, outputName);
      const text = await fsp.readFile(outputPath, 'utf8').catch(() => '');
      res.json({ filename: outputName, url, downloadUrl: `${url}?download=1`, preview: text.slice(0, 4000) });
    } catch (err) {
      res.status(500).json({ error: `Extract failed: ${(err as Error).message}` });
    } finally {
      removeQuiet(file.path);
    }
  });

  app.post('/api/subtitles/remove', upload.single('video'), async (req: Request, res: Response) => {
    const file = req.file;
    if (!file) {
      res.status(400).json({ error: 'Please upload a video file.' });
      return;
    }
    const job = createJob();
    try {
      const ext = path.extname(file.originalname || '.mp4').toLowerCase().replace('.', '');
      const outExt = ALLOWED_CONTAINERS.has(ext as ContainerId) ? ext : 'mp4';
      const stem = safeName(path.parse(file.originalname || 'video').name, 'video');
      const outputName = `${stem}_nosubs.${outExt}`;
      const outputPath = path.join(job.dir, outputName);
      await execFileAsync(
        'ffmpeg',
        ['-y', '-hide_banner', '-i', file.path, '-c', 'copy', '-sn', outputPath],
        { timeout: 90_000 }
      );
      const stat = await fsp.stat(outputPath);
      const url = registerJobFile(job, 'video', outputPath, outputName);
      res.json({ filename: outputName, sizeBytes: stat.size, url, downloadUrl: `${url}?download=1` });
    } catch (err) {
      res.status(500).json({ error: `Remove failed: ${(err as Error).message}` });
    } finally {
      removeQuiet(file.path);
    }
  });

  app.post(
    '/api/subtitles/start',
    upload.fields([
      { name: 'video', maxCount: 1 },
      { name: 'subtitle', maxCount: 1 },
    ]),
    async (req: Request, res: Response) => {
      const files = req.files as Record<string, Express.Multer.File[]> | undefined;
      const videoFile = files?.video?.[0];
      const subFile = files?.subtitle?.[0];
      if (!videoFile || !subFile) {
        removeQuiet(videoFile?.path);
        removeQuiet(subFile?.path);
        res.status(400).json({ error: 'Upload both a video file and an .srt file.' });
        return;
      }
      const job = createJob();
      const origName = videoFile.originalname || 'video.mp4';
      const videoPath = path.join(job.dir, `input${path.extname(origName) || '.mp4'}`);
      const subCopy = path.join(job.dir, 'sub.srt');
      await fsp.rename(videoFile.path, videoPath);
      await fsp.rename(subFile.path, subCopy);
      res.json({ jobId: job.id });

      void (async () => {
        try {
          job.status = 'running';
          const probe = await probeMedia(videoPath);
          const mode = String(req.body.mode ?? 'soft');
          const format = String(req.body.format ?? 'mkv') === 'mp4' ? 'mp4' : 'mkv';
          const lang = String(req.body.lang ?? 'fas').replace(/[^a-z]/gi, '').slice(0, 3).toLowerCase() || 'fas';
          const fontSize = clampInt(req.body.fontSize, 10, 64, 22);
          const makeDefault = String(req.body.makeDefault) === 'true';

          const stem = safeName(path.parse(origName).name, 'video');
          const outputExt = mode === 'burn' ? 'mp4' : format;
          const outputName = `${stem}_${mode === 'burn' ? 'burned' : 'sub'}.${outputExt}`;
          const outputPath = path.join(job.dir, outputName);

          let args: string[];
          if (mode === 'burn') {
            job.stage = 'Burning subtitles into frames';
            const escapedSub = subCopy.replace(/\\/g, '/').replace(/:/g, '\\:').replace(/'/g, "\\'");
            args = [
              '-y',
              '-hide_banner',
              '-i',
              videoPath,
              '-vf',
              `subtitles='${escapedSub}':force_style='FontSize=${fontSize},PrimaryColour=&H00FFFFFF,OutlineColour=&H00000000,Outline=1'`,
              '-c:v',
              'libx264',
              '-preset',
              'veryfast',
              '-crf',
              '20',
              '-pix_fmt',
              'yuv420p',
              '-c:a',
              'copy',
              '-movflags',
              '+faststart',
              outputPath,
            ];
          } else if (format === 'mkv') {
            job.stage = 'Embedding subtitle track (MKV)';
            args = ['-y', '-hide_banner', '-i', videoPath, '-i', subCopy, '-map', '0', '-map', '1:0', '-c', 'copy', `-metadata:s:s:${probe.subtitleStreams.length}`, `language=${lang}`];
            if (makeDefault) {
              args.push('-disposition:s', '0', `-disposition:s:${probe.subtitleStreams.length}`, 'default');
            }
            args.push(outputPath);
          } else {
            job.stage = 'Embedding subtitle track (MP4)';
            args = [
              '-y',
              '-hide_banner',
              '-i',
              videoPath,
              '-i',
              subCopy,
              '-map',
              '0:v',
              '-map',
              '0:a?',
              '-map',
              '1:0',
              '-c:v',
              'copy',
              '-c:a',
              'copy',
              '-c:s',
              'mov_text',
              '-metadata:s:s:0',
              `language=${lang}`,
              '-movflags',
              '+faststart',
              outputPath,
            ];
          }

          await runFfmpegWithProgress({
            args,
            durationSec: Math.max(0.5, probe.duration),
            timeoutMs: 240_000,
            registerChild: (c) => job.children.add(c),
            onProgress: (p) => {
              job.progress = p;
              emitJob(job);
            },
          });
          if (job.cancelled) return;

          const stat = await fsp.stat(outputPath);
          const url = registerJobFile(job, 'output', outputPath, outputName);
          job.status = 'done';
          job.result = {
            filename: outputName,
            sizeBytes: stat.size,
            url,
            downloadUrl: `${url}?download=1`,
            playableInBrowser: outputExt === 'mp4',
          };
          emitJob(job);
        } catch (err) {
          if (!job.cancelled) {
            job.status = 'error';
            job.error = (err as Error).message;
            emitJob(job);
          }
        } finally {
          job.children.clear();
          removeQuiet(videoPath);
        }
      })();
    }
  );

  // Logo Remover (delogo) with multiple boxes & optional time spans
  app.post('/api/delogo/start', upload.single('file'), async (req: Request, res: Response) => {
    const file = req.file;
    if (!file) {
      res.status(400).json({ error: 'Please upload a video file.' });
      return;
    }
    const job = createJob();
    const origName = file.originalname || 'video.mp4';
    const inputPath = path.join(job.dir, `input${path.extname(origName) || '.mp4'}`);
    await fsp.rename(file.path, inputPath);
    res.json({ jobId: job.id });

    void (async () => {
      try {
        job.status = 'running';
        const probe = await probeMedia(inputPath);
        const w = probe.video?.width ?? 1280;
        const h = probe.video?.height ?? 720;

        let boxes: Array<{ x: number; y: number; w: number; h: number; start?: number | null; end?: number | null }> = [];
        try {
          boxes = JSON.parse(String(req.body.boxes ?? '[]'));
        } catch {
          throw new Error('Invalid logo boxes JSON.');
        }
        if (!Array.isArray(boxes) || boxes.length === 0) {
          throw new Error('Draw at least one box over the logo to remove.');
        }

        const filters = boxes.map((b) => {
          const bx = clampInt(b.x, 1, Math.max(1, w - 4), 10);
          const by = clampInt(b.y, 1, Math.max(1, h - 4), 10);
          const bw = clampInt(b.w, 4, Math.max(4, w - bx - 1), 64);
          const bh = clampInt(b.h, 4, Math.max(4, h - by - 1), 32);
          let f = `delogo=x=${bx}:y=${by}:w=${bw}:h=${bh}`;
          if (b.start != null && b.end != null && Number(b.end) > Number(b.start)) {
            f += `:enable='between(t,${Number(b.start).toFixed(2)},${Number(b.end).toFixed(2)})'`;
          }
          return f;
        });

        const stem = safeName(path.parse(origName).name, 'video');
        const outputName = `${stem}_delogo.mp4`;
        const outputPath = path.join(job.dir, outputName);

        job.stage = `Removing ${boxes.length} logo region${boxes.length > 1 ? 's' : ''}`;
        await runFfmpegWithProgress({
          args: [
            '-y',
            '-hide_banner',
            '-i',
            inputPath,
            '-vf',
            filters.join(','),
            '-c:v',
            'libx264',
            '-preset',
            'veryfast',
            '-crf',
            '17',
            '-pix_fmt',
            'yuv420p',
            '-c:a',
            'copy',
            '-movflags',
            '+faststart',
            outputPath,
          ],
          durationSec: Math.max(0.5, probe.duration),
          timeoutMs: 240_000,
          registerChild: (c) => job.children.add(c),
          onProgress: (p) => {
            job.progress = p;
            emitJob(job);
          },
        });
        if (job.cancelled) return;

        const stat = await fsp.stat(outputPath);
        const url = registerJobFile(job, 'output', outputPath, outputName);
        job.status = 'done';
        job.result = { filename: outputName, sizeBytes: stat.size, url, downloadUrl: `${url}?download=1` };
        emitJob(job);
      } catch (err) {
        if (!job.cancelled) {
          job.status = 'error';
          job.error = (err as Error).message;
          emitJob(job);
        }
      } finally {
        job.children.clear();
        removeQuiet(inputPath);
      }
    })();
  });

  // Enhancer: Analyze + Apply real filter chain
  app.post('/api/enhance/analyze', upload.single('file'), async (req: Request, res: Response) => {
    const file = req.file;
    if (!file) {
      res.status(400).json({ error: 'Please upload a video file.' });
      return;
    }
    try {
      const probe = await probeMedia(file.path);
      const metrics = await analyzeEnhancement(file.path, probe);
      res.json({ probe, metrics });
    } catch (err) {
      res.status(500).json({ error: `Analyze failed: ${(err as Error).message}` });
    } finally {
      removeQuiet(file.path);
    }
  });

  app.post('/api/enhance/start', upload.single('file'), async (req: Request, res: Response) => {
    const file = req.file;
    if (!file) {
      res.status(400).json({ error: 'Please upload a video file.' });
      return;
    }
    const job = createJob();
    const origName = file.originalname || 'video.mp4';
    const inputPath = path.join(job.dir, `input${path.extname(origName) || '.mp4'}`);
    await fsp.rename(file.path, inputPath);
    res.json({ jobId: job.id });

    void (async () => {
      try {
        job.status = 'running';
        const doctor = await getDoctorInfo();
        const probe = await probeMedia(inputPath);
        const preset = String(req.body.preset ?? 'auto');
        const level = clampInt(req.body.level, 1, 3, 2);
        const scale = String(req.body.scale ?? 'auto');
        const denoise = String(req.body.denoise ?? 'auto');
        const deband = String(req.body.deband ?? 'auto');
        const sharpen = String(req.body.sharpen ?? 'auto');
        const color = String(req.body.color ?? 'auto');
        const targetFps = clampInt(req.body.targetFps, 0, 60, 0);

        const metrics = await analyzeEnhancement(inputPath, probe);
        const vf: string[] = [];

        const useDeband =
          deband === 'on' || (deband === 'auto' && (preset === 'restore' || preset === 'clean' || metrics.recommended.deband));
        if (useDeband && doctor.filters.gradfun) vf.push('gradfun=strength=1.5:radius=16');

        const denoiseStrength =
          denoise === 'off'
            ? 0
            : denoise === 'auto'
            ? preset === 'restore' || preset === 'clean'
              ? level + 1
              : metrics.recommended.denoise
            : clampInt(denoise, 0, 3, 1);
        if (denoiseStrength > 0 && doctor.filters.hqdn3d) {
          const l = denoiseStrength * 1.6;
          const c = denoiseStrength * 1.2;
          vf.push(`hqdn3d=${l.toFixed(1)}:${c.toFixed(1)}:${(l * 1.5).toFixed(1)}:${(c * 1.5).toFixed(1)}`);
        }

        const wantScale =
          scale === 'none'
            ? null
            : scale === 'auto'
            ? preset === 'upscale' || metrics.isSmall
              ? '2x'
              : null
            : scale;
        if (wantScale === '2x') vf.push("scale='trunc(iw*2/2)*2':'trunc(ih*2/2)*2':flags=lanczos");
        else if (wantScale === '1080p') vf.push("scale='if(gt(iw,ih),-2,1080)':'if(gt(iw,ih),1080,-2)':flags=lanczos");
        else if (wantScale === '2160p') vf.push("scale='if(gt(iw,ih),-2,2160)':'if(gt(iw,ih),2160,-2)':flags=lanczos");

        const sharpVal =
          sharpen === 'off'
            ? 0
            : sharpen === 'auto'
            ? preset === 'crisp' || preset === 'upscale'
              ? Math.min(0.85, 0.35 + level * 0.15)
              : metrics.recommended.sharpen
            : clampNum(sharpen, 0, 0.85, 0.35);
        if (sharpVal > 0) {
          if (doctor.filters.cas) vf.push(`cas=${sharpVal.toFixed(2)}`);
          else vf.push(`unsharp=5:5:${(sharpVal * 1.4).toFixed(2)}:5:5:0`);
        }

        const useColor =
          color === 'on' || (color === 'auto' && (preset === 'restore' || preset === 'crisp' || metrics.recommended.colorBoost));
        if (useColor && doctor.filters.eq) {
          const cont = 1 + level * 0.03;
          const sat = 1 + level * 0.05;
          const bright = metrics.isDark ? 0.04 : 0;
          vf.push(`eq=contrast=${cont.toFixed(2)}:saturation=${sat.toFixed(2)}:brightness=${bright.toFixed(2)}`);
        }

        if (targetFps > 0 && doctor.filters.minterpolate) {
          vf.push(`minterpolate=fps=${targetFps}:mi_mode=blend`);
        }

        const stem = safeName(path.parse(origName).name, 'video');
        const outputName = `${stem}_enhanced.mp4`;
        const outputPath = path.join(job.dir, outputName);

        const args = ['-y', '-hide_banner', '-i', inputPath];
        if (vf.length > 0) args.push('-vf', vf.join(','));
        args.push('-c:v', 'libx264', '-preset', 'veryfast', '-crf', '16', '-pix_fmt', 'yuv420p', '-c:a', 'copy', '-movflags', '+faststart', outputPath);

        job.stage = `Enhancing (${vf.length} filter${vf.length === 1 ? '' : 's'})`;
        await runFfmpegWithProgress({
          args,
          durationSec: Math.max(0.5, probe.duration),
          timeoutMs: 300_000,
          registerChild: (c) => job.children.add(c),
          onProgress: (p) => {
            job.progress = p;
            emitJob(job);
          },
        });
        if (job.cancelled) return;

        const stat = await fsp.stat(outputPath);
        const url = registerJobFile(job, 'output', outputPath, outputName);
        job.status = 'done';
        job.result = {
          filename: outputName,
          sizeBytes: stat.size,
          appliedFilters: vf,
          url,
          downloadUrl: `${url}?download=1`,
        };
        emitJob(job);
      } catch (err) {
        if (!job.cancelled) {
          job.status = 'error';
          job.error = (err as Error).message;
          emitJob(job);
        }
      } finally {
        job.children.clear();
        removeQuiet(inputPath);
      }
    })();
  });

  // Frame Stabilizer: Global (vidstab / deshake) AND 4-corner Perspective Crop
  app.post('/api/stabilize/start', upload.single('file'), async (req: Request, res: Response) => {
    const file = req.file;
    if (!file) {
      res.status(400).json({ error: 'Please upload a video file.' });
      return;
    }
    const job = createJob();
    const origName = file.originalname || 'video.mp4';
    const inputPath = path.join(job.dir, `input${path.extname(origName) || '.mp4'}`);
    await fsp.rename(file.path, inputPath);
    res.json({ jobId: job.id });

    void (async () => {
      try {
        job.status = 'running';
        const doctor = await getDoctorInfo();
        const probe = await probeMedia(inputPath);
        const mode = String(req.body.mode ?? 'global'); // global | perspective
        const smoothing = clampInt(req.body.smoothing, 1, 60, 15);
        const shakiness = clampInt(req.body.shakiness, 1, 10, 6);
        const stem = safeName(path.parse(origName).name, 'video');
        const outputName = `${stem}_${mode === 'perspective' ? 'cropped' : 'stab'}.mp4`;
        const outputPath = path.join(job.dir, outputName);

        if (mode === 'perspective') {
          let corners: Array<{ x: number; y: number }> = [];
          try {
            corners = JSON.parse(String(req.body.corners ?? '[]'));
          } catch {
            throw new Error('Invalid corner coordinates.');
          }
          if (!Array.isArray(corners) || corners.length !== 4) {
            throw new Error('Exactly 4 corner points (TL, TR, BL, BR) are required.');
          }
          const w = probe.video?.width ?? 1280;
          const h = probe.video?.height ?? 720;
          const pt = (c: { x: number; y: number }) =>
            `${clampInt(c.x, 0, w, 0)}:${clampInt(c.y, 0, h, 0)}`;
          const [tl, tr, bl, br] = corners;
          job.stage = 'Straightening perspective';
          await runFfmpegWithProgress({
            args: [
              '-y',
              '-hide_banner',
              '-i',
              inputPath,
              '-vf',
              `perspective=x0=${pt(tl).split(':')[0]}:y0=${pt(tl).split(':')[1]}:x1=${pt(tr).split(':')[0]}:y1=${pt(tr).split(':')[1]}:x2=${pt(bl).split(':')[0]}:y2=${pt(bl).split(':')[1]}:x3=${pt(br).split(':')[0]}:y3=${pt(br).split(':')[1]}:interpolation=cubic`,
              '-c:v',
              'libx264',
              '-preset',
              'veryfast',
              '-crf',
              '16',
              '-pix_fmt',
              'yuv420p',
              '-c:a',
              'copy',
              '-movflags',
              '+faststart',
              outputPath,
            ],
            durationSec: Math.max(0.5, probe.duration),
            timeoutMs: 240_000,
            registerChild: (c) => job.children.add(c),
            onProgress: (p) => {
              job.progress = p;
              emitJob(job);
            },
          });
        } else if (doctor.filters.vidstabdetect && doctor.filters.vidstabtransform) {
          const trfPath = path.join(job.dir, 'transforms.trf');
          const escapedTrf = trfPath.replace(/\\/g, '/').replace(/:/g, '\\:');
          job.stage = 'Pass 1/2: Analyzing motion';
          await runFfmpegWithProgress({
            args: ['-y', '-hide_banner', '-i', inputPath, '-vf', `vidstabdetect=shakiness=${shakiness}:result='${escapedTrf}'`, '-f', 'null', '-'],
            durationSec: Math.max(0.5, probe.duration),
            timeoutMs: 240_000,
            registerChild: (c) => job.children.add(c),
            onProgress: (p) => {
              job.progress = { ...p, percent: Number((p.percent * 0.45).toFixed(1)) };
              emitJob(job);
            },
          });
          if (job.cancelled) return;

          job.stage = 'Pass 2/2: Stabilizing frames';
          await runFfmpegWithProgress({
            args: [
              '-y',
              '-hide_banner',
              '-i',
              inputPath,
              '-vf',
              `vidstabtransform=smoothing=${smoothing}:input='${escapedTrf}':optzoom=1`,
              '-c:v',
              'libx264',
              '-preset',
              'veryfast',
              '-crf',
              '16',
              '-pix_fmt',
              'yuv420p',
              '-c:a',
              'copy',
              '-movflags',
              '+faststart',
              outputPath,
            ],
            durationSec: Math.max(0.5, probe.duration),
            timeoutMs: 240_000,
            registerChild: (c) => job.children.add(c),
            onProgress: (p) => {
              job.progress = { ...p, percent: Number((45 + p.percent * 0.55).toFixed(1)) };
              emitJob(job);
            },
          });
        } else {
          job.stage = 'Stabilizing (deshake)';
          await runFfmpegWithProgress({
            args: ['-y', '-hide_banner', '-i', inputPath, '-vf', 'deshake', '-c:v', 'libx264', '-preset', 'veryfast', '-crf', '16', '-c:a', 'copy', '-movflags', '+faststart', outputPath],
            durationSec: Math.max(0.5, probe.duration),
            timeoutMs: 240_000,
            registerChild: (c) => job.children.add(c),
            onProgress: (p) => {
              job.progress = p;
              emitJob(job);
            },
          });
        }

        if (job.cancelled) return;
        const stat = await fsp.stat(outputPath);
        const url = registerJobFile(job, 'output', outputPath, outputName);
        job.status = 'done';
        job.result = { filename: outputName, sizeBytes: stat.size, url, downloadUrl: `${url}?download=1` };
        emitJob(job);
      } catch (err) {
        if (!job.cancelled) {
          job.status = 'error';
          job.error = (err as Error).message;
          emitJob(job);
        }
      } finally {
        job.children.clear();
        removeQuiet(inputPath);
      }
    })();
  });

  // Media Tools: Frames, GIF, Audio, Contact Sheet
  app.post('/api/tools/frames', upload.single('file'), async (req: Request, res: Response) => {
    const file = req.file;
    if (!file) {
      res.status(400).json({ error: 'Please upload a video file.' });
      return;
    }
    const job = createJob();
    try {
      const startSec = parseTimeToSeconds(String(req.body.start ?? '0')) ?? 0;
      const endRaw = String(req.body.end ?? '').trim();
      const endSec = endRaw ? parseTimeToSeconds(endRaw) : null;
      const step = String(req.body.step ?? 'key');
      const format = ['jpg', 'png', 'webp'].includes(String(req.body.format)) ? String(req.body.format) : 'jpg';
      const maxHeight = clampInt(req.body.maxHeight, 0, 1080, 480);
      const maxFrames = clampInt(req.body.maxFrames, 1, 60, 24);

      const args: string[] = ['-y', '-hide_banner', '-ss', String(startSec), '-i', file.path];
      if (endSec !== null && endSec > startSec) args.push('-t', (endSec - startSec).toFixed(3));
      else args.push('-t', '10');

      const vf: string[] = [];
      if (step === 'key') vf.push("select='eq(pict_type,I)'");
      else vf.push(`select='not(mod(n,${clampInt(step, 1, 300, 15)}))'`);
      if (maxHeight > 0) vf.push(`scale=-2:'min(${maxHeight},ih)'`);
      args.push('-vf', vf.join(','), '-vsync', 'vfr', '-frames:v', String(maxFrames));
      if (format === 'jpg') args.push('-q:v', '2');
      args.push(path.join(job.dir, `frame_%03d.${format}`));

      await execFileAsync('ffmpeg', args, { maxBuffer: 10 * 1024 * 1024, timeout: 90_000 });
      const entries = (await fsp.readdir(job.dir)).filter((f) => f.startsWith('frame_')).sort();
      const frames = entries.map((name) => {
        const url = registerJobFile(job, name, path.join(job.dir, name), name);
        return { name, url, downloadUrl: `${url}?download=1` };
      });
      res.json({ jobId: job.id, count: frames.length, frames });
    } catch (err) {
      res.status(500).json({ error: `Frame extraction failed: ${(err as Error).message}` });
    } finally {
      removeQuiet(file.path);
    }
  });

  app.post('/api/tools/gif', upload.single('file'), async (req: Request, res: Response) => {
    const file = req.file;
    if (!file) {
      res.status(400).json({ error: 'Please upload a video file.' });
      return;
    }
    const job = createJob();
    try {
      const startSec = parseTimeToSeconds(String(req.body.start ?? '0')) ?? 0;
      const duration = clampNum(req.body.duration, 0.5, 20, 4);
      const fps = clampInt(req.body.fps, 4, 24, 10);
      const width = clampInt(req.body.width, 160, 720, 420);
      const stem = safeName(path.parse(file.originalname || 'video').name, 'video');
      const outputName = `${stem}.gif`;
      const outputPath = path.join(job.dir, outputName);
      const vf = `fps=${fps},scale=${width}:-1:flags=lanczos,split[s0][s1];[s0]palettegen[p];[s1][p]paletteuse`;
      await execFileAsync(
        'ffmpeg',
        ['-y', '-hide_banner', '-ss', String(startSec), '-t', String(duration), '-i', file.path, '-vf', vf, outputPath],
        { maxBuffer: 10 * 1024 * 1024, timeout: 90_000 }
      );
      const stat = await fsp.stat(outputPath);
      const url = registerJobFile(job, 'gif', outputPath, outputName);
      res.json({ jobId: job.id, filename: outputName, sizeBytes: stat.size, url, downloadUrl: `${url}?download=1` });
    } catch (err) {
      res.status(500).json({ error: `GIF creation failed: ${(err as Error).message}` });
    } finally {
      removeQuiet(file.path);
    }
  });

  app.post('/api/tools/audio', upload.single('file'), async (req: Request, res: Response) => {
    const file = req.file;
    if (!file) {
      res.status(400).json({ error: 'Please upload a video file.' });
      return;
    }
    const job = createJob();
    try {
      const format = ['mp3', 'm4a', 'opus'].includes(String(req.body.format)) ? String(req.body.format) : 'mp3';
      const bitrate = clampInt(req.body.bitrate, 48, 320, 128);
      const stem = safeName(path.parse(file.originalname || 'video').name, 'video');
      const outputName = `${stem}.${format}`;
      const outputPath = path.join(job.dir, outputName);
      const args = ['-y', '-hide_banner', '-i', file.path, '-vn'];
      if (format === 'mp3') args.push('-c:a', 'libmp3lame', '-b:a', `${bitrate}k`);
      else if (format === 'opus') args.push('-c:a', 'libopus', '-b:a', `${bitrate}k`);
      else args.push('-c:a', 'aac', '-b:a', `${bitrate}k`);
      args.push(outputPath);
      await execFileAsync('ffmpeg', args, { maxBuffer: 10 * 1024 * 1024, timeout: 90_000 });
      const stat = await fsp.stat(outputPath);
      const url = registerJobFile(job, 'audio', outputPath, outputName);
      res.json({ jobId: job.id, filename: outputName, sizeBytes: stat.size, url, downloadUrl: `${url}?download=1` });
    } catch (err) {
      res.status(500).json({ error: `Audio extraction failed: ${(err as Error).message}` });
    } finally {
      removeQuiet(file.path);
    }
  });

  app.post('/api/tools/contact-sheet', upload.single('file'), async (req: Request, res: Response) => {
    const file = req.file;
    if (!file) {
      res.status(400).json({ error: 'Please upload a video file.' });
      return;
    }
    const job = createJob();
    try {
      const cols = clampInt(req.body.cols, 2, 5, 3);
      const rows = clampInt(req.body.rows, 2, 5, 3);
      const probe = await probeMedia(file.path);
      const dur = Math.max(1, probe.duration || 10);
      const stem = safeName(path.parse(file.originalname || 'video').name, 'video');
      const outputName = `${stem}_sheet.jpg`;
      const outputPath = path.join(job.dir, outputName);
      await execFileAsync(
        'ffmpeg',
        ['-y', '-hide_banner', '-i', file.path, '-vf', `fps=${cols * rows}/${dur.toFixed(2)},scale=360:-1,tile=${cols}x${rows}`, '-frames:v', '1', '-q:v', '2', outputPath],
        { maxBuffer: 10 * 1024 * 1024, timeout: 90_000 }
      );
      const stat = await fsp.stat(outputPath);
      const url = registerJobFile(job, 'sheet', outputPath, outputName);
      res.json({ jobId: job.id, filename: outputName, sizeBytes: stat.size, url, downloadUrl: `${url}?download=1` });
    } catch (err) {
      res.status(500).json({ error: `Contact sheet failed: ${(err as Error).message}` });
    } finally {
      removeQuiet(file.path);
    }
  });

  // Real byte-compatible .w6w Encrypted Vault endpoints
  app.post('/api/w6w/pack', upload.array('files', 20), async (req: Request, res: Response) => {
    const files = (req.files as Express.Multer.File[]) ?? [];
    if (files.length === 0) {
      res.status(400).json({ error: 'Upload at least one file to pack.' });
      return;
    }
    const job = createJob();
    try {
      const password = String(req.body.password ?? '');
      const comment = String(req.body.comment ?? '').slice(0, 500);
      const rawName = String(req.body.vaultName ?? 'archive').replace(/\.w6w$/i, '');
      const outputName = `${safeName(rawName, 'archive')}.w6w`;
      const outputPath = path.join(job.dir, outputName);

      const packed = await packW6wVault({
        files: files.map((f) => ({ path: f.path, originalName: f.originalname || 'file' })),
        password,
        comment,
        outputPath,
        workDir: job.dir,
        version: VC_VERSION,
      });

      const url = registerJobFile(job, 'vault', outputPath, outputName);
      job.status = 'done';
      res.json({
        jobId: job.id,
        filename: outputName,
        url,
        downloadUrl: `${url}?download=1`,
        ...packed,
      });
    } catch (err) {
      res.status(400).json({ error: (err as Error).message });
    } finally {
      for (const f of files) removeQuiet(f.path);
    }
  });

  app.post('/api/w6w/open', upload.single('vault'), async (req: Request, res: Response) => {
    const file = req.file;
    if (!file) {
      res.status(400).json({ error: 'Upload a .w6w vault file.' });
      return;
    }
    const job = createJob();
    try {
      const secret = String(req.body.password ?? '');
      if (!secret) throw new Error('Enter the vault password or device key.');
      const extractDir = path.join(job.dir, 'extracted');
      const { info, extracted } = await inspectOrExtractW6w({
        vaultPath: file.path,
        secret,
        extractDir,
      });
      const items = extracted.map((it) => {
        const key = `item_${it.index}`;
        const url = registerJobFile(job, key, it.path, it.name);
        return { index: it.index, name: it.name, size: it.size, downloadUrl: `${url}?download=1` };
      });
      job.status = 'done';
      res.json({ jobId: job.id, info, items });
    } catch (err) {
      res.status(400).json({ error: (err as Error).message });
    } finally {
      removeQuiet(file.path);
    }
  });

  // Ensure unknown /api/* routes and upload/runtime errors always return JSON (never HTML <!doctype>)
  app.use('/api', (_req: Request, res: Response) => {
    res.status(404).json({ error: 'API endpoint not found.' });
  });

  app.use((err: unknown, req: Request, res: Response, next: express.NextFunction) => {
    if (!req.path.startsWith('/api')) {
      next(err);
      return;
    }
    const e = err as { code?: string; message?: string; status?: number };
    if (e?.code === 'LIMIT_FILE_SIZE') {
      res.status(413).json({ error: `File too large (max ${Math.round(MAX_UPLOAD_BYTES / (1024 * 1024))} MB).` });
      return;
    }
    res.status(e?.status && e.status >= 400 && e.status < 600 ? e.status : 500).json({
      error: e?.message || 'Unexpected server error.',
    });
  });

  if (process.env.NODE_ENV === 'production' && fs.existsSync(path.resolve('dist'))) {
    app.use(express.static(path.resolve('dist')));
    app.get('*', (_req, res) => {
      res.sendFile(path.resolve('dist/index.html'));
    });
  } else {
    const vite = await createViteServer({
      server: { middlewareMode: true, allowedHosts: true },
      appType: 'spa',
    });
    app.use(vite.middlewares);
  }

  app.listen(PORT, HOST, () => {
    console.log(`VidCompress Studio running at http://${HOST}:${PORT}`);
  });
}

void startServer();
