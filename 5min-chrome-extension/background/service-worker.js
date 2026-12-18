/**
 * Copyright 2026 MA HONG
 * Licensed under the Apache License, Version 2.0
 *
 * MV3 service worker: side panel entry, chrome.alarms + notifications when UI closed.
 * Toolbar badge: running (minutes / green) · overtime/done (!) / red · idle (· / muted).
 * Commands + action context menu can start a scene without opening the panel first.
 */

import {
  ALARM_BADGE,
  ALARM_FINISH,
  ALARM_WARN,
  EXT_ALERT_PREFS_KEY,
  LAST_SCENE_KEY,
  PENDING_AGAIN_KEY,
  PENDING_START_KEY,
  TIMER_SESSION_STORAGE_KEY,
  UNINSTALL_URL,
} from '../js/extConfig.js';

const OFFSCREEN_URL = 'offscreen/offscreen.html';
const NOTIFY_FINISH_ID = '5min-finish';
const NOTIFY_WARN_ID = '5min-warn';
const BADGE_DONE = '!';
/** Soft idle mark — empty badge text hides the color chip entirely. */
const BADGE_IDLE = '·';
const BADGE_COLOR_RUN = '#2f9a68';
const BADGE_COLOR_DONE = '#d2554a';
const BADGE_COLOR_IDLE = '#7a8f9c';

const MENU_START_TOILET = 'start-toilet';
const MENU_START_CURRENT = 'start-current';
const CMD_START_TOILET = 'start-toilet';
const CMD_START_CURRENT = 'start-current';

const armSidePanelBehavior = () => {
  void chrome.sidePanel.setPanelBehavior({ openPanelOnActionClick: true }).catch(() => {});
};

const armUninstallUrl = () => {
  try {
    void chrome.runtime.setUninstallURL(UNINSTALL_URL);
  } catch {
    /* ignore */
  }
};

const armContextMenus = () => {
  if (!chrome.contextMenus?.create) return;
  const recreate = () => {
    chrome.contextMenus.removeAll(() => {
      try {
        chrome.contextMenus.create({
          id: MENU_START_TOILET,
          title: chrome.i18n.getMessage('cmdStartToilet') || 'Start toilet · 5 min',
          contexts: ['action'],
        });
        chrome.contextMenus.create({
          id: MENU_START_CURRENT,
          title: chrome.i18n.getMessage('cmdStartCurrent') || 'Start current scene',
          contexts: ['action'],
        });
      } catch {
        /* ignore */
      }
    });
  };
  recreate();
};

chrome.runtime.onInstalled.addListener((details) => {
  armSidePanelBehavior();
  armUninstallUrl();
  armContextMenus();
  if (details.reason === 'install') {
    void rescheduleFromStorage();
  }
});

chrome.runtime.onStartup.addListener(() => {
  armSidePanelBehavior();
  armUninstallUrl();
  armContextMenus();
  void rescheduleFromStorage();
});

/** @returns {Promise<boolean>} */
async function hasOpenTimerUi() {
  try {
    const url = chrome.runtime.getURL('index.html');
    const contexts = await chrome.runtime.getContexts({
      contextTypes: ['SIDE_PANEL', 'TAB', 'POPUP'],
    });
    return contexts.some((ctx) => {
      const doc = String(ctx.documentUrl || '');
      return doc === url || doc.startsWith(`${url}?`) || doc.startsWith(`${url}#`);
    });
  } catch {
    return false;
  }
}

async function clearTimerAlarms() {
  await chrome.alarms.clear(ALARM_FINISH);
  await chrome.alarms.clear(ALARM_WARN);
  await chrome.alarms.clear(ALARM_BADGE);
}

async function setBadge(text, color) {
  try {
    if (color) await chrome.action.setBadgeBackgroundColor({ color });
    await chrome.action.setBadgeText({ text: text || '' });
  } catch {
    /* ignore */
  }
}

async function setIdleBadge() {
  await setBadge(BADGE_IDLE, BADGE_COLOR_IDLE);
}

/** Chrome badge text is short — show whole minutes left (1–999), else 999+. */
function badgeMinutesText(endAt, now = Date.now()) {
  const remain = Math.max(0, Number(endAt) - now);
  const mins = Math.max(1, Math.ceil(remain / 60_000));
  if (mins > 999) return '999+';
  return String(mins);
}

async function refreshRunningBadge(session) {
  if (!session || !session.running) return;
  const endAt = Number(session.endAt);
  if (!Number.isFinite(endAt) || endAt <= 0) {
    await setIdleBadge();
    return;
  }
  const now = Date.now();
  if (endAt <= now) {
    await handleFinishAlarm();
    return;
  }
  await setBadge(badgeMinutesText(endAt, now), BADGE_COLOR_RUN);
}

/**
 * @param {Record<string, unknown> | null | undefined} session
 * @param {{ warnMinute?: boolean }} [prefs]
 */
