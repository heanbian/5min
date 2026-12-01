/**
 * Copyright 2026 学记宝 / xuejibao.com
 * Licensed under the Apache License, Version 2.0
 *
 * Custom nav aligned to the WeChat capsule.
 *
 * Layout (fixed from screen top):
 *   header height   = menuTop + menuHeight
 *   padding-top     = menuTop          // pushes row down to capsule
 *   row height      = menuHeight       // same as capsule; flex-centered
 *
 * WeChat iOS often paints position:fixed a few px above the native capsule
 * coordinate space — CAPSULE_TOP_NUDGE compensates so centers match.
 */

/** px — shift custom row downward to meet native capsule center (iOS WeChat). */
const CAPSULE_TOP_NUDGE = 5;

function readWindowSize() {
  let statusBarHeight = 0;
  let windowWidth = 375;
  let safeTop = 0;
  try {
    if (typeof wx.getWindowInfo === 'function') {
      const win = wx.getWindowInfo();
      statusBarHeight = Number(win && win.statusBarHeight) || 0;
      windowWidth = Number(win && win.windowWidth) || windowWidth;
      safeTop = Number(win && win.safeArea && win.safeArea.top) || 0;
    }
  } catch (e) {
    /* ignore */
  }
  if (!statusBarHeight || !windowWidth) {
    try {
      const sys = wx.getSystemInfoSync();
      if (!statusBarHeight) {
        statusBarHeight = Number(sys && sys.statusBarHeight) || 0;
      }
      if (!safeTop && sys && sys.safeArea) {
        safeTop = Number(sys.safeArea.top) || 0;
      }
      if (sys && sys.windowWidth) {
        windowWidth = Number(sys.windowWidth) || windowWidth;
      }
    } catch (e) {
      /* ignore */
    }
  }
  if (!statusBarHeight) statusBarHeight = safeTop || 47;
  if (!safeTop) safeTop = statusBarHeight;
  return { statusBarHeight, windowWidth, safeTop };
}

function readMenuRect() {
  try {
    if (typeof wx.getMenuButtonBoundingClientRect !== 'function') return null;
    const menu = wx.getMenuButtonBoundingClientRect();
    if (!menu) return null;
    const top = Number(menu.top) || 0;
    const left = Number(menu.left) || 0;
    const right = Number(menu.right) || 0;
    let height = Number(menu.height) || 0;
    const bottom = Number(menu.bottom) || 0;
    const width = Number(menu.width) || 0;
    if ((!height || height < 20) && bottom > top) {
      height = bottom - top;
    }
    if (!(top >= 20) || !(height >= 20) || !(left > 0) || !(width > 0)) return null;
    return {
      top,
      height,
      left,
      right,
      width,
      bottom: bottom || top + height,
    };
  } catch (e) {
    return null;
  }
}

function readNavMetrics() {
  const { statusBarHeight, windowWidth, safeTop } = readWindowSize();
  const menu = readMenuRect();

  const rawTop = menu ? menu.top : Math.max(statusBarHeight, safeTop) + 6;
  let menuHeight = menu ? menu.height : 32;
  if (!(menuHeight >= 20) || menuHeight > 56) menuHeight = 32;

  // Nudge downward so flex-centered content matches the native capsule center.
  const menuTop = Math.round(rawTop + CAPSULE_TOP_NUDGE);
  const menuBottom = menuTop + menuHeight;

  const baseTop = Math.min(statusBarHeight, safeTop) || statusBarHeight;
  const gap = Math.max(0, rawTop - baseTop);
  const navBarHeight = Math.round(menuHeight + gap * 2);
  const navHeaderHeight = Math.max(
    Math.round(baseTop + navBarHeight),
    menuBottom + Math.max(0, gap)
  );

  let navPadRight = 96;
  if (menu && menu.left > 0) {
    navPadRight = Math.max(12, Math.round(windowWidth - menu.left + 8));
  }

  const shellHeight = menuTop + Math.round(menuHeight);

  return {
    statusBarHeight: Math.round(statusBarHeight),
    menuTop,
    menuHeight: Math.round(menuHeight),
    shellHeight,
    navBarHeight,
    navHeaderHeight: Math.round(navHeaderHeight),
    navPadRight,
  };
}

module.exports = { readNavMetrics, CAPSULE_TOP_NUDGE };
