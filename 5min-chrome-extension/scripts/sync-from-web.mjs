#!/usr/bin/env node
/**
 * Copyright 2026 MA HONG
 * Licensed under the Apache License, Version 2.0
 *
 * Refresh timer UI assets from 5min-web/public, then re-apply Chrome patches.
 *
 * Usage: node scripts/sync-from-web.mjs
 */
import { cpSync, existsSync, mkdirSync, readFileSync, writeFileSync, rmSync } from 'fs';
import { dirname, join } from 'path';
import { fileURLToPath } from 'url';

const root = join(dirname(fileURLToPath(import.meta.url)), '..');
const webPublic = join(root, '..', '5min-web', 'public');

if (!existsSync(webPublic)) {
  console.error('missing 5min-web/public — run from the 5min monorepo');
  process.exit(1);
}

const copyFile = (from, to) => {
  mkdirSync(dirname(to), { recursive: true });
  cpSync(from, to);
};

const JS_FILES = [
  'alert.js',
  'ambient.js',
  'app.js',
  'cloudSync.js',
  'custom-scenes.js',
  'history.js',
  'localBackup.js',
  'p0Features.js',
  'persistStorage.js',
  'prefs.js',
  'retention.js',
  'scene-packs.js',
  'scene-profiles.js',
  'scene-profiles-data.js',
  'scene-ranker.js',
  'scenes-data.js',
  'share.js',
  'stats.js',
  'timerSession.js',
];

for (const name of JS_FILES) {
  copyFile(join(webPublic, 'js', name), join(root, 'js', name));
}
mkdirSync(join(root, 'js', 'i18n', 'packs'), { recursive: true });
for (const name of ['zh-CN.js', 'zh-TW.js', 'en.js']) {
  copyFile(join(webPublic, 'js', 'i18n', 'packs', name), join(root, 'js', 'i18n', 'packs', name));
}

for (const name of ['tokens.css', 'fonts.css', 'app.css']) {
  copyFile(join(webPublic, 'css', name), join(root, 'css', name));
}
cpSync(join(webPublic, 'fonts'), join(root, 'fonts'), { recursive: true });

for (const name of ['logo.svg', 'logo.png', 'favicon-32.png']) {
  copyFile(join(webPublic, 'img', name), join(root, 'img', name));
}
copyFile(join(webPublic, 'favicon.ico'), join(root, 'favicon.ico'));
copyFile(join(webPublic, 'index.html'), join(root, 'index.html'));
// Website-only assets — never ship in the extension package.
for (const rel of ['img/beian.png', 'img/apple-touch-icon.png']) {
  const p = join(root, rel);
  if (existsSync(p)) rmSync(p);
}

/** Patch helpers */
const patch = (rel, transform) => {
  const path = join(root, rel);
  const before = readFileSync(path, 'utf8');
  const after = transform(before);
  if (after === before) {
    console.warn('no change:', rel);
  }
  writeFileSync(path, after);
};

patch('js/cloudSync.js', (src) => {
  let out = src;
  if (!out.includes("from './extConfig.js'")) {
    out = out.replace(
      "import { setAmbientMode, getAmbientMode } from './ambient.js';\n\nconst API_BASE = '/api/v1/storage';",
      "import { setAmbientMode, getAmbientMode } from './ambient.js';\nimport { CLOUD_ORIGIN_PATTERN, STORAGE_API_BASE } from './extConfig.js';\n\nconst API_BASE = STORAGE_API_BASE;",
    );
  } else if (!out.includes('CLOUD_ORIGIN_PATTERN')) {
    out = out.replace(
      "import { STORAGE_API_BASE } from './extConfig.js';",
      "import { CLOUD_ORIGIN_PATTERN, STORAGE_API_BASE } from './extConfig.js';",
    );
  }
  if (!out.includes('ensureCloudHostPermission')) {
    out = out.replace(
      `const request = async (method, path, body) => {
  if (isCloudDown()) {
    const offline = new Error('offline');
    offline.status = 0;
    throw offline;
  }
  const { deviceId, deviceSecret } = ensureDeviceCredentials();`,
      `/**
 * Ensure optional host permission before cloud fetch (Chrome Web Store).
 * Call from a user gesture when requesting for the first time.
 */
export const ensureCloudHostPermission = async () => {
  try {
    if (typeof chrome === 'undefined' || !chrome.permissions?.contains) return true;
    const ok = await chrome.permissions.contains({ origins: [CLOUD_ORIGIN_PATTERN] });
    if (ok) return true;
    if (typeof chrome.permissions.request !== 'function') return false;
    return !!(await chrome.permissions.request({ origins: [CLOUD_ORIGIN_PATTERN] }));
  } catch {
    return false;
  }
};

/** Drop optional host access when the user turns cloud sync off. */
export const revokeCloudHostPermission = async () => {
  try {
    if (typeof chrome === 'undefined' || !chrome.permissions?.remove) return;
    const has = await chrome.permissions.contains({ origins: [CLOUD_ORIGIN_PATTERN] });
    if (!has) return;
    await chrome.permissions.remove({ origins: [CLOUD_ORIGIN_PATTERN] });
  } catch {
    /* ignore */
  }
};

const request = async (method, path, body) => {
  if (isCloudDown()) {
    const offline = new Error('offline');
    offline.status = 0;
    throw offline;
  }
  if (!(await ensureCloudHostPermission())) {
    const denied = new Error('cloud host permission denied');
    denied.status = 0;
    throw denied;
  }
  const { deviceId, deviceSecret } = ensureDeviceCredentials();`,
    );
  }
  if (!out.includes('revokeCloudHostPermission') && out.includes('export const disableCloud')) {
    out = out.replace(
      `export const disableCloud = () => {
  prefs.setStorageMode('local');
  prefs.clearDeviceCredentials();
  registeredOk = false;
  cloudDownUntil = 0;
  httpFailStreak = 0;
  clearRateLimit();
};`,
      `export const disableCloud = () => {
  prefs.setStorageMode('local');
  prefs.clearDeviceCredentials();
  registeredOk = false;
  cloudDownUntil = 0;
  httpFailStreak = 0;
  clearRateLimit();
  void revokeCloudHostPermission();
};`,
    );
  }
  return out;
});

