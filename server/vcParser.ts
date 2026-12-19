import fsp from 'node:fs/promises';
import path from 'node:path';
import type { CodecId, ContainerId, PresetConfig, SpeedId } from '../src/shared/presets.js';

export interface ParsedCliOption {
  flag: string;
  arg: string;
  description: string;
}

export interface ParsedCliSection {
  title: string;
  options: ParsedCliOption[];
}

export interface VcManifest {
  version: string;
  creator: string;
  website: string;
  sourceFile: string;
  updatedAt: string;
  presets: PresetConfig[];
  cliSections: ParsedCliSection[];
  releaseNotes: Array<{ version: string; lines: string[] }>;
}

const VALID_CODECS = new Set<string>(['x265', 'x264', 'vp9', 'av1', 'hw265', 'hw264']);
const VALID_SPEEDS = new Set<string>([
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

function extractFuncBody(content: string, funcName: string): string {
  const startRe = new RegExp(`^${funcName}\\(\\)\\s*\\{`, 'm');
  const match = startRe.exec(content);
  if (!match) return '';
  let depth = 0;
  let i = match.index + match[0].length - 1;
  for (; i < content.length; i++) {
    if (content[i] === '{') depth++;
    else if (content[i] === '}') {
      depth--;
      if (depth === 0) return content.slice(match.index, i + 1);
    }
  }
  return '';
}

function parsePresets(content: string): PresetConfig[] {
  const descBody = extractFuncBody(content, 'preset_desc');
  const applyBody = extractFuncBody(content, 'apply_preset');
  const listMatch = content.match(/^PRESET_LIST="([^"]+)"/m);
  const presetNames = listMatch ? listMatch[1].trim().split(/\s+/).filter(Boolean) : [];

  const descs: Record<string, string> = {};
  for (const line of descBody.split('\n')) {
    const m = line.match(/^\s*([a-zA-Z0-9_-]+)\)\s*echo\s+"([^"]*)"/);
    if (m) descs[m[1]] = m[2];
  }

  const defaults = {
    codec: 'x265' as CodecId,
    crf: 26,
    speed: 'fast' as SpeedId,
    height: 720,
    fps: 0,
    audioBitrate: 96,
    targetMb: 0,
  };

  const configs: PresetConfig[] = [];
  for (const name of presetNames) {
    const rowRe = new RegExp(`^\\s*${name}\\)([\\s\\S]*?);;`, 'm');
    const row = applyBody.match(rowRe)?.[1] ?? '';
    const cfg: PresetConfig = {
      id: name,
      label: name,
      description: descs[name] ?? `${name} preset (parsed from vc.sh)`,
      codec: defaults.codec,
      crf: defaults.crf,
      speed: defaults.speed,
      height: defaults.height,
      fps: defaults.fps,
      audioBitrate: defaults.audioBitrate,
      targetMb: defaults.targetMb,
      defaultExt: 'mp4',
    };

    const get = (key: string) => row.match(new RegExp(`\\b${key}=([A-Za-z0-9_.-]+)`))?.[1];
    const c = get('CODEC');
    if (c && VALID_CODECS.has(c)) cfg.codec = c as CodecId;
    const crf = get('CRF');
    if (crf && !Number.isNaN(Number(crf))) cfg.crf = Number(crf);
    const spd = get('SPEED');
    if (spd && VALID_SPEEDS.has(spd)) cfg.speed = spd as SpeedId;
    const h = get('HEIGHT');
    if (h && !Number.isNaN(Number(h))) cfg.height = Number(h);
    const fps = get('FPS');
    if (fps && !Number.isNaN(Number(fps))) cfg.fps = Number(fps);
    const abr = get('ABR');
    if (abr && !Number.isNaN(Number(abr))) cfg.audioBitrate = Number(abr);
    const tmb = get('TARGET_MB');
    if (tmb && !Number.isNaN(Number(tmb))) cfg.targetMb = Number(tmb);

    const ext: ContainerId = cfg.codec === 'vp9' ? 'webm' : cfg.codec === 'av1' ? 'mkv' : 'mp4';
    cfg.defaultExt = ext;
    configs.push(cfg);
  }

  return configs;
}

