/**
 * Publishes today-count / streak / timer remain into Preferences for the service widget,
 * and pushes FormBindingData to registered formIds.
 *
 * P2: multi-device distributed timer not wired; glance + App Linking cover revisit.
 */
import { preferences } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';
import { formBindingData, formProvider } from '@kit.FormKit';
import { hilog } from '@kit.PerformanceAnalysisKit';

const STORE = '5min_widget';
const FORM_IDS_KEY = 'form_ids';
const TODAY_COUNT_KEY = 'today_count';
const STREAK_KEY = 'streak_days';
const REMAIN_TEXT_KEY = 'remain_text';
const RUNNING_KEY = 'timer_running';
const BRAND_KEY = 'brand_title';
const COUNT_LINE_KEY = 'count_line';
const STREAK_LINE_KEY = 'streak_line';
const REMAIN_LINE_KEY = 'remain_line';
const TAP_OPEN_KEY = 'tap_open';
const TAP_SCENE_KEY = 'tap_scene';
const START_TOILET_KEY = 'start_toilet';
const START_BRUSH_KEY = 'start_brush';
const START_WASH_KEY = 'start_wash';
const PAUSE_LABEL_KEY = 'pause_label';
const PAUSED_KEY = 'timer_paused';
const RESUME_LABEL_KEY = 'resume_label';
const TIMING_LABEL_KEY = 'timing_label';
const LOG_DOMAIN = 0x5f1d;
const LOG_TAG = 'WidgetGlance';

export class WidgetGlanceData {
  todayCount: number = 0;
  streakDays: number = 0;
  remainText: string = '';
  running: boolean = false;
  paused: boolean = false;
  brandTitle: string = '计时器';
  countLine: string = '';
  streakLine: string = '';
  remainLine: string = '';
  tapOpen: string = '轻触打开';
  tapScene: string = 'toilet';
  startToilet: string = '开始';
  startBrush: string = '刷牙';
  startWash: string = '洗手';
  pauseLabel: string = '暂停';
  resumeLabel: string = '继续';
  timingLabel: string = '计时中';
}

export class WidgetGlance {
  static async publish(
    context: common.Context,
    todayCount: number,
    remainText: string,
    running: boolean,
    brandTitle: string = '',
    countLine: string = '',
    remainLine: string = '',
    tapOpen: string = '',
    streakDays: number = 0,
    streakLine: string = '',
    tapScene: string = 'toilet',
    startToilet: string = '',
    startBrush: string = '',
    startWash: string = '',
    pauseLabel: string = '',
    paused: boolean = false,
    resumeLabel: string = '',
    timingLabel: string = ''
  ): Promise<void> {
    try {
      const pref = await preferences.getPreferences(context, STORE);
      const count = Math.max(0, Math.floor(todayCount));
      const streak = Math.max(0, Math.floor(streakDays));
      const remain = remainText ? remainText : '';
      const isRunning = !!running;
      const isPaused = !!paused && !isRunning;
      const active = isRunning || isPaused;
      const brand = brandTitle.length > 0 ? brandTitle : '计时器';
      const countL = countLine.length > 0 ? countLine : `今日 ${count} 次`;
      const streakL = streakLine.length > 0
        ? streakLine
        : (streak > 0 ? `${streak} 天连续` : '');
      const remainL = remainLine.length > 0
        ? remainLine
        : (active && remain.length > 0 ? `剩余 ${remain}` : '');
      const tap = tapOpen.length > 0 ? tapOpen : '轻触打开';
      const scene = tapScene.length > 0 ? tapScene : 'toilet';
      const toiletL = startToilet.length > 0 ? startToilet : '开始';
      const brushL = startBrush.length > 0 ? startBrush : '刷牙';
      const washL = startWash.length > 0 ? startWash : '洗手';
      const pauseL = pauseLabel.length > 0 ? pauseLabel : '暂停';
      const resumeL = resumeLabel.length > 0 ? resumeLabel : '继续';
      const timingL = timingLabel.length > 0 ? timingLabel : '计时中';
      await pref.put(TODAY_COUNT_KEY, count);
      await pref.put(STREAK_KEY, streak);
      await pref.put(REMAIN_TEXT_KEY, remain);
      await pref.put(RUNNING_KEY, isRunning);
      await pref.put(PAUSED_KEY, isPaused);
      await pref.put(BRAND_KEY, brand);
      await pref.put(COUNT_LINE_KEY, countL);
      await pref.put(STREAK_LINE_KEY, streakL);
      await pref.put(REMAIN_LINE_KEY, remainL);
      await pref.put(TAP_OPEN_KEY, tap);
      await pref.put(TAP_SCENE_KEY, scene);
      await pref.put(START_TOILET_KEY, toiletL);
      await pref.put(START_BRUSH_KEY, brushL);
      await pref.put(START_WASH_KEY, washL);
      await pref.put(PAUSE_LABEL_KEY, pauseL);
      await pref.put(RESUME_LABEL_KEY, resumeL);
      await pref.put(TIMING_LABEL_KEY, timingL);
      await pref.flush();
      const ids = await WidgetGlance.readFormIds(pref);
      const data = new WidgetGlanceData();
      data.todayCount = count;
      data.streakDays = streak;
      data.remainText = remain;
      data.running = isRunning;
      data.paused = isPaused;
      data.brandTitle = brand;
      data.countLine = countL;
      data.streakLine = streakL;
      data.remainLine = remainL;
      data.tapOpen = tap;
      data.tapScene = scene;
      data.startToilet = toiletL;
      data.startBrush = brushL;
      data.startWash = washL;
      data.pauseLabel = pauseL;
      data.resumeLabel = resumeL;
      data.timingLabel = timingL;
      for (let i = 0; i < ids.length; i++) {
        await WidgetGlance.pushFormData(ids[i], data);
      }
    } catch (e) {
      hilog.warn(LOG_DOMAIN, LOG_TAG, 'publish failed %{public}s', JSON.stringify(e));
    }
  }

