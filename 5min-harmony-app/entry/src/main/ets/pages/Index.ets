import { common } from '@kit.AbilityKit';
import { window, router } from '@kit.ArkUI';
import { SharedCatalog, SceneItem, SceneGroup } from '../common/SharedCatalog';
import { PrefsStore, CustomScene } from '../common/PrefsStore';
import { HistoryStore } from '../common/HistoryStore';
import { CloudSync } from '../common/CloudSync';
import { SceneRanker, SessionRef } from '../common/SceneRanker';
import { LocaleSceneProfiles } from '../common/LocaleSceneProfiles';
import { resolveLocale } from '../common/I18n';
import { normalizeAppLocale } from '../common/AppLocales';
import { openExternalUrl } from '../common/OpenUrl';
import {
  RITUAL_BASIC,
  resolveFinishAlerts,
  resolveRitualPack,
  FinishAlertFlags
} from '../common/P0Features';
import { TimerState, formatMs, phaseOf } from '../timer/TimerState';
import { FinishAlerter } from '../alert/FinishAlerter';
import { AmbientPlayer } from '../alert/AmbientPlayer';
import {
  ensureNotificationPermission,
  showFinishNotification,
  showFinishDialog,
  scheduleFinishReminder,
  cancelFinishReminder,
  scheduleHabitNudge,
  cancelHabitNudge
} from '../notify/FinishNotifier';
import { DigitalWatchTime } from '../ui/DigitalWatch';
import { RecordsTab } from '../ui/RecordsTab';
import { MineTab } from '../ui/MineTab';
import { FiveMinDimens, FiveMinFont, FiveMinType } from '../common/FiveMinDimens';
import { HarmonyChrome, HarmonySheetHandle, HarmonySheetRadius } from '../common/HarmonyChrome';
import { FiveMinPickRow, FiveMinSectionTitle, FiveMinSheetClose } from '../ui/FiveMinUi';
import { WidgetGlance } from '../common/WidgetGlance';
import { TimerLiveSnapshot, TimerLiveView } from '../common/TimerLiveView';
import {
  dayKeyNow,
  shouldShowInAppNudge,
  canRecoverStreakToday,
  dailyTipForToday,
  DailyTip,
  effectiveNudgeHour
} from '../common/RetentionFeatures';
import { i18n } from '@kit.LocalizationKit';
import BuildProfile from 'BuildProfile';

const PRIVACY_URL = 'https://5min.chat/privacy.html';
const TERMS_URL = 'https://5min.chat/terms.html';

@Component
struct DialRing {
  @Prop progress: number = 1;
  @Prop ringColor: string = '#2F9A68';
  @Prop trackColor: string = '#CFE0D6';
  private settings: RenderingContextSettings = new RenderingContextSettings(true);
  private ctx: CanvasRenderingContext2D = new CanvasRenderingContext2D(this.settings);

  @Watch('onChange') @Prop syncKey: string = '';

  onChange(): void {
    this.draw();
  }

  draw(): void {
    const w = this.ctx.width;
    const h = this.ctx.height;
    if (w <= 0 || h <= 0) {
      return;
    }
    const size = Math.min(w, h);
    const stroke = size * (8.5 / 120);
    const cx = w / 2;
    const cy = h / 2;
    const r = size / 2 - stroke / 2;
    this.ctx.clearRect(0, 0, w, h);

    this.ctx.lineWidth = stroke;
    this.ctx.lineCap = 'round';

    this.ctx.strokeStyle = this.trackColor;
    this.ctx.beginPath();
    this.ctx.arc(cx, cy, r, 0, Math.PI * 2);
    this.ctx.stroke();

    const sweep = Math.max(0, Math.min(1, this.progress)) * Math.PI * 2;
    if (sweep > 0.001) {
      this.ctx.strokeStyle = this.ringColor;
      this.ctx.beginPath();
      // Canvas arc: 0 is 3 o'clock; Android starts at -90° (12 o'clock)
      this.ctx.arc(cx, cy, r, -Math.PI / 2, -Math.PI / 2 + sweep, false);
      this.ctx.stroke();
    }
  }

  build() {
    Canvas(this.ctx)
      .width('100%')
      .height('100%')
      .onReady(() => {
        this.draw();
      })
  }
}

@Entry
@Component
struct Index {
  @State ready: boolean = false;
  @State locale: string = 'zh-CN';
  @State clock: string = '05:00';
  @State status: string = '';
  @State brandTitle: string = '';
  @State statsText: string = '';
  /** Mirrored from TimerState so today's session count re-renders under ArkUI. */
  @State statsCountText: string = '0';
  @State statsMinutesText: string = '0';
  @State statsEmpty: boolean = true;
  @State startLabel: string = '';
  @State sceneLabel: string = '';
  @State scenePlaceholder: boolean = true;
  /** Mirrored from TimerState so chip / picker selection re-renders under ArkUI. */
  @State activeSceneId: string = '';
  @State progress: number = 1;
  @State ringColor: string = '#2F9A68';
  @State timeColor: string = '#1F2A24';
  @State statusColor: string = '#5F6F66';
  @State bgColor: string = '#EEF6F1';
  /** Idle/running matches Records/Mine & other platforms: bg → bg2 → bgBottom */
  @State bgGradient: Array<[string, number]> = [['#EEF6F1', 0], ['#F2F5F3', 0.48], ['#F4F8F5', 1]];
  @State running: boolean = false;
  @State resetEnabled: boolean = false;
  @State setupEnabled: boolean = true;
  @State showScenes: boolean = false;
  @State pageW: number = 360;
  @State pageH: number = 720;
  @StorageLink('appAmbient') @Watch('onAmbientLink') ambient: string = 'off';
  @StorageLink('appFinishTone') finishTone: boolean = true;
  @StorageLink('appFinishVibrate') finishVibrate: boolean = true;
  @StorageLink('appFinishNotify') finishNotify: boolean = true;
  @StorageLink('appLocale') @Watch('onLocaleLink') linkedLocale: string = 'zh-CN';
  @StorageLink('appDark') @Watch('onDarkLink') appDark: boolean = false;
  @StorageLink('sheetRecordsOpen') sheetRecordsOpen: boolean = false;
  @StorageLink('sheetMineOpen') sheetMineOpen: boolean = false;
  /** Bumped by EntryAbility onNewWant / form router so warm deep links apply. */
  @StorageLink('FIVEMIN_BOOT_EPOCH') @Watch('onBootEpoch') bootEpoch: number = 0;
  @StorageLink('appShowSceneNames') @Watch('onShowSceneLink') showSceneNames: boolean = false;
  @State groups: SceneGroup[] = [];
  @State scenes: SceneItem[] = [];
  @State customScenes: CustomScene[] = [];
  @State suggestedSceneIds: string[] = [];
  @State chipSceneIds: string[] = [];
  @State dialKey: string = '1';
  @State privacyAccepted: boolean = false;
  @State privacyReady: boolean = false;
  @State privacyChecked: boolean = false;
  @State currentTab: number = 1;
  @State recordsEpoch: number = 0;
  @State localeTick: number = 0;
  @State showIgnore: boolean = false;
  @State finishDialogOpen: boolean = false;
  @State showRitual: boolean = false;
  @State ritualUp: boolean = false;
  @State ritualStretch: boolean = false;
  @State ritualLeave: boolean = false;
  @State ritualTitleKey: string = 'standRitualTitle';
  @State ritualStep1Key: string = 'standRitualStepUp';
  @State ritualStep2Key: string = 'standRitualStepStretch';
  @State ritualStep3Key: string = 'standRitualStepLeave';
  @State showNudgeBanner: boolean = false;
  @State streakDays: number = 0;
  @State showStreakRecover: boolean = false;
  @State dailyTipSlug: string = '';
  @State dailyTipTitleKey: string = '';

  private catalog: SharedCatalog = new SharedCatalog();
  private prefs: PrefsStore = new PrefsStore();
  /** Memoized picker rows — rebuilt in refreshPickerGroups, not on every ForEach pass. */
  private scenesByGroupCache: Map<string, SceneItem[]> = new Map();
  private history: HistoryStore = new HistoryStore();
  private cloud: CloudSync | null = null;
  private state: TimerState = new TimerState();
  private tickId: number = -1;
  private finishedHandled: boolean = false;
  private lastRecordedSessionId: number = 0;
  @State inOvertime: boolean = false;
  private overtimeMs: number = 0;
  private overtimeAt: number = 0;
  private context: common.UIAbilityContext | null = null;
  /** Avoid redundant @State writes on 250ms ticks */
  private lastTickClock: string = '';
  private lastTickPhase: string = '';
  private lastTickProgressBucket: number = -1;
  /** Throttle service-widget glance updates while the timer is running. */
  private lastGlancePublishAt: number = 0;
  /** Explicit pause flag so remain == total after an immediate pause still counts as paused. */
  private timerPaused: boolean = false;

  aboutToAppear(): void {
    // ArkTS forbids `instanceof` on namespace types; cast host Context instead.
    const host = this.getUIContext().getHostContext();
    this.context = host ? host as common.UIAbilityContext : null;
    AppStorage.setOrCreate('appTabIndex', this.currentTab);
    AppStorage.setOrCreate('sheetRecordsOpen', false);
    AppStorage.setOrCreate('sheetMineOpen', false);
    this.bootstrap();
  }

  onPageShow(): void {
    this.consumeAppLink();
    this.reloadCustomScenes().then(async () => {
      this.consumePendingScene();
      await this.consumeBootScene();
      await this.refreshTodayStats();
      await this.refreshRetentionUi();
      await this.syncLiveView();
    });
  }

  aboutToDisappear(): void {
    this.stopTicker();
    this.setKeepScreenOn(false);
    FinishAlerter.stop();
    void this.persistTimerSession();
  }

  /** Only keep the screen on while countdown is running (battery / thermal). */
  private setKeepScreenOn(on: boolean): void {
    if (!this.context) {
      return;
    }
    window.getLastWindow(this.context).then((win: window.Window) => {
      win.setWindowKeepScreenOn(on);
    }).catch(() => {
    });
  }