async function scheduleFromSession(session, prefs = {}) {
  await clearTimerAlarms();
  if (!session || !session.running) {
    if (session && (session.finished || session.inOvertime)) {
      await setBadge(BADGE_DONE, BADGE_COLOR_DONE);
    } else {
      await setIdleBadge();
    }
    return;
  }
  const endAt = Number(session.endAt);
  if (!Number.isFinite(endAt) || endAt <= 0) {
    await setIdleBadge();
    return;
  }

  const now = Date.now();
  if (endAt <= now) {
    await handleFinishAlarm();
    return;
  }

  await chrome.alarms.create(ALARM_FINISH, { when: endAt });
  const warnMinute = prefs.warnMinute !== false;
  const warnAt = endAt - 60_000;
  if (warnMinute && warnAt > now + 1500) {
    await chrome.alarms.create(ALARM_WARN, { when: warnAt });
  }
  // periodInMinutes minimum is 1 in MV3; also fire soon for first paint.
  await chrome.alarms.create(ALARM_BADGE, { periodInMinutes: 1 });
  await setBadge(badgeMinutesText(endAt, now), BADGE_COLOR_RUN);
}

async function rescheduleFromStorage() {
  const bag = await chrome.storage.local.get([TIMER_SESSION_STORAGE_KEY, EXT_ALERT_PREFS_KEY]);
  await scheduleFromSession(bag[TIMER_SESSION_STORAGE_KEY], bag[EXT_ALERT_PREFS_KEY] || {});
}

/** @returns {Promise<boolean>} */
async function ensureOffscreen() {
  try {
    const contexts = await chrome.runtime.getContexts({
      contextTypes: ['OFFSCREEN_DOCUMENT'],
      documentUrls: [chrome.runtime.getURL(OFFSCREEN_URL)],
    });
    if (contexts.length) return true;
  } catch {
    /* older fallbacks */
  }
  try {
    if (await chrome.offscreen.hasDocument?.()) return true;
  } catch {
    /* ignore */
  }
  try {
    await chrome.offscreen.createDocument({
      url: OFFSCREEN_URL,
      reasons: ['AUDIO_PLAYBACK'],
      justification: 'Play finish / warning alert tone when the side panel is closed.',
    });
    return true;
  } catch {
    return false;
  }
}

async function closeOffscreenSoon() {
  setTimeout(() => {
    void chrome.offscreen.closeDocument?.().catch(() => {});
  }, 6_500);
}

/**
 * @param {'finish' | 'warn'} kind
 * @param {{ withTone?: boolean }} prefs
 */
async function playOffscreenTone(kind, prefs) {
  if (prefs.withTone === false) return;
  const ok = await ensureOffscreen();
  if (!ok) return;
  try {
    await chrome.runtime.sendMessage({ type: 'OFFSCREEN_PLAY', kind });
  } catch {
    /* ignore */
  }
  void closeOffscreenSoon();
}

/**
 * @param {string} id
 * @param {string} titleKey
 * @param {string} bodyKey
 * @param {Record<string, string>} [overrides]
 * @param {{ withAgain?: boolean }} [opts]
 */
async function showNotify(id, titleKey, bodyKey, overrides = {}, opts = {}) {
  const title = overrides.title || chrome.i18n.getMessage(titleKey) || '5min';
  const message = overrides.message || chrome.i18n.getMessage(bodyKey) || '';
  /** @type {chrome.notifications.NotificationOptions} */
  const options = {
    type: 'basic',
    iconUrl: 'icons/icon-128.png',
    title,
    message,
    priority: 2,
    silent: false,
  };
  if (opts.withAgain) {
    const again = chrome.i18n.getMessage('notifyAgain') || 'Again';
    options.buttons = [{ title: again }];
    options.requireInteraction = true;
  }
  try {
    await chrome.notifications.create(id, options);
  } catch {
    // Some platforms reject buttons — retry without.
    try {
      delete options.buttons;
      delete options.requireInteraction;
      await chrome.notifications.create(id, options);
    } catch {
      /* ignore */
    }
  }
}

async function openSidePanel() {
  try {
    const win = await chrome.windows.getLastFocused({ populate: false });
    if (win?.id != null) {
      await chrome.sidePanel.open({ windowId: win.id });
      return;
    }
  } catch {
    /* fall through */
  }
  try {
    const win = await chrome.windows.getCurrent();
    if (win?.id != null) await chrome.sidePanel.open({ windowId: win.id });
  } catch {
    /* ignore */
  }
}

async function queuePendingAgainAndOpen() {
  try {
    await chrome.storage.local.set({ [PENDING_AGAIN_KEY]: 1 });
  } catch {
    /* ignore */
  }
  await openSidePanel();
}

/**
 * @param {'toilet' | 'current'} mode
 */
async function queuePendingStartAndOpen(mode) {
  const next = mode === 'current' ? 'current' : 'toilet';
  try {
    await chrome.storage.local.set({ [PENDING_START_KEY]: next });
  } catch {
    /* ignore */
  }
  try {
    await chrome.runtime.sendMessage({ type: 'EXT_START_SCENE', mode: next });
  } catch {
    /* no panel listener yet */
  }
  await openSidePanel();
}

