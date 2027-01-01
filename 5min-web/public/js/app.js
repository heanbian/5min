/**
 * Copyright 2026 MA HONG
 *
 * Licensed under the Apache License, Version 2.0 (the "License");
 * you may not use this file except in compliance with the License.
 * You may obtain a copy of the License at
 *
 *     http://www.apache.org/licenses/LICENSE-2.0
 *
 * Unless required by applicable law or agreed to in writing, software
 * distributed under the License is distributed on an "AS IS" BASIS,
 * WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
 * See the License for the specific language governing permissions and
 * limitations under the License.
 */

/**
 * 5min · Toilet Timer
 * HTML5 + modern native JavaScript (ES modules)
 */
import {
  LOCALES,
  LOCALE_CODES,
  LOCALE_NATIVE_NAMES,
  STORAGE_KEY,
  detectLocale,
  ensureLocale,
  resolveLocale,
  t,
} from './i18n/locales.js';
import {
  alertFinish,
  alertOnVisible,
  alertWarnMinute,
  clearAlerts,
  getVibratePattern,
  realertFromGesture,
  startAudioKeepAlive,
  stopAudioKeepAlive,
  unlockAlertAudio,
} from './alert.js';
import {
  getTodayStats,
  getSceneSessions,
  recordCompletedSession,
  statsMinutes,
} from './stats.js';
import {
  getHistory,
  getStreak,
  shareSummaryValues,
  deleteSession,
  clearHistory,
  updateSessionElapsed,
  exportHistoryCsv,
} from './history.js';
import {
  listCustomScenes,
  getCustomScene,
  addCustomScene,
  updateCustomScene,
  deleteCustomScene,
  GROUP_ID as CUSTOM_GROUP_ID,
  MAX_COUNT as CUSTOM_MAX_COUNT,
  MAX_NAME as CUSTOM_MAX_NAME,
  sanitizeName,
  clampMinutes,
} from './custom-scenes.js';
import { shareSummary } from './share.js';
import {
  getAmbientMode,
  getPreferredAmbient,
  setAmbientMode,
  stopAmbient,
  suspendAmbient,
  resumeAmbient,
} from './ambient.js';
import {
  claimFinish,
  clearFinishSchedule,
  dayKey,
  finishAlreadyNotified,
  markFinishNotified,
  publishTimerState,
  requestNudgeSync,
  subscribeTimerState,
  writeFinishSchedule,
  writeNudgeSchedule,
} from './timerBridge.js';
import {
  resolveSceneProfile,
  orderSceneGroups,
  isSceneHidden,
  mergePinnedSuggested,
} from './scene-profiles.js';
import { SCENE_GROUPS, SCENES } from './scenes-data.js';
import { rank as rankScenes, TOP_N as SUGGESTED_TOP_N, LABEL_KEY as SUGGESTED_LABEL_KEY } from './scene-ranker.js';
import * as p0 from './p0Features.js';
import * as retention from './retention.js';
import * as prefs from './prefs.js';
import { SCENE_PACKS, applyScenePack } from './scene-packs.js';
import * as cloudSync from './cloudSync.js';
import {
  readTimerSession,
  writeTimerSession,
  clearTimerSessionStore,
  interpretRestore,
} from './timerSession.js';
import {
  requestPersistentStorage,
  shouldShowPersistHint,
  dismissPersistHint,
  isStandaloneDisplay,
  shouldShowAlertWizard,
  dismissAlertWizard,
  isPrivacyAccepted,
  acceptPrivacy,
  shouldShowInstallHint,
  dismissInstallHint,
  captureInstallPrompt,
  promptInstall,
} from './persistStorage.js';
import { backupToJson, parseBackup, applyBackup, MAX_BACKUP_BYTES } from './localBackup.js';

const CIRC = 2 * Math.PI * 54;

const AMBIENT_LABEL_KEYS = Object.freeze({
  off: 'ambientOff',
  rain: 'ambientRain',
  waves: 'ambientWaves',
  clock: 'ambientClock',
});

const progress = document.querySelector('#progress');
const timeText = document.querySelector('#timeText');
const timeLabel = document.querySelector('#timeLabel');
const noticeEl = document.querySelector('#notice');
const statusEl = document.querySelector('#status');
const dailyStatsEl = document.querySelector('#dailyStats');
const startBtn = document.querySelector('#startBtn');
const resetBtn = document.querySelector('#resetBtn');
const sceneSelect = document.querySelector('#sceneSelect');
const sceneTrigger = document.querySelector('#sceneTrigger');
const sceneTriggerLabel = document.querySelector('#sceneTriggerLabel');
const scenePopover = document.querySelector('#scenePopover');
const sceneSearch = document.querySelector('#sceneSearch');
const sceneSearchLabel = document.querySelector('#sceneSearchLabel');
const sceneFilterChips = document.querySelector('#sceneFilterChips');
const sceneList = document.querySelector('#sceneList');
const brandTitle = document.querySelector('#brandTitle');
const SCENE_FILTER_STORAGE_KEY = '5min.sceneFilterChip';
const SCENE_FILTER_ALL = 'all';
const SCENE_FILTER_SUGGESTED = 'suggested';
/** @type {string} */
let sceneFilterChip = SCENE_FILTER_ALL;
let sceneFilterQuery = '';
try {
  const storedChip = sessionStorage.getItem(SCENE_FILTER_STORAGE_KEY);
  if (storedChip) sceneFilterChip = storedChip;
} catch {
  /* ignore */
}
const footnote = document.querySelector('#footnote');
const stageSection = document.querySelector('#stageSection');
const actionsSection = document.querySelector('#actionsSection');
const ambientBtn = document.querySelector('#ambientBtn');
const ambientPanel = document.querySelector('#ambientPanel');
const ambientWrap = document.querySelector('#ambientWrap');
const metaDescription = document.querySelector('meta[name="description"]');
const recordsBtn = document.querySelector('#recordsBtn');
const recordsSheet = document.querySelector('#recordsSheet');
const recordsClose = document.querySelector('#recordsClose');
const recordsTitle = document.querySelector('#recordsTitle');
const analysisBtn = document.querySelector('#analysisBtn');
const analysisSheet = document.querySelector('#analysisSheet');
const analysisClose = document.querySelector('#analysisClose');
const analysisTitle = document.querySelector('#analysisTitle');
const recordsPeriod = document.querySelector('#recordsPeriod');
const recordsStreak = document.querySelector('#recordsStreak');
const historyFilter = document.querySelector('#historyFilter');
const historyFilterLabel = document.querySelector('#historyFilterLabel');
const historyList = document.querySelector('#historyList');
const historyEmptyHint = document.querySelector('#historyEmptyHint');
const historyClearBtn = document.querySelector('#historyClearBtn');
const shareBtn = document.querySelector('#shareBtn');
const exportBtn = document.querySelector('#exportBtn');
const shareToast = document.querySelector('#shareToast');
const overtimeInsightEl = document.querySelector('#overtimeInsight');
const overtimeInsightTitle = document.querySelector('#overtimeInsightTitle');
const overtimeInsightLine = document.querySelector('#overtimeInsightLine');
const overtimeInsightHint = document.querySelector('#overtimeInsightHint');
const recordsWeekInsightEl = document.querySelector('#recordsWeekInsight');
const recordsWeekInsightTitle = document.querySelector('#recordsWeekInsightTitle');
const recordsWeekInsightLine = document.querySelector('#recordsWeekInsightLine');
const customScenesBtn = document.querySelector('#customScenesBtn');
const customScenesSheet = document.querySelector('#customScenesSheet');
const customScenesClose = document.querySelector('#customScenesClose');
const customScenesTitle = document.querySelector('#customScenesTitle');
const customScenesHint = document.querySelector('#customScenesHint');
const customSceneList = document.querySelector('#customSceneList');
const customSceneForm = document.querySelector('#customSceneForm');
const customSceneEditId = document.querySelector('#customSceneEditId');
const customSceneName = document.querySelector('#customSceneName');
const customSceneMin = document.querySelector('#customSceneMin');
const customSceneNameLabel = document.querySelector('#customSceneNameLabel');
const customSceneMinLabel = document.querySelector('#customSceneMinLabel');
const customSceneSaveBtn = document.querySelector('#customSceneSaveBtn');
const customSceneCancelBtn = document.querySelector('#customSceneCancelBtn');
const settingsLangLabel = document.querySelector('#settingsLangLabel');
const settingsLocaleSelect = document.querySelector('#settingsLocaleSelect');
const settingsBtn = document.querySelector('#settingsBtn');
const settingsSheet = document.querySelector('#settingsSheet');
const settingsClose = document.querySelector('#settingsClose');
const warnMinutePrefLabel = document.querySelector('#warnMinutePrefLabel');
const warnMinuteToggle = document.querySelector('#warnMinuteToggle');
const persistHint = document.querySelector('#persistHint');
const persistHintText = document.querySelector('#persistHintText');
const persistHintDismiss = document.querySelector('#persistHintDismiss');
const installHint = document.querySelector('#installHint');
const installHintText = document.querySelector('#installHintText');
const installHintAction = document.querySelector('#installHintAction');
const installHintDismiss = document.querySelector('#installHintDismiss');
const alertWizard = document.querySelector('#alertWizard');
const alertWizardTitle = document.querySelector('#alertWizardTitle');
const alertWizardStep1 = document.querySelector('#alertWizardStep1');
const alertWizardStep2 = document.querySelector('#alertWizardStep2');
const alertWizardStep3 = document.querySelector('#alertWizardStep3');
const alertWizardStep4 = document.querySelector('#alertWizardStep4');
const alertWizardDismiss = document.querySelector('#alertWizardDismiss');
const habitStreakEl = document.querySelector('#habitStreak');
const weekInsightEl = document.querySelector('#weekInsight');
const weekInsightTitle = document.querySelector('#weekInsightTitle');
const weekInsightLine = document.querySelector('#weekInsightLine');
const dailyTipEl = document.querySelector('#dailyTip');
const dailyTipLabel = document.querySelector('#dailyTipLabel');
const dailyTipTitle = document.querySelector('#dailyTipTitle');
const dailyTipMore = document.querySelector('#dailyTipMore');
const nudgeBanner = document.querySelector('#nudgeBanner');
const nudgeBannerTitle = document.querySelector('#nudgeBannerTitle');
const nudgeBannerBody = document.querySelector('#nudgeBannerBody');
const nudgeBannerAction = document.querySelector('#nudgeBannerAction');
const nudgeBannerDismiss = document.querySelector('#nudgeBannerDismiss');
const milestoneBanner = document.querySelector('#milestoneBanner');
const milestoneBannerTitle = document.querySelector('#milestoneBannerTitle');
const milestoneBannerDismiss = document.querySelector('#milestoneBannerDismiss');
const settingsPrefsSectionTitle = document.querySelector('#settingsPrefsSectionTitle');
const prefAlertsSectionTitle = document.querySelector('#prefAlertsSectionTitle');
const standRitualSectionTitle = document.querySelector('#standRitualSectionTitle');
const nudgeSectionTitle = document.querySelector('#nudgeSectionTitle');
const nudgeEnabledLabel = document.querySelector('#nudgeEnabledLabel');
const nudgeEnabledToggle = document.querySelector('#nudgeEnabledToggle');
const nudgeHourLabel = document.querySelector('#nudgeHourLabel');
const nudgeHourSelect = document.querySelector('#nudgeHourSelect');
const nudgeDaysLabel = document.querySelector('#nudgeDaysLabel');
const nudgeDaysSelect = document.querySelector('#nudgeDaysSelect');
const focusQuietSectionTitle = document.querySelector('#focusQuietSectionTitle');
const focusQuietEnabledLabel = document.querySelector('#focusQuietEnabledLabel');
const focusQuietEnabledToggle = document.querySelector('#focusQuietEnabledToggle');
const focusQuietStartLabel = document.querySelector('#focusQuietStartLabel');
const focusQuietStartSelect = document.querySelector('#focusQuietStartSelect');
const focusQuietEndLabel = document.querySelector('#focusQuietEndLabel');
const focusQuietEndSelect = document.querySelector('#focusQuietEndSelect');
const profileSectionTitle = document.querySelector('#profileSectionTitle');
const profileList = document.querySelector('#profileList');
const profileAddBtn = document.querySelector('#profileAddBtn');
const profileAddLabel = document.querySelector('#profileAddLabel');
const storageSectionTitle = document.querySelector('#storageSectionTitle');
const localBackupSectionTitle = document.querySelector('#localBackupSectionTitle');
const scenePackSectionTitle = document.querySelector('#scenePackSectionTitle');
const scenePackHint = document.querySelector('#scenePackHint');
const scenePackList = document.querySelector('#scenePackList');
const privacyGate = document.querySelector('#privacyGate');
const privacyTitle = document.querySelector('#privacyTitle');
const privacyMessage = document.querySelector('#privacyMessage');
const privacyCheck = document.querySelector('#privacyCheck');
const privacyCheckLabel = document.querySelector('#privacyCheckLabel');
const privacyDocLink = document.querySelector('#privacyDocLink');
const termsDocLink = document.querySelector('#termsDocLink');
const privacyAgree = document.querySelector('#privacyAgree');
const privacyDisagree = document.querySelector('#privacyDisagree');
const localBackupExportBtn = document.querySelector('#localBackupExportBtn');
const localBackupExportLabel = document.querySelector('#localBackupExportLabel');
const localBackupImportBtn = document.querySelector('#localBackupImportBtn');
const localBackupImportLabel = document.querySelector('#localBackupImportLabel');
const localBackupFile = document.querySelector('#localBackupFile');
const localBackupStatus = document.querySelector('#localBackupStatus');
const settingsTitle = document.querySelector('#settingsTitle');
const alertProfileLabel = document.querySelector('#alertProfileLabel');
const alertProfileSelect = document.querySelector('#alertProfileSelect');
const standRitualLabel = document.querySelector('#standRitualLabel');
const standRitualSelect = document.querySelector('#standRitualSelect');
const overtimeInsightPrefLabel = document.querySelector('#overtimeInsightPrefLabel');
const overtimeInsightToggle = document.querySelector('#overtimeInsightToggle');
const storageModeLabel = document.querySelector('#storageModeLabel');
const storageModeSelect = document.querySelector('#storageModeSelect');
const storageSyncStatus = document.querySelector('#storageSyncStatus');
const storageBackupBlock = document.querySelector('#storageBackupBlock');
const storageBackupShowBtn = document.querySelector('#storageBackupShowBtn');
const storageBackupShowLabel = document.querySelector('#storageBackupShowLabel');
const storageBackupBody = document.querySelector('#storageBackupBody');
const storageBackupCode = document.querySelector('#storageBackupCode');
const storageBackupCopyBtn = document.querySelector('#storageBackupCopyBtn');
const storageBackupDownloadBtn = document.querySelector('#storageBackupDownloadBtn');
const storageBackupNeedSave = document.querySelector('#storageBackupNeedSave');
const storageBackupStatus = document.querySelector('#storageBackupStatus');
const recoveryGate = document.querySelector('#recoveryGate');
const recoveryTitle = document.querySelector('#recoveryTitle');
const recoveryBody = document.querySelector('#recoveryBody');
const recoveryCode = document.querySelector('#recoveryCode');
const recoveryCopyBtn = document.querySelector('#recoveryCopyBtn');
const recoveryDownloadBtn = document.querySelector('#recoveryDownloadBtn');
const recoveryCheck = document.querySelector('#recoveryCheck');
const recoveryCheckLabel = document.querySelector('#recoveryCheckLabel');
const recoveryStatus = document.querySelector('#recoveryStatus');
const recoveryConfirm = document.querySelector('#recoveryConfirm');
const leaveBanner = document.querySelector('#leaveBanner');
const leaveBannerBody = document.querySelector('#leaveBannerBody');
const leaveBannerDismiss = document.querySelector('#leaveBannerDismiss');
const storageRestoreToggle = document.querySelector('#storageRestoreToggle');
const storageRestoreLabel = document.querySelector('#storageRestoreLabel');
const storageRestoreBody = document.querySelector('#storageRestoreBody');
const storageRestoreInput = document.querySelector('#storageRestoreInput');
const storageRestoreBtn = document.querySelector('#storageRestoreBtn');
const ritualMask = document.querySelector('#ritualMask');
const ritualTitle = document.querySelector('#ritualTitle');
const ritualStep0 = document.querySelector('#ritualStep0');
const ritualStep1 = document.querySelector('#ritualStep1');
const ritualStep2 = document.querySelector('#ritualStep2');
const ritualSkip = document.querySelector('#ritualSkip');
const ritualDone = document.querySelector('#ritualDone');
const confirmMask = document.querySelector('#confirmMask');
const confirmMessage = document.querySelector('#confirmMessage');
const confirmCancel = document.querySelector('#confirmCancel');
const confirmOk = document.querySelector('#confirmOk');
const promptMask = document.querySelector('#promptMask');
const promptTitle = document.querySelector('#promptTitle');
const promptInput = document.querySelector('#promptInput');
const promptInputLabel = document.querySelector('#promptInputLabel');
const promptCancel = document.querySelector('#promptCancel');
const promptOk = document.querySelector('#promptOk');
const appToast = document.querySelector('#appToast');

