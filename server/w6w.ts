import crypto from 'node:crypto';
import fs from 'node:fs';
import fsp from 'node:fs/promises';
import path from 'node:path';
import { execFile } from 'node:child_process';
import { promisify } from 'node:util';

const execFileAsync = promisify(execFile);

export interface W6wEntry {
  index: number;
  kind: string;
  ext: string;
  stored: string;
  size: number;
  duration: number;
  linkFor: number;
  mtime: number;
  detail: string;
  name: string;
  archiveName: string;
}

export interface W6wInfo {
  mode: 'P' | 'D';
  flags: number;
  saltBytes: number;
  iterations: number;
  macValid: boolean;
  app: string;
  created: string;
  comment: string;
  count: number;
  entries: W6wEntry[];
}

function pctEncode(str: string): string {
  const buf = Buffer.from(str, 'utf8');
  let out = '';
  for (const b of buf) {
    out += `%${b.toString(16).padStart(2, '0')}`;
  }
  return out;
}

function pctDecode(str: string): string {
  const bytes: number[] = [];
  for (let i = 0; i < str.length; i++) {
    if (str[i] === '%' && i + 2 < str.length) {
      const hex = str.slice(i + 1, i + 3);
      if (/^[0-9a-fA-F]{2}$/.test(hex)) {
        bytes.push(parseInt(hex, 16));
        i += 2;
        continue;
      }
    }
    bytes.push(str.charCodeAt(i) & 0xff);
  }
  return Buffer.from(bytes).toString('utf8');
}

function deriveKeys(secret: string, salt: Buffer, iterations: number) {
  const encKey = crypto.pbkdf2Sync(Buffer.from(secret, 'utf8'), salt, iterations, 32, 'sha256');
  const macKey = crypto.pbkdf2Sync(Buffer.from(`mac:${secret}`, 'utf8'), salt, iterations, 32, 'sha256');
  return { encKey, macKey };
}

function classifyKind(fileName: string): { kind: string; ext: string } {
  const ext = path.extname(fileName).replace(/^\./, '').toLowerCase() || 'none';
  if (/^(mp4|m4v|mov|mkv|webm|avi|wmv|flv|ts|m2ts|3gp|mpg|mpeg|ogv)$/.test(ext)) {
    return { kind: 'video', ext };
  }
  if (/^(jpg|jpeg|png|webp|gif|bmp|svg|tiff|heic)$/.test(ext)) return { kind: 'image', ext };
  if (/^(mp3|m4a|aac|wav|flac|ogg|opus|wma)$/.test(ext)) return { kind: 'audio', ext };
  if (/^(srt|ass|ssa|vtt|sub)$/.test(ext)) return { kind: 'subtitle', ext };
  if (/^(sh|py|js|ts|tsx|jsx|json|css|html|c|cpp|go|rs|java)$/.test(ext)) return { kind: 'script', ext };
  if (/^(txt|md|csv|log|yml|yaml|xml|ini|conf)$/.test(ext)) return { kind: 'text', ext };
  if (/^(pdf|doc|docx|xls|xlsx|ppt|pptx|odt)$/.test(ext)) return { kind: 'document', ext };
  return { kind: 'other', ext };
}

function parseManifest(text: string): Omit<W6wInfo, 'mode' | 'flags' | 'saltBytes' | 'iterations' | 'macValid'> {
  const lines = text.split(/\r?\n/);
  let app = '';
  let created = '';
  let comment = '';
  let count = 0;
  const entries: W6wEntry[] = [];

  for (const line of lines) {
    if (!line || line.startsWith('W6W-MANIFEST')) continue;
    if (line.startsWith('app=')) app = line.slice(4);
    else if (line.startsWith('created=')) created = line.slice(8);
    else if (line.startsWith('comment=')) comment = pctDecode(line.slice(8));
    else if (line.startsWith('count=')) count = Number(line.slice(6)) || 0;
    else if (line.startsWith('E|')) {
      const parts = line.split('|');
      if (parts.length >= 11) {
        const idx = Number(parts[1]) || entries.length + 1;
        entries.push({
          index: idx,
          kind: parts[2] || 'other',
          ext: parts[3] || 'none',
          stored: parts[4] || 'raw',
          size: Number(parts[5]) || 0,
          duration: Number(parts[6]) || 0,
          linkFor: Number(parts[7]) || 0,
          mtime: Number(parts[8]) || 0,
          detail: pctDecode(parts[9] || ''),
          name: path.basename(pctDecode(parts[10] || `item_${idx}`)),
          archiveName: `e${String(idx).padStart(3, '0')}`,
        });
      }
    }
  }

  return { app, created, comment, count: count || entries.length, entries };
}