async function handleFinishAlarm() {
  const open = await hasOpenTimerUi();
  const bag = await chrome.storage.local.get([EXT_ALERT_PREFS_KEY]);
  const prefs = bag[EXT_ALERT_PREFS_KEY] || {};
  await clearTimerAlarms();
  await setBadge(BADGE_DONE, BADGE_COLOR_DONE);

  if (open) return;

  if (prefs.withNotify !== false) {
    await showNotify(
      NOTIFY_FINISH_ID,
      'notifyFallbackTitle',
      'notifyFallbackBody',
      {
        title: prefs.notifyTitle,
        message: prefs.notifyBody,
      },
      { withAgain: true },
    );
  }
  await playOffscreenTone('finish', prefs);
}

async function handleWarnAlarm() {
  if (await hasOpenTimerUi()) return;
  const bag = await chrome.storage.local.get([EXT_ALERT_PREFS_KEY]);
  const prefs = bag[EXT_ALERT_PREFS_KEY] || {};
  if (prefs.warnMinute === false) return;
  if (prefs.withTone === false && prefs.withNotify === false) return;
  if (prefs.withNotify !== false) {
    await showNotify(NOTIFY_WARN_ID, 'warnFallbackTitle', 'warnFallbackBody');
  }
  await playOffscreenTone('warn', prefs);
}

async function handleBadgeAlarm() {
  const bag = await chrome.storage.local.get([TIMER_SESSION_STORAGE_KEY]);
  const session = bag[TIMER_SESSION_STORAGE_KEY];
  if (!session || !session.running) {
    await chrome.alarms.clear(ALARM_BADGE);
    if (session && (session.finished || session.inOvertime)) {
      await setBadge(BADGE_DONE, BADGE_COLOR_DONE);
    } else {
      await setIdleBadge();
    }
    return;
  }
  await refreshRunningBadge(session);
}

chrome.alarms.onAlarm.addListener((alarm) => {
  if (alarm.name === ALARM_FINISH) {
    void handleFinishAlarm();
    return;
  }
  if (alarm.name === ALARM_WARN) {
    void handleWarnAlarm();
    return;
  }
  if (alarm.name === ALARM_BADGE) {
    void handleBadgeAlarm();
  }
});

chrome.notifications.onClicked.addListener((id) => {
  if (id !== NOTIFY_FINISH_ID && id !== NOTIFY_WARN_ID) return;
  void chrome.notifications.clear(id);
  void openSidePanel();
});

chrome.notifications.onButtonClicked.addListener((id, buttonIndex) => {
  if (id !== NOTIFY_FINISH_ID) return;
  void chrome.notifications.clear(id);
  if (buttonIndex === 0) {
    void queuePendingAgainAndOpen();
  } else {
    void openSidePanel();
  }
});

if (chrome.commands?.onCommand) {
  chrome.commands.onCommand.addListener((command) => {
    if (command === CMD_START_TOILET) {
      void queuePendingStartAndOpen('toilet');
      return;
    }
    if (command === CMD_START_CURRENT) {
      void queuePendingStartAndOpen('current');
    }
  });
}

if (chrome.contextMenus?.onClicked) {
  chrome.contextMenus.onClicked.addListener((info) => {
    if (info.menuItemId === MENU_START_TOILET) {
      void queuePendingStartAndOpen('toilet');
      return;
    }
    if (info.menuItemId === MENU_START_CURRENT) {
      void queuePendingStartAndOpen('current');
    }
  });
}

chrome.runtime.onMessage.addListener((message, _sender, sendResponse) => {
  if (!message || typeof message !== 'object') return undefined;

  if (message.type === 'TIMER_SYNC') {
    const session = message.session || null;
    const prefs = message.alerts || {};
    void (async () => {
      const payload = { [EXT_ALERT_PREFS_KEY]: prefs };
      if (session) {
        payload[TIMER_SESSION_STORAGE_KEY] = session;
        const scene = session.activeScene == null || session.activeScene === ''
          ? ''
          : String(session.activeScene);
        if (scene) payload[LAST_SCENE_KEY] = scene;
      } else {
        await chrome.storage.local.remove(TIMER_SESSION_STORAGE_KEY);
      }
      await chrome.storage.local.set(payload);
      if (session) await scheduleFromSession(session, prefs);
      else {
        await clearTimerAlarms();
        await setIdleBadge();
      }
      sendResponse({ ok: true });
    })();
    return true;
  }

  if (message.type === 'TIMER_CLEAR') {
    void (async () => {
      await chrome.storage.local.remove(TIMER_SESSION_STORAGE_KEY);
      await clearTimerAlarms();
      await setIdleBadge();
      sendResponse({ ok: true });
    })();
    return true;
  }

  if (message.type === 'EXT_START_SCENE') {
    const mode = message.mode === 'current' ? 'current' : 'toilet';
    void queuePendingStartAndOpen(mode).then(() => sendResponse({ ok: true }));
    return true;
  }

  if (message.type === 'EXT_OPEN_PANEL') {
    void openSidePanel().then(() => sendResponse({ ok: true }));
    return true;
  }

  return undefined;
});

// Ensure idle color is visible even before the first storage read settles.
void setIdleBadge();
void rescheduleFromStorage();
