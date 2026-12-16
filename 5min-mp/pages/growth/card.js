/**
 * Copyright 2026 MA HONG
 * Licensed under the Apache License, Version 2.0
 */

const { t } = require('../../utils/i18n');
const growth = require('../../utils/mpGrowth');
const shareCard = require('../../utils/shareCard');

Page({
  data: {
    cssW: 280,
    cssH: 373,
    ready: false,
    cardHint: '',
    shareLabel: '',
    timelineLabel: '',
    saveLabel: '',
    retryLabel: '',
  },

  tempPath: '',
  _rendering: false,
  _sceneId: 'toilet',
  _sceneTitle: '',

  onLoad(query) {
    let scene = 'toilet';
    try {
      scene = decodeURIComponent((query && query.scene) || 'toilet');
    } catch (e) {
      scene = 'toilet';
    }
    if (!/^[a-zA-Z][a-zA-Z0-9_-]{0,31}$/.test(scene)) scene = 'toilet';
    this._sceneId = scene;
    try {
      const { resolveSceneTitle } = require('../../utils/catalog');
      this._sceneTitle = resolveSceneTitle(scene) || '';
    } catch (e2) {
      this._sceneTitle = '';
    }
    this.applyLabels();
  },

  onReady() {
    this.renderCard();
  },

  onShow() {
    growth.enableShareMenus();
  },

  applyLabels() {
    try {
      wx.setNavigationBarTitle({ title: t('weeklyShareCard') });
    } catch (e) {
      /* ignore */
    }
    this.setData({
      cardHint: t('mpShareCardHint'),
      shareLabel: t('shareLabel'),
      timelineLabel: t('mpTimelineShare'),
      saveLabel: t('mpSaveCard'),
      retryLabel: t('mpCardRetry'),
    });
  },

  onRetry() {
    this.renderCard();
  },

  renderCard() {
    if (this._rendering) return;
    this._rendering = true;
    this.setData({ ready: false });
    this.tempPath = '';
    const query = this.createSelectorQuery();
    query
      .select('#shareCanvas')
      .fields({ node: true, size: true })
      .exec((res) => {
        const node = res && res[0] && res[0].node;
        if (!node) {
          this._rendering = false;
          wx.showToast({ title: t('shareFailed'), icon: 'none' });
          return;
        }
        const canvas = node;
        const ctx = canvas.getContext('2d');
        // Cap dpr: Android often fails canvasToTempFilePath above ~2×750×1000.
        let dpr = 2;
        try {
          dpr = Math.min(2, Number(wx.getSystemInfoSync().pixelRatio) || 2);
        } catch (e) {
          /* ignore */
        }
        if (!(dpr > 0)) dpr = 2;
        canvas.width = shareCard.W * dpr;
        canvas.height = shareCard.H * dpr;
        ctx.scale(dpr, dpr);
        let cssW = 280;
        try {
          const sys = wx.getSystemInfoSync();
          cssW = Math.min(300, Math.floor((sys.windowWidth || 375) * 0.78));
        } catch (e) {
          /* ignore */
        }
        const cssH = Math.round((cssW * shareCard.H) / shareCard.W);
        this.setData({ cssW, cssH });
        shareCard
          .drawWeeklyCard(canvas, ctx, {
            sceneId: this._sceneId,
            sceneTitle: this._sceneTitle,
          })
          .then((path) => {
            this.tempPath = path;
            this.setData({ ready: !!path });
          })
          .catch(() => {
            this.setData({ ready: false });
            wx.showToast({ title: t('shareFailed'), icon: 'none' });
          })
          .finally(() => {
            this._rendering = false;
          });
      });
  },

  onShareAppMessage(res) {
    try {
      require('../../utils/groupShare').captureFromShareResult(res, {
        scene: this._sceneId,
      });
    } catch (e) {
      /* ignore */
    }
    const base = growth.buildShareAppMessage({
      scene: this._sceneId || 'toilet',
      start: true,
    });
    if (this.tempPath) {
      return Object.assign({}, base, { imageUrl: this.tempPath });
    }
    return base;
  },

  onShareTimeline() {
    const base = growth.buildShareTimeline({
      scene: this._sceneId || 'toilet',
      start: true,
    });
    if (this.tempPath) {
      return Object.assign({}, base, { imageUrl: this.tempPath });
    }
    return base;
  },

  onAddToFavorites() {
    return growth.buildFavorites();
  },

  onTimelineHint() {
    wx.showModal({
      title: t('mpTimelineShare'),
      content: t('mpTimelineShareHint'),
      showCancel: false,
      confirmText: t('confirmLabel'),
    });
  },

  onSave() {
    if (!this.tempPath) {
      wx.showToast({ title: t('shareFailed'), icon: 'none' });
      return;
    }
    wx.saveImageToPhotosAlbum({
      filePath: this.tempPath,
      success: () => {
        wx.showToast({ title: t('mpCardSaved'), icon: 'none' });
      },
      fail: () => {
        wx.showToast({ title: t('mpSaveNeedAuth'), icon: 'none' });
      },
    });
  },
});
