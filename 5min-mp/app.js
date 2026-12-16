/**
 * Copyright 2026 MA HONG
 * Licensed under the Apache License, Version 2.0
 *
 * App bootstrap.
 */

const { initLocale } = require('./utils/i18n');
const { initAmbient } = require('./utils/ambient');
const { realertFinishIfPending } = require('./utils/alert');
const { getTmplIds } = require('./utils/subscribeNudge');

App({
  globalData: {
    pendingSceneId: null,
    launchAttribution: null,
    appVersion: '1.0.19',
    finishAlertPending: null,
    finishAlerting: false,
    /**
     * 订阅消息模板 ID（「每日习惯记录提醒」：习惯名称 / 提醒时间 / 温馨提示）。
     * 在 utils/subscribeNudge.js 的 TMPL_ID 填写；onLaunch 同步到此处。
     */
    subscribeTmplIds: [],
  },

  onLaunch(options) {
    initLocale();
    initAmbient();
    this.globalData.subscribeTmplIds = getTmplIds();
    try {
      const growth = require('./utils/mpGrowth');
      this.globalData.launchAttribution = growth.parseLaunchOptions(options || {});
    } catch (e) {
      /* ignore */
    }
  },

  onShow() {
    realertFinishIfPending();
    try {
      const prefs = require('./utils/prefs');
      if (prefs.getStorageMode() !== 'cloud') return;
      const cloudSync = require('./utils/cloudSync');
      cloudSync.syncNow().catch(() => {});
      cloudSync.linkMpOpenid().catch(() => {});
      try {
        require('./utils/subscribeDispatch')
          .flushOnce()
          .catch(() => {});
      } catch (e2) {
        /* ignore */
      }
    } catch (e) {
      /* ignore */
    }
  },
});
