/**
 * Copyright 2026 MA HONG
 * Licensed under the Apache License, Version 2.0
 * Shared glance payload for desktop widget / shortcut deep links.
 */

const KEY = '5min.widget.glance';

/**
 * @param {{
 *   todayCount?: number,
 *   remainMs?: number,
 *   running?: boolean,
 *   paused?: boolean,
 *   sceneId?: string,
 *   sceneTitle?: string,
 * }} state
 */
function writeGlance(state) {
  const s = state && typeof state === 'object' ? state : {};
  const payload = {
    todayCount: Math.max(0, Math.floor(Number(s.todayCount) || 0)),
    remainMs: Math.max(0, Math.floor(Number(s.remainMs) || 0)),
    running: !!s.running,
    paused: !!s.paused,
    sceneId: String(s.sceneId || 'toilet'),
    sceneTitle: String(s.sceneTitle || ''),
    updatedAt: Date.now(),
  };
  try {
    wx.setStorageSync(KEY, payload);
  } catch (e) {
    /* ignore */
  }
  return payload;
}

function readGlance() {
  try {
    const raw = wx.getStorageSync(KEY);
    if (raw && typeof raw === 'object') return raw;
  } catch (e) {
    /* ignore */
  }
  return {
    todayCount: 0,
    remainMs: 0,
    running: false,
    paused: false,
    sceneId: 'toilet',
    sceneTitle: '',
    updatedAt: 0,
  };
}

module.exports = {
  KEY,
  writeGlance,
  readGlance,
};
