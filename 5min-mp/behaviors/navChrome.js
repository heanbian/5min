/**
 * Copyright 2026 学记宝 / xuejibao.com
 * Licensed under the Apache License, Version 2.0
 * Shared custom-navigation metrics for tab pages.
 */

const { readNavMetrics } = require('../utils/navMetrics');

const KEYS = [
  'statusBarHeight',
  'menuTop',
  'menuHeight',
  'shellHeight',
  'navBarHeight',
  'navHeaderHeight',
  'navPadRight',
];

function cacheNav(next) {
  try {
    const app = getApp();
    if (app && app.globalData) app.globalData.navChrome = next;
  } catch (e) {
    /* ignore */
  }
}

module.exports = Behavior({
  data: {
    statusBarHeight: 47,
    menuTop: 53,
    menuHeight: 32,
    shellHeight: 85,
    navBarHeight: 44,
    navHeaderHeight: 91,
    navPadRight: 96,
  },

  methods: {
    applyNavChrome() {
      const next = readNavMetrics();
      cacheNav(next);
      const cur = this.data || {};
      const same = KEYS.every((k) => cur[k] === next[k]);
      if (same) return;
      this.setData(next);
    },
  },

  onLoad() {
    // Always re-measure — launch-time capsule rect is often a placeholder.
    this.applyNavChrome();
  },

  onReady() {
    this.applyNavChrome();
    setTimeout(() => this.applyNavChrome(), 16);
    setTimeout(() => this.applyNavChrome(), 100);
  },

  onShow() {
    this.applyNavChrome();
  },
});
