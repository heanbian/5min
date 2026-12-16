/**
 * Copyright 2026 MA HONG
 * Licensed under the Apache License, Version 2.0
 * Native about reader (no business-domain web-view).
 */

const { getLegalDoc } = require('../../utils/legalDocs');
const { t } = require('../../utils/i18n');

Page({
  data: {
    title: '',
    meta: '',
    blocks: [],
  },

  onLoad(query) {
    let docId = '';
    try {
      docId = decodeURIComponent((query && query.doc) || '');
    } catch (e) {
      docId = '';
    }
    const doc = getLegalDoc(docId);
    if (!doc) {
      wx.showToast({ title: t('docNotFound'), icon: 'none' });
      setTimeout(() => wx.navigateBack({ fail() {} }), 400);
      return;
    }
    let meta = doc.meta || '';
    try {
      const app = typeof getApp === 'function' ? getApp() : null;
      const ver =
        app && app.globalData && app.globalData.appVersion
          ? String(app.globalData.appVersion)
          : '';
      if (ver) {
        meta = meta ? `${meta} · v${ver}` : `v${ver}`;
      }
    } catch (e) {
      /* ignore */
    }
    wx.setNavigationBarTitle({ title: doc.title });
    this.setData({
      title: doc.title,
      meta,
      blocks: doc.blocks,
    });
  },
});