/** @type {((ok: boolean) => void) | null} */
let confirmResolver = null;
/** @type {((value: string | null) => void) | null} */
let promptResolver = null;
/** @type {number} */
let appToastTimer = 0;

/**
 * In-app confirm (replaces window.confirm).
 * @param {string} message
 * @returns {Promise<boolean>}
 */
const showConfirm = (message) => {
  if (!confirmMask || !confirmMessage || !confirmCancel || !confirmOk) {
    return Promise.resolve(globalThis.confirm(message));
  }
  if (confirmResolver) {
    confirmResolver(false);
    confirmResolver = null;
  }
  confirmMessage.textContent = message;
  confirmCancel.textContent = tr('cancelLabel');
  confirmOk.textContent = tr('confirmLabel');
  confirmMask.hidden = false;
  window.setTimeout(() => confirmOk.focus(), 0);
  return new Promise((resolve) => {
    confirmResolver = resolve;
  });
};

const closeConfirm = (ok) => {
  if (confirmMask) confirmMask.hidden = true;
  const resolve = confirmResolver;
  confirmResolver = null;
  if (resolve) resolve(!!ok);
};

/**
 * In-app text prompt (replaces window.prompt).
 * @param {string} title
 * @param {string} [defaultValue]
 * @returns {Promise<string | null>}
 */
const showPrompt = (title, defaultValue = '') => {
  if (
    !promptMask ||
    !promptTitle ||
    !(promptInput instanceof HTMLInputElement) ||
    !promptCancel ||
    !promptOk
  ) {
    return Promise.resolve(globalThis.prompt(title, defaultValue));
  }
  if (promptResolver) {
    promptResolver(null);
    promptResolver = null;
  }
  promptTitle.textContent = title;
  if (promptInputLabel) promptInputLabel.textContent = title;
  promptInput.value = defaultValue;
  promptCancel.textContent = tr('cancelLabel');
  promptOk.textContent = tr('confirmLabel');
  promptMask.hidden = false;
  window.setTimeout(() => {
    promptInput.focus();
    promptInput.select();
  }, 0);
  return new Promise((resolve) => {
    promptResolver = resolve;
  });
};

const closePrompt = (ok) => {
  if (promptMask) promptMask.hidden = true;
  const resolve = promptResolver;
  promptResolver = null;
  if (!resolve) return;
  if (!ok || !(promptInput instanceof HTMLInputElement)) {
    resolve(null);
    return;
  }
  resolve(promptInput.value);
};

/**
 * Global floating toast (replaces window.alert for soft feedback).
 * @param {string} message
 * @param {number} [ms]
 */
const showAppToast = (message, ms = 2200) => {
  if (!appToast) return;
  appToast.hidden = false;
  appToast.textContent = message;
  appToast.classList.remove('is-visible');
  // Force reflow so the enter transition retriggers when toasts chain.
  void appToast.offsetWidth;
  appToast.classList.add('is-visible');
  if (appToastTimer) clearTimeout(appToastTimer);
  appToastTimer = window.setTimeout(() => {
    appToast.classList.remove('is-visible');
    window.setTimeout(() => {
      if (!appToast.classList.contains('is-visible')) {
        appToast.hidden = true;
        appToast.textContent = '';
      }
    }, 220);
  }, ms);
};

/** @type {string} */
let historyFilterSceneId = '';
/** @type {number} */
let shareToastTimer = 0;
/** @type {number} */
let prefsPushTimer = 0;
let inOvertime = false;
let overtimeAt = 0;
let overtimeMs = 0;
let lastOvertimeLabel = '';
/** @type {string} */
let lastRecordedSessionId = '';
let warnMinuteFired = false;
let restoreShouldFinish = false;
/** @type {boolean[]} */
let ritualChecks = [false, false, false];

/** Debounce cloud prefs writes to avoid burst traffic while tuning settings. */
const schedulePrefsPush = () => {
  if (prefsPushTimer) clearTimeout(prefsPushTimer);
  prefsPushTimer = window.setTimeout(() => {
    prefsPushTimer = 0;
    void cloudSync.pushPrefsOnly().catch(() => {});
  }, 400);
};

const qs = new URLSearchParams(location.search);
const secRaw = Number.parseInt(qs.get('sec') ?? '', 10);
const bootSec = Number.isFinite(secRaw) ? Math.min(3600, Math.max(1, secRaw)) : 0;
const bootSceneId = String(qs.get('scene') || '').trim();
const bootStart = ['1', 'true', 'yes'].includes(String(qs.get('start') || '').trim().toLowerCase());
const defaultMin = bootSec > 0 ? bootSec / 60 : 5;

let locale = resolveLocale(qs.get('lang')) ?? detectLocale();
let totalMs = defaultMin * 60 * 1000;
let remainMs = totalMs;
let endAt = 0;
let running = false;
let finished = false;
let tickId = 0;
/** Last dial clock string written to the SVG — skip identical rebuilds each tick. */
let lastDialClock = '';
let titleBlinkId = 0;
/** @type {string | null} */
let activeScene = null;
/** @type {WakeLockSentinel | null} */
let wakeLock = null;
let notifyAsked = false;
let needAlertOnVisible = false;

let applyingRemoteTimer = false;
const RECOVERY_ACK_KEY = '5min.recovery_ack';
const LEAVE_HINT_KEY = '5min.leave_hint_dismissed';

const currentTimerSnapshot = () => {
  const liveRemain = running ? Math.max(0, endAt - Date.now()) : remainMs;
  return {
    totalMs,
    remainMs: liveRemain,
    endAt: running ? endAt : 0,
    running,
    finished,
    completed: finished || !!lastRecordedSessionId,
    activeScene,
    inOvertime,
    overtimeAt,
    warnMinuteFired,
    lastRecordedSessionId,
  };
};

const syncFinishSchedule = () => {
  if (running && endAt > Date.now()) {
    const vars = { n: String(sessionMinutes()), scene: notifySceneName() };
    void writeFinishSchedule({
      endAt,
      title: tr('notifyTitle', vars),
      body: notifyBodyText(vars),
      fired: false,
    });
    refreshLeaveBanner();
    return;
  }
  if (finished) {
    refreshLeaveBanner();
    return;
  }
  void clearFinishSchedule();
  refreshLeaveBanner();
};

const persistTimerSession = () => {
  const snapshot = currentTimerSnapshot();
  writeTimerSession(snapshot);
  if (!applyingRemoteTimer) publishTimerState({ ...snapshot, savedAt: Date.now() });
  syncFinishSchedule();
};

const clearTimerSession = () => {
  clearTimerSessionStore();
};

/** @returns {boolean} whether a session was restored */
const restoreTimerSession = () => {
  const data = readTimerSession();
  if (!data) return false;
  const interpreted = interpretRestore(data);
  if (!interpreted) return false;
  const sceneId = interpreted.activeScene;
  if (sceneId && !findBuiltInScene(sceneId) && !getCustomScene(sceneId)) return false;

  totalMs = interpreted.totalMs;
  activeScene = sceneId;
  remainMs = interpreted.remainMs;
  endAt = interpreted.endAt;
  running = interpreted.running;
  finished = interpreted.finished;
  inOvertime = interpreted.inOvertime;
  overtimeAt = interpreted.overtimeAt;
  overtimeMs = inOvertime && overtimeAt ? Math.max(0, Date.now() - overtimeAt) : 0;
  warnMinuteFired = interpreted.warnMinuteFired;
  lastRecordedSessionId = interpreted.lastRecordedSessionId;
  restoreShouldFinish = interpreted.shouldFinish;
  return true;
};

const applyRemoteTimer = (snapshot) => {
  if (!snapshot || typeof snapshot !== 'object') return;
  const incomingAt = Number(snapshot.savedAt) || 0;
  const local = readTimerSession();
  const localAt = Number(local && local.savedAt) || 0;
  if (incomingAt && localAt && incomingAt < localAt) return;
  const sceneId = snapshot.activeScene == null || snapshot.activeScene === ''
    ? null
    : String(snapshot.activeScene);
  if (sceneId && !findBuiltInScene(sceneId) && !getCustomScene(sceneId)) return;
  const interpreted = interpretRestore(snapshot);
  if (!interpreted) return;

  applyingRemoteTimer = true;
  try {
    stopTitleBlink();
    clearTick();
    totalMs = interpreted.totalMs;
    activeScene = sceneId;
    remainMs = interpreted.remainMs;
    endAt = interpreted.endAt;
    running = interpreted.running;
    finished = interpreted.finished;
    inOvertime = interpreted.inOvertime;
    overtimeAt = interpreted.overtimeAt;
    overtimeMs = inOvertime && overtimeAt ? Math.max(0, Date.now() - overtimeAt) : 0;
    warnMinuteFired = interpreted.warnMinuteFired;
    lastRecordedSessionId = interpreted.lastRecordedSessionId;
    restoreShouldFinish = interpreted.shouldFinish;
    writeTimerSession(currentTimerSnapshot());
    syncSceneUi();
    resetBtn.disabled = !(running || finished || remainMs < totalMs || inOvertime || restoreShouldFinish);
    setSetupEnabled(!running);
    startBtn.disabled = false;
    if (restoreShouldFinish) {
      remainMs = 0;
      finish();
      return;
    }
    if (running) {
      scheduleTick();
      acquireWakeLock();
      startAudioKeepAlive();
    } else {
      stopAudioKeepAlive();
      releaseWakeLock();
      if (finished || inOvertime) {
        startTitleBlink();
        if (inOvertime) scheduleTick();
      }
    }
    render();
    refreshLeaveBanner();
  } finally {
    applyingRemoteTimer = false;
  }
};

const recoveryAcked = () => {
  const code = prefs.formatRecoveryCode();
  if (!code) return false;
  try {
    return localStorage.getItem(RECOVERY_ACK_KEY) === code;
  } catch {
    return false;
  }
};

const markRecoveryAcked = () => {
  const code = prefs.formatRecoveryCode();
  if (!code) return;
  try {
    localStorage.setItem(RECOVERY_ACK_KEY, code);
  } catch {
    /* ignore */
  }
};

const downloadRecoveryCode = (code) => {
  const blob = new Blob([`${code}\n`], { type: 'text/plain;charset=utf-8' });
  const url = URL.createObjectURL(blob);
  const a = document.createElement('a');
  a.href = url;
  a.download = '5min-data-code.txt';
  a.click();
  URL.revokeObjectURL(url);
};

const syncRecoveryGateI18n = () => {
  if (recoveryTitle) recoveryTitle.textContent = tr('storageBackupAckTitle');
  if (recoveryBody) recoveryBody.textContent = tr('storageBackupAckBody');
  if (recoveryCopyBtn) recoveryCopyBtn.textContent = tr('storageBackupCopy');
  if (recoveryDownloadBtn) recoveryDownloadBtn.textContent = tr('storageBackupDownload');
  if (recoveryCheckLabel) recoveryCheckLabel.textContent = tr('storageBackupAckCheck');
  if (recoveryConfirm) recoveryConfirm.textContent = tr('storageBackupAckConfirm');
};

const showRecoveryAck = () => {
  cloudSync.ensureDeviceCredentials();
  const code = prefs.formatRecoveryCode();
  if (!recoveryGate || !code) return;
  syncRecoveryGateI18n();
  if (recoveryCode) recoveryCode.textContent = code;
  if (recoveryCheck instanceof HTMLInputElement) recoveryCheck.checked = false;
  if (recoveryConfirm) recoveryConfirm.disabled = true;
  if (recoveryStatus) {
    recoveryStatus.hidden = true;
    recoveryStatus.textContent = '';
  }
  recoveryGate.hidden = false;
  document.body.classList.add('sheet-open');
};

const maybeRequireRecoveryAck = () => {
  if (prefs.getStorageMode() !== 'cloud') return;
  if (recoveryAcked()) return;
  showRecoveryAck();
};

const setRecoveryStatus = (msg) => {
  if (!recoveryStatus) return;
  recoveryStatus.hidden = !msg;
  recoveryStatus.textContent = msg || '';
};

progress.style.strokeDasharray = String(CIRC);
progress.style.strokeDashoffset = '0';
progress.classList.add('is-safe');

const tr = (key, vars) => t(locale, key, vars);

const fmt = (ms) => {
  const total = Math.max(0, Math.ceil(ms / 1000));
  const m = Math.floor(total / 60);
  const s = total % 60;
  return `${String(m).padStart(2, '0')}:${String(s).padStart(2, '0')}`;
};

/** 七段电子表：现代细段 + 鼠尾草绿底盘（a 顶 / b 右上 / c 右下 / d 底 / e 左下 / f 左上 / g 中） */
const DIGIT_SEGS = Object.freeze([
  'abcdef', 'bc', 'abged', 'abgcd', 'fgbc',
  'afgcd', 'afgcde', 'abc', 'abcdefg', 'abfgcd',
]);
const ALL_SEGS = 'abcdefg';
/** 熄灭段底盘：固定鼠尾草灰绿，不随亮段染色 */
const WATCH_CHASSIS = '#e4ece8';

const svgN = (v) => Math.round(Number(v) * 10) / 10;

const hBar = (x, y, w, t) => {
  const tip = t * 0.55;
  return (
    `M${svgN(x)} ${svgN(y + t / 2)} L${svgN(x + tip)} ${svgN(y)} H${svgN(x + w - tip)} ` +
    `L${svgN(x + w)} ${svgN(y + t / 2)} L${svgN(x + w - tip)} ${svgN(y + t)} H${svgN(x + tip)} Z`
  );
};

const vBar = (x, y, h, t) => {
  const tip = t * 0.55;
  return (
    `M${svgN(x + t / 2)} ${svgN(y)} L${svgN(x + t)} ${svgN(y + tip)} V${svgN(y + h - tip)} ` +
    `L${svgN(x + t / 2)} ${svgN(y + h)} L${svgN(x)} ${svgN(y + h - tip)} V${svgN(y + tip)} Z`
  );
};

