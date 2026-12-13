/**
 * Copyright 2026 MA HONG
 * Licensed under the Apache License, Version 2.0
 *
 * Retention helpers: streak milestones · daily nudge prefs · week insight · daily tip.
 */

const history = require('./history');
const { getStreak } = require('./streak');
const { weekKey } = require('./p0Features');

const NUDGE_ENABLED_KEY = '5min.nudge_enabled';
const NUDGE_HOUR_KEY = '5min.nudge_hour';
const NUDGE_DAYS_KEY = '5min.nudge_days';
const QUIET_ENABLED_KEY = '5min.focus_quiet_enabled';
const QUIET_START_KEY = '5min.focus_quiet_start';
const QUIET_END_KEY = '5min.focus_quiet_end';
const MILESTONE_SEEN_KEY = '5min.milestone_seen';
const NUDGE_BANNER_DISMISS_KEY = '5min.nudge_banner_dismissed_day';
/** Subscribe-message authorization snapshot (accept / reject / empty). */
const SUBSCRIBE_AUTH_KEY = '5min.subscribe_nudge_auth';
/** Soft prompt after session: day key when user tapped「暂不」. */
const SUBSCRIBE_PROMPTED_DAY_KEY = '5min.subscribe_nudge_prompted_day';

/** Streak milestones (local calendar days). */
const MILESTONES = [3, 7, 14, 30];

const NUDGE_DAYS_EVERYDAY = 'everyday';
const NUDGE_DAYS_WEEKDAYS = 'weekdays';
const NUDGE_DAYS_WEEKENDS = 'weekends';

function wxGet(key) {
  try {
    const v = wx.getStorageSync(key);
    return v === undefined || v === null ? '' : v;
  } catch (e) {
    return '';
  }
}

function wxSet(key, value) {
  try {
    wx.setStorageSync(key, value);
  } catch (e) {
    /* ignore */
  }
}

function getNudgeEnabled() {
  const v = wxGet(NUDGE_ENABLED_KEY);
  if (v === '' || v === null) return false;
  return v === '1' || v === 'true' || v === true || v === 1;
}

function setNudgeEnabled(on) {
  wxSet(NUDGE_ENABLED_KEY, on ? '1' : '0');
}

function getNudgeHour() {
  const n = Number(wxGet(NUDGE_HOUR_KEY));
  if (!Number.isFinite(n)) return 9;
  return Math.max(0, Math.min(23, Math.floor(n)));
}

function setNudgeHour(hour) {
  const n = Math.max(0, Math.min(23, Math.floor(Number(hour) || 9)));
  wxSet(NUDGE_HOUR_KEY, String(n));
  return n;
}

function getNudgeDays() {
  const v = String(wxGet(NUDGE_DAYS_KEY) || NUDGE_DAYS_EVERYDAY);
  if (v === NUDGE_DAYS_WEEKDAYS || v === NUDGE_DAYS_WEEKENDS) return v;
  return NUDGE_DAYS_EVERYDAY;
}

function setNudgeDays(mode) {
  const next =
    mode === NUDGE_DAYS_WEEKDAYS || mode === NUDGE_DAYS_WEEKENDS
      ? mode
      : NUDGE_DAYS_EVERYDAY;
  wxSet(NUDGE_DAYS_KEY, next);
  return next;
}

function getFocusQuietEnabled() {
  const v = wxGet(QUIET_ENABLED_KEY);
  if (v === '' || v === null) return false;
  return v === '1' || v === 'true' || v === true || v === 1;
}

function setFocusQuietEnabled(on) {
  wxSet(QUIET_ENABLED_KEY, on ? '1' : '0');
}

function getFocusQuietStart() {
  const n = Number(wxGet(QUIET_START_KEY));
  if (!Number.isFinite(n)) return 22;
  return Math.max(0, Math.min(23, Math.floor(n)));
}

function setFocusQuietStart(hour) {
  const raw = Number(hour);
  const n = Number.isFinite(raw)
    ? Math.max(0, Math.min(23, Math.floor(raw)))
    : 22;
  if (n === getFocusQuietEnd()) return getFocusQuietStart();
  wxSet(QUIET_START_KEY, String(n));
  return n;
}

function getFocusQuietEnd() {
  const n = Number(wxGet(QUIET_END_KEY));
  if (!Number.isFinite(n)) return 7;
  return Math.max(0, Math.min(23, Math.floor(n)));
}

