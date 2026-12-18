/**
 * Copyright 2026 MA HONG
 * Licensed under the Apache License, Version 2.0
 *
 * Optional new-tab widget. Manifest always overrides newtab; when disabled
 * we hand the tab back to Chrome's NTP via chrome.tabs.update.
 */

import { NTP_ENABLED_KEY, OPEN_WEEKLY_KEY } from './extConfig.js';
import { getTodayStats } from './stats.js';

const msg = (key, substitutions) => {
  try {
    return chrome.i18n.getMessage(key, substitutions) || key;
  } catch {
    return key;
  }
};

const handBackToChromeNtp = async () => {
  try {
    const tab = await chrome.tabs.getCurrent();
    if (tab?.id != null) {
      await chrome.tabs.update(tab.id, { url: 'chrome://new-tab-page/' });
      return;
    }
  } catch {
    /* ignore */
  }
  // Fallback when tabs.update is unavailable — show a tiny hint instead of trapping the user.
  const disabled = document.querySelector('#ntpDisabled');
  if (disabled) {
    disabled.hidden = false;
    disabled.textContent = msg('ntpDisabledHint');
  }
};

const openSidePanel = async () => {
  try {
    await chrome.runtime.sendMessage({ type: 'EXT_OPEN_PANEL' });
  } catch {
    /* ignore */
  }
};

const startToilet = async () => {
  try {
    await chrome.runtime.sendMessage({ type: 'EXT_START_SCENE', mode: 'toilet' });
  } catch {
    /* ignore */
  }
};

const boot = async () => {
  let enabled = false;
  try {
    const bag = await chrome.storage.local.get(NTP_ENABLED_KEY);
    enabled = bag[NTP_ENABLED_KEY] === true;
  } catch {
    enabled = false;
  }

  if (!enabled) {
    await handBackToChromeNtp();
    return;
  }

  const root = document.querySelector('#ntpRoot');
  const title = document.querySelector('#ntpTitle');
  const today = document.querySelector('#ntpToday');
  const startBtn = document.querySelector('#ntpStartBtn');
  const openBtn = document.querySelector('#ntpOpenBtn');
  const weeklyBtn = document.querySelector('#ntpWeeklyBtn');

  if (title) title.textContent = msg('ntpTitle');
  const stats = getTodayStats();
  if (today) today.textContent = msg('ntpToday', [String(stats.count || 0)]);
  if (startBtn) startBtn.textContent = msg('ntpStartToilet');
  if (openBtn) openBtn.textContent = msg('ntpOpenPanel');
  if (weeklyBtn) weeklyBtn.textContent = msg('ntpWeekly');

  if (root) root.hidden = false;

  startBtn?.addEventListener('click', () => {
    void startToilet();
  });
  openBtn?.addEventListener('click', () => {
    void openSidePanel();
  });
  weeklyBtn?.addEventListener('click', () => {
    void (async () => {
      await openSidePanel();
      try {
        await chrome.storage.local.set({ [OPEN_WEEKLY_KEY]: 1 });
      } catch {
        /* ignore */
      }
    })();
  });
};

void boot();
