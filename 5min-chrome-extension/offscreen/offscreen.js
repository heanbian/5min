/**
 * Copyright 2026 学记宝 / xuejibao.com
 * Licensed under the Apache License, Version 2.0
 *
 * Offscreen document: play finish / warn tones when the side panel is closed.
 */

import {
  alertFinish,
  alertWarnMinute,
  unlockAlertAudio,
} from '../js/alert.js';

chrome.runtime.onMessage.addListener((message, _sender, sendResponse) => {
  if (!message || message.type !== 'OFFSCREEN_PLAY') return undefined;
  const kind = message.kind === 'warn' ? 'warn' : 'finish';
  void (async () => {
    try {
      await unlockAlertAudio();
      if (kind === 'warn') {
        alertWarnMinute({ withTone: true, withVibrate: false });
      } else {
        alertFinish({
          withTone: true,
          withVibrate: false,
          withNotify: false,
        });
      }
      sendResponse({ ok: true });
    } catch (err) {
      sendResponse({ ok: false, error: String(err && err.message ? err.message : err) });
    }
  })();
  return true;
});
