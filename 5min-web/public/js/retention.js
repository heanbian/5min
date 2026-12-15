/**
 * Copyright 2026 MA HONG
 * Licensed under the Apache License, Version 2.0
 *
 * Retention helpers: streak milestones · daily nudge prefs · week insight · daily tip.
 */

import { weekKey } from './p0Features.js';
import { getHistory, getStreak, todayStats } from './history.js';

const NUDGE_ENABLED_KEY = '5min.nudge_enabled';
const NUDGE_HOUR_KEY = '5min.nudge_hour';
const NUDGE_DAYS_KEY = '5min.nudge_days';
const QUIET_ENABLED_KEY = '5min.focus_quiet_enabled';
const QUIET_START_KEY = '5min.focus_quiet_start';
const QUIET_END_KEY = '5min.focus_quiet_end';
const MILESTONE_SEEN_KEY = '5min.milestone_seen';

/** Streak milestones (local calendar days). */
export const MILESTONES = [3, 7, 14, 30];

export const NUDGE_DAYS_EVERYDAY = 'everyday';
export const NUDGE_DAYS_WEEKDAYS = 'weekdays';
export const NUDGE_DAYS_WEEKENDS = 'weekends';

const lsGet = (key) => {
  try {
    return localStorage.getItem(key);
  } catch {
    return null;
  }
};

const lsSet = (key, value) => {
  try {
    localStorage.setItem(key, value);
  } catch {
    /* ignore */
  }
};

export const getNudgeEnabled = () => {
  const v = lsGet(NUDGE_ENABLED_KEY);
  if (v === null || v === '') return false;
  return v === '1' || v === 'true';
};

export const setNudgeEnabled = (on) => {
  lsSet(NUDGE_ENABLED_KEY, on ? '1' : '0');
};

export const getNudgeHour = () => {
  const n = Number(lsGet(NUDGE_HOUR_KEY));
  if (!Number.isFinite(n)) return 9;
  return Math.max(0, Math.min(23, Math.floor(n)));
};

export const setNudgeHour = (hour) => {
  const n = Math.max(0, Math.min(23, Math.floor(Number(hour) || 9)));
  lsSet(NUDGE_HOUR_KEY, String(n));
  return n;
};

export const getNudgeDays = () => {
  const v = String(lsGet(NUDGE_DAYS_KEY) || NUDGE_DAYS_EVERYDAY);
  if (v === NUDGE_DAYS_WEEKDAYS || v === NUDGE_DAYS_WEEKENDS) return v;
  return NUDGE_DAYS_EVERYDAY;
};

export const setNudgeDays = (mode) => {
  const next =
    mode === NUDGE_DAYS_WEEKDAYS || mode === NUDGE_DAYS_WEEKENDS
      ? mode
      : NUDGE_DAYS_EVERYDAY;
  lsSet(NUDGE_DAYS_KEY, next);
  return next;
};

export const getFocusQuietEnabled = () => {
  const v = lsGet(QUIET_ENABLED_KEY);
  if (v === null || v === '') return false;
  return v === '1' || v === 'true';
};

export const setFocusQuietEnabled = (on) => {
  lsSet(QUIET_ENABLED_KEY, on ? '1' : '0');
};

export const getFocusQuietStart = () => {
  const v = lsGet(QUIET_START_KEY);
  if (v === null || v === '') return 22;
  const n = Number(v);
  if (!Number.isFinite(n)) return 22;
  return Math.max(0, Math.min(23, Math.floor(n)));
};

/** Reject equal hours (empty window). Returns previous start when rejected. */
export const setFocusQuietStart = (hour) => {
  const raw = Number(hour);
  const n = Number.isFinite(raw)
    ? Math.max(0, Math.min(23, Math.floor(raw)))
    : 22;
  if (n === getFocusQuietEnd()) return getFocusQuietStart();
  lsSet(QUIET_START_KEY, String(n));
  return n;
};

export const getFocusQuietEnd = () => {
  const v = lsGet(QUIET_END_KEY);
  if (v === null || v === '') return 7;
  const n = Number(v);
  if (!Number.isFinite(n)) return 7;
  return Math.max(0, Math.min(23, Math.floor(n)));
};

/** Reject equal hours (empty window). Returns previous end when rejected. */
export const setFocusQuietEnd = (hour) => {
  const raw = Number(hour);
  const n = Number.isFinite(raw)
    ? Math.max(0, Math.min(23, Math.floor(raw)))
    : 7;
  if (n === getFocusQuietStart()) return getFocusQuietEnd();
  lsSet(QUIET_END_KEY, String(n));
  return n;
};

