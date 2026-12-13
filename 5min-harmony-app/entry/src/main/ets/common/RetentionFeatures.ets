/**
 * Copyright 2026 MA HONG
 * Licensed under the Apache License, Version 2.0
 *
 * Retention helpers (mirror web retention.js):
 * streak milestones · daily nudge prefs · week insight · in-app nudge.
 *
 * Prefs persist via PrefsStore (`5min.nudge_*` / `5min.milestone_seen`).
 * P2 note: full multi-device distributed timer is deferred; widget + deep link
 * cover cross-surface revisit for now.
 */

import { weekKey } from './P0Features';
import { HistoryItem } from './HistoryStore';

export const NUDGE_ENABLED_KEY: string = '5min.nudge_enabled';
export const NUDGE_HOUR_KEY: string = '5min.nudge_hour';
export const NUDGE_DAYS_KEY: string = '5min.nudge_days';
export const QUIET_ENABLED_KEY: string = '5min.focus_quiet_enabled';
export const QUIET_START_KEY: string = '5min.focus_quiet_start';
export const QUIET_END_KEY: string = '5min.focus_quiet_end';
export const MILESTONE_SEEN_KEY: string = '5min.milestone_seen';
export const NUDGE_BANNER_DISMISS_KEY: string = '5min.nudge_banner_dismissed_day';

/** Streak milestones (local calendar days). */
export const MILESTONES: number[] = [3, 7, 14, 30];

export const NUDGE_DAYS_EVERYDAY: string = 'everyday';
export const NUDGE_DAYS_WEEKDAYS: string = 'weekdays';
export const NUDGE_DAYS_WEEKENDS: string = 'weekends';

export class DailyTip {
  slug: string = '';
  titleKey: string = '';

  constructor(slug: string, titleKey: string) {
    this.slug = slug;
    this.titleKey = titleKey;
  }
}

/** Mirrors web retention.js DAILY_TIPS (includes story tips). */
export const DAILY_TIPS: DailyTip[] = [
  new DailyTip('why-5-minutes', 'tipWhy5'),
  new DailyTip('phone-and-time', 'tipPhoneTime'),
  new DailyTip('stand-up-habit', 'tipStandUp'),
  new DailyTip('start-timer-first', 'tipStartFirst'),
  new DailyTip('phone-aside', 'tipPhoneAside'),
  new DailyTip('short-scene-practice', 'tipShortScene'),
  new DailyTip('handwash-as-end', 'tipHandwash'),
  new DailyTip('choose-reminder', 'tipReminder'),
  new DailyTip('watch-the-trend', 'tipTrend'),
  new DailyTip('scene-beyond-toilet', 'tipBeyond'),
  new DailyTip('story-ouyang-san-shang', 'tipStoryOuyang'),
  new DailyTip('story-rome-cloaca', 'tipStoryRome'),
  new DailyTip('story-harrington-flush', 'tipStoryHarrington'),
  new DailyTip('story-zen-toilet', 'tipStoryZen'),
  new DailyTip('story-harappa', 'tipStoryHarappa'),
  new DailyTip('story-japan-toire', 'tipStoryJapan')
];

export function dailyTipForToday(nowMs?: number): DailyTip {
  const d = new Date(nowMs !== undefined ? nowMs : Date.now());
  const start = new Date(d.getFullYear(), 0, 0);
  const day = Math.floor((d.getTime() - start.getTime()) / 86400000);
  const tips = DAILY_TIPS;
  if (tips.length === 0) {
    return new DailyTip('why-5-minutes', 'tipWhy5');
  }
  const idx = ((day % tips.length) + tips.length) % tips.length;
  return tips[idx];
}

export class WeekInsight {
  thisCount: number = 0;
  lastCount: number = 0;
  thisMins: number = 0;
  lastMins: number = 0;
  delta: number = 0;
}

export function normalizeNudgeDays(mode: string): string {
  if (mode === NUDGE_DAYS_WEEKDAYS || mode === NUDGE_DAYS_WEEKENDS) {
    return mode;
  }
  return NUDGE_DAYS_EVERYDAY;
}

export function clampNudgeHour(hour: number): number {
  const n = Math.floor(Number(hour));
  if (isNaN(n)) {
    return 9;
  }
  return Math.max(0, Math.min(23, n));
}