const digitSegMap = (ox, oy) => {
  const dw = 24;
  const dh = 38;
  const t = 3;
  const gap = 1.25;
  const mid = dh / 2;
  const inset = 2.2;
  return {
    a: hBar(ox + inset, oy, dw - inset * 2, t),
    g: hBar(ox + inset, oy + mid - t / 2, dw - inset * 2, t),
    d: hBar(ox + inset, oy + dh - t, dw - inset * 2, t),
    f: vBar(ox, oy + t + gap, mid - t - gap * 2, t),
    b: vBar(ox + dw - t, oy + t + gap, mid - t - gap * 2, t),
    e: vBar(ox, oy + mid + gap, mid - t - gap * 2, t),
    c: vBar(ox + dw - t, oy + mid + gap, mid - t - gap * 2, t),
  };
};

const digitPaths = (d, ox, oy) => {
  const segs = digitSegMap(ox, oy);
  const on = DIGIT_SEGS[d] || '';
  let out = '';
  for (const k of ALL_SEGS) {
    if (on.includes(k)) out += `<path fill="currentColor" d="${segs[k]}"/>`;
    else out += `<path fill="${WATCH_CHASSIS}" d="${segs[k]}"/>`;
  }
  return out;
};

const colonPaths = (ox, oy) => {
  const cx = svgN(ox + 6);
  return (
    `<g class="watch-colon">` +
    `<circle fill="currentColor" cx="${cx}" cy="${svgN(oy + 11)}" r="2.15"/>` +
    `<circle fill="currentColor" cx="${cx}" cy="${svgN(oy + 27)}" r="2.15"/>` +
    `</g>`
  );
};

/** 固定 MM:SS 五槽布局，切换 3/5/10 分钟时尺寸不变；槽位在 144 宽内左右对称（边距 6） */
const WATCH_W = 144;
const WATCH_H = 48;
const WATCH_SLOTS = Object.freeze([
  { kind: 'digit', x: 6 },
  { kind: 'digit', x: 38 },
  { kind: 'colon', x: 66 },
  { kind: 'digit', x: 82 },
  { kind: 'digit', x: 114 },
]);

/** 计时数字：现代七段风格（恒定画布） */
const digitalWatchSvg = (text) => {
  const raw = String(text).replace(/\D/g, '').padStart(4, '0').slice(-4);
  const digits = [raw[0], raw[1], raw[2], raw[3]].map(Number);
  const oy = 5;
  let di = 0;
  let glyphs = '';
  for (const slot of WATCH_SLOTS) {
    if (slot.kind === 'colon') {
      glyphs += colonPaths(slot.x, oy);
      continue;
    }
    glyphs += digitPaths(digits[di++], slot.x, oy);
  }
  return (
    `<svg xmlns="http://www.w3.org/2000/svg" width="${WATCH_W}" height="${WATCH_H}" viewBox="0 0 ${WATCH_W} ${WATCH_H}" aria-hidden="true">` +
    glyphs +
    `</svg>`
  );
};

const syncStartLabel = () => {
  if (finished && !running) startBtn.textContent = tr('again');
  else if (running) startBtn.textContent = tr('pause');
  else if (remainMs < totalMs && remainMs > 0) startBtn.textContent = tr('resume');
  else startBtn.textContent = tr('start');
};

const renderHabitStreak = () => {
  if (!habitStreakEl) return;
  const list = getHistory();
  const streak = getStreak(list);
  if (streak <= 0) {
    habitStreakEl.hidden = true;
    habitStreakEl.replaceChildren();
    if (retention.canRecoverStreakToday(list)) {
      habitStreakEl.hidden = false;
      const hint = document.createElement('span');
      hint.className = 'habit-streak-val';
      hint.textContent = tr('streakRecoverHint');
      habitStreakEl.append(hint);
    }
    return;
  }
  habitStreakEl.hidden = false;
  habitStreakEl.replaceChildren();
  const label = document.createElement('span');
  label.className = 'habit-streak-label';
  label.textContent = tr('streakLabel');
  const vals = document.createElement('span');
  vals.className = 'habit-streak-val';
  const milestone = retention.milestoneForStreak(streak);
  vals.textContent =
    milestone > 0 && streak === milestone
      ? tr('streakMilestoneHit', { n: String(streak) })
      : tr('streakDays', { n: String(streak) });
  habitStreakEl.append(label, vals);
  const next = retention.nextMilestone(streak);
  if (next && streak !== milestone) {
    const nextEl = document.createElement('span');
    nextEl.className = 'habit-streak-next';
    nextEl.textContent = tr('streakMilestoneNext', { n: String(next) });
    habitStreakEl.append(nextEl);
  }
};

const renderWeekInsight = () => {
  if (!weekInsightEl) return;
  weekInsightEl.hidden = false;
  const week = retention.weekInsight();
  const empty = week.thisCount <= 0 && week.lastCount <= 0;
  weekInsightEl.classList.toggle('is-empty', empty);
  if (weekInsightTitle) weekInsightTitle.textContent = tr('weekInsightTitle');
  if (weekInsightLine) {
    if (empty) {
      weekInsightLine.textContent = tr('weekInsightEmpty');
      return;
    }
    const base = tr('weekInsightLine', {
      this: String(week.thisCount),
      last: String(week.lastCount),
    });
    let delta = '';
    if (week.lastCount > 0 || week.thisCount > 0) {
      if (week.delta > 0) delta = ` · ${tr('weekInsightUp', { n: String(week.delta) })}`;
      else if (week.delta < 0) delta = ` · ${tr('weekInsightDown', { n: String(-week.delta) })}`;
      else if (week.lastCount > 0) delta = ` · ${tr('weekInsightFlat')}`;
    }
    weekInsightLine.textContent = base + delta;
  }
};

const renderDailyTip = () => {
  if (!dailyTipEl) return;
  const tip = retention.dailyTipForToday();
  dailyTipEl.hidden = false;
  dailyTipEl.href = `/knowledge/${tip.slug}.html`;
  if (dailyTipLabel) dailyTipLabel.textContent = tr('dailyTipLabel');
  if (dailyTipTitle) dailyTipTitle.textContent = tr(tip.titleKey);
  if (dailyTipMore) dailyTipMore.textContent = tr('dailyTipMore');
};

const renderAnalysisPanel = () => {
  renderWeekInsight();
  renderDailyTip();
};

const NUDGE_DISMISS_KEY = '5min.nudge_banner_dismissed_day';
const dayKeyNow = () => {
  const d = new Date();
  const y = d.getFullYear();
  const m = String(d.getMonth() + 1).padStart(2, '0');
  const day = String(d.getDate()).padStart(2, '0');
  return `${y}-${m}-${day}`;
};

const syncNudgeSchedule = () => {
  const stats = getTodayStats();
  void writeNudgeSchedule({
    enabled: retention.getNudgeEnabled(),
    hour: retention.getNudgeHour(),
    days: retention.getNudgeDays(),
    quietEnabled: retention.getFocusQuietEnabled(),
    quietStart: retention.getFocusQuietStart(),
    quietEnd: retention.getFocusQuietEnd(),
    todayKey: dayKey(),
    todayCount: stats.count,
    title: tr('nudgeNotifyTitle'),
    body: tr('nudgeNotifyBody'),
  });
};

const refreshLeaveBanner = () => {
  if (!leaveBanner) return;
  let dismissed = false;
  try {
    dismissed = sessionStorage.getItem(LEAVE_HINT_KEY) === '1';
  } catch {
    dismissed = false;
  }
  const show = running && !dismissed;
  leaveBanner.hidden = !show;
  if (!show) return;
  if (leaveBannerBody) leaveBannerBody.textContent = tr('leavePageHint');
  if (leaveBannerDismiss) leaveBannerDismiss.textContent = tr('leavePageHintDismiss');
};

const renderNudgeBanner = () => {
  if (!nudgeBanner) return;
  let dismissed = '';
  try {
    dismissed = localStorage.getItem(NUDGE_DISMISS_KEY) || '';
  } catch {
    dismissed = '';
  }
  const show = retention.shouldShowInAppNudge() && dismissed !== dayKeyNow();
  nudgeBanner.hidden = !show;
  if (!show) return;
  if (nudgeBannerTitle) nudgeBannerTitle.textContent = tr('nudgeBannerTitle');
  if (nudgeBannerBody) nudgeBannerBody.textContent = tr('nudgeBannerBody');
  if (nudgeBannerAction) nudgeBannerAction.textContent = tr('nudgeBannerAction');
  if (nudgeBannerDismiss) nudgeBannerDismiss.textContent = tr('nudgeBannerDismiss');
};

const maybeShowMilestone = () => {
  if (!milestoneBanner) return;
  const streak = getStreak(getHistory());
  const hit = retention.consumeNewMilestone(streak);
  if (!hit) {
    milestoneBanner.hidden = true;
    return;
  }
  milestoneBanner.hidden = false;
  if (milestoneBannerTitle) {
    milestoneBannerTitle.textContent = tr('milestoneToast', { n: String(hit) });
  }
  if (milestoneBannerDismiss) milestoneBannerDismiss.textContent = tr('nudgeBannerDismiss');
};

const refreshRetentionUi = () => {
  renderHabitStreak();
  renderWeekInsight();
  renderDailyTip();
  renderNudgeBanner();
  syncNudgeSchedule();
};

const renderDailyStats = () => {
  if (!dailyStatsEl) return;
  const { count, totalMs: dayMs } = getTodayStats();
  if (count <= 0 || dayMs <= 0) {
    dailyStatsEl.classList.add('is-empty');
    dailyStatsEl.textContent = `${tr('dailyStatsLabel')} · ${tr('dailyStatsEmpty')}`;
    refreshRetentionUi();
    return;
  }

  dailyStatsEl.classList.remove('is-empty');
  dailyStatsEl.replaceChildren();
  const label = document.createElement('span');
  label.className = 'cue-meta-label';
  label.textContent = tr('dailyStatsLabel');
  const vals = document.createElement('span');
  vals.className = 'cue-meta-vals';
  vals.append(
    Object.assign(document.createElement('strong'), { textContent: String(count) }),
    document.createTextNode(` ${tr('dailyStatsCountUnit')}`),
    Object.assign(document.createElement('span'), {
      className: 'cue-meta-sep',
      textContent: ' · ',
    }),
    Object.assign(document.createElement('strong'), {
      textContent: String(statsMinutes(dayMs)),
    }),
    document.createTextNode(` ${tr('dailyStatsMinutesUnit')}`),
  );
  dailyStatsEl.append(label, vals);
  refreshRetentionUi();
  maybeShowMilestone();
};

const syncAmbientI18n = () => {
  if (!ambientBtn || !ambientPanel) return;
  ambientBtn.setAttribute('aria-label', tr('ambientLabel'));
  ambientPanel.setAttribute('aria-label', tr('ambientLabel'));
  for (const btn of ambientPanel.querySelectorAll('button[data-ambient]')) {
    const key = AMBIENT_LABEL_KEYS[btn.dataset.ambient];
    if (key) btn.textContent = tr(key);
  }
};

const setSceneListOpen = (open) => {
  if (!sceneTrigger || !scenePopover) return;
  const wasOpen = !scenePopover.hidden;
  scenePopover.hidden = !open;
  sceneTrigger.setAttribute('aria-expanded', open ? 'true' : 'false');
  if (!open && wasOpen && sceneFilterQuery) {
    sceneFilterQuery = '';
    if (sceneSearch) sceneSearch.value = '';
    renderSceneListBody();
  }
};

const findBuiltInScene = (id) => SCENES.find((s) => s.id === id) || null;

const normalizeSceneQuery = (value) => String(value || '').trim().toLowerCase();

const sceneTextMatches = (parts, query) => {
  if (!query) return true;
  return parts.some((part) => String(part || '').toLowerCase().includes(query));
};

const persistSceneFilterChip = (chip) => {
  sceneFilterChip = chip || SCENE_FILTER_ALL;
  try {
    sessionStorage.setItem(SCENE_FILTER_STORAGE_KEY, sceneFilterChip);
  } catch {
    /* ignore */
  }
};

const resolveActiveFilterChip = (profile, customs) => {
  const chip = sceneFilterChip || SCENE_FILTER_ALL;
  if (chip === SCENE_FILTER_ALL || chip === SCENE_FILTER_SUGGESTED) return chip;
  if (chip === CUSTOM_GROUP_ID) return customs.length ? chip : SCENE_FILTER_ALL;
  const visible = orderSceneGroups(SCENE_GROUPS, profile);
  if (visible.some((group) => group.id === chip)) return chip;
  return SCENE_FILTER_ALL;
};

/** Display title for a scene id (built-in or custom). Plain text only. */
const resolveSceneTitle = (sceneId) => {
  if (!sceneId) return tr('historySceneDefault');
  const builtIn = findBuiltInScene(sceneId);
  if (builtIn) return tr(builtIn.titleKey || builtIn.labelKey);
  const custom = getCustomScene(sceneId);
  if (custom) return custom.name;
  return tr('historySceneDefault');
};

const scenePickerLabel = (sceneId) => {
  if (!sceneId) return tr('scenePlaceholder');
  const builtIn = findBuiltInScene(sceneId);
  if (builtIn) return tr(builtIn.labelKey);
  const custom = getCustomScene(sceneId);
  if (custom) {
    const unit = tr('customUnit');
    return `${custom.name} · ${custom.min} ${unit}`;
  }
  return tr('scenePlaceholder');
};

const pad2 = (n) => String(n).padStart(2, '0');

const formatDateTime = (at) => {
  const d = new Date(at);
  return (
    `${d.getFullYear()}-${pad2(d.getMonth() + 1)}-${pad2(d.getDate())} ` +
    `${pad2(d.getHours())}:${pad2(d.getMinutes())}`
  );
};

const appendSceneGroup = (groupId, labelText, items, { custom = false } = {}) => {
  if (!items.length || !sceneList) return;
  const groupLi = document.createElement('li');
  groupLi.className = 'scene-group';
  groupLi.setAttribute('role', 'presentation');

  const label = document.createElement('div');
  label.className = 'scene-group-label';
  label.setAttribute('aria-hidden', 'true');
  label.textContent = labelText;
  groupLi.append(label);

  const sub = document.createElement('ul');
  sub.className = 'scene-group-list';
  sub.setAttribute('role', 'group');
  sub.setAttribute('aria-label', labelText);

  for (const scene of items) {
    const li = document.createElement('li');
    li.setAttribute('role', 'presentation');
    const btn = document.createElement('button');
    btn.type = 'button';
    btn.dataset.scene = scene.id;
    if (custom) btn.dataset.custom = '1';
    btn.setAttribute('role', 'option');
    btn.setAttribute('aria-selected', scene.id === activeScene ? 'true' : 'false');
    btn.classList.toggle('active', scene.id === activeScene);
    btn.textContent = custom
      ? `${scene.name} · ${scene.min} ${tr('customUnit')}`
      : tr(scene.labelKey);
    li.append(btn);
    sub.append(li);
  }

  groupLi.append(sub);
  sceneList.append(groupLi);
};

const syncSceneFilterChrome = () => {
  if (sceneSearch) {
    const placeholder = tr('sceneSearchPlaceholder');
    sceneSearch.placeholder = placeholder;
    sceneSearch.setAttribute('aria-label', placeholder);
  }
  if (sceneSearchLabel) sceneSearchLabel.textContent = tr('sceneSearchPlaceholder');
  if (!sceneFilterChips) return;

  const profile = resolveSceneProfile(locale);
  const customs = listCustomScenes();
  const activeChip = resolveActiveFilterChip(profile, customs);
  if (activeChip !== sceneFilterChip) persistSceneFilterChip(activeChip);

  /** @type {{ id: string, label: string }[]} */
  const chips = [
    { id: SCENE_FILTER_ALL, label: tr('sceneFilterAll') },
    { id: SCENE_FILTER_SUGGESTED, label: tr(SUGGESTED_LABEL_KEY) },
  ];
  if (customs.length) {
    chips.push({ id: CUSTOM_GROUP_ID, label: tr('sceneGroupCustom') });
  }
  for (const group of orderSceneGroups(SCENE_GROUPS, profile)) {
    chips.push({ id: group.id, label: tr(group.labelKey) });
  }

  sceneFilterChips.replaceChildren();
  sceneFilterChips.setAttribute('aria-label', tr('sceneFilterLabel'));
  for (const chip of chips) {
    const btn = document.createElement('button');
    btn.type = 'button';
    btn.className = 'scene-filter-chip';
    btn.dataset.filter = chip.id;
    btn.setAttribute('aria-pressed', chip.id === sceneFilterChip ? 'true' : 'false');
    btn.textContent = chip.label;
    sceneFilterChips.append(btn);
  }
};