/** Write both bounds together. Equal hours are expanded so the window is never empty. */
export const setFocusQuietWindow = (startHour, endHour) => {
  const startRaw = Number(startHour);
  const endRaw = Number(endHour);
  let start = Number.isFinite(startRaw)
    ? Math.max(0, Math.min(23, Math.floor(startRaw)))
    : 22;
  let end = Number.isFinite(endRaw)
    ? Math.max(0, Math.min(23, Math.floor(endRaw)))
    : 7;
  if (start === end) end = (start + 9) % 24;
  lsSet(QUIET_START_KEY, String(start));
  lsSet(QUIET_END_KEY, String(end));
  return { start, end };
};

/** True when local hour falls in quiet window (supports overnight start>end). */
export const isInFocusQuietHours = (now = new Date()) => {
  if (!getFocusQuietEnabled()) return false;
  const h = now.getHours();
  const start = getFocusQuietStart();
  const end = getFocusQuietEnd();
  if (start === end) return false;
  if (start < end) return h >= start && h < end;
  return h >= start || h < end;
};

/** Nudge fire hour shifted past quiet window when needed. */
export const effectiveNudgeHour = (hour = getNudgeHour()) => {
  const h = Math.max(0, Math.min(23, Math.floor(Number(hour) || 9)));
  if (!getFocusQuietEnabled()) return h;
  const start = getFocusQuietStart();
  const end = getFocusQuietEnd();
  if (start === end) return h;
  const inQuiet = start < end ? h >= start && h < end : h >= start || h < end;
  return inQuiet ? end : h;
};

/** Highest milestone reached by streak, or 0. */
export const milestoneForStreak = (streak) => {
  const n = Math.max(0, Math.floor(Number(streak) || 0));
  let hit = 0;
  for (let i = 0; i < MILESTONES.length; i += 1) {
    if (n >= MILESTONES[i]) hit = MILESTONES[i];
  }
  return hit;
};

/** Next milestone above streak, or null if past 30. */
export const nextMilestone = (streak) => {
  const n = Math.max(0, Math.floor(Number(streak) || 0));
  for (let i = 0; i < MILESTONES.length; i += 1) {
    if (n < MILESTONES[i]) return MILESTONES[i];
  }
  return null;
};

const readSeenMilestones = () => {
  try {
    const raw = lsGet(MILESTONE_SEEN_KEY);
    if (!raw) return {};
    const parsed = JSON.parse(raw);
    return parsed && typeof parsed === 'object' ? parsed : {};
  } catch {
    return {};
  }
};

const writeSeenMilestones = (map) => {
  lsSet(MILESTONE_SEEN_KEY, JSON.stringify(map || {}));
};

/**
 * If streak exactly equals a milestone not yet celebrated, return it and mark seen.
 * @returns {number|null}
 */
export const consumeNewMilestone = (streak) => {
  const n = Math.floor(Number(streak) || 0);
  if (!MILESTONES.includes(n)) return null;
  const seen = readSeenMilestones();
  if (seen[String(n)]) return null;
  seen[String(n)] = Date.now();
  writeSeenMilestones(seen);
  return n;
};

/** True when yesterday had a session but today does not (streak can still continue). */
export const canRecoverStreakToday = (list) => {
  const rows = list || getHistory();
  if (!rows.length) return false;
  const dayKey = (ms) => {
    const d = new Date(ms);
    const y = d.getFullYear();
    const m = String(d.getMonth() + 1).padStart(2, '0');
    const day = String(d.getDate()).padStart(2, '0');
    return `${y}-${m}-${day}`;
  };
  const days = new Set(rows.map((row) => dayKey(row.at)));
  const today = new Date();
  today.setHours(0, 0, 0, 0);
  const todayKey = dayKey(today.getTime());
  if (days.has(todayKey)) return false;
  const yday = new Date(today);
  yday.setDate(yday.getDate() - 1);
  return days.has(dayKey(yday.getTime()));
};

/**
 * Compare this Monday-week vs previous Monday-week within 14-day history.
 * @returns {{ thisCount: number, lastCount: number, thisMins: number, lastMins: number, delta: number }}
 */
export const weekInsight = (list) => {
  const rows = list || getHistory();
  const thisMonday = weekKey();
  const prev = new Date(`${thisMonday}T00:00:00`);
  prev.setDate(prev.getDate() - 7);
  const lastMonday = weekKey(prev.getTime());
  const thisEnd = new Date(`${thisMonday}T00:00:00`);
  thisEnd.setDate(thisEnd.getDate() + 7);
  const lastEnd = new Date(`${thisMonday}T00:00:00`);

  let thisCount = 0;
  let lastCount = 0;
  let thisMins = 0;
  let lastMins = 0;
  for (let i = 0; i < rows.length; i += 1) {
    const row = rows[i];
    const at = row.at;
    const mins = row.minutes || 0;
    if (at >= Date.parse(`${thisMonday}T00:00:00`) && at < thisEnd.getTime()) {
      thisCount += 1;
      thisMins += mins;
    } else if (at >= Date.parse(`${lastMonday}T00:00:00`) && at < lastEnd.getTime()) {
      lastCount += 1;
      lastMins += mins;
    }
  }
  return {
    thisCount,
    lastCount,
    thisMins,
    lastMins,
    delta: thisCount - lastCount,
  };
};

