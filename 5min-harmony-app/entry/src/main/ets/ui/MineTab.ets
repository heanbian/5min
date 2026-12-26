import { common } from '@kit.AbilityKit';
import { promptAction } from '@kit.ArkUI';
import { pasteboard, BusinessError } from '@kit.BasicServicesKit';
import { picker, fileIo } from '@kit.CoreFileKit';
import { SharedCatalog } from '../common/SharedCatalog';
import { PrefsStore, CustomScene, STORAGE_MODE_CLOUD, STORAGE_MODE_LOCAL } from '../common/PrefsStore';
import { HistoryStore } from '../common/HistoryStore';
import { CloudSync } from '../common/CloudSync';
import {
  RITUAL_OFF,
  RITUAL_BASIC,
  PROFILE_NORMAL,
  PROFILE_QUIET,
  PROFILE_SILENT
} from '../common/P0Features';
import {
  NUDGE_DAYS_EVERYDAY,
  NUDGE_DAYS_WEEKDAYS,
  NUDGE_DAYS_WEEKENDS,
  clampNudgeHour,
  effectiveNudgeHour
} from '../common/RetentionFeatures';
import {
  backupToJson,
  parseBackup,
  applyBackup,
  defaultBackupFileName,
  MAX_BACKUP_BYTES
} from '../common/LocalBackup';
import { SCENE_PACKS, applyScenePack, ScenePack } from '../common/ScenePacks';
import { resolveLocale } from '../common/I18n';
import { APP_LOCALES, normalizeAppLocale } from '../common/AppLocales';
import { openExternalUrl } from '../common/OpenUrl';
import { AppUpdate } from '../common/AppUpdate';
import { FiveMinDimens, FiveMinFont, FiveMinType } from '../common/FiveMinDimens';
import { HarmonySheetHandle, HarmonySheetRadius } from '../common/HarmonyChrome';
import { FiveMinFooter, FiveMinNavRow, FiveMinPickRow, FiveMinSectionTitle, FiveMinSheetClose, FiveMinToggleRow } from './FiveMinUi';
import { TimerLiveView } from '../common/TimerLiveView';
import { AmbientPlayer } from '../alert/AmbientPlayer';
import {
  ensureNotificationPermission,
  openNotificationSettings,
  scheduleHabitNudge,
  cancelHabitNudge
} from '../notify/FinishNotifier';
import { i18n } from '@kit.LocalizationKit';
import { router } from '@kit.ArkUI';
import { util } from '@kit.ArkTS';

const NUDGE_DAY_IDS: string[] = [NUDGE_DAYS_EVERYDAY, NUDGE_DAYS_WEEKDAYS, NUDGE_DAYS_WEEKENDS];
const NUDGE_HOUR_IDS: number[] = [
  6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22
];
const QUIET_HOUR_IDS: number[] = [
  0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23
];

const PRIVACY_URL = 'https://5min.chat/privacy.html';
const TERMS_URL = 'https://5min.chat/terms.html';
const ABOUT_URL = 'https://5min.chat/about.html';
const DONATE_URL = 'https://5min.chat/donate.html';
const QUICK_MINS: number[] = [3, 5, 10, 15, 25];
const SOUND_IDS: string[] = ['off', 'rain', 'waves', 'clock'];
const STORAGE_IDS: string[] = [STORAGE_MODE_LOCAL, STORAGE_MODE_CLOUD];
const RITUAL_IDS: string[] = [RITUAL_OFF, RITUAL_BASIC];
const ALERT_PROFILE_IDS: string[] = [PROFILE_NORMAL, PROFILE_QUIET, PROFILE_SILENT];

@Component
export struct MineTab {
  @StorageLink('appLocale') locale: string = 'zh-CN';
  @StorageLink('appAmbient') ambient: string = 'off';
  @StorageLink('appTabIndex') @Watch('onAppTab') appTab: number = 1;
  @State ready: boolean = false;
  @State localeCodes: string[] = [];
  @State customMin: number = 5;
  @State customScenes: CustomScene[] = [];
  @State scenesSummary: string = '';
  /** '' | lang | sound | customScenes | sceneEditor | feedback | storage | ritual | alertProfile | habitNudgeHour | habitNudgeDays | quietStart | quietEnd | update */
  @State dialog: string = '';
  /** Empty string = add; otherwise edit id */
  @State editorId: string = '';
  @State editorName: string = '';
  @State editorMinutes: string = '5';
  /** Force full Mine UI refresh after locale/ambient change. */
  @State uiTick: number = 0;
  @State localeName: string = '';
  @State ambientName: string = '';
  @State finishTone: boolean = true;
  @State finishVibrate: boolean = true;
  @State finishNotify: boolean = true;
  @State showOvertimeInsight: boolean = true;
  @State standRitual: string = RITUAL_BASIC;
  @State standRitualName: string = '';
  @State alertProfile: string = PROFILE_NORMAL;
  @State alertProfileName: string = '';
  @State habitNudgeEnabled: boolean = false;
  @State habitNudgeHour: number = 9;
  @State habitNudgeDays: string = NUDGE_DAYS_EVERYDAY;
  @State habitNudgeHourLabel: string = '';
  @State habitNudgeDaysLabel: string = '';
  @State focusQuietEnabled: boolean = false;
  @State focusQuietStart: number = 22;
  @State focusQuietEnd: number = 7;
  @State focusQuietStartLabel: string = '22:00';
  @State focusQuietEndLabel: string = '07:00';
  @State storageMode: string = STORAGE_MODE_LOCAL;
  @State storageModeName: string = '';
  @State storageSyncStatus: string = '';
  @State backupRevealed: boolean = false;
  @State restoreRevealed: boolean = false;
  @State backupCode: string = '';
  @State restoreCode: string = '';
  @State promptRecoveryOnce: boolean = false;
  @State localBackupStatus: string = '';
  @State appVersion: string = '—';
  @State checkingUpdate: boolean = false;
  @State pendingUpdateName: string = '';
  @State pendingUpdateUrl: string = '';
  /** Show freeze / reminderAgent reliability coaching (Android batteryOpt parity). */
  @State showFreezeCoach: boolean = true;
  @State showSceneNames: boolean = false;
  @State liveViewOn: boolean = false;

  private catalog: SharedCatalog = new SharedCatalog();
  private prefs: PrefsStore = new PrefsStore();
  private history: HistoryStore = new HistoryStore();
  private cloud: CloudSync | null = null;
  private context: common.UIAbilityContext | null = null;

  aboutToAppear(): void {
    // ArkTS forbids `instanceof` on namespace types; cast host Context instead.
    const host = this.getUIContext().getHostContext();
    this.context = host ? host as common.UIAbilityContext : null;
    this.bootstrap();
    this.setDialog('');
  }

  async bootstrap(): Promise<void> {
    if (!this.context) {
      return;
    }
    await this.prefs.init(this.context);
    await this.history.init(this.context);
    this.cloud = new CloudSync(this.prefs, this.history);
    this.catalog = await SharedCatalog.load(this.context);
    this.localeCodes = APP_LOCALES.slice();
    const saved = await this.prefs.getLocale();
    const systemTags: string[] = [];
    try {
      systemTags.push(i18n.System.getSystemLanguage());
    } catch (_) {
    }
    const resolved = normalizeAppLocale(
      this.locale ? this.locale : resolveLocale(this.catalog, saved, systemTags),
      'zh-CN'
    );
    this.locale = resolved;
    if (saved !== resolved) {
      await this.prefs.setLocale(resolved);
    }
    AppStorage.setOrCreate('appLocale', resolved);
    const amb = await this.prefs.getAmbient();
    this.ambient = amb;
    AppStorage.setOrCreate('appAmbient', amb);
    this.finishTone = await this.prefs.getFinishTone();
    this.finishVibrate = await this.prefs.getFinishVibrate();
    this.finishNotify = await this.prefs.getFinishNotify();
    this.showOvertimeInsight = await this.prefs.getShowOvertimeInsight();
    AppStorage.setOrCreate('appFinishTone', this.finishTone);
    AppStorage.setOrCreate('appFinishVibrate', this.finishVibrate);
    AppStorage.setOrCreate('appFinishNotify', this.finishNotify);
    this.standRitual = await this.prefs.getStandRitual();
    this.alertProfile = await this.prefs.getAlertProfile();
    this.habitNudgeEnabled = await this.prefs.getNudgeEnabled();
    this.habitNudgeHour = await this.prefs.getNudgeHour();
    this.habitNudgeDays = await this.prefs.getNudgeDays();
    this.focusQuietEnabled = await this.prefs.getFocusQuietEnabled();
    this.focusQuietStart = await this.prefs.getFocusQuietStart();
    this.focusQuietEnd = await this.prefs.getFocusQuietEnd();
    this.showFreezeCoach = !(await this.prefs.getBatteryOptDismissed());
    this.showSceneNames = await this.prefs.getShowSceneOnSurfaces();
    AppStorage.setOrCreate('appShowSceneNames', this.showSceneNames);
    this.liveViewOn = await TimerLiveView.isEnabled();
    this.storageMode = await this.prefs.getStorageMode();
    this.customMin = await this.prefs.getCustomMin(this.catalog.defaultMin);
    await this.migrateLegacyCustomMinIfNeeded();
    await this.reloadCustomScenes();
    this.appVersion = AppUpdate.localVersionName();
    this.refreshLabels();
    this.ready = true;
  }

  /** Same one-shot migration as Index; safe if already migrated. */
  private async migrateLegacyCustomMinIfNeeded(): Promise<void> {
    if (await this.prefs.isCustomScenesMigrated()) {
      return;
    }
    try {
      const existing = await this.prefs.getCustomScenes();
      if (existing.length > 0) {
        return;
      }
      const legacy = await this.prefs.getCustomMin(this.catalog.defaultMin);
      if (legacy === this.catalog.defaultMin) {
        return;
      }
      const scene = new CustomScene(
        CustomScene.makeId(),
        this.t('customSceneMigratedName'),
        legacy
      );
      await this.prefs.setCustomScenes([scene]);
    } finally {
      await this.prefs.markCustomScenesMigrated();
    }
  }

