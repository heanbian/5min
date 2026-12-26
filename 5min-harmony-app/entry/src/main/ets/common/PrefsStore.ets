import { preferences } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';
import { util } from '@kit.ArkTS';
import {
  OVERTIME_STATS_KEY,
  OVERTIME_INSIGHT_KEY,
  STAND_RITUAL_KEY,
  ALERT_PROFILE_KEY,
  RITUAL_BASIC,
  PROFILE_NORMAL,
  OvertimeStats,
  weekKey,
  emptyOvertimeStats,
  normalizeStandRitual,
  normalizeAlertProfile
} from './P0Features';
import {
  NUDGE_ENABLED_KEY,
  NUDGE_HOUR_KEY,
  NUDGE_DAYS_KEY,
  QUIET_ENABLED_KEY,
  QUIET_START_KEY,
  QUIET_END_KEY,
  MILESTONE_SEEN_KEY,
  NUDGE_BANNER_DISMISS_KEY,
  NUDGE_DAYS_EVERYDAY,
  clampNudgeHour,
  clampQuietHour,
  normalizeNudgeDays,
  consumeNewMilestoneFromSeen
} from './RetentionFeatures';

const STORE = '5min_prefs';

/** Parsed recovery code (deviceId:deviceSecret). */
export class RecoveryCreds {
  deviceId: string = '';
  deviceSecret: string = '';

  constructor(deviceId: string, deviceSecret: string) {
    this.deviceId = deviceId;
    this.deviceSecret = deviceSecret;
  }
}

export class TimerSessionSnapshot {
  running: boolean = false;
  paused: boolean = false;
  endAt: number = 0;
  remainMs: number = 0;
  totalMs: number = 0;
  sceneId: string = '';
}

export class CustomScene {
  id: string = '';
  name: string = '';
  min: number = 5;

  static readonly GROUP_ID: string = 'custom';
  static readonly ID_PREFIX: string = 'custom_';
  static readonly MAX_COUNT: number = 30;
  static readonly MAX_NAME_LENGTH: number = 24;

  constructor(id: string, name: string, min: number) {
    this.id = id;
    this.name = name;
    this.min = min;
  }

  static makeId(): string {
    return `${CustomScene.ID_PREFIX}${util.generateRandomUUID().toLowerCase()}`;
  }

  static clampMinutes(value: number): number {
    if (isNaN(value)) {
      return 1;
    }
    return Math.max(1, Math.min(90, Math.floor(value)));
  }

  static normalizedName(raw: string): string {
    const trimmed = raw.trim();
    if (trimmed.length <= CustomScene.MAX_NAME_LENGTH) {
      return trimmed;
    }
    return trimmed.substring(0, CustomScene.MAX_NAME_LENGTH);
  }

  /** Pack scenes used catalog labels such as "洗碗 · 15 分钟"; show the scene title only. */
  static displayName(name: string, min: number, unit: string): string {
    const raw = name.trim();
    if (!raw) {
      return '';
    }
    const current = ` · ${min} ${unit}`;
    if (unit.length > 0 && raw.endsWith(current)) {
      const base = raw.substring(0, raw.length - current.length).trim();
      return base.length > 0 ? base : raw;
    }
    const idx = raw.lastIndexOf(' · ');
    if (idx > 0) {
      const tail = raw.substring(idx + 3).trim();
      let i = 0;
      while (i < tail.length) {
        const ch = tail.charAt(i);
        if (ch < '0' || ch > '9') {
          break;
        }
        i += 1;
      }
      if (i > 0 && i < tail.length && tail.charAt(i) === ' ') {
        const unitPart = tail.substring(i + 1).trim();
        if (unitPart.length > 0 && unitPart.indexOf(' ') < 0) {
          const base = raw.substring(0, idx).trim();
          return base.length > 0 ? base : raw;
        }
      }
    }
    return raw;
  }
}

