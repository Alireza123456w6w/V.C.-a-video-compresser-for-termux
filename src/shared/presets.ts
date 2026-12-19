export type CodecId = 'x265' | 'x264' | 'vp9' | 'av1' | 'hw265' | 'hw264';
export type ContainerId = 'mp4' | 'mkv' | 'webm' | 'mov' | 'avi' | 'ts';
export type SpeedId =
  | 'ultrafast'
  | 'superfast'
  | 'veryfast'
  | 'faster'
  | 'fast'
  | 'medium'
  | 'slow'
  | 'slower'
  | 'veryslow';

export interface PresetConfig {
  id: string;
  label: string;
  description: string;
  codec: CodecId;
  crf: number;
  speed: SpeedId;
  height: number; // 0 = original
  fps: number; // 0 = keep
  audioBitrate: number; // kbps
  targetMb: number; // 0 = CRF mode
  defaultExt: ContainerId;
}

export const VC_VERSION = '3.8.3';
export const VC_REPO = 'Alireza123456w6w/V.C.-a-video-compresser-for-termux';
export const VC_INSTALL_CMD = `curl -fsSL https://raw.githubusercontent.com/${VC_REPO}/main/install.sh | bash`;

export const PRESETS: PresetConfig[] = [
  {
    id: 'balanced',
    label: 'balanced',
    description: 'H.265, CRF 26, 720p, fast encoder — best all-round (default)',
    codec: 'x265',
    crf: 26,
    speed: 'fast',
    height: 720,
    fps: 0,
    audioBitrate: 96,
    targetMb: 0,
    defaultExt: 'mp4',
  },
  {
    id: 'quality',
    label: 'quality',
    description: 'H.265, CRF 21, original resolution — near-transparent',
    codec: 'x265',
    crf: 21,
    speed: 'medium',
    height: 0,
    fps: 0,
    audioBitrate: 128,
    targetMb: 0,
    defaultExt: 'mp4',
  },
  {
    id: 'small',
    label: 'small',
    description: 'H.265, CRF 30, 480p, 30 fps — small files',
    codec: 'x265',
    crf: 30,
    speed: 'fast',
    height: 480,
    fps: 30,
    audioBitrate: 64,
    targetMb: 0,
    defaultExt: 'mp4',
  },
  {
    id: 'tiny',
    label: 'tiny',
    description: 'H.265, CRF 33, 360p, 24 fps — smallest, for sharing',
    codec: 'x265',
    crf: 33,
    speed: 'faster',
    height: 360,
    fps: 24,
    audioBitrate: 48,
    targetMb: 0,
    defaultExt: 'mp4',
  },
  {
    id: 'social',
    label: 'social',
    description: 'H.264, 720p, 30 fps — fast, plays everywhere (chat apps)',
    codec: 'x264',
    crf: 26,
    speed: 'veryfast',
    height: 720,
    fps: 30,
    audioBitrate: 96,
    targetMb: 0,
    defaultExt: 'mp4',
  },
  {
    id: 'compat',
    label: 'compat',
    description: 'H.264, CRF 23, original resolution — max compatibility',
    codec: 'x264',
    crf: 23,
    speed: 'fast',
    height: 0,
    fps: 0,
    audioBitrate: 128,
    targetMb: 0,
    defaultExt: 'mp4',
  },
  {
    id: 'fast',
    label: 'fast',
    description: 'H.264 veryfast, 720p — quick encode for slow phones',
    codec: 'x264',
    crf: 28,
    speed: 'veryfast',
    height: 720,
    fps: 0,
    audioBitrate: 96,
    targetMb: 0,
    defaultExt: 'mp4',
  },
  {
    id: 'turbo',
    label: 'turbo',
    description: 'H.265 veryfast, CRF 28, 720p — fastest H.265, good quality',
    codec: 'x265',
    crf: 28,
    speed: 'veryfast',
    height: 720,
    fps: 0,
    audioBitrate: 96,
    targetMb: 0,
    defaultExt: 'mp4',
  },
  {
    id: 'target',
    label: 'target',
    description: 'H.265 two-pass, 720p, ~95 MB (configurable target size)',
    codec: 'x265',
    crf: 26,
    speed: 'fast',
    height: 720,
    fps: 0,
    audioBitrate: 96,
    targetMb: 95,
    defaultExt: 'mp4',
  },
  {
    id: 'web',
    label: 'web',
    description: 'VP9 + Opus in WebM, 720p — websites, Chrome/Firefox',
    codec: 'vp9',
    crf: 34,
    speed: 'veryfast',
    height: 720,
    fps: 0,
    audioBitrate: 96,
    targetMb: 0,
    defaultExt: 'webm',
  },
  {
    id: 'av1',
    label: 'av1',
    description: 'AV1 (SVT-AV1) — next-gen, ~30% smaller than H.265',
    codec: 'av1',
    crf: 34,
    speed: 'fast',
    height: 720,
    fps: 0,
    audioBitrate: 96,
    targetMb: 0,
    defaultExt: 'mkv',
  },
  {
    id: 'hardware',
    label: 'hardware',
    description: "Phone's hardware H.265 encoder — Android MediaCodec (Termux only)",
    codec: 'hw265',
    crf: 26,
    speed: 'fast',
    height: 720,
    fps: 0,
    audioBitrate: 96,
    targetMb: 0,
    defaultExt: 'mp4',
  },
];

