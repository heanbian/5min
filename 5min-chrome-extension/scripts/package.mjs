#!/usr/bin/env node
/**
 * Copyright 2026 学记宝 / xuejibao.com
 * Licensed under the Apache License, Version 2.0
 *
 * Build a Chrome Web Store zip under store/release/.
 */
import { spawnSync } from 'child_process';
import { existsSync, mkdirSync, readFileSync, rmSync } from 'fs';
import { dirname, join } from 'path';
import { fileURLToPath } from 'url';

const root = join(dirname(fileURLToPath(import.meta.url)), '..');
const verify = spawnSync(process.execPath, [join(root, 'scripts', 'verify.mjs')], {
  stdio: 'inherit',
});
if (verify.status !== 0) process.exit(verify.status || 1);

const manifest = JSON.parse(readFileSync(join(root, 'manifest.json'), 'utf8'));
const version = String(manifest.version || '0.0.0');
const outDir = join(root, 'store', 'release');
mkdirSync(outDir, { recursive: true });
const zipPath = join(outDir, `5min-chrome-extension-${version}.zip`);
if (existsSync(zipPath)) rmSync(zipPath);

const excludes = [
  '-x',
  '*.DS_Store',
  '-x',
  'store/*',
  '-x',
  'scripts/*',
  '-x',
  'node_modules/*',
  '-x',
  '.git/*',
  '-x',
  '*.md',
  '-x',
  'package.json',
  '-x',
  '.gitignore',
];

// Keep README / store listing out of zip; LICENSE + NOTICE + fonts/OFL* ship with the package.
const result = spawnSync(
  'zip',
  ['-r', '-q', zipPath, '.', ...excludes],
  { cwd: root, stdio: 'inherit' },
);
if (result.status !== 0) {
  console.error('zip failed — is the zip CLI installed?');
  process.exit(result.status || 1);
}

const listed = spawnSync('unzip', ['-Z1', zipPath], { encoding: 'utf8' });
const names = String(listed.stdout || '').split('\n');
for (const need of ['LICENSE', 'NOTICE', 'fonts/OFL.txt', 'fonts/OFL-PlusJakartaSans.txt']) {
  if (!names.includes(need)) {
    console.error(`package missing required license file: ${need}`);
    process.exit(1);
  }
}

console.log('wrote', zipPath);