export const STORAGE_MODE_LOCAL: string = 'local';
export const STORAGE_MODE_CLOUD: string = 'cloud';

/** App settings only; session history lives in HistoryStore (RDB). */
export class PrefsStore {
  private pref: preferences.Preferences | null = null;

  async init(context: common.UIAbilityContext): Promise<void> {
    this.pref = await preferences.getPreferences(context, STORE);
    await this.migrateFinishAlertPrefsIfNeeded();
  }

  async getStorageMode(): Promise<string> {
    const mode = String(await this.pref?.get('storage_mode', STORAGE_MODE_LOCAL) ?? STORAGE_MODE_LOCAL);
    return mode === STORAGE_MODE_CLOUD ? STORAGE_MODE_CLOUD : STORAGE_MODE_LOCAL;
  }

  async setStorageMode(mode: string): Promise<void> {
    const next = mode === STORAGE_MODE_CLOUD ? STORAGE_MODE_CLOUD : STORAGE_MODE_LOCAL;
    await this.pref?.put('storage_mode', next);
    await this.pref?.flush();
  }

  async getDeviceId(): Promise<string> {
    return String(await this.pref?.get('device_id', '') ?? '');
  }

  async getDeviceSecret(): Promise<string> {
    return String(await this.pref?.get('device_secret', '') ?? '');
  }

  async setDeviceCredentials(deviceId: string, deviceSecret: string): Promise<void> {
    await this.pref?.put('device_id', deviceId);
    await this.pref?.put('device_secret', deviceSecret);
    await this.pref?.flush();
  }

  /** Drop cloud identity when leaving cloud mode (local-only must not keep secrets). */
  async clearDeviceCredentials(): Promise<void> {
    await this.pref?.put('device_id', '');
    await this.pref?.put('device_secret', '');
    await this.pref?.flush();
  }

  /** Recovery code: deviceId:deviceSecret */
  async formatRecoveryCode(): Promise<string> {
    const id = await this.getDeviceId();
    const secret = await this.getDeviceSecret();
    if (!id || !secret) {
      return '';
    }
    return `${id}:${secret}`;
  }

