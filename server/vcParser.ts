import fsp from 'node:fs/promises';
import path from 'node:path';
import {
  parseVcScriptTextSync,
  type ParsedCliOption,
  type ParsedCliSection,
  type VcManifest,
} from '../src/shared/vcParserCore.js';

export type { ParsedCliOption, ParsedCliSection, VcManifest };

export async function parseVcScriptText(content: string, sourceFile = 'vc.sh'): Promise<VcManifest> {
  return parseVcScriptTextSync(content, sourceFile);
}

export async function loadVcManifestFromDisk(customPath?: string): Promise<VcManifest | null> {
  const target = customPath ?? path.resolve('vc.sh');
  try {
    const content = await fsp.readFile(target, 'utf8');
    return parseVcScriptTextSync(content, path.basename(target));
  } catch {
    return null;
  }
}