  async bootstrap(): Promise<void> {
    if (!this.context) {
      return;
    }
    await this.prefs.init(this.context);
    await this.history.init(this.context);
    this.cloud = new CloudSync(this.prefs, this.history);
    this.catalog = await SharedCatalog.load(this.context);
    await LocaleSceneProfiles.load(this.context);
    this.scenes = this.catalog.scenes;

    const saved = await this.prefs.getLocale();
    const systemTags: string[] = [];
    try {
      systemTags.push(i18n.System.getSystemLanguage());
    } catch (_) {
    }
    this.locale = normalizeAppLocale(resolveLocale(this.catalog, saved, systemTags), 'zh-CN');
    if (!saved || saved !== this.locale) {
      await this.prefs.setLocale(this.locale);
    }
    this.ambient = await this.prefs.getAmbient();
    AppStorage.setOrCreate('appLocale', this.locale);
    AppStorage.setOrCreate('appAmbient', this.ambient);
    this.finishTone = await this.prefs.getFinishTone();
    this.finishVibrate = await this.prefs.getFinishVibrate();
    this.finishNotify = await this.prefs.getFinishNotify();
    AppStorage.setOrCreate('appFinishTone', this.finishTone);
    AppStorage.setOrCreate('appFinishVibrate', this.finishVibrate);
    AppStorage.setOrCreate('appFinishNotify', this.finishNotify);
    this.showSceneNames = await this.prefs.getShowSceneOnSurfaces();
    AppStorage.setOrCreate('appShowSceneNames', this.showSceneNames);
    this.linkedLocale = this.locale;
    this.localeTick = this.localeTick + 1;
    const custom = await this.prefs.getCustomMin(this.catalog.defaultMin);
    this.customScenes = await this.prefs.getCustomScenes();
    await this.migrateLegacyCustomMinIfNeeded();
    this.customScenes = await this.prefs.getCustomScenes();
    await this.refreshSuggested();
    const toilet = this.scenes.find((s) => s.id === 'toilet');
    const customMatch = this.customScenes.find((s) => s.min === custom);
    if (toilet && custom === toilet.min) {
      await this.setPreset(toilet.min, 'toilet');
    } else if (customMatch) {
      await this.setPreset(customMatch.min, customMatch.id);
    } else {
      await this.setPreset(custom, '');
    }
    await this.restoreTimerSession();
    await this.refreshTodayStats();
    this.privacyAccepted = await this.prefs.isPrivacyAccepted();
    this.privacyReady = true;
    this.ready = true;
    this.refreshUi();
    this.consumeAppLink();
    await this.consumeBootScene();
    await this.refreshRetentionUi();
    await this.resyncHabitNudgeFromPrefs();
    if (this.ambient !== 'off') {
      await AmbientPlayer.setMode(this.ambient);
    }
    await this.applyStoreScreenshotSceneIfNeeded();
    await this.syncCloudOnLaunchIfNeeded();
  }

  /** App Linking / cold start: switch to home timer tab. */
  private consumeAppLink(): void {
    const link = AppStorage.get('FIVEMIN_APP_LINK') as string;
    if (!link) {
      return;
    }
    AppStorage.delete('FIVEMIN_APP_LINK');
    this.currentTab = 1;
    AppStorage.setOrCreate('appTabIndex', 1);
  }

  /**
   * Apply ?scene= / Want scene + optional start=1 / pause=1 (web query param parity).
   * Scene is selected when idle; start/pause deferred until privacy + ready.
   * Also handles warm App Linking / form-card router via FIVEMIN_BOOT_EPOCH.
   */
  private async consumeBootScene(): Promise<void> {
    const sceneId = AppStorage.get('FIVEMIN_BOOT_SCENE') as string;
    const startFlag = AppStorage.get('FIVEMIN_BOOT_START') as string;
    const pauseFlag = AppStorage.get('FIVEMIN_BOOT_PAUSE') as string;
    if (sceneId) {
      AppStorage.delete('FIVEMIN_BOOT_SCENE');
    }
    if (startFlag) {
      AppStorage.delete('FIVEMIN_BOOT_START');
    }
    if (pauseFlag) {
      AppStorage.delete('FIVEMIN_BOOT_PAUSE');
    }
    if (!this.ready || !this.privacyAccepted) {
      if (sceneId) {
        AppStorage.setOrCreate('FIVEMIN_BOOT_SCENE', sceneId);
      }
      if (startFlag === '1') {
        AppStorage.setOrCreate('FIVEMIN_BOOT_START', '1');
      }
      if (pauseFlag === '1') {
        AppStorage.setOrCreate('FIVEMIN_BOOT_PAUSE', '1');
      }
      return;
    }
    if (!sceneId && startFlag !== '1' && pauseFlag !== '1') {
      return;
    }
    this.currentTab = 1;
    AppStorage.setOrCreate('appTabIndex', 1);
    if (pauseFlag === '1') {
      if (this.state.running) {
        await this.pause();
      }
      return;
    }
    if (startFlag === '1' && this.isTimerPaused()) {
      await this.start();
      return;
    }
    if (sceneId && sceneId.length > 0 && !this.state.running && !this.isTimerPaused()) {
      await this.selectScene(sceneId);
    }
    if (startFlag === '1' && !this.state.running && !this.state.finished) {
      await this.start();
    }
  }

  /** Warm App Linking / form router: EntryAbility bumps epoch; consume pending Want. */
  onBootEpoch(): void {
    void this.consumeBootScene();
  }

  /** Rebuild habit nudge reminder from prefs (after launch / locale change). */
  private async resyncHabitNudgeFromPrefs(): Promise<void> {
    const enabled = await this.prefs.getNudgeEnabled();
    const prevId = await this.prefs.getHabitNudgeReminderId();
    if (!enabled) {
      await cancelHabitNudge(prevId);
      await this.prefs.setHabitNudgeReminderId(-1);
      return;
    }
    if (this.context) {
      await ensureNotificationPermission(this.context);
    }
    const hour = await this.prefs.getNudgeHour();
    const days = await this.prefs.getNudgeDays();
    const quietOn = await this.prefs.getFocusQuietEnabled();
    const quietStart = await this.prefs.getFocusQuietStart();
    const quietEnd = await this.prefs.getFocusQuietEnd();
    const id = await scheduleHabitNudge(
      effectiveNudgeHour(hour, quietOn, quietStart, quietEnd),
      days,
      this.t('nudgeNotifTitle'),
      this.t('nudgeNotifBody'),
      prevId
    );
    await this.prefs.setHabitNudgeReminderId(id);
  }

  private async refreshRetentionUi(): Promise<void> {
    if (!this.ready) {
      return;
    }
    const streak = await this.history.streakDays();
    this.streakDays = streak;
    const hist = await this.history.getHistory();
    this.showStreakRecover = canRecoverStreakToday(hist) && !this.state.running;
    const hit = await this.prefs.consumeNewMilestone(streak);
    if (hit > 0) {
      const vars: Record<string, string> = {};
      vars['n'] = `${hit}`;
      try {
        this.getUIContext().getPromptAction().showToast({
          message: this.t('milestoneToast', vars),
          duration: 3200
        });
      } catch (_) {
      }
    }
    const enabled = await this.prefs.getNudgeEnabled();
    const hour = await this.prefs.getNudgeHour();
    const days = await this.prefs.getNudgeDays();
    const quietOn = await this.prefs.getFocusQuietEnabled();
    const quietStart = await this.prefs.getFocusQuietStart();
    const quietEnd = await this.prefs.getFocusQuietEnd();
    const dismissed = await this.prefs.getNudgeBannerDismissDay();
    const today = dayKeyNow();
    const show = shouldShowInAppNudge(
      enabled, hour, days, this.state.statsCount, undefined, quietOn, quietStart, quietEnd
    ) && dismissed !== today;
    this.showNudgeBanner = show && !this.state.running;
    const tip: DailyTip = dailyTipForToday();
    this.dailyTipSlug = tip.slug;
    this.dailyTipTitleKey = tip.titleKey;
  }

  private openDailyTip(): void {
    if (!this.dailyTipSlug) {
      return;
    }
    router.pushUrl({
      url: 'ui/KnowledgeDetail',
      params: { slug: this.dailyTipSlug }
    });
  }

  private async dismissNudgeBanner(): Promise<void> {
    this.showNudgeBanner = false;
    await this.prefs.setNudgeBannerDismissDay(dayKeyNow());
  }

  private async startFromNudgeBanner(): Promise<void> {
    await this.dismissNudgeBanner();
    if (!this.state.running && !this.state.finished) {
      await this.start();
    }
  }

  /**
   * Debug-only store marketing scenes via Want FIVEMIN_SCREENSHOT=home|running|done.
   * Release builds ignore the param (no privacy bypass / no history write).
   */
  private async applyStoreScreenshotSceneIfNeeded(): Promise<void> {
    const scene = AppStorage.get('FIVEMIN_SCREENSHOT') as string;
    if (!scene) {
      return;
    }
    AppStorage.delete('FIVEMIN_SCREENSHOT');
    if (!BuildProfile.DEBUG) {
      return;
    }
    // In-memory only — do not persist privacyAccepted from IPC.
    this.privacyAccepted = true;
    this.privacyReady = true;
    this.currentTab = 1;
    AppStorage.setOrCreate('appTabIndex', 1);
    await this.setPreset(5, 'toilet');
    this.refreshUi();
    if (scene === 'home' || scene === 'idle') {
      return;
    }
    await new Promise<void>((resolve) => setTimeout(resolve, 400));
    if (scene === 'running') {
      this.state.remainMs = 3 * 60 * 1000 + 42 * 1000;
      this.state.endAt = Date.now() + this.state.remainMs;
      this.state.running = true;
      this.state.finished = false;
      this.finishedHandled = false;
      this.startTicker();
      this.setKeepScreenOn(true);
      this.refreshUi();
      return;
    }
    if (scene === 'warn') {
      this.state.remainMs = 42 * 1000;
      this.state.endAt = Date.now() + this.state.remainMs;
      this.state.running = true;
      this.state.finished = false;
      this.finishedHandled = false;
      this.startTicker();
      this.setKeepScreenOn(true);
      this.refreshUi();
      return;
    }
    if (scene === 'done') {
      this.finishedHandled = true;
      this.stopTicker();
      await FinishAlerter.stop();
      this.state.remainMs = 0;
      this.state.running = false;
      this.state.finished = true;
      this.state.phase = 'done';
      this.inOvertime = true;
      this.overtimeAt = Date.now() - 12_000;
      this.overtimeMs = 12_000;
      // Fake id only — never write marketing scenes into durable history.
      this.lastRecordedSessionId = -1;
      this.state.statsCount = Math.max(1, this.state.statsCount);
      this.state.statsMs = Math.max(this.state.totalMs, this.state.statsMs);
      this.refreshUi();
    }
  }

  /** Pull/push cloud snapshot when storageMode is cloud (matches Android app start). */
  private async syncCloudOnLaunchIfNeeded(): Promise<void> {
    if (!this.cloud || !(await this.cloud.isCloud())) {
      return;
    }
    CloudSync.runAsync(async () => {
      if (!this.cloud) {
        return;
      }
      await this.cloud.syncNow();
      const nextLocale = normalizeAppLocale(await this.prefs.getLocale(), 'zh-CN');
      if (nextLocale !== this.locale) {
        this.locale = nextLocale;
        this.linkedLocale = nextLocale;
        AppStorage.setOrCreate('appLocale', nextLocale);
        this.localeTick = this.localeTick + 1;
      }
      const amb = await this.prefs.getAmbient();
      this.ambient = amb;
      AppStorage.setOrCreate('appAmbient', amb);
      this.finishTone = await this.prefs.getFinishTone();
      this.finishVibrate = await this.prefs.getFinishVibrate();
      this.finishNotify = await this.prefs.getFinishNotify();
      AppStorage.setOrCreate('appFinishTone', this.finishTone);
      AppStorage.setOrCreate('appFinishVibrate', this.finishVibrate);
      AppStorage.setOrCreate('appFinishNotify', this.finishNotify);
      await this.reloadCustomScenes();
      await this.refreshTodayStats();
      await this.refreshSuggested();
      await this.refreshRetentionUi();
      await this.resyncHabitNudgeFromPrefs();
      this.recordsEpoch = this.recordsEpoch + 1;
      this.refreshUi();
    });
  }

  private async reloadCustomScenes(): Promise<void> {
    this.customScenes = await this.prefs.getCustomScenes();
    await this.refreshSuggested();
    if (this.ready) {
      this.refreshUi();
    }
  }