patch('js/timerSession.js', (src) => {
  if (src.includes('setAlertPrefsProvider')) return src;
  let out = src.replace(
    ' * Persist an in-progress timer across tab discard (localStorage + sessionStorage).\n */',
    ' * Persist an in-progress timer across tab discard (localStorage + sessionStorage).\n * Chrome extension: also mirror to the MV3 service worker for chrome.alarms.\n */',
  );
  out = out.replace(
    "export const TIMER_SESSION_KEY = '5min.web.timer.v1';\n/** Ignore snapshots older than history retention. */\nexport const MAX_AGE_MS = 14 * 24 * 60 * 60 * 1000;\n",
    `export const TIMER_SESSION_KEY = '5min.web.timer.v1';
/** Ignore snapshots older than history retention. */
export const MAX_AGE_MS = 14 * 24 * 60 * 60 * 1000;

/** @type {null | (() => Record<string, unknown>)} */
let alertPrefsProvider = null;

/** @param {null | (() => Record<string, unknown>)} fn */
export const setAlertPrefsProvider = (fn) => {
  alertPrefsProvider = typeof fn === 'function' ? fn : null;
};

const notifyExtensionWorker = (type, session) => {
  try {
    if (typeof chrome === 'undefined' || !chrome.runtime?.id) return;
    const alerts = alertPrefsProvider ? alertPrefsProvider() : {};
    void chrome.runtime.sendMessage({ type, session, alerts }).catch(() => {});
  } catch {
    /* ignore */
  }
};

`,
  );
  out = out.replace(
    `  writeJson(globalThis.sessionStorage, json);
  writeJson(globalThis.localStorage, json);
};

export const clearTimerSessionStore = () => {
  removeKey(globalThis.sessionStorage);
  removeKey(globalThis.localStorage);
};`,
    `  writeJson(globalThis.sessionStorage, json);
  writeJson(globalThis.localStorage, json);
  notifyExtensionWorker('TIMER_SYNC', payload);
};

export const clearTimerSessionStore = () => {
  removeKey(globalThis.sessionStorage);
  removeKey(globalThis.localStorage);
  notifyExtensionWorker('TIMER_CLEAR', null);
};`,
  );
  return out;
});

patch('js/persistStorage.js', (src) => {
  if (src.includes("chrome.runtime?.id) return false")) return src;
  let out = src.replace(
    `export const shouldShowPersistHint = (ua, opts = {}) => {
  if (isPersistHintDismissed()) return false;`,
    `export const shouldShowPersistHint = (ua, opts = {}) => {
  try {
    if (typeof chrome !== 'undefined' && chrome.runtime?.id) return false;
  } catch {
    /* ignore */
  }
  if (isPersistHintDismissed()) return false;`,
  );
  out = out.replace(
    `export const shouldShowInstallHint = () => {
  if (isInstallHintDismissed()) return false;`,
    `export const shouldShowInstallHint = () => {
  try {
    if (typeof chrome !== 'undefined' && chrome.runtime?.id) return false;
  } catch {
    /* ignore */
  }
  if (isInstallHintDismissed()) return false;`,
  );
  return out;
});