const renderSceneListBody = () => {
  if (!sceneList) return;
  sceneList.replaceChildren();

  const profile = resolveSceneProfile(locale);
  const customs = listCustomScenes();
  const query = normalizeSceneQuery(sceneFilterQuery);
  const chip = resolveActiveFilterChip(profile, customs);
  if (chip !== sceneFilterChip) persistSceneFilterChip(chip);

  const known = new Set([
    ...SCENES.map((s) => s.id),
    ...customs.map((s) => s.id),
  ]);
  const ranked = rankScenes(getSceneSessions(), known);
  const suggested = mergePinnedSuggested(
    ranked,
    profile.pin,
    known,
    SUGGESTED_TOP_N,
    profile.hideScenes
  )
    .map((id) => {
      const builtIn = findBuiltInScene(id);
      if (builtIn) return { ...builtIn, _custom: false };
      const custom = getCustomScene(id);
      if (custom) return { id: custom.id, name: custom.name, min: custom.min, _custom: true };
      return null;
    })
    .filter(Boolean);

  const matchBuiltIn = (scene) =>
    sceneTextMatches([tr(scene.titleKey || scene.labelKey), tr(scene.labelKey)], query);
  const matchCustom = (scene) =>
    sceneTextMatches([scene.name, `${scene.name} · ${scene.min}`], query);

  const showSuggested = query ? true : chip === SCENE_FILTER_ALL || chip === SCENE_FILTER_SUGGESTED;
  const showCustom = query ? true : chip === SCENE_FILTER_ALL || chip === CUSTOM_GROUP_ID;
  const showGroup = (groupId) => (query ? true : chip === SCENE_FILTER_ALL || chip === groupId);

  let appended = 0;

  if (showSuggested) {
    const items = suggested.filter((scene) =>
      scene._custom ? matchCustom(scene) : matchBuiltIn(scene)
    );
    if (items.length) {
      const groupLi = document.createElement('li');
      groupLi.className = 'scene-group';
      groupLi.setAttribute('role', 'presentation');
      const label = document.createElement('div');
      label.className = 'scene-group-label';
      label.setAttribute('aria-hidden', 'true');
      label.textContent = tr(SUGGESTED_LABEL_KEY);
      groupLi.append(label);
      const sub = document.createElement('ul');
      sub.className = 'scene-group-list';
      sub.setAttribute('role', 'group');
      sub.setAttribute('aria-label', tr(SUGGESTED_LABEL_KEY));
      for (const scene of items) {
        const li = document.createElement('li');
        li.setAttribute('role', 'presentation');
        const btn = document.createElement('button');
        btn.type = 'button';
        btn.dataset.scene = scene.id;
        if (scene._custom) btn.dataset.custom = '1';
        btn.setAttribute('role', 'option');
        btn.setAttribute('aria-selected', scene.id === activeScene ? 'true' : 'false');
        btn.classList.toggle('active', scene.id === activeScene);
        btn.textContent = scene._custom
          ? `${scene.name} · ${scene.min} ${tr('customUnit')}`
          : tr(scene.labelKey);
        li.append(btn);
        sub.append(li);
      }
      groupLi.append(sub);
      sceneList.append(groupLi);
      appended += items.length;
    }
  }

  if (showCustom) {
    const items = customs.filter(matchCustom);
    if (items.length) {
      appendSceneGroup(CUSTOM_GROUP_ID, tr('sceneGroupCustom'), items, { custom: true });
      appended += items.length;
    }
  }

  for (const group of orderSceneGroups(SCENE_GROUPS, profile)) {
    if (!showGroup(group.id)) continue;
    const items = SCENES.filter(
      (s) => s.group === group.id && !isSceneHidden(s.id, profile) && matchBuiltIn(s)
    );
    if (items.length) {
      appendSceneGroup(group.id, tr(group.labelKey), items);
      appended += items.length;
    }
  }

  if (!appended) {
    const empty = document.createElement('li');
    empty.className = 'scene-filter-empty';
    empty.setAttribute('role', 'presentation');
    empty.textContent = tr('sceneFilterEmpty');
    sceneList.append(empty);
  }
};

const syncSceneSelect = () => {
  if (!sceneSelect || !sceneTrigger || !sceneList || !sceneTriggerLabel) return;
  sceneSelect.setAttribute('aria-label', tr('scenesLabel'));
  sceneTrigger.setAttribute('aria-label', tr('scenesLabel'));
  sceneList.setAttribute('aria-label', tr('scenesLabel'));

  const profile = resolveSceneProfile(locale);
  if (activeScene && isSceneHidden(activeScene, profile) && !getCustomScene(activeScene)) {
    activeScene = null;
    persistTimerSession();
  }

  if (activeScene && (findBuiltInScene(activeScene) || getCustomScene(activeScene))) {
    sceneTriggerLabel.textContent = scenePickerLabel(activeScene);
    sceneTrigger.classList.remove('is-placeholder');
  } else {
    sceneTriggerLabel.textContent = tr('scenePlaceholder');
    sceneTrigger.classList.add('is-placeholder');
  }

  syncSceneFilterChrome();
  renderSceneListBody();
};

const syncBrandTitle = () => {
  if (activeScene) {
    const builtIn = findBuiltInScene(activeScene);
    if (builtIn) {
      brandTitle.textContent = tr(builtIn.titleKey);
      return;
    }
    const custom = getCustomScene(activeScene);
    if (custom) {
      brandTitle.textContent = custom.name;
      return;
    }
  }
  brandTitle.textContent = (LOCALES[locale] || LOCALES['zh-CN']).brandTitle;
};

const applyStaticI18n = () => {
  const pack = LOCALES[locale] || LOCALES['zh-CN'];
  document.documentElement.lang = pack.htmlLang;
  // Keep document LTR so chrome matches other locales; Arabic text uses CSS islands.
  document.documentElement.dir = 'ltr';
  document.documentElement.dataset.script = pack.dir === 'rtl' ? 'rtl' : 'ltr';
  syncBrandTitle();
  syncLangSelect();
  stageSection.setAttribute('aria-label', pack.stageLabel);
  actionsSection.setAttribute('aria-label', pack.actionsLabel);
  resetBtn.textContent = pack.reset;
  if (footnote) {
    const links = [
      { href: 'donate.html', label: pack.footerDonate || '捐赠' },
      { href: 'knowledge.html', label: pack.footerKnowledge || '如厕小知识' },
      { href: 'download.html', label: pack.downloadLabel || '下载 App' },
      { href: 'privacy.html', label: pack.footerPrivacy },
      { href: 'terms.html', label: pack.footerTerms },
      { href: 'faq.html', label: pack.footerFaq },
      { href: 'about.html', label: pack.aboutLabel },
    ];
    const frag = document.createDocumentFragment();
    links.forEach((item) => {
      frag.appendChild(
        Object.assign(document.createElement('a'), {
          href: item.href,
          textContent: item.label,
        }),
      );
    });
    footnote.replaceChildren(frag);
  }
  metaDescription?.setAttribute('content', pack.metaDescription);

  syncSceneSelect();
  syncAmbientI18n();
  syncPanelI18n();
  syncPersistHintI18n();
  syncInstallHintI18n();
  syncAlertWizardI18n();
  if (privacyGate && !privacyGate.hidden) syncPrivacyGateI18n();
  renderDailyStats();
  if (!recordsSheet?.hidden) renderRecordsPanel();
  if (!customScenesSheet?.hidden) renderCustomScenesPanel();
  syncStartLabel();
  if (!titleBlinkId) {
    const suffix = pack.titleSuffix || '';
    document.title = (running || remainMs < totalMs)
      ? (suffix ? `${fmt(remainMs)} · ${suffix}` : fmt(remainMs))
      : pack.titleIdle;
  }
};

const anySheetOpen = () =>
  !(recordsSheet?.hidden ?? true)
  || !(analysisSheet?.hidden ?? true)
  || !(customScenesSheet?.hidden ?? true)
  || !(settingsSheet?.hidden ?? true);

const syncPanelI18n = () => {
  if (recordsBtn) recordsBtn.setAttribute('aria-label', tr('tabRecords'));
  if (analysisBtn) analysisBtn.setAttribute('aria-label', tr('analysisLabel'));
  if (settingsBtn) settingsBtn.setAttribute('aria-label', tr('settingsLabel'));
  if (customScenesBtn) customScenesBtn.setAttribute('aria-label', tr('customScenesLabel'));
  if (recordsTitle) recordsTitle.textContent = tr('tabRecords');
  if (analysisTitle) analysisTitle.textContent = tr('analysisTitle');
  if (settingsTitle) settingsTitle.textContent = tr('settingsTitle') || tr('settingsLabel');
  if (customScenesTitle) customScenesTitle.textContent = tr('customScenesLabel');
  if (!(analysisSheet?.hidden ?? true)) renderAnalysisPanel();
  if (settingsLangLabel) settingsLangLabel.textContent = tr('langLabel');
  if (historyFilterLabel) historyFilterLabel.textContent = tr('historyFilterLabel');
  if (historyClearBtn) historyClearBtn.textContent = tr('historyClear');
  if (shareBtn) shareBtn.textContent = tr('shareLabel');
  if (exportBtn) exportBtn.textContent = tr('exportLabel');
  if (customScenesHint) customScenesHint.textContent = tr('customScenesEmptyHint');
  if (customSceneNameLabel) customSceneNameLabel.textContent = tr('customSceneNameLabel');
  if (customSceneMinLabel) customSceneMinLabel.textContent = tr('customSceneMinLabel');
  if (customSceneName) customSceneName.placeholder = tr('customSceneNamePlaceholder');
  if (customSceneSaveBtn) {
    const editing = !!(customSceneEditId && customSceneEditId.value);
    customSceneSaveBtn.textContent = editing ? tr('customSceneEdit') : tr('customSceneAdd');
  }
  if (customSceneCancelBtn) customSceneCancelBtn.textContent = tr('cancelLabel');
  if (recordsClose) recordsClose.setAttribute('aria-label', tr('closeLabel'));
  if (customScenesClose) customScenesClose.setAttribute('aria-label', tr('closeLabel'));
  if (settingsClose) settingsClose.setAttribute('aria-label', tr('closeLabel'));
  syncSettingsI18n();
  if (ritualMask && !ritualMask.hidden) refreshRitualLabels();
};

const fillSelect = (select, options, current) => {
  if (!select) return;
  select.replaceChildren();
  for (const opt of options) {
    const el = document.createElement('option');
    el.value = opt.value;
    el.textContent = opt.label;
    if (opt.value === current) el.selected = true;
    select.appendChild(el);
  }
};

const syncSettingsI18n = () => {
  if (settingsPrefsSectionTitle) settingsPrefsSectionTitle.textContent = tr('mineSectionPrefs');
  if (prefAlertsSectionTitle) prefAlertsSectionTitle.textContent = tr('prefAlertsSection');
  if (standRitualSectionTitle) standRitualSectionTitle.textContent = tr('standRitualSection');
  if (storageSectionTitle) storageSectionTitle.textContent = tr('storageSection');
  if (localBackupSectionTitle) localBackupSectionTitle.textContent = tr('localBackupSection');

  if (alertProfileLabel) alertProfileLabel.textContent = tr('alertProfileLabel');
  fillSelect(alertProfileSelect, [
    { value: p0.PROFILE_NORMAL, label: tr('alertProfileNormal') },
    { value: p0.PROFILE_QUIET, label: tr('alertProfileQuiet') },
    { value: p0.PROFILE_SILENT, label: tr('alertProfileSilent') },
  ], p0.getAlertProfile());

  if (standRitualLabel) standRitualLabel.textContent = tr('standRitualLabel');
  fillSelect(standRitualSelect, [
    { value: p0.RITUAL_OFF, label: tr('standRitualOff') },
    { value: p0.RITUAL_BASIC, label: tr('standRitualBasic') },
  ], p0.getStandRitual());

  if (overtimeInsightPrefLabel) overtimeInsightPrefLabel.textContent = tr('prefOvertimeInsight');
  if (overtimeInsightToggle instanceof HTMLInputElement) {
    overtimeInsightToggle.checked = p0.getShowOvertimeInsight();
  }
  if (nudgeSectionTitle) nudgeSectionTitle.textContent = tr('nudgeSection');
  if (nudgeEnabledLabel) nudgeEnabledLabel.textContent = tr('nudgeEnabled');
  if (nudgeEnabledToggle instanceof HTMLInputElement) {
    nudgeEnabledToggle.checked = retention.getNudgeEnabled();
  }
  if (nudgeHourLabel) nudgeHourLabel.textContent = tr('nudgeHourLabel');
  fillSelect(
    nudgeHourSelect,
    Array.from({ length: 24 }, (_, h) => ({
      value: String(h),
      label: `${String(h).padStart(2, '0')}:00`,
    })),
    String(retention.getNudgeHour()),
  );
  if (nudgeDaysLabel) nudgeDaysLabel.textContent = tr('nudgeDaysLabel');
  fillSelect(
    nudgeDaysSelect,
    [
      { value: retention.NUDGE_DAYS_EVERYDAY, label: tr('nudgeDaysEveryday') },
      { value: retention.NUDGE_DAYS_WEEKDAYS, label: tr('nudgeDaysWeekdays') },
      { value: retention.NUDGE_DAYS_WEEKENDS, label: tr('nudgeDaysWeekends') },
    ],
    retention.getNudgeDays(),
  );
  if (focusQuietSectionTitle) focusQuietSectionTitle.textContent = tr('focusQuietSection');
  if (focusQuietEnabledLabel) focusQuietEnabledLabel.textContent = tr('focusQuietEnabled');
  if (focusQuietEnabledToggle instanceof HTMLInputElement) {
    focusQuietEnabledToggle.checked = retention.getFocusQuietEnabled();
  }
  if (focusQuietStartLabel) focusQuietStartLabel.textContent = tr('focusQuietStart');
  if (focusQuietEndLabel) focusQuietEndLabel.textContent = tr('focusQuietEnd');
  const quietHours = Array.from({ length: 24 }, (_, h) => ({
    value: String(h),
    label: `${String(h).padStart(2, '0')}:00`,
  }));
  fillSelect(focusQuietStartSelect, quietHours, String(retention.getFocusQuietStart()));
  fillSelect(focusQuietEndSelect, quietHours, String(retention.getFocusQuietEnd()));
  if (profileSectionTitle) profileSectionTitle.textContent = tr('profileSection');
  if (profileAddLabel) profileAddLabel.textContent = tr('profileAdd');
  else if (profileAddBtn) profileAddBtn.textContent = tr('profileAdd');
  renderProfileList();
  if (scenePackSectionTitle) scenePackSectionTitle.textContent = tr('scenePackSection');
  if (scenePackHint) scenePackHint.textContent = tr('scenePackHint');
  if (warnMinutePrefLabel) warnMinutePrefLabel.textContent = tr('prefWarnMinute');
  if (warnMinuteToggle instanceof HTMLInputElement) {
    warnMinuteToggle.checked = prefs.getWarnMinute();
  }
  if (localBackupExportLabel) localBackupExportLabel.textContent = tr('localBackupExport');
  else if (localBackupExportBtn) localBackupExportBtn.textContent = tr('localBackupExport');
  if (localBackupImportLabel) localBackupImportLabel.textContent = tr('localBackupImport');
  else if (localBackupImportBtn) localBackupImportBtn.textContent = tr('localBackupImport');
  syncPersistHintI18n();
  syncAlertWizardI18n();

  if (storageModeLabel) storageModeLabel.textContent = tr('storageModeLabel');
  fillSelect(storageModeSelect, [
    { value: 'local', label: tr('storageModeLocal') },
    { value: 'cloud', label: tr('storageModeCloud') },
  ], prefs.getStorageMode());

  if (storageBackupShowLabel) storageBackupShowLabel.textContent = tr('storageBackupShow');
  else if (storageBackupShowBtn) storageBackupShowBtn.textContent = tr('storageBackupShow');
  if (storageBackupCopyBtn) storageBackupCopyBtn.textContent = tr('storageBackupCopy');
  if (storageBackupDownloadBtn) storageBackupDownloadBtn.textContent = tr('storageBackupDownload');
  if (storageRestoreLabel) storageRestoreLabel.textContent = tr('storageRestoreLabel');
  syncRecoveryGateI18n();
  refreshLeaveBanner();
  if (storageRestoreInput) {
    storageRestoreInput.placeholder = tr('storageRestorePlaceholder');
  }
  if (storageRestoreBtn) storageRestoreBtn.textContent = tr('storageRestoreAction');
  syncStorageBackupUi();
};