  parseRecoveryCode(raw: string): RecoveryCreds | null {
    // Align with MP/web: strip all whitespace, UUID v1–v5, hex secret 32–128.
    const text = String(raw || '').trim().replace(/\s+/g, '');
    const idx = text.indexOf(':');
    if (idx <= 0) {
      return null;
    }
    const deviceId = text.substring(0, idx);
    const deviceSecret = text.substring(idx + 1);
    if (!/^[0-9a-f]{8}-[0-9a-f]{4}-[1-5][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i.test(deviceId)) {
      return null;
    }
    if (!/^[0-9a-f]{32,128}$/i.test(deviceSecret)) {
      return null;
    }
    // Reject all-zero / broken CSPRNG leftovers.
    if (/^0{8}-0{4}-4000-8000-0{12}$/i.test(deviceId)) {
      return null;
    }
    if (/^0+$/i.test(deviceSecret)) {
      return null;
    }
    return new RecoveryCreds(deviceId, deviceSecret);
  }

  private async migrateFinishAlertPrefsIfNeeded(): Promise<void> {
    const hasTone = await this.pref?.has('finish_tone');
    if (hasTone) {
      return;
    }
    const ambient = String(await this.pref?.get('ambient', 'off') ?? 'off');
    const legacyTone = ambient !== 'off';
    await this.pref?.put('finish_tone', legacyTone);
    await this.pref?.put('finish_vibrate', true);
    await this.pref?.put('finish_notify', true);
    await this.pref?.flush();
  }

  async getFinishTone(): Promise<boolean> {
    if (!(await this.pref?.has('finish_tone'))) {
      await this.migrateFinishAlertPrefsIfNeeded();
    }
    return Boolean(await this.pref?.get('finish_tone', true) ?? true);
  }

  async setFinishTone(on: boolean): Promise<void> {
    await this.pref?.put('finish_tone', on);
    await this.pref?.flush();
  }

  async getFinishVibrate(): Promise<boolean> {
    if (!(await this.pref?.has('finish_vibrate'))) {
      await this.migrateFinishAlertPrefsIfNeeded();
    }
    return Boolean(await this.pref?.get('finish_vibrate', true) ?? true);
  }

  async setFinishVibrate(on: boolean): Promise<void> {
    await this.pref?.put('finish_vibrate', on);
    await this.pref?.flush();
  }

  async getFinishNotify(): Promise<boolean> {
    if (!(await this.pref?.has('finish_notify'))) {
      await this.migrateFinishAlertPrefsIfNeeded();
    }
    return Boolean(await this.pref?.get('finish_notify', true) ?? true);
  }

  async setFinishNotify(on: boolean): Promise<void> {
    await this.pref?.put('finish_notify', on);
    await this.pref?.flush();
  }

  async getLocale(): Promise<string> {
    return String(await this.pref?.get('locale', '') ?? '');
  }

  async setLocale(code: string): Promise<void> {
    await this.pref?.put('locale', code);
    await this.pref?.flush();
  }

  async getAmbient(): Promise<string> {
    return String(await this.pref?.get('ambient', 'off') ?? 'off');
  }

  async setAmbient(mode: string): Promise<void> {
    await this.pref?.put('ambient', mode);
    await this.pref?.flush();
  }

  async getCustomMin(fallback: number = 5): Promise<number> {
    const n = Number(await this.pref?.get('custom_min', fallback) ?? fallback);
    if (isNaN(n) || n < 1) {
      return fallback;
    }
    return Math.min(90, Math.floor(n));
  }

  async setCustomMin(min: number): Promise<void> {
    const n = CustomScene.clampMinutes(min);
    await this.pref?.put('custom_min', n);
    await this.pref?.flush();
  }

  async getCustomScenes(): Promise<CustomScene[]> {
    const raw = String(await this.pref?.get('custom_scenes', '') ?? '');
    if (!raw) {
      return [];
    }
    try {
      const parsed: Object = JSON.parse(raw) as Object;
      if (!Array.isArray(parsed)) {
        return [];
      }
      const list = parsed as Record<string, Object>[];
      const out: CustomScene[] = [];
      for (let i = 0; i < list.length && out.length < CustomScene.MAX_COUNT; i++) {
        const item = list[i];
        if (!item) {
          continue;
        }
        const idRaw = String(item['id'] ?? '');
        const name = CustomScene.normalizedName(String(item['name'] ?? ''));
        const min = CustomScene.clampMinutes(Number(item['min'] ?? 5));
        if (!name) {
          continue;
        }
        out.push(new CustomScene(idRaw.length > 0 ? idRaw : CustomScene.makeId(), name, min));
      }
      return out;
    } catch (_) {
      return [];
    }
  }

  async setCustomScenes(scenes: CustomScene[]): Promise<void> {
    const cleaned: CustomScene[] = [];
    for (let i = 0; i < scenes.length && cleaned.length < CustomScene.MAX_COUNT; i++) {
      const scene = scenes[i];
      const name = CustomScene.normalizedName(scene.name);
      if (!name) {
        continue;
      }
      const id = scene.id && scene.id.length > 0 ? scene.id : CustomScene.makeId();
      cleaned.push(new CustomScene(id, name, CustomScene.clampMinutes(scene.min)));
    }
    const payload: Record<string, Object>[] = [];
    for (let i = 0; i < cleaned.length; i++) {
      const row: Record<string, Object> = {};
      row['id'] = cleaned[i].id;
      row['name'] = cleaned[i].name;
      row['min'] = cleaned[i].min;
      payload.push(row);
    }
    await this.pref?.put('custom_scenes', JSON.stringify(payload));
    await this.pref?.put('custom_scenes_migrated', true);
    await this.pref?.flush();
  }

  async isCustomScenesMigrated(): Promise<boolean> {
    return Boolean(await this.pref?.get('custom_scenes_migrated', false) ?? false);
  }

  async markCustomScenesMigrated(): Promise<void> {
    await this.pref?.put('custom_scenes_migrated', true);
    await this.pref?.flush();
  }

  async isPrivacyAccepted(): Promise<boolean> {
    return Boolean(await this.pref?.get('privacy_accepted', false) ?? false);
  }

  async setPrivacyAccepted(ok: boolean): Promise<void> {
    await this.pref?.put('privacy_accepted', ok);
    await this.pref?.flush();
  }

  // --- P0: overtime insight · stand-up ritual · alert profile ---

  async readOvertimeStats(): Promise<OvertimeStats> {
    const key = weekKey();
    const raw = String(await this.pref?.get(OVERTIME_STATS_KEY, '') ?? '');
    if (!raw) {
      return emptyOvertimeStats();
    }
    try {
      const parsed: Object = JSON.parse(raw) as Object;
      const row = parsed as Record<string, Object>;
      const wk = String(row['weekKey'] ?? '');
      if (wk !== key) {
        return emptyOvertimeStats();
      }
      const stats = new OvertimeStats();
      stats.weekKey = wk;
      stats.count = Math.max(0, Math.floor(Number(row['count'] ?? 0)));
      stats.ms = Math.max(0, Math.floor(Number(row['ms'] ?? 0)));
      if (isNaN(stats.count)) {
        stats.count = 0;
      }
      if (isNaN(stats.ms)) {
        stats.ms = 0;
      }
      return stats;
    } catch (_) {
      return emptyOvertimeStats();
    }
  }

  async writeOvertimeStats(stats: OvertimeStats): Promise<void> {
    const payload: Record<string, Object> = {};
    payload['weekKey'] = stats.weekKey;
    payload['count'] = stats.count;
    payload['ms'] = stats.ms;
    await this.pref?.put(OVERTIME_STATS_KEY, JSON.stringify(payload));
    await this.pref?.flush();
  }

  async importOvertimeStats(raw: Record<string, Object> | null | undefined): Promise<void> {
    if (!raw) {
      return;
    }
    const next = new OvertimeStats();
    const wk = String(raw['weekKey'] ?? '');
    next.weekKey = wk.length > 0 ? wk : weekKey();
    next.count = Math.max(0, Math.floor(Number(raw['count'] ?? 0)));
    next.ms = Math.max(0, Math.floor(Number(raw['ms'] ?? 0)));
    if (isNaN(next.count)) {
      next.count = 0;
    }
    if (isNaN(next.ms)) {
      next.ms = 0;
    }
    await this.writeOvertimeStats(next);
  }

  /** Record one overtime burst (ms beyond planned). */
  async recordOvertime(overtimeMs: number): Promise<OvertimeStats> {
    let ms = Math.floor(Number(overtimeMs));
    if (isNaN(ms) || ms < 0) {
      ms = 0;
    }
    if (ms <= 0) {
      return this.readOvertimeStats();
    }
    const cur = await this.readOvertimeStats();
    const next = new OvertimeStats();
    next.weekKey = weekKey();
    next.count = cur.count + 1;
    next.ms = cur.ms + ms;
    await this.writeOvertimeStats(next);
    return next;
  }

  async getShowOvertimeInsight(): Promise<boolean> {
    if (!(await this.pref?.has(OVERTIME_INSIGHT_KEY))) {
      return true;
    }
    return Boolean(await this.pref?.get(OVERTIME_INSIGHT_KEY, true) ?? true);
  }

  async setShowOvertimeInsight(on: boolean): Promise<void> {
    await this.pref?.put(OVERTIME_INSIGHT_KEY, !!on);
    await this.pref?.flush();
  }

  async getStandRitual(): Promise<string> {
    const v = String(await this.pref?.get(STAND_RITUAL_KEY, RITUAL_BASIC) ?? RITUAL_BASIC);
    return normalizeStandRitual(v.length > 0 ? v : RITUAL_BASIC);
  }

  async setStandRitual(mode: string): Promise<void> {
    await this.pref?.put(STAND_RITUAL_KEY, normalizeStandRitual(mode));
    await this.pref?.flush();
  }

  async getAlertProfile(): Promise<string> {
    const v = String(await this.pref?.get(ALERT_PROFILE_KEY, PROFILE_NORMAL) ?? PROFILE_NORMAL);
    return normalizeAlertProfile(v.length > 0 ? v : PROFILE_NORMAL);
  }

  async setAlertProfile(mode: string): Promise<void> {
    await this.pref?.put(ALERT_PROFILE_KEY, normalizeAlertProfile(mode));
    await this.pref?.flush();
  }

  // --- Retention: habit nudge · milestone celebration ---

  async getNudgeEnabled(): Promise<boolean> {
    return Boolean(await this.pref?.get(NUDGE_ENABLED_KEY, false) ?? false);
  }

  async setNudgeEnabled(on: boolean): Promise<void> {
    await this.pref?.put(NUDGE_ENABLED_KEY, !!on);
    await this.pref?.flush();
  }

  async getNudgeHour(): Promise<number> {
    const n = Number(await this.pref?.get(NUDGE_HOUR_KEY, 9) ?? 9);
    return clampNudgeHour(n);
  }

  async setNudgeHour(hour: number): Promise<number> {
    const n = clampNudgeHour(hour);
    await this.pref?.put(NUDGE_HOUR_KEY, n);
    await this.pref?.flush();
    return n;
  }

  async getNudgeDays(): Promise<string> {
    const v = String(await this.pref?.get(NUDGE_DAYS_KEY, NUDGE_DAYS_EVERYDAY) ?? NUDGE_DAYS_EVERYDAY);
    return normalizeNudgeDays(v);
  }

  async setNudgeDays(mode: string): Promise<string> {
    const next = normalizeNudgeDays(mode);
    await this.pref?.put(NUDGE_DAYS_KEY, next);
    await this.pref?.flush();
    return next;
  }

  async getFocusQuietEnabled(): Promise<boolean> {
    return Boolean(await this.pref?.get(QUIET_ENABLED_KEY, false) ?? false);
  }

  async setFocusQuietEnabled(on: boolean): Promise<void> {
    await this.pref?.put(QUIET_ENABLED_KEY, !!on);
    await this.pref?.flush();
  }

  async getFocusQuietStart(): Promise<number> {
    const n = Number(await this.pref?.get(QUIET_START_KEY, 22) ?? 22);
    return clampQuietHour(n, 22);
  }

  async setFocusQuietStart(hour: number): Promise<number> {
    const n = clampQuietHour(hour, 22);
    await this.pref?.put(QUIET_START_KEY, n);
    await this.pref?.flush();
    return n;
  }

  async getFocusQuietEnd(): Promise<number> {
    const n = Number(await this.pref?.get(QUIET_END_KEY, 7) ?? 7);
    return clampQuietHour(n, 7);
  }

  async setFocusQuietEnd(hour: number): Promise<number> {
    const n = clampQuietHour(hour, 7);
    await this.pref?.put(QUIET_END_KEY, n);
    await this.pref?.flush();
    return n;
  }

  async getMilestoneSeenRaw(): Promise<string> {
    return String(await this.pref?.get(MILESTONE_SEEN_KEY, '') ?? '');
  }

  async setMilestoneSeenRaw(raw: string): Promise<void> {
    await this.pref?.put(MILESTONE_SEEN_KEY, raw ? raw : '');
    await this.pref?.flush();
  }

  /**
   * If streak exactly equals a milestone not yet celebrated, mark seen and return it (else 0).
   */
  async consumeNewMilestone(streak: number): Promise<number> {
    const raw = await this.getMilestoneSeenRaw();
    const result = consumeNewMilestoneFromSeen(streak, raw);
    const hit = result[0];
    const nextRaw = result[1];
    if (hit > 0 && nextRaw !== raw) {
      await this.setMilestoneSeenRaw(nextRaw);
    }
    return hit;
  }

  async getNudgeBannerDismissDay(): Promise<string> {
    return String(await this.pref?.get(NUDGE_BANNER_DISMISS_KEY, '') ?? '');
  }

  async setNudgeBannerDismissDay(dayKey: string): Promise<void> {
    await this.pref?.put(NUDGE_BANNER_DISMISS_KEY, dayKey ? dayKey : '');
    await this.pref?.flush();
  }

  async getHabitNudgeReminderId(): Promise<number> {
    const n = Number(await this.pref?.get('5min.habit_nudge_reminder_id', -1) ?? -1);
    if (isNaN(n)) {
      return -1;
    }
    return Math.floor(n);
  }

  async setHabitNudgeReminderId(id: number): Promise<void> {
    await this.pref?.put('5min.habit_nudge_reminder_id', Math.floor(id));
    await this.pref?.flush();
  }

  /** Default false: lock screen and cards hide scene names such as 如厕. */
  async getShowSceneOnSurfaces(): Promise<boolean> {
    return Boolean(await this.pref?.get('show_scene_on_surfaces', false) ?? false);
  }

  async setShowSceneOnSurfaces(on: boolean): Promise<void> {
    await this.pref?.put('show_scene_on_surfaces', !!on);
    await this.pref?.flush();
  }

  async saveTimerSession(
    running: boolean,
    paused: boolean,
    endAt: number,
    remainMs: number,
    totalMs: number,
    sceneId: string
  ): Promise<void> {
    await this.pref?.put('timer_session_running', !!running);
    await this.pref?.put('timer_session_paused', !!paused);
    await this.pref?.put('timer_session_end_at', Math.floor(endAt));
    await this.pref?.put('timer_session_remain_ms', Math.floor(remainMs));
    await this.pref?.put('timer_session_total_ms', Math.floor(totalMs));
    await this.pref?.put('timer_session_scene', sceneId ? sceneId : '');
    await this.pref?.flush();
  }

  async clearTimerSession(): Promise<void> {
    await this.pref?.put('timer_session_running', false);
    await this.pref?.put('timer_session_paused', false);
    await this.pref?.put('timer_session_end_at', 0);
    await this.pref?.put('timer_session_remain_ms', 0);
    await this.pref?.put('timer_session_total_ms', 0);
    await this.pref?.put('timer_session_scene', '');
    await this.pref?.flush();
  }

  async loadTimerSession(): Promise<TimerSessionSnapshot> {
    const snap = new TimerSessionSnapshot();
    snap.running = Boolean(await this.pref?.get('timer_session_running', false) ?? false);
    snap.paused = Boolean(await this.pref?.get('timer_session_paused', false) ?? false);
    snap.endAt = Math.floor(Number(await this.pref?.get('timer_session_end_at', 0) ?? 0));
    snap.remainMs = Math.floor(Number(await this.pref?.get('timer_session_remain_ms', 0) ?? 0));
    snap.totalMs = Math.floor(Number(await this.pref?.get('timer_session_total_ms', 0) ?? 0));
    snap.sceneId = String(await this.pref?.get('timer_session_scene', '') ?? '');
    return snap;
  }

  /** Mine coaching for freeze / reminderAgent reliability (parity with Android batteryOpt). */
  async getBatteryOptDismissed(): Promise<boolean> {
    return Boolean(await this.pref?.get('5min.battery_opt_dismissed', false) ?? false);
  }

  async setBatteryOptDismissed(on: boolean): Promise<void> {
    await this.pref?.put('5min.battery_opt_dismissed', !!on);
    await this.pref?.flush();
  }
}
