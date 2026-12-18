/**
 * Copyright 2026 MA HONG
 * Licensed under the Apache License, Version 2.0
 */

const { t, getLocale } = require('../../utils/i18n');
const {
  DEFAULT_MIN,
  sceneById,
  buildScenePicker,
  resolveSceneTitle,
  statusDoneText,
  notifyBodyText,
  CHIP_N,
} = require('../../utils/catalog');
const {
  getTodayStats,
  recordCompletedSession,
  statsMinutes,
} = require('../../utils/stats');
const history = require('../../utils/history');
const {
  alertFinishStrong,
  clearAlerts,
  unlockAlertAudio,
  setFinishAlertPending,
  clearFinishAlertPending,
  realertFinishIfPending,
} = require('../../utils/alert');
const { drawDigitalWatch } = require('../../utils/digitalWatch');
const {
  initAmbient,
  getAmbientMode,
  setAmbientMode,
  pauseAmbient,
} = require('../../utils/ambient');
const prefs = require('../../utils/prefs');
const p0 = require('../../utils/p0Features');
const retention = require('../../utils/retention');
const pageLifecycle = require('../../behaviors/pageLifecycle');
const sceneListFilter = require('../../utils/sceneListFilter');
const groupShare = require('../../utils/groupShare');
const { getTimerEndTmplId } = require('../../utils/subscribeNudge');
const growth = require('../../utils/mpGrowth');
const { getPixelRatio } = require('../../utils/systemInfo');
const {
  formatTime,
  formatOvertime,
  visualPhase: visualPhaseOf,
  phaseColor,
} = require('../../services/timer');

const WARN_MS = 60 * 1000;

function visualPhase(remainMs, running, finished) {
  return visualPhaseOf(remainMs, running, finished, WARN_MS);
}

