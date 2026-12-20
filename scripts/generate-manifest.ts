import fsp from 'node:fs/promises';
import path from 'node:path';
import { parseVcScriptTextSync } from '../src/shared/vcParserCore.js';

async function main() {
  const scriptPath = path.resolve('vc.sh');
  const outDir = path.resolve('public');
  const outPath = path.join(outDir, 'vc-manifest.json');

  const content = await fsp.readFile(scriptPath, 'utf8');
  const manifest = parseVcScriptTextSync(content, 'vc.sh');

  await fsp.mkdir(outDir, { recursive: true });
  await fsp.writeFile(outPath, `${JSON.stringify(manifest, null, 2)}\n`, 'utf8');
  console.log(
    `Generated public/vc-manifest.json (v${manifest.version}, ${manifest.presets.length} presets, ${manifest.cliSections.reduce((a, s) => a + s.options.length, 0)} CLI options)`
  );
}

main().catch((err) => {
  console.error('Failed to generate vc-manifest.json:', err);
  process.exit(1);
});
