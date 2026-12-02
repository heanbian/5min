/**
 * Copyright 2026 学记宝 / xuejibao.com
 * Licensed under the Apache License, Version 2.0
 */

const {
  t,
  getLocale,
  setLocale,
  appLocaleCodes,
  nativeName,
} = require('../../utils/i18n');
const prefs = require('../../utils/prefs');
const p0 = require('../../utils/p0Features');
const retention = require('../../utils/retention');
const cloudSync = require('../../utils/cloudSync');
const { DEFAULT_MIN } = require('../../utils/catalog');
const { setAmbientMode, getAmbientMode, initAmbient } = require('../../utils/ambient');
const privacyGuard = require('../../behaviors/privacyGuard');
const { updateTabBarLabels } = require('../../utils/tabBar');
const { openLegal } = require('../../utils/legalDocs');

function buildHourOptions() {
  const opts = [];
  for (let h = 0; h < 24; h += 1) {
    opts.push({
      id: h,
      label: `${String(h).padStart(2, '0')}:00`,
    });
  }
  return opts;
}

function nudgeDaysLabelOf(mode) {
  if (mode === retention.NUDGE_DAYS_WEEKDAYS) return t('nudgeDaysWeekdays');
  if (mode === retention.NUDGE_DAYS_WEEKENDS) return t('nudgeDaysWeekends');
  return t('nudgeDaysEveryday');
}

function subscribeAuthLabelOf() {
  const auth = retention.getSubscribeNudgeAuth();
  if (auth === 'accept') return t('subscribeAllow');
  if (auth === 'reject') return t('subscribeLater');
  return '';
}

function ritualLabel(mode) {
  return mode === p0.RITUAL_BASIC ? t('standRitualBasic') : t('standRitualOff');
}

function alertProfileLabel(mode) {
  if (mode === p0.PROFILE_QUIET) return t('alertProfileQuiet');
  if (mode === p0.PROFILE_SILENT) return t('alertProfileSilent');
  return t('alertProfileNormal');
}

const SOUND_IDS = ['off', 'rain', 'waves', 'clock'];
const QUICK_MINS = [3, 5, 10, 15, 25];

function ambientKeyOf(id) {
  if (id === 'rain') return 'ambientRain';
  if (id === 'waves') return 'ambientWaves';
  if (id === 'clock') return 'ambientClock';
  return 'ambientOff';
}

function sceneRowsFromPrefs() {
  const unit = t('customUnit');
  return prefs.getCustomScenes().map((s) => ({
    id: s.id,
    name: s.name,
    min: s.min,
    minLabel: `${s.min} ${unit}`,
  }));
}

