/**
 * Copyright 2026 学记宝 / xuejibao.com
 * Licensed under the Apache License, Version 2.0
 *
 * Request durable origin storage; detect iOS Safari ITP risk;
 * privacy first-run + install coaching helpers.
 */

const PERSIST_HINT_KEY = '5min.persist_hint_dismissed';
const ALERT_WIZARD_KEY = '5min.alert_wizard_dismissed_at';
const ALERT_WIZARD_DENIED_MS = 24 * 60 * 60 * 1000;
const PRIVACY_KEY = '5min.privacy_accepted';
const INSTALL_HINT_KEY = '5min.install_hint_dismissed';

/** @type {BeforeInstallPromptEvent | null} */
let deferredInstallPrompt = null;

const lsGet = (key) => {
  try {
    return localStorage.getItem(key);
  } catch {
    return null;
  }
};

const lsSet = (key, value) => {
  try {
    localStorage.setItem(key, value);
  } catch {
    /* ignore */
  }
};

export const isIosSafariLike = (ua = '', opts = {}) => {
  const agent = String(ua || '');
  const standAlone = !!opts.standalone;
  const maxTouch = Number(opts.maxTouchPoints) || 0;
  const platform = String(opts.platform || '');
  const iPhone = /iPhone|iPod/i.test(agent);
  const iPad = /iPad/i.test(agent) || (platform === 'MacIntel' && maxTouch > 1);
  if (!iPhone && !iPad) return false;
  if (/CriOS|FxiOS|EdgiOS|OPiOS|YaBrowser/i.test(agent)) return false;
  return !standAlone;
};

export const isStandaloneDisplay = () => {
  try {
    if (typeof navigator !== 'undefined' && navigator.standalone === true) return true;
  } catch {
    /* ignore */
  }
  try {
    if (typeof globalThis.matchMedia === 'function' && globalThis.matchMedia('(display-mode: standalone)').matches) {
      return true;
    }
  } catch {
    /* ignore */
  }
  return false;
};

export const isPersistHintDismissed = () => {
  const v = lsGet(PERSIST_HINT_KEY);
  return v === '1' || v === 'true';
};

export const dismissPersistHint = () => {
  lsSet(PERSIST_HINT_KEY, '1');
};

/**
 * Show iOS Safari hint when records live only in scriptable storage that ITP may drop.
 */
export const shouldShowPersistHint = (ua, opts = {}) => {
  try {
    if (typeof chrome !== 'undefined' && chrome.runtime?.id) return false;
  } catch {
    /* ignore */
  }
  if (isPersistHintDismissed()) return false;
  if (isStandaloneDisplay()) return false;
  return isIosSafariLike(ua, opts);
};

export const getAlertWizardDismissedAt = () => {
  const n = Number(lsGet(ALERT_WIZARD_KEY) || '');
  return Number.isFinite(n) && n > 0 ? n : 0;
};

export const dismissAlertWizard = (now = Date.now()) => {
  lsSet(ALERT_WIZARD_KEY, String(now));
};

/**
 * Show after Start when notifications are denied, or once if still undecided.
 * Skip when permission is already granted.
 * @param {{ permission?: string, now?: number }} [opts]
 */
export const shouldShowAlertWizard = (opts = {}) => {
  const permission = String(opts.permission || '');
  const now = Number(opts.now) || Date.now();
  if (permission === 'granted') return false;
  const dismissedAt = getAlertWizardDismissedAt();
  if (permission === 'denied') {
    if (!dismissedAt) return true;
    return now - dismissedAt >= ALERT_WIZARD_DENIED_MS;
  }
  return !dismissedAt;
};

export const isPrivacyAccepted = () => {
  const v = lsGet(PRIVACY_KEY);
  return v === '1' || v === 'true';
};

export const acceptPrivacy = () => {
  lsSet(PRIVACY_KEY, '1');
};

export const isInstallHintDismissed = () => {
  const v = lsGet(INSTALL_HINT_KEY);
  return v === '1' || v === 'true';
};

export const dismissInstallHint = () => {
  lsSet(INSTALL_HINT_KEY, '1');
};

/**
 * Capture Chromium beforeinstallprompt for later Install CTA.
 * @param {Event} event
 */
export const captureInstallPrompt = (event) => {
  try {
    event.preventDefault();
  } catch {
    /* ignore */
  }
  deferredInstallPrompt = /** @type {BeforeInstallPromptEvent} */ (event);
};

export const hasDeferredInstallPrompt = () => !!deferredInstallPrompt;

/**
 * Show install coaching when a deferred prompt exists and not standalone.
 */
export const shouldShowInstallHint = () => {
  // Chrome extension ships as an installed side panel — never coach PWA install.
  try {
    if (typeof chrome !== 'undefined' && chrome.runtime?.id) return false;
  } catch {
    /* ignore */
  }
  if (isInstallHintDismissed()) return false;
  if (isStandaloneDisplay()) return false;
  return hasDeferredInstallPrompt();
};

/**
 * @returns {Promise<'accepted' | 'dismissed' | 'unavailable'>}
 */
export const promptInstall = async () => {
  const ev = deferredInstallPrompt;
  if (!ev || typeof ev.prompt !== 'function') return 'unavailable';
  deferredInstallPrompt = null;
  try {
    await ev.prompt();
    const choice = await ev.userChoice;
    const outcome = choice && choice.outcome === 'accepted' ? 'accepted' : 'dismissed';
    if (outcome === 'accepted') dismissInstallHint();
    return outcome;
  } catch {
    return 'unavailable';
  }
};

/** Best-effort; browsers may ignore without engagement. */
export const requestPersistentStorage = async () => {
  try {
    const storage = navigator.storage;
    if (!storage || typeof storage.persist !== 'function') return false;
    if (typeof storage.persisted === 'function') {
      const already = await storage.persisted();
      if (already) return true;
    }
    return !!(await storage.persist());
  } catch {
    return false;
  }
};
