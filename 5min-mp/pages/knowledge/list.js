/**
 * Copyright 2026 学记宝 / xuejibao.com
 * Licensed under the Apache License, Version 2.0
 * Curated knowledge tips (habit-only, no medical claims).
 */

const { t } = require('../../utils/i18n');
const retention = require('../../utils/retention');
const privacyGuard = require('../../behaviors/privacyGuard');

Page({
  behaviors: [privacyGuard],
  data: {
    sectionTitle: '',
    habitNote: '',
    tips: [],
  },

  onShow() {
    if (!this.guardPrivacy()) return;
    this.refresh();
  },

  refresh() {
    const tips = retention.CURATED_TIPS.map((tip) => ({
      slug: tip.slug,
      title: t(tip.titleKey),
    }));
    try {
      wx.setNavigationBarTitle({ title: t('knowledgeTitle') });
    } catch (e) {
      /* ignore */
    }
    this.setData({
      sectionTitle: t('knowledgeTitle'),
      habitNote: t('footnote'),
      tips,
    });
  },

  onOpenTip(e) {
    const slug = e.currentTarget.dataset.slug;
    if (!slug) return;
    wx.navigateTo({
      url: `/pages/knowledge/detail?slug=${encodeURIComponent(slug)}`,
    });
  },
});