const setDrawerOpen = (toggleEl, bodyEl, open) => {
  if (toggleEl) toggleEl.setAttribute('aria-expanded', open ? 'true' : 'false');
  if (bodyEl) bodyEl.hidden = !open;
};

const syncStorageBackupUi = () => {
  const cloud = prefs.getStorageMode() === 'cloud';
  // Cloud mode always offers backup UI; credentials are created on first show/enable.
  if (storageBackupBlock) storageBackupBlock.hidden = !cloud;
  if (!cloud) {
    setDrawerOpen(storageBackupShowBtn, storageBackupBody, false);
    if (storageBackupCode) storageBackupCode.textContent = '';
    setBackupStatus('', false);
    if (storageSyncStatus && storageSyncStatus.dataset.degraded === '1') {
      setStorageStatus('', false);
      delete storageSyncStatus.dataset.degraded;
    }
    return;
  }
  if (cloudSync.isCloudDown()) {
    setStorageStatus(tr('storageCloudDegraded'));
    if (storageSyncStatus) storageSyncStatus.dataset.degraded = '1';
  } else if (storageSyncStatus && storageSyncStatus.dataset.degraded === '1') {
    setStorageStatus('', false);
    delete storageSyncStatus.dataset.degraded;
  }
  if (storageBackupNeedSave) {
    const need = !recoveryAcked();
    storageBackupNeedSave.hidden = !need;
    if (need) storageBackupNeedSave.textContent = tr('storageBackupNeedSave');
  }
};

const setRecordsOpen = (open) => {
  if (!recordsSheet || !recordsBtn) return;
  recordsSheet.hidden = !open;
  recordsBtn.setAttribute('aria-expanded', open ? 'true' : 'false');
  if (open) {
    setAnalysisOpen(false);
    setCustomScenesOpen(false);
    setSettingsOpen(false);
    setSceneListOpen(false);
    setAmbientPanelOpen(false);
    renderRecordsPanel();
  }
  document.body.classList.toggle('sheet-open', anySheetOpen());
};

const setAnalysisOpen = (open) => {
  if (!analysisSheet || !analysisBtn) return;
  analysisSheet.hidden = !open;
  analysisBtn.setAttribute('aria-expanded', open ? 'true' : 'false');
  if (open) {
    setRecordsOpen(false);
    setCustomScenesOpen(false);
    setSettingsOpen(false);
    setSceneListOpen(false);
    setAmbientPanelOpen(false);
    renderAnalysisPanel();
  }
  document.body.classList.toggle('sheet-open', anySheetOpen());
};

const setCustomScenesOpen = (open) => {
  if (!customScenesSheet) return;
  customScenesSheet.hidden = !open;
  if (customScenesBtn) {
    customScenesBtn.setAttribute('aria-expanded', open ? 'true' : 'false');
  }
  if (open) {
    setRecordsOpen(false);
    setAnalysisOpen(false);
    setSettingsOpen(false);
    setSceneListOpen(false);
    setAmbientPanelOpen(false);
    resetCustomSceneForm();
    renderCustomScenesPanel();
  }
  document.body.classList.toggle('sheet-open', anySheetOpen());
};

const setSettingsOpen = (open) => {
  if (!settingsSheet || !settingsBtn) return;
  settingsSheet.hidden = !open;
  settingsBtn.setAttribute('aria-expanded', open ? 'true' : 'false');
  if (open) {
    setRecordsOpen(false);
    setAnalysisOpen(false);
    setCustomScenesOpen(false);
    setSceneListOpen(false);
    setAmbientPanelOpen(false);
    syncSettingsI18n();
  }
  document.body.classList.toggle('sheet-open', anySheetOpen());
};

const setStorageStatus = (msg, visible = true) => {
  if (!storageSyncStatus) return;
  storageSyncStatus.hidden = !visible || !msg;
  storageSyncStatus.textContent = msg || '';
};

const syncPersistHintI18n = () => {
  if (persistHintText) persistHintText.textContent = tr('persistHintIos');
  if (persistHintDismiss) persistHintDismiss.textContent = tr('persistHintDismiss');
};

const syncInstallHintI18n = () => {
  if (installHintText) installHintText.textContent = tr('installHintText');
  if (installHintAction) installHintAction.textContent = tr('installHintAction');
  if (installHintDismiss) installHintDismiss.textContent = tr('installHintDismiss');
};

const syncAlertWizardI18n = () => {
  if (alertWizardTitle) alertWizardTitle.textContent = tr('alertWizardTitle');
  if (alertWizardStep1) alertWizardStep1.textContent = tr('alertWizardStep1');
  if (alertWizardStep2) alertWizardStep2.textContent = tr('alertWizardStep2');
  if (alertWizardStep3) alertWizardStep3.textContent = tr('alertWizardStep3');
  if (alertWizardStep4) alertWizardStep4.textContent = tr('alertWizardStep4');
  if (alertWizardDismiss) alertWizardDismiss.textContent = tr('alertWizardDismiss');
};

const syncPrivacyGateI18n = () => {
  if (privacyTitle) privacyTitle.textContent = tr('privacyTitle');
  if (privacyMessage) privacyMessage.textContent = tr('privacyMessage');
  if (privacyCheckLabel) privacyCheckLabel.textContent = tr('privacyCheckLabel');
  if (privacyDocLink) privacyDocLink.textContent = tr('privacyLink');
  if (termsDocLink) termsDocLink.textContent = tr('termsLink');
  if (privacyAgree) privacyAgree.textContent = tr('privacyAgree');
  if (privacyDisagree) privacyDisagree.textContent = tr('privacyDisagree');
};

const refreshPersistHint = () => {
  if (!persistHint) return;
  const ua = typeof navigator !== 'undefined' ? navigator.userAgent : '';
  const show = shouldShowPersistHint(ua, {
    standalone: isStandaloneDisplay(),
    maxTouchPoints: navigator.maxTouchPoints || 0,
    platform: navigator.platform || '',
  });
  persistHint.hidden = !show;
  if (show) syncPersistHintI18n();
};

const refreshInstallHint = () => {
  if (!installHint) return;
  const show = shouldShowInstallHint();
  installHint.hidden = !show;
  if (show) syncInstallHintI18n();
};

const notifyPermission = () => {
  if (!('Notification' in globalThis)) return '';
  try {
    return String(Notification.permission || '');
  } catch {
    return '';
  }
};

const refreshAlertWizard = () => {
  if (!alertWizard) return;
  const show = shouldShowAlertWizard({ permission: notifyPermission() });
  alertWizard.hidden = !show;
  if (show) syncAlertWizardI18n();
};

const ensurePrivacyAccepted = () =>
  new Promise((resolve) => {
    if (isPrivacyAccepted()) {
      if (privacyGate) privacyGate.hidden = true;
      resolve(true);
      return;
    }
    if (!privacyGate || !privacyAgree || !privacyDisagree || !privacyCheck) {
      resolve(true);
      return;
    }
    syncPrivacyGateI18n();
    privacyCheck.checked = false;
    privacyAgree.disabled = true;
    privacyGate.hidden = false;
    const onCheck = () => {
      privacyAgree.disabled = !privacyCheck.checked;
    };
    const cleanup = () => {
      privacyCheck.removeEventListener('change', onCheck);
      privacyAgree.removeEventListener('click', onAgree);
      privacyDisagree.removeEventListener('click', onDisagree);
    };
    const onAgree = () => {
      if (!privacyCheck.checked) return;
      acceptPrivacy();
      cleanup();
      privacyGate.hidden = true;
      resolve(true);
    };
    const onDisagree = () => {
      cleanup();
      try {
        window.location.replace('about:blank');
      } catch {
        privacyGate.hidden = false;
      }
      resolve(false);
    };
    privacyCheck.addEventListener('change', onCheck);
    privacyAgree.addEventListener('click', onAgree);
    privacyDisagree.addEventListener('click', onDisagree);
  });

const stripBootQueryParams = () => {
  try {
    const url = new URL(location.href);
    let changed = false;
    for (const key of ['start']) {
      if (url.searchParams.has(key)) {
        url.searchParams.delete(key);
        changed = true;
      }
    }
    if (changed) {
      const next = `${url.pathname}${url.search}${url.hash}`;
      history.replaceState({}, '', next || url.pathname);
    }
  } catch {
    /* ignore */
  }
};

const applyBootPreset = () => {
  const builtIn = bootSceneId ? findBuiltInScene(bootSceneId) : null;
  const custom = !builtIn && bootSceneId ? getCustomScene(bootSceneId) : null;
  if (builtIn) {
    const min = bootSec > 0 ? bootSec / 60 : builtIn.min;
    setPreset(min, builtIn.id);
    return true;
  }
  if (custom) {
    const min = bootSec > 0 ? bootSec / 60 : custom.min;
    setPreset(min, custom.id);
    return true;
  }
  if (bootSec > 0) {
    syncSceneUi();
    return false;
  }
  setPreset(5, 'toilet');
  return true;
};

const setLocalBackupStatus = (msg, visible = true) => {
  if (!localBackupStatus) return;
  localBackupStatus.hidden = !visible || !msg;
  localBackupStatus.textContent = msg || '';
};

const setBackupStatus = (msg, visible = true) => {
  if (!storageBackupStatus) return;
  storageBackupStatus.hidden = !visible || !msg;
  storageBackupStatus.textContent = msg || '';
};

const sceneLabelForExport = (row) => {
  const sid = row.sceneId || '';
  if (!sid) return '';
  const builtIn = findBuiltInScene(sid);
  if (builtIn) return tr(builtIn.titleKey);
  const custom = getCustomScene(sid);
  if (custom) return custom.name;
  return sid;
};

const downloadCsv = (text) => {
  const blob = new Blob([text], { type: 'text/csv;charset=utf-8' });
  const url = URL.createObjectURL(blob);
  const a = document.createElement('a');
  a.href = url;
  a.download = `5min-history-${new Date().toISOString().slice(0, 10)}.csv`;
  a.rel = 'noopener';
  document.body.appendChild(a);
  a.click();
  a.remove();
  window.setTimeout(() => URL.revokeObjectURL(url), 1500);
};

const fmtOvertime = (ms) => {
  const total = Math.max(0, Math.floor(ms / 1000));
  const m = Math.floor(total / 60);
  const s = total % 60;
  return `${String(m).padStart(2, '0')}:${String(s).padStart(2, '0')}`;
};

const commitOvertimeToHistoryIfNeeded = () => {
  if (!inOvertime || overtimeMs <= 0 || !lastRecordedSessionId) return;
  const ot = overtimeMs;
  updateSessionElapsed(lastRecordedSessionId, totalMs + overtimeMs);
  p0.recordOvertime(ot);
  renderDailyStats();
};

const clearOvertimeState = () => {
  inOvertime = false;
  overtimeAt = 0;
  overtimeMs = 0;
  lastOvertimeLabel = '';
};

const refreshRitualLabels = () => {
  const scene = findBuiltInScene(activeScene || '');
  const group = scene?.group || (getCustomScene(activeScene || '') ? CUSTOM_GROUP_ID : '');
  const pack = p0.resolveRitualPack(activeScene || '', group);
  const steps = pack.stepKeys || [];
  if (ritualTitle) ritualTitle.textContent = tr(pack.titleKey || 'standRitualTitle');
  if (ritualStep0) ritualStep0.textContent = tr(steps[0] || 'standRitualStepUp');
  if (ritualStep1) ritualStep1.textContent = tr(steps[1] || 'standRitualStepStretch');
  if (ritualStep2) ritualStep2.textContent = tr(steps[2] || 'standRitualStepLeave');
  if (ritualSkip) ritualSkip.textContent = tr('standRitualSkip');
  if (ritualDone) ritualDone.textContent = tr('standRitualDone');
};

const maybeShowRitual = () => {
  if (p0.getStandRitual() !== p0.RITUAL_BASIC || !ritualMask) return;
  ritualChecks = [false, false, false];
  refreshRitualLabels();
  for (const btn of ritualMask.querySelectorAll('.ritual-step')) {
    btn.classList.remove('is-on');
  }
  ritualMask.hidden = false;
};

const dismissRitual = () => {
  if (ritualMask) ritualMask.hidden = true;
};

const showShareToast = (msg) => {
  if (!shareToast) return;
  shareToast.hidden = false;
  shareToast.textContent = msg;
  if (shareToastTimer) clearTimeout(shareToastTimer);
  shareToastTimer = window.setTimeout(() => {
    shareToast.hidden = true;
    shareToast.textContent = '';
  }, 2200);
};

const renderOvertimeInsight = () => {
  if (!overtimeInsightEl) return;
  if (!p0.getShowOvertimeInsight()) {
    overtimeInsightEl.hidden = true;
    return;
  }
  const stats = p0.readOvertimeStats();
  overtimeInsightEl.hidden = false;
  if (overtimeInsightTitle) overtimeInsightTitle.textContent = tr('overtimeInsightTitle');
  if (overtimeInsightHint) {
    overtimeInsightHint.textContent = stats.count > 0
      ? tr('overtimeInsightTip')
      : tr('overtimeInsightHint');
  }
  if (overtimeInsightLine) {
    overtimeInsightLine.textContent = stats.count > 0
      ? tr('overtimeInsightLine', {
        count: String(stats.count),
        mins: String(p0.insightMinutes(stats.ms)),
      })
      : tr('overtimeInsightEmpty');
  }
};

const renderRecordsWeekInsight = () => {
  if (!recordsWeekInsightEl) return;
  const week = retention.weekInsight();
  if (week.thisCount <= 0 && week.lastCount <= 0) {
    recordsWeekInsightEl.hidden = true;
    return;
  }
  recordsWeekInsightEl.hidden = false;
  if (recordsWeekInsightTitle) {
    recordsWeekInsightTitle.textContent = tr('weekInsightTitle');
  }
  if (recordsWeekInsightLine) {
    let line = tr('weekInsightLine', {
      this: String(week.thisCount),
      last: String(week.lastCount),
    });
    if (week.delta > 0) line += ` · ${tr('weekInsightUp', { n: String(week.delta) })}`;
    else if (week.delta < 0) line += ` · ${tr('weekInsightDown', { n: String(-week.delta) })}`;
    else if (week.lastCount > 0) line += ` · ${tr('weekInsightFlat')}`;
    recordsWeekInsightLine.textContent = line;
  }
};