  static async registerForm(context: common.Context, formId: string): Promise<void> {
    if (!formId) {
      return;
    }
    try {
      const pref = await preferences.getPreferences(context, STORE);
      const ids = await WidgetGlance.readFormIds(pref);
      if (ids.indexOf(formId) < 0) {
        ids.push(formId);
        await pref.put(FORM_IDS_KEY, JSON.stringify(ids));
        await pref.flush();
      }
    } catch (e) {
      hilog.warn(LOG_DOMAIN, LOG_TAG, 'registerForm failed %{public}s', JSON.stringify(e));
    }
  }

  static async unregisterForm(context: common.Context, formId: string): Promise<void> {
    if (!formId) {
      return;
    }
    try {
      const pref = await preferences.getPreferences(context, STORE);
      const ids = await WidgetGlance.readFormIds(pref);
      const next = ids.filter((id: string) => id !== formId);
      await pref.put(FORM_IDS_KEY, JSON.stringify(next));
      await pref.flush();
    } catch (e) {
      hilog.warn(LOG_DOMAIN, LOG_TAG, 'unregisterForm failed %{public}s', JSON.stringify(e));
    }
  }

  static async read(context: common.Context): Promise<WidgetGlanceData> {
    const data = new WidgetGlanceData();
    try {
      const pref = await preferences.getPreferences(context, STORE);
      await WidgetGlance.fillFromPrefAsync(data, pref);
    } catch (_) {
    }
    return data;
  }

  /** Sync snapshot for FormExtensionAbility.onAddForm (must return immediately). */
  static readSync(context: common.Context): WidgetGlanceData {
    const data = new WidgetGlanceData();
    try {
      const pref = preferences.getPreferencesSync(context, { name: STORE });
      data.todayCount = Math.max(0, Math.floor(Number(pref.getSync(TODAY_COUNT_KEY, 0) ?? 0)));
      data.streakDays = Math.max(0, Math.floor(Number(pref.getSync(STREAK_KEY, 0) ?? 0)));
      data.remainText = String(pref.getSync(REMAIN_TEXT_KEY, '') ?? '');
      data.running = Boolean(pref.getSync(RUNNING_KEY, false) ?? false);
      data.paused = Boolean(pref.getSync(PAUSED_KEY, false) ?? false);
      data.brandTitle = String(pref.getSync(BRAND_KEY, '计时器') ?? '计时器');
      data.countLine = String(pref.getSync(COUNT_LINE_KEY, '') ?? '');
      data.streakLine = String(pref.getSync(STREAK_LINE_KEY, '') ?? '');
      data.remainLine = String(pref.getSync(REMAIN_LINE_KEY, '') ?? '');
      data.tapOpen = String(pref.getSync(TAP_OPEN_KEY, '轻触打开') ?? '轻触打开');
      data.tapScene = String(pref.getSync(TAP_SCENE_KEY, 'toilet') ?? 'toilet');
      data.startToilet = String(pref.getSync(START_TOILET_KEY, '开始') ?? '开始');
      data.startBrush = String(pref.getSync(START_BRUSH_KEY, '刷牙') ?? '刷牙');
      data.startWash = String(pref.getSync(START_WASH_KEY, '洗手') ?? '洗手');
      data.pauseLabel = String(pref.getSync(PAUSE_LABEL_KEY, '暂停') ?? '暂停');
      data.resumeLabel = String(pref.getSync(RESUME_LABEL_KEY, '继续') ?? '继续');
      data.timingLabel = String(pref.getSync(TIMING_LABEL_KEY, '计时中') ?? '计时中');
    } catch (_) {
    }
    return data;
  }