  t(key: string, vars?: Record<string, string>): string {
    return this.catalog.t(this.locale, key, vars);
  }

  private ambientKeyOf(id: string): string {
    if (id === 'rain') {
      return 'ambientRain';
    }
    if (id === 'waves') {
      return 'ambientWaves';
    }
    if (id === 'clock') {
      return 'ambientClock';
    }
    return 'ambientOff';
  }

  ambientLabelOf(id: string): string {
    return this.catalog.t(this.locale, this.ambientKeyOf(id));
  }

  private ritualLabelOf(mode: string): string {
    return mode === RITUAL_BASIC ? this.t('standRitualBasic') : this.t('standRitualOff');
  }

  private alertProfileLabelOf(mode: string): string {
    if (mode === PROFILE_QUIET) {
      return this.t('alertProfileQuiet');
    }
    if (mode === PROFILE_SILENT) {
      return this.t('alertProfileSilent');
    }
    return this.t('alertProfileNormal');
  }

  private habitNudgeDaysLabelOf(mode: string): string {
    if (mode === NUDGE_DAYS_WEEKDAYS) {
      return this.t('nudgeDaysWeekdays');
    }
    if (mode === NUDGE_DAYS_WEEKENDS) {
      return this.t('nudgeDaysWeekends');
    }
    return this.t('nudgeDaysEveryday');
  }

  private habitNudgeHourLabelOf(hour: number): string {
    const h = clampNudgeHour(hour);
    return `${h.toString().padStart(2, '0')}:00`;
  }

  private refreshLabels(): void {
    // Read against the current locale code explicitly so values never stick to the old pack.
    this.localeName = this.catalog.t(this.locale, 'nativeName');
    this.ambientName = this.catalog.t(this.locale, this.ambientKeyOf(this.ambient));
    this.storageModeName = this.storageMode === STORAGE_MODE_CLOUD
      ? this.catalog.t(this.locale, 'storageModeCloud')
      : this.catalog.t(this.locale, 'storageModeLocal');
    this.standRitualName = this.ritualLabelOf(this.standRitual);
    this.alertProfileName = this.alertProfileLabelOf(this.alertProfile);
    this.habitNudgeHourLabel = this.habitNudgeHourLabelOf(this.habitNudgeHour);
    this.habitNudgeDaysLabel = this.habitNudgeDaysLabelOf(this.habitNudgeDays);
    this.focusQuietStartLabel = this.habitNudgeHourLabelOf(this.focusQuietStart);
    this.focusQuietEndLabel = this.habitNudgeHourLabelOf(this.focusQuietEnd);
    this.refreshScenesSummary();
    this.uiTick = this.uiTick + 1;
  }

  private pushPrefsIfCloud(): void {
    if (this.cloud) {
      this.cloud.schedulePushPrefs();
    }
  }

  private storageLabelOf(id: string): string {
    return id === STORAGE_MODE_CLOUD ? this.t('storageModeCloud') : this.t('storageModeLocal');
  }

  private refreshScenesSummary(): void {
    const n = this.customScenes.length;
    if (n <= 0) {
      this.scenesSummary = this.t('customScenesEmpty');
    } else {
      const vars: Record<string, string> = {};
      vars['n'] = `${n}`;
      this.scenesSummary = this.t('customScenesCount', vars);
    }
  }

  private async reloadCustomScenes(): Promise<void> {
    this.customScenes = await this.prefs.getCustomScenes();
    this.refreshScenesSummary();
  }

  closeDialog(): void {
    this.setDialog('');
    this.editorId = '';
    this.editorName = '';
  }

  private setDialog(kind: string): void {
    this.dialog = kind;
    AppStorage.setOrCreate('sheetMineOpen', kind.length > 0);
  }

  onAppTab(): void {
    if (this.appTab === 2 && this.ready) {
      void this.prefs.getNudgeEnabled().then(async (on: boolean) => {
        this.habitNudgeEnabled = on;
        this.habitNudgeHour = await this.prefs.getNudgeHour();
        this.habitNudgeDays = await this.prefs.getNudgeDays();
        this.habitNudgeHourLabel = this.habitNudgeHourLabelOf(this.habitNudgeHour);
        this.habitNudgeDaysLabel = this.habitNudgeDaysLabelOf(this.habitNudgeDays);
        this.liveViewOn = await TimerLiveView.isEnabled();
        this.showSceneNames = await this.prefs.getShowSceneOnSurfaces();
        this.uiTick = this.uiTick + 1;
      });
    }
    if (this.appTab !== 2 && this.dialog !== '') {
      this.closeDialog();
    }
  }

  openDialog(kind: string): void {
    if (kind === 'customScenes') {
      this.reloadCustomScenes();
    }
    this.setDialog(kind);
  }

  private openSceneEditor(id: string): void {
    if (id.length === 0) {
      if (this.customScenes.length >= CustomScene.MAX_COUNT) {
        return;
      }
      this.editorId = '';
      this.editorName = '';
      this.editorMinutes = `${this.customMin}`;
    } else {
      const found = this.customScenes.find((s) => s.id === id);
      if (!found) {
        return;
      }
      this.editorId = found.id;
      this.editorName = this.catalog.localizeStoredSceneName(found.name, this.locale);
      this.editorMinutes = `${found.min}`;
    }
    this.setDialog('sceneEditor');
  }

  private backToScenesList(): void {
    this.editorId = '';
    this.editorName = '';
    this.setDialog('customScenes');
  }

  async setLocale(code: string): Promise<void> {
    const next = normalizeAppLocale(code, 'zh-CN');
    this.closeDialog();
    this.locale = next;
    AppStorage.setOrCreate('appLocale', next);
    await this.prefs.setLocale(next);
    // Assign display strings after locale is committed.
    this.localeName = this.catalog.t(next, 'nativeName');
    this.ambientName = this.catalog.t(next, this.ambientKeyOf(this.ambient));
    this.storageModeName = this.storageMode === STORAGE_MODE_CLOUD
      ? this.catalog.t(next, 'storageModeCloud')
      : this.catalog.t(next, 'storageModeLocal');
    this.standRitualName = this.ritualLabelOf(this.standRitual);
    this.alertProfileName = this.alertProfileLabelOf(this.alertProfile);
    this.refreshScenesSummary();
    this.uiTick = this.uiTick + 1;
    this.pushPrefsIfCloud();
  }

  async setAmbient(mode: string): Promise<void> {
    this.closeDialog();
    this.ambient = mode;
    AppStorage.setOrCreate('appAmbient', mode);
    await this.prefs.setAmbient(mode);
    this.ambientName = this.catalog.t(this.locale, this.ambientKeyOf(mode));
    // Start / stop procedural ambient immediately (reviewer: 选择后应有声音).
    await AmbientPlayer.setMode(mode);
    this.pushPrefsIfCloud();
  }

  async setShowSceneNames(on: boolean): Promise<void> {
    this.showSceneNames = on;
    AppStorage.setOrCreate('appShowSceneNames', on);
    await this.prefs.setShowSceneOnSurfaces(on);
  }

  async setFinishTone(on: boolean): Promise<void> {
    this.finishTone = on;
    AppStorage.setOrCreate('appFinishTone', on);
    await this.prefs.setFinishTone(on);
    this.pushPrefsIfCloud();
  }

  async setFinishVibrate(on: boolean): Promise<void> {
    this.finishVibrate = on;
    AppStorage.setOrCreate('appFinishVibrate', on);
    await this.prefs.setFinishVibrate(on);
    this.pushPrefsIfCloud();
  }

  async setFinishNotify(on: boolean): Promise<void> {
    this.finishNotify = on;
    AppStorage.setOrCreate('appFinishNotify', on);
    await this.prefs.setFinishNotify(on);
    this.pushPrefsIfCloud();
  }

  async setShowOvertimeInsight(on: boolean): Promise<void> {
    this.showOvertimeInsight = on;
    await this.prefs.setShowOvertimeInsight(on);
    this.pushPrefsIfCloud();
  }

  async setStandRitual(mode: string): Promise<void> {
    this.closeDialog();
    this.standRitual = mode === RITUAL_BASIC ? RITUAL_BASIC : RITUAL_OFF;
    await this.prefs.setStandRitual(this.standRitual);
    this.standRitualName = this.ritualLabelOf(this.standRitual);
  }

  async setAlertProfile(mode: string): Promise<void> {
    this.closeDialog();
    if (mode === PROFILE_QUIET || mode === PROFILE_SILENT) {
      this.alertProfile = mode;
    } else {
      this.alertProfile = PROFILE_NORMAL;
    }
    await this.prefs.setAlertProfile(this.alertProfile);
    this.alertProfileName = this.alertProfileLabelOf(this.alertProfile);
  }

  /** Open notification settings for freeze-background / reminderAgent reliability. */
  private async openFreezeCoachSettings(): Promise<void> {
    if (this.context) {
      await openNotificationSettings(this.context);
    }
    await this.prefs.setBatteryOptDismissed(true);
    this.showFreezeCoach = false;
  }

  async setHabitNudgeEnabled(on: boolean): Promise<void> {
    this.habitNudgeEnabled = on;
    await this.prefs.setNudgeEnabled(on);
    await this.applyHabitNudgeSchedule();
    this.pushPrefsIfCloud();
  }

  async setHabitNudgeHour(hour: number): Promise<void> {
    this.closeDialog();
    this.habitNudgeHour = await this.prefs.setNudgeHour(hour);
    this.habitNudgeHourLabel = this.habitNudgeHourLabelOf(this.habitNudgeHour);
    if (this.habitNudgeEnabled) {
      await this.applyHabitNudgeSchedule();
    }
    this.pushPrefsIfCloud();
  }

  async setHabitNudgeDays(mode: string): Promise<void> {
    this.closeDialog();
    this.habitNudgeDays = await this.prefs.setNudgeDays(mode);
    this.habitNudgeDaysLabel = this.habitNudgeDaysLabelOf(this.habitNudgeDays);
    if (this.habitNudgeEnabled) {
      await this.applyHabitNudgeSchedule();
    }
    this.pushPrefsIfCloud();
  }