  private async refreshSuggested(): Promise<void> {
    const known: string[] = [];
    for (let i = 0; i < this.scenes.length; i++) {
      known.push(this.scenes[i].id);
    }
    for (let i = 0; i < this.customScenes.length; i++) {
      known.push(this.customScenes[i].id);
    }
    const history = await this.history.getHistory();
    const sessions: SessionRef[] = [];
    for (let i = 0; i < history.length; i++) {
      sessions.push(new SessionRef(history[i].sceneId, history[i].at));
    }
    const profile = LocaleSceneProfiles.resolve(this.locale);
    const ranked = SceneRanker.rank(sessions, known);
    this.suggestedSceneIds = LocaleSceneProfiles.mergePinnedSuggested(
      ranked, profile.pin, known, SceneRanker.TOP_N, profile.hideScenes
    ).filter((id: string) => this.sceneItemForId(id, SceneRanker.GROUP_ID) !== null);
    this.chipSceneIds = this.suggestedSceneIds.slice(0, SceneRanker.CHIP_N);
    this.refreshPickerGroups();
  }

  private refreshPickerGroups(): void {
    // Only keep groups that resolve to ≥1 scene — avoids blank headers / ForEach ghosts.
    const profile = LocaleSceneProfiles.resolve(this.locale);
    const byGroup = new Map<string, SceneItem[]>();
    const suggested: SceneItem[] = [];
    for (let i = 0; i < this.suggestedSceneIds.length; i++) {
      const item = this.sceneItemForId(this.suggestedSceneIds[i], SceneRanker.GROUP_ID);
      if (item) {
        suggested.push(item);
      }
    }
    if (suggested.length > 0) {
      byGroup.set(SceneRanker.GROUP_ID, suggested);
    }
    const custom: SceneItem[] = [];
    for (let i = 0; i < this.customScenes.length; i++) {
      const c = this.customScenes[i];
      // Skip customs already listed under 常用 so the picker does not show the same scene twice.
      if (this.suggestedSceneIds.indexOf(c.id) >= 0) {
        continue;
      }
      custom.push({
        id: c.id,
        min: c.min,
        group: CustomScene.GROUP_ID,
        labelKey: c.id,
        titleKey: c.id
      });
    }
    if (custom.length > 0) {
      byGroup.set(CustomScene.GROUP_ID, custom);
    }
    const ordered = LocaleSceneProfiles.orderGroups(this.catalog.groups, profile);
    for (let i = 0; i < ordered.length; i++) {
      const group = ordered[i];
      const items: SceneItem[] = [];
      for (let j = 0; j < this.scenes.length; j++) {
        const s = this.scenes[j];
        if (s.group === group.id && !LocaleSceneProfiles.isSceneHidden(s.id, profile)) {
          items.push(s);
        }
      }
      if (items.length > 0) {
        byGroup.set(group.id, items);
      }
    }
    this.scenesByGroupCache = byGroup;
    const groups: SceneGroup[] = [];
    if (byGroup.has(SceneRanker.GROUP_ID)) {
      groups.push({ id: SceneRanker.GROUP_ID, labelKey: SceneRanker.LABEL_KEY });
    }
    if (byGroup.has(CustomScene.GROUP_ID)) {
      groups.push({ id: CustomScene.GROUP_ID, labelKey: 'sceneGroupCustom' });
    }
    for (let i = 0; i < ordered.length; i++) {
      const group = ordered[i];
      if (byGroup.has(group.id)) {
        groups.push(group);
      }
    }
    this.groups = groups;
  }