function parseUsageSections(content: string): ParsedCliSection[] {
  const usageBody = extractFuncBody(content, 'usage');
  const heredoc = usageBody.match(/<<EOF\s*\n([\s\S]*?)\nEOF/)?.[1] ?? '';
  if (!heredoc) return [];

  const sections: ParsedCliSection[] = [];
  let current: ParsedCliSection | null = null;

  const lines = heredoc.split('\n');
  let pendingHeader = '';

  for (const rawLine of lines) {
    const line = rawLine.replace(/\r$/, '');
    if (/^Examples:/i.test(line)) break;

    if (!line.trim()) {
      pendingHeader = '';
      continue;
    }

    const optMatch = line.match(/^\s{2}(--?[a-zA-Z0-9-]+)(?:\s+([A-Z0-9_<>|.:/-]+(?:\s+\.\.\.)?))?\s{2,}(.+)$/);
    if (current && optMatch) {
      pendingHeader = '';
      current.options.push({
        flag: optMatch[1],
        arg: (optMatch[2] ?? '').trim(),
        description: optMatch[3].trim(),
      });
      continue;
    }

    if (/^[A-Za-z].*:\s*$/.test(line) && !line.startsWith('Usage') && !line.startsWith('Examples')) {
      const fullHeader = (pendingHeader ? `${pendingHeader} ${line.trim()}` : line.trim()).replace(/:\s*$/, '');
      pendingHeader = '';
      current = { title: fullHeader, options: [] };
      sections.push(current);
      continue;
    }

    if (/^[A-Za-z]/.test(line) && !line.startsWith('Usage') && !line.startsWith('Notes')) {
      pendingHeader = pendingHeader ? `${pendingHeader} ${line.trim()}` : line.trim();
    } else {
      pendingHeader = '';
    }
  }

  return sections.filter((s) => s.options.length > 0);
}

function parseReleaseNotes(content: string): Array<{ version: string; lines: string[] }> {
  const notes: Array<{ version: string; lines: string[] }> = [];
  const header = content.slice(0, 28_000);
  const re = /^#\s+What's new in ([^\s:(]+).*$/gm;
  const matches = [...header.matchAll(re)];

  for (let i = 0; i < matches.length; i++) {
    const m = matches[i];
    const start = m.index! + m[0].length;
    const end = i + 1 < matches.length ? matches[i + 1].index! : header.indexOf('# ====') > start ? header.indexOf('# ====', start) : start + 1500;
    const block = header
      .slice(start, end)
      .split('\n')
      .map((l) => l.replace(/^#\s*/, '').trim())
      .filter((l) => l && (l.startsWith('+') || l.startsWith('-')))
      .map((l) => l.replace(/^[+-]\s*/, ''));
    if (block.length > 0) {
      notes.push({ version: m[1], lines: block.slice(0, 10) });
    }
  }
  return notes.slice(0, 12);
}

export async function parseVcScriptText(content: string, sourceFile = 'vc.sh'): Promise<VcManifest> {
  const version = content.match(/^VERSION="([^"]+)"/m)?.[1] ?? 'unknown';
  const creator = content.match(/^CREATOR="([^"]+)"/m)?.[1] ?? 'W6W';
  const website = content.match(/^WEBSITE="([^"]+)"/m)?.[1] ?? '';

  return {
    version,
    creator,
    website,
    sourceFile,
    updatedAt: new Date().toISOString(),
    presets: parsePresets(content),
    cliSections: parseUsageSections(content),
    releaseNotes: parseReleaseNotes(content),
  };
}

export async function loadVcManifestFromDisk(customPath?: string): Promise<VcManifest | null> {
  const target = customPath ?? path.resolve('vc.sh');
  try {
    const content = await fsp.readFile(target, 'utf8');
    return await parseVcScriptText(content, path.basename(target));
  } catch {
    return null;
  }
}