  static bindingPayload(data: WidgetGlanceData): Record<string, Object> {
    const payload: Record<string, Object> = {};
    payload['todayCount'] = data.todayCount;
    payload['streakDays'] = data.streakDays;
    payload['remainText'] = data.remainText;
    payload['running'] = data.running;
    payload['paused'] = data.paused;
    payload['brandTitle'] = data.brandTitle.length > 0 ? data.brandTitle : '计时器';
    payload['countLine'] = data.countLine.length > 0
      ? data.countLine
      : `今日 ${data.todayCount} 次`;
    payload['streakLine'] = data.streakLine.length > 0
      ? data.streakLine
      : (data.streakDays > 0 ? `${data.streakDays} 天连续` : '');
    payload['remainLine'] = data.remainLine.length > 0
      ? data.remainLine
      : ((data.running || data.paused) && data.remainText.length > 0 ? `剩余 ${data.remainText}` : '');
    payload['tapOpen'] = data.tapOpen.length > 0 ? data.tapOpen : '轻触打开';
    payload['tapScene'] = data.tapScene.length > 0 ? data.tapScene : 'toilet';
    payload['startToilet'] = data.startToilet.length > 0 ? data.startToilet : '开始';
    payload['startBrush'] = data.startBrush.length > 0 ? data.startBrush : '刷牙';
    payload['startWash'] = data.startWash.length > 0 ? data.startWash : '洗手';
    payload['pauseLabel'] = data.pauseLabel.length > 0 ? data.pauseLabel : '暂停';
    payload['resumeLabel'] = data.resumeLabel.length > 0 ? data.resumeLabel : '继续';
    payload['timingLabel'] = data.timingLabel.length > 0 ? data.timingLabel : '计时中';
    return payload;
  }

  static async pushForm(
    formId: string,
    todayCount: number,
    remainText: string,
    running: boolean
  ): Promise<void> {
    const data = new WidgetGlanceData();
    data.todayCount = Math.max(0, Math.floor(todayCount));
    data.remainText = remainText ? remainText : '';
    data.running = !!running;
    data.countLine = `今日 ${data.todayCount} 次`;
    data.remainLine = data.running && data.remainText.length > 0
      ? `剩余 ${data.remainText}`
      : '';
    await WidgetGlance.pushFormData(formId, data);
  }

  static async pushFormData(formId: string, data: WidgetGlanceData): Promise<void> {
    if (!formId) {
      return;
    }
    try {
      const binding = formBindingData.createFormBindingData(WidgetGlance.bindingPayload(data));
      await formProvider.updateForm(formId, binding);
    } catch (e) {
      hilog.warn(LOG_DOMAIN, LOG_TAG, 'updateForm %{public}s failed %{public}s', formId, JSON.stringify(e));
    }
  }

  private static async fillFromPrefAsync(
    data: WidgetGlanceData,
    pref: preferences.Preferences
  ): Promise<void> {
    data.todayCount = Math.max(0, Math.floor(Number(await pref.get(TODAY_COUNT_KEY, 0) ?? 0)));
    data.streakDays = Math.max(0, Math.floor(Number(await pref.get(STREAK_KEY, 0) ?? 0)));
    data.remainText = String(await pref.get(REMAIN_TEXT_KEY, '') ?? '');
    data.running = Boolean(await pref.get(RUNNING_KEY, false) ?? false);
    data.paused = Boolean(await pref.get(PAUSED_KEY, false) ?? false);
    data.brandTitle = String(await pref.get(BRAND_KEY, '计时器') ?? '计时器');
    data.countLine = String(await pref.get(COUNT_LINE_KEY, '') ?? '');
    data.streakLine = String(await pref.get(STREAK_LINE_KEY, '') ?? '');
    data.remainLine = String(await pref.get(REMAIN_LINE_KEY, '') ?? '');
    data.tapOpen = String(await pref.get(TAP_OPEN_KEY, '轻触打开') ?? '轻触打开');
    data.tapScene = String(await pref.get(TAP_SCENE_KEY, 'toilet') ?? 'toilet');
    data.startToilet = String(await pref.get(START_TOILET_KEY, '开始') ?? '开始');
    data.startBrush = String(await pref.get(START_BRUSH_KEY, '刷牙') ?? '刷牙');
    data.startWash = String(await pref.get(START_WASH_KEY, '洗手') ?? '洗手');
    data.pauseLabel = String(await pref.get(PAUSE_LABEL_KEY, '暂停') ?? '暂停');
    data.resumeLabel = String(await pref.get(RESUME_LABEL_KEY, '继续') ?? '继续');
    data.timingLabel = String(await pref.get(TIMING_LABEL_KEY, '计时中') ?? '计时中');
  }

  private static async readFormIds(pref: preferences.Preferences): Promise<string[]> {
    const raw = String(await pref.get(FORM_IDS_KEY, '[]') ?? '[]');
    try {
      const parsed: Object = JSON.parse(raw) as Object;
      if (!Array.isArray(parsed)) {
        return [];
      }
      const list = parsed as Object[];
      const out: string[] = [];
      for (let i = 0; i < list.length; i++) {
        const id = String(list[i] ?? '');
        if (id.length > 0 && out.indexOf(id) < 0) {
          out.push(id);
        }
      }
      return out;
    } catch (_) {
      return [];
    }
  }
}