export async function packW6wVault(opts: {
  files: Array<{ path: string; originalName: string }>;
  password: string;
  comment: string;
  outputPath: string;
  workDir: string;
  version: string;
}): Promise<{ itemCount: number; outputSize: number; iterations: number }> {
  if (!opts.password) throw new Error('Password is required to create a .w6w vault.');
  if (opts.files.length === 0) throw new Error('Add at least one file to pack.');

  const stageDir = path.join(opts.workDir, 'w6w-stage');
  await fsp.mkdir(stageDir, { recursive: true });

  const archiveEntries: string[] = ['W6W.MANIFEST'];
  const manifestLines: string[] = [
    'W6W-MANIFEST 1',
    `app=VidCompress ${opts.version}`,
    `created=${new Date().toISOString().replace(/\.\d{3}Z$/, 'Z')}`,
    `comment=${pctEncode(opts.comment || '')}`,
    `count=${opts.files.length}`,
  ];

  for (let i = 0; i < opts.files.length; i++) {
    const f = opts.files[i];
    const idx = i + 1;
    const archiveName = `e${String(idx).padStart(3, '0')}`;
    const dest = path.join(stageDir, archiveName);
    await fsp.copyFile(f.path, dest);
    const st = await fsp.stat(dest);
    const { kind, ext } = classifyKind(f.originalName);
    const safeOrig = path.basename(f.originalName || archiveName);
    const mtime = Math.floor(st.mtimeMs / 1000);
    archiveEntries.push(archiveName);
    manifestLines.push(
      `E|${idx}|${kind}|${ext}|raw|${st.size}|0|0|${mtime}|${pctEncode(`${st.size} B`)}|${pctEncode(safeOrig)}`
    );
  }

  await fsp.writeFile(path.join(stageDir, 'W6W.MANIFEST'), `${manifestLines.join('\n')}\n`, 'utf8');

  const tarPath = path.join(opts.workDir, 'payload.tar');
  await execFileAsync('tar', ['-chf', tarPath, '-C', stageDir, ...archiveEntries], {
    timeout: 120_000,
    maxBuffer: 10 * 1024 * 1024,
  });

  // Match vc.sh 3.8.1+ password mode: flag=3, 16-byte salt, 600,000 PBKDF2-HMAC-SHA256 rounds
  const mode = 'P';
  const flag = 3;
  const iterations = 600_000;
  const salt = crypto.randomBytes(16);
  const iv = crypto.randomBytes(16);
  const { encKey, macKey } = deriveKeys(opts.password, salt, iterations);

  const header = Buffer.concat([
    Buffer.from(`W6W1${mode}`, 'ascii'),
    Buffer.from([flag, 0, 0]),
    salt,
    iv,
  ]);

  const hmac = crypto.createHmac('sha256', macKey);
  hmac.update(header);

  const outStream = fs.createWriteStream(opts.outputPath);
  outStream.write(header);

  const cipher = crypto.createCipheriv('aes-256-cbc', encKey, iv);
  await new Promise<void>((resolve, reject) => {
    const inp = fs.createReadStream(tarPath);
    inp.on('error', reject);
    cipher.on('error', reject);
    outStream.on('error', reject);
    cipher.on('data', (chunk: Buffer) => {
      hmac.update(chunk);
      outStream.write(chunk);
    });
    cipher.on('end', () => {
      const mac = hmac.digest();
      outStream.end(mac, () => resolve());
    });
    inp.pipe(cipher);
  });

  const stat = await fsp.stat(opts.outputPath);
  await fsp.rm(stageDir, { recursive: true, force: true }).catch(() => undefined);
  await fsp.rm(tarPath, { force: true }).catch(() => undefined);

  return { itemCount: opts.files.length, outputSize: stat.size, iterations };
}