export const CODEC_LABELS: Record<CodecId, string> = {
  x265: 'H.265 / HEVC (libx265)',
  x264: 'H.264 / AVC (libx264)',
  vp9: 'VP9 (libvpx-vp9)',
  av1: 'AV1 (SVT-AV1)',
  hw265: 'H.265 hardware (MediaCodec)',
  hw264: 'H.264 hardware (MediaCodec)',
};

export const CONTAINERS: ContainerId[] = ['mp4', 'mkv', 'webm', 'mov', 'avi', 'ts'];
export const SPEEDS: SpeedId[] = [
  'ultrafast',
  'superfast',
  'veryfast',
  'faster',
  'fast',
  'medium',
  'slow',
  'slower',
  'veryslow',
];

export function formatBytes(bytes: number): string {
  if (!Number.isFinite(bytes) || bytes <= 0) return '0 B';
  if (bytes >= 1073741824) return `${(bytes / 1073741824).toFixed(2)} GB`;
  if (bytes >= 1048576) return `${(bytes / 1048576).toFixed(1)} MB`;
  if (bytes >= 1024) return `${Math.round(bytes / 1024)} KB`;
  return `${Math.round(bytes)} B`;
}

export function formatDuration(seconds: number): string {
  if (!Number.isFinite(seconds) || seconds < 0) return '00:00:00';
  const total = Math.floor(seconds);
  const h = Math.floor(total / 3600);
  const m = Math.floor((total % 3600) / 60);
  const s = total % 60;
  return [h, m, s].map((n) => String(n).padStart(2, '0')).join(':');
}

export function parseTimeToSeconds(input: string): number | null {
  const trimmed = input.trim();
  if (!trimmed) return null;
  if (!/^(\d+:){0,2}\d+(\.\d+)?$/.test(trimmed)) return null;
  const parts = trimmed.split(':').map(Number);
  if (parts.some((n) => !Number.isFinite(n))) return null;
  if (parts.length === 3) return parts[0] * 3600 + parts[1] * 60 + parts[2];
  if (parts.length === 2) return parts[0] * 60 + parts[1];
  return parts[0];
}

export function buildCompressCliCommand(opts: {
  filename: string;
  preset: string;
  codec: CodecId;
  crf: number;
  speed: SpeedId;
  height: number;
  fps: number;
  audioMode: 'bitrate' | 'copy' | 'none';
  audioBitrate: number;
  targetMb: number;
  format: ContainerId;
  trimStart: string;
  trimEnd: string;
  deint: boolean;
  autocrop: boolean;
  lanczos: boolean;
  stripMeta: boolean;
}): string {
  const args: string[] = ['vc', '-y', '-p', opts.preset];
  if (opts.targetMb > 0) {
    args.push('-t', String(opts.targetMb));
  } else {
    args.push('-c', String(opts.crf));
  }
  args.push('-k', opts.codec);
  if (opts.speed !== 'fast') args.push('-s', opts.speed);
  if (opts.height > 0) args.push('-r', String(opts.height));
  else args.push('-r', '0');
  if (opts.fps > 0) args.push('-f', String(opts.fps));
  if (opts.audioMode === 'copy') args.push('-a', 'copy');
  else if (opts.audioMode === 'none') args.push('-a', 'none');
  else args.push('-a', String(opts.audioBitrate));
  if (opts.format !== 'mp4') args.push('--format', opts.format);
  if (opts.trimStart.trim()) args.push('-S', opts.trimStart.trim());
  if (opts.trimEnd.trim()) args.push('-E', opts.trimEnd.trim());
  if (!opts.deint) args.push('--no-deint');
  if (opts.autocrop) args.push('--autocrop');
  if (opts.lanczos) args.push('--lanczos');
  const safeName = opts.filename.replace(/["\\]/g, '') || 'movie.mp4';
  args.push(`"${safeName}"`);
  return args.join(' ');
}

export const SUB_ENCODINGS = [
  { id: 'auto', label: 'Auto-detect (UTF-8 / UTF-16 / Windows-1256)' },
  { id: 'windows-1256', label: 'Windows-1256 (Persian / Arabic)' },
  { id: 'utf-16le', label: 'UTF-16 LE' },
  { id: 'utf-16be', label: 'UTF-16 BE' },
  { id: 'windows-1252', label: 'Windows-1252 (Western European)' },
  { id: 'windows-1251', label: 'Windows-1251 (Cyrillic / Russian)' },
  { id: 'windows-1254', label: 'Windows-1254 (Turkish)' },
  { id: 'windows-1253', label: 'Windows-1253 (Greek)' },
  { id: 'windows-1255', label: 'Windows-1255 (Hebrew)' },
  { id: 'windows-1250', label: 'Windows-1250 (Central European)' },
  { id: 'windows-1257', label: 'Windows-1257 (Baltic)' },
  { id: 'windows-1258', label: 'Windows-1258 (Vietnamese)' },
  { id: 'windows-874', label: 'Windows-874 (Thai)' },
  { id: 'utf-8', label: 'UTF-8' },
];