patch('js/app.js', (src) => {
  let out = src;
  if (!out.includes("from './extConfig.js'")) {
    out = out.replace(
      `import {
  readTimerSession,
  writeTimerSession,
  clearTimerSessionStore,
  interpretRestore,
} from './timerSession.js';`,
      `import {
  readTimerSession,
  writeTimerSession,
  clearTimerSessionStore,
  interpretRestore,
  setAlertPrefsProvider,
} from './timerSession.js';
import {
  LAST_SCENE_KEY,
  NTP_ENABLED_KEY,
  OPEN_WEEKLY_KEY,
  PENDING_AGAIN_KEY,
  PENDING_START_KEY,
  SITE_ORIGIN,
} from './extConfig.js';
import { alertWizardCopy } from './extCopy.js';
import { applyStoreShot, readShotId } from './extShot.js';`,
    );
  } else if (!out.includes('PENDING_START_KEY')) {
    out = out.replace(
      /import \{[^}]*SITE_ORIGIN[^}]*\} from '\.\/extConfig\.js';/,
      `import {
  LAST_SCENE_KEY,
  NTP_ENABLED_KEY,
  OPEN_WEEKLY_KEY,
  PENDING_AGAIN_KEY,
  PENDING_START_KEY,
  SITE_ORIGIN,
} from './extConfig.js';`,
    );
  }
  if (!out.includes("from './extCopy.js'")) {
    out = out.replace(
      /import \{[\s\S]*?\} from '\.\/extConfig\.js';/,
      (block) => `${block}
import { alertWizardCopy } from './extCopy.js';
import { applyStoreShot, readShotId } from './extShot.js';`,
    );
  }
  if (!out.includes('consumePendingAgain')) {
    out = out.replace(
      "import { applyStoreShot, readShotId } from './extShot.js';\n",
      `import { applyStoreShot, readShotId } from './extShot.js';

const extMsg = (key) => {
  try {
    if (typeof chrome !== 'undefined' && chrome.i18n?.getMessage) {
      return chrome.i18n.getMessage(key) || '';
    }
  } catch {
    /* ignore */
  }
  return '';
};

/** Notification「再来」sets this flag in the service worker before opening the panel. */
const consumePendingAgain = async () => {
  try {
    if (typeof chrome === 'undefined' || !chrome.storage?.local) return false;
    const bag = await chrome.storage.local.get(PENDING_AGAIN_KEY);
    if (!bag[PENDING_AGAIN_KEY]) return false;
    await chrome.storage.local.remove(PENDING_AGAIN_KEY);
    return true;
  } catch {
    return false;
  }
};

/** Command / context menu: \`'toilet' | 'current' | null\`. */
const consumePendingStart = async () => {
  try {
    if (typeof chrome === 'undefined' || !chrome.storage?.local) return null;
    const bag = await chrome.storage.local.get(PENDING_START_KEY);
    const mode = bag[PENDING_START_KEY];
    if (mode !== 'toilet' && mode !== 'current') return null;
    await chrome.storage.local.remove(PENDING_START_KEY);
    return mode;
  } catch {
    return null;
  }
};

const consumeOpenWeekly = async () => {
  try {
    if (typeof chrome === 'undefined' || !chrome.storage?.local) return false;
    const bag = await chrome.storage.local.get(OPEN_WEEKLY_KEY);
    if (!bag[OPEN_WEEKLY_KEY]) return false;
    await chrome.storage.local.remove(OPEN_WEEKLY_KEY);
    return true;
  } catch {
    return false;
  }
};

const readLastSceneId = async () => {
  try {
    if (typeof chrome === 'undefined' || !chrome.storage?.local) return '';
    const bag = await chrome.storage.local.get(LAST_SCENE_KEY);
    return String(bag[LAST_SCENE_KEY] || '');
  } catch {
    return '';
  }
};

const readNtpEnabled = async () => {
  try {
    if (typeof chrome === 'undefined' || !chrome.storage?.local) return false;
    const bag = await chrome.storage.local.get(NTP_ENABLED_KEY);
    return bag[NTP_ENABLED_KEY] === true;
  } catch {
    return false;
  }
};

const writeNtpEnabled = async (on) => {
  try {
    if (typeof chrome === 'undefined' || !chrome.storage?.local) return;
    await chrome.storage.local.set({ [NTP_ENABLED_KEY]: !!on });
  } catch {
    /* ignore */
  }
};

`,
    );
  } else if (!out.includes('consumePendingStart')) {
    out = out.replace(
      `const consumePendingAgain = async () => {
  try {
    if (typeof chrome === 'undefined' || !chrome.storage?.local) return false;
    const bag = await chrome.storage.local.get(PENDING_AGAIN_KEY);
    if (!bag[PENDING_AGAIN_KEY]) return false;
    await chrome.storage.local.remove(PENDING_AGAIN_KEY);
    return true;
  } catch {
    return false;
  }
};
`,
      `const consumePendingAgain = async () => {
  try {
    if (typeof chrome === 'undefined' || !chrome.storage?.local) return false;
    const bag = await chrome.storage.local.get(PENDING_AGAIN_KEY);
    if (!bag[PENDING_AGAIN_KEY]) return false;
    await chrome.storage.local.remove(PENDING_AGAIN_KEY);
    return true;
  } catch {
    return false;
  }
};

/** Command / context menu: \`'toilet' | 'current' | null\`. */
const consumePendingStart = async () => {
  try {
    if (typeof chrome === 'undefined' || !chrome.storage?.local) return null;
    const bag = await chrome.storage.local.get(PENDING_START_KEY);
    const mode = bag[PENDING_START_KEY];
    if (mode !== 'toilet' && mode !== 'current') return null;
    await chrome.storage.local.remove(PENDING_START_KEY);
    return mode;
  } catch {
    return null;
  }
};

const consumeOpenWeekly = async () => {
  try {
    if (typeof chrome === 'undefined' || !chrome.storage?.local) return false;
    const bag = await chrome.storage.local.get(OPEN_WEEKLY_KEY);
    if (!bag[OPEN_WEEKLY_KEY]) return false;
    await chrome.storage.local.remove(OPEN_WEEKLY_KEY);
    return true;
  } catch {
    return false;
  }
};

const readLastSceneId = async () => {
  try {
    if (typeof chrome === 'undefined' || !chrome.storage?.local) return '';
    const bag = await chrome.storage.local.get(LAST_SCENE_KEY);
    return String(bag[LAST_SCENE_KEY] || '');
  } catch {
    return '';
  }
};

const readNtpEnabled = async () => {
  try {
    if (typeof chrome === 'undefined' || !chrome.storage?.local) return false;
    const bag = await chrome.storage.local.get(NTP_ENABLED_KEY);
    return bag[NTP_ENABLED_KEY] === true;
  } catch {
    return false;
  }
};

const writeNtpEnabled = async (on) => {
  try {
    if (typeof chrome === 'undefined' || !chrome.storage?.local) return;
    await chrome.storage.local.set({ [NTP_ENABLED_KEY]: !!on });
  } catch {
    /* ignore */
  }
};
`,
    );
  }
  if (!out.includes('weeklyReportBtn')) {
    out = out.replace(
      "const footnote = document.querySelector('#footnote');\n",
      `const footnote = document.querySelector('#footnote');
const weeklyReportBtn = document.querySelector('#weeklyReportBtn');
const extNtpSectionTitle = document.querySelector('#extNtpSectionTitle');
const extNtpEnabledLabel = document.querySelector('#extNtpEnabledLabel');
const extNtpEnabledToggle = document.querySelector('#extNtpEnabledToggle');
`,
    );
  }
  if (!out.includes('handleExtStartScene')) {
    out = out.replace(
      `const setPreset = (min, sceneId = null) => {
  if (!Number.isFinite(min) || min <= 0 || running) return;
  totalMs = min * 60 * 1000;
  activeScene = sceneId;
  syncSceneUi();
  reset();
  // Idle preset after reset: keep a lightweight session so scene survives same-tab return.
  persistTimerSession();
};
`,
      `const setPreset = (min, sceneId = null) => {
  if (!Number.isFinite(min) || min <= 0 || running) return;
  totalMs = min * 60 * 1000;
  activeScene = sceneId;
  syncSceneUi();
  reset();
  // Idle preset after reset: keep a lightweight session so scene survives same-tab return.
  persistTimerSession();
};

/**
 * Start from toolbar command / context menu / NTP (mirrors side-panel「开始」).
 * @param {'toilet' | 'current'} mode
 */
const handleExtStartScene = async (mode) => {
  if (running) return;
  if (mode === 'toilet') {
    setPreset(5, 'toilet');
    start();
    return;
  }
  if (!activeScene) {
    const lastId = await readLastSceneId();
    const builtIn = lastId ? findBuiltInScene(lastId) : null;
    const custom = !builtIn && lastId ? getCustomScene(lastId) : null;
    if (builtIn) setPreset(builtIn.min, builtIn.id);
    else if (custom) setPreset(custom.min, custom.id);
    else setPreset(5, 'toilet');
  }
  start();
};

const openWeeklyReport = () => {
  setAnalysisOpen(true);
};
`,
    );
  }
  if (!out.includes('extNtpSectionTitle')) {
    out = out.replace(
      `  if (localBackupImportLabel) localBackupImportLabel.textContent = tr('localBackupImport');
  else if (localBackupImportBtn) localBackupImportBtn.textContent = tr('localBackupImport');
  syncPersistHintI18n();`,
      `  if (localBackupImportLabel) localBackupImportLabel.textContent = tr('localBackupImport');
  else if (localBackupImportBtn) localBackupImportBtn.textContent = tr('localBackupImport');
  if (extNtpSectionTitle) {
    extNtpSectionTitle.textContent = extMsg('ntpEnabledLabel') || 'New tab widget';
  }
  if (extNtpEnabledLabel) {
    extNtpEnabledLabel.textContent = extMsg('ntpEnabledLabel') || 'New tab widget';
  }
  if (weeklyReportBtn) {
    weeklyReportBtn.textContent = extMsg('footerWeekly') || tr('weekInsightTitle') || 'Weekly';
  }
  syncPersistHintI18n();`,
    );
  }
  if (!out.includes('pendingStart && !running')) {
    out = out.replace(
      `  const privacyOk = await ensurePrivacyAccepted();
  if (!privacyOk) return;

  // URL ?scene= / ?sec= / ?start= win over a previous same-tab session.`,
      `  const privacyOk = await ensurePrivacyAccepted();
  if (!privacyOk) return;

  const wantAgain = await consumePendingAgain();
  const pendingStart = await consumePendingStart();
  const wantWeekly = await consumeOpenWeekly();

  // URL ?scene= / ?sec= / ?start= win over a previous same-tab session.`,
    );
    out = out.replace(
      `  } else {
    applyBootPreset();
  }
  syncAmbientUi();`,
      `  } else {
    applyBootPreset();
  }
  if (wantAgain && !running) {
    start();
  } else if (pendingStart && !running) {
    await handleExtStartScene(pendingStart);
  }
  if (extNtpEnabledToggle instanceof HTMLInputElement) {
    extNtpEnabledToggle.checked = await readNtpEnabled();
  }
  if (wantWeekly) openWeeklyReport();
  syncAmbientUi();`,
    );
    // Upgrade older wantAgain-only patch.
    out = out.replace(
      `  if (wantAgain && !running) {
    start();
  }
  syncAmbientUi();`,
      `  if (wantAgain && !running) {
    start();
  } else if (pendingStart && !running) {
    await handleExtStartScene(pendingStart);
  }
  if (extNtpEnabledToggle instanceof HTMLInputElement) {
    extNtpEnabledToggle.checked = await readNtpEnabled();
  }
  if (wantWeekly) openWeeklyReport();
  syncAmbientUi();`,
    );
  }
  if (!out.includes('weeklyReportBtn?.addEventListener')) {
    out = out.replace(
      `settingsClose?.addEventListener('click', () => setSettingsOpen(false));
`,
      `settingsClose?.addEventListener('click', () => setSettingsOpen(false));

weeklyReportBtn?.addEventListener('click', () => {
  openWeeklyReport();
});

extNtpEnabledToggle?.addEventListener('change', () => {
  if (!(extNtpEnabledToggle instanceof HTMLInputElement)) return;
  void writeNtpEnabled(extNtpEnabledToggle.checked);
});

try {
  if (typeof chrome !== 'undefined' && chrome.runtime?.onMessage) {
    chrome.runtime.onMessage.addListener((message) => {
      if (!message || typeof message !== 'object') return;
      if (message.type === 'EXT_START_SCENE') {
        const mode = message.mode === 'current' ? 'current' : 'toilet';
        void (async () => {
          await chrome.storage.local.remove(PENDING_START_KEY).catch(() => {});
          if (!running) await handleExtStartScene(mode);
        })();
      }
    });
  }
  if (typeof chrome !== 'undefined' && chrome.storage?.onChanged) {
    chrome.storage.onChanged.addListener((changes, area) => {
      if (area !== 'local') return;
      if (changes[OPEN_WEEKLY_KEY]?.newValue) {
        void chrome.storage.local.remove(OPEN_WEEKLY_KEY).catch(() => {});
        openWeeklyReport();
      }
    });
  }
} catch {
  /* ignore */
}
`,
    );
  }

  if (!out.includes('setAlertPrefsProvider(() =>')) {
    out = out.replace(
      `let notifyAsked = false;
let needAlertOnVisible = false;

const persistTimerSession = () => {`,
      `let notifyAsked = false;
let needAlertOnVisible = false;

setAlertPrefsProvider(() => {
  const alerts = p0.resolveFinishAlerts(prefs);
  const mins = Math.max(1, Math.round(totalMs / 60_000));
  let scene = tr('brandTitle');
  if (activeScene) {
    const builtIn = findBuiltInScene(activeScene);
    if (builtIn) scene = tr(builtIn.titleKey);
    else {
      const custom = getCustomScene(activeScene);
      if (custom) scene = custom.name;
    }
  }
  const vars = { n: String(mins), scene };
  return {
    withTone: !!alerts.withTone,
    withNotify: !!alerts.withNotify,
    withVibrate: !!alerts.withVibrate,
    warnMinute: prefs.getWarnMinute(),
    notifyTitle: tr('notifyTitle', vars),
    notifyBody: notifyBodyText(vars),
  };
});

const persistTimerSession = () => {`,
    );
  }
  out = out.replace(
    "dailyTipEl.href = `/knowledge/${tip.slug}.html`;",
    `dailyTipEl.href = \`\${SITE_ORIGIN}/knowledge/\${tip.slug}.html\`;
  dailyTipEl.target = '_blank';
  dailyTipEl.rel = 'noopener noreferrer';`,
  );
  out = out.replace(
    `    const links = [
      { href: 'knowledge.html', label: pack.footerKnowledge || '如厕小知识' },
      { href: 'download.html', label: pack.downloadLabel || '下载 App' },
      { href: 'privacy.html', label: pack.footerPrivacy },
      { href: 'terms.html', label: pack.footerTerms },
      { href: 'faq.html', label: pack.footerFaq },
      { href: 'about.html', label: pack.aboutLabel },
    ];
    const frag = document.createDocumentFragment();
    links.forEach((item) => {
      frag.appendChild(
        Object.assign(document.createElement('a'), {
          href: item.href,
          textContent: item.label,
        }),
      );
    });`,
    `    const links = [
      { href: \`\${SITE_ORIGIN}/knowledge.html\`, label: pack.footerKnowledge || '如厕小知识' },
      { href: \`\${SITE_ORIGIN}/download.html\`, label: pack.downloadLabel || '下载 App' },
      { href: \`\${SITE_ORIGIN}/privacy.html\`, label: pack.footerPrivacy },
      { href: \`\${SITE_ORIGIN}/terms.html\`, label: pack.footerTerms },
      { href: \`\${SITE_ORIGIN}/faq.html\`, label: pack.footerFaq },
      { href: \`\${SITE_ORIGIN}/about.html\`, label: pack.aboutLabel },
    ];
    const frag = document.createDocumentFragment();
    links.forEach((item) => {
      const a = Object.assign(document.createElement('a'), {
        href: item.href,
        textContent: item.label,
        target: '_blank',
        rel: 'noopener noreferrer',
      });
      frag.appendChild(a);
    });`,
  );
  out = out.replace(
    "  // Keep document LTR so chrome matches other locales; Arabic text uses CSS islands.\n  document.documentElement.dir = 'ltr';\n  document.documentElement.dataset.script = pack.dir === 'rtl' ? 'rtl' : 'ltr';",
    "  document.documentElement.dir = 'ltr';\n  document.documentElement.dataset.script = 'ltr';",
  );
  if (!out.includes('alertWizardCopy(locale)')) {
    out = out.replace(
      `const syncAlertWizardI18n = () => {
  if (alertWizardTitle) alertWizardTitle.textContent = tr('alertWizardTitle');
  if (alertWizardStep1) alertWizardStep1.textContent = tr('alertWizardStep1');
  if (alertWizardStep2) alertWizardStep2.textContent = tr('alertWizardStep2');
  if (alertWizardStep3) alertWizardStep3.textContent = tr('alertWizardStep3');
  if (alertWizardStep4) alertWizardStep4.textContent = tr('alertWizardStep4');
  if (alertWizardDismiss) alertWizardDismiss.textContent = tr('alertWizardDismiss');
};`,
      `const syncAlertWizardI18n = () => {
  const ext = alertWizardCopy(locale);
  if (alertWizardTitle) alertWizardTitle.textContent = ext.alertWizardTitle;
  if (alertWizardStep1) alertWizardStep1.textContent = ext.alertWizardStep1;
  if (alertWizardStep2) alertWizardStep2.textContent = ext.alertWizardStep2;
  if (alertWizardStep3) alertWizardStep3.textContent = ext.alertWizardStep3;
  if (alertWizardStep4) alertWizardStep4.textContent = ext.alertWizardStep4;
  if (alertWizardDismiss) alertWizardDismiss.textContent = tr('alertWizardDismiss');
};`,
    );
  }
  if (out.includes("event.returnValue = ''")) {
    out = out.replace(
      /window\.addEventListener\('beforeunload', \(event\) => \{[\s\S]*?\}\);/,
      `window.addEventListener('beforeunload', () => {
  // Side panel close should not show a leave prompt; still persist the session.
  persistTimerSession();
});`,
    );
  }
  // Drop PWA beforeinstallprompt wiring (extension is already installed).
  out = out.replace(
    /window\.addEventListener\('beforeinstallprompt', \(event\) => \{[\s\S]*?\}\);\n?/,
    '',
  );
  out = out.replace(/\n\s*captureInstallPrompt,/, '');
  if (!out.includes('readShotId()')) {
    out = out.replace(
      `  stripBootQueryParams();
  if (prefs.getStorageMode() === 'cloud') {
    void cloudSync.syncNow({`,
      `  stripBootQueryParams();
  const shotId = readShotId();
  if (shotId) {
    applyStoreShot(shotId, {
      scenes: SCENES,
      setTotalMs: (ms) => { totalMs = ms; },
      setActiveScene: (id) => { activeScene = id; },
      syncSceneUi,
      setRunning: (v) => { running = v; },
      setFinished: (v) => { finished = v; },
      setInOvertime: (v) => { inOvertime = v; },
      setRemainMs: (ms) => { remainMs = ms; },
      setEndAt: (ms) => { endAt = ms; },
      setOvertimeAt: (ms) => { overtimeAt = ms; },
      setOvertimeMs: (ms) => { overtimeMs = ms; },
      setWarnMinuteFired: (v) => { warnMinuteFired = v; },
      scheduleTick,
      setRecordsOpen,
      setAnalysisOpen,
      setCustomScenesOpen,
      setSettingsOpen,
      setSceneListOpen,
      render,
      renderDailyStats,
      privacyGate,
    });
  } else if (prefs.getStorageMode() === 'cloud') {
    void cloudSync.syncNow({`,
    );
    if (!out.includes('shotIdEarly')) {
      out = out.replace(
        `void (async () => {
  await ensureLocale(locale);`,
        `void (async () => {
  const shotIdEarly = readShotId();
  if (shotIdEarly) {
    try {
      localStorage.setItem('5min.privacy_accepted', '1');
    } catch {
      /* ignore */
    }
  }
  await ensureLocale(locale);`,
      );
    }
  }
  if (!out.includes('Request optional host permission in this user gesture')) {
    out = out.replace(
      `storageModeSelect?.addEventListener('change', () => {
  void (async () => {
    const next = storageModeSelect.value === 'cloud' ? 'cloud' : 'local';
    if (next === prefs.getStorageMode()) return;
    if (next === 'cloud') {
      if (!(await showConfirm(tr('storageCloudConfirm')))) {
        storageModeSelect.value = 'local';
        return;
      }`,
      `storageModeSelect?.addEventListener('change', () => {
  void (async () => {
    const next = storageModeSelect.value === 'cloud' ? 'cloud' : 'local';
    if (next === prefs.getStorageMode()) return;
    if (next === 'cloud') {
      // Request optional host permission in this user gesture (before confirm await).
      if (!(await cloudSync.ensureCloudHostPermission())) {
        storageModeSelect.value = 'local';
        setStorageStatus(tr('storageSyncFail'));
        return;
      }
      if (!(await showConfirm(tr('storageCloudConfirm')))) {
        storageModeSelect.value = 'local';
        return;
      }`,
    );
    out = out.replace(
      `storageRestoreBtn?.addEventListener('click', () => {
  void (async () => {
    const raw = storageRestoreInput?.value || '';
    if (!prefs.parseRecoveryCode(raw)) {
      setStorageStatus(tr('storageRestoreInvalid'));
      return;
    }
    setStorageStatus(tr('storageSyncing'));`,
      `storageRestoreBtn?.addEventListener('click', () => {
  void (async () => {
    const raw = storageRestoreInput?.value || '';
    if (!prefs.parseRecoveryCode(raw)) {
      setStorageStatus(tr('storageRestoreInvalid'));
      return;
    }
    if (!(await cloudSync.ensureCloudHostPermission())) {
      setStorageStatus(tr('storageSyncFail'));
      return;
    }
    setStorageStatus(tr('storageSyncing'));`,
    );
  }
  return out;
});

