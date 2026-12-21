// The installer, uninstaller and repair script are shared, word for word, by the
// extensions of the family (spotify-lyrics-color, spotify-lyrics-study,
// spotify-lyrics-audiovisualizer, spotify-lyrics-suite). Only the "product" block at the
// top of the installer and uninstaller differs between repositories.
//
// scripts/shared.sha256 holds the fingerprint of each shared file without its product
// block. This test fails when a shared file was changed here alone: make the change in
// every repository with tools/sync-family.mjs (in spotify-lyrics-suite), which also
// writes new fingerprints.
//
//   node tests/shared-scripts.test.mjs          check
//   node tests/shared-scripts.test.mjs --write  write new fingerprints (used by the sync tool)

import { createHash } from 'node:crypto';
import { readFileSync, writeFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const root = join(dirname(fileURLToPath(import.meta.url)), '..');
export const SHARED = ['scripts/install.ps1', 'scripts/uninstall.ps1', 'scripts/repair.ps1', 'scripts/install.sh', 'scripts/uninstall.sh', 'tests/live/cdp.mjs', 'tests/live/harness.mjs', 'tests/live/run-live.ps1', 'tests/shared-scripts.test.mjs'];
const BLOCK = /# --- product ---\n[\s\S]*?# --- end of product ---\n/;

export function fingerprint(text) {
  const shared = text.replace(/\r\n/g, '\n').replace(BLOCK, '# --- product ---\n# --- end of product ---\n');
  return createHash('sha256').update(shared).digest('hex');
}

const list = join(root, 'scripts', 'shared.sha256');
const current = SHARED.map((file) => `${fingerprint(readFileSync(join(root, file), 'utf8'))}  ${file}`);

if (process.argv.includes('--write')) {
  writeFileSync(list, `${current.join('\n')}\n`);
  console.log(`Wrote ${list}`);
} else {
  // This file is on the list too, so its own fingerprint is checked like the others.
  const expected = readFileSync(list, 'utf8').trim().split(/\r?\n/);
  let failed = 0;
  for (const line of current) {
    const ok = expected.includes(line);
    if (!ok) failed += 1;
    console.log(`${ok ? 'PASS' : 'FAIL'}  ${line.slice(66)} is the shared version`);
  }
  if (failed) {
    console.log('A shared file differs from the family. Change it in every repository with tools/sync-family.mjs (spotify-lyrics-suite).');
    process.exit(1);
  }
  console.log('All checks passed.');
}