const renderRecordsPanel = () => {
  if (!recordsPeriod || !recordsStreak || !historyList) return;
  const all = getHistory();
  let periodMins = 0;
  for (let i = 0; i < all.length; i += 1) periodMins += all[i].minutes;
  const streak = getStreak(all);

  renderOvertimeInsight();
  renderRecordsWeekInsight();

  recordsPeriod.replaceChildren();
  const periodLabel = document.createElement('span');
  periodLabel.textContent = tr('weekStatsLabel');
  const periodVals = document.createElement('strong');
  if (all.length <= 0) {
    periodVals.textContent = tr('weekStatsEmpty');
  } else {
    periodVals.textContent = tr('weekStatsText', {
      count: String(all.length),
      mins: String(periodMins),
    });
  }
  recordsPeriod.append(periodLabel, periodVals);

  recordsStreak.replaceChildren();
  const streakLabel = document.createElement('span');
  streakLabel.textContent = tr('streakLabel');
  const streakVals = document.createElement('strong');
  streakVals.textContent = streak > 0
    ? tr('streakDays', { n: String(streak) })
    : tr('streakNone');
  recordsStreak.append(streakLabel, streakVals);

  if (historyFilter) {
    const seen = new Set();
    historyFilter.replaceChildren();
    const optAll = document.createElement('option');
    optAll.value = '';
    optAll.textContent = tr('historyFilterAll');
    historyFilter.append(optAll);
    for (const row of all) {
      const sid = row.sceneId;
      if (!sid || seen.has(sid)) continue;
      seen.add(sid);
      const opt = document.createElement('option');
      opt.value = sid;
      opt.textContent = resolveSceneTitle(sid);
      historyFilter.append(opt);
    }
    historyFilter.value = historyFilterSceneId;
    if (historyFilter.value !== historyFilterSceneId) {
      historyFilterSceneId = '';
      historyFilter.value = '';
    }
  }

  const rows = historyFilterSceneId
    ? all.filter((row) => row.sceneId === historyFilterSceneId)
    : all;
  historyList.replaceChildren();
  if (historyEmptyHint) {
    historyEmptyHint.hidden = rows.length > 0;
    historyEmptyHint.textContent = tr('historyEmpty');
  }
  for (const row of rows) {
    const li = document.createElement('li');
    li.className = 'history-item';
    const body = document.createElement('div');
    body.className = 'history-item-body';
    const sceneEl = document.createElement('div');
    sceneEl.className = 'history-item-scene';
    sceneEl.textContent = resolveSceneTitle(row.sceneId);
    const meta = document.createElement('div');
    meta.className = 'history-item-meta';
    meta.textContent = `${tr('historyDurationLine', { n: String(row.minutes) })} · ${tr('historyTimeLine', { time: formatDateTime(row.at) })}`;
    body.append(sceneEl, meta);
    const actions = document.createElement('div');
    actions.className = 'history-item-actions';
    const del = document.createElement('button');
    del.type = 'button';
    del.dataset.historyDelete = row.id;
    del.textContent = tr('historyDelete');
    actions.append(del);
    li.append(body, actions);
    historyList.append(li);
  }
};

const resetCustomSceneForm = () => {
  if (customSceneEditId) customSceneEditId.value = '';
  if (customSceneName) customSceneName.value = '';
  if (customSceneMin) customSceneMin.value = '5';
  if (customSceneCancelBtn) customSceneCancelBtn.hidden = true;
  if (customSceneSaveBtn) customSceneSaveBtn.textContent = tr('customSceneAdd');
};

const renderScenePackList = () => {
  if (!scenePackList) return;
  scenePackList.replaceChildren();
  for (const pack of SCENE_PACKS) {
    const row = document.createElement('button');
    row.type = 'button';
    row.className = 'settings-drawer-toggle';
    row.dataset.scenePack = pack.id;
    const label = document.createElement('span');
    label.textContent = `${tr('scenePackApply')} · ${tr(pack.labelKey)}`;
    row.append(label);
    scenePackList.append(row);
  }
};

const renderProfileList = () => {
  if (!profileList) return;
  profileList.replaceChildren();
  const active = prefs.getActiveProfileId();
  const profiles = prefs.listProfiles();
  const def = document.createElement('div');
  def.className = 'sheet-hint';
  def.textContent = active
    ? `${tr('profileDefault')} → ${profiles.find((p) => p.id === active)?.name || active}`
    : tr('profileDefault');
  profileList.append(def);
  for (const p of profiles) {
    const row = document.createElement('button');
    row.type = 'button';
    row.className = 'settings-drawer-toggle';
    row.dataset.profileSwitch = p.id;
    const label = document.createElement('span');
    label.textContent =
      p.id === active ? `✓ ${p.name}` : `${tr('profileSwitch')} · ${p.name}`;
    row.append(label);
    profileList.append(row);
  }
  if (profileAddBtn instanceof HTMLButtonElement) {
    profileAddBtn.disabled = profiles.length >= prefs.MAX_PROFILES;
  }
};

const renderCustomScenesPanel = () => {
  if (!customSceneList) return;
  const scenes = listCustomScenes();
  customSceneList.replaceChildren();
  if (customScenesHint) {
    customScenesHint.textContent = scenes.length
      ? tr('customScenesCount', { n: String(scenes.length) })
      : tr('customScenesEmptyHint');
  }
  renderScenePackList();
  for (const scene of scenes) {
    const li = document.createElement('li');
    li.className = 'custom-scene-item';
    const body = document.createElement('div');
    body.className = 'custom-scene-item-body';
    const nameEl = document.createElement('div');
    nameEl.className = 'custom-scene-item-name';
    nameEl.textContent = scene.name;
    const meta = document.createElement('div');
    meta.className = 'custom-scene-item-meta';
    meta.textContent = `${scene.min} ${tr('customUnit')}`;
    body.append(nameEl, meta);
    const actions = document.createElement('div');
    actions.className = 'custom-scene-item-actions';
    const useBtn = document.createElement('button');
    useBtn.type = 'button';
    useBtn.dataset.customUse = scene.id;
    useBtn.textContent = tr('customSceneUse');
    const editBtn = document.createElement('button');
    editBtn.type = 'button';
    editBtn.dataset.customEdit = scene.id;
    editBtn.textContent = tr('customSceneEdit');
    const delBtn = document.createElement('button');
    delBtn.type = 'button';
    delBtn.dataset.customDelete = scene.id;
    delBtn.textContent = tr('historyDelete');
    actions.append(useBtn, editBtn, delBtn);
    li.append(body, actions);
    customSceneList.append(li);
  }
  if (customSceneSaveBtn && listCustomScenes().length >= CUSTOM_MAX_COUNT && !(customSceneEditId?.value)) {
    customSceneSaveBtn.disabled = true;
  } else if (customSceneSaveBtn) {
    customSceneSaveBtn.disabled = false;
  }
};

const syncLangSelect = () => {
  if (!settingsLocaleSelect) return;
  fillSelect(
    settingsLocaleSelect,
    LOCALE_CODES.map((code) => ({
      value: code,
      label: LOCALE_NATIVE_NAMES[code] ?? code,
    })),
    locale,
  );
};

const setLocale = async (next) => {
  const resolved = resolveLocale(next) ?? locale;
  await ensureLocale(resolved);
  locale = resolved;
  try { localStorage.setItem(STORAGE_KEY, locale); } catch { /* ignore */ }
  prefs.setLocale(locale);
  applyStaticI18n();
  render();
  schedulePrefsPush();
};

const stopTitleBlink = () => {
  if (!titleBlinkId) return;
  clearInterval(titleBlinkId);
  titleBlinkId = 0;
};

/** Scene/group finish tip key; null when no scene (generic copy). */
const resolveDoneTipKey = (sceneId = activeScene) => {
  if (!sceneId) return null;
  const scene = SCENES.find((s) => s.id === sceneId);
  if (scene?.doneKey) return scene.doneKey;
  if (scene?.group) {
    const group = SCENE_GROUPS.find((g) => g.id === scene.group);
    if (group?.doneKey) return group.doneKey;
  }
  return null;
};

const statusDoneText = () => {
  const tipKey = resolveDoneTipKey();
  return tipKey ? tr('statusDoneTip', { tip: tr(tipKey) }) : tr('statusDone');
};

const titleDoneBlinkText = () => {
  const tipKey = resolveDoneTipKey();
  return tipKey ? tr('titleDoneBlinkTip', { tip: tr(tipKey) }) : tr('titleDoneBlink');
};

const notifyBodyText = (vars) => {
  const tipKey = resolveDoneTipKey();
  return tipKey
    ? tr('notifyBodyTip', { ...vars, tip: tr(tipKey) })
    : tr('notifyBody', vars);
};

const startTitleBlink = () => {
  stopTitleBlink();
  let flip = false;
  titleBlinkId = window.setInterval(() => {
    document.title = flip
      ? titleDoneBlinkText()
      : tr('titleDoneZero', { n: String(sessionMinutes()) });
    flip = !flip;
  }, 800);
};

const sessionMinutes = () => Math.max(1, Math.round(totalMs / 60_000));

/** Scene title for finish notify; generic brand when no scene selected. */
const notifySceneName = () => {
  if (activeScene) {
    const builtIn = findBuiltInScene(activeScene);
    if (builtIn) return tr(builtIn.titleKey);
    const custom = getCustomScene(activeScene);
    if (custom) return custom.name;
  }
  return tr('brandTitle');
};

const maybeNotify = () => {
  if (!('Notification' in globalThis)) return;
  if (Notification.permission !== 'granted') return;
  const scheduledEnd = endAt || Date.now();
  void (async () => {
    if (await finishAlreadyNotified(scheduledEnd)) return;
    await markFinishNotified(scheduledEnd);
    try {
      const vars = { n: String(sessionMinutes()), scene: notifySceneName() };
      const n = new Notification(tr('notifyTitle', vars), {
        body: notifyBodyText(vars),
        icon: 'img/logo.png',
        tag: '5min-timer',
        renotify: true,
        silent: false,
        vibrate: getVibratePattern(),
      });
      n.addEventListener('click', () => {
        globalThis.focus();
        void realertFromGesture();
        n.close();
      });
      window.setTimeout(() => n.close(), 10_000);
    } catch {
      /* ignore */
    }
  })();
};

const requestNotifyOnce = async () => {
  if (notifyAsked || !('Notification' in globalThis)) return;
  if (Notification.permission !== 'default') return;
  notifyAsked = true;
  try { await Notification.requestPermission(); } catch { /* ignore */ }
};

/** Fire sound + vibration (+ notification). Honors alert profile + finish prefs. */
const fireFinishAlert = () => {
  needAlertOnVisible = document.visibilityState !== 'visible';
  const alerts = p0.resolveFinishAlerts(prefs);
  alertFinish({
    notify: maybeNotify,
    withTone: alerts.withTone,
    withVibrate: alerts.withVibrate,
    withNotify: alerts.withNotify,
  });
};

const acquireWakeLock = async () => {
  if (!('wakeLock' in navigator)) return;
  try {
    wakeLock = await navigator.wakeLock.request('screen');
    wakeLock.addEventListener('release', () => { wakeLock = null; }, { once: true });
  } catch {
    wakeLock = null;
  }
};

const releaseWakeLock = async () => {
  if (!wakeLock) return;
  try { await wakeLock.release(); } catch { /* ignore */ }
  wakeLock = null;
};

const setSetupEnabled = (enabled) => {
  if (sceneTrigger) sceneTrigger.disabled = !enabled;
  if (!enabled) setSceneListOpen(false);
};

const syncSceneUi = () => {
  syncSceneSelect();
  syncBrandTitle();
};

const setTone = (tone) => {
  document.body.classList.toggle('warn', tone === 'warn');
  document.body.classList.toggle('danger', tone === 'danger');
  progress.classList.toggle('is-safe', tone === 'safe');
  progress.classList.toggle('is-warn', tone === 'warn');
  progress.classList.toggle('is-danger', tone === 'danger');
  if (noticeEl) noticeEl.dataset.tone = tone;
};

const render = () => {
  // Overtime keeps ticking in status / session stats; dial stays at 00:00 (no "+").
  const clock = inOvertime ? fmt(0) : fmt(remainMs);
  if (clock !== lastDialClock) {
    lastDialClock = clock;
    timeLabel.textContent = clock;
    timeText.innerHTML = digitalWatchSvg(clock);
  }
  timeText.classList.toggle('is-running', !!running);
  const ratio = inOvertime
    ? 0
    : (totalMs > 0 ? Math.min(1, Math.max(0, remainMs / totalMs)) : 0);
  progress.style.strokeDashoffset = String(CIRC * (1 - ratio));

  if (!titleBlinkId) {
    const suffix = tr('titleSuffix') || '';
    document.title = (running || remainMs < totalMs || inOvertime)
      ? (suffix ? `${clock} · ${suffix}` : clock)
      : tr('titleIdle');
  }

  if (inOvertime) {
    setTone('danger');
    statusEl.textContent = tr('statusOvertime', { n: fmtOvertime(overtimeMs) });
  } else if (finished) {
    setTone('danger');
    statusEl.textContent = statusDoneText();
  } else if (remainMs <= 60_000 && (running || remainMs < totalMs)) {
    setTone('warn');
    statusEl.textContent = tr('statusWarn');
  } else {
    setTone('safe');
    if (running) statusEl.textContent = tr('statusRunning');
    else if (remainMs < totalMs) statusEl.textContent = tr('statusPaused');
    else statusEl.textContent = tr('statusIdle');
  }

  syncStartLabel();
};

const clearTick = () => {
  if (!tickId) return;
  clearTimeout(tickId);
  tickId = 0;
};

const scheduleTick = () => {
  clearTick();
  if (inOvertime) {
    // Overtime label is second-resolution; avoid 200ms DOM thrash.
    tickId = window.setTimeout(tick, 1000);
    return;
  }
  if (!running) return;
  const delay = Math.max(16, remainMs % 1000 || 1000);
  tickId = window.setTimeout(tick, delay);
};

const fireWarnMinuteIfNeeded = () => {
  if (!prefs.getWarnMinute() || warnMinuteFired || totalMs <= 60_000) return;
  if (remainMs > 60_000) return;
  warnMinuteFired = true;
  const alerts = p0.resolveFinishAlerts(prefs);
  if (!alerts.withTone && !alerts.withVibrate) return;
  alertWarnMinute({
    withTone: alerts.withTone,
    withVibrate: alerts.withVibrate,
  });
};

const tick = () => {
  if (inOvertime) {
    overtimeMs = Math.max(0, Date.now() - overtimeAt);
    const ot = fmtOvertime(overtimeMs);
    if (ot !== lastOvertimeLabel) {
      lastOvertimeLabel = ot;
      render();
    }
    scheduleTick();
    return;
  }
  if (!running) return;
  remainMs = endAt - Date.now();
  if (remainMs <= 0) {
    remainMs = 0;
    finish();
    return;
  }
  fireWarnMinuteIfNeeded();
  render();
  scheduleTick();
};

