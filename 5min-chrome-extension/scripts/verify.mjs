#!/usr/bin/env node
/**
 * Copyright 2026 MA HONG
 * Licensed under the Apache License, Version 2.0
 *
 * Static checks for Chrome Web Store readiness (MV3 + privacy + permissions).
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
  'ntp.html',
  'background/service-worker.js',
  'offscreen/offscreen.html',
  'offscreen/offscreen.js',
  'js/app.js',
  'js/extConfig.js',
  'js/extCopy.js',
  'js/extShot.js',
  'js/ntp.js',
  'js/boot.js',
  'js/timerSession.js',
  'js/cloudSync.js',
  'css/app.css',
  'css/extension.css',
  'css/ntp.css',
  'icons/icon-16.png',
  'icons/icon-32.png',
  'icons/icon-48.png',
  'icons/icon-128.png',
  '_locales/zh_CN/messages.json',
  '_locales/zh_TW/messages.json',
  '_locales/en/messages.json',
  'js/i18n/locales.js',
  'js/i18n/packs/zh-CN.js',
  'js/i18n/packs/zh-TW.js',
  'js/i18n/packs/en.js',
  'store/listing.md',
  'store/privacy-practices.md',
  'store/artwork/screenshots/README.txt',
  'store/artwork/creative/README.txt',
  'scripts/compose-store-shot.py',
  'LICENSE',
  'NOTICE',
  'fonts/OFL.txt',
  'fonts/OFL-PlusJakartaSans.txt',
  'README.md',
];

for (const rel of mustExist) {
  if (!existsSync(join(root, rel))) errors.push(`missing ${rel}`);
}

const manifest = JSON.parse(readFileSync(join(root, 'manifest.json'), 'utf8'));
if (manifest.manifest_version !== 3) errors.push('manifest_version must be 3');
if (!manifest.side_panel?.default_path) errors.push('side_panel.default_path required');
if (!manifest.background?.service_worker) errors.push('background.service_worker required');
if (manifest.background?.type !== 'module') warn.push('prefer background.type = module');

const requiredPerms = ['alarms', 'contextMenus', 'notifications', 'offscreen', 'sidePanel', 'storage'];
for (const p of requiredPerms) {
  if (!manifest.permissions?.includes(p)) errors.push(`permissions must include ${p}`);
}
if (!manifest.commands?.['start-toilet'] || !manifest.commands?.['start-current']) {
  errors.push('manifest must declare start-toilet and start-current commands');
}
if (manifest.chrome_url_overrides?.newtab !== 'ntp.html') {
  errors.push('manifest must declare ntp.html chrome_url_overrides.newtab');
}
const banned = ['tabs', '<all_urls>', 'webRequest', 'webRequestBlocking', 'debugger', 'proxy'];
for (const p of banned) {
  if (manifest.permissions?.includes(p)) errors.push(`forbidden permission: ${p}`);
}
if (manifest.host_permissions?.length) {
  errors.push('use optional_host_permissions for cloud sync, not host_permissions');
}
const optHosts = manifest.optional_host_permissions || [];
if (!optHosts.includes('https://5min.chat/api/v1/storage/*')) {
  errors.push('optional_host_permissions must be exactly https://5min.chat/api/v1/storage/*');
}
if (String(manifest.background?.service_worker || '').includes('http')) {
  errors.push('remote background scripts are forbidden');
}
const csp = manifest.content_security_policy?.extension_pages || '';
if (!csp.includes("script-src 'self'")) errors.push('CSP must lock script-src to self');
if (/script-src[^;]*https?:/i.test(csp)) errors.push('CSP must not allow remote scripts');
if (csp.includes('unsafe-eval')) errors.push('CSP must not allow unsafe-eval');
if (!/img-src[^;]*\bdata:/.test(csp)) {
  errors.push("CSP img-src must allow data: (settings select chevron SVG)");
}
const settingsCss = readFileSync(join(root, 'css', 'app.css'), 'utf8');
if (!settingsCss.includes("select.settings-value") || !settingsCss.includes('background-image:url("data:image/svg+xml')) {
  errors.push('settings select must use a visible dropdown chevron background');
}
if (!/M1\.2 1\.6L6 6\.4/.test(settingsCss)) {
  errors.push('settings select chevron should point down (dropdown cue)');
}

const pkg = JSON.parse(readFileSync(join(root, 'package.json'), 'utf8'));
if (pkg.version !== manifest.version) {
  errors.push(`package.json version ${pkg.version} != manifest ${manifest.version}`);
}
if (pkg.license !== 'Apache-2.0') {
  errors.push('package.json license must be Apache-2.0');
}

const notice = readFileSync(join(root, 'NOTICE'), 'utf8');
if (!notice.includes('Apache License, Version 2.0')) {
  errors.push('NOTICE must declare Apache License 2.0');
}
if (notice.includes('public/fonts/')) {
  errors.push('NOTICE must reference fonts/ (not public/fonts/) for this package layout');
}
if (!notice.includes('fonts/OFL.txt') || !notice.includes('fonts/OFL-PlusJakartaSans.txt')) {
  errors.push('NOTICE must point to bundled OFL font license files');
}
if (!notice.includes('5min.chat') || !notice.includes('如厕计时器')) {
  errors.push('NOTICE must retain project trademark notice');
}

const licenseText = readFileSync(join(root, 'LICENSE'), 'utf8');
if (!licenseText.includes('Apache License') || !licenseText.includes('Version 2.0')) {
  errors.push('LICENSE must be Apache License 2.0 text');
}

const extConfig = readFileSync(join(root, 'js', 'extConfig.js'), 'utf8');
if (!extConfig.includes("CLOUD_ORIGIN_PATTERN = `${SITE_ORIGIN}/api/v1/storage/*`")
  && !extConfig.includes("CLOUD_ORIGIN_PATTERN = 'https://5min.chat/api/v1/storage/*'")) {
  // either template or literal
  if (!extConfig.includes('/api/v1/storage/*')) {
    errors.push('extConfig CLOUD_ORIGIN_PATTERN must match manifest host pattern');
  }
}
if (!extConfig.includes('UNINSTALL_URL')) errors.push('extConfig missing UNINSTALL_URL');
if (!extConfig.includes('CLOUD_ORIGIN_PATTERN')) errors.push('extConfig missing CLOUD_ORIGIN_PATTERN');

const zh = JSON.parse(readFileSync(join(root, '_locales', 'zh_CN', 'messages.json'), 'utf8'));
const zhTw = JSON.parse(readFileSync(join(root, '_locales', 'zh_TW', 'messages.json'), 'utf8'));
const en = JSON.parse(readFileSync(join(root, '_locales', 'en', 'messages.json'), 'utf8'));
for (const [label, bag] of [['zh_CN', zh], ['zh_TW', zhTw], ['en', en]]) {
  const desc = bag.extDescription?.message || '';
  if (!desc) errors.push(`${label} missing extDescription`);
  else if ([...desc].length > 132) errors.push(`${label} extDescription exceeds 132 chars`);
}
const localeDirs = readdirSync(join(root, '_locales')).filter((name) =>
  statSync(join(root, '_locales', name)).isDirectory(),
);
for (const name of localeDirs) {
  if (!['zh_CN', 'zh_TW', 'en'].includes(name)) errors.push(`remove unused _locales/${name}`);
}
const packDir = join(root, 'js', 'i18n', 'packs');
for (const name of readdirSync(packDir)) {
  if (!['zh-CN.js', 'zh-TW.js', 'en.js'].includes(name)) {
    errors.push(`remove unused locale pack js/i18n/packs/${name}`);
  }
}
const localesJs = readFileSync(join(root, 'js', 'i18n', 'locales.js'), 'utf8');
if (!localesJs.includes("'zh-CN'") || !localesJs.includes("'zh-TW'") || !localesJs.includes("'en'")) {
  errors.push('locales.js must keep zh-CN, zh-TW, and en');
}
for (const retired of ['fr', 'ru', 'es', 'ar', 'de', 'bo', 'ja', 'ko', 'pt', 'id']) {
  const loaderHit = new RegExp(`(?:^|\\n)\\s*(?:'${retired}'|${retired}):\\s*\\(\\)\\s*=>\\s*import\\(`);
  if (loaderHit.test(localesJs)) errors.push(`locales.js still loads retired pack ${retired}`);
}
const sceneProfiles = readFileSync(join(root, 'js', 'scene-profiles-data.js'), 'utf8');
for (const retired of ['fr', 'ru', 'es', 'ar', 'de', 'bo', 'ja', 'ko', 'pt', 'id']) {
  if (sceneProfiles.includes(`"${retired}"`)) {
    errors.push(`scene-profiles-data.js still includes ${retired}`);
  }
}

const appJs = readFileSync(join(root, 'js', 'app.js'), 'utf8');
if (!appJs.includes('SITE_ORIGIN')) errors.push('app.js missing SITE_ORIGIN patch');
if (!appJs.includes('setAlertPrefsProvider')) errors.push('app.js missing alert prefs bridge');
if (!appJs.includes('alertWizardCopy')) errors.push('app.js missing extension alert wizard copy');
if (!appJs.includes('applyStoreShot')) errors.push('app.js missing store screenshot staging');
if (appJs.includes("event.returnValue = ''")) {
  errors.push('app.js beforeunload should not prompt in extension');
}

const shotJs = readFileSync(join(root, 'js', 'extShot.js'), 'utf8');
if (!shotJs.includes('min ??') && !shotJs.includes('toilet.min')) {
  errors.push('extShot.js must read scene.min for toilet duration');
}

const cloud = readFileSync(join(root, 'js', 'cloudSync.js'), 'utf8');
if (!cloud.includes('STORAGE_API_BASE')) errors.push('cloudSync.js must use STORAGE_API_BASE');
if (!cloud.includes('CLOUD_ORIGIN_PATTERN')) errors.push('cloudSync.js must use CLOUD_ORIGIN_PATTERN');
if (!cloud.includes('ensureCloudHostPermission')) errors.push('cloudSync.js missing ensureCloudHostPermission');
if (!cloud.includes('revokeCloudHostPermission')) errors.push('cloudSync.js missing revokeCloudHostPermission');
if (cloud.includes("const API_BASE = '/api/v1/storage'")) {
  errors.push('cloudSync.js still uses relative API_BASE');
}

const timer = readFileSync(join(root, 'js', 'timerSession.js'), 'utf8');
if (!timer.includes('TIMER_SYNC')) errors.push('timerSession.js missing TIMER_SYNC bridge');

const sw = readFileSync(join(root, 'background', 'service-worker.js'), 'utf8');
if (!sw.includes('setUninstallURL')) errors.push('service worker should setUninstallURL');
if (!sw.includes('openPanelOnActionClick')) errors.push('service worker must arm side panel on action click');
if (!sw.includes('badgeMinutesText') && !sw.includes('ALARM_BADGE')) {
  errors.push('service worker should show remaining minutes on the toolbar badge');
}
if (!sw.includes('BADGE_COLOR_IDLE') || !sw.includes('BADGE_COLOR_RUN') || !sw.includes('BADGE_COLOR_DONE')) {
  errors.push('service worker should expose three badge colors (run / done / idle)');
}
if (!sw.includes('PENDING_AGAIN_KEY') || !sw.includes('onButtonClicked')) {
  errors.push('service worker should offer finish-notification Again action');
}
if (!sw.includes('PENDING_START_KEY') || !sw.includes('contextMenus')) {
  errors.push('service worker should support start-toilet / start-current via commands or contextMenus');
}
if (!sw.includes('onCommand') || !sw.includes('start-toilet') || !sw.includes('start-current')) {
  errors.push('service worker should listen for start-toilet / start-current commands');
}
if (!appJs.includes('consumePendingAgain')) {
  errors.push('app.js must consume PENDING_AGAIN from finish notification');
}
if (!appJs.includes('consumePendingStart') || !appJs.includes('handleExtStartScene')) {
  errors.push('app.js must consume PENDING_START and start scene from command/menu');
}
if (!appJs.includes('weeklyReportBtn') || !appJs.includes('openWeeklyReport')) {
  errors.push('app.js must wire side-panel weekly report entry');
}
if (!appJs.includes('NTP_ENABLED_KEY') || !appJs.includes('extNtpEnabledToggle')) {
  errors.push('app.js must wire optional NTP settings toggle');
}

const ntpJs = readFileSync(join(root, 'js', 'ntp.js'), 'utf8');
if (!ntpJs.includes('NTP_ENABLED_KEY') || !ntpJs.includes('new-tab-page')) {
  errors.push('ntp.js must gate on NTP_ENABLED_KEY and hand back to Chrome NTP when off');
}

const index = readFileSync(join(root, 'index.html'), 'utf8');
if (!index.includes('https://5min.chat/privacy.html')) {
  errors.push('index.html privacy link must point to 5min.chat');
}
if (index.includes('site.webmanifest')) warn.push('index.html still references site.webmanifest');
if (index.includes('蜀ICP备') || index.includes('class="beian"')) {
  errors.push('index.html must not show website ICP filing inside the extension UI');
}
if (index.includes('id="installHint"') || index.includes('id="persistHint"')) {
  errors.push('index.html must not include PWA install/persist coaching UI');
}
for (const rel of ['img/beian.png', 'img/apple-touch-icon.png', 'build-pkg.sh']) {
  if (existsSync(join(root, rel))) errors.push(`remove unused path: ${rel}`);
}
if (/addEventListener\(\s*['"]beforeinstallprompt['"]/.test(appJs)) {
  errors.push('app.js must not listen for beforeinstallprompt in the extension');
}

const listing = readFileSync(join(root, 'store', 'listing.md'), 'utf8');
if (!listing.includes('https://5min.chat/privacy.html')) {
  errors.push('store/listing.md must cite privacy policy URL');
}
const practices = readFileSync(join(root, 'store', 'privacy-practices.md'), 'utf8');
if (!practices.includes('optional_host_permissions') && !practices.includes('Optional host')) {
  warn.push('privacy-practices.md should document optional host permission');
}
if (!practices.includes('No, I am not using remote code') && !practices.includes('not using remote code')) {
  errors.push('privacy-practices.md must declare no remote code');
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
console.log(`version ${manifest.version}`);
