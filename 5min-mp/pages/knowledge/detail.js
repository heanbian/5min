/**
 * Copyright 2026 学记宝 / xuejibao.com
 * Licensed under the Apache License, Version 2.0
 *
 * Native article body from utils/knowledge.js — no external links.
 */

const { t } = require('../../utils/i18n');
const knowledge = require('../../utils/knowledge');
const privacyGuard = require('../../behaviors/privacyGuard');

Page({
  behaviors: [privacyGuard],
  data: {
    title: '',
    lede: '',
    sections: [],
    habitNote: '',
    relatedTitle: '',
    related: [],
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
    const article = knowledge.getArticle(this._slug);
    if (!article) {
      wx.showToast({ title: t('docNotFound'), icon: 'none' });
      setTimeout(() => wx.navigateBack({ fail() {} }), 400);
      return;
    }
    const title = t(article.titleKey);
    try {
      wx.setNavigationBarTitle({ title });
    } catch (e) {
      /* ignore */
    }
    const related = knowledge
      .relatedSlugs(article.slug, 3)
      .map((slug) => knowledge.getArticle(slug))
      .filter(Boolean)
      .map((item) => ({
        slug: item.slug,
        title: t(item.titleKey),
      }));
    this.setData({
      title,
      lede: article.lede || '',
      sections: article.sections || [],
      habitNote: t('footnote'),
      relatedTitle: t('knowledgeRelated'),
      related,
    });
  },

  onOpenRelated(e) {
    const slug = e.currentTarget.dataset.slug;
    if (!slug) return;
    wx.redirectTo({
      url: `/pages/knowledge/detail?slug=${encodeURIComponent(slug)}`,
    });
  },
});