/** Knowledge tips for homepage rotation (zh paths; titles via locale or fixed). */
export const DAILY_TIPS = [
  { slug: 'why-5-minutes', titleKey: 'tipWhy5' },
  { slug: 'phone-and-time', titleKey: 'tipPhoneTime' },
  { slug: 'stand-up-habit', titleKey: 'tipStandUp' },
  { slug: 'start-timer-first', titleKey: 'tipStartFirst' },
  { slug: 'phone-aside', titleKey: 'tipPhoneAside' },
  { slug: 'short-scene-practice', titleKey: 'tipShortScene' },
  { slug: 'handwash-as-end', titleKey: 'tipHandwash' },
  { slug: 'choose-reminder', titleKey: 'tipReminder' },
  { slug: 'watch-the-trend', titleKey: 'tipTrend' },
  { slug: 'scene-beyond-toilet', titleKey: 'tipBeyond' },
  { slug: 'story-ouyang-san-shang', titleKey: 'tipStoryOuyang' },
  { slug: 'story-rome-cloaca', titleKey: 'tipStoryRome' },
  { slug: 'story-harrington-flush', titleKey: 'tipStoryHarrington' },
  { slug: 'story-zen-toilet', titleKey: 'tipStoryZen' },
  { slug: 'story-harappa', titleKey: 'tipStoryHarappa' },
  { slug: 'story-japan-toire', titleKey: 'tipStoryJapan' },
];

export const dailyTipForToday = (now = Date.now()) => {
  const d = new Date(now);
  const start = new Date(d.getFullYear(), 0, 0);
  const day = Math.floor((d.getTime() - start.getTime()) / 86_400_000);
  return DAILY_TIPS[day % DAILY_TIPS.length];
};

/** Whether today is a nudge day given mode (JS getDay: 0=Sun). */
export const isNudgeDay = (mode = getNudgeDays(), now = new Date()) => {
  const dow = now.getDay();
  const weekday = dow >= 1 && dow <= 5;
  if (mode === NUDGE_DAYS_WEEKDAYS) return weekday;
  if (mode === NUDGE_DAYS_WEEKENDS) return !weekday;
  return true;
};

/**
 * Soft in-app nudge: enabled, correct day, at/after hour, and no session today.
 */
export const shouldShowInAppNudge = (now = new Date()) => {
  if (!getNudgeEnabled()) return false;
  if (isInFocusQuietHours(now)) return false;
  if (!isNudgeDay(getNudgeDays(), now)) return false;
  if (now.getHours() < effectiveNudgeHour()) return false;
  const stats = todayStats();
  return stats.count <= 0;
};

export const retentionPrefsPayload = () => ({
  nudgeEnabled: getNudgeEnabled(),
  nudgeHour: getNudgeHour(),
  nudgeDays: getNudgeDays(),
  focusQuietEnabled: getFocusQuietEnabled(),
  focusQuietStart: getFocusQuietStart(),
  focusQuietEnd: getFocusQuietEnd(),
});

export const applyRetentionPrefs = (remote) => {
  if (!remote || typeof remote !== 'object') return;
  if (typeof remote.nudgeEnabled === 'boolean') setNudgeEnabled(remote.nudgeEnabled);
  if (remote.nudgeHour != null) setNudgeHour(remote.nudgeHour);
  if (typeof remote.nudgeDays === 'string') setNudgeDays(remote.nudgeDays);
  if (typeof remote.focusQuietEnabled === 'boolean') {
    setFocusQuietEnabled(remote.focusQuietEnabled);
  }
  if (remote.focusQuietStart != null || remote.focusQuietEnd != null) {
    setFocusQuietWindow(
      remote.focusQuietStart != null ? remote.focusQuietStart : getFocusQuietStart(),
      remote.focusQuietEnd != null ? remote.focusQuietEnd : getFocusQuietEnd(),
    );
  }
};

/** Convenience snapshot for UI. */
export const retentionSnapshot = () => {
  const list = getHistory();
  const streak = getStreak(list);
  return {
    streak,
    milestone: milestoneForStreak(streak),
    next: nextMilestone(streak),
    recover: canRecoverStreakToday(list),
    week: weekInsight(list),
    tip: dailyTipForToday(),
    showNudge: shouldShowInAppNudge(),
  };
};
