/**
 * Copyright 2026 MA HONG
 * Licensed under the Apache License, Version 2.0
 */

const { t } = require('../../utils/i18n');
const history = require('../../utils/history');
const { getStreak } = require('../../utils/streak');
const { resolveSceneTitle } = require('../../utils/catalog');
const prefs = require('../../utils/prefs');
const p0 = require('../../utils/p0Features');
const retention = require('../../utils/retention');
const privacyGuard = require('../../behaviors/privacyGuard');

function formatWeekInsightLine(week) {
  if (!week || (week.thisCount <= 0 && week.lastCount <= 0)) return '';
  const base = t('weekInsightLine', {
    this: String(week.thisCount),
    last: String(week.lastCount),
  });
  let delta = '';
  if (week.delta > 0) delta = ` · ${t('weekInsightUp', { n: String(week.delta) })}`;
  else if (week.delta < 0) delta = ` · ${t('weekInsightDown', { n: String(-week.delta) })}`;
  else if (week.lastCount > 0) delta = ` · ${t('weekInsightFlat')}`;
  return base + delta;
}

function pad2(n) {
  return String(n).padStart(2, '0');
}

function formatDateTime(at) {
  const d = new Date(at);
  return (
    `${d.getFullYear()}-${pad2(d.getMonth() + 1)}-${pad2(d.getDate())} ` +
    `${pad2(d.getHours())}:${pad2(d.getMinutes())}:${pad2(d.getSeconds())}`
  );
}

/** Swipe-open width in px (WeChat delete slab ≈ 150rpx). */
function deleteWidthPx() {
  try {
    const sys = wx.getSystemInfoSync();
    const w = Number(sys.windowWidth) || 375;
    return Math.round((150 * w) / 750);
  } catch (e) {
    return 75;
  }
}

