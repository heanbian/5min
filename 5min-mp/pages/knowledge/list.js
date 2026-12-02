/**
 * Copyright 2026 学记宝 / xuejibao.com
 * Licensed under the Apache License, Version 2.0
 *
 * Native knowledge catalog: directory groups → article list.
 */

const { t } = require('../../utils/i18n');
const knowledge = require('../../utils/knowledge');
const privacyGuard = require('../../behaviors/privacyGuard');

Page({
  behaviors: [privacyGuard],
  data: {
    intro: '',
    habitNote: '',
    groups: [],
  },

  onShow() {
    if (!this.guardPrivacy()) return;
    this.refresh();
  },

  refresh() {
    const groups = knowledge.listGroups().map((group) => ({
      id: group.id,
      title: t(group.titleKey),
      articles: group.slugs
        .map((slug) => knowledge.getArticle(slug))
        .filter(Boolean)
        .map((article) => ({
          slug: article.slug,
          title: t(article.titleKey),
        })),
    }));
    try {
      wx.setNavigationBarTitle({ title: t('knowledgeTitle') });
    } catch (e) {
      /* ignore */
    }
    this.setData({
      intro: t('knowledgeIntro'),
      habitNote: t('footnote'),
      groups,
    });
  },

  onOpenArticle(e) {
    const slug = e.currentTarget.dataset.slug;
    if (!slug) return;
    wx.navigateTo({
      url: `/pages/knowledge/detail?slug=${encodeURIComponent(slug)}`,
    });
  },
});
