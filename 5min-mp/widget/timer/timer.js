/**
 * Copyright 2026 MA HONG
 * Licensed under the Apache License, Version 2.0
 * Glance widget: today count + timer state; open app via deep link.
 */
const glance = require('../../utils/widgetGlance');
const { t } = require('../../utils/i18n');

Component({
  data: {
    brand: '5min',
    sceneTitle: '',
    countText: '',
    stateText: '',
  },
  lifetimes: {
    attached() {
      this.refresh();
    },
  },
  pageLifetimes: {
    show() {
      this.refresh();
    },
  },
  methods: {
    refresh() {
      const g = glance.readGlance();
      const brand = t('brandTitle') || '如厕计时器';
      const sceneTitle = g.sceneTitle || t('sceneToilet') || '如厕 · 5 分钟';
      const countText = t('widgetTodayCount', { n: String(g.todayCount || 0) });
      let stateText = '';
      if (g.running) stateText = t('widgetRunning') || t('statusRunning') || '计时中';
      else if (g.paused) stateText = t('widgetPaused') || t('statusPaused') || '已暂停';
      else stateText = t('widgetIdle') || t('statusIdle') || '待开始';
      this.setData({ brand, sceneTitle, countText, stateText });
    },
  },
});