Page({
  behaviors: [privacyGuard],
  data: {
    tabTitle: '',
    weekStatsLabel: '',
    weekStatsCountLabel: '',
    weekStatsMinsLabel: '',
    customUnit: '',
    historyLabel: '',
    historyEmpty: '',
    historyFilterLabel: '',
    historyFilterAll: '',
    historyDelete: '',
    historyClear: '',
    filterLabel: '',
    filterOptions: [],
    filterIndex: 0,
    filterSceneId: '',
    periodCount: 0,
    periodMins: 0,
    overtimeInsightTitle: '',
    overtimeInsightLine: '',
    overtimeInsightHint: '',
    showOvertimeInsight: true,
    streakLabel: '',
    streakText: '',
    weekInsightVisible: false,
    weekInsightEmpty: true,
    weekInsightTitle: '',
    weekInsightLine: '',
    shareLabel: '',
    shareCopyLabel: '',
    exportLabel: '',
    rows: [],
  },

  _swipe: null,
  _openIndex: -1,
  _deleteW: 75,

  noop() {},

  onLoad() {
    this._deleteW = deleteWidthPx();
  },

  onShow() {
    if (!this.guardPrivacy()) return;
    this._openIndex = -1;
    this.reload();
  },

  buildFilterOptions(all) {
    const list = all || history.getHistory();
    const seen = {};
    const opts = [{ id: '', label: t('historyFilterAll') }];
    for (let i = 0; i < list.length; i += 1) {
      const sid = list[i].sceneId;
      if (!sid || seen[sid]) continue;
      seen[sid] = true;
      let label = t('historySceneDefault');
      const title = resolveSceneTitle(sid);
      if (title) label = title;
      const custom = prefs.getCustomScenes().find((s) => s.id === sid);
      if (custom) label = custom.name;
      opts.push({ id: sid, label });
    }
    return opts;
  },

  filterLabelFor(sceneId, options) {
    const opts = options || this.data.filterOptions;
    const found = opts.find((o) => o.id === sceneId);
    return found ? found.label : t('historyFilterAll');
  },

  reload() {
    const all = history.getHistory();
    const filterOptions = this.buildFilterOptions(all);
    let filterSceneId = this.data.filterSceneId || '';
    if (filterSceneId && !filterOptions.some((o) => o.id === filterSceneId)) {
      filterSceneId = '';
    }
    const list = filterSceneId
      ? all.filter((row) => row.sceneId === filterSceneId)
      : all;
    let periodMins = 0;
    for (let i = 0; i < all.length; i += 1) periodMins += all[i].minutes;
    const rows = list.map((item, i) => {
      let scene = t('historySceneDefault');
      if (item.sceneId) {
        const title = resolveSceneTitle(item.sceneId);
        if (title) scene = title;
        const custom = prefs.getCustomScenes().find((s) => s.id === item.sceneId);
        if (custom) scene = custom.name;
      }
      return {
        key: `${item.id}-${item.at}-${i}`,
        id: item.id,
        sceneLine: t('historySceneLine', { scene }),
        durationLine: t('historyDurationLine', { n: item.minutes }),
        timeLine: t('historyTimeLine', { time: formatDateTime(item.at) }),
        x: 0,
        anim: false,
      };
    });
    let filterIndex = filterOptions.findIndex((o) => o.id === filterSceneId);
    if (filterIndex < 0) filterIndex = 0;
    const ot = p0.readOvertimeStats();
    const showInsight = p0.getShowOvertimeInsight();
    let overtimeInsightLine = t('overtimeInsightEmpty');
    if (ot.count > 0) {
      overtimeInsightLine = t('overtimeInsightLine', {
        count: ot.count,
        mins: p0.insightMinutes(ot.ms),
      });
    }
    const streak = getStreak(all);
    const streakText =
      streak > 0 ? t('streakDays', { n: streak }) : t('streakNone');
    const week = retention.weekInsight(all);
    const weekFilled = formatWeekInsightLine(week);
    const weekLine = weekFilled || t('weekInsightEmpty');
    try {
      wx.setNavigationBarTitle({ title: t('tabRecords') });
    } catch (e) {
      /* ignore */
    }
    this.setData({
      tabTitle: t('tabRecords'),
      weekStatsLabel: t('weekStatsLabel'),
      weekStatsCountLabel: t('weekStatsCountLabel'),
      weekStatsMinsLabel: t('weekStatsMinsLabel'),
      customUnit: t('customUnit'),
      historyLabel: t('historyLabel'),
      historyEmpty: t('historyEmpty'),
      historyFilterLabel: t('historyFilterLabel'),
      historyFilterAll: t('historyFilterAll'),
      historyDelete: t('historyDelete'),
      historyClear: t('historyClear'),
      filterOptions,
      filterIndex,
      filterSceneId,
      filterLabel: this.filterLabelFor(filterSceneId, filterOptions),
      periodCount: all.length,
      periodMins,
      overtimeInsightTitle: t('overtimeInsightTitle'),
      overtimeInsightLine,
      overtimeInsightHint:
        ot.count > 0 ? t('overtimeInsightTip') : t('overtimeInsightHint'),
      showOvertimeInsight: showInsight,
      streakLabel: t('streakLabel'),
      streakText,
      weekInsightVisible: true,
      weekInsightEmpty: !weekFilled,
      weekInsightTitle: t('weekInsightTitle'),
      weekInsightLine: weekLine,
      shareLabel: t('shareLabel'),
      shareCopyLabel: t('shareCopyAction'),
      exportLabel: t('exportLabel'),
      rows,
    });
  },

  sceneLabelForRow(row) {
    let scene = t('historySceneDefault');
    if (row && row.sceneId) {
      const title = resolveSceneTitle(row.sceneId);
      if (title) scene = title;
      const custom = prefs.getCustomScenes().find((s) => s.id === row.sceneId);
      if (custom) scene = custom.name;
    }
    return scene;
  },

  buildExportCsv() {
    return history.exportHistoryCsv(
      (row) => this.sceneLabelForRow(row),
      t('exportCsvHeader'),
    );
  },

  copyCsvFallback(csv) {
    wx.setClipboardData({
      data: csv,
      success: () => {
        wx.showToast({ title: t('exportDone'), icon: 'none' });
      },
      fail: () => {
        wx.showToast({ title: t('exportFailed'), icon: 'none' });
      },
    });
  },

  onExportCsv() {
    const csv = this.buildExportCsv();
    const fs = wx.getFileSystemManager();
    const path = `${wx.env.USER_DATA_PATH}/5min-history.csv`;
    try {
      fs.writeFileSync(path, csv, 'utf8');
    } catch (e) {
      this.copyCsvFallback(csv);
      return;
    }
    if (typeof wx.shareFileMessage === 'function') {
      wx.shareFileMessage({
        filePath: path,
        fileName: '5min-history.csv',
        success: () => {
          wx.showToast({ title: t('exportDone'), icon: 'none' });
        },
        fail: () => {
          if (typeof wx.openDocument === 'function') {
            wx.openDocument({
              filePath: path,
              fileType: 'csv',
              showMenu: true,
              success: () => {
                wx.showToast({ title: t('exportDone'), icon: 'none' });
              },
              fail: () => this.copyCsvFallback(csv),
            });
            return;
          }
          this.copyCsvFallback(csv);
        },
      });
      return;
    }
    if (typeof wx.openDocument === 'function') {
      wx.openDocument({
        filePath: path,
        fileType: 'csv',
        showMenu: true,
        success: () => {
          wx.showToast({ title: t('exportDone'), icon: 'none' });
        },
        fail: () => this.copyCsvFallback(csv),
      });
      return;
    }
    this.copyCsvFallback(csv);
  },

  buildShareText() {
    const summary = history.shareSummaryValues();
    let text = t('shareText', {
      count: summary.count,
      mins: summary.minutes,
      streak: summary.streak,
    });
    const milestone = retention.milestoneForStreak(summary.streak);
    if (milestone > 0 && summary.streak === milestone) {
      text = `${text}\n${t('milestoneToast', { n: String(milestone) })}`;
    } else if (milestone > 0) {
      text = `${text}\n${t('streakMilestoneHit', { n: String(milestone) })}`;
    }
    return text;
  },

  onShareAppMessage() {
    const summary = history.shareSummaryValues();
    const week = retention.weekInsight();
    let title = t('weeklyShareCard');
    if (summary.streak > 0) {
      const milestone = retention.milestoneForStreak(summary.streak);
      if (milestone > 0 && summary.streak === milestone) {
        title = `${t('weeklyShareCard')} · ${t('streakMilestoneHit', {
          n: String(summary.streak),
        })}`;
      } else {
        title = `${t('weeklyShareCard')} · ${t('streakDays', {
          n: summary.streak,
        })}`;
      }
    }
    const desc = t('shareText', {
      count: summary.count,
      mins: summary.minutes,
      streak: summary.streak,
    });
    const weekLine = t('weekInsightLine', {
      this: String(week.thisCount),
      last: String(week.lastCount),
    });
    return {
      title,
      path: '/pages/index/index',
      imageUrl: '/assets/share.png',
      // Richer preview text for friends feed / chat cards.
      desc: `${desc}\n${weekLine}`,
    };
  },

  onCopyShare() {
    const text = this.buildShareText();
    wx.setClipboardData({
      data: text,
      success: () => {
        wx.showToast({
          title: t('shareCopied'),
          icon: 'none',
        });
      },
      fail: () => {
        wx.showToast({
          title: t('shareFailed'),
          icon: 'none',
        });
      },
    });
  },

  onFilterChange(e) {
    const idx = Number(e.detail.value) || 0;
    const opt = this.data.filterOptions[idx];
    if (!opt) return;
    this._openIndex = -1;
    this.setData({ filterSceneId: opt.id, filterIndex: idx });
    this.reload();
  },

  closeOpenSwipe() {
    const open = this._openIndex;
    if (open < 0) return;
    this.setData({
      [`rows[${open}].x`]: 0,
      [`rows[${open}].anim`]: true,
    });
    this._openIndex = -1;
  },

  onSwipeStart(e) {
    const index = Number(e.currentTarget.dataset.index);
    if (Number.isNaN(index)) return;
    const touch = e.touches && e.touches[0];
    if (!touch) return;
    if (this._openIndex >= 0 && this._openIndex !== index) {
      this.closeOpenSwipe();
    }
    const row = this.data.rows[index];
    const startX = row && typeof row.x === 'number' ? row.x : 0;
    this.setData({ [`rows[${index}].anim`]: false });
    this._swipe = {
      index,
      startPageX: touch.pageX,
      startPageY: touch.pageY,
      startX,
      moved: false,
      horizontal: null,
    };
  },

  onSwipeMove(e) {
    const s = this._swipe;
    if (!s) return;
    const touch = e.touches && e.touches[0];
    if (!touch) return;
    const dx = touch.pageX - s.startPageX;
    const dy = touch.pageY - s.startPageY;
    if (s.horizontal === null) {
      if (Math.abs(dx) < 6 && Math.abs(dy) < 6) return;
      s.horizontal = Math.abs(dx) > Math.abs(dy);
    }
    if (!s.horizontal) return;
    s.moved = true;
    const max = this._deleteW || 75;
    let next = s.startX + dx;
    if (next > 0) next = 0;
    if (next < -max) next = -max;
    this.setData({ [`rows[${s.index}].x`]: next });
  },

  onSwipeEnd() {
    const s = this._swipe;
    this._swipe = null;
    if (!s) return;
    if (!s.horizontal) {
      this.setData({ [`rows[${s.index}].anim`]: false });
      return;
    }
    const max = this._deleteW || 75;
    const cur = (this.data.rows[s.index] && this.data.rows[s.index].x) || 0;
    const open = cur <= -max * 0.45;
    const x = open ? -max : 0;
    this.setData({
      [`rows[${s.index}].x`]: x,
      [`rows[${s.index}].anim`]: true,
    });
    this._openIndex = open ? s.index : -1;
  },

  onDeleteRow(e) {
    const id = e.currentTarget.dataset.id;
    if (!id) return;
    wx.showModal({
      title: t('historyDelete'),
      content: t('historyDeleteConfirm'),
      confirmText: t('historyDelete'),
      cancelText: t('cancelLabel'),
      confirmColor: '#fa5151',
      success: (res) => {
        if (!res.confirm) {
          this.closeOpenSwipe();
          return;
        }
        history.deleteSession(id);
        this._openIndex = -1;
        this.reload();
      },
    });
  },

  onClearHistory() {
    wx.showModal({
      title: t('historyClear'),
      content: t('historyClearConfirm'),
      confirmText: t('historyClear'),
      cancelText: t('cancelLabel'),
      confirmColor: '#fa5151',
      success: (res) => {
        if (!res.confirm) return;
        history.clearHistory();
        this.reload();
      },
    });
  },
});