  async setFocusQuietEnabledUi(on: boolean): Promise<void> {
    this.focusQuietEnabled = on;
    await this.prefs.setFocusQuietEnabled(on);
    await this.applyHabitNudgeSchedule();
    this.pushPrefsIfCloud();
  }

  async setFocusQuietStartHour(hour: number): Promise<void> {
    if (hour === this.focusQuietEnd) {
      try {
        this.getUIContext().getPromptAction().showToast({
          message: this.t('focusQuietSame'),
          duration: 2000
        });
      } catch (_) {
      }
      return;
    }
    this.closeDialog();
    this.focusQuietStart = await this.prefs.setFocusQuietStart(hour);
    this.focusQuietStartLabel = this.habitNudgeHourLabelOf(this.focusQuietStart);
    await this.applyHabitNudgeSchedule();
    this.pushPrefsIfCloud();
  }

  async setFocusQuietEndHour(hour: number): Promise<void> {
    if (hour === this.focusQuietStart) {
      try {
        this.getUIContext().getPromptAction().showToast({
          message: this.t('focusQuietSame'),
          duration: 2000
        });
      } catch (_) {
      }
      return;
    }
    this.closeDialog();
    this.focusQuietEnd = await this.prefs.setFocusQuietEnd(hour);
    this.focusQuietEndLabel = this.habitNudgeHourLabelOf(this.focusQuietEnd);
    await this.applyHabitNudgeSchedule();
    this.pushPrefsIfCloud();
  }

  private async applyHabitNudgeSchedule(): Promise<void> {
    const prevId = await this.prefs.getHabitNudgeReminderId();
    if (!this.habitNudgeEnabled) {
      await cancelHabitNudge(prevId);
      await this.prefs.setHabitNudgeReminderId(-1);
      return;
    }
    if (this.context) {
      await ensureNotificationPermission(this.context);
    }
    const quietOn = await this.prefs.getFocusQuietEnabled();
    const quietStart = await this.prefs.getFocusQuietStart();
    const quietEnd = await this.prefs.getFocusQuietEnd();
    const id = await scheduleHabitNudge(
      effectiveNudgeHour(this.habitNudgeHour, quietOn, quietStart, quietEnd),
      this.habitNudgeDays,
      this.t('nudgeNotifTitle'),
      this.t('nudgeNotifBody'),
      prevId
    );
    await this.prefs.setHabitNudgeReminderId(id);
  }

  async pickStorageMode(mode: string): Promise<void> {
    if (mode === STORAGE_MODE_CLOUD) {
      try {
        const buttons: promptAction.Button[] = [
          { text: this.t('cancelLabel'), color: '#5F6F66' },
          { text: this.t('confirmLabel'), color: '#2F9A68' }
        ];
        const res = await this.getUIContext().getPromptAction().showDialog({
          title: this.t('storageModeCloud'),
          message: this.t('storageCloudConfirm'),
          buttons: buttons
        });
        if (res.index !== 1) {
          return;
        }
      } catch (_) {
        return;
      }
      await this.applyStorageMode(STORAGE_MODE_CLOUD);
      return;
    }
    await this.applyStorageMode(STORAGE_MODE_LOCAL);
  }

  async applyStorageMode(mode: string): Promise<void> {
    this.closeDialog();
    this.storageSyncStatus = '';
    if (!this.cloud) {
      return;
    }
    if (mode === STORAGE_MODE_CLOUD) {
      this.storageSyncStatus = this.t('storageSyncing');
      this.uiTick = this.uiTick + 1;
      this.promptRecoveryOnce = true;
      const ok = await this.cloud.enableCloud();
      if (ok) {
        this.storageMode = STORAGE_MODE_CLOUD;
        this.storageSyncStatus = this.t('storageSyncOk');
        await this.reloadFromPrefsAfterCloud();
        if (this.promptRecoveryOnce) {
          this.promptRecoveryOnce = false;
          const code = await this.prefs.formatRecoveryCode();
          if (code) {
            this.backupCode = code;
            this.backupRevealed = true;
          }
        }
      } else {
        this.promptRecoveryOnce = false;
        this.storageMode = STORAGE_MODE_LOCAL;
        this.storageSyncStatus = this.t('storageSyncFail');
      }
      this.refreshLabels();
      return;
    }
    await this.cloud.disableCloud();
    this.storageMode = STORAGE_MODE_LOCAL;
    this.storageSyncStatus = '';
    this.backupRevealed = false;
    this.restoreRevealed = false;
    this.backupCode = '';
    this.refreshLabels();
  }

  async toggleRecoveryDrawer(): Promise<void> {
    if (this.backupRevealed) {
      this.backupRevealed = false;
      this.uiTick = this.uiTick + 1;
      return;
    }
    if (!this.cloud) {
      return;
    }
    try {
      await this.cloud.ensureCredentials();
      const code = await this.prefs.formatRecoveryCode();
      const id = await this.prefs.getDeviceId();
      const secret = await this.prefs.getDeviceSecret();
      if (!code || CloudSync.isWeakDeviceCredentials(id, secret)) {
        this.getUIContext().getPromptAction().showToast({
          message: this.t('storageSyncFail'),
          duration: 2000
        });
        return;
      }
      this.backupCode = code;
      this.backupRevealed = true;
      this.uiTick = this.uiTick + 1;
    } catch (_) {
      try {
        this.getUIContext().getPromptAction().showToast({
          message: this.t('storageSyncFail'),
          duration: 2000
        });
      } catch (__) {
      }
    }
  }

  async copyRecoveryCode(): Promise<void> {
    const code = this.backupCode || await this.prefs.formatRecoveryCode();
    if (!code) {
      return;
    }
    try {
      const systemPasteboard = pasteboard.getSystemPasteboard();
      const pasteData = pasteboard.createData(pasteboard.MIMETYPE_TEXT_PLAIN, code);
      await systemPasteboard.setData(pasteData);
      this.getUIContext().getPromptAction().showToast({
        message: this.t('storageBackupCopied'),
        duration: 2000
      });
    } catch (_) {
    }
  }

  async restoreWithCode(): Promise<void> {
    if (!this.cloud) {
      return;
    }
    const parsed = this.prefs.parseRecoveryCode(this.restoreCode);
    if (!parsed) {
      this.storageSyncStatus = this.t('storageRestoreInvalid');
      this.uiTick = this.uiTick + 1;
      return;
    }
    this.storageSyncStatus = this.t('storageSyncing');
    this.uiTick = this.uiTick + 1;
    const err = await this.cloud.restoreWithCode(this.restoreCode);
    if (!err) {
      this.storageMode = STORAGE_MODE_CLOUD;
      this.storageSyncStatus = this.t('storageRestoreOk');
      this.restoreCode = '';
      this.backupRevealed = false;
      this.restoreRevealed = false;
      this.backupCode = '';
      await this.reloadFromPrefsAfterCloud();
    } else if (err === 'invalid') {
      this.storageSyncStatus = this.t('storageRestoreInvalid');
    } else {
      this.storageMode = STORAGE_MODE_LOCAL;
      this.storageSyncStatus = this.t('storageRestoreFail');
    }
    this.refreshLabels();
    this.uiTick = this.uiTick + 1;
  }

  /** After a successful cloud pull, refresh Mine + AppStorage from prefs. */
  private async reloadFromPrefsAfterCloud(): Promise<void> {
    const nextLocale = normalizeAppLocale(await this.prefs.getLocale(), 'zh-CN');
    this.locale = nextLocale;
    AppStorage.setOrCreate('appLocale', nextLocale);
    const amb = await this.prefs.getAmbient();
    this.ambient = amb;
    AppStorage.setOrCreate('appAmbient', amb);
    this.finishTone = await this.prefs.getFinishTone();
    this.finishVibrate = await this.prefs.getFinishVibrate();
    this.finishNotify = await this.prefs.getFinishNotify();
    this.showOvertimeInsight = await this.prefs.getShowOvertimeInsight();
    this.showSceneNames = await this.prefs.getShowSceneOnSurfaces();
    AppStorage.setOrCreate('appShowSceneNames', this.showSceneNames);
    this.liveViewOn = await TimerLiveView.isEnabled();
    AppStorage.setOrCreate('appFinishTone', this.finishTone);
    AppStorage.setOrCreate('appFinishVibrate', this.finishVibrate);
    AppStorage.setOrCreate('appFinishNotify', this.finishNotify);
    this.habitNudgeEnabled = await this.prefs.getNudgeEnabled();
    this.habitNudgeHour = await this.prefs.getNudgeHour();
    this.habitNudgeDays = await this.prefs.getNudgeDays();
    this.focusQuietEnabled = await this.prefs.getFocusQuietEnabled();
    this.focusQuietStart = await this.prefs.getFocusQuietStart();
    this.focusQuietEnd = await this.prefs.getFocusQuietEnd();
    this.standRitual = await this.prefs.getStandRitual();
    this.alertProfile = await this.prefs.getAlertProfile();
    this.customMin = await this.prefs.getCustomMin(this.catalog.defaultMin);
    await this.reloadCustomScenes();
    this.refreshLabels();
    await this.applyHabitNudgeSchedule();
  }

  /** DocumentViewPicker cancel / unavailable — degrade without crashing. */
  private isDocumentPickerCancel(e: Object | null | undefined): boolean {
    if (!e) {
      return false;
    }
    const err = e as BusinessError;
    // 13900042: user cancel; 401: param/API unavailable on some builds
    return err.code === 13900042 || err.code === 401;
  }

  private createDocumentPicker(): picker.DocumentViewPicker | null {
    if (!this.context) {
      return null;
    }
    try {
      return new picker.DocumentViewPicker(this.context);
    } catch (_) {
      return null;
    }
  }

