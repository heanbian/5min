/**
 * Copyright 2026 MA HONG
 * Licensed under the Apache License, Version 2.0
 *
 * Prefer wx.getWindowInfo / getDeviceInfo / getAppBaseInfo (基础库 ≥ 2.20.1).
 * Fall back only when those APIs are missing.
 */

/**
 * @returns {{ windowWidth: number, windowHeight: number, pixelRatio: number, statusBarHeight: number }}
 */
function getWindowMetrics() {
  try {
    if (typeof wx.getWindowInfo === 'function') {
      const w = wx.getWindowInfo() || {};
      return {
        windowWidth: Number(w.windowWidth) || 375,
        windowHeight: Number(w.windowHeight) || 667,
        pixelRatio: Number(w.pixelRatio) || 2,
        statusBarHeight: Number(w.statusBarHeight) || 0,
      };
    }
  } catch (e) {
    /* ignore */
  }
  try {
    if (typeof wx.getSystemInfoSync === 'function') {
      const s = wx.getSystemInfoSync() || {};
      return {
        windowWidth: Number(s.windowWidth) || 375,
        windowHeight: Number(s.windowHeight) || 667,
        pixelRatio: Number(s.pixelRatio) || 2,
        statusBarHeight: Number(s.statusBarHeight) || 0,
      };
    }
  } catch (e2) {
    /* ignore */
  }
  return {
    windowWidth: 375,
    windowHeight: 667,
    pixelRatio: 2,
    statusBarHeight: 0,
  };
}

/**
 * @returns {number}
 */
function getWindowWidth() {
  return getWindowMetrics().windowWidth;
}

/**
 * @returns {number}
 */
function getPixelRatio() {
  const r = getWindowMetrics().pixelRatio;
  return r > 0 ? r : 2;
}

/**
 * rpx → px using current window width (750 design width).
 * @param {number} rpx
 * @returns {number}
 */
function rpxToPx(rpx) {
  const n = Number(rpx);
  if (!(n > 0)) return 0;
  return Math.round((n * getWindowWidth()) / 750);
}

module.exports = {
  getWindowMetrics,
  getWindowWidth,
  getPixelRatio,
  rpxToPx,
};