function setFocusQuietEnd(hour) {
  const raw = Number(hour);
  const n = Number.isFinite(raw)
    ? Math.max(0, Math.min(23, Math.floor(raw)))
    : 7;
  if (n === getFocusQuietStart()) return getFocusQuietEnd();
  wxSet(QUIET_END_KEY, String(n));
  return n;
}

/** Write both bounds together. Equal hours are expanded so the window is never empty. */
function setFocusQuietWindow(startHour, endHour) {
  const startRaw = Number(startHour);
  const endRaw = Number(endHour);
  let start = Number.isFinite(startRaw)
    ? Math.max(0, Math.min(23, Math.floor(startRaw)))
    : 22;
  let end = Number.isFinite(endRaw)
    ? Math.max(0, Math.min(23, Math.floor(endRaw)))
    : 7;
  if (start === end) end = (start + 9) % 24;
  wxSet(QUIET_START_KEY, String(start));
  wxSet(QUIET_END_KEY, String(end));
  return { start, end };
}

function isInFocusQuietHours(now) {
  if (!getFocusQuietEnabled()) return false;
  const n = now instanceof Date ? now : new Date();
  const h = n.getHours();
  const start = getFocusQuietStart();
  const end = getFocusQuietEnd();
  if (start === end) return false;
  if (start < end) return h >= start && h < end;
  return h >= start || h < end;
}

function effectiveNudgeHour(hour) {
  const h = Math.max(0, Math.min(23, Math.floor(Number(hour != null ? hour : getNudgeHour()) || 9)));
  if (!getFocusQuietEnabled()) return h;
  const start = getFocusQuietStart();
  const end = getFocusQuietEnd();
  if (start === end) return h;
  const inQuiet = start < end ? h >= start && h < end : h >= start || h < end;
  return inQuiet ? end : h;
}

/** Highest milestone reached by streak, or 0. */
function milestoneForStreak(streak) {
  const n = Math.max(0, Math.floor(Number(streak) || 0));
  let hit = 0;
  for (let i = 0; i < MILESTONES.length; i += 1) {
    if (n >= MILESTONES[i]) hit = MILESTONES[i];
  }
  return hit;
}

/** Next milestone above streak, or null if past 30. */
function nextMilestone(streak) {
  const n = Math.max(0, Math.floor(Number(streak) || 0));
  for (let i = 0; i < MILESTONES.length; i += 1) {
    if (n < MILESTONES[i]) return MILESTONES[i];
  }
  return null;
}

function readSeenMilestones() {
  try {
    const raw = wxGet(MILESTONE_SEEN_KEY);
    if (!raw) return {};
    if (typeof raw === 'object') return raw;
    const parsed = JSON.parse(String(raw));
    return parsed && typeof parsed === 'object' ? parsed : {};
  } catch (e) {
    return {};
  }
}

function writeSeenMilestones(map) {
  wxSet(MILESTONE_SEEN_KEY, JSON.stringify(map || {}));
}

/**
 * If streak exactly equals a milestone not yet celebrated, return it and mark seen.
 * @returns {number|null}
 */
function consumeNewMilestone(streak) {
  const n = Math.floor(Number(streak) || 0);
  if (MILESTONES.indexOf(n) < 0) return null;
  const seen = readSeenMilestones();
  if (seen[String(n)]) return null;
  seen[String(n)] = Date.now();
  writeSeenMilestones(seen);
  return n;
}

function dayKeyFromMs(ms) {
  const d = new Date(ms);
  const y = d.getFullYear();
  const m = String(d.getMonth() + 1).padStart(2, '0');
  const day = String(d.getDate()).padStart(2, '0');
  return `${y}-${m}-${day}`;
}

function dayKeyNow() {
  return dayKeyFromMs(Date.now());
}

/** True when yesterday had a session but today does not (streak can still continue). */
function canRecoverStreakToday(list) {
  const rows = list || history.getHistory();
  if (!rows.length) return false;
  const days = new Set(rows.map((row) => dayKeyFromMs(row.at)));
  const today = new Date();
  today.setHours(0, 0, 0, 0);
  const todayKey = dayKeyFromMs(today.getTime());
  if (days.has(todayKey)) return false;
  const yday = new Date(today);
  yday.setDate(yday.getDate() - 1);
  return days.has(dayKeyFromMs(yday.getTime()));
}

/**
 * Compare this Monday-week vs previous Monday-week within 14-day history.
 * @returns {{ thisCount: number, lastCount: number, thisMins: number, lastMins: number, delta: number }}
 */
function weekInsight(list) {
  const rows = list || history.getHistory();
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
}

