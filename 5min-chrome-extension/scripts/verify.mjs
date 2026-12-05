#!/usr/bin/env node
/**
 * Copyright 2026 学记宝 / xuejibao.com
 * Licensed under the Apache License, Version 2.0
 *
 * Static checks for Chrome Web Store readiness (MV3 + asset presence).
 */
import { existsSync, readFileSync, readdirSync, statSync } from 'fs';
import { dirname, join } from 'path';
import { fileURLToPath } from 'url';

const root = join(dirname(fileURLToPath(import.meta.url)), '..');
const errors = [];
const warn = [];

const mustExist = [
  'manifest.json',
  'index.html',
  'background/service-worker.js',
  'offscreen/offscreen.html',
  'offscreen/offscreen.js',
  'js/app.js',
  'js/extConfig.js',
  'js/extCopy.js',
  'js/extShot.js',
  'js/boot.js',
  'js/timerSession.js',
  'js/cloudSync.js',
  'css/app.css',
  'css/extension.css',
  'icons/icon-16.png',
  'icons/icon-32.png',
  'icons/icon-48.png',
  'icons/icon-128.png',
  '_locales/zh_CN/messages.json',
  '_locales/en/messages.json',
  'store/listing.md',
  'store/artwork/screenshots/README.txt',
  'store/artwork/creative/README.txt',
  'scripts/compose-store-shot.py',
  'LICENSE',
  'README.md',
];

for (const rel of mustExist) {
  if (!existsSync(join(root, rel))) errors.push(`missing ${rel}`);
}

const manifest = JSON.parse(readFileSync(join(root, 'manifest.json'), 'utf8'));
if (manifest.manifest_version !== 3) errors.push('manifest_version must be 3');
if (!manifest.side_panel?.default_path) errors.push('side_panel.default_path required');
if (!manifest.permissions?.includes('alarms')) errors.push('permissions must include alarms');
if (!manifest.permissions?.includes('notifications')) errors.push('permissions must include notifications');
const hosts = [
  ...(manifest.host_permissions || []),
  ...(manifest.optional_host_permissions || []),
];
if (!hosts.some((p) => p.includes('5min.chat'))) {
  errors.push('optional_host_permissions (or host_permissions) must allow 5min.chat storage API');
}
if (manifest.permissions?.includes('tabs') || manifest.permissions?.includes('<all_urls>')) {
  errors.push('avoid broad tabs / <all_urls> permissions');
}
if (String(manifest.background?.service_worker || '').includes('http')) {
  errors.push('remote background scripts are forbidden');
}

const appJs = readFileSync(join(root, 'js', 'app.js'), 'utf8');
if (!appJs.includes('SITE_ORIGIN')) errors.push('app.js missing SITE_ORIGIN patch');
if (!appJs.includes('setAlertPrefsProvider')) errors.push('app.js missing alert prefs bridge');
if (!appJs.includes('alertWizardCopy')) errors.push('app.js missing extension alert wizard copy');
if (!appJs.includes('applyStoreShot')) errors.push('app.js missing store screenshot staging');
const shotJs = readFileSync(join(root, 'js', 'extShot.js'), 'utf8');
if (!shotJs.includes('toilet.min') && !shotJs.includes('min ??')) {
  errors.push('extShot.js must read scene.min for toilet duration');
}
if (!appJs.includes('beforeunload') || appJs.includes('event.returnValue')) {
  // Side panel must not block close with leave prompt.
  if (appJs.includes("event.returnValue = ''")) {
    errors.push('app.js beforeunload should not prompt in extension');
  }
}

const cloud = readFileSync(join(root, 'js', 'cloudSync.js'), 'utf8');
if (!cloud.includes('STORAGE_API_BASE')) errors.push('cloudSync.js must use STORAGE_API_BASE');
if (cloud.includes("const API_BASE = '/api/v1/storage'")) {
  errors.push('cloudSync.js still uses relative API_BASE');
}

const timer = readFileSync(join(root, 'js', 'timerSession.js'), 'utf8');
if (!timer.includes('TIMER_SYNC')) errors.push('timerSession.js missing TIMER_SYNC bridge');

const index = readFileSync(join(root, 'index.html'), 'utf8');
if (!index.includes('https://5min.chat/privacy.html')) {
  errors.push('index.html privacy link must point to 5min.chat');
}
if (index.includes('site.webmanifest')) warn.push('index.html still references site.webmanifest');
if (index.includes('蜀ICP备')) {
  errors.push('index.html must not show website ICP filing inside the extension UI');
}
if (!manifest.optional_host_permissions?.length && manifest.host_permissions?.length) {
  warn.push('prefer optional_host_permissions for cloud sync');
}

const walkBytes = (dir) => {
  let total = 0;
  for (const name of readdirSync(dir)) {
    if (name === 'node_modules' || name === '.git' || name === 'store') continue;
    const p = join(dir, name);
    const st = statSync(p);
    if (st.isDirectory()) total += walkBytes(p);
    else total += st.size;
  }
  return total;
};

const bytes = walkBytes(root);
const mb = bytes / (1024 * 1024);
if (mb > 50) warn.push(`package tree ~${mb.toFixed(1)} MB (prefer under 50 MB uncompressed)`);

if (errors.length) {
  console.error('VERIFY FAILED');
  for (const e of errors) console.error(' -', e);
  process.exit(1);
}

console.log('VERIFY OK');
for (const w of warn) console.warn(' !', w);
console.log(`tree size ≈ ${mb.toFixed(2)} MB (excluding store/)`);