  /** One-shot: turn the old single custom duration into a named scene. */
  private async migrateLegacyCustomMinIfNeeded(): Promise<void> {
    if (await this.prefs.isCustomScenesMigrated()) {
      return;
    }
    try {
      if (this.customScenes.length > 0) {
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

  onLocaleLink(): void {
    if (!this.ready) {
      return;
    }
    const next = normalizeAppLocale(this.linkedLocale, 'zh-CN');
    if (this.locale !== next) {
      this.locale = next;
      this.linkedLocale = next;
      this.localeTick = this.localeTick + 1;
      void this.refreshSuggested();
      void this.resyncHabitNudgeFromPrefs();
      void this.refreshRetentionUi();
      this.refreshUi();
      this.publishGlance(true);
    }
  }

  onShowSceneLink(): void {
    if (!this.ready) {
      return;
    }
    this.publishGlance(true);
  }

  onAmbientLink(): void {
    void AmbientPlayer.setMode(this.ambient);
  }

  onDarkLink(): void {
    if (this.ready) {
      this.applyPhaseColors(this.state.phase);
      this.dialKey = `${this.progress.toFixed(3)}|${this.state.phase}|${this.appDark ? 'd' : 'l'}`;
    }
  }

  onTabChange(index: number): void {
    this.currentTab = index;
    AppStorage.setOrCreate('appTabIndex', index);
    // Close home overlays; Records/Mine watch appTabIndex to dismiss their sheets.
    this.showScenes = false;
    if (index === 0) {
      this.recordsEpoch = this.recordsEpoch + 1;
    } else if (index === 1) {
      this.prefs.getFinishTone().then((v) => {
        this.finishTone = v;
      });
      this.prefs.getFinishVibrate().then((v) => {
        this.finishVibrate = v;
      });
      this.prefs.getFinishNotify().then((v) => {
        this.finishNotify = v;
      });
      void this.refreshRetentionUi();
      this.reloadCustomScenes().then(() => {
        this.consumePendingScene();
        this.refreshTodayStats();
      });
    }
  }

  private formatOvertime(ms: number): string {
    const totalSec = Math.max(0, Math.floor(ms / 1000));
    const m = Math.floor(totalSec / 60);
    const s = totalSec % 60;
    const ss = s < 10 ? `0${s}` : `${s}`;
    if (m > 0) {
      return `${m}:${ss}`;
    }
    return `0:${ss}`;
  }

  private async commitOvertimeToHistoryIfNeeded(): Promise<void> {
    if (!this.inOvertime || this.overtimeMs <= 0 || this.lastRecordedSessionId <= 0) {
      return;
    }
    const ot = this.overtimeMs;
    const elapsed = this.state.totalMs + this.overtimeMs;
    await this.history.updateSessionElapsed(this.lastRecordedSessionId, elapsed);
    await this.prefs.recordOvertime(ot);
    if (this.cloud) {
      this.cloud.schedulePushSessions();
    }
    this.recordsEpoch = this.recordsEpoch + 1;
    await this.refreshTodayStats();
    await this.refreshSuggested();
  }

  private clearOvertimeState(): void {
    this.inOvertime = false;
    this.overtimeMs = 0;
    this.overtimeAt = 0;
  }

  private dismissRitual(): void {
    this.showRitual = false;
    this.ritualUp = false;
    this.ritualStretch = false;
    this.ritualLeave = false;
  }

  private async maybeShowRitual(): Promise<void> {
    const mode = await this.prefs.getStandRitual();
    if (mode !== RITUAL_BASIC) {
      return;
    }
    const scene = this.scenes.find((s) => s.id === this.state.activeSceneId);
    const pack = resolveRitualPack(this.state.activeSceneId, scene ? scene.group : '');
    this.ritualTitleKey = pack.titleKey;
    this.ritualStep1Key = pack.stepKeys.length > 0 ? pack.stepKeys[0] : 'standRitualStepUp';
    this.ritualStep2Key = pack.stepKeys.length > 1 ? pack.stepKeys[1] : 'standRitualStepStretch';
    this.ritualStep3Key = pack.stepKeys.length > 2 ? pack.stepKeys[2] : 'standRitualStepLeave';
    this.ritualUp = false;
    this.ritualStretch = false;
    this.ritualLeave = false;
    this.showRitual = true;
  }

  private async effectiveFinishAlerts(): Promise<FinishAlertFlags> {
    const profile = await this.prefs.getAlertProfile();
    return resolveFinishAlerts(profile, this.finishTone, this.finishVibrate, this.finishNotify);
  }

  async ignoreLastSession(): Promise<void> {
    if (this.lastRecordedSessionId <= 0) {
      return;
    }
    const clientId = await this.history.deleteSession(this.lastRecordedSessionId);
    if (this.cloud && clientId) {
      this.cloud.scheduleDeleteSession(clientId);
    }
    this.lastRecordedSessionId = 0;
    this.recordsEpoch = this.recordsEpoch + 1;
    await this.refreshTodayStats();
    await this.refreshSuggested();
    await this.resetToIdleAfterFinish();
  }

  private async resetToIdleAfterFinish(): Promise<void> {
    this.stopTicker();
    this.setKeepScreenOn(false);
    await FinishAlerter.stop();
    await cancelFinishReminder();
    this.finishedHandled = false;
    this.clearOvertimeState();
    this.dismissRitual();
    this.state.remainMs = this.state.totalMs;
    this.state.running = false;
    this.state.finished = false;
    this.state.phase = 'idle';
    this.timerPaused = false;
    await this.prefs.clearTimerSession();
    await TimerLiveView.stop();
    this.refreshUi();
    this.publishGlance(true);
  }

  private async refreshTodayStats(): Promise<void> {
    const stats = await this.history.todayStats();
    this.state.statsCount = stats[0];
    this.state.statsMs = stats[1];
    this.streakDays = await this.history.streakDays();
    if (this.ready) {
      this.refreshUi();
    }
    this.publishGlance(true);
  }

  /** Push today count + streak + remain into Preferences / FormProvider for the glance card. */
  private publishGlance(force: boolean = false): void {
    if (!this.context) {
      return;
    }
    const now = Date.now();
    // While running, refresh remain ~1s; idle stats can wait longer.
    const minGap = this.state.running ? 1000 : 10000;
    if (!force && now - this.lastGlancePublishAt < minGap) {
      return;
    }
    this.lastGlancePublishAt = now;
    const paused = this.isTimerPaused();
    const active = this.state.running || paused;
    const remain = active ? formatMs(this.state.remainMs) : '';
    const countVars: Record<string, string> = {};
    countVars['n'] = `${this.state.statsCount}`;
    const remainVars: Record<string, string> = {};
    remainVars['time'] = remain;
    const streakVars: Record<string, string> = {};
    streakVars['n'] = `${this.streakDays}`;
    const streakLine = this.streakDays > 0 ? this.t('widgetStreak', streakVars) : '';
    const tapScene = this.state.activeSceneId.length > 0 ? this.state.activeSceneId : 'toilet';
    const showScene = this.showSceneNames;
    const brand = showScene ? this.t('brandTitle') : this.t('liveViewBrandSafe');
    const toiletStart = showScene ? this.t('sceneToiletTitle') : this.t('widgetStartSafe');
    const timing = paused ? this.t('liveViewPaused') : this.t('liveViewTiming');
    WidgetGlance.publish(
      this.context,
      this.state.statsCount,
      remain,
      this.state.running,
      brand,
      this.t('widgetTodayCount', countVars),
      active && remain.length > 0 ? this.t('widgetRemain', remainVars) : '',
      this.t('widgetTapOpen'),
      this.streakDays,
      streakLine,
      tapScene,
      toiletStart,
      this.t('sceneBrushTitle'),
      this.t('sceneWashHandsTitle'),
      this.t('pause'),
      paused,
      this.t('widgetResume'),
      timing
    ).catch(() => {
    });
    void this.syncLiveView();
  }

  private isTimerPaused(): boolean {
    return this.timerPaused && !this.state.running && !this.state.finished && this.state.remainMs > 0;
  }

  private liveSceneName(): string {
    if (this.state.activeSceneId) {
      const title = this.sceneTitle(this.state.activeSceneId);
      if (title.length > 0) {
        return title;
      }
    }
    return this.t('sceneToiletTitle');
  }

  private async syncLiveView(): Promise<void> {
    const snap = new TimerLiveSnapshot();
    snap.remainMs = this.state.remainMs;
    snap.totalMs = this.state.totalMs;
    snap.running = this.state.running;
    snap.paused = this.isTimerPaused();
    snap.showScene = this.showSceneNames;
    snap.sceneName = this.liveSceneName();
    snap.timingLabel = this.t('liveViewTiming');
    snap.pausedLabel = this.t('liveViewPaused');
    snap.doneLabel = this.t('liveViewDone');
    snap.brandSafe = this.t('liveViewBrandSafe');
    await TimerLiveView.sync(snap);
  }

  private async persistTimerSession(): Promise<void> {
    const paused = this.isTimerPaused();
    if (!this.state.running && !paused) {
      await this.prefs.clearTimerSession();
      return;
    }
    const remain = this.state.running
      ? Math.max(0, this.state.endAt - Date.now())
      : this.state.remainMs;
    await this.prefs.saveTimerSession(
      this.state.running,
      paused,
      this.state.running ? this.state.endAt : 0,
      remain,
      this.state.totalMs,
      this.state.activeSceneId
    );
  }

  private async restoreTimerSession(): Promise<void> {
    const snap = await this.prefs.loadTimerSession();
    if ((!snap.running && !snap.paused) || snap.totalMs <= 0) {
      return;
    }
    this.state.totalMs = snap.totalMs;
    this.state.activeSceneId = snap.sceneId;
    this.lastRecordedSessionId = 0;
    this.finishedHandled = false;
    this.state.finished = false;
    if (snap.paused && snap.remainMs > 0) {
      this.state.remainMs = snap.remainMs;
      this.state.running = false;
      this.state.endAt = 0;
      this.timerPaused = true;
      this.state.phase = phaseOf(this.state);
      this.refreshUi();
      this.publishGlance(true);
      return;
    }
    if (!snap.running) {
      await this.prefs.clearTimerSession();
      return;
    }
    const remain = Math.max(0, snap.endAt - Date.now());
    this.state.endAt = snap.endAt;
    this.state.remainMs = remain;
    this.timerPaused = false;
    if (remain <= 0) {
      this.state.running = true;
      await this.handleFinish();
      return;
    }
    this.state.running = true;
    const secs = Math.max(1, Math.ceil(remain / 1000));
    const notifyVars = this.varsNotify(String(this.sessionMinutes()), this.notifySceneName());
    const alerts = await this.effectiveFinishAlerts();
    if (alerts.withNotify) {
      await scheduleFinishReminder(
        secs,
        this.t('notifyTitle', notifyVars),
        this.notifyBodyText(notifyVars),
        alerts.withTone
      );
    }
    this.startTicker();
    this.setKeepScreenOn(true);
    this.refreshUi();
    this.publishGlance(true);
  }

  /** Apply custom scene chosen in Me when returning to home. */
  private consumePendingScene(): void {
    if (!this.ready || this.state.running) {
      return;
    }
    const pending = AppStorage.get<string>('pendingSceneId');
    if (pending === undefined || pending === null || pending.length === 0) {
      return;
    }
    AppStorage.delete('pendingSceneId');
    void this.selectScene(pending);
  }

  private scenesInGroup(groupId: string): SceneItem[] {
    const cached = this.scenesByGroupCache.get(groupId);
    return cached ? cached : [];
  }

  private sceneItemForId(id: string, group: string): SceneItem | null {
    const custom = this.customScenes.find((s) => s.id === id);
    if (custom) {
      const item: SceneItem = {
        id: custom.id,
        min: custom.min,
        group: group,
        labelKey: custom.id,
        titleKey: custom.id
      };
      return item;
    }
    const scene = this.scenes.find((s) => s.id === id);
    if (!scene) {
      return null;
    }
    const item: SceneItem = {
      id: scene.id,
      min: scene.min,
      group: group,
      labelKey: scene.labelKey,
      titleKey: scene.titleKey,
      doneKey: scene.doneKey
    };
    return item;
  }

  private sceneTitle(id: string): string {
    if (!id) {
      return '';
    }
    const custom = this.customScenes.find((s) => s.id === id);
    if (custom) {
      return this.catalog.localizeStoredSceneName(custom.name, this.locale);
    }
    const scene = this.scenes.find((s) => s.id === id);
    return scene ? this.t(scene.titleKey) : '';
  }

  private sceneLabelText(id: string): string {
    if (!id) {
      return '';
    }
    const custom = this.customScenes.find((s) => s.id === id);
    if (custom) {
      const title = this.catalog.localizeStoredSceneName(custom.name, this.locale);
      return `${title} · ${custom.min} ${this.t('customUnit')}`;
    }
    const scene = this.scenes.find((s) => s.id === id);
    return scene ? this.t(scene.labelKey) : '';
  }

  async acceptPrivacy(): Promise<void> {
    await this.prefs.setPrivacyAccepted(true);
    this.privacyAccepted = true;
    await this.consumeBootScene();
    await this.refreshRetentionUi();
  }

  declinePrivacy(): void {
    if (this.context) {
      this.context.terminateSelf();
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


  t(key: string, vars?: Record<string, string>): string {
    return this.catalog.t(this.locale, key, vars);
  }

  /** English and similar locales need a singular unit when today-count is 1. */
  private dailyCountUnit(): string {
    if (this.statsCountText === '1') {
      const one = this.t('dailyStatsCountUnitOne');
      if (one.length > 0 && one !== 'dailyStatsCountUnitOne') {
        return one;
      }
    }
    return this.t('dailyStatsCountUnit');
  }

  /** ArkTS forbids untyped object literals; build i18n vars via typed Record. */
  private varsNotify(n: string, scene: string): Record<string, string> {
    const vars: Record<string, string> = {};
    vars['n'] = n;
    vars['scene'] = scene;
    return vars;
  }

  /** Scene title for finish notify; default system scene is toilet (如厕). */
  private notifySceneName(): string {
    if (this.state.activeSceneId) {
      const title = this.sceneTitle(this.state.activeSceneId);
      if (title) {
        return title;
      }
    }
    return this.t('sceneToiletTitle');
  }

  private statusDoneText(): string {
    return this.catalog.statusDoneText(this.locale, this.state.activeSceneId);
  }

  private notifyBodyText(vars: Record<string, string>): string {
    return this.catalog.notifyBodyText(this.locale, this.state.activeSceneId, vars);
  }

  /** Full UI sync (locale / scene / start-pause / finish). */
  refreshUi(): void {
    this.state.phase = phaseOf(this.state);
    if (this.inOvertime) {
      this.progress = 0;
      this.clock = `+${this.formatOvertime(this.overtimeMs)}`;
    } else {
      this.progress = this.state.progress();
      this.clock = formatMs(this.state.remainMs);
    }
    this.running = this.state.running;
    this.setupEnabled = !this.state.running;
    this.resetEnabled = this.state.running || this.state.remainMs < this.state.totalMs || this.state.finished;
    this.dialKey = `${this.progress.toFixed(3)}|${this.state.phase}`;
    this.lastTickClock = this.clock;
    this.lastTickPhase = this.state.phase;
    this.lastTickProgressBucket = Math.floor(this.progress * 200);

    this.applyPhaseColors(this.state.phase);

    this.activeSceneId = this.state.activeSceneId;
    if (this.state.activeSceneId) {
      const title = this.sceneTitle(this.state.activeSceneId);
      const label = this.sceneLabelText(this.state.activeSceneId);
      this.brandTitle = title.length > 0 ? title : this.t('brandTitle');
      this.sceneLabel = label.length > 0 ? label : this.t('scenePlaceholder');
      this.scenePlaceholder = label.length === 0;
    } else {
      this.brandTitle = this.t('brandTitle');
      this.sceneLabel = this.t('scenePlaceholder');
      this.scenePlaceholder = true;
    }

    this.status = this.statusTextForPhase(this.state.phase);
    this.startLabel = this.startLabelForState();

    this.statsEmpty = this.state.statsCount <= 0;
    if (this.statsEmpty) {
      this.statsText = `${this.t('dailyStatsLabel')} · ${this.t('dailyStatsEmpty')}`;
      this.statsCountText = '0';
      this.statsMinutesText = '0';
    } else {
      const mins = Math.max(1, Math.ceil(this.state.statsMs / 60000));
      this.statsCountText = `${this.state.statsCount}`;
      this.statsMinutesText = `${mins}`;
      this.statsText =
        `${this.state.statsCount}${this.dailyCountUnit()} · ${mins}${this.t('dailyStatsMinutesUnit')}`;
    }

    this.showIgnore = this.state.phase === 'done' && this.lastRecordedSessionId > 0;
  }

  /** Lightweight tick sync — only mutate @State when display values change. */
  private refreshTickUi(): void {
    this.state.phase = phaseOf(this.state);
    let nextClock: string;
    let nextProgress: number;
    if (this.inOvertime) {
      nextProgress = 0;
      nextClock = `+${this.formatOvertime(this.overtimeMs)}`;
    } else {
      nextProgress = this.state.progress();
      nextClock = formatMs(this.state.remainMs);
    }
    const phase = this.state.phase;
    const progressBucket = Math.floor(nextProgress * 200);
    const clockChanged = nextClock !== this.lastTickClock;
    const phaseChanged = phase !== this.lastTickPhase;
    const progressChanged = progressBucket !== this.lastTickProgressBucket;

    if (clockChanged) {
      this.clock = nextClock;
      this.lastTickClock = nextClock;
    }
    if (progressChanged || phaseChanged) {
      this.progress = nextProgress;
      this.dialKey = `${nextProgress.toFixed(3)}|${phase}`;
      this.lastTickProgressBucket = progressBucket;
    }
    if (phaseChanged) {
      this.lastTickPhase = phase;
      this.applyPhaseColors(phase);
      this.setupEnabled = !this.state.running;
      this.resetEnabled = this.state.running || this.state.remainMs < this.state.totalMs || this.state.finished;
      this.showIgnore = phase === 'done' && this.lastRecordedSessionId > 0;
      this.startLabel = this.startLabelForState();
    }
    if (this.running !== this.state.running) {
      this.running = this.state.running;
    }
    if (clockChanged || phaseChanged) {
      this.status = this.statusTextForPhase(phase);
    }
  }

  private applyPhaseColors(phase: string): void {
    if (phase === 'warn') {
      this.ringColor = this.appDark ? '#E0A04A' : '#C9862D';
      this.timeColor = this.ringColor;
      this.statusColor = this.ringColor;
      this.bgColor = this.appDark ? '#2A2218' : '#FFF6E8';
      this.bgGradient = this.appDark
        ? [['#2A2218', 0], ['#241E16', 1]]
        : [['#FFF6E8', 0], ['#FFFAF2', 1]];
    } else if (phase === 'done') {
      this.ringColor = this.appDark ? '#E07068' : '#D2554A';
      this.timeColor = this.ringColor;
      this.statusColor = this.ringColor;
      this.bgColor = this.appDark ? '#2A1A18' : '#FFEFED';
      this.bgGradient = this.appDark
        ? [['#2A1A18', 0], ['#241614', 1]]
        : [['#FFEFED', 0], ['#FFF7F6', 1]];
    } else {
      this.ringColor = this.appDark ? '#3AAD76' : '#2F9A68';
      this.timeColor = this.appDark ? '#E8F0EB' : '#1F2A24';
      this.statusColor = this.appDark ? '#9AABA1' : '#5F6F66';
      this.bgColor = this.appDark ? '#121A16' : '#EEF6F1';
      this.bgGradient = this.appDark
        ? [['#121A16', 0], ['#18211C', 0.48], ['#141C18', 1]]
        : [['#EEF6F1', 0], ['#F2F5F3', 0.48], ['#F4F8F5', 1]];
    }
  }

  private statusTextForPhase(phase: string): string {
    if (this.inOvertime) {
      const otVars: Record<string, string> = {};
      otVars['n'] = this.formatOvertime(this.overtimeMs);
      return this.t('statusOvertime', otVars);
    }
    if (phase === 'done') {
      return this.statusDoneText();
    }
    if (phase === 'warn') {
      return this.t('statusWarn');
    }
    if (phase === 'running') {
      return this.t('statusRunning');
    }
    if (phase === 'paused') {
      return this.t('statusPaused');
    }
    return this.t('statusIdle');
  }

  private startLabelForState(): string {
    if (this.state.finished && !this.state.running) {
      return this.t('again');
    }
    if (this.state.running) {
      return this.t('pause');
    }
    if (this.state.remainMs < this.state.totalMs && this.state.remainMs > 0) {
      return this.t('resume');
    }
    return this.t('start');
  }

  async setPreset(min: number, sceneId: string): Promise<void> {
    if (this.state.running) {
      return;
    }
    await this.commitOvertimeToHistoryIfNeeded();
    this.clearOvertimeState();
    this.dismissRitual();
    this.lastRecordedSessionId = 0;
    this.finishedHandled = false;
    this.state.totalMs = Math.max(1, min) * 60 * 1000;
    this.state.remainMs = this.state.totalMs;
    this.state.finished = false;
    this.state.activeSceneId = sceneId;
    this.state.phase = 'idle';
    this.timerPaused = false;
    if (this.ready) {
      await this.prefs.clearTimerSession();
      await TimerLiveView.stop();
    }
    this.refreshUi();
  }

  async selectScene(id: string): Promise<void> {
    const custom = this.customScenes.find((s) => s.id === id);
    if (custom) {
      await this.prefs.setCustomMin(custom.min);
      await this.setPreset(custom.min, custom.id);
      this.showScenes = false;
      return;
    }
    const scene = this.scenes.find((s) => s.id === id);
    if (!scene) {
      return;
    }
    await this.prefs.setCustomMin(scene.min);
    await this.setPreset(scene.min, scene.id);
    this.showScenes = false;
  }

  async toggleStart(): Promise<void> {
    if (this.state.finished && !this.state.running) {
      await this.commitOvertimeToHistoryIfNeeded();
      this.clearOvertimeState();
      this.dismissRitual();
      this.lastRecordedSessionId = 0;
      await FinishAlerter.stop();
      this.state.remainMs = this.state.totalMs;
      this.state.finished = false;
      this.finishedHandled = false;
      await this.start();
      return;
    }
    if (this.state.running) {
      await this.pause();
    } else {
      await this.start();
    }
  }

  async start(): Promise<void> {
    if (this.state.remainMs <= 0) {
      return;
    }
    await FinishAlerter.stop();
    if (this.context) {
      await ensureNotificationPermission(this.context);
    }
    this.finishedHandled = false;
    this.timerPaused = false;
    this.state.endAt = Date.now() + this.state.remainMs;
    this.state.running = true;
    this.state.finished = false;
    const secs = Math.max(1, Math.ceil(this.state.remainMs / 1000));
    const notifyVars = this.varsNotify(String(this.sessionMinutes()), this.notifySceneName());
    const alerts = await this.effectiveFinishAlerts();
    if (alerts.withNotify) {
      await scheduleFinishReminder(
        secs,
        this.t('notifyTitle', notifyVars),
        this.notifyBodyText(notifyVars),
        alerts.withTone
      );
    }
    this.showNudgeBanner = false;
    this.startTicker();
    this.setKeepScreenOn(true);
    this.refreshUi();
    await this.persistTimerSession();
    this.publishGlance(true);
  }

  async pause(): Promise<void> {
    if (!this.state.running) {
      return;
    }
    this.state.remainMs = Math.max(0, this.state.endAt - Date.now());
    this.state.running = false;
    this.timerPaused = true;
    this.stopTicker();
    this.setKeepScreenOn(false);
    await cancelFinishReminder();
    this.refreshUi();
    await this.persistTimerSession();
    this.publishGlance(true);
  }

  async reset(): Promise<void> {
    await this.commitOvertimeToHistoryIfNeeded();
    this.stopTicker();
    this.setKeepScreenOn(false);
    await FinishAlerter.stop();
    await cancelFinishReminder();
    this.finishedHandled = false;
    this.clearOvertimeState();
    this.dismissRitual();
    this.lastRecordedSessionId = 0;
    this.state.remainMs = this.state.totalMs;
    this.state.running = false;
    this.state.finished = false;
    this.state.phase = 'idle';
    this.timerPaused = false;
    await this.prefs.clearTimerSession();
    await TimerLiveView.stop();
    this.refreshUi();
    this.publishGlance(true);
  }

  /** Re-fire finish cue from a tap (same gesture path as iOS / web). */
  async realert(): Promise<void> {
    if (!this.state.finished || !this.context) {
      return;
    }
    const alerts = await this.effectiveFinishAlerts();
    const ambientMode = this.ambient;
    await AmbientPlayer.stop();
    await FinishAlerter.stop();
    await FinishAlerter.play(
      this.context,
      this.catalog.alertDurationMs,
      alerts.withTone,
      alerts.withVibrate
    );
    if (ambientMode !== 'off') {
      await AmbientPlayer.setMode(ambientMode);
    }
  }

  startTicker(): void {
    this.stopTicker();
    this.tickId = setInterval(() => {
      if (this.inOvertime) {
        this.overtimeMs = Math.max(0, Date.now() - this.overtimeAt);
        const nextClock = `+${this.formatOvertime(this.overtimeMs)}`;
        if (nextClock !== this.lastTickClock) {
          this.refreshTickUi();
        }
        return;
      }
      if (!this.state.running) {
        return;
      }
      const remain = Math.max(0, this.state.endAt - Date.now());
      this.state.remainMs = remain;
      if (remain <= 0) {
        this.handleFinish();
        return;
      }
      this.refreshTickUi();
      this.publishGlance(false);
    }, 250);
  }

  stopTicker(): void {
    if (this.tickId >= 0) {
      clearInterval(this.tickId);
      this.tickId = -1;
    }
  }

  async handleFinish(): Promise<void> {
    if (this.finishedHandled) {
      return;
    }
    this.finishedHandled = true;
    this.stopTicker();
    this.setKeepScreenOn(false);
    await cancelFinishReminder();
    this.state.remainMs = 0;
    this.state.running = false;
    this.state.finished = true;
    this.timerPaused = false;
    await this.prefs.clearTimerSession();
    await TimerLiveView.stop();
    this.lastRecordedSessionId =
      await this.history.recordSession(this.state.totalMs, this.state.activeSceneId);
    if (this.cloud) {
      this.cloud.schedulePushSessions();
    }
    this.recordsEpoch = this.recordsEpoch + 1;
    await this.refreshTodayStats();
    await this.refreshSuggested();
    this.inOvertime = true;
    this.overtimeAt = Date.now();
    this.overtimeMs = 0;
    if (this.tickId < 0) {
      this.startTicker();
    }
    const notifyVars = this.varsNotify(String(this.sessionMinutes()), this.notifySceneName());
    const title = this.t('notifyTitle', notifyVars);
    const body = this.notifyBodyText(notifyVars);
    const ack = this.t('notifyAck');
    const again = this.t('again');
    const alerts = await this.effectiveFinishAlerts();
    if (alerts.withNotify) {
      await showFinishNotification(title, body, alerts.withTone);
    }
    const ambientMode = this.ambient;
    await AmbientPlayer.stop();
    const soundP = this.context
      ? FinishAlerter.play(this.context, this.catalog.alertDurationMs, alerts.withTone, alerts.withVibrate)
      : Promise.resolve();
    this.finishDialogOpen = alerts.withNotify;
    this.refreshUi();
    const dialogP = alerts.withNotify
      ? this.ackFinishDialog(title, body, ack, again)
      : Promise.resolve(false);
    let wantAgain = false;
    try {
      const finishPair = await Promise.all([soundP, dialogP]);
      wantAgain = finishPair[1] as boolean;
    } finally {
      this.finishDialogOpen = false;
    }
    if (ambientMode !== 'off') {
      await AmbientPlayer.setMode(ambientMode);
    }
    if (wantAgain) {
      await FinishAlerter.stop();
      await this.toggleStart();
      return;
    }
    await this.maybeShowRitual();
    await this.refreshRetentionUi();
    this.refreshUi();
  }

  /** @returns true when user tapped「再来」 */
  private async ackFinishDialog(
    title: string,
    body: string,
    ack: string,
    again: string
  ): Promise<boolean> {
    const index = await showFinishDialog(
      title,
      body,
      ack,
      this.getUIContext().getPromptAction(),
      again
    );
    await FinishAlerter.stop();
    return index === 0;
  }

  sessionMinutes(): number {
    return Math.max(1, Math.round(this.state.totalMs / 60000));
  }

  build() {
    Stack({ alignContent: Alignment.Center }) {
      Column() {
      if (!this.privacyReady) {
        Text('…')
          .fontSize(FiveMinType.sheetTitle)
          .fontColor($r('app.color.muted'))
      } else if (!this.privacyAccepted) {
        // First-launch privacy consent (AppGallery 7.5) — centered card, aligned with Android / iOS / MP.
        this.PrivacyConsentPane()
      } else if (!this.ready) {
        Text('…')
          .fontSize(FiveMinType.sheetTitle)
          .fontColor($r('app.color.muted'))
      } else {
        Tabs({ barPosition: BarPosition.End, index: this.currentTab }) {
          TabContent() {
            RecordsTab({ epoch: this.recordsEpoch })
          }
          .tabBar(this.TabBarItem(0, $r('app.media.ic_tab_records'), 'tabRecords'))
          .align(Alignment.TopStart)

          TabContent() {
            this.HomePane()
          }
          .tabBar(this.TabBarItem(1, $r('app.media.ic_tab_home'), 'tabHome'))
          .align(Alignment.TopStart)

          TabContent() {
            MineTab()
          }
          .tabBar(this.TabBarItem(2, $r('app.media.ic_tab_mine'), 'tabMine'))
          .align(Alignment.TopStart)
        }
        .width('100%')
        .height('100%')
        .barOverlap(true)
        .barBackgroundBlurStyle(BlurStyle.NONE)
        .barHeight(this.sheetCoversChrome() ? 0 : FiveMinDimens.tabBarH)
        .barBackgroundColor($r('app.color.tab_bar'))
        .divider({
          strokeWidth: this.sheetCoversChrome() ? 0 : 1,
          color: $r('app.color.header_line')
        })
        // Match Android: tab switch by tap only — swipe fights chip horizontal scroll.
        .scrollable(false)
        .onChange((i: number) => this.onTabChange(i))
        .animationDuration(200)
        .direction(this.locale.indexOf('ar') === 0 ? Direction.Rtl : Direction.Ltr)
      }
      }
      .width('100%')
      .height('100%')
      .backgroundColor(this.privacyAccepted && this.ready ? this.bgColor : $r('app.color.bg'))
      .direction(this.locale.indexOf('ar') === 0 ? Direction.Rtl : Direction.Ltr)

      if (this.showRitual) {
        this.RitualOverlay()
      }
      if (this.showScenes) {
        this.ScenePickerOverlay()
      }
    }
    .width('100%')
    .height('100%')
    .onAreaChange((_old: Area, area: Area) => {
      const w = Number(area.width);
      const h = Number(area.height);
      if (w > 0 && Math.abs(w - this.pageW) > 0.5) {
        this.pageW = w;
      }
      if (h > 0 && Math.abs(h - this.pageH) > 0.5) {
        this.pageH = h;
      }
    })
  }

  private sheetCoversChrome(): boolean {
    return this.showScenes || this.showRitual || this.sheetRecordsOpen || this.sheetMineOpen;
  }

  private dialVp(): number {
    return FiveMinDimens.dialSide(this.pageW, this.pageH);
  }

  private panelVp(): number {
    return FiveMinDimens.panelSide(this.pageW);
  }

  private homeWide(): boolean {
    return FiveMinDimens.isWide(this.pageW, this.pageH);
  }

  @Builder
  PrivacyConsentPane() {
    Scroll() {
      Column({ space: FiveMinDimens.spaceMd }) {
        Row({ space: FiveMinDimens.spaceXs }) {
          Image($r('app.media.logo'))
            .width(FiveMinDimens.logo)
            .height(FiveMinDimens.logo)
            .objectFit(ImageFit.Contain)
          Text(this.t('brandTitle'))
            .fontSize(FiveMinType.pageTitle)
            .fontFamily(FiveMinFont.semiBold)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.ink'))
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
        }
        .justifyContent(FlexAlign.Center)
        .alignItems(VerticalAlign.Center)
        .width('100%')

        Column({ space: FiveMinDimens.spaceSm }) {
          Text(this.t('privacyTitle'))
            .fontSize(FiveMinType.sheetTitle)
            .fontFamily(FiveMinFont.semiBold)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.ink'))
            .width('100%')

          Text(this.t('privacyMessage'))
            .fontSize(FiveMinType.body)
            .fontColor($r('app.color.muted'))
            .lineHeight(22)
            .width('100%')

          Row({ space: FiveMinDimens.spaceXs }) {
            Toggle({ type: ToggleType.Checkbox, isOn: this.privacyChecked })
              .selectedColor($r('app.color.brand'))
              .width(FiveMinDimens.checkBox)
              .height(FiveMinDimens.checkBox)
              .flexShrink(0)
              .onChange((on: boolean) => {
                this.privacyChecked = on;
              })

            Text(this.t('privacyCheckLabel'))
              .fontSize(FiveMinType.body)
              .fontColor($r('app.color.ink'))
              .lineHeight(20)
              .layoutWeight(1)
              .onClick(() => {
                this.privacyChecked = !this.privacyChecked;
              })
          }
          .width('100%')
          .alignItems(VerticalAlign.Center)
          .padding({ top: 2, bottom: 2 })
          .direction(this.locale.indexOf('ar') === 0 ? Direction.Rtl : Direction.Ltr)

          Row({ space: FiveMinDimens.spaceXs }) {
            Button(this.t('privacyLink'))
              .type(ButtonType.Normal)
              .fontSize(FiveMinType.body)
              .fontFamily(FiveMinFont.medium)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.brand_strong'))
              .backgroundColor(Color.Transparent)
              .padding({ left: 4, right: 4 })
              .height(FiveMinDimens.secondaryControlH)
              .onClick(() => this.openPrivacy())
            Button(this.t('termsLink'))
              .type(ButtonType.Normal)
              .fontSize(FiveMinType.body)
              .fontFamily(FiveMinFont.medium)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.brand_strong'))
              .backgroundColor(Color.Transparent)
              .padding({ left: 4, right: 4 })
              .height(FiveMinDimens.secondaryControlH)
              .onClick(() => this.openTerms())
          }
          .width('100%')
          .alignItems(VerticalAlign.Center)
          .direction(this.locale.indexOf('ar') === 0 ? Direction.Rtl : Direction.Ltr)

          Button(this.t('privacyAgree'))
            .type(ButtonType.Normal)
            .width('100%')
            .height(FiveMinDimens.controlH)
            .fontSize(FiveMinType.bodyLg)
            .fontFamily(FiveMinFont.semiBold)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.privacyChecked ? Color.White : $r('app.color.muted'))
            .backgroundColor(this.privacyChecked ? $r('app.color.brand') : $r('app.color.brand_soft'))
            .borderRadius(FiveMinDimens.radius)
            .enabled(this.privacyChecked)
            .opacity(this.privacyChecked ? 1 : 0.55)
            .margin({ top: 4 })
            .stateEffect(true)
            .onClick(() => {
              if (this.privacyChecked) {
                this.acceptPrivacy();
              }
            })

          Button(this.t('privacyDisagree'))
            .type(ButtonType.Normal)
            .width('100%')
            .height(FiveMinDimens.secondaryControlH)
            .fontSize(FiveMinType.body)
            .fontColor($r('app.color.muted'))
            .backgroundColor(Color.Transparent)
            .onClick(() => this.declinePrivacy())

          Text(this.t('privacyFooter'))
            .fontSize(FiveMinType.caption)
            .fontColor($r('app.color.muted'))
            .width('100%')
            .lineHeight(18)
            .textAlign(TextAlign.Center)
        }
        .width('100%')
        .constraintSize({ maxWidth: FiveMinDimens.panelMax })
        .padding({
          left: FiveMinDimens.padY,
          right: FiveMinDimens.padY,
          top: FiveMinDimens.padY,
          bottom: FiveMinDimens.padBody
        })
        .alignItems(HorizontalAlign.Start)
        .linearGradient({
          angle: 180,
          colors: [[$r('app.color.brand_soft_stat'), 0], [$r('app.color.surface'), 0.42]]
        })
        .borderRadius(FiveMinDimens.radiusDialog)
        .border({ width: 1, color: $r('app.color.card_border') })
        .backgroundColor($r('app.color.surface'))
        .shadow({
          radius: 24,
          color: 'rgba(31, 42, 36, 0.12)',
          offsetX: 0,
          offsetY: 10
        })
      }
      .width('100%')
      .padding({ left: FiveMinDimens.padX, right: FiveMinDimens.padX, top: FiveMinDimens.spaceLg, bottom: FiveMinDimens.spaceLg })
      .alignItems(HorizontalAlign.Center)
    }
    .width('100%')
    .height('100%')
    .scrollBar(BarState.Off)
    .align(Alignment.Center)
    .linearGradient({
      angle: 180,
      colors: [[$r('app.color.bg'), 0], [$r('app.color.bg2'), 0.52], [$r('app.color.bg_bottom'), 1]]
    })
  }

  @Builder
  ScenePickerOverlay() {
    Stack({ alignContent: Alignment.Bottom }) {
      Column()
        .width('100%')
        .height('100%')
        .backgroundColor($r('app.color.overlay_dim'))
        .onClick(() => {
          this.showScenes = false;
        })

      Column({ space: 0 }) {
        HarmonySheetHandle()

        Row() {
          Text(this.t('scenesLabel'))
            .fontSize(FiveMinType.sheetTitle)
            .fontFamily(FiveMinFont.semiBold)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.ink'))
            .layoutWeight(1)
          FiveMinSheetClose({
            onClose: (): void => {
              this.showScenes = false;
            }
          })
        }
        .width('100%')
        .padding({
          left: FiveMinDimens.padX,
          right: FiveMinDimens.padX,
          top: FiveMinDimens.spaceTiny,
          bottom: FiveMinDimens.spaceXs
        })
        .alignItems(VerticalAlign.Center)
        .direction(this.locale.indexOf('ar') === 0 ? Direction.Rtl : Direction.Ltr)

        // Standalone scroll so every group is reachable.
        Scroll() {
          Column({ space: FiveMinDimens.spaceSm }) {
            ForEach(this.groups, (group: SceneGroup) => {
              Column({ space: FiveMinDimens.spaceTiny }) {
                FiveMinSectionTitle({ title: this.t(group.labelKey) })

                ForEach(this.scenesInGroup(group.id), (scene: SceneItem) => {
                  FiveMinPickRow({
                    label: this.sceneLabelText(scene.id) || scene.id,
                    selected: scene.id === this.activeSceneId,
                    radioValue: scene.id,
                    radioGroup: 'home-scene',
                    onPick: (): void => {
                      this.selectScene(scene.id);
                    }
                  })
                }, (scene: SceneItem) => `${this.locale}|${group.id}:${scene.id}`)
              }
              .width('100%')
            }, (group: SceneGroup) => `${this.locale}|${group.id}`)
          }
          .width('100%')
          .padding({ left: FiveMinDimens.padX, right: FiveMinDimens.padX, bottom: FiveMinDimens.sheetSafeBottom })
        }
        .width('100%')
        .constraintSize({ maxHeight: '62%' })
        .scrollBar(BarState.Off)
        .edgeEffect(EdgeEffect.Spring)
        .align(Alignment.TopStart)
      }
      .width('100%')
      .backgroundColor($r('app.color.surface'))
      .borderRadius(HarmonySheetRadius)
      .padding({ bottom: FiveMinDimens.sheetSafeBottom })
      .clip(true)
    }
    .width('100%')
    .height('100%')
    .direction(this.locale.indexOf('ar') === 0 ? Direction.Rtl : Direction.Ltr)
  }

  @Builder
  RitualOverlay() {
    Stack({ alignContent: Alignment.Bottom }) {
      Column()
        .width('100%')
        .height('100%')
        .backgroundColor($r('app.color.overlay_dim'))
        .onClick(() => this.dismissRitual())

      Column({ space: FiveMinDimens.spaceSm }) {
        HarmonySheetHandle()

        Text(this.t(this.ritualTitleKey))
          .fontSize(FiveMinType.sheetTitle)
          .fontFamily(FiveMinFont.semiBold)
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.ink'))
          .width('100%')
          .padding({ left: FiveMinDimens.padX, right: FiveMinDimens.padX })
          .textAlign(TextAlign.Start)
          .maxLines(2)
          .textOverflow({ overflow: TextOverflow.Ellipsis })

        Scroll() {
          Column({ space: 0 }) {
            Row({ space: FiveMinDimens.spaceSm }) {
              Toggle({ type: ToggleType.Checkbox, isOn: this.ritualUp })
                .selectedColor($r('app.color.brand'))
                .width(FiveMinDimens.checkBox)
                .height(FiveMinDimens.checkBox)
                .flexShrink(0)
                .onChange((on: boolean) => {
                  this.ritualUp = on;
                })
              Text(this.t(this.ritualStep1Key))
                .fontSize(FiveMinType.body)
                .fontColor($r('app.color.ink'))
                .layoutWeight(1)
                .maxLines(3)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
                .onClick(() => {
                  this.ritualUp = !this.ritualUp;
                })
            }
            .width('100%')
            .padding({ top: FiveMinDimens.padBody, bottom: FiveMinDimens.padBody })
            .direction(this.locale.indexOf('ar') === 0 ? Direction.Rtl : Direction.Ltr)

            Row({ space: FiveMinDimens.spaceSm }) {
              Toggle({ type: ToggleType.Checkbox, isOn: this.ritualStretch })
                .selectedColor($r('app.color.brand'))
                .width(FiveMinDimens.checkBox)
                .height(FiveMinDimens.checkBox)
                .flexShrink(0)
                .onChange((on: boolean) => {
                  this.ritualStretch = on;
                })
              Text(this.t(this.ritualStep2Key))
                .fontSize(FiveMinType.body)
                .fontColor($r('app.color.ink'))
                .layoutWeight(1)
                .maxLines(3)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
                .onClick(() => {
                  this.ritualStretch = !this.ritualStretch;
                })
            }
            .width('100%')
            .padding({ top: FiveMinDimens.padBody, bottom: FiveMinDimens.padBody })
            .direction(this.locale.indexOf('ar') === 0 ? Direction.Rtl : Direction.Ltr)

            Row({ space: FiveMinDimens.spaceSm }) {
              Toggle({ type: ToggleType.Checkbox, isOn: this.ritualLeave })
                .selectedColor($r('app.color.brand'))
                .width(FiveMinDimens.checkBox)
                .height(FiveMinDimens.checkBox)
                .flexShrink(0)
                .onChange((on: boolean) => {
                  this.ritualLeave = on;
                })
              Text(this.t(this.ritualStep3Key))
                .fontSize(FiveMinType.body)
                .fontColor($r('app.color.ink'))
                .layoutWeight(1)
                .maxLines(3)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
                .onClick(() => {
                  this.ritualLeave = !this.ritualLeave;
                })
            }
            .width('100%')
            .padding({ top: FiveMinDimens.padBody, bottom: FiveMinDimens.padBody })
            .direction(this.locale.indexOf('ar') === 0 ? Direction.Rtl : Direction.Ltr)
          }
          .width('100%')
          .padding({ left: FiveMinDimens.padX, right: FiveMinDimens.padX })
        }
        .constraintSize({ maxHeight: 280 })
        .scrollBar(BarState.Off)
        .edgeEffect(EdgeEffect.Spring)
        .width('100%')

        Row({ space: FiveMinDimens.spaceXs }) {
          Button(this.t('standRitualSkip'))
            .type(ButtonType.Normal)
            .layoutWeight(1)
            .height(FiveMinDimens.controlH)
            .fontSize(FiveMinType.bodyLg)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.ink'))
            .backgroundColor($r('app.color.ghost_bg'))
            .borderRadius(FiveMinDimens.radius)
            .stateEffect(true)
            .onClick(() => this.dismissRitual())

          Button(this.t('standRitualDone'))
            .type(ButtonType.Normal)
            .layoutWeight(1)
            .height(FiveMinDimens.controlH)
            .fontSize(FiveMinType.bodyLg)
            .fontWeight(FontWeight.Medium)
            .fontColor(Color.White)
            .backgroundColor($r('app.color.brand'))
            .borderRadius(FiveMinDimens.radius)
            .stateEffect(true)
            .onClick(() => this.dismissRitual())
        }
        .width('100%')
        .padding({ left: FiveMinDimens.padX, right: FiveMinDimens.padX, bottom: FiveMinDimens.sheetSafeBottom, top: FiveMinDimens.spaceTiny })
        .direction(this.locale.indexOf('ar') === 0 ? Direction.Rtl : Direction.Ltr)
      }
      .width('100%')
      .backgroundColor($r('app.color.surface'))
      .borderRadius(HarmonySheetRadius)
      .padding({ bottom: FiveMinDimens.sheetSafeBottom })
      .clip(true)
    }
    .width('100%')
    .height('100%')
    .direction(this.locale.indexOf('ar') === 0 ? Direction.Rtl : Direction.Ltr)
  }

  @Builder
  TabBarItem(index: number, icon: Resource, labelKey: string) {
    Column({ space: FiveMinDimens.spaceTiny }) {
      Image(icon)
        .width(FiveMinDimens.iconSm)
        .height(FiveMinDimens.iconSm)
        .objectFit(ImageFit.Contain)
        .fillColor(this.currentTab === index ? $r('app.color.brand_strong') : $r('app.color.muted'))
      Text(this.t(labelKey))
        .fontSize(FiveMinType.tab)
        .fontFamily(FiveMinFont.medium)
        .fontWeight(this.currentTab === index ? FontWeight.Medium : FontWeight.Regular)
        .fontColor(this.currentTab === index ? $r('app.color.brand_strong') : $r('app.color.muted'))
        .key(`tab-label-${labelKey}-${this.localeTick}`)
    }
    .width('100%')
    .height(FiveMinDimens.tabBarH)
    .justifyContent(FlexAlign.Center)
  }


  @Builder
  HomeStage() {
    // —— stage: dial + cue ——
    Column({ space: FiveMinDimens.stageGap }) {
      Stack() {
        DialRing({
          progress: this.progress,
          ringColor: this.ringColor,
          trackColor: this.appDark ? '#2A3D34' : '#CFE0D6',
          syncKey: this.dialKey
        })
          .width('100%')
          .height('100%')
        // Full-bleed center host — fixed vp size was off-center in Stack
        Column() {
          DigitalWatchTime({
            text: this.clock,
            color: this.timeColor,
            chassis: this.appDark ? '#2A3A32' : '#E4ECE8',
            blinking: this.running || this.inOvertime
          })
            .width('64%')
            .aspectRatio(144 / 48)
        }
        .width('100%')
        .height('100%')
        .justifyContent(FlexAlign.Center)
        .alignItems(HorizontalAlign.Center)
      }
      .width(this.dialVp())
      .height(this.dialVp())
      .alignSelf(ItemAlign.Center)
      .onClick(() => {
        if (this.state.finished) {
          this.realert();
        }
      })

      Column({ space: FiveMinDimens.spaceXs }) {
        Text(this.status)
          .fontSize(FiveMinType.body)
          .fontFamily(FiveMinFont.medium)
          .fontWeight(this.state.phase === 'done' ? FontWeight.Medium : FontWeight.Regular)
          .fontColor(this.statusColor)
          .textAlign(TextAlign.Center)
          .lineHeight(21)
          .width('92%')
        if (this.statsEmpty) {
          Text(this.statsText)
            .fontSize(FiveMinType.caption)
            .fontFamily(FiveMinFont.medium)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.muted'))
            .textAlign(TextAlign.Center)
        } else {
          Row({ space: FiveMinDimens.spaceXs }) {
            Text(this.t('dailyStatsLabel'))
              .fontSize(FiveMinType.caption)
              .fontFamily(FiveMinFont.medium)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.muted'))
            Row()
              .width(4.5)
              .height(4.5)
              .borderRadius(50)
              .backgroundColor($r('app.color.brand_strong'))
            Text(`${this.statsCountText}${this.dailyCountUnit()}`)
              .fontSize(FiveMinType.caption)
              .fontFamily(FiveMinFont.semiBold)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.ink'))
            Row()
              .width(4.5)
              .height(4.5)
              .borderRadius(50)
              .backgroundColor($r('app.color.brand_strong'))
            Text(`${this.statsMinutesText}${this.t('dailyStatsMinutesUnit')}`)
              .fontSize(FiveMinType.caption)
              .fontFamily(FiveMinFont.semiBold)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.ink'))
          }
          .width('100%')
          .justifyContent(FlexAlign.Center)
          .direction(this.locale.indexOf('ar') === 0 ? Direction.Rtl : Direction.Ltr)
        }
        if (this.showStreakRecover && !this.running) {
          Text(this.t('streakRecoverHint'))
            .fontSize(FiveMinType.caption)
            .fontFamily(FiveMinFont.medium)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.brand_strong'))
            .textAlign(TextAlign.Center)
            .padding({ left: 4, right: 4 })
        }
      }
      .width('100%')
      .alignItems(HorizontalAlign.Center)
    }
    .width('100%')
    .alignItems(HorizontalAlign.Center)

  }

  @Builder
  HomeActions() {
    // —— actions: 52 → 40 → 28 ——
    Column({ space: FiveMinDimens.spaceSm }) {
      Column({ space: FiveMinDimens.spaceXs }) {
        Row({ space: FiveMinDimens.controlGap }) {
          Button(this.startLabel)
            .type(ButtonType.Normal)
            .layoutWeight(1)
            .height(FiveMinDimens.controlH)
            .fontSize(FiveMinType.bodyLg)
            .fontFamily(FiveMinFont.semiBold)
            .fontWeight(FontWeight.Medium)
            .fontColor(Color.White)
            .backgroundColor($r('app.color.brand'))
            .borderRadius(FiveMinDimens.radius)
            .shadow({
              radius: 6,
              color: 'rgba(47, 154, 104, 0.18)',
              offsetX: 0,
              offsetY: 3
            })
            .stateEffect(true)
            .accessibilityText(this.startLabel)
            .onClick(() => this.toggleStart())
          Button(this.t('reset'))
            .type(ButtonType.Normal)
            .layoutWeight(1)
            .height(FiveMinDimens.controlH)
            .fontSize(FiveMinType.bodyLg)
            .fontFamily(FiveMinFont.semiBold)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.muted'))
            .backgroundColor($r('app.color.surface'))
            .border({ width: 1, color: $r('app.color.line') })
            .borderRadius(FiveMinDimens.radius)
            .enabled(this.resetEnabled)
            .opacity(this.resetEnabled ? 1 : 0.4)
            .stateEffect(true)
            .onClick(() => {
              if (this.resetEnabled) {
                this.reset();
              }
            })
        }
        .width('100%')
        .direction(this.locale.indexOf('ar') === 0 ? Direction.Rtl : Direction.Ltr)

        if (this.showIgnore && !this.finishDialogOpen) {
          Button(this.t('finishIgnore'))
            .type(ButtonType.Normal)
            .width('100%')
            .height(FiveMinDimens.controlH)
            .fontSize(FiveMinType.body)
            .fontFamily(FiveMinFont.medium)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.danger'))
            .backgroundColor($r('app.color.surface'))
            .border({
              width: 1,
              color: 'rgba(210, 85, 74, 0.4)',
              style: BorderStyle.Solid
            })
            .borderRadius(FiveMinDimens.radius)
            .stateEffect(true)
            .onClick(() => this.ignoreLastSession())
        }
      }
      .width('100%')

      Column({ space: FiveMinDimens.spaceXs }) {
        Button() {
          Row() {
            Text(this.t('scenesLabel'))
              .fontSize(FiveMinType.body)
              .fontColor($r('app.color.muted'))
              .margin(this.locale.indexOf('ar') === 0 ?
                { left: FiveMinDimens.spaceXs } : { right: FiveMinDimens.spaceXs })
              .flexShrink(0)
            Text(this.sceneLabel)
              .layoutWeight(1)
              .fontSize(FiveMinType.bodyLg)
              .fontFamily(FiveMinFont.medium)
              .fontWeight(FontWeight.Medium)
              .fontColor(this.scenePlaceholder ? $r('app.color.muted') : $r('app.color.ink'))
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .textAlign(TextAlign.Start)
            SymbolGlyph(this.showScenes ? $r('sys.symbol.chevron_up') : $r('sys.symbol.chevron_down'))
              .fontSize(FiveMinType.body)
              .fontColor([this.showScenes ? $r('app.color.brand_strong') : $r('app.color.muted')])
          }
          .width('100%')
          .alignItems(VerticalAlign.Center)
          .direction(this.locale.indexOf('ar') === 0 ? Direction.Rtl : Direction.Ltr)
        }
        .type(ButtonType.Normal)
        .width('100%')
        .height(HarmonyChrome.triggerH)
        .padding({ left: FiveMinDimens.padBody, right: FiveMinDimens.padBody })
        .backgroundColor($r('app.color.ghost_fill'))
        .border({
          width: 1,
          color: this.showScenes ? $r('app.color.brand_border_open') : Color.Transparent
        })
        .borderRadius(FiveMinDimens.radiusSm)
        .enabled(this.setupEnabled)
        .opacity(this.setupEnabled ? 1 : 0.55)
        .stateEffect(true)
        .onClick(() => {
          if (this.setupEnabled) {
            if (!this.showScenes) {
              this.reloadCustomScenes();
            }
            this.showScenes = !this.showScenes;
          }
        })

        if (this.chipSceneIds.length > 0) {
          Flex({ wrap: FlexWrap.Wrap, justifyContent: FlexAlign.Start, alignItems: ItemAlign.Center }) {
            ForEach(this.chipSceneIds, (id: string) => {
              Button(this.sceneTitle(id) || id)
                .type(ButtonType.Normal)
                .fontSize(FiveMinType.caption)
                .fontWeight(FontWeight.Medium)
                .fontColor(id === this.activeSceneId ?
                  $r('app.color.brand_strong') : $r('app.color.muted'))
                .height(FiveMinDimens.suggestedChipH)
                .padding({ left: FiveMinDimens.spaceSm, right: FiveMinDimens.spaceSm })
                .margin(this.locale.indexOf('ar') === 0 ?
                  { left: FiveMinDimens.chipGap, bottom: FiveMinDimens.spaceTiny } :
                  { right: FiveMinDimens.chipGap, bottom: FiveMinDimens.spaceTiny })
                .constraintSize({ minHeight: FiveMinDimens.suggestedChipH, maxWidth: '100%' })
                .backgroundColor(id === this.activeSceneId ?
                  $r('app.color.brand_soft') : $r('app.color.chip_idle_fill'))
                .border({
                  width: 1,
                  color: id === this.activeSceneId ?
                    $r('app.color.chip_active_border') : $r('app.color.chip_idle_border')
                })
                .borderRadius(50)
                .enabled(this.setupEnabled)
                .opacity(this.setupEnabled ? 1 : 0.4)
                .stateEffect(true)
                .onClick(() => {
                  if (this.setupEnabled) {
                    this.selectScene(id);
                  }
                })
            }, (id: string) => `${this.locale}|${id}|${id === this.activeSceneId ? '1' : '0'}`)
          }
          .width('100%')
          .padding({
            left: FiveMinDimens.spaceXs,
            right: FiveMinDimens.spaceXs,
            top: FiveMinDimens.spaceTiny,
            bottom: FiveMinDimens.spaceTiny
          })
          .backgroundColor($r('app.color.brand_soft_rail'))
          .border({ width: 1, color: $r('app.color.brand_border_soft') })
          .borderRadius(FiveMinDimens.radiusSm)
          .direction(this.locale.indexOf('ar') === 0 ? Direction.Rtl : Direction.Ltr)
        }
      }
      .width('100%')
    }
    .width('100%')

  }

  @Builder
  HomeDailyTip() {
    Column() {
      if (this.dailyTipSlug) {
        Column({ space: FiveMinDimens.spaceXs }) {
          Row() {
            Text(this.t('dailyTipLabel'))
              .fontSize(FiveMinType.caption)
              .fontFamily(FiveMinFont.semiBold)
              .fontWeight(FontWeight.Bold)
              .fontColor($r('app.color.brand_strong'))
            Blank()
            Text(this.t('dailyTipMore'))
              .fontSize(FiveMinType.caption)
              .fontFamily(FiveMinFont.medium)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.muted'))
          }
          .width('100%')
          .direction(this.locale.indexOf('ar') === 0 ? Direction.Rtl : Direction.Ltr)
          Row() {
            Text(this.t(this.dailyTipTitleKey))
              .fontSize(FiveMinType.body)
              .fontFamily(FiveMinFont.semiBold)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.ink'))
              .layoutWeight(1)
              .lineHeight(21)
              .textAlign(TextAlign.Start)
            Text(this.locale.indexOf('ar') === 0 ? '‹' : '›')
              .fontSize(FiveMinType.pageTitle)
              .fontColor($r('app.color.muted'))
          }
          .width('100%')
          .alignItems(VerticalAlign.Center)
          .direction(this.locale.indexOf('ar') === 0 ? Direction.Rtl : Direction.Ltr)
        }
        .width('100%')
        .padding(FiveMinDimens.padBody)
        .backgroundColor($r('app.color.brand_soft_stat'))
        .border({ width: 1, color: $r('app.color.brand_border_soft') })
        .borderRadius(FiveMinDimens.radiusCard)
        .onClick(() => this.openDailyTip())
      }
    }
    .width('100%')
  }

  @Builder
  HomePane() {
    // 数学之美：顶栏固定；表盘+操作为一块 φ 主面板，短屏垂直居中，高内容可滚。
    Column() {
      Row() {
        Row({ space: FiveMinDimens.spaceXs }) {
          Image($r('app.media.logo'))
            .width(FiveMinDimens.logo)
            .height(FiveMinDimens.logo)
            .objectFit(ImageFit.Contain)
          Text(this.brandTitle)
            .fontSize(FiveMinType.bodyLg)
            .fontFamily(FiveMinFont.semiBold)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.ink'))
            .layoutWeight(1)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .textAlign(TextAlign.Start)
        }
        .layoutWeight(1)
        .height(FiveMinDimens.topbarH)
        .alignItems(VerticalAlign.Center)
        .direction(this.locale.indexOf('ar') === 0 ? Direction.Rtl : Direction.Ltr)

        Button() {
          Image(this.ambient === 'off' ? $r('app.media.ic_volume_mute') : $r('app.media.ic_volume'))
            .width(FiveMinDimens.iconSm)
            .height(FiveMinDimens.iconSm)
            .objectFit(ImageFit.Contain)
            .fillColor($r('app.color.muted'))
            .opacity(this.ambient === 'off' ? 0.45 : 1)
        }
        .type(ButtonType.Circle)
        .width(FiveMinDimens.iconTap)
        .height(FiveMinDimens.iconTap)
        .backgroundColor(Color.Transparent)
        .accessibilityText(this.t('tabMine'))
        .onClick(() => {
          this.onTabChange(2);
        })
      }
      .width('100%')
      .height(FiveMinDimens.topbarH)
      .padding({ left: FiveMinDimens.padX, right: FiveMinDimens.padX, top: FiveMinDimens.padY })
      .alignItems(VerticalAlign.Center)
      .direction(this.locale.indexOf('ar') === 0 ? Direction.Rtl : Direction.Ltr)

      if (this.showNudgeBanner) {
        Column({ space: FiveMinDimens.spaceXs }) {
          Text(this.t('nudgeBannerTitle'))
            .fontSize(FiveMinType.body)
            .fontFamily(FiveMinFont.semiBold)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.ink'))
            .width('100%')
          Text(this.t('nudgeBannerBody'))
            .fontSize(FiveMinType.section)
            .fontColor($r('app.color.muted'))
            .width('100%')
            .lineHeight(19)
          Row({ space: FiveMinDimens.spaceXs }) {
            Button(this.t('nudgeBannerAction'))
              .type(ButtonType.Normal)
              .layoutWeight(1)
              .height(FiveMinDimens.secondaryControlH)
              .fontSize(FiveMinType.body)
              .fontFamily(FiveMinFont.semiBold)
              .fontWeight(FontWeight.Medium)
              .fontColor(Color.White)
              .backgroundColor($r('app.color.brand'))
              .borderRadius(FiveMinDimens.radiusSm)
              .onClick(() => this.startFromNudgeBanner())
            Button(this.t('nudgeBannerDismiss'))
              .type(ButtonType.Normal)
              .layoutWeight(1)
              .height(FiveMinDimens.secondaryControlH)
              .fontSize(FiveMinType.body)
              .fontFamily(FiveMinFont.medium)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.muted'))
              .backgroundColor($r('app.color.surface'))
              .border({ width: 1, color: $r('app.color.line') })
              .borderRadius(FiveMinDimens.radiusSm)
              .onClick(() => this.dismissNudgeBanner())
          }
          .width('100%')
          .direction(this.locale.indexOf('ar') === 0 ? Direction.Rtl : Direction.Ltr)
        }
        .width('100%')
        .margin({
          left: FiveMinDimens.padX,
          right: FiveMinDimens.padX,
          top: FiveMinDimens.spaceSm
        })
        .padding(FiveMinDimens.padBody)
        .alignItems(HorizontalAlign.Start)
        .backgroundColor($r('app.color.brand_soft_stat'))
        .border({ width: 1, color: $r('app.color.brand_border_soft') })
        .borderRadius(FiveMinDimens.radiusCard)
      }

      if (this.homeWide()) {
        Row({ space: FiveMinDimens.spaceMd }) {
          Column() {
            this.HomeStage()
          }
          .layoutWeight(1)
          .alignItems(HorizontalAlign.Center)

          Column({ space: FiveMinDimens.spaceMd }) {
            this.HomeActions()
            this.HomeDailyTip()
          }
          .width(Math.min(420, this.pageW * 0.46))
        }
        .layoutWeight(1)
        .width('100%')
        .padding({
          left: FiveMinDimens.padX,
          right: FiveMinDimens.padX,
          bottom: FiveMinDimens.padY + FiveMinDimens.tabBarH
        })
        .alignItems(VerticalAlign.Center)
        .direction(this.locale.indexOf('ar') === 0 ? Direction.Rtl : Direction.Ltr)
      } else {
      Scroll() {
        // 数学之美: major siblings share spaceMd; top-weighted (align top, breath below).
        Column({ space: FiveMinDimens.spaceMd }) {
          this.HomeStage()
          this.HomeActions()
          this.HomeDailyTip()
          Blank()
            .height(FiveMinDimens.spaceLg)
        }
        .width('100%')
        .constraintSize({ maxWidth: this.panelVp() })
        .padding({
          left: FiveMinDimens.padX,
          right: FiveMinDimens.padX,
          top: FiveMinDimens.spaceSm,
          bottom: FiveMinDimens.spaceMd + FiveMinDimens.tabBarH
        })
        .alignItems(HorizontalAlign.Center)
      }
      .layoutWeight(1)
      .width('100%')
      .align(Alignment.Top)
      .scrollBar(BarState.Off)
      .edgeEffect(EdgeEffect.Spring)
      }
    }
    .width('100%')
    .height('100%')
    .direction(this.locale.indexOf('ar') === 0 ? Direction.Rtl : Direction.Ltr)
    .linearGradient({
      angle: 180,
      colors: this.bgGradient
    })
  }
}