Page({
  behaviors: [pageLifecycle],
  data: {
    brandTitle: '',
    stageLabel: '',
    actionsLabel: '',
    timeText: formatTime(DEFAULT_MIN * 60 * 1000),
    statusText: '',
    statsText: '',
    statsEmpty: true,
    statsLabel: '',
    statsCountText: '',
    statsMinutesText: '',
    statsCountUnit: '',
    statsMinutesUnit: '',
    primaryLabel: '',
    resetLabel: '',
    canReset: false,
    running: false,
    phase: 'idle',
    sceneTriggerLabel: '',
    scenePlaceholder: false,
    sceneRange: [[], []],
    sceneIndex: [0, 1],
    suggestedChips: [],
    canvasCss: 260,
    ambient: 'off',
    showIgnore: false,
    finishIgnoreLabel: '',
    showRitual: false,
    ritualTitle: '',
    ritualStepUp: '',
    ritualStepStretch: '',
    ritualStepLeave: '',
    ritualDone: '',
    ritualSkip: '',
    ritualUp: false,
    ritualStretch: false,
    ritualLeave: false,
    streakRecoverVisible: false,
    streakRecoverHint: '',
    showNudgeBanner: false,
    nudgeBannerTitle: '',
    nudgeBannerBody: '',
    nudgeBannerAction: '',
    nudgeBannerDismiss: '',
    showMilestone: false,
    milestoneTitle: '',
    showSubscribePrompt: false,
    subscribeNudgeTitle: '',
    subscribeNudgeBody: '',
    subscribeLater: '',
    subscribeAllow: '',
    sceneSheetVisible: false,
    sceneSearchQuery: '',
    sceneFilterGroupId: '',
    sceneFilterChips: [],
    sceneSheetRows: [],
    sceneSheetEmpty: '',
    sceneSearchPlaceholder: '',
    scenesLabel: '',
    sceneFilterAll: '',
    milestoneSubscribeAction: '',
    profilePill: '',
  },

  totalMs: DEFAULT_MIN * 60 * 1000,
  remainMs: DEFAULT_MIN * 60 * 1000,
  running: false,
  finished: false,
  finishedHandled: false,
  endAt: 0,
  tickTimer: null,
  activeSceneId: null,
  lastRecordedSessionId: '',
  inOvertime: false,
  overtimeAt: 0,
  overtimeMs: 0,
  scenePicker: null,
  canvas: null,
  ctx: null,
  lastLocale: '',

  noop() {},

  onLoad(options) {
    this._boot = growth.parseLaunchOptions(options);
    const ambient = initAmbient();
    this.migrateLegacyCustomMinIfNeeded();
    const custom = prefs.getCustomMin(DEFAULT_MIN);
    const toilet = sceneById('toilet');
    const customScenes = prefs.getCustomScenes();
    // 默认场景：如厕 · 5 分钟；否则匹配自定义场景，再退回纯时长
    if (toilet && custom === toilet.min) {
      this.setPreset(toilet.min, toilet.id);
    } else {
      const match = customScenes.find((s) => s.min === custom);
      if (match) {
        this.setPreset(match.min, match.id);
      } else {
        this.totalMs = custom * 60 * 1000;
        this.remainMs = this.totalMs;
        this.activeSceneId = null;
      }
    }
    this.setData({ ambient });
    this.applyLabels(true);
    this.refreshStats();
    this.refreshRetentionUi();
    this.refreshUi();
  },

  onReady() {
    this.initCanvas();
  },

  reopenCanvasSoon() {
    this.canvas = null;
    this.ctx = null;
    if (this._canvasReopenTimer) {
      clearTimeout(this._canvasReopenTimer);
      this._canvasReopenTimer = 0;
    }
    // Wait for wx:if canvas to mount after overlays / scene sheet close.
    const run = () => {
      this._canvasReopenTimer = 0;
      this.initCanvas();
    };
    const delay = () => {
      this._canvasReopenTimer = setTimeout(run, 16);
    };
    if (typeof wx !== 'undefined' && typeof wx.nextTick === 'function') {
      wx.nextTick(delay);
    } else {
      this._canvasReopenTimer = setTimeout(run, 48);
    }
  },

  onShow() {
    this.preparePage();
    growth.enableShareMenus();
    const locale = getLocale();
    if (locale !== this.lastLocale) {
      this.lastLocale = locale;
      this.applyLabels(true);
      this.refreshUi();
    }
    this.setData({ ambient: getAmbientMode() });
    this.consumePendingScene();
    this.applyBootQueryOnce();
    this.syncActiveCustomScene();
    this.refreshStats();
    this.refreshRetentionUi();
    // Always attempt finish re-alert (pageLifecycle also calls; cooldown dedupes).
    realertFinishIfPending();
    if (
      !this.canvas &&
      !this.data.sceneSheetVisible &&
      !this.data.showRitual &&
      !this.data.showSubscribePrompt
    ) {
      this.reopenCanvasSoon();
    }
    if (this.running && this.endAt) {
      this.tick();
    }
  },

  /** Deep link / share: ?scene=toilet&start=1 */
  applyBootQueryOnce() {
    const boot = this._boot;
    if (!boot || boot._applied) return;
    boot._applied = true;
    const sid = boot.scene;
    if (sid && sceneById(sid)) {
      this.selectScene(sid);
    } else if (sid) {
      // custom scene id
      const custom = prefs.getCustomScenes().find((s) => s.id === sid);
      if (custom) this.selectScene(custom.id);
    }
    if (boot.start && !this.running) {
      setTimeout(() => {
        try {
          this.onToggle();
        } catch (e) {
          /* ignore */
        }
      }, 120);
    }
  },

  onShareAppMessage(res) {
    const scene = this.activeSceneId || 'toilet';
    try {
      groupShare.captureFromShareResult(res, { scene });
    } catch (e) {
      /* ignore */
    }
    return growth.buildShareAppMessage({ scene, start: true });
  },

  onShareTimeline() {
    const scene = this.activeSceneId || 'toilet';
    return growth.buildShareTimeline({ scene, start: true });
  },

  onAddToFavorites() {
    return growth.buildFavorites();
  },

  onUnload() {
    this.stopTicker();
    clearAlerts();
    pauseAmbient();
    this.setKeepScreenOn(false);
  },

  migrateLegacyCustomMinIfNeeded() {
    if (prefs.isCustomScenesMigrated()) return;
    try {
      const scenes = prefs.getCustomScenes();
      if (scenes.length === 0) {
        const legacy = prefs.getCustomMin(DEFAULT_MIN);
        if (legacy !== DEFAULT_MIN) {
          prefs.setCustomScenes([
            {
              id: prefs.makeId(),
              name: t('customSceneMigratedName'),
              min: legacy,
            },
          ]);
          return;
        }
      }
    } finally {
      prefs.markCustomScenesMigrated();
    }
  },

  consumePendingScene() {
    const app = getApp();
    const pending =
      app && app.globalData ? app.globalData.pendingSceneId : null;
    if (!pending) return;
    if (this.running) return;
    app.globalData.pendingSceneId = null;
    this.selectScene(pending);
  },

  syncActiveCustomScene() {
    if (
      !this.running &&
      this.activeSceneId &&
      String(this.activeSceneId).indexOf('custom_') === 0
    ) {
      const found = prefs
        .getCustomScenes()
        .find((s) => s.id === this.activeSceneId);
      if (!found) {
        this.activeSceneId = null;
        this.rebuildScenePicker(false);
        this.refreshUi();
        return;
      }
      if (this.totalMs !== found.min * 60 * 1000) {
        this.setPreset(found.min, found.id);
      }
    }
    this.rebuildScenePicker(!!this.activeSceneId);
    this.refreshUi();
  },

  selectScene(id) {
    if (this.running) return;
    const custom = prefs.getCustomScenes().find((s) => s.id === id);
    if (custom) {
      prefs.setCustomMin(custom.min);
      this.setPreset(custom.min, custom.id);
      this.rebuildScenePicker(true);
      return;
    }
    const scene = sceneById(id);
    if (!scene) return;
    prefs.setCustomMin(scene.min);
    this.setPreset(scene.min, scene.id);
    this.rebuildScenePicker(true);
  },

  rebuildScenePicker(keepSelection) {
    this.scenePicker = buildScenePicker();
    const range0 = this.scenePicker.range.map((g) => ({
      id: g.id,
      label: g.label,
    }));
    let gi = 0;
    let si = 0;
    if (keepSelection && this.activeSceneId) {
      for (let i = 0; i < range0.length; i += 1) {
        const list = this.scenePicker.scenesByGroup[range0[i].id] || [];
        const idx = list.findIndex((s) => s.id === this.activeSceneId);
        if (idx >= 0) {
          gi = i;
          si = idx;
          break;
        }
      }
    }
    const group = range0[gi];
    const range1 = (
      (group && this.scenePicker.scenesByGroup[group.id]) ||
      []
    ).map((s) => ({
      id: s.id,
      label: s.label,
      min: s.min,
      title: s.title,
    }));
    const hasScene = !!this.activeSceneId;
    const selected = hasScene ? range1[si] : null;
    const suggested = this.scenePicker.suggested || [];
    const chipSeen = Object.create(null);
    const suggestedChips = [];
    for (let i = 0; i < suggested.length && suggestedChips.length < CHIP_N; i += 1) {
      const id = suggested[i];
      if (!id || chipSeen[id]) continue;
      chipSeen[id] = true;
      const title = resolveSceneTitle(id);
      if (!title) continue;
      suggestedChips.push({
        id,
        title,
        active: id === this.activeSceneId,
      });
    }
    this.setData({
      sceneRange: [range0, range1],
      sceneIndex: [gi, si],
      sceneTriggerLabel: selected
        ? selected.label
        : t('scenePlaceholder'),
      scenePlaceholder: !hasScene,
      suggestedChips,
    });
  },

  onSuggestedChip(e) {
    if (this.running) return;
    const id = e.currentTarget.dataset.id;
    if (!id) return;
    this.selectScene(id);
  },

  applyLabels(rebuildScenes) {
    this.setData({
      stageLabel: t('stageLabel'),
      actionsLabel: t('actionsLabel'),
    });
    if (rebuildScenes) this.rebuildScenePicker(true);
  },

  initCanvas() {
    const query = this.createSelectorQuery();
    query
      .select('#progressCanvas')
      .fields({ node: true, size: true })
      .exec((res) => {
        const info = res && res[0];
        if (!info || !info.node) return;
        const canvas = info.node;
        const ctx = canvas.getContext('2d');
        const dpr = getPixelRatio() || 1;
        const css = Math.round(info.width || 260);
        canvas.width = css * dpr;
        canvas.height = css * dpr;
        ctx.scale(dpr, dpr);
        this.canvas = canvas;
        this.ctx = ctx;
        if (css !== this.data.canvasCss) {
          this.setData({ canvasCss: css });
        }
        this.drawDial(
          this.totalMs > 0 ? this.remainMs / this.totalMs : 0,
          formatTime(this.remainMs),
          this.data.phase
        );
      });
  },

  drawDial(ratio, timeText, phase) {
    const ctx = this.ctx;
    if (!ctx || !this.canvas) return;
    const size = this.data.canvasCss;
    const progress = Math.max(0, Math.min(1, ratio));
    const stroke = size * (8.5 / 120);
    const inset = stroke / 2;
    const r = size / 2 - inset;
    const cx = size / 2;
    const cy = size / 2;
    const ringColor = phaseColor(phase, 'ring');
    const trackColor = phaseColor(phase, 'track');
    const timeColor = phaseColor(phase, 'time');

    ctx.clearRect(0, 0, size, size);

    ctx.beginPath();
    ctx.arc(cx, cy, r, 0, Math.PI * 2);
    ctx.strokeStyle = trackColor;
    ctx.lineWidth = stroke;
    ctx.lineCap = 'round';
    ctx.stroke();

    if (progress > 0) {
      ctx.beginPath();
      ctx.arc(
        cx,
        cy,
        r,
        -Math.PI / 2,
        -Math.PI / 2 + progress * Math.PI * 2,
        false
      );
      ctx.strokeStyle = ringColor;
      ctx.lineWidth = stroke;
      ctx.lineCap = 'round';
      ctx.stroke();
    }

    // Colon blink while countdown or overtime is actively ticking.
    drawDigitalWatch(ctx, size, timeText, timeColor, {
      blinking: !!(this.running || this.inOvertime),
    });
  },

  refreshStats() {
    const stats = getTodayStats();
    if (stats.count <= 0) {
      this.setData({
        statsEmpty: true,
        statsText: `${t('dailyStatsLabel')} · ${t('dailyStatsEmpty')}`,
        statsLabel: t('dailyStatsLabel'),
        statsCountText: '',
        statsMinutesText: '',
        statsCountUnit: t('dailyStatsCountUnit'),
        statsMinutesUnit: t('dailyStatsMinutesUnit'),
      });
      return;
    }
    const minutes = statsMinutes(stats.totalMs);
    this.setData({
      statsEmpty: false,
      statsText: '',
      statsLabel: t('dailyStatsLabel'),
      statsCountText: String(stats.count),
      statsMinutesText: String(minutes),
      statsCountUnit: t('dailyStatsCountUnit'),
      statsMinutesUnit: t('dailyStatsMinutesUnit'),
    });
  },

  refreshRetentionUi() {
    const snap = retention.retentionSnapshot();
    const hit = retention.consumeNewMilestone(snap.streak);
    if (hit) {
      this._milestoneHit = hit;
    }
    const milestone = this._milestoneHit || 0;
    const showNudge = !!snap.showNudge;
    const showMilestone = !!milestone;
    this.setData({
      streakRecoverVisible: !!snap.recover && snap.streak <= 0,
      streakRecoverHint: t('streakRecoverHint'),
      showNudgeBanner: showNudge,
      nudgeBannerTitle: t('nudgeBannerTitle'),
      nudgeBannerBody: t('nudgeBannerBody'),
      nudgeBannerAction: t('nudgeBannerAction'),
      nudgeBannerDismiss: t('nudgeBannerDismiss'),
      showMilestone,
      milestoneTitle: milestone
        ? t('milestoneToast', { n: String(milestone) })
        : '',
      subscribeNudgeTitle: t('subscribeNudgeTitle'),
      subscribeNudgeBody: t('subscribeNudgeBody'),
      subscribeLater: t('subscribeLater'),
      subscribeAllow: t('subscribeAllow'),
      milestoneSubscribeAction: t('milestoneSubscribeAction'),
    });
    this.maybeScenePackOnboard();
  },

  /** 新用户一次：日常场景模板 */
  maybeScenePackOnboard() {
    if (prefs.isScenePackOnboarded()) return;
    if (this.data.showRitual || this.data.showSubscribePrompt) return;
    if (this.running || this.finished) return;
    if (prefs.getCustomScenes().length > 0) {
      prefs.markScenePackOnboarded();
      return;
    }
    prefs.markScenePackOnboarded();
    try {
      wx.showModal({
        title: t('scenePackOnboardTitle'),
        content: t('scenePackOnboardBody'),
        confirmText: t('scenePackOnboardOk'),
        cancelText: t('scenePackOnboardSkip'),
        success: (res) => {
          if (!res || !res.confirm) return;
          try {
            require('../../utils/scenePacks').applyScenePack('daily', t);
            wx.showToast({ title: t('scenePackApplied'), icon: 'none' });
            this.applyLabels(true);
            this.refreshUi();
          } catch (e) {
            /* ignore */
          }
        },
      });
    } catch (e) {
      /* ignore */
    }
  },


  requestSubscribeOnTimerStart() {
    // Authorize daily + milestone + timer_end (up to 3) on user start gesture.
    // Prefer timer_end quota so background finish can still notify.
    const timerEndId = getTimerEndTmplId();
    if (retention.getSubscribeNudgeAuth() === 'accept' && !timerEndId) {
      return;
    }
    retention.requestSubscribeNudge().then((res) => {
      const endAccept =
        !!(
          timerEndId &&
          res &&
          res.result &&
          res.result[timerEndId] === 'accept'
        );
      if (!endAccept || !this.endAt) return;
      try {
        const dispatch = require('../../utils/subscribeDispatch');
        dispatch.enqueue('timer_end', {
          scene: this.notifySceneName(),
          remindAt: new Date(this.endAt),
          endAt: this.endAt,
          tip: t('timerEndSubscribeTip'),
          page: growth.deepLinkPath(this.activeSceneId || 'toilet', false),
        });
        dispatch.flushOnce().catch(() => {});
      } catch (e) {
        /* ignore */
      }
      wx.showToast({ title: t('timerEndSubscribeReady'), icon: 'none' });
    });
  },

  onOpenSceneSheet() {
    if (this.running) return;
    this._allSceneRows = sceneListFilter.flattenSceneRows(
      this.scenePicker || buildScenePicker(),
    );
    const chips = (this.scenePicker && this.scenePicker.range
      ? this.scenePicker.range
      : []
    ).map((g) => ({ id: g.id, label: g.label }));
    // Drop canvas node while sheet is open (native canvas stacks above masks).
    this.canvas = null;
    this.ctx = null;
    this.setData({
      sceneSheetVisible: true,
      sceneSearchQuery: '',
      sceneFilterGroupId: '',
      sceneFilterChips: chips,
      sceneSearchPlaceholder: t('sceneSearchPlaceholder'),
      scenesLabel: t('scenesLabel'),
      sceneFilterAll: t('sceneFilterAll'),
      sceneSheetEmpty: t('sceneFilterEmpty'),
    });
    this.refreshSceneSheetRows();
  },

  onCloseSceneSheet() {
    this.setData({ sceneSheetVisible: false, sceneSearchQuery: '' }, () => {
      this.reopenCanvasSoon();
    });
  },

  onSceneSearchInput(e) {
    this.setData({ sceneSearchQuery: (e.detail && e.detail.value) || '' });
    this.refreshSceneSheetRows();
  },

  onSceneFilterChip(e) {
    const id = (e.currentTarget && e.currentTarget.dataset && e.currentTarget.dataset.id) || '';
    this.setData({ sceneFilterGroupId: id });
    this.refreshSceneSheetRows();
  },

  refreshSceneSheetRows() {
    const rows = sceneListFilter.filterSceneRows(this._allSceneRows || [], {
      query: this.data.sceneSearchQuery,
      groupId: this.data.sceneFilterGroupId,
    });
    this.setData({ sceneSheetRows: rows });
  },

  onPickSceneRow(e) {
    const id = e.currentTarget.dataset.id;
    if (!id) return;
    this.selectScene(id);
    this.onCloseSceneSheet();
  },

  onHomeLongPress() {
    const pins = ((this.scenePicker && this.scenePicker.suggested) || ['toilet', 'brush']).slice(0, 3);
    const itemList = [];
    const actions = [];
    if (this.running) {
      itemList.push(t('homeLongPressPause'));
      actions.push('pause');
    } else {
      itemList.push(t('homeLongPressStart'));
      actions.push('start');
    }
    itemList.push(t('homeLongPressReset'));
    actions.push('reset');
    pins.forEach((id) => {
      const title = resolveSceneTitle(id);
      if (!title) return;
      itemList.push(`${t('homeQuickScene')}: ${title}`);
      actions.push(`scene:${id}`);
    });
    wx.showActionSheet({
      itemList: itemList.slice(0, 6),
      success: (res) => {
        const act = actions[res.tapIndex];
        if (!act) return;
        if (act === 'pause' || act === 'start') {
          try {
            this.onToggle();
          } catch (e) {
            /* ignore */
          }
          return;
        }
        if (act === 'reset') {
          try {
            this.onReset();
          } catch (e2) {
            /* ignore */
          }
          return;
        }
        if (act.indexOf('scene:') === 0) {
          const sid = act.slice(6);
          if (this.running) return;
          this.selectScene(sid);
          setTimeout(() => {
            try {
              this.onToggle();
            } catch (e3) {
              /* ignore */
            }
          }, 40);
        }
      },
    });
  },

  onMilestoneSubscribe() {
    this.onSubscribeAllow();
    if (this._milestoneHit) {
      try {
        const dispatch = require('../../utils/subscribeDispatch');
        dispatch.enqueue('milestone', { days: this._milestoneHit });
        dispatch.flushOnce().catch(() => {});
      } catch (e) {
        /* ignore */
      }
    }
  },

  onNudgeBannerDismiss() {
    retention.dismissNudgeBannerToday();
    this.setData({ showNudgeBanner: false });
  },

  onNudgeBannerAction() {
    retention.dismissNudgeBannerToday();
    this.setData({ showNudgeBanner: false });
    if (this.running) return;
    // 一键：切到如厕场景并开始
    try {
      this.selectScene('toilet');
    } catch (e) {
      /* ignore */
    }
    setTimeout(() => {
      if (!this.running && !this.finished) {
        try {
          this.onToggle();
        } catch (e) {
          /* ignore */
        }
      }
    }, 60);
  },

  onMilestoneDismiss() {
    this._milestoneHit = 0;
    this.setData({ showMilestone: false, milestoneTitle: '' });
  },

  maybePromptSubscribeNudge() {
    if (retention.getSubscribeNudgeAuth() === 'accept') return;
    if (retention.isSubscribePromptedToday()) return;
    if (this.data.showRitual || this.data.showSubscribePrompt) return;
    retention.markSubscribePromptedToday();
    // 卸载 canvas，避免原生层盖住订阅提醒遮罩（同仪式弹层）
    this.canvas = null;
    this.ctx = null;
    this.setData({
      showSubscribePrompt: true,
      subscribeNudgeTitle: t('subscribeNudgeTitle'),
      subscribeNudgeBody: t('subscribeNudgeBody'),
      subscribeLater: t('subscribeLater'),
      subscribeAllow: t('subscribeAllow'),
    });
  },

  onSubscribeLater() {
    this.setData({ showSubscribePrompt: false });
    this.reopenCanvasSoon();
  },

  onSubscribeAllow() {
    this.setData({ showSubscribePrompt: false });
    this.reopenCanvasSoon();
    retention.requestSubscribeNudge().then((res) => {
      if (res && res.empty) {
        wx.showToast({ title: t('subscribeNudgeBody'), icon: 'none' });
        return;
      }
      if (res && res.ok) {
        retention.setNudgeEnabled(true);
        try {
          const dispatch = require('../../utils/subscribeDispatch');
          dispatch.enqueue('daily');
          dispatch.flushOnce().catch(() => {});
        } catch (e) {
          /* ignore */
        }
        wx.showToast({ title: t('subscribeIntentOk'), icon: 'none' });
      }
    });
  },

  commitOvertimeToHistoryIfNeeded() {
    if (!this.inOvertime || this.overtimeMs <= 0 || !this.lastRecordedSessionId) return;
    const ot = this.overtimeMs;
    history.updateSessionElapsed(
      this.lastRecordedSessionId,
      this.totalMs + this.overtimeMs
    );
    p0.recordOvertime(ot);
    this.refreshStats();
  },

  clearOvertimeState() {
    this.inOvertime = false;
    this.overtimeAt = 0;
    this.overtimeMs = 0;
  },

  resetToIdleAfterFinish() {
    this.stopTicker();
    clearAlerts();
    clearFinishAlertPending();
    this.finishedHandled = false;
    this.clearOvertimeState();
    this.lastRecordedSessionId = '';
    this.remainMs = this.totalMs;
    this.running = false;
    this.finished = false;
    this.endAt = 0;
    this.setKeepScreenOn(false);
    if (this.data.showRitual || this.data.showSubscribePrompt) {
      this.setData({ showRitual: false, showSubscribePrompt: false });
      this.reopenCanvasSoon();
    }
    this.refreshUi();
  },

  onIgnoreFinish() {
    if (!this.lastRecordedSessionId) return;
    history.deleteSession(this.lastRecordedSessionId);
    this.lastRecordedSessionId = '';
    this.refreshStats();
    this.resetToIdleAfterFinish();
  },

  /** Lightweight tick path — dial / status / phase only (avoids full setData churn). */
  refreshTickUi() {
    const remain = this.remainMs;
    const running = this.running;
    const finished = this.finished;
    let phase = visualPhase(remain, running, finished);
    let timeText = formatTime(remain);

    if (this.inOvertime) {
      timeText = `+${formatOvertime(this.overtimeMs)}`;
      phase = 'done';
    }

    let primaryLabel = t('start');
    if (finished && !running) primaryLabel = t('again');
    else if (running) primaryLabel = t('pause');
    else if (remain < this.totalMs && remain > 0) primaryLabel = t('resume');

    let statusText = t('statusIdle');
    if (this.inOvertime) {
      statusText = t('statusOvertime', { n: formatOvertime(this.overtimeMs) });
    } else if (finished || remain <= 0) statusText = statusDoneText(this.activeSceneId);
    else if (running && remain <= WARN_MS) statusText = t('statusWarn');
    else if (running) statusText = t('statusRunning');
    else if (remain < this.totalMs) statusText = t('statusPaused');

    const dialProgress = this.inOvertime ? 0 : (this.totalMs > 0 ? remain / this.totalMs : 0);

    this.setData({
      timeText,
      statusText,
      primaryLabel,
      canReset: running || remain < this.totalMs || finished,
      running,
      phase,
      showIgnore: finished && !!this.lastRecordedSessionId,
    });

    this.drawDial(dialProgress, timeText, phase);
  },

  refreshUi() {
    const remain = this.remainMs;
    const running = this.running;
    const finished = this.finished;
    let phase = visualPhase(remain, running, finished);
    let timeText = formatTime(remain);

    if (this.inOvertime) {
      timeText = `+${formatOvertime(this.overtimeMs)}`;
      phase = 'done';
    }

    let primaryLabel = t('start');
    if (finished && !running) primaryLabel = t('again');
    else if (running) primaryLabel = t('pause');
    else if (remain < this.totalMs && remain > 0) primaryLabel = t('resume');

    let statusText = t('statusIdle');
    if (this.inOvertime) {
      statusText = t('statusOvertime', { n: formatOvertime(this.overtimeMs) });
    } else if (finished || remain <= 0) statusText = statusDoneText(this.activeSceneId);
    else if (running && remain <= WARN_MS) statusText = t('statusWarn');
    else if (running) statusText = t('statusRunning');
    else if (remain < this.totalMs) statusText = t('statusPaused');

    let brandTitle = t('brandTitle');
    if (this.activeSceneId) {
      const title = resolveSceneTitle(this.activeSceneId);
      if (title) brandTitle = title;
    }
    try {
      // Batch 1: show remaining clock in the nav bar while active (WeChat has no OS timer surface).
      let navTitle = brandTitle || t('brandTitle');
      if (running || (remain < this.totalMs && remain > 0) || this.inOvertime || finished) {
        navTitle = `${timeText} · ${navTitle}`;
        if (navTitle.length > 18) navTitle = timeText;
      }
      wx.setNavigationBarTitle({ title: navTitle });
    } catch (e) {
      /* ignore */
    }

    const dialProgress = this.inOvertime ? 0 : (this.totalMs > 0 ? remain / this.totalMs : 0);

    this.setData({
      timeText,
      statusText,
      primaryLabel,
      resetLabel: t('reset'),
      canReset: running || remain < this.totalMs || finished,
      running,
      phase,
      brandTitle,
      scenePlaceholder: !this.activeSceneId,
      ambient: getAmbientMode(),
      showIgnore: finished && !!this.lastRecordedSessionId,
      finishIgnoreLabel: t('finishIgnore'),
    });

    this.drawDial(dialProgress, timeText, phase);
  },

  onDialTap() {
    if (!this.finished || this.running) return;
    const vars = {
      n: Math.max(1, Math.round(this.totalMs / 60000)),
      scene: this.notifySceneName(),
    };
    const alerts = p0.resolveFinishAlerts(prefs);
    alertFinishStrong({
      title: t('notifyTitle', vars),
      body: notifyBodyText(this.activeSceneId, vars),
      withNotify: alerts.withNotify,
      withVibrate: alerts.withVibrate,
      withTone: alerts.withTone,
    });
  },

  setKeepScreenOn(on) {
    try {
      wx.setKeepScreenOn({ keepScreenOn: !!on });
    } catch (e) {
      /* ignore */
    }
  },

  stopTicker() {
    if (this.tickTimer) {
      clearInterval(this.tickTimer);
      this.tickTimer = null;
    }
  },

  startTicker() {
    this.stopTicker();
    this.lastTickDial = '';
    this.tickTimer = setInterval(() => this.tick(), 200);
  },

  /** Redraw canvas only — keeps colon blink at tick rate without setData churn. */
  paintDialOnly(timeText, phase) {
    const remain = this.remainMs;
    const dialProgress = this.inOvertime
      ? 0
      : this.totalMs > 0
        ? remain / this.totalMs
        : 0;
    this.drawDial(dialProgress, timeText, phase);
  },

  fireWarnMinuteIfNeeded() {
    if (!prefs.getWarnMinute() || this.warnMinuteFired || this.totalMs <= WARN_MS) {
      return;
    }
    if (this.remainMs > WARN_MS) return;
    this.warnMinuteFired = true;
    const alerts = p0.resolveFinishAlerts(prefs);
    if (!alerts.withVibrate && !alerts.withTone) return;
    try {
      if (alerts.withVibrate && typeof wx.vibrateShort === 'function') {
        wx.vibrateShort({ type: 'medium' });
      }
    } catch (e) {
      /* ignore */
    }
  },

  tick() {
    if (this.inOvertime) {
      this.overtimeMs = Math.max(0, Date.now() - this.overtimeAt);
      const dial = `+${formatOvertime(this.overtimeMs)}`;
      if (dial !== this.lastTickDial) {
        this.lastTickDial = dial;
        this.refreshTickUi();
      } else {
        // ~200ms ticks so Date.now()/500 colon phase actually flips.
        this.paintDialOnly(dial, 'done');
      }
      return;
    }
    if (!this.running || !this.endAt) return;
    const remain = Math.max(0, this.endAt - Date.now());
    this.remainMs = remain;
    if (remain <= 0) {
      this.onFinished();
      return;
    }
    this.fireWarnMinuteIfNeeded();
    const dial = formatTime(remain);
    // Throttle setData to ~1Hz when only the dial second changes.
    if (dial !== this.lastTickDial) {
      this.lastTickDial = dial;
      this.refreshTickUi();
    } else {
      this.paintDialOnly(dial, visualPhase(remain, true, false));
    }
  },

  onFinished() {
    if (this.finishedHandled) return;
    this.finishedHandled = true;
    this.running = false;
    this.finished = true;
    this.remainMs = 0;
    this.endAt = 0;
    this.setKeepScreenOn(false);
    const rec = recordCompletedSession(this.totalMs, this.activeSceneId || '');
    this.lastRecordedSessionId = rec.id || '';
    if (rec.stats) {
      this.refreshStats();
    }
    this.inOvertime = true;
    this.overtimeAt = Date.now();
    this.overtimeMs = 0;
    this.startTicker();
    this.refreshUi();
    const vars = {
      n: Math.max(1, Math.round(this.totalMs / 60000)),
      scene: this.notifySceneName(),
    };
    const alerts = p0.resolveFinishAlerts(prefs);
    const finishOpts = {
      title: t('notifyTitle', vars),
      body: notifyBodyText(this.activeSceneId, vars),
      withNotify: alerts.withNotify,
      withVibrate: alerts.withVibrate,
      withTone: alerts.withTone,
    };
    // Keep for App/page onShow re-alert (local only — no server push).
    setFinishAlertPending(finishOpts);
    alertFinishStrong(finishOpts);
    this.refreshRetentionUi();
    this.maybeShowRitual();
    this.maybePromptGrowthHints();
    this.queueSubscribeIntentAfterFinish();
  },

  /** 已授权时上报下发意图（服务端可接微信 send；失败不影响本机） */
  queueSubscribeIntentAfterFinish() {
    if (retention.getSubscribeNudgeAuth() !== 'accept') return;
    try {
      const dispatch = require('../../utils/subscribeDispatch');
      dispatch.enqueue('daily');
      if (this._milestoneHit) {
        dispatch.enqueue('milestone', { days: this._milestoneHit });
      }
      // timer_end usually scheduled at start; also enqueue tip-of-finish if template set
      if (getTimerEndTmplId()) {
        dispatch.enqueue('timer_end', {
          scene: this.notifySceneName(),
          tip: t('notifyTitle', {
            n: Math.max(1, Math.round(this.totalMs / 60000)),
            scene: this.notifySceneName(),
          }),
          page: growth.deepLinkPath(this.activeSceneId || 'toilet', false),
        });
      }
      dispatch.flushOnce().catch(() => {});
    } catch (e) {
      /* ignore */
    }
  },

  /** 一次计时结束只提示一项：优先「我的小程序」，其次收藏 */
  maybePromptGrowthHints() {
    if (!growth.isAddMineDismissed()) {
      this.maybePromptAddMine();
      return;
    }
    this.maybePromptFavorite();
  },

  maybePromptFavorite() {
    if (!growth.shouldPromptFavorite()) return;
    growth.markFavoritePrompted();
    try {
      wx.showToast({ title: t('mpFavoriteHint'), icon: 'none', duration: 2800 });
    } catch (e) {
      /* ignore */
    }
  },

  maybePromptAddMine() {
    if (growth.isAddMineDismissed()) {
      this.maybePromptFavorite();
      return;
    }
    growth
      .checkAddedToMyMiniProgram()
      .then((added) => {
        if (added === true) {
          growth.dismissAddMine();
          this.maybePromptFavorite();
          return;
        }
        try {
          wx.showModal({
            title: t('mpAddToMine'),
            content: t('mpAddToMineGuide'),
            cancelText: t('subscribeLater'),
            confirmText: t('confirmLabel'),
            success(res) {
              growth.dismissAddMine();
              if (!res || !res.confirm) return;
            },
            complete: () => {},
          });
        } catch (e) {
          growth.dismissAddMine();
        }
      })
      .catch(() => {
        this.maybePromptFavorite();
      });
  },

  maybeShowRitual() {
    if (p0.getStandRitual() !== p0.RITUAL_BASIC) {
      this.maybePromptSubscribeNudge();
      return;
    }
    // 卸载 canvas，避免原生层盖住仪式遮罩
    this.canvas = null;
    this.ctx = null;
    const scene = sceneById(this.activeSceneId);
    const pack = p0.resolveRitualPack(this.activeSceneId, scene && scene.group);
    const steps = pack.stepKeys || [];
    this.setData({
      showRitual: true,
      ritualTitle: t(pack.titleKey || 'standRitualTitle'),
      ritualStepUp: t(steps[0] || 'standRitualStepUp'),
      ritualStepStretch: t(steps[1] || 'standRitualStepStretch'),
      ritualStepLeave: t(steps[2] || 'standRitualStepLeave'),
      ritualDone: t('standRitualDone'),
      ritualSkip: t('standRitualSkip'),
      ritualUp: false,
      ritualStretch: false,
      ritualLeave: false,
    });
  },

  dismissRitual() {
    this.setData({ showRitual: false });
    this.reopenCanvasSoon();
    this.maybePromptSubscribeNudge();
  },

  onToggleRitualUp() {
    this.setData({ ritualUp: !this.data.ritualUp });
  },
  onToggleRitualStretch() {
    this.setData({ ritualStretch: !this.data.ritualStretch });
  },
  onToggleRitualLeave() {
    this.setData({ ritualLeave: !this.data.ritualLeave });
  },
  onRitualSkip() {
    this.dismissRitual();
  },
  onRitualDone() {
    this.dismissRitual();
  },

  notifySceneName() {
    if (this.activeSceneId) {
      const title = resolveSceneTitle(this.activeSceneId);
      if (title) return title;
    }
    return t('sceneToiletTitle');
  },

  setPreset(minutes, sceneId) {
    if (this.running) return;
    this.commitOvertimeToHistoryIfNeeded();
    this.clearOvertimeState();
    this.lastRecordedSessionId = '';
    clearAlerts();
    clearFinishAlertPending();
    this.finishedHandled = false;
    this.finished = false;
    this.totalMs = Math.max(1, minutes) * 60 * 1000;
    this.remainMs = this.totalMs;
    this.activeSceneId = sceneId || null;
    this.refreshUi();
  },

  onSceneColumnChange(e) {
    const { column, value } = e.detail;
    const sceneIndex = this.data.sceneIndex.slice();
    sceneIndex[column] = value;
    if (column === 0) {
      const group = this.data.sceneRange[0][value];
      const list = (
        (group && this.scenePicker.scenesByGroup[group.id]) ||
        []
      ).map((s) => ({
        id: s.id,
        label: s.label,
        min: s.min,
        title: s.title,
      }));
      sceneIndex[1] = 0;
      this.setData({
        sceneIndex,
        sceneRange: [this.data.sceneRange[0], list],
      });
    } else {
      this.setData({ sceneIndex });
    }
  },

  onSceneChange(e) {
    if (this.running) return;
    const [gi, si] = e.detail.value;
    const group = this.data.sceneRange[0][gi];
    const list = (group && this.scenePicker.scenesByGroup[group.id]) || [];
    const scene = list[si];
    if (!scene) return;
    this.selectScene(scene.id);
  },

  onToggle() {
    if (this.finished && !this.running) {
      this.commitOvertimeToHistoryIfNeeded();
      this.clearOvertimeState();
      this.lastRecordedSessionId = '';
      clearAlerts();
      clearFinishAlertPending();
      this.remainMs = this.totalMs;
      this.finished = false;
      this.finishedHandled = false;
      this.start();
      return;
    }
    if (this.running) {
      this.pause();
    } else {
      this.start();
    }
  },

  start() {
    if (this.remainMs <= 0) return;
    clearAlerts();
    clearFinishAlertPending();
    unlockAlertAudio();
    this.finishedHandled = false;
    this.warnMinuteFired = this.remainMs <= WARN_MS;
    this.finished = false;
    this.endAt = Date.now() + this.remainMs;
    this.running = true;
    this.setKeepScreenOn(true);
    const ambient = getAmbientMode();
    if (ambient && ambient !== 'off') {
      setAmbientMode(ambient);
    }
    this.startTicker();
    this.refreshUi();
    this.requestSubscribeOnTimerStart();
  },

  pause() {
    if (!this.running) return;
    this.tick();
    this.stopTicker();
    this.running = false;
    this.endAt = 0;
    this.setKeepScreenOn(false);
    this.refreshUi();
  },

  onReset() {
    this.commitOvertimeToHistoryIfNeeded();
    this.stopTicker();
    clearAlerts();
    clearFinishAlertPending();
    this.finishedHandled = false;
    this.warnMinuteFired = false;
    this.clearOvertimeState();
    this.lastRecordedSessionId = '';
    this.running = false;
    this.finished = false;
    this.endAt = 0;
    this.remainMs = this.totalMs;
    this.setKeepScreenOn(false);
    this.refreshUi();
  },

});