const finish = () => {
  const finishEnd = endAt || Date.now();
  const ownsFinish = claimFinish(finishEnd);
  running = false;
  finished = true;
  clearTick();
  if (!ownsFinish) {
    renderDailyStats();
    inOvertime = true;
    overtimeAt = overtimeAt || Date.now();
    render();
    startBtn.disabled = false;
    resetBtn.disabled = false;
    setSetupEnabled(true);
    stopAudioKeepAlive();
    releaseWakeLock();
    startTitleBlink();
    scheduleTick();
    persistTimerSession();
    return;
  }
  const rec = recordCompletedSession(totalMs, activeScene || '');
  lastRecordedSessionId = rec.sessionId || '';
  renderDailyStats();
  inOvertime = true;
  overtimeAt = Date.now();
  overtimeMs = 0;
  render();
  startBtn.disabled = false;
  resetBtn.disabled = false;
  setSetupEnabled(true);
  // Sound/haptic first — releasing wake lock can briefly alter visibility on some devices.
  fireFinishAlert();
  stopAudioKeepAlive();
  releaseWakeLock();
  startTitleBlink();
  maybeShowRitual();
  scheduleTick();
  persistTimerSession();
  if (prefs.getStorageMode() === 'cloud') {
    void cloudSync.pushSessionsOnly().catch(() => {});
  }
};

const start = () => {
  if (running) {
    running = false;
    clearTick();
    stopAudioKeepAlive();
    clearAlerts();
    remainMs = Math.max(0, endAt - Date.now());
    endAt = 0;
    releaseWakeLock();
    setSetupEnabled(true);
    render();
    persistTimerSession();
    return;
  }

  stopTitleBlink();
  clearAlerts();
  needAlertOnVisible = false;
  dismissRitual();
  if (finished || inOvertime) {
    commitOvertimeToHistoryIfNeeded();
    clearOvertimeState();
    lastRecordedSessionId = '';
  }
  void requestNotifyOnce().then(() => refreshAlertWizard());
  void requestPersistentStorage();
  // Must unlock inside this click gesture (iOS / Android / HarmonyOS autoplay).
  void unlockAlertAudio();
  startAudioKeepAlive();

  if (remainMs <= 0 || finished) {
    remainMs = totalMs;
    finished = false;
    warnMinuteFired = false;
  }

  endAt = Date.now() + remainMs;
  running = true;
  finished = false;
  resetBtn.disabled = false;
  setSetupEnabled(false);
  render();
  scheduleTick();
  acquireWakeLock();
  const preferredAmbient = getPreferredAmbient();
  if (preferredAmbient && preferredAmbient !== 'off' && getAmbientMode() === 'off') {
    void setAmbientMode(preferredAmbient).then(() => syncAmbientUi());
  }
  persistTimerSession();
};

const reset = () => {
  commitOvertimeToHistoryIfNeeded();
  clearOvertimeState();
  lastRecordedSessionId = '';
  warnMinuteFired = false;
  dismissRitual();
  running = false;
  finished = false;
  endAt = 0;
  clearTick();
  clearAlerts();
  needAlertOnVisible = false;
  stopTitleBlink();
  releaseWakeLock();
  remainMs = totalMs;
  startBtn.disabled = false;
  resetBtn.disabled = true;
  setSetupEnabled(true);
  render();
  clearTimerSession();
  persistTimerSession();
};

const setPreset = (min, sceneId = null) => {
  if (!Number.isFinite(min) || min <= 0 || running) return;
  totalMs = min * 60 * 1000;
  activeScene = sceneId;
  syncSceneUi();
  reset();
  // Idle preset after reset: keep a lightweight session so scene survives same-tab return.
  persistTimerSession();
};

const setAmbientPanelOpen = (open) => {
  if (!ambientBtn || !ambientPanel) return;
  ambientPanel.hidden = !open;
  ambientBtn.setAttribute('aria-expanded', open ? 'true' : 'false');
};

const syncAmbientUi = () => {
  if (!ambientBtn || !ambientPanel) return;
  const playing = getAmbientMode();
  const preferred = getPreferredAmbient();
  const shown = playing !== 'off' ? playing : preferred;
  const on = playing !== 'off';
  ambientBtn.classList.toggle('is-on', on);
  ambientBtn.classList.toggle('is-armed', !on && preferred !== 'off');
  ambientBtn.classList.toggle('is-muted', !on);
  for (const btn of ambientPanel.querySelectorAll('button[data-ambient]')) {
    btn.classList.toggle('active', btn.dataset.ambient === shown);
  }
};

window.addEventListener('beforeinstallprompt', (event) => {
  captureInstallPrompt(event);
  refreshInstallHint();
});

void (async () => {
  await ensureLocale(locale);
  prefs.setLocale(locale);
  applyStaticI18n();
  const privacyOk = await ensurePrivacyAccepted();
  if (!privacyOk) return;

  // URL ?scene= / ?sec= / ?start= win over a previous same-tab session.
  refreshPersistHint();
  refreshInstallHint();
  void requestPersistentStorage();
  const urlBoot = bootSec > 0 || !!bootSceneId || bootStart;
  const restored = !urlBoot && restoreTimerSession();
  if (restored) {
    syncSceneUi();
    resetBtn.disabled = !(running || finished || remainMs < totalMs || inOvertime || restoreShouldFinish);
    setSetupEnabled(!running);
    if (restoreShouldFinish) {
      remainMs = 0;
      finish();
    } else if (running) {
      scheduleTick();
      acquireWakeLock();
      startAudioKeepAlive();
      persistTimerSession();
    } else if (finished || inOvertime) {
      startTitleBlink();
      if (inOvertime) scheduleTick();
    }
  } else {
    applyBootPreset();
  }
  syncAmbientUi();
  renderDailyStats();
  render();
  refreshLeaveBanner();
  subscribeTimerState((snapshot) => {
    applyRemoteTimer(snapshot);
  });
  void requestNudgeSync();
  if (bootStart && !running && !finished && !inOvertime) {
    start();
  }
  stripBootQueryParams();
  if (prefs.getStorageMode() === 'cloud') {
    void cloudSync.syncNow({
      onLocale: (code) => {
        if (code && code !== locale) void setLocale(code);
      },
    }).then(() => {
      renderDailyStats();
      if (!recordsSheet?.hidden) renderRecordsPanel();
    }).catch(() => {});
    maybeRequireRecoveryAck();
  }
})();

/* pointerdown：尽早占用用户手势，提升 iOS / 部分 WebView 音频解锁成功率 */
startBtn.addEventListener('pointerdown', () => {
  void unlockAlertAudio();
});
startBtn.addEventListener('click', start);
resetBtn.addEventListener('click', reset);

sceneTrigger?.addEventListener('click', (event) => {
  event.stopPropagation();
  if (sceneTrigger.disabled) return;
  const open = scenePopover?.hidden !== false;
  setAmbientPanelOpen(false);
  setSceneListOpen(open);
});

sceneFilterChips?.addEventListener('click', (event) => {
  const btn = event.target.closest('button[data-filter]');
  if (!(btn instanceof HTMLButtonElement)) return;
  const next = btn.dataset.filter || SCENE_FILTER_ALL;
  if (next === sceneFilterChip) return;
  persistSceneFilterChip(next);
  syncSceneFilterChrome();
  renderSceneListBody();
});

sceneSearch?.addEventListener('input', () => {
  sceneFilterQuery = sceneSearch.value || '';
  renderSceneListBody();
});

sceneSearch?.addEventListener('keydown', (event) => {
  if (event.key === 'Enter') event.preventDefault();
});

sceneList?.addEventListener('click', (event) => {
  const btn = event.target.closest('button[data-scene]');
  if (!(btn instanceof HTMLButtonElement) || btn.disabled) return;
  const id = btn.dataset.scene || '';
  const builtIn = findBuiltInScene(id);
  if (builtIn) {
    setPreset(builtIn.min, builtIn.id);
    setSceneListOpen(false);
    return;
  }
  const custom = getCustomScene(id);
  if (!custom) return;
  setPreset(custom.min, custom.id);
  setSceneListOpen(false);
});

recordsBtn?.addEventListener('click', (event) => {
  event.stopPropagation();
  setRecordsOpen(!!recordsSheet?.hidden);
});

recordsClose?.addEventListener('click', () => setRecordsOpen(false));

analysisBtn?.addEventListener('click', (event) => {
  event.stopPropagation();
  setAnalysisOpen(!!analysisSheet?.hidden);
});

analysisClose?.addEventListener('click', () => setAnalysisOpen(false));

settingsLocaleSelect?.addEventListener('change', () => {
  void setLocale(settingsLocaleSelect.value);
});

customScenesBtn?.addEventListener('click', (event) => {
  event.stopPropagation();
  setCustomScenesOpen(!!customScenesSheet?.hidden);
});

customScenesClose?.addEventListener('click', () => setCustomScenesOpen(false));

historyFilter?.addEventListener('change', () => {
  historyFilterSceneId = historyFilter.value || '';
  renderRecordsPanel();
});

historyClearBtn?.addEventListener('click', () => {
  void (async () => {
    if (!(await showConfirm(tr('historyClearConfirm')))) return;
    clearHistory();
    renderRecordsPanel();
    renderDailyStats();
    if (prefs.getStorageMode() === 'cloud') {
      void cloudSync.clearRemoteSessions().catch(() => {});
    }
  })();
});

historyList?.addEventListener('click', (event) => {
  const btn = event.target.closest('button[data-history-delete]');
  if (!(btn instanceof HTMLButtonElement)) return;
  const id = btn.dataset.historyDelete || '';
  void (async () => {
    if (!(await showConfirm(tr('historyDeleteConfirm')))) return;
    deleteSession(id);
    renderRecordsPanel();
    renderDailyStats();
    if (prefs.getStorageMode() === 'cloud' && id) {
      void cloudSync.deleteRemoteSession(id).catch(() => {});
    }
  })();
});

shareBtn?.addEventListener('click', () => {
  void (async () => {
    const summary = shareSummaryValues();
    const title = tr('weeklyShareCard');
    const text = tr('shareText', {
      count: String(summary.count),
      mins: String(summary.minutes),
      streak: String(summary.streak),
    });
    const result = await shareSummary({ title, text, brand: '5min.chat' });
    if (result === 'copied') showShareToast(tr('shareCopied'));
    else if (result === 'failed') showShareToast(tr('shareFailed'));
  })();
});

exportBtn?.addEventListener('click', () => {
  try {
    const csv = exportHistoryCsv(sceneLabelForExport, tr('exportCsvHeader'));
    downloadCsv(csv);
    showShareToast(tr('exportDone'));
  } catch {
    showShareToast(tr('exportFailed'));
  }
});

settingsBtn?.addEventListener('click', (event) => {
  event.stopPropagation();
  setSettingsOpen(!!settingsSheet?.hidden);
});
settingsClose?.addEventListener('click', () => setSettingsOpen(false));

alertProfileSelect?.addEventListener('change', () => {
  p0.setAlertProfile(alertProfileSelect.value);
  schedulePrefsPush();
});

standRitualSelect?.addEventListener('change', () => {
  p0.setStandRitual(standRitualSelect.value);
  schedulePrefsPush();
});

overtimeInsightToggle?.addEventListener('change', () => {
  if (!(overtimeInsightToggle instanceof HTMLInputElement)) return;
  p0.setShowOvertimeInsight(overtimeInsightToggle.checked);
  schedulePrefsPush();
  if (!recordsSheet?.hidden) renderOvertimeInsight();
});

nudgeEnabledToggle?.addEventListener('change', () => {
  if (!(nudgeEnabledToggle instanceof HTMLInputElement)) return;
  retention.setNudgeEnabled(nudgeEnabledToggle.checked);
  schedulePrefsPush();
  renderNudgeBanner();
  if (nudgeEnabledToggle.checked) {
    void requestNotifyOnce().then(() => requestNudgeSync());
  }
});

nudgeHourSelect?.addEventListener('change', () => {
  retention.setNudgeHour(nudgeHourSelect.value);
  schedulePrefsPush();
  renderNudgeBanner();
});

nudgeDaysSelect?.addEventListener('change', () => {
  retention.setNudgeDays(nudgeDaysSelect.value);
  schedulePrefsPush();
  renderNudgeBanner();
});

focusQuietEnabledToggle?.addEventListener('change', () => {
  if (!(focusQuietEnabledToggle instanceof HTMLInputElement)) return;
  if (
    focusQuietEnabledToggle.checked &&
    retention.getFocusQuietStart() === retention.getFocusQuietEnd()
  ) {
    retention.setFocusQuietWindow(22, 7);
    if (focusQuietStartSelect) focusQuietStartSelect.value = '22';
    if (focusQuietEndSelect) focusQuietEndSelect.value = '7';
  }
  retention.setFocusQuietEnabled(focusQuietEnabledToggle.checked);
  schedulePrefsPush();
  renderNudgeBanner();
});

focusQuietStartSelect?.addEventListener('change', () => {
  const next = Number(focusQuietStartSelect.value);
  const applied = retention.setFocusQuietStart(next);
  if (applied !== next) {
    focusQuietStartSelect.value = String(applied);
    showAppToast(tr('focusQuietSame'));
    return;
  }
  schedulePrefsPush();
  renderNudgeBanner();
});

focusQuietEndSelect?.addEventListener('change', () => {
  const next = Number(focusQuietEndSelect.value);
  const applied = retention.setFocusQuietEnd(next);
  if (applied !== next) {
    focusQuietEndSelect.value = String(applied);
    showAppToast(tr('focusQuietSame'));
    return;
  }
  schedulePrefsPush();
  renderNudgeBanner();
});

profileAddBtn?.addEventListener('click', async () => {
  const name = await showPrompt(tr('profileAdd'), tr('profileDefault'));
  if (name == null) return;
  const created = prefs.addProfile(name);
  if (!created) return;
  renderProfileList();
  schedulePrefsPush();
  applyStaticI18n();
});

profileList?.addEventListener('click', (ev) => {
  const btn = ev.target instanceof Element ? ev.target.closest('[data-profile-switch]') : null;
  if (!(btn instanceof HTMLElement)) return;
  const id = btn.dataset.profileSwitch;
  if (!id || !prefs.switchProfile(id)) return;
  renderProfileList();
  schedulePrefsPush();
  applyStaticI18n();
  renderCustomScenesPanel();
  renderNudgeBanner();
});

scenePackList?.addEventListener('click', (ev) => {
  const btn = ev.target instanceof Element ? ev.target.closest('[data-scene-pack]') : null;
  if (!(btn instanceof HTMLElement)) return;
  const packId = btn.dataset.scenePack;
  if (!packId) return;
  const result = applyScenePack(packId, tr);
  renderCustomScenesPanel();
  if (result.added > 0) {
    showAppToast(tr('scenePackApplied'));
    schedulePrefsPush();
  }
});

nudgeBannerDismiss?.addEventListener('click', () => {
  try {
    localStorage.setItem(NUDGE_DISMISS_KEY, dayKeyNow());
  } catch {
    /* ignore */
  }
  if (nudgeBanner) nudgeBanner.hidden = true;
});

nudgeBannerAction?.addEventListener('click', () => {
  if (nudgeBanner) nudgeBanner.hidden = true;
  startBtn?.click();
});

milestoneBannerDismiss?.addEventListener('click', () => {
  if (milestoneBanner) milestoneBanner.hidden = true;
});

warnMinuteToggle?.addEventListener('change', () => {
  if (!(warnMinuteToggle instanceof HTMLInputElement)) return;
  prefs.setWarnMinute(warnMinuteToggle.checked);
  schedulePrefsPush();
});

persistHintDismiss?.addEventListener('click', () => {
  dismissPersistHint();
  if (persistHint) persistHint.hidden = true;
});

installHintDismiss?.addEventListener('click', () => {
  dismissInstallHint();
  if (installHint) installHint.hidden = true;
});