export function clampQuietHour(hour: number, fallback: number): number {
  const n = Math.floor(Number(hour));
  if (isNaN(n)) {
    return fallback;
  }
  return Math.max(0, Math.min(23, n));
}

/** True when local hour falls in quiet window (supports overnight start>end). */
export function isInFocusQuietHours(
  enabled: boolean,
  startHour: number,
  endHour: number,
  now?: Date
): boolean {
  if (!enabled) {
    return false;
  }
  const when = now ? now : new Date();
  const h = when.getHours();
  const start = clampQuietHour(startHour, 22);
  const end = clampQuietHour(endHour, 7);
  if (start === end) {
    return false;
  }
  if (start < end) {
    return h >= start && h < end;
  }
  return h >= start || h < end;
}

export function effectiveNudgeHour(
  hour: number,
  quietEnabled: boolean,
  quietStart: number,
  quietEnd: number
): number {
  const h = clampNudgeHour(hour);
  if (!quietEnabled) {
    return h;
  }
  const start = clampQuietHour(quietStart, 22);
  const end = clampQuietHour(quietEnd, 7);
  if (start === end) {
    return h;
  }
  const inQuiet = start < end ? (h >= start && h < end) : (h >= start || h < end);
  return inQuiet ? end : h;
}

/** Highest milestone reached by streak, or 0. */
export function milestoneForStreak(streak: number): number {
  const n = Math.max(0, Math.floor(Number(streak) || 0));
  let hit = 0;
  for (let i = 0; i < MILESTONES.length; i++) {
    if (n >= MILESTONES[i]) {
      hit = MILESTONES[i];
    }
  }
  return hit;
}

/** Next milestone above streak, or 0 if past 30. */
export function nextMilestone(streak: number): number {
  const n = Math.max(0, Math.floor(Number(streak) || 0));
  for (let i = 0; i < MILESTONES.length; i++) {
    if (n < MILESTONES[i]) {
      return MILESTONES[i];
    }
  }
  return 0;
}

export function dayKeyFromMs(ms: number): string {
  const d = new Date(ms);
  const y = d.getFullYear();
  const m = (d.getMonth() + 1).toString().padStart(2, '0');
  const day = d.getDate().toString().padStart(2, '0');
  return `${y}-${m}-${day}`;
}

export function dayKeyNow(nowMs?: number): string {
  return dayKeyFromMs(nowMs !== undefined ? nowMs : Date.now());
}

/** True when yesterday had a session but today does not (streak can still continue). */
export function canRecoverStreakToday(list: HistoryItem[]): boolean {
  const rows = list ? list : [];
  if (rows.length === 0) {
    return false;
  }
  const days: Record<string, boolean> = {};
  for (let i = 0; i < rows.length; i++) {
    days[dayKeyFromMs(rows[i].at)] = true;
  }
  const today = new Date();
  today.setHours(0, 0, 0, 0);
  const todayKey = dayKeyFromMs(today.getTime());
  if (days[todayKey]) {
    return false;
  }
  const yday = new Date(today);
  yday.setDate(yday.getDate() - 1);
  return !!days[dayKeyFromMs(yday.getTime())];
}

/**
 * Compare this Monday-week vs previous Monday-week within history window.
 */
export function weekInsight(list: HistoryItem[]): WeekInsight {
  const rows = list ? list : [];
  const thisMonday = weekKey();
  const prev = new Date(`${thisMonday}T00:00:00`);
  prev.setDate(prev.getDate() - 7);
  const lastMonday = weekKey(prev.getTime());
  const thisEnd = new Date(`${thisMonday}T00:00:00`);
  thisEnd.setDate(thisEnd.getDate() + 7);
  const lastEnd = new Date(`${thisMonday}T00:00:00`);
  const thisStart = Date.parse(`${thisMonday}T00:00:00`);
  const lastStart = Date.parse(`${lastMonday}T00:00:00`);

  const out = new WeekInsight();
  for (let i = 0; i < rows.length; i++) {
    const row = rows[i];
    const at = row.at;
    const mins = row.minutes || 0;
    if (at >= thisStart && at < thisEnd.getTime()) {
      out.thisCount += 1;
      out.thisMins += mins;
    } else if (at >= lastStart && at < lastEnd.getTime()) {
      out.lastCount += 1;
      out.lastMins += mins;
    }
  }
  out.delta = out.thisCount - out.lastCount;
  return out;
}