Page({
  behaviors: [privacyGuard],
  data: {
    tabTitle: '',
    mineSectionPrefs: '',
    mineSectionSupport: '',
    langLabel: '',
    ambientLabel: '',
    customScenesLabel: '',
    customScenesValue: '',
    feedbackLabel: '',
    privacyLink: '',
    termsLink: '',
    aboutLabel: '',
    beianEntry: '',
    locale: 'zh-CN',
    localeName: '',
    localeIndex: 0,
    ambient: 'off',
    ambientName: '',
    ambientIndex: 0,
    customMin: 5,
    customUnit: '',
    dialog: '',
    dialogTitle: '',
    maskClosable: true,
    localeOptions: [],
    soundOptions: [],
    sceneRows: [],
    canAddScene: true,
    customScenesEmptyHint: '',
    customSceneAdd: '',
    customSceneUse: '',
    customSceneNameLabel: '',
    customSceneNamePlaceholder: '',
    customMinutesLabel: '',
    editorName: '',
    editorMinutes: '5',
    editorSceneId: '',
    editorConfirmDisabled: true,
    quickMins: QUICK_MINS,
    cancelLabel: '',
    confirmLabel: '',
    feedbackHint: '',
    feedbackEmail: '',
    copyEmailLabel: '',
    prefAlertsSection: '',
    prefFinishTone: '',
    prefFinishVibrate: '',
    prefFinishNotify: '',
    finishTone: true,
    finishVibrate: true,
    finishNotify: true,
    standRitualSection: '',
    standRitualLabel: '',
    standRitualName: '',
    standRitual: p0.RITUAL_BASIC,
    ritualOptions: [],
    ritualIndex: 0,
    alertProfileLabel: '',
    alertProfileName: '',
    alertProfile: p0.PROFILE_NORMAL,
    alertProfileHint: '',
    alertProfileOptions: [],
    alertProfileIndex: 0,
    prefOvertimeInsight: '',
    overtimeInsight: true,
    storageSection: '',
    storageModeLabel: '',
    storageMode: 'local',
    storageModeName: '',
    storageModeHint: '',
    storageSyncStatus: '',
    storageOptions: [],
    storageIndex: 0,
    showBackupBlock: false,
    backupCode: '',
    storageBackupShow: '',
    storageBackupHint: '',
    storageBackupCopy: '',
    storageRestoreLabel: '',
    storageRestoreHint: '',
    storageRestorePlaceholder: '',
    storageRestoreAction: '',
    restoreCode: '',
    nudgeSection: '',
    nudgeEnabled: '',
    nudgeOn: false,
    nudgeHourLabel: '',
    nudgeHourName: '',
    nudgeHourIndex: 9,
    nudgeHourOptions: [],
    nudgeDaysLabel: '',
    nudgeDaysName: '',
    nudgeDaysIndex: 0,
    nudgeDaysOptions: [],
    nudgeHint: '',
    subscribeNudgeTitle: '',
    subscribeAuthLabel: '',
    knowledgeSection: '',
    knowledgeTitle: '',
    knowledgeHint: '',
  },

  onLoad() {
    initAmbient();
  },

  onShow() {
    if (!this.guardPrivacy()) return;
    this.refresh();
  },

  noop() {},

  /**
   * Open bottom sheet.
   * Mask dismiss is locked briefly so the same tap that opens cannot close it.
   */
  openSheet(dialog, extra) {
    const name = String(dialog || '');
    if (!name) return;
    this._sheetOpenedAt = Date.now();
    this.data.maskClosable = false;
    this.data.dialog = name;
    const payload = Object.assign(
      { dialog: name, maskClosable: false },
      extra || {},
    );
    this.setData(payload);
    if (this._maskUnlockTimer) clearTimeout(this._maskUnlockTimer);
    this._maskUnlockTimer = setTimeout(() => {
      this._maskUnlockTimer = 0;
      if (this.data.dialog === name) {
        this.data.maskClosable = true;
        this.setData({ maskClosable: true });
      }
    }, 400);
  },

  onMaskClose() {
    if (!this.data.dialog) return;
    if (!this.data.maskClosable) return;
    if (Date.now() - (this._sheetOpenedAt || 0) < 400) return;
    this.onCloseDialog();
  },

  refresh() {
    const locale = getLocale();
    const ambient = getAmbientMode() || prefs.getAmbient() || 'off';
    const customMin = prefs.getCustomMin(DEFAULT_MIN);
    const scenes = prefs.getCustomScenes();
    const customScenesValue =
      scenes.length <= 0
        ? t('customScenesEmpty')
        : t('customScenesCount', { n: scenes.length });
    const localeOptions = appLocaleCodes().map((code) => ({
      code,
      label: nativeName(code),
    }));
    const soundOptions = SOUND_IDS.map((id) => ({
      id,
      label: t(ambientKeyOf(id)),
    }));
    const ritualOptions = [
      { id: p0.RITUAL_OFF, label: t('standRitualOff') },
      { id: p0.RITUAL_BASIC, label: t('standRitualBasic') },
    ];
    const alertProfileOptions = [
      { id: p0.PROFILE_NORMAL, label: t('alertProfileNormal') },
      { id: p0.PROFILE_QUIET, label: t('alertProfileQuiet') },
      { id: p0.PROFILE_SILENT, label: t('alertProfileSilent') },
    ];
    const storageOptions = [
      { id: 'local', label: t('storageModeLocal') },
      { id: 'cloud', label: t('storageModeCloud') },
    ];
    const standRitual = p0.getStandRitual();
    const alertProfile = p0.getAlertProfile();
    const storageMode = prefs.getStorageMode();
    const localeIndex = Math.max(
      0,
      localeOptions.findIndex((o) => o.code === locale),
    );
    const ambientIndex = Math.max(
      0,
      soundOptions.findIndex((o) => o.id === ambient),
    );
    const ritualIndex = Math.max(
      0,
      ritualOptions.findIndex((o) => o.id === standRitual),
    );
    const alertProfileIndex = Math.max(
      0,
      alertProfileOptions.findIndex((o) => o.id === alertProfile),
    );
    const storageIndex = Math.max(
      0,
      storageOptions.findIndex((o) => o.id === storageMode),
    );
    const nudgeHourOptions = buildHourOptions();
    const nudgeDaysOptions = [
      { id: retention.NUDGE_DAYS_EVERYDAY, label: t('nudgeDaysEveryday') },
      { id: retention.NUDGE_DAYS_WEEKDAYS, label: t('nudgeDaysWeekdays') },
      { id: retention.NUDGE_DAYS_WEEKENDS, label: t('nudgeDaysWeekends') },
    ];
    const nudgeHour = retention.getNudgeHour();
    const nudgeDays = retention.getNudgeDays();
    const nudgeHourIndex = Math.max(
      0,
      nudgeHourOptions.findIndex((o) => o.id === nudgeHour),
    );
    const nudgeDaysIndex = Math.max(
      0,
      nudgeDaysOptions.findIndex((o) => o.id === nudgeDays),
    );
    try {
      wx.setNavigationBarTitle({ title: t('tabMine') });
    } catch (e) {
      /* ignore */
    }
    this.setData({
      tabTitle: t('tabMine'),
      mineSectionPrefs: t('mineSectionPrefs'),
      mineSectionSupport: t('mineSectionSupport'),
      langLabel: t('langLabel'),
      ambientLabel: t('ambientLabel'),
      customScenesLabel: t('customScenesLabel'),
      customScenesValue,
      feedbackLabel: t('feedbackLabel'),
      privacyLink: t('privacyLink'),
      termsLink: t('termsLink'),
      aboutLabel: t('aboutLabel'),
      beianEntry: t('beianEntry'),
      locale,
      localeName: nativeName(locale),
      localeIndex,
      ambient,
      ambientName: t(ambientKeyOf(ambient)),
      ambientIndex,
      customMin,
      customUnit: t('customUnit'),
      cancelLabel: t('cancelLabel'),
      confirmLabel: t('confirmLabel'),
      customScenesEmptyHint: t('customScenesEmptyHint'),
      customSceneAdd: t('customSceneAdd'),
      customSceneUse: t('customSceneUse'),
      customSceneNameLabel: t('customSceneNameLabel'),
      customSceneNamePlaceholder: t('customSceneNamePlaceholder'),
      customMinutesLabel: t('customMinutesLabel'),
      prefAlertsSection: t('prefAlertsSection'),
      prefFinishTone: t('prefFinishTone'),
      prefFinishVibrate: t('prefFinishVibrate'),
      prefFinishNotify: t('prefFinishNotify'),
      finishTone: prefs.getFinishTone(),
      finishVibrate: prefs.getFinishVibrate(),
      finishNotify: prefs.getFinishNotify(),
      standRitualSection: t('standRitualSection'),
      standRitualLabel: t('standRitualLabel'),
      standRitual,
      standRitualName: ritualLabel(standRitual),
      ritualOptions,
      ritualIndex,
      alertProfileLabel: t('alertProfileLabel'),
      alertProfile,
      alertProfileName: alertProfileLabel(alertProfile),
      alertProfileHint: t('alertProfileHint'),
      alertProfileOptions,
      alertProfileIndex,
      prefOvertimeInsight: t('prefOvertimeInsight'),
      overtimeInsight: p0.getShowOvertimeInsight(),
      storageSection: t('storageSection'),
      storageModeLabel: t('storageModeLabel'),
      storageMode,
      storageModeName:
        storageMode === 'cloud' ? t('storageModeCloud') : t('storageModeLocal'),
      storageModeHint: t('storageModeHint'),
      storageOptions,
      storageIndex,
      showBackupBlock: storageMode === 'cloud',
      storageBackupShow: t('storageBackupShow'),
      storageBackupHint: t('storageBackupHint'),
      storageBackupCopy: t('storageBackupCopy'),
      storageRestoreLabel: t('storageRestoreLabel'),
      storageRestoreHint: t('storageRestoreHint'),
      storageRestorePlaceholder: t('storageRestorePlaceholder'),
      storageRestoreAction: t('storageRestoreAction'),
      localeOptions,
      soundOptions,
      nudgeSection: t('nudgeSection'),
      nudgeEnabled: t('nudgeEnabled'),
      nudgeOn: retention.getNudgeEnabled(),
      nudgeHourLabel: t('nudgeHourLabel'),
      nudgeHourName: nudgeHourOptions[nudgeHourIndex]
        ? nudgeHourOptions[nudgeHourIndex].label
        : `${String(nudgeHour).padStart(2, '0')}:00`,
      nudgeHourIndex,
      nudgeHourOptions,
      nudgeDaysLabel: t('nudgeDaysLabel'),
      nudgeDaysName: nudgeDaysLabelOf(nudgeDays),
      nudgeDaysIndex,
      nudgeDaysOptions,
      nudgeHint: t('nudgeHint'),
      subscribeNudgeTitle: t('subscribeNudgeTitle'),
      subscribeAuthLabel: subscribeAuthLabelOf(),
      knowledgeSection: t('knowledgeSection'),
      knowledgeTitle: t('knowledgeTitle'),
      knowledgeHint: t('knowledgeHint'),
    });
    if (prefs.getStorageMode() !== 'cloud') {
      this.setData({ backupCode: '' });
      if (this.data.dialog === 'backup') this.setData({ dialog: '' });
    }
  },

  onShowRecoveryCode() {
    if (prefs.getStorageMode() !== 'cloud') return;
    cloudSync
      .ensureDeviceCredentials()
      .then(() => {
        const code = prefs.formatRecoveryCode();
        if (!code || cloudSync.isWeakDeviceCredentials(
          prefs.getDeviceId(),
          prefs.getDeviceSecret(),
        )) {
          wx.showToast({ title: t('storageSyncFail'), icon: 'none' });
          return;
        }
        this.openSheet('backup', {
          showBackupBlock: true,
          backupCode: code,
          dialogTitle: t('storageBackupShow'),
        });
      })
      .catch(() => {
        wx.showToast({ title: t('storageSyncFail'), icon: 'none' });
      });
  },

  onCopyRecoveryCode() {
    const code = this.data.backupCode || prefs.formatRecoveryCode();
    if (!code) return;
    wx.setClipboardData({
      data: code,
      success: () => {
        wx.showToast({ title: t('storageBackupCopied'), icon: 'none' });
      },
    });
  },

  onOpenRestore() {
    this.openSheet('restore', {
      dialogTitle: t('storageRestoreLabel'),
    });
  },

  onRestoreInput(e) {
    this.setData({ restoreCode: e.detail.value || '' });
  },

  onRestoreWithCode() {
    const code = this.data.restoreCode || '';
    const parsed = prefs.parseRecoveryCode(code);
    if (!parsed) {
      wx.showToast({ title: t('storageRestoreInvalid'), icon: 'none' });
      return;
    }
    this.setData({ storageSyncStatus: t('storageSyncing') });
    cloudSync
      .restoreWithCode(code)
      .then(() => {
        this.setData({
          storageSyncStatus: t('storageRestoreOk'),
          restoreCode: '',
          backupCode: '',
          dialog: '',
        });
        updateTabBarLabels();
        this.refresh();
      })
      .catch((err) => {
        const msg =
          err && err.code === 'invalid'
            ? t('storageRestoreInvalid')
            : t('storageRestoreFail');
        this.setData({ storageSyncStatus: msg });
        this.refresh();
      });
  },

  maybePromptRecoveryCode() {
    const code = prefs.formatRecoveryCode();
    if (!code) return;
    this.openSheet('backup', {
      showBackupBlock: true,
      backupCode: code,
      dialogTitle: t('storageBackupShow'),
    });
  },

  onStorageChange(e) {
    const idx = Number(e.detail.value);
    const opt = (this.data.storageOptions || [])[idx];
    if (!opt) return;
    if (opt.id === 'cloud') {
      wx.showModal({
        title: t('storageModeCloud'),
        content: t('storageCloudConfirm'),
        confirmText: t('confirmLabel'),
        cancelText: t('cancelLabel'),
        success: (res) => {
          if (!res.confirm) {
            this.refresh();
            return;
          }
          this.applyStorageMode('cloud');
        },
      });
      return;
    }
    this.applyStorageMode('local');
  },

  applyStorageMode(mode) {
    this.setData({ dialog: '', storageSyncStatus: '' });
    if (mode === 'cloud') {
      this.setData({ storageSyncStatus: t('storageSyncing') });
      cloudSync
        .enableCloud()
        .then(() => {
          this.setData({ storageSyncStatus: t('storageSyncOk') });
          updateTabBarLabels();
          this.refresh();
          this.maybePromptRecoveryCode();
        })
        .catch(() => {
          // enableCloud already reverts mode + clears credentials
          this.setData({ storageSyncStatus: t('storageSyncFail') });
          this.refresh();
        });
      return;
    }
    cloudSync.disableCloud();
    this.setData({ backupCode: '', dialog: '' });
    this.refresh();
  },

  onCloseDialog() {
    if (this._maskUnlockTimer) {
      clearTimeout(this._maskUnlockTimer);
      this._maskUnlockTimer = 0;
    }
    if (this.data.dialog === 'sceneEditor') {
      this.onCloseSceneEditor();
      return;
    }
    this.setData({ dialog: '', maskClosable: true });
  },

  onOpenCustomScenes() {
    const scenes = prefs.getCustomScenes();
    this.openSheet('scenes', {
      dialogTitle: t('customScenesLabel'),
      sceneRows: sceneRowsFromPrefs(),
      canAddScene: scenes.length < prefs.MAX_COUNT,
      customScenesEmptyHint: t('customScenesEmptyHint'),
      customSceneAdd: t('customSceneAdd'),
      customSceneUse: t('customSceneUse'),
    });
  },

  onAddScene() {
    if (prefs.getCustomScenes().length >= prefs.MAX_COUNT) return;
    const customMin = prefs.getCustomMin(DEFAULT_MIN);
    this.openSheet('sceneEditor', {
      dialogTitle: t('customSceneAdd'),
      editorSceneId: '',
      editorName: '',
      editorMinutes: String(customMin),
      editorConfirmDisabled: true,
      customSceneNameLabel: t('customSceneNameLabel'),
      customSceneNamePlaceholder: t('customSceneNamePlaceholder'),
      customMinutesLabel: t('customMinutesLabel'),
    });
  },

  onEditScene(e) {
    const id = e.currentTarget.dataset.id;
    const scene = prefs.getCustomScenes().find((s) => s.id === id);
    if (!scene) return;
    this.openSheet('sceneEditor', {
      dialogTitle: t('customSceneEdit'),
      editorSceneId: scene.id,
      editorName: scene.name,
      editorMinutes: String(scene.min),
      editorConfirmDisabled: !prefs.normalizeName(scene.name),
      customSceneNameLabel: t('customSceneNameLabel'),
      customSceneNamePlaceholder: t('customSceneNamePlaceholder'),
      customMinutesLabel: t('customMinutesLabel'),
    });
  },

  onUseScene(e) {
    const id = e.currentTarget.dataset.id;
    if (!prefs.getCustomScenes().some((s) => s.id === id)) return;
    const app = getApp();
    if (app && app.globalData) app.globalData.pendingSceneId = id;
    this.setData({ dialog: '' });
    wx.switchTab({ url: '/pages/index/index' });
  },

  onDeleteScene(e) {
    const id = e.currentTarget.dataset.id;
    const next = prefs.getCustomScenes().filter((s) => s.id !== id);
    prefs.setCustomScenes(next);
    const app = getApp();
    if (app && app.globalData && app.globalData.pendingSceneId === id) {
      app.globalData.pendingSceneId = null;
    }
    this.setData({
      sceneRows: sceneRowsFromPrefs(),
      canAddScene: next.length < prefs.MAX_COUNT,
    });
    this.refresh();
    cloudSync.pushPrefsOnly().catch(() => {});
  },

  onEditorNameInput(e) {
    const editorName = String(e.detail.value || '').slice(0, prefs.MAX_NAME);
    this.setData({
      editorName,
      editorConfirmDisabled: !prefs.normalizeName(editorName),
    });
  },

  onEditorMinutesInput(e) {
    const digits = String(e.detail.value || '').replace(/\D/g, '').slice(0, 3);
    this.setData({ editorMinutes: digits });
  },

  onNudgeMinutes(e) {
    const delta = Number(e.currentTarget.dataset.delta) || 0;
    const cur = parseInt(this.data.editorMinutes, 10);
    const base = Number.isFinite(cur) ? cur : prefs.getCustomMin(DEFAULT_MIN);
    this.setData({
      editorMinutes: String(prefs.clampMinutes(base + delta)),
    });
  },

  onQuickMin(e) {
    const min = Number(e.currentTarget.dataset.min);
    this.setData({ editorMinutes: String(prefs.clampMinutes(min)) });
  },

  onConfirmSceneEditor() {
    const name = prefs.normalizeName(this.data.editorName);
    if (!name) return;
    const parsed = parseInt(this.data.editorMinutes, 10);
    const minutes = prefs.clampMinutes(
      Number.isFinite(parsed) ? parsed : prefs.getCustomMin(DEFAULT_MIN)
    );
    const editingId = this.data.editorSceneId;
    let list = prefs.getCustomScenes().slice();
    let saved = null;
    if (editingId) {
      const idx = list.findIndex((s) => s.id === editingId);
      if (idx < 0) return;
      list[idx] = { id: editingId, name, min: minutes };
      saved = list[idx];
    } else {
      if (list.length >= prefs.MAX_COUNT) return;
      saved = { id: prefs.makeId(), name, min: minutes };
      list.unshift(saved);
    }
    prefs.setCustomScenes(list);
    prefs.setCustomMin(minutes);
    if (!editingId) {
      const app = getApp();
      if (app && app.globalData) app.globalData.pendingSceneId = saved.id;
    }
    this.setData({
      dialog: 'scenes',
      dialogTitle: t('customScenesLabel'),
      sceneRows: sceneRowsFromPrefs(),
      canAddScene: list.length < prefs.MAX_COUNT,
      customMin: minutes,
    });
    this.refresh();
    cloudSync.pushPrefsOnly().catch(() => {});
  },

  onCloseSceneEditor() {
    this.setData({
      dialog: 'scenes',
      dialogTitle: t('customScenesLabel'),
      sceneRows: sceneRowsFromPrefs(),
      canAddScene: prefs.getCustomScenes().length < prefs.MAX_COUNT,
    });
  },

  onOpenPrivacy() {
    openLegal('privacy');
  },

  onOpenTerms() {
    openLegal('terms');
  },

  onOpenAbout() {
    openLegal('about');
  },

  onLocaleChange(e) {
    const idx = Number(e.detail.value);
    const opt = (this.data.localeOptions || [])[idx];
    if (!opt || !opt.code) return;
    setLocale(opt.code);
    updateTabBarLabels();
    this.refresh();
    cloudSync.pushPrefsOnly().catch(() => {});
  },

  onAmbientChange(e) {
    const idx = Number(e.detail.value);
    const opt = (this.data.soundOptions || [])[idx];
    if (!opt || !opt.id) return;
    setAmbientMode(opt.id);
    prefs.setAmbient(opt.id);
    this.refresh();
    cloudSync.pushPrefsOnly().catch(() => {});
  },

  onToggleFinishTone(e) {
    const on = !!e.detail.value;
    prefs.setFinishTone(on);
    this.setData({ finishTone: on });
    cloudSync.pushPrefsOnly().catch(() => {});
  },

  onToggleFinishVibrate(e) {
    const on = !!e.detail.value;
    prefs.setFinishVibrate(on);
    this.setData({ finishVibrate: on });
    cloudSync.pushPrefsOnly().catch(() => {});
  },

  onToggleFinishNotify(e) {
    const on = !!e.detail.value;
    prefs.setFinishNotify(on);
    this.setData({ finishNotify: on });
    cloudSync.pushPrefsOnly().catch(() => {});
  },

  onRitualChange(e) {
    const idx = Number(e.detail.value);
    const opt = (this.data.ritualOptions || [])[idx];
    if (!opt) return;
    p0.setStandRitual(opt.id);
    this.refresh();
    cloudSync.pushPrefsOnly().catch(() => {});
  },

  onAlertProfileChange(e) {
    const idx = Number(e.detail.value);
    const opt = (this.data.alertProfileOptions || [])[idx];
    if (!opt) return;
    p0.setAlertProfile(opt.id);
    this.refresh();
    cloudSync.pushPrefsOnly().catch(() => {});
  },

  onToggleOvertimeInsight(e) {
    const on = !!e.detail.value;
    p0.setShowOvertimeInsight(on);
    this.setData({ overtimeInsight: on });
    cloudSync.pushPrefsOnly().catch(() => {});
  },

  onToggleNudge(e) {
    const on = !!e.detail.value;
    retention.setNudgeEnabled(on);
    this.setData({ nudgeOn: on });
    if (on && retention.getSubscribeNudgeAuth() !== 'accept') {
      this.onRequestSubscribe();
    }
    cloudSync.pushPrefsOnly().catch(() => {});
  },

  onNudgeHourChange(e) {
    const idx = Number(e.detail.value);
    const opt = (this.data.nudgeHourOptions || [])[idx];
    if (!opt) return;
    retention.setNudgeHour(opt.id);
    this.setData({
      nudgeHourIndex: idx,
      nudgeHourName: opt.label,
    });
    cloudSync.pushPrefsOnly().catch(() => {});
  },

  onNudgeDaysChange(e) {
    const idx = Number(e.detail.value);
    const opt = (this.data.nudgeDaysOptions || [])[idx];
    if (!opt) return;
    retention.setNudgeDays(opt.id);
    this.setData({
      nudgeDaysIndex: idx,
      nudgeDaysName: opt.label,
    });
    cloudSync.pushPrefsOnly().catch(() => {});
  },

  onRequestSubscribe() {
    retention.requestSubscribeNudge().then((res) => {
      if (res && res.empty) {
        wx.showToast({ title: t('subscribeNudgeBody'), icon: 'none' });
        this.refresh();
        return;
      }
      if (res && res.ok) {
        retention.setNudgeEnabled(true);
        wx.showToast({ title: t('subscribeAllow'), icon: 'none' });
      }
      this.refresh();
      cloudSync.pushPrefsOnly().catch(() => {});
    });
  },

  onOpenKnowledge() {
    wx.navigateTo({ url: '/pages/knowledge/list' });
  },

  onFeedback() {
    this.openSheet('feedback', {
      dialogTitle: t('feedbackLabel'),
      feedbackHint: t('feedbackBody'),
      feedbackEmail: t('feedbackEmail'),
      copyEmailLabel: t('copyEmailLabel'),
    });
  },

  onCopyFeedbackEmail() {
    const email = this.data.feedbackEmail || t('feedbackEmail');
    wx.setClipboardData({
      data: email,
      success: () => {
        this.setData({ dialog: '' });
        wx.showToast({ title: t('emailCopied'), icon: 'none' });
      },
    });
  },

  onOpenBeian() {
    wx.showModal({
      title: t('beianTitle'),
      content: t('beianIcp'),
      showCancel: false,
      confirmText: t('confirmLabel'),
    });
  },
});