installHintAction?.addEventListener('click', () => {
  void (async () => {
    const outcome = await promptInstall();
    refreshInstallHint();
    if (outcome === 'unavailable') {
      // Fall back to iOS-style coaching copy when Chromium prompt is gone.
      dismissInstallHint();
      if (installHint) installHint.hidden = true;
      refreshPersistHint();
    }
  })();
});

alertWizardDismiss?.addEventListener('click', () => {
  dismissAlertWizard();
  if (alertWizard) alertWizard.hidden = true;
});

localBackupExportBtn?.addEventListener('click', () => {
  try {
    const json = backupToJson();
    const blob = new Blob([json], { type: 'application/json;charset=utf-8' });
    const url = URL.createObjectURL(blob);
    const a = document.createElement('a');
    const day = new Date().toISOString().slice(0, 10);
    a.href = url;
    a.download = `5min-backup-${day}.json`;
    a.click();
    window.setTimeout(() => URL.revokeObjectURL(url), 2_000);
    setLocalBackupStatus(tr('localBackupExportOk'));
  } catch {
    setLocalBackupStatus(tr('localBackupFail'));
  }
});

localBackupImportBtn?.addEventListener('click', () => {
  localBackupFile?.click();
});

localBackupFile?.addEventListener('change', () => {
  const file = localBackupFile instanceof HTMLInputElement
    ? localBackupFile.files?.[0]
    : null;
  if (!file) return;
  void (async () => {
    try {
      if (file.size > MAX_BACKUP_BYTES) {
        setLocalBackupStatus(tr('localBackupInvalid'));
        return;
      }
      const text = await file.text();
      const parsed = parseBackup(text);
      if (!parsed) {
        setLocalBackupStatus(tr('localBackupInvalid'));
        return;
      }
      if (!(await showConfirm(tr('localBackupConfirm')))) return;
      const ok = applyBackup(parsed, {
        onLocale: (code) => {
          if (code && code !== locale) void setLocale(code);
        },
      });
      if (!ok) {
        setLocalBackupStatus(tr('localBackupInvalid'));
        return;
      }
      syncSettingsI18n();
      syncSceneUi();
      renderDailyStats();
      if (!recordsSheet?.hidden) renderRecordsPanel();
      setLocalBackupStatus(tr('localBackupImportOk'));
    } catch {
      setLocalBackupStatus(tr('localBackupFail'));
    } finally {
      if (localBackupFile instanceof HTMLInputElement) localBackupFile.value = '';
    }
  })();
});

storageModeSelect?.addEventListener('change', () => {
  void (async () => {
    const next = storageModeSelect.value === 'cloud' ? 'cloud' : 'local';
    if (next === prefs.getStorageMode()) return;
    if (next === 'cloud') {
      if (!(await showConfirm(tr('storageCloudConfirm')))) {
        storageModeSelect.value = 'local';
        return;
      }
      setStorageStatus(tr('storageSyncing'));
      try {
        await cloudSync.enableCloud({
          onLocale: (code) => {
            if (code && code !== locale) void setLocale(code);
          },
        });
        setStorageStatus(tr('storageSyncOk'));
        syncStorageBackupUi();
        cloudSync.ensureDeviceCredentials();
        const code = prefs.formatRecoveryCode();
        if (storageBackupCode && code) {
          storageBackupCode.textContent = code;
          setDrawerOpen(storageBackupShowBtn, storageBackupBody, true);
        }
        showRecoveryAck();
        renderDailyStats();
      } catch (err) {
        storageModeSelect.value = 'local';
        const msg = err && err.message ? String(err.message) : '';
        setStorageStatus(msg && msg !== 'network' ? msg : tr('storageSyncFail'));
        syncStorageBackupUi();
      }
      return;
    }
    cloudSync.disableCloud();
    setStorageStatus('', false);
    syncStorageBackupUi();
  })();
});

storageBackupShowBtn?.addEventListener('click', () => {
  if (prefs.getStorageMode() !== 'cloud') {
    setStorageStatus(tr('storageModeHint'));
    return;
  }
  const open = storageBackupShowBtn.getAttribute('aria-expanded') === 'true';
  if (open) {
    setDrawerOpen(storageBackupShowBtn, storageBackupBody, false);
    setBackupStatus('', false);
    return;
  }
  cloudSync.ensureDeviceCredentials();
  const code = prefs.formatRecoveryCode();
  if (!code || !storageBackupCode) {
    setStorageStatus(tr('storageRestoreFail'));
    return;
  }
  storageBackupCode.textContent = code;
  setBackupStatus('', false);
  setDrawerOpen(storageBackupShowBtn, storageBackupBody, true);
});

storageBackupCopyBtn?.addEventListener('click', () => {
  void (async () => {
    const code = prefs.formatRecoveryCode();
    if (!code) return;
    try {
      await navigator.clipboard.writeText(code);
      setBackupStatus(tr('storageBackupCopied'));
    } catch {
      setBackupStatus(tr('exportFailed'));
    }
  })();
});

storageBackupDownloadBtn?.addEventListener('click', () => {
  const code = prefs.formatRecoveryCode();
  if (!code) return;
  try {
    downloadRecoveryCode(code);
    setBackupStatus(tr('storageBackupSaved'));
  } catch {
    setBackupStatus(tr('exportFailed'));
  }
});

leaveBannerDismiss?.addEventListener('click', () => {
  try {
    sessionStorage.setItem(LEAVE_HINT_KEY, '1');
  } catch {
    /* ignore */
  }
  refreshLeaveBanner();
});

recoveryCheck?.addEventListener('change', () => {
  if (!(recoveryCheck instanceof HTMLInputElement) || !recoveryConfirm) return;
  recoveryConfirm.disabled = !recoveryCheck.checked;
});

recoveryCopyBtn?.addEventListener('click', () => {
  void (async () => {
    const code = prefs.formatRecoveryCode();
    if (!code) return;
    try {
      await navigator.clipboard.writeText(code);
      setRecoveryStatus(tr('storageBackupCopied'));
    } catch {
      setRecoveryStatus(tr('exportFailed'));
    }
  })();
});

recoveryDownloadBtn?.addEventListener('click', () => {
  const code = prefs.formatRecoveryCode();
  if (!code) return;
  try {
    downloadRecoveryCode(code);
    setRecoveryStatus(tr('storageBackupSaved'));
  } catch {
    setRecoveryStatus(tr('exportFailed'));
  }
});

recoveryConfirm?.addEventListener('click', () => {
  if (!(recoveryCheck instanceof HTMLInputElement) || !recoveryCheck.checked) return;
  markRecoveryAcked();
  if (recoveryGate) recoveryGate.hidden = true;
  document.body.classList.toggle('sheet-open', anySheetOpen());
  syncStorageBackupUi();
});

storageRestoreToggle?.addEventListener('click', () => {
  const open = storageRestoreToggle.getAttribute('aria-expanded') === 'true';
  setDrawerOpen(storageRestoreToggle, storageRestoreBody, !open);
});

storageRestoreBtn?.addEventListener('click', () => {
  void (async () => {
    const raw = storageRestoreInput?.value || '';
    if (!prefs.parseRecoveryCode(raw)) {
      setStorageStatus(tr('storageRestoreInvalid'));
      return;
    }
    setStorageStatus(tr('storageSyncing'));
    try {
      await cloudSync.restoreWithCode(raw, {
        onLocale: (code) => {
          if (code && code !== locale) void setLocale(code);
        },
      });
      if (storageModeSelect) storageModeSelect.value = 'cloud';
      setStorageStatus(tr('storageRestoreOk'));
      if (storageRestoreInput) storageRestoreInput.value = '';
      setDrawerOpen(storageRestoreToggle, storageRestoreBody, false);
      syncStorageBackupUi();
      renderDailyStats();
      if (!recordsSheet?.hidden) renderRecordsPanel();
    } catch (e) {
      if (e && e.code === 'invalid') setStorageStatus(tr('storageRestoreInvalid'));
      else setStorageStatus(tr('storageRestoreFail'));
      if (storageModeSelect) storageModeSelect.value = prefs.getStorageMode();
      syncStorageBackupUi();
    }
  })();
});

ritualMask?.addEventListener('click', (event) => {
  const stepBtn = event.target.closest('[data-ritual-step]');
  if (stepBtn instanceof HTMLElement) {
    const idx = Number(stepBtn.dataset.ritualStep);
    if (idx >= 0 && idx <= 2) {
      ritualChecks[idx] = !ritualChecks[idx];
      stepBtn.classList.toggle('is-on', ritualChecks[idx]);
    }
    return;
  }
});

ritualSkip?.addEventListener('click', () => dismissRitual());
ritualDone?.addEventListener('click', () => dismissRitual());

confirmCancel?.addEventListener('click', () => closeConfirm(false));
confirmOk?.addEventListener('click', () => closeConfirm(true));
promptCancel?.addEventListener('click', () => closePrompt(false));
promptOk?.addEventListener('click', () => closePrompt(true));
promptInput?.addEventListener('keydown', (event) => {
  if (event.key === 'Enter') {
    event.preventDefault();
    closePrompt(true);
  }
});

customSceneList?.addEventListener('click', (event) => {
  const useBtn = event.target.closest('button[data-custom-use]');
  if (useBtn instanceof HTMLButtonElement) {
    const scene = getCustomScene(useBtn.dataset.customUse || '');
    if (!scene || running) return;
    setPreset(scene.min, scene.id);
    setCustomScenesOpen(false);
    return;
  }
  const editBtn = event.target.closest('button[data-custom-edit]');
  if (editBtn instanceof HTMLButtonElement) {
    const scene = getCustomScene(editBtn.dataset.customEdit || '');
    if (!scene) return;
    if (customSceneEditId) customSceneEditId.value = scene.id;
    if (customSceneName) customSceneName.value = scene.name;
    if (customSceneMin) customSceneMin.value = String(scene.min);
    if (customSceneCancelBtn) customSceneCancelBtn.hidden = false;
    if (customSceneSaveBtn) {
      customSceneSaveBtn.textContent = tr('customSceneEdit');
      customSceneSaveBtn.disabled = false;
    }
    customSceneName?.focus();
    return;
  }
  const delBtn = event.target.closest('button[data-custom-delete]');
  if (!(delBtn instanceof HTMLButtonElement)) return;
  const id = delBtn.dataset.customDelete || '';
  void (async () => {
    if (!(await showConfirm(tr('customSceneDeleteConfirm')))) return;
    deleteCustomScene(id);
    if (activeScene === id) {
      activeScene = null;
      persistTimerSession();
      syncSceneUi();
    }
    if (customSceneEditId?.value === id) resetCustomSceneForm();
    renderCustomScenesPanel();
    syncSceneSelect();
  })();
});

customSceneForm?.addEventListener('submit', (event) => {
  event.preventDefault();
  const name = sanitizeName(customSceneName?.value || '');
  const min = clampMinutes(customSceneMin?.value || 5);
  if (!name) {
    customSceneName?.focus();
    return;
  }
  const editId = customSceneEditId?.value || '';
  if (editId) {
    updateCustomScene(editId, name, min);
  } else {
    if (listCustomScenes().length >= CUSTOM_MAX_COUNT) return;
    addCustomScene(name, min);
  }
  resetCustomSceneForm();
  renderCustomScenesPanel();
  syncSceneSelect();
});

customSceneCancelBtn?.addEventListener('click', () => {
  resetCustomSceneForm();
});

customSceneName?.addEventListener('input', () => {
  if (!(customSceneName instanceof HTMLInputElement)) return;
  const cleaned = sanitizeName(customSceneName.value);
  if (cleaned !== customSceneName.value && customSceneName.value.length > CUSTOM_MAX_NAME) {
    customSceneName.value = cleaned;
  }
});

ambientBtn?.addEventListener('click', (event) => {
  event.stopPropagation();
  const open = ambientPanel?.hidden !== false;
  setSceneListOpen(false);
  setAmbientPanelOpen(open);
});

ambientPanel?.addEventListener('click', (event) => {
  const btn = event.target.closest('button[data-ambient]');
  if (!(btn instanceof HTMLButtonElement)) return;
  const next = btn.dataset.ambient;
  void (async () => {
    if (next === 'off') stopAmbient();
    else await setAmbientMode(/** @type {'rain'|'waves'|'clock'} */ (next));
    syncAmbientUi();
    setAmbientPanelOpen(false);
  })();
});

document.addEventListener('pointerdown', (event) => {
  const target = event.target;
  if (!(target instanceof Node)) return;
  if (ambientWrap && ambientPanel && !ambientPanel.hidden && !ambientWrap.contains(target)) {
    setAmbientPanelOpen(false);
  }
  if (sceneSelect && scenePopover && !scenePopover.hidden && !sceneSelect.contains(target)) {
    setSceneListOpen(false);
  }
});

/* 结束后轻触表盘可再次触发振动与提示音（用户手势；iOS 无 Vibration API 时依赖声音） */
stageSection.addEventListener('pointerup', () => {
  if (!finished && !inOvertime) return;
  needAlertOnVisible = false;
  const alerts = p0.resolveFinishAlerts(prefs);
  if (!alerts.withTone && !alerts.withVibrate) return;
  void realertFromGesture();
});

document.addEventListener('keydown', (event) => {
  if (event.key === 'Escape') {
    if (promptMask && !promptMask.hidden) {
      closePrompt(false);
      return;
    }
    if (confirmMask && !confirmMask.hidden) {
      closeConfirm(false);
      return;
    }
    setSceneListOpen(false);
    setAmbientPanelOpen(false);
    setRecordsOpen(false);
    setAnalysisOpen(false);
    setCustomScenesOpen(false);
    setSettingsOpen(false);
    dismissRitual();
    return;
  }
  if (event.code !== 'Space' && event.key !== ' ') return;
  const tag = event.target instanceof Element ? event.target.tagName : '';
  if (['INPUT', 'TEXTAREA', 'BUTTON', 'SELECT'].includes(tag)) return;
  if (event.target instanceof HTMLElement && event.target.isContentEditable) return;
  event.preventDefault();
  start();
});

document.addEventListener('visibilitychange', () => {
  if (document.visibilityState !== 'visible') {
    persistTimerSession();
    suspendAmbient();
    return;
  }
  void resumeAmbient();
  if (running) {
    remainMs = endAt - Date.now();
    if (remainMs <= 0) {
      remainMs = 0;
      finish();
    } else {
      render();
      scheduleTick();
      acquireWakeLock();
      // Re-arm audio while still timing (lock screen often suspends AudioContext).
      void unlockAlertAudio();
      startAudioKeepAlive();
      persistTimerSession();
    }
    return;
  }
  if (inOvertime) {
    overtimeMs = Math.max(0, Date.now() - overtimeAt);
    render();
    scheduleTick();
  }
  if (!finished) return;
  if (needAlertOnVisible) {
    needAlertOnVisible = false;
    const alerts = p0.resolveFinishAlerts(prefs);
    if (alerts.withTone || alerts.withVibrate) alertOnVisible();
  }
  startTitleBlink();
});

window.addEventListener('pagehide', () => {
  persistTimerSession();
});

window.addEventListener('pageshow', (event) => {
  if (!event.persisted) return;
  if (running) {
    remainMs = endAt - Date.now();
    if (remainMs <= 0) {
      remainMs = 0;
      finish();
      return;
    }
    scheduleTick();
    acquireWakeLock();
    startAudioKeepAlive();
  } else if (inOvertime) {
    overtimeMs = Math.max(0, Date.now() - overtimeAt);
    render();
    scheduleTick();
  }
});

window.addEventListener('beforeunload', (event) => {
  persistTimerSession();
  // Warn when leaving mid-session (running or paused progress), same-tab footer nav included.
  if (!running && !(remainMs < totalMs && remainMs > 0 && !finished)) return;
  event.preventDefault();
  event.returnValue = '';
});

render();