  async exportLocalBackup(): Promise<void> {
    if (!this.context) {
      this.localBackupStatus = this.t('localBackupFail');
      this.uiTick = this.uiTick + 1;
      return;
    }
    try {
      const json = await backupToJson(this.prefs, this.history);
      const encoder = new util.TextEncoder();
      const bytes = encoder.encodeInto(json);
      if (bytes.length > MAX_BACKUP_BYTES) {
        this.localBackupStatus = this.t('localBackupFail');
        this.uiTick = this.uiTick + 1;
        return;
      }
      const documentPicker = this.createDocumentPicker();
      if (!documentPicker) {
        this.localBackupStatus = this.t('localBackupFail');
        this.uiTick = this.uiTick + 1;
        return;
      }
      const saveOptions = new picker.DocumentSaveOptions();
      saveOptions.newFileNames = [defaultBackupFileName()];
      saveOptions.fileSuffixChoices = ['JSON|.json'];
      const uris: Array<string> = await documentPicker.save(saveOptions);
      if (!uris || uris.length === 0) {
        return;
      }
      const file = fileIo.openSync(uris[0], fileIo.OpenMode.READ_WRITE | fileIo.OpenMode.TRUNC);
      try {
        fileIo.writeSync(file.fd, json);
      } finally {
        fileIo.closeSync(file);
      }
      this.localBackupStatus = this.t('localBackupExportOk');
    } catch (e) {
      if (this.isDocumentPickerCancel(e as Object)) {
        return;
      }
      this.localBackupStatus = this.t('localBackupFail');
    }
    this.uiTick = this.uiTick + 1;
  }

  async importLocalBackup(): Promise<void> {
    if (!this.context) {
      this.localBackupStatus = this.t('localBackupFail');
      this.uiTick = this.uiTick + 1;
      return;
    }
    try {
      const documentPicker = this.createDocumentPicker();
      if (!documentPicker) {
        this.localBackupStatus = this.t('localBackupFail');
        this.uiTick = this.uiTick + 1;
        return;
      }
      const selectOptions = new picker.DocumentSelectOptions();
      selectOptions.maxSelectNumber = 1;
      selectOptions.fileSuffixFilters = ['.json'];
      const uris: Array<string> = await documentPicker.select(selectOptions);
      if (!uris || uris.length === 0) {
        return;
      }
      const file = fileIo.openSync(uris[0], fileIo.OpenMode.READ_ONLY);
      let text = '';
      try {
        const buf = new ArrayBuffer(MAX_BACKUP_BYTES + 1);
        const readLen = fileIo.readSync(file.fd, buf);
        if (readLen > MAX_BACKUP_BYTES) {
          this.localBackupStatus = this.t('localBackupInvalid');
          this.uiTick = this.uiTick + 1;
          return;
        }
        const slice = new Uint8Array(buf, 0, readLen);
        text = util.TextDecoder.create('utf-8', { ignoreBOM: true }).decodeToString(slice);
      } finally {
        fileIo.closeSync(file);
      }
      const parsed = parseBackup(text);
      if (!parsed) {
        this.localBackupStatus = this.t('localBackupInvalid');
        this.uiTick = this.uiTick + 1;
        return;
      }
      try {
        const buttons: promptAction.Button[] = [
          { text: this.t('cancelLabel'), color: '#5F6F66' },
          { text: this.t('confirmLabel'), color: '#2F9A68' }
        ];
        const res = await this.getUIContext().getPromptAction().showDialog({
          title: this.t('localBackupImport'),
          message: this.t('localBackupConfirm'),
          buttons: buttons
        });
        if (res.index !== 1) {
          return;
        }
      } catch (_) {
        return;
      }
      const ok = await applyBackup(parsed, this.prefs, this.history);
      if (ok) {
        await this.reloadFromPrefsAfterCloud();
        this.localBackupStatus = this.t('localBackupImportOk');
      } else {
        this.localBackupStatus = this.t('localBackupInvalid');
      }
    } catch (e) {
      if (this.isDocumentPickerCancel(e as Object)) {
        return;
      }
      this.localBackupStatus = this.t('localBackupFail');
    }
    this.uiTick = this.uiTick + 1;
  }

  async applyScenePackFromUi(packId: string): Promise<void> {
    const added = await applyScenePack(
      packId,
      this.prefs,
      this.catalog,
      (key: string): string => this.t(key)
    );
    if (added > 0) {
      await this.reloadCustomScenes();
      this.refreshLabels();
      this.localBackupStatus = '';
      try {
        this.getUIContext().getPromptAction().showToast({ message: this.t('scenePackApplied') });
      } catch (_) {
        // toast optional
      }
      this.uiTick = this.uiTick + 1;
    }
  }

  private clampMin(raw: number): number {
    if (isNaN(raw)) {
      return CustomScene.clampMinutes(this.customMin);
    }
    return CustomScene.clampMinutes(raw);
  }

  /** Step custom-scene minutes in the scene editor (not habit nudge). */
  stepEditorMinutes(delta: number): void {
    const next = this.clampMin(this.clampMin(Number(this.editorMinutes)) + delta);
    this.editorMinutes = `${next}`;
  }

  private async persistScenes(next: CustomScene[]): Promise<void> {
    await this.prefs.setCustomScenes(next);
    this.customScenes = await this.prefs.getCustomScenes();
    this.refreshScenesSummary();
    this.uiTick = this.uiTick + 1;
    this.pushPrefsIfCloud();
  }

  async saveSceneEditor(): Promise<void> {
    const name = CustomScene.normalizedName(this.editorName);
    if (!name) {
      return;
    }
    const minutes = this.clampMin(Number(this.editorMinutes));
    const next: CustomScene[] = this.customScenes.slice();
    if (this.editorId.length > 0) {
      const idx = next.findIndex((s) => s.id === this.editorId);
      if (idx < 0) {
        return;
      }
      next[idx] = new CustomScene(this.editorId, name, minutes);
    } else {
      if (next.length >= CustomScene.MAX_COUNT) {
        return;
      }
      const saved = new CustomScene(CustomScene.makeId(), name, minutes);
      next.unshift(saved);
      AppStorage.setOrCreate<string>('pendingSceneId', saved.id);
    }
    this.customMin = minutes;
    await this.prefs.setCustomMin(minutes);
    await this.persistScenes(next);
    this.backToScenesList();
  }

  async deleteCustomScene(id: string): Promise<void> {
    try {
      const result = await this.getUIContext().getPromptAction().showDialog({
        message: this.t('customSceneDeleteConfirm'),
        buttons: [
          { text: this.t('cancelLabel'), color: '#5F6F66' },
          { text: this.t('historyDelete'), color: '#D2554A' }
        ]
      });
      if (result.index !== 1) {
        return;
      }
    } catch (_) {
      return;
    }
    const next = this.customScenes.filter((s) => s.id !== id);
    await this.persistScenes(next);
    const pending = AppStorage.get<string>('pendingSceneId');
    if (pending === id) {
      AppStorage.delete('pendingSceneId');
    }
  }

  useCustomScene(id: string): void {
    if (!this.customScenes.find((s) => s.id === id)) {
      return;
    }
    AppStorage.setOrCreate<string>('pendingSceneId', id);
    this.closeDialog();
    try {
      this.getUIContext().getPromptAction().showToast({ message: this.t('customApplied'), duration: 2000 });
    } catch (_) {
    }
  }

  openKnowledge(): void {
    router.pushUrl({ url: 'ui/KnowledgeList' });
  }

  openFeedback(): void {
    this.openDialog('feedback');
  }

  async copyFeedbackEmail(): Promise<void> {
    const email = this.t('feedbackEmail');
    try {
      const systemPasteboard = pasteboard.getSystemPasteboard();
      const pasteData = pasteboard.createData(pasteboard.MIMETYPE_TEXT_PLAIN, email);
      await systemPasteboard.setData(pasteData);
      this.closeDialog();
      this.getUIContext().getPromptAction().showToast({ message: this.t('emailCopied'), duration: 2000 });
    } catch (_) {
      this.getUIContext().getPromptAction().showToast({
        message: this.t('shareFailed'),
        duration: 2000
      });
    }
  }

  async openPrivacy(): Promise<void> {
    if (this.context) {
      await openExternalUrl(this.context, PRIVACY_URL);
    }
  }

  async openTerms(): Promise<void> {
    if (this.context) {
      await openExternalUrl(this.context, TERMS_URL);
    }
  }

  async openAbout(): Promise<void> {
    if (this.context) {
      await openExternalUrl(this.context, ABOUT_URL);
    }
  }

  async openDonate(): Promise<void> {
    if (this.context) {
      await openExternalUrl(this.context, DONATE_URL);
    }
  }

  async openBeian(): Promise<void> {
    try {
      const buttons: promptAction.Button[] = [
        {
          text: this.t('confirmLabel'),
          color: '#2F9A68'
        }
      ];
      await this.getUIContext().getPromptAction().showDialog({
        title: this.t('beianTitle'),
        message: this.t('beianIcp'),
        buttons: buttons
      });
    } catch (_) {
    }
  }

  async checkSoftwareUpdate(): Promise<void> {
    if (this.checkingUpdate) {
      return;
    }
    this.checkingUpdate = true;
    this.uiTick = this.uiTick + 1;
    const prompt = this.getUIContext().getPromptAction();
    try {
      prompt.showToast({ message: this.t('softwareUpdateChecking'), duration: 1500 });
    } catch (_) {
    }
    const result = await AppUpdate.check();
    this.checkingUpdate = false;
    this.uiTick = this.uiTick + 1;
    if (result.kind === 'latest') {
      try {
        prompt.showToast({ message: this.t('softwareUpdateLatest'), duration: 2000 });
      } catch (_) {
      }
      return;
    }
    if (result.kind === 'available' && result.latest) {
      this.pendingUpdateName = result.latest.versionName;
      this.pendingUpdateUrl = result.latest.pageUrl;
      this.setDialog('update');
      return;
    }
    try {
      prompt.showToast({ message: this.t('softwareUpdateFailed'), duration: 2000 });
    } catch (_) {
    }
  }

  async confirmSoftwareUpdate(): Promise<void> {
    const url = this.pendingUpdateUrl.length > 0
      ? this.pendingUpdateUrl
      : 'https://5min.chat/download.html';
    this.closeDialog();
    this.pendingUpdateName = '';
    this.pendingUpdateUrl = '';
    if (this.context) {
      await AppUpdate.openUrl(this.context, url);
    }
  }

