/**
 * Copyright 2026 学记宝 / xuejibao.com
 * Licensed under the Apache License, Version 2.0
 */

const { t } = require('../../utils/i18n');
const retention = require('../../utils/retention');
const { openHttps } = require('../../utils/openUrl');
const privacyGuard = require('../../behaviors/privacyGuard');

Page({
  behaviors: [privacyGuard],
  data: {
    title: '',
    body: '',
    habitNote: '',
    fullLabel: '',
    fullUrl: '',
  },

  onLoad(query) {
    let slug = '';
    try {
      slug = decodeURIComponent((query && query.slug) || '');
    } catch (e) {
      slug = '';
    }
    this._slug = slug;
  },

  onShow() {
    if (!this.guardPrivacy()) return;
    this.refresh();
  },

  refresh() {
    const tip = retention.tipBySlug(this._slug);
    if (!tip) {
      wx.showToast({ title: t('docNotFound'), icon: 'none' });
      setTimeout(() => wx.navigateBack({ fail() {} }), 400);
      return;
    }
    const title = t(tip.titleKey);
    try {
      wx.setNavigationBarTitle({ title });
    } catch (e) {
      /* ignore */
    }
    this.setData({
      title,
      body: retention.tipBodyZh(tip.slug),
      habitNote: t('footnote'),
      fullLabel: t('dailyTipMore'),
      fullUrl: `https://5min.chat/knowledge/${tip.slug}.html`,
    });
  },

  onOpenFull() {
    const url = this.data.fullUrl;
    if (!url) return;
    openHttps(url);
  },
});