/** Whether today is a nudge day given mode (JS getDay: 0=Sun). */
export function isNudgeDay(mode: string, now?: Date): boolean {
  const when = now ? now : new Date();
  const dow = when.getDay();
  const weekday = dow >= 1 && dow <= 5;
  const normalized = normalizeNudgeDays(mode);
  if (normalized === NUDGE_DAYS_WEEKDAYS) {
    return weekday;
  }
  if (normalized === NUDGE_DAYS_WEEKENDS) {
    return !weekday;
  }
  return true;
}

/**
 * Soft in-app nudge: enabled, correct day, at/after hour, and no session today.
 */
export function shouldShowInAppNudge(
  enabled: boolean,
  hour: number,
  daysMode: string,
  todayCount: number,
  now?: Date,
  quietEnabled: boolean = false,
  quietStart: number = 22,
  quietEnd: number = 7
): boolean {
  if (!enabled) {
    return false;
  }
  const when = now ? now : new Date();
  if (isInFocusQuietHours(quietEnabled, quietStart, quietEnd, when)) {
    return false;
  }
  if (!isNudgeDay(daysMode, when)) {
    return false;
  }
  const effective = effectiveNudgeHour(hour, quietEnabled, quietStart, quietEnd);
  if (when.getHours() < effective) {
    return false;
  }
  return todayCount <= 0;
}

/**
 * If streak exactly equals a milestone not yet celebrated, return it.
 * Caller must persist seen map via PrefsStore after a hit.
 */
export function consumeNewMilestoneFromSeen(
  streak: number,
  seenRaw: string
): [number, string] {
  const n = Math.floor(Number(streak) || 0);
  let isMilestone = false;
  for (let i = 0; i < MILESTONES.length; i++) {
    if (MILESTONES[i] === n) {
      isMilestone = true;
      break;
    }
  }
  if (!isMilestone) {
    return [0, seenRaw];
  }
  let seen: Record<string, number> = {};
  try {
    if (seenRaw) {
      const parsed: Object = JSON.parse(seenRaw) as Object;
      if (parsed && typeof parsed === 'object' && !Array.isArray(parsed)) {
        seen = parsed as Record<string, number>;
      }
    }
  } catch (_) {
    seen = {};
  }
  const key = `${n}`;
  if (seen[key]) {
    return [0, seenRaw];
  }
  seen[key] = Date.now();
  return [n, JSON.stringify(seen)];
}

/** HarmonyOS ReminderRequestAlarm daysOfWeek: 1=Mon … 7=Sun. */
export function nudgeDaysOfWeek(mode: string): number[] {
  const normalized = normalizeNudgeDays(mode);
  if (normalized === NUDGE_DAYS_WEEKDAYS) {
    return [1, 2, 3, 4, 5];
  }
  if (normalized === NUDGE_DAYS_WEEKENDS) {
    return [6, 7];
  }
  return [1, 2, 3, 4, 5, 6, 7];
}

/**
 * Next matching local Date for habit nudge (today at hour if still ahead, else next matching day).
 */
export function nextNudgeTrigger(
  hour: number,
  daysMode: string,
  now?: Date,
  quietEnabled: boolean = false,
  quietStart: number = 22,
  quietEnd: number = 7
): Date {
  const when = now ? new Date(now.getTime()) : new Date();
  const h = effectiveNudgeHour(hour, quietEnabled, quietStart, quietEnd);
  const candidate = new Date(when.getTime());
  candidate.setSeconds(0, 0);
  candidate.setMinutes(0);
  candidate.setHours(h);
  for (let i = 0; i < 8; i++) {
    const day = new Date(candidate.getTime());
    day.setDate(candidate.getDate() + i);
    day.setHours(h, 0, 0, 0);
    if (!isNudgeDay(daysMode, day)) {
      continue;
    }
    if (isInFocusQuietHours(quietEnabled, quietStart, quietEnd, day)) {
      continue;
    }
    if (day.getTime() > when.getTime()) {
      return day;
    }
  }
  // Fallback: tomorrow at hour
  const fallback = new Date(when.getTime());
  fallback.setDate(fallback.getDate() + 1);
  fallback.setHours(h, 0, 0, 0);
  return fallback;
}