patch('index.html', (src) => {
  let out = src;
  // Drop web-only SEO / PWA head block if still present.
  out = out.replace(
    /<meta name="theme-color"[\s\S]*?<\/script>\n\n<\/head>/,
    `<meta name="theme-color" content="#eef6f1">
<meta name="format-detection" content="telephone=no">
<title>如厕计时器</title>
<meta name="description" content="如厕计时器：如厕倒计时与习惯提醒。默认「如厕 · 5 分钟」。官网 https://5min.chat。仅供习惯提醒。">
<link rel="stylesheet" href="css/tokens.css">
<link rel="stylesheet" href="css/fonts.css">
<link rel="stylesheet" href="css/app.css">
<link rel="stylesheet" href="css/extension.css">
<link rel="icon" href="favicon.ico" sizes="any">
<link rel="icon" type="image/png" sizes="32x32" href="img/favicon-32.png">
</head>`,
  );
  if (!out.includes('css/extension.css')) {
    out = out.replace(
      '<link rel="stylesheet" href="css/app.css">',
      '<link rel="stylesheet" href="css/app.css">\n<link rel="stylesheet" href="css/extension.css">',
    );
  }
  out = out.replace(
    'href="/knowledge.html"',
    'href="https://5min.chat/knowledge.html" target="_blank" rel="noopener noreferrer"',
  );
  out = out.replace(
    'href="privacy.html"',
    'href="https://5min.chat/privacy.html"',
  );
  out = out.replace(
    'href="terms.html"',
    'href="https://5min.chat/terms.html"',
  );
  out = out.replace(/<link rel="manifest"[^>]*>\n?/, '');
  // PWA install / iOS persist coaching — not applicable to an installed side panel.
  out = out.replace(
    /\s*<aside class="install-hint"[\s\S]*?<\/aside>\s*<aside class="persist-hint"[\s\S]*?<\/aside>\n?/,
    '\n',
  );
  out = out.replace(/\s*<aside class="install-hint"[\s\S]*?<\/aside>\n?/, '\n');
  out = out.replace(/\s*<aside class="persist-hint"[\s\S]*?<\/aside>\n?/, '\n');
  if (out.includes('蜀ICP备') || out.includes('class="beian"')) {
    out = out.replace(
      / <footer class="site-foot">[\s\S]*?<\/footer>/,
      ` <footer class="site-foot">
 <p class="footnote" id="footnote"></p>
 <p class="ext-foot-links">
 <button type="button" class="ext-foot-link" id="weeklyReportBtn"></button>
 <span class="ext-foot-sep" aria-hidden="true">·</span>
 <a href="https://5min.chat/" target="_blank" rel="noopener noreferrer">5min.chat</a>
 </p>
 </footer>`,
    );
  }
  if (!out.includes('id="weeklyReportBtn"')) {
    out = out.replace(
      / <footer class="site-foot">[\s\S]*?<\/footer>/,
      ` <footer class="site-foot">
 <p class="footnote" id="footnote"></p>
 <p class="ext-foot-links">
 <button type="button" class="ext-foot-link" id="weeklyReportBtn"></button>
 <span class="ext-foot-sep" aria-hidden="true">·</span>
 <a href="https://5min.chat/" target="_blank" rel="noopener noreferrer">5min.chat</a>
 </p>
 </footer>`,
    );
  }
  if (!out.includes('id="extNtpEnabledToggle"')) {
    out = out.replace(
      ` <p class="sheet-hint" id="localBackupStatus" hidden role="status" aria-live="polite"></p>
 </div>
 </section>
 </div>
 </div>
</div>
`,
      ` <p class="sheet-hint" id="localBackupStatus" hidden role="status" aria-live="polite"></p>
 </div>
 </section>

 <section class="settings-section" aria-labelledby="extNtpSectionTitle">
 <h3 class="settings-section-title" id="extNtpSectionTitle"></h3>
 <div class="settings-group">
 <label class="settings-row settings-toggle">
 <span class="settings-label" id="extNtpEnabledLabel"></span>
 <input type="checkbox" id="extNtpEnabledToggle">
 </label>
 </div>
 </section>
 </div>
 </div>
</div>
`,
    );
  }
  return out;
});