  private closeUpdateDialog(): void {
    this.pendingUpdateName = '';
    this.pendingUpdateUrl = '';
    this.closeDialog();
  }

  private canSaveEditor(): boolean {
    return CustomScene.normalizedName(this.editorName).length > 0;
  }

  build() {
    Stack({ alignContent: Alignment.TopStart }) {
      Column() {
        Row() {
          Text(this.ready ? this.t('tabMine') : '…')
            .fontSize(FiveMinType.pageTitle)
            .fontFamily(FiveMinFont.semiBold)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.ink'))
            .layoutWeight(1)
            .textAlign(TextAlign.Start)
            .key(`mine-title-${this.uiTick}`)
        }
        .width('100%')
        .height(FiveMinDimens.headerH)
        .padding({ left: FiveMinDimens.padX, right: FiveMinDimens.padX })
        .alignItems(VerticalAlign.Center)
        .backgroundColor($r('app.color.header_bg'))
        .border({ width: { bottom: 1 }, color: $r('app.color.header_line') })
        .direction(this.locale.indexOf('ar') === 0 ? Direction.Rtl : Direction.Ltr)

        if (!this.ready) {
          Text('…')
            .fontColor($r('app.color.muted'))
            .margin({ top: FiveMinDimens.spaceMd })
            .width('100%')
            .textAlign(TextAlign.Center)
        } else {
          Scroll() {
            Column({ space: FiveMinDimens.spaceSm }) {
              Column({ space: FiveMinDimens.spaceTiny }) {
                FiveMinSectionTitle({ title: this.t('mineSectionPrefs') })
                Column({ space: 0 }) {
                  FiveMinNavRow({
                    title: this.t('knowledgeTitle'),
                    onTap: (): void => {
                      this.openKnowledge();
                    }
                  })
                  FiveMinNavRow({
                    title: this.t('langLabel'),
                    value: this.localeName,
                    onTap: (): void => {
                      this.openDialog('lang');
                    }
                  })
                  FiveMinNavRow({
                    title: this.t('ambientLabel'),
                    value: this.ambientName,
                    onTap: (): void => {
                      this.openDialog('sound');
                    }
                  })
                  FiveMinNavRow({
                    title: this.t('customScenesLabel'),
                    value: this.scenesSummary,
                    onTap: (): void => {
                      this.openDialog('customScenes');
                    }
                  })
                  FiveMinNavRow({
                    title: this.t('standRitualLabel'),
                    value: this.standRitualName,
                    showDivider: false,
                    onTap: (): void => {
                      this.openDialog('ritual');
                    }
                  })
                }
                .width('100%')
                .backgroundColor($r('app.color.card_surface'))
                .border({ width: 1, color: $r('app.color.card_border') })
                .borderRadius(FiveMinDimens.radiusCard)
                .clip(true)
              }
              .width('100%')

              Column({ space: FiveMinDimens.spaceTiny }) {
                FiveMinSectionTitle({ title: this.t('mineSectionReminders') })
                Column({ space: 0 }) {
                  FiveMinToggleRow({
                    title: this.t('prefFinishTone'),
                    isOn: this.finishTone,
                    onToggle: (on: boolean): void => {
                      this.setFinishTone(on);
                    }
                  })
                  FiveMinToggleRow({
                    title: this.t('prefFinishVibrate'),
                    isOn: this.finishVibrate,
                    onToggle: (on: boolean): void => {
                      this.setFinishVibrate(on);
                    }
                  })
                  FiveMinToggleRow({
                    title: this.t('prefFinishNotify'),
                    isOn: this.finishNotify,
                    onToggle: (on: boolean): void => {
                      this.setFinishNotify(on);
                    }
                  })
                  FiveMinNavRow({
                    title: this.t('alertProfileLabel'),
                    value: this.alertProfileName,
                    onTap: (): void => {
                      this.openDialog('alertProfile');
                    }
                  })
                  FiveMinToggleRow({
                    title: this.t('prefOvertimeInsight'),
                    isOn: this.showOvertimeInsight,
                    onToggle: (on: boolean): void => {
                      this.setShowOvertimeInsight(on);
                    }
                  })
                  FiveMinToggleRow({
                    title: this.t('nudgeEnabled'),
                    isOn: this.habitNudgeEnabled,
                    showDivider: this.habitNudgeEnabled || this.focusQuietEnabled || this.showFreezeCoach,
                    onToggle: (on: boolean): void => {
                      this.setHabitNudgeEnabled(on);
                    }
                  })
                  if (this.habitNudgeEnabled) {
                    FiveMinNavRow({
                      title: this.t('nudgeHourLabel'),
                      value: this.habitNudgeHourLabel,
                      onTap: (): void => {
                        this.openDialog('habitNudgeHour');
                      }
                    })
                    FiveMinNavRow({
                      title: this.t('nudgeDaysLabel'),
                      value: this.habitNudgeDaysLabel,
                      showDivider: this.focusQuietEnabled || this.showFreezeCoach,
                      onTap: (): void => {
                        this.openDialog('habitNudgeDays');
                      }
                    })
                  }
                  FiveMinToggleRow({
                    title: this.t('focusQuietEnabled'),
                    isOn: this.focusQuietEnabled,
                    showDivider: this.focusQuietEnabled || this.showFreezeCoach,
                    onToggle: (on: boolean): void => {
                      this.setFocusQuietEnabledUi(on);
                    }
                  })
                  if (this.focusQuietEnabled) {
                    FiveMinNavRow({
                      title: this.t('focusQuietStart'),
                      value: this.focusQuietStartLabel,
                      onTap: (): void => {
                        this.openDialog('quietStart');
                      }
                    })
                    FiveMinNavRow({
                      title: this.t('focusQuietEnd'),
                      value: this.focusQuietEndLabel,
                      showDivider: this.showFreezeCoach,
                      onTap: (): void => {
                        this.openDialog('quietEnd');
                      }
                    })
                  }
                  if (this.showFreezeCoach) {
                    FiveMinNavRow({
                      title: this.t('batteryOptAction'),
                      showDivider: false,
                      onTap: (): void => {
                        this.openFreezeCoachSettings();
                      }
                    })
                  }
                }
                .width('100%')
                .backgroundColor($r('app.color.card_surface'))
                .border({ width: 1, color: $r('app.color.card_border') })
                .borderRadius(FiveMinDimens.radiusCard)
                .clip(true)
              }
              .width('100%')

              Column({ space: FiveMinDimens.spaceTiny }) {
                FiveMinSectionTitle({ title: this.t('mineSectionLive') })
                Column({ space: 0 }) {
                  FiveMinNavRow({
                    title: this.t('liveViewStatus'),
                    value: this.liveViewOn ? this.t('liveViewStatusOn') : this.t('liveViewStatusOff'),
                    showChevron: false,
                    onTap: (): void => {
                    }
                  })
                  FiveMinToggleRow({
                    title: this.t('liveViewShowScene'),
                    isOn: this.showSceneNames,
                    onToggle: (on: boolean): void => {
                      this.setShowSceneNames(on);
                    }
                  })
                  FiveMinNavRow({
                    title: this.t('liveViewAddCard'),
                    showDivider: false,
                    onTap: (): void => {
                      this.openDialog('cardGuide');
                    }
                  })
                }
                .width('100%')
                .backgroundColor($r('app.color.card_surface'))
                .border({ width: 1, color: $r('app.color.card_border') })
                .borderRadius(FiveMinDimens.radiusCard)
                .clip(true)
              }
              .width('100%')

              Column({ space: FiveMinDimens.spaceTiny }) {
                FiveMinSectionTitle({ title: this.t('mineSectionData') })
                Column({ space: 0 }) {
                  FiveMinNavRow({
                    title: this.t('storageModeLabel'),
                    value: this.storageModeName,
                    onTap: (): void => {
                      this.openDialog('storage');
                    }
                  })
                  if (this.storageMode === STORAGE_MODE_CLOUD) {
                    Row() {
                      Text(this.t('storageBackupShow'))
                        .fontSize(FiveMinType.listTitle)
                        .fontFamily(FiveMinFont.medium)
                        .fontColor($r('app.color.ink'))
                        .layoutWeight(1)
                        .maxLines(2)
                        .textOverflow({ overflow: TextOverflow.Ellipsis })
                        .textAlign(TextAlign.Start)
                      SymbolGlyph($r('sys.symbol.chevron_right'))
                        .fontSize(FiveMinType.bodyLg)
                        .fontColor([$r('app.color.muted')])
                        .rotate({ angle: this.backupRevealed ? 90 : 0 })
                        .animation({ duration: 180, curve: Curve.EaseInOut })
                    }
                    .width('100%')
                    .constraintSize({ minHeight: FiveMinDimens.listRowH })
                    .padding({
                      left: FiveMinDimens.padBody,
                      right: FiveMinDimens.padBody,
                      top: FiveMinDimens.spaceXs,
                      bottom: FiveMinDimens.spaceXs
                    })
                    .onClick(() => this.toggleRecoveryDrawer())
                    if (this.backupRevealed && this.backupCode.length > 0) {
                      Divider().color($r('app.color.line')).margin({ left: FiveMinDimens.padBody })
                      Column({ space: FiveMinDimens.spaceXs }) {
                        Text(this.backupCode)
                          .fontSize(FiveMinType.caption)
                          .fontColor($r('app.color.ink'))
                          .width('100%')
                          .lineHeight(18)
                        Button(this.t('storageBackupCopy'))
                          .type(ButtonType.Normal)
                          .width('100%')
                          .height(FiveMinDimens.controlH)
                          .fontSize(FiveMinType.cta)
                          .fontWeight(FontWeight.Medium)
                          .fontColor($r('app.color.on_brand'))
                          .backgroundColor($r('app.color.brand'))
                          .borderRadius(FiveMinDimens.radius)
                          .stateEffect(true)
                          .onClick(() => this.copyRecoveryCode())
                      }
                      .width('100%')
                      .padding({
                        left: FiveMinDimens.padBody,
                        right: FiveMinDimens.padBody,
                        top: FiveMinDimens.padBody,
                        bottom: FiveMinDimens.padBody
                      })
                      .alignItems(HorizontalAlign.Start)
                    }
                    Divider().color($r('app.color.line')).margin({ left: FiveMinDimens.padBody })
                  }
                  Row() {
                    Text(this.t('storageRestoreLabel'))
                      .fontSize(FiveMinType.listTitle)
                      .fontFamily(FiveMinFont.medium)
                      .fontColor($r('app.color.ink'))
                      .layoutWeight(1)
                      .maxLines(2)
                      .textOverflow({ overflow: TextOverflow.Ellipsis })
                      .textAlign(TextAlign.Start)
                    SymbolGlyph($r('sys.symbol.chevron_right'))
                      .fontSize(FiveMinType.bodyLg)
                      .fontColor([$r('app.color.muted')])
                      .rotate({ angle: this.restoreRevealed ? 90 : 0 })
                      .animation({ duration: 180, curve: Curve.EaseInOut })
                  }
                  .width('100%')
                  .constraintSize({ minHeight: FiveMinDimens.listRowH })
                  .padding({
                    left: FiveMinDimens.padBody,
                    right: FiveMinDimens.padBody,
                    top: FiveMinDimens.spaceXs,
                    bottom: FiveMinDimens.spaceXs
                  })
                  .onClick(() => {
                    this.restoreRevealed = !this.restoreRevealed;
                  })
                  if (this.restoreRevealed) {
                    Divider().color($r('app.color.line')).margin({ left: FiveMinDimens.padBody })
                    Column({ space: FiveMinDimens.spaceXs }) {
                      TextInput({
                        placeholder: this.t('storageRestorePlaceholder'),
                        text: this.restoreCode
                      })
                        .height(FiveMinDimens.fieldH)
                        .fontSize(FiveMinType.body)
                        .padding({ left: FiveMinDimens.padBody, right: FiveMinDimens.padBody })
                        .width('100%')
                        .backgroundColor($r('app.color.bg2'))
                        .borderRadius(FiveMinDimens.radiusSm)
                        .onChange((v: string) => {
                          this.restoreCode = v;
                        })
                      Button(this.t('storageRestoreAction'))
                        .type(ButtonType.Normal)
                        .width('100%')
                        .height(FiveMinDimens.controlH)
                        .fontSize(FiveMinType.cta)
                        .fontWeight(FontWeight.Medium)
                        .fontColor($r('app.color.on_brand'))
                        .backgroundColor($r('app.color.brand'))
                        .borderRadius(FiveMinDimens.radius)
                        .stateEffect(true)
                        .onClick(() => this.restoreWithCode())
                    }
                    .width('100%')
                    .padding({
                      left: FiveMinDimens.padBody,
                      right: FiveMinDimens.padBody,
                      top: FiveMinDimens.padBody,
                      bottom: FiveMinDimens.padBody
                    })
                    .alignItems(HorizontalAlign.Start)
                  }
                  Divider().color($r('app.color.line')).margin({ left: FiveMinDimens.padBody })
                  FiveMinNavRow({
                    title: this.t('localBackupExport'),
                    onTap: (): void => {
                      void this.exportLocalBackup();
                    }
                  })
                  FiveMinNavRow({
                    title: this.t('localBackupImport'),
                    showDivider: false,
                    onTap: (): void => {
                      void this.importLocalBackup();
                    }
                  })
                }
                .width('100%')
                .backgroundColor($r('app.color.card_surface'))
                .border({ width: 1, color: $r('app.color.card_border') })
                .borderRadius(FiveMinDimens.radiusCard)
                .clip(true)

                if (this.storageSyncStatus.length > 0) {
                  FiveMinFooter({ text: this.storageSyncStatus })
                }
                if (this.localBackupStatus.length > 0) {
                  FiveMinFooter({ text: this.localBackupStatus })
                }
              }
              .width('100%')

              Column({ space: FiveMinDimens.spaceTiny }) {
                FiveMinSectionTitle({ title: this.t('mineSectionSupport') })
                Column({ space: 0 }) {
                  FiveMinNavRow({
                    title: this.t('footerDonate'),
                    onTap: (): void => {
                      this.openDonate();
                    }
                  })
                  FiveMinNavRow({
                    title: this.t('feedbackLabel'),
                    onTap: (): void => {
                      this.openFeedback();
                    }
                  })
                  FiveMinNavRow({
                    title: this.t('aboutLabel'),
                    onTap: (): void => {
                      this.openAbout();
                    }
                  })
                  FiveMinNavRow({
                    title: this.t('privacyLink'),
                    onTap: (): void => {
                      this.openPrivacy();
                    }
                  })
                  FiveMinNavRow({
                    title: this.t('termsLink'),
                    onTap: (): void => {
                      this.openTerms();
                    }
                  })
                  FiveMinNavRow({
                    title: this.t('beianEntry'),
                    onTap: (): void => {
                      this.openBeian();
                    }
                  })
                  FiveMinNavRow({
                    title: this.t('softwareUpdateLabel'),
                    value: this.checkingUpdate ? '…' : this.appVersion,
                    showDivider: false,
                    rowEnabled: !this.checkingUpdate,
                    onTap: (): void => {
                      this.checkSoftwareUpdate();
                    }
                  })
                }
                .width('100%')
                .backgroundColor($r('app.color.card_surface'))
                .border({ width: 1, color: $r('app.color.card_border') })
                .borderRadius(FiveMinDimens.radiusCard)
                .clip(true)
              }
              .width('100%')
            }
            .width('100%')
            .padding({
              left: FiveMinDimens.padX,
              right: FiveMinDimens.padX,
              top: FiveMinDimens.spaceXs,
              bottom: FiveMinDimens.spaceMd + FiveMinDimens.tabBarH
            })
            .alignItems(HorizontalAlign.Start)
            .key(`mine-${this.uiTick}`)
          }
          .layoutWeight(1)
          .width('100%')
          .align(Alignment.TopStart)
          .scrollBar(BarState.Off)
          .edgeEffect(EdgeEffect.Spring)
        }
      }
      .width('100%')
      .height('100%')
      .justifyContent(FlexAlign.Start)
      .alignItems(HorizontalAlign.Start)
      .linearGradient({
        angle: 180,
        colors: [[$r('app.color.bg'), 0], [$r('app.color.bg2'), 0.48], [$r('app.color.bg_bottom'), 1]]
      })

      if (this.dialog !== '') {
        this.DialogLayer()
      }
    }
    .width('100%')
    .height('100%')
    .direction(this.locale.indexOf('ar') === 0 ? Direction.Rtl : Direction.Ltr)
    .key(`mine-root-${this.uiTick}`)
  }