/** Knowledge tips for homepage rotation (zh paths; titles via locale). */
const DAILY_TIPS = [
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

/** Curated 5 tips for knowledge list (no medical claims). */
const CURATED_TIPS = DAILY_TIPS.slice(0, 5);

/** Short zh bodies for native knowledge detail (habit-only). */
const TIP_BODIES_ZH = {
  'why-5-minutes':
    '公开资料中常有「单次如厕宜控制在约 5 分钟内」等一般性表述。本应用用约 5 分钟作时间锚点，便于察觉时长，仅供习惯提醒，不是统一医学标准。',
  'phone-and-time':
    '在卫生间使用手机时，对时间的估计往往偏短。把模糊的「勿久坐过久」变成可见倒计时，有助于养成可执行的习惯。',
  'stand-up-habit':
    '计时结束后起身活动几步、伸展一下，是把「到点」落到行动上的小仪式。节奏因人而异，按自身舒适度调整即可。',
  'start-timer-first':
    '先启动计时再落座，能减少「先坐下再找手机」带来的拖延。习惯提醒，不构成健康建议。',
  'phone-aside':
    '将手机放置稍远，可降低无意识刷屏延长静坐的机会。可与较短场景练习搭配使用。',
};

function dailyTipForToday(now = Date.now()) {
  const d = new Date(now);
  const start = new Date(d.getFullYear(), 0, 0);
  const day = Math.floor((d.getTime() - start.getTime()) / 86400000);
  return DAILY_TIPS[day % DAILY_TIPS.length];
}

function tipBySlug(slug) {
  const id = String(slug || '');
  return DAILY_TIPS.find((t) => t.slug === id) || null;
}

function tipBodyZh(slug) {
  return TIP_BODIES_ZH[String(slug || '')] || '';
}

/** Whether today is a nudge day given mode (JS getDay: 0=Sun). */
function isNudgeDay(mode, now) {
  const m = mode == null ? getNudgeDays() : mode;
  const n = now instanceof Date ? now : new Date();
  const dow = n.getDay();
  const weekday = dow >= 1 && dow <= 5;
  if (m === NUDGE_DAYS_WEEKDAYS) return weekday;
  if (m === NUDGE_DAYS_WEEKENDS) return !weekday;
  return true;
}

/**
 * Soft in-app nudge: enabled, correct day, at/after hour, and no session today.
 */
function shouldShowInAppNudge(now) {
  const n = now instanceof Date ? now : new Date();
  if (!getNudgeEnabled()) return false;
  if (isInFocusQuietHours(n)) return false;
  if (!isNudgeDay(getNudgeDays(), n)) return false;
  if (n.getHours() < effectiveNudgeHour()) return false;
  const stats = history.todayStats();
  return stats.count <= 0;
}

function isNudgeBannerDismissedToday() {
  return String(wxGet(NUDGE_BANNER_DISMISS_KEY) || '') === dayKeyNow();
}

function dismissNudgeBannerToday() {
  wxSet(NUDGE_BANNER_DISMISS_KEY, dayKeyNow());
}

/**
 * @returns {'accept'|'reject'|''}
 */
function getSubscribeNudgeAuth() {
  const v = String(wxGet(SUBSCRIBE_AUTH_KEY) || '');
  if (v === 'accept' || v === 'reject') return v;
  return '';
}

function setSubscribeNudgeAuth(status) {
  const next = status === 'accept' || status === 'reject' ? status : '';
  wxSet(SUBSCRIBE_AUTH_KEY, next);
  return next;
}

function isSubscribePromptedToday() {
  return String(wxGet(SUBSCRIBE_PROMPTED_DAY_KEY) || '') === dayKeyNow();
}

function markSubscribePromptedToday() {
  wxSet(SUBSCRIBE_PROMPTED_DAY_KEY, dayKeyNow());
}

function retentionPrefsPayload() {
  return {
    nudgeEnabled: getNudgeEnabled(),
    nudgeHour: getNudgeHour(),
    nudgeDays: getNudgeDays(),
    focusQuietEnabled: getFocusQuietEnabled(),
    focusQuietStart: getFocusQuietStart(),
    focusQuietEnd: getFocusQuietEnd(),
  };
}

function applyRetentionPrefs(remote) {
  if (!remote || typeof remote !== 'object') return;
  if (typeof remote.nudgeEnabled === 'boolean') setNudgeEnabled(remote.nudgeEnabled);
  if (remote.nudgeHour != null) setNudgeHour(remote.nudgeHour);
  if (typeof remote.nudgeDays === 'string') setNudgeDays(remote.nudgeDays);
  if (typeof remote.focusQuietEnabled === 'boolean') setFocusQuietEnabled(remote.focusQuietEnabled);
  if (remote.focusQuietStart != null) setFocusQuietStart(remote.focusQuietStart);
  if (remote.focusQuietEnd != null) setFocusQuietEnd(remote.focusQuietEnd);
}

/** Convenience snapshot for UI. */
function retentionSnapshot() {
  const list = history.getHistory();
  const streak = getStreak(list);
  return {
    streak,
    milestone: milestoneForStreak(streak),
    next: nextMilestone(streak),
    recover: canRecoverStreakToday(list),
    week: weekInsight(list),
    tip: dailyTipForToday(),
    showNudge: shouldShowInAppNudge() && !isNudgeBannerDismissedToday(),
  };
}

/**
 * Request subscribe message for revisit nudge.
 * tmplIds：优先 app.globalData.subscribeTmplIds，否则读 utils/subscribeNudge。
 * @returns {Promise<{ ok: boolean, empty?: boolean, auth?: string, result?: object }>}
 */
function resolveSubscribeTmplIds() {
  const app = typeof getApp === 'function' ? getApp() : null;
  let ids =
    (app &&
      app.globalData &&
      Array.isArray(app.globalData.subscribeTmplIds) &&
      app.globalData.subscribeTmplIds) ||
    [];
  ids = ids.filter((id) => typeof id === 'string' && id.trim());
  if (!ids.length) {
    try {
      ids = require('./subscribeNudge').getTmplIds();
    } catch (e) {
      ids = [];
    }
  }
  return ids;
}

function requestSubscribeNudge() {
  const ids = resolveSubscribeTmplIds();
  if (!ids.length) {
    return Promise.resolve({ ok: false, empty: true });
  }
  return new Promise((resolve) => {
    wx.requestSubscribeMessage({
      tmplIds: ids,
      success(res) {
        let auth = 'reject';
        for (let i = 0; i < ids.length; i += 1) {
          if (res && res[ids[i]] === 'accept') {
            auth = 'accept';
            break;
          }
        }
        setSubscribeNudgeAuth(auth);
        resolve({ ok: auth === 'accept', auth, result: res });
      },
      fail() {
        setSubscribeNudgeAuth('reject');
        resolve({ ok: false, auth: 'reject' });
      },
    });
  });
}

/**
 * Optional end-of-session subscribe helper.
 * Only requests when a real template ID exists in subscribeNudge / globalData —
 * never invents fake tmplIds. Safe no-op when empty.
 * @returns {Promise<{ ok: boolean, empty?: boolean, skipped?: boolean, auth?: string, result?: object }>}
 */
function maybeRequestSubscribeAfterSession() {
  if (getSubscribeNudgeAuth() === 'accept') {
    return Promise.resolve({ ok: true, skipped: true, auth: 'accept' });
  }
  if (isSubscribePromptedToday()) {
    return Promise.resolve({ ok: false, skipped: true });
  }
  const ids = resolveSubscribeTmplIds();
  if (!ids.length) {
    return Promise.resolve({ ok: false, empty: true });
  }
  return requestSubscribeNudge();
}

module.exports = {
  MILESTONES,
  NUDGE_DAYS_EVERYDAY,
  NUDGE_DAYS_WEEKDAYS,
  NUDGE_DAYS_WEEKENDS,
  DAILY_TIPS,
  CURATED_TIPS,
  getNudgeEnabled,
  setNudgeEnabled,
  getNudgeHour,
  setNudgeHour,
  getNudgeDays,
  setNudgeDays,
  getFocusQuietEnabled,
  setFocusQuietEnabled,
  getFocusQuietStart,
  setFocusQuietStart,
  getFocusQuietEnd,
  setFocusQuietEnd,
  setFocusQuietWindow,
  isInFocusQuietHours,
  effectiveNudgeHour,
  milestoneForStreak,
  nextMilestone,
  consumeNewMilestone,
  canRecoverStreakToday,
  weekInsight,
  dailyTipForToday,
  tipBySlug,
  tipBodyZh,
  isNudgeDay,
  shouldShowInAppNudge,
  isNudgeBannerDismissedToday,
  dismissNudgeBannerToday,
  getSubscribeNudgeAuth,
  setSubscribeNudgeAuth,
  isSubscribePromptedToday,
  markSubscribePromptedToday,
  retentionPrefsPayload,
  applyRetentionPrefs,
  retentionSnapshot,
  requestSubscribeNudge,
  maybeRequestSubscribeAfterSession,
  dayKeyNow,
};