export async function inspectOrExtractW6w(opts: {
  vaultPath: string;
  secret: string;
  extractDir?: string;
}): Promise<{ info: W6wInfo; extracted: Array<{ index: number; name: string; path: string; size: number }> }> {
  const fileBuf = await fsp.readFile(opts.vaultPath);
  if (fileBuf.length < 72 || fileBuf.subarray(0, 4).toString('ascii') !== 'W6W1') {
    throw new Error('Not a valid W6W1 vault file.');
  }

  const mode = fileBuf.subarray(4, 5).toString('ascii') as 'P' | 'D';
  const flags = fileBuf[5];
  const isNewSalt = flags === 2 || flags === 3;
  const saltLen = isNewSalt ? 16 : 8;
  const iterations = flags === 1 || flags === 3 ? 600_000 : 200_000;
  const headerLen = 8 + saltLen + 16;

  if (fileBuf.length < headerLen + 32) {
    throw new Error('Vault file is truncated or corrupted.');
  }

  const salt = fileBuf.subarray(8, 8 + saltLen);
  const iv = fileBuf.subarray(8 + saltLen, headerLen);
  const ciphertext = fileBuf.subarray(headerLen, fileBuf.length - 32);
  const storedMac = fileBuf.subarray(fileBuf.length - 32);
  const signedData = fileBuf.subarray(0, fileBuf.length - 32);

  const { encKey, macKey } = deriveKeys(opts.secret, salt, iterations);
  const computedMac = crypto.createHmac('sha256', macKey).update(signedData).digest();
  const macValid = crypto.timingSafeEqual(storedMac, computedMac);

  if (!macValid) {
    throw new Error('Wrong password/key or file integrity (HMAC-SHA256) check failed.');
  }

  const decipher = crypto.createDecipheriv('aes-256-cbc', encKey, iv);
  const tarBuf = Buffer.concat([decipher.update(ciphertext), decipher.final()]);

  const tmpDir = opts.extractDir ?? path.join(path.dirname(opts.vaultPath), 'w6w-read');
  await fsp.mkdir(tmpDir, { recursive: true });
  const tarPath = path.join(tmpDir, 'decrypted.tar');
  await fsp.writeFile(tarPath, tarBuf);

  // List entries safely first (reject paths with .. or absolute paths)
  const { stdout: listOut } = await execFileAsync('tar', ['-tf', tarPath], { timeout: 60_000 });
  const safeMembers = listOut
    .split(/\r?\n/)
    .map((s) => s.trim())
    .filter((s) => s && !s.startsWith('/') && !s.includes('..') && (s === 'W6W.MANIFEST' || /^e\d{3,}$/.test(s)));

  if (!safeMembers.includes('W6W.MANIFEST')) {
    throw new Error('Vault archive is missing W6W.MANIFEST.');
  }

  await execFileAsync('tar', ['-xf', tarPath, '-C', tmpDir, '--no-same-owner', ...safeMembers], {
    timeout: 60_000,
  });

  const manifestText = await fsp.readFile(path.join(tmpDir, 'W6W.MANIFEST'), 'utf8');
  const parsed = parseManifest(manifestText);

  const extracted: Array<{ index: number; name: string; path: string; size: number }> = [];
  if (opts.extractDir) {
    for (const entry of parsed.entries) {
      const src = path.join(tmpDir, entry.archiveName);
      if (!fs.existsSync(src)) continue;
      const safeName = path.basename(entry.name).replace(/[^A-Za-z0-9._\u0600-\u06FF-]/g, '_') || `item_${entry.index}`;
      const dst = path.join(opts.extractDir, `${entry.index}_${safeName}`);
      await fsp.rename(src, dst);
      const st = await fsp.stat(dst);
      extracted.push({ index: entry.index, name: entry.name, path: dst, size: st.size });
    }
  }

  await fsp.rm(tarPath, { force: true }).catch(() => undefined);

  return {
    info: {
      mode,
      flags,
      saltBytes: saltLen,
      iterations,
      macValid: true,
      ...parsed,
    },
    extracted,
  };
}