  @Builder
  DialogLayer() {
    Stack({ alignContent: Alignment.Bottom }) {
      Column()
        .width('100%')
        .height('100%')
        .backgroundColor($r('app.color.overlay_dim'))
        .onClick(() => {
          if (this.dialog === 'sceneEditor') {
            this.backToScenesList();
          } else {
            this.closeDialog();
          }
        })

      Column({ space: 0 }) {
        HarmonySheetHandle()

        Row() {
          Text(this.dialogTitle())
            .fontSize(FiveMinType.sheetTitle)
            .fontFamily(FiveMinFont.semiBold)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.ink'))
            .layoutWeight(1)
          if (this.dialog === 'customScenes') {
            Button() {
              SymbolGlyph($r('sys.symbol.plus'))
                .fontSize(FiveMinType.sheetTitle)
                .fontColor([this.customScenes.length >= CustomScene.MAX_COUNT ?
                  $r('app.color.muted') : $r('app.color.brand_strong')])
            }
            .type(ButtonType.Circle)
            .backgroundColor($r('app.color.brand_soft'))
            .width(FiveMinDimens.secondaryControlH)
            .height(FiveMinDimens.secondaryControlH)
              .enabled(this.customScenes.length < CustomScene.MAX_COUNT)
              .opacity(this.customScenes.length >= CustomScene.MAX_COUNT ? 0.4 : 1)
              .onClick(() => this.openSceneEditor(''))
          }
            FiveMinSheetClose({
              onClose: (): void => {
                if (this.dialog === 'sceneEditor') {
                  this.backToScenesList();
                } else {
                  this.closeDialog();
                }
              }
            })
              .margin({ left: FiveMinDimens.spaceXs })
        }
        .width('100%')
        .padding({ left: FiveMinDimens.padX, right: FiveMinDimens.padX, top: FiveMinDimens.spaceTiny, bottom: FiveMinDimens.spaceXs })

        if (this.dialog === 'lang') {
          Scroll() {
            Column({ space: FiveMinDimens.spaceTiny }) {
              ForEach(this.localeCodes, (code: string) => {
                FiveMinPickRow({
                  label: this.catalog.t(code, 'nativeName'),
                  selected: code === this.locale,
                  radioValue: code,
                  radioGroup: 'mine-lang',
                  forceLtr: true,
                  onPick: (): void => {
                    this.setLocale(code);
                  }
                })
              }, (code: string) => `lang-${code}-${this.uiTick}`)
            }
            .width('100%')
            .padding({ left: FiveMinDimens.padX, right: FiveMinDimens.padX, bottom: FiveMinDimens.spaceLg })
            .alignItems(HorizontalAlign.Center)
            .direction(Direction.Ltr)
          }
          .width('100%')
          .constraintSize({ maxHeight: FiveMinDimens.sheetMaxH })
          .scrollBar(BarState.Off)
          .edgeEffect(EdgeEffect.Spring)
          .direction(Direction.Ltr)
        } else if (this.dialog === 'sound') {
          Column({ space: FiveMinDimens.spaceTiny }) {
            ForEach(SOUND_IDS, (id: string) => {
              FiveMinPickRow({
                label: this.ambientLabelOf(id),
                selected: id === this.ambient,
                radioValue: id,
                radioGroup: 'mine-sound',
                forceLtr: true,
                onPick: (): void => {
                  this.setAmbient(id);
                }
              })
            }, (id: string) => `snd-${id}-${this.uiTick}`)
          }
          .width('100%')
          .padding({ left: FiveMinDimens.padX, right: FiveMinDimens.padX, bottom: FiveMinDimens.spaceLg })
          .alignItems(HorizontalAlign.Center)
          .direction(Direction.Ltr)
        } else if (this.dialog === 'storage') {
          Column({ space: FiveMinDimens.spaceTiny }) {
            ForEach(STORAGE_IDS, (id: string) => {
              FiveMinPickRow({
                label: this.storageLabelOf(id),
                selected: id === this.storageMode,
                radioValue: id,
                radioGroup: 'mine-storage',
                forceLtr: true,
                onPick: (): void => {
                  this.pickStorageMode(id);
                }
              })
            }, (id: string) => `storage-${id}-${this.uiTick}`)
          }
          .width('100%')
          .padding({ left: FiveMinDimens.padX, right: FiveMinDimens.padX, bottom: FiveMinDimens.spaceLg })
          .alignItems(HorizontalAlign.Center)
          .direction(Direction.Ltr)
        } else if (this.dialog === 'ritual') {
          Column({ space: FiveMinDimens.spaceTiny }) {
            ForEach(RITUAL_IDS, (id: string) => {
              FiveMinPickRow({
                label: this.ritualLabelOf(id),
                selected: id === this.standRitual,
                radioValue: id,
                radioGroup: 'mine-ritual',
                forceLtr: true,
                onPick: (): void => {
                  this.setStandRitual(id);
                }
              })
            }, (id: string) => `ritual-${id}-${this.uiTick}`)
          }
          .width('100%')
          .padding({ left: FiveMinDimens.padX, right: FiveMinDimens.padX, bottom: FiveMinDimens.spaceLg })
          .alignItems(HorizontalAlign.Center)
          .direction(Direction.Ltr)
        } else if (this.dialog === 'alertProfile') {
          Column({ space: FiveMinDimens.spaceTiny }) {
            ForEach(ALERT_PROFILE_IDS, (id: string) => {
              FiveMinPickRow({
                label: this.alertProfileLabelOf(id),
                selected: id === this.alertProfile,
                radioValue: id,
                radioGroup: 'mine-alert',
                forceLtr: true,
                onPick: (): void => {
                  this.setAlertProfile(id);
                }
              })
            }, (id: string) => `alert-profile-${id}-${this.uiTick}`)
          }
          .width('100%')
          .padding({ left: FiveMinDimens.padX, right: FiveMinDimens.padX, bottom: FiveMinDimens.spaceLg })
          .alignItems(HorizontalAlign.Center)
          .direction(Direction.Ltr)
        } else if (this.dialog === 'habitNudgeHour') {
          Scroll() {
            Column({ space: FiveMinDimens.spaceTiny }) {
              ForEach(NUDGE_HOUR_IDS, (hour: number) => {
                FiveMinPickRow({
                  label: this.habitNudgeHourLabelOf(hour),
                  selected: hour === this.habitNudgeHour,
                  radioValue: `${hour}`,
                  radioGroup: 'mine-habit-hour',
                  onPick: (): void => {
                    this.setHabitNudgeHour(hour);
                  }
                })
              }, (hour: number) => `habit-hour-${hour}`)
            }
            .width('100%')
            .padding({ left: FiveMinDimens.padX, right: FiveMinDimens.padX, bottom: FiveMinDimens.spaceLg })
          }
          .width('100%')
          .constraintSize({ maxHeight: FiveMinDimens.sheetMaxH })
          .scrollBar(BarState.Off)
          .edgeEffect(EdgeEffect.Spring)
        } else if (this.dialog === 'habitNudgeDays') {
          Column({ space: FiveMinDimens.spaceTiny }) {
            ForEach(NUDGE_DAY_IDS, (id: string) => {
              FiveMinPickRow({
                label: this.habitNudgeDaysLabelOf(id),
                selected: id === this.habitNudgeDays,
                radioValue: id,
                radioGroup: 'mine-habit-days',
                onPick: (): void => {
                  this.setHabitNudgeDays(id);
                }
              })
            }, (id: string) => `habit-days-${id}`)
          }
          .width('100%')
          .padding({ left: FiveMinDimens.padX, right: FiveMinDimens.padX, bottom: FiveMinDimens.spaceLg })
        } else if (this.dialog === 'quietStart' || this.dialog === 'quietEnd') {
          Scroll() {
            Column({ space: FiveMinDimens.spaceTiny }) {
              ForEach(QUIET_HOUR_IDS, (hour: number) => {
                FiveMinPickRow({
                  label: this.habitNudgeHourLabelOf(hour),
                  selected: hour === (this.dialog === 'quietStart' ? this.focusQuietStart : this.focusQuietEnd),
                  radioValue: `${hour}`,
                  radioGroup: this.dialog === 'quietStart' ? 'mine-quiet-start' : 'mine-quiet-end',
                  onPick: (): void => {
                    if (this.dialog === 'quietStart') {
                      this.setFocusQuietStartHour(hour);
                    } else {
                      this.setFocusQuietEndHour(hour);
                    }
                  }
                })
              }, (hour: number) => `quiet-hour-${hour}-${this.dialog}`)
            }
            .width('100%')
            .padding({ left: FiveMinDimens.padX, right: FiveMinDimens.padX, bottom: FiveMinDimens.spaceLg })
          }
          .width('100%')
          .constraintSize({ maxHeight: FiveMinDimens.sheetMaxH })
          .scrollBar(BarState.Off)
          .edgeEffect(EdgeEffect.Spring)
        } else if (this.dialog === 'customScenes') {
          this.CustomScenesPane()
        } else if (this.dialog === 'sceneEditor') {
          this.SceneEditorPane()
        } else if (this.dialog === 'cardGuide') {
          Column({ space: FiveMinDimens.spaceMd }) {
            Text(this.t('liveViewCardGuideBody'))
              .fontSize(FiveMinType.body)
              .fontColor($r('app.color.muted'))
              .width('100%')
              .lineHeight(22)
          }
          .width('100%')
          .padding({ left: FiveMinDimens.padX, right: FiveMinDimens.padX, bottom: FiveMinDimens.spaceLg, top: FiveMinDimens.spaceXs })
        } else if (this.dialog === 'feedback') {
          Column({ space: FiveMinDimens.spaceMd }) {
            Text(this.t('feedbackBody'))
              .fontSize(FiveMinType.body)
              .fontColor($r('app.color.muted'))
              .width('100%')
              .lineHeight(22)
            Text(this.t('feedbackEmail'))
              .fontSize(FiveMinType.body)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.ink'))
              .width('100%')
            Button(this.t('copyEmailLabel'))
              .type(ButtonType.Normal)
              .width('100%')
              .height(FiveMinDimens.controlH)
              .fontSize(FiveMinType.bodyLg)
              .fontWeight(FontWeight.Medium)
              .fontColor(Color.White)
              .backgroundColor($r('app.color.brand'))
              .borderRadius(FiveMinDimens.radiusSm)
              .stateEffect(true)
              .onClick(() => this.copyFeedbackEmail())
          }
          .width('100%')
          .padding({ left: FiveMinDimens.padX, right: FiveMinDimens.padX, bottom: FiveMinDimens.spaceLg, top: FiveMinDimens.spaceXs })
        } else if (this.dialog === 'update') {
          Column({ space: FiveMinDimens.spaceMd }) {
            Text(this.updateAvailableMessage())
              .fontSize(FiveMinType.body)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.ink'))
              .width('100%')
              .textAlign(TextAlign.Center)
              .lineHeight(22)
            Row({ space: FiveMinDimens.spaceXs }) {
              Button(this.t('cancelLabel'))
                .type(ButtonType.Normal)
                .layoutWeight(1)
                .height(FiveMinDimens.controlH)
                .fontSize(FiveMinType.body)
                .fontWeight(FontWeight.Medium)
                .fontColor($r('app.color.muted'))
                .backgroundColor($r('app.color.ghost_bg'))
                .borderRadius(FiveMinDimens.radiusSm)
                .stateEffect(true)
                .onClick(() => this.closeUpdateDialog())
              Button(this.t('softwareUpdateAction'))
                .type(ButtonType.Normal)
                .layoutWeight(1)
                .height(FiveMinDimens.controlH)
                .fontSize(FiveMinType.body)
                .fontWeight(FontWeight.Medium)
                .fontColor(Color.White)
                .backgroundColor($r('app.color.brand'))
                .borderRadius(FiveMinDimens.radiusSm)
                .stateEffect(true)
                .onClick(() => this.confirmSoftwareUpdate())
            }
            .width('100%')
          }
          .width('100%')
          .padding({ left: FiveMinDimens.padX, right: FiveMinDimens.padX, bottom: FiveMinDimens.spaceLg, top: FiveMinDimens.spaceXs })
        }
      }
      .width('100%')
      .backgroundColor($r('app.color.surface'))
      .borderRadius(HarmonySheetRadius)
      .padding({ bottom: FiveMinDimens.sheetSafeBottom })
      .clip(true)
    }
    .width('100%')
    .height('100%')
  }

