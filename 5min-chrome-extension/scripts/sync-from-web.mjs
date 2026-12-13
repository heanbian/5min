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
cpSync(join(webPublic, 'js', 'i18n'), join(root, 'js', 'i18n'), { recursive: true });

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
import { PENDING_AGAIN_KEY, SITE_ORIGIN } from './extConfig.js';
import { alertWizardCopy } from './extCopy.js';
import { applyStoreShot, readShotId } from './extShot.js';`,
    );
  } else if (!out.includes('PENDING_AGAIN_KEY')) {
    out = out.replace(
      "import { SITE_ORIGIN } from './extConfig.js';",
      "import { PENDING_AGAIN_KEY, SITE_ORIGIN } from './extConfig.js';",
    );
  }
  if (!out.includes("from './extCopy.js'")) {
    out = out.replace(
      "import { PENDING_AGAIN_KEY, SITE_ORIGIN } from './extConfig.js';",
      `import { PENDING_AGAIN_KEY, SITE_ORIGIN } from './extConfig.js';
import { alertWizardCopy } from './extCopy.js';
import { applyStoreShot, readShotId } from './extShot.js';`,
    );
  }
  if (!out.includes('consumePendingAgain')) {
    out = out.replace(
      "import { applyStoreShot, readShotId } from './extShot.js';\n",
      `import { applyStoreShot, readShotId } from './extShot.js';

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

`,
    );
  }
  if (!out.includes('wantAgain && !running')) {
    out = out.replace(
      `  const privacyOk = await ensurePrivacyAccepted();
  if (!privacyOk) return;

  // URL ?scene= / ?sec= / ?start= win over a previous same-tab session.`,
      `  const privacyOk = await ensurePrivacyAccepted();
  if (!privacyOk) return;

  const wantAgain = await consumePendingAgain();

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
  }
  syncAmbientUi();`,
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
 <p class="ext-site-link">
 <a href="https://5min.chat/" target="_blank" rel="noopener noreferrer">5min.chat</a>
 </p>
 </footer>`,
    );
  }
  return out;
});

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