const KEEP_SCENE_PROFILES = new Set(['default', 'zh-CN', 'zh-TW', 'en']);
const sceneProfilesPath = join(root, 'js', 'scene-profiles-data.js');
const sceneProfilesSrc = readFileSync(sceneProfilesPath, 'utf8');
const sceneProfilesMatch = sceneProfilesSrc.match(/export default (\{[\s\S]*\});?\s*$/);
if (!sceneProfilesMatch) {
  console.error('scene-profiles-data.js: unable to parse export default');
  process.exit(1);
}
const sceneProfiles = JSON.parse(sceneProfilesMatch[1]);
const trimmedProfiles = {};
for (const key of KEEP_SCENE_PROFILES) {
  if (sceneProfiles[key]) trimmedProfiles[key] = sceneProfiles[key];
}
writeFileSync(
  sceneProfilesPath,
  `/** Auto-generated by scripts/export-shared.mjs — do not edit by hand. */\nexport default ${JSON.stringify(trimmedProfiles, null, 2)};\n`,
);

const cssPath = join(root, 'css', 'app.css');
let css = readFileSync(cssPath, 'utf8');
css = css.replace(/\n\s*\/\* 藏文：[\s\S]*?html\[lang="ko"\] select\{[\s\S]*?\n  \}\n/, '\n');
css = css.replace(/\n\s*\/\*\n\s*\* 阿拉伯文：[\s\S]*?html\[lang="ar"\] \.settings-drawer-toggle\[aria-expanded="true"\] \.settings-drawer-chevron\{\n\s*transform:rotate\(-90deg\);\n  \}\n/, '\n');
css = css.replace(/\n\s*html\[lang="ar"\] \.confirm-message,[\s\S]*?unicode-bidi:plaintext;\n  \}\n/, '\n');
css = css.replace(/\n\s*html\[lang="ar"\] \.privacy-title,[\s\S]*?unicode-bidi:plaintext;\n  \}\n/, '\n');
css = css.replace(/\n\s*html\[lang="ar"\] \.sheet-title,[\s\S]*?text-align:center;\n  \}\n/, '\n');
if (/html\[lang="(?:ar|bo|ko)"\]/.test(css)) {
  console.error('app.css still contains unused locale selectors');
  process.exit(1);
}
writeFileSync(cssPath, css);

// Keep chrome-owned boot.js (do not copy web boot).
writeFileSync(
  join(root, 'js', 'boot.js'),
  `/**
 * Copyright 2026 MA HONG
 * Licensed under the Apache License, Version 2.0
 *
 * Extension boot marker (MV3 service worker owns alarms; no web SW).
 */

document.documentElement.dataset.platform = 'chrome-extension';
`,
);

console.log('synced from 5min-web/public and re-applied Chrome patches');