  @Builder
  ScenePacksBlock() {
    Column({ space: FiveMinDimens.spaceXs }) {
      Text(this.t('scenePackSection'))
        .fontSize(FiveMinType.body)
        .fontFamily(FiveMinFont.semiBold)
        .fontWeight(FontWeight.Medium)
        .fontColor($r('app.color.ink'))
        .width('100%')
      Text(this.t('scenePackHint'))
        .fontSize(FiveMinType.caption)
        .fontColor($r('app.color.muted'))
        .width('100%')
        .margin({ bottom: FiveMinDimens.spaceTiny })
      ForEach(SCENE_PACKS, (pack: ScenePack) => {
        Button(`${this.t('scenePackApply')} · ${this.t(pack.labelKey)}`)
          .type(ButtonType.Normal)
          .width('100%')
          .height(FiveMinDimens.secondaryControlH)
          .fontSize(FiveMinType.body)
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.brand_strong'))
          .backgroundColor($r('app.color.brand_soft'))
          .borderRadius(FiveMinDimens.radiusSm)
          .stateEffect(true)
          .enabled(this.customScenes.length < CustomScene.MAX_COUNT)
          .opacity(this.customScenes.length >= CustomScene.MAX_COUNT ? 0.45 : 1)
          .onClick(() => {
            void this.applyScenePackFromUi(pack.id);
          })
      }, (pack: ScenePack) => `pack-${pack.id}-${this.uiTick}`)
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  CustomScenesPane() {
    Scroll() {
      Column({ space: FiveMinDimens.spaceSm }) {
        this.ScenePacksBlock()

        Divider().color($r('app.color.line')).margin({ top: FiveMinDimens.spaceTiny, bottom: FiveMinDimens.spaceTiny })

        if (this.customScenes.length === 0) {
          Text(this.t('customScenesEmptyHint'))
            .fontSize(FiveMinType.body)
            .fontColor($r('app.color.muted'))
            .textAlign(TextAlign.Center)
            .width('100%')
            .padding({ left: FiveMinDimens.spaceXs, right: FiveMinDimens.spaceXs, top: FiveMinDimens.spaceXs })
          Button(this.t('customSceneAdd'))
            .type(ButtonType.Normal)
            .width('100%')
            .height(FiveMinDimens.controlH)
            .fontSize(FiveMinType.bodyLg)
            .fontWeight(FontWeight.Medium)
            .fontColor(Color.White)
            .backgroundColor($r('app.color.brand'))
            .borderRadius(FiveMinDimens.radiusSm)
            .stateEffect(true)
            .onClick(() => this.openSceneEditor(''))
        } else {
          ForEach(this.customScenes, (scene: CustomScene) => {
            Row({ space: FiveMinDimens.spaceXs }) {
              Column({ space: FiveMinDimens.spaceTiny }) {
                Text(this.catalog.localizeStoredSceneName(scene.name, this.locale))
                  .fontSize(FiveMinType.body)
                  .fontWeight(FontWeight.Medium)
                  .fontColor($r('app.color.ink'))
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                  .width('100%')
                Text(`${scene.min} ${this.t('customUnit')}`)
                  .fontSize(FiveMinType.section)
                  .fontColor($r('app.color.muted'))
                  .width('100%')
              }
              .layoutWeight(1)
              .alignItems(HorizontalAlign.Start)
              .onClick(() => this.openSceneEditor(scene.id))

              Button(this.t('customSceneUse'))
                .type(ButtonType.Normal)
                .fontSize(FiveMinType.section)
                .fontWeight(FontWeight.Medium)
                .fontColor($r('app.color.brand_strong'))
                .backgroundColor($r('app.color.brand_soft'))
                .borderRadius(FiveMinDimens.radiusSm)
                .height(FiveMinDimens.secondaryControlH)
                .padding({ left: FiveMinDimens.spaceXs, right: FiveMinDimens.spaceXs })
                .onClick(() => this.useCustomScene(scene.id))

              Button() {
                SymbolGlyph($r('sys.symbol.xmark'))
                  .fontSize(FiveMinType.body)
                  .fontColor([$r('app.color.muted')])
              }
                .type(ButtonType.Circle)
                .backgroundColor($r('app.color.ghost_bg'))
                .width(FiveMinDimens.secondaryControlH)
                .height(FiveMinDimens.secondaryControlH)
                .accessibilityText(this.t('historyDelete'))
                .onClick(() => this.deleteCustomScene(scene.id))
            }
            .width('100%')
            .padding({ left: FiveMinDimens.spaceTiny, right: 0, top: FiveMinDimens.padBody, bottom: FiveMinDimens.padBody })

            Divider().color($r('app.color.line'))
          }, (scene: CustomScene) => `scene-${scene.id}-${this.uiTick}`)
        }
      }
      .width('100%')
      .padding({
        left: FiveMinDimens.padX,
        right: FiveMinDimens.padX,
        bottom: FiveMinDimens.sheetSafeBottom,
        top: FiveMinDimens.padBody
      })
      .alignItems(HorizontalAlign.Start)
    }
    .width('100%')
    .constraintSize({ maxHeight: FiveMinDimens.customScenesMaxH })
    .scrollBar(BarState.Off)
    .edgeEffect(EdgeEffect.Spring)
  }

  @Builder
  SceneEditorPane() {
    Column({ space: FiveMinDimens.spaceMd }) {
      Column({ space: FiveMinDimens.spaceXs }) {
        Text(this.t('customSceneNameLabel'))
          .fontSize(FiveMinType.section)
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.muted'))
          .width('100%')
        TextInput({
          text: this.editorName,
          placeholder: this.t('customSceneNamePlaceholder')
        })
          .width('100%')
          .height(FiveMinDimens.fieldH)
          .fontSize(FiveMinType.body)
          .fontColor($r('app.color.ink'))
          .padding({ left: FiveMinDimens.padBody, right: FiveMinDimens.padBody })
          .backgroundColor($r('app.color.surface'))
          .border({ width: 1, color: $r('app.color.line') })
          .borderRadius(FiveMinDimens.radiusSm)
          .maxLength(CustomScene.MAX_NAME_LENGTH)
          .onChange((v: string) => {
            this.editorName = v;
          })
      }
      .width('100%')

      Column({ space: FiveMinDimens.spaceXs }) {
        Text(this.t('customMinutesLabel'))
          .fontSize(FiveMinType.section)
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.muted'))
          .width('100%')

        Row({ space: FiveMinDimens.spaceXs }) {
          Button('−')
            .type(ButtonType.Normal)
            .width(FiveMinDimens.controlH)
            .height(FiveMinDimens.controlH)
            .fontSize(FiveMinType.pageTitle)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.ink'))
            .backgroundColor($r('app.color.ghost_bg'))
            .border({ width: 1, color: $r('app.color.line') })
            .borderRadius(FiveMinDimens.radiusSm)
            .stateEffect(true)
            .onClick(() => this.stepEditorMinutes(-1))

          TextInput({ text: this.editorMinutes })
            .layoutWeight(1)
            .height(FiveMinDimens.fieldH)
            .fontSize(FiveMinType.pageTitle)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.ink'))
            .textAlign(TextAlign.Center)
            .type(InputType.Number)
            .backgroundColor($r('app.color.surface'))
            .border({ width: 1, color: $r('app.color.line') })
            .borderRadius(FiveMinDimens.radiusSm)
            .onChange((v: string) => {
              this.editorMinutes = v;
            })

          Button('+')
            .type(ButtonType.Normal)
            .width(FiveMinDimens.controlH)
            .height(FiveMinDimens.controlH)
            .fontSize(FiveMinType.pageTitle)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.ink'))
            .backgroundColor($r('app.color.ghost_bg'))
            .border({ width: 1, color: $r('app.color.line') })
            .borderRadius(FiveMinDimens.radiusSm)
            .stateEffect(true)
            .onClick(() => this.stepEditorMinutes(1))
        }
        .width('100%')
        .alignItems(VerticalAlign.Center)
      }
      .width('100%')

      Row({ space: FiveMinDimens.spaceXs }) {
        ForEach(QUICK_MINS, (min: number) => {
          Button(`${min}`)
            .type(ButtonType.Normal)
            .layoutWeight(1)
            .height(FiveMinDimens.rowH)
            .fontSize(FiveMinType.body)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.brand_strong'))
            .backgroundColor($r('app.color.brand_soft'))
            .borderRadius(FiveMinDimens.radiusSm)
            .stateEffect(true)
            .onClick(() => {
              this.editorMinutes = `${min}`;
            })
        }, (min: number) => `q-${min}`)
      }
      .width('100%')

      Button(this.t('confirmLabel'))
        .type(ButtonType.Normal)
        .width('100%')
        .height(FiveMinDimens.controlH)
        .fontSize(FiveMinType.bodyLg)
        .fontWeight(FontWeight.Medium)
        .fontColor(Color.White)
        .backgroundColor($r('app.color.brand'))
        .borderRadius(FiveMinDimens.radius)
        .enabled(this.canSaveEditor())
        .opacity(this.canSaveEditor() ? 1 : 0.55)
        .stateEffect(true)
        .onClick(() => {
          if (this.canSaveEditor()) {
            this.saveSceneEditor();
          }
        })
    }
    .width('100%')
    .padding({ left: FiveMinDimens.padX, right: FiveMinDimens.padX, bottom: FiveMinDimens.spaceLg, top: FiveMinDimens.spaceXs })
  }

  private dialogTitle(): string {
    if (this.dialog === 'lang') {
      return this.t('langLabel');
    }
    if (this.dialog === 'sound') {
      return this.t('ambientLabel');
    }
    if (this.dialog === 'storage') {
      return this.t('storageModeLabel');
    }
    if (this.dialog === 'ritual') {
      return this.t('standRitualLabel');
    }
    if (this.dialog === 'alertProfile') {
      return this.t('alertProfileLabel');
    }
    if (this.dialog === 'habitNudgeHour') {
      return this.t('nudgeHourLabel');
    }
    if (this.dialog === 'habitNudgeDays') {
      return this.t('nudgeDaysLabel');
    }
    if (this.dialog === 'quietStart') {
      return this.t('focusQuietStart');
    }
    if (this.dialog === 'quietEnd') {
      return this.t('focusQuietEnd');
    }
    if (this.dialog === 'customScenes') {
      return this.t('customScenesLabel');
    }
    if (this.dialog === 'sceneEditor') {
      return this.editorId.length > 0 ? this.t('customSceneEdit') : this.t('customSceneAdd');
    }
    if (this.dialog === 'cardGuide') {
      return this.t('liveViewCardGuideTitle');
    }
    if (this.dialog === 'feedback') {
      return this.t('feedbackLabel');
    }
    if (this.dialog === 'update') {
      return this.t('softwareUpdateLabel');
    }
    return '';
  }

  private updateAvailableMessage(): string {
    const vars: Record<string, string> = {};
    vars['n'] = this.pendingUpdateName;
    return this.t('softwareUpdateAvailable', vars);
  }
}
