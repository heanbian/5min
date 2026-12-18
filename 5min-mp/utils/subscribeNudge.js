/**
 * Copyright 2026 MA HONG
 * Licensed under the Apache License, Version 2.0
 *
 * 订阅消息模板：
 *  1) 每日回访（公共模板「每日习惯记录提醒」）
 *  2) 连续里程碑（可选；填入 TMPL_ID_MILESTONE）
 *  3) 计时结束提醒（可选；填入 TMPL_ID_TIMER_END；开始计时时授权）
 *
 * 公众平台选用关键词顺序（每日回访）：
 *   1. 习惯名称  → thing1
 *   2. 提醒时间  → time2
 *   3. 温馨提示  → thing3
 *
 * 里程碑模板建议字段（可改 FIELD_MILESTONE）：
 *   1. 习惯名称  → thing1
 *   2. 连续天数  → number2
 *   3. 温馨提示  → thing3
 *
 * 计时结束模板建议字段（可改 FIELD_TIMER_END）：
 *   1. 习惯名称  → thing1
 *   2. 提醒时间  → time2
 *   3. 温馨提示  → thing3
 */

/** @type {string} 每日回访模板 ID */
const TMPL_ID = 'ZYKpYneDF4g-pmS4aaqN65EmSGTSw1d-3lPTRcYoAbM';

/**
 * 连续里程碑模板 ID（公众平台复制后填入；留空则跳过）。
 * @type {string}
 */
const TMPL_ID_MILESTONE = 'S2QG2O6JeJzjo6n9RG6K44kydKAE1RLA6aWziC_T-RA';

/**
 * 计时结束提醒模板 ID（公众平台复制后填入；留空则跳过）。
 * @type {string}
 */
const TMPL_ID_TIMER_END = 'k4-EtRqj_n0jzS0RaKziHSilqO-YlN55XScLHpwAcqQ';

/** 下发 data 的字段名（每日回访） */
const FIELD = Object.freeze({
  habitName: 'thing1',
  remindAt: 'time2',
  tip: 'thing3',
});

/** 里程碑模板字段 */
const FIELD_MILESTONE = Object.freeze({
  habitName: 'thing1',
  days: 'number2',
  tip: 'thing3',
});

/** 计时结束模板字段（与每日同类时可复用 thing/time） */
const FIELD_TIMER_END = Object.freeze({
  habitName: 'thing1',
  remindAt: 'time2',
  tip: 'thing3',
});

const THING_MAX = 20;

/**
 * @param {string} text
 * @param {number} [max]
 * @returns {string}
 */
function clipThing(text, max) {
  const s = String(text || '')
    .trim()
    .replace(/\s+/g, ' ');
  const lim = max || THING_MAX;
  if (s.length <= lim) return s;
  return `${s.slice(0, Math.max(1, lim - 1))}…`;
}

/**
 * 提醒时间：微信 time 类型常用「YYYY年M月D日 HH:mm」
 * @param {Date} [date]
 * @returns {string}
 */
function formatRemindAt(date) {
  const d =
    date instanceof Date && !Number.isNaN(date.getTime()) ? date : new Date();
  const y = d.getFullYear();
  const m = d.getMonth() + 1;
  const day = d.getDate();
  const hh = String(d.getHours()).padStart(2, '0');
  const mm = String(d.getMinutes()).padStart(2, '0');
  return `${y}年${m}月${day}日 ${hh}:${mm}`;
}

function uniqueIds(list) {
  const out = [];
  const seen = Object.create(null);
  for (let i = 0; i < list.length; i += 1) {
    const id = String(list[i] || '').trim();
    if (!id || seen[id]) continue;
    seen[id] = true;
    out.push(id);
  }
  return out;
}

/**
 * @returns {string[]} 已配置的模板 ID（主模板在前，最多 3 个供一次授权）
 */
function getTmplIds() {
  // timer_end first: finish reminder is the primary reliability story on MP.
  return uniqueIds([
    getTimerEndTmplId(),
    getMainTmplId(),
    getMilestoneTmplId(),
  ]).slice(0, 3);
}

function getMainTmplId() {
  return String(TMPL_ID || '').trim();
}

function getMilestoneTmplId() {
  return String(TMPL_ID_MILESTONE || '').trim();
}

function getTimerEndTmplId() {
  return String(TMPL_ID_TIMER_END || '').trim();
}

/**
 * @param {{ habitName?: string, remindAt?: string|Date, tip?: string }} [opts]
 * @returns {Record<string, { value: string }>|null}
 */
function buildSubscribeData(opts) {
  if (!getMainTmplId()) return null;
  const o = opts && typeof opts === 'object' ? opts : {};
  const remindRaw = o.remindAt;
  let remindAt = formatRemindAt(
    remindRaw instanceof Date ? remindRaw : undefined,
  );
  if (typeof remindRaw === 'string' && remindRaw.trim()) {
    const candidate = clipThing(remindRaw, 40);
    if (/^\d{4}年\d{1,2}月\d{1,2}日 \d{2}:\d{2}$/.test(candidate)) {
      remindAt = candidate;
    }
  }
  return {
    [FIELD.habitName]: { value: clipThing(o.habitName || '如厕计时器') },
    [FIELD.remindAt]: { value: remindAt },
    [FIELD.tip]: {
      value: clipThing(o.tip || '今天还没用过计时，轻触打开即可开始。'),
    },
  };
}

/**
 * @param {{ habitName?: string, days?: number|string, tip?: string }} [opts]
 * @returns {Record<string, { value: string }>|null}
 */
function buildMilestoneSubscribeData(opts) {
  if (!getMilestoneTmplId()) return null;
  const o = opts && typeof opts === 'object' ? opts : {};
  const days = Math.max(0, Math.floor(Number(o.days) || 0));
  return {
    [FIELD_MILESTONE.habitName]: { value: clipThing(o.habitName || '如厕计时器') },
    [FIELD_MILESTONE.days]: { value: String(days) },
    [FIELD_MILESTONE.tip]: {
      value: clipThing(o.tip || '恭喜达成连续打卡，继续保持节奏。'),
    },
  };
}

/**
 * 计时结束提醒 data（建议在「开始计时」时授权，按 endAt 下发）。
 * @param {{ habitName?: string, scene?: string, remindAt?: string|Date, tip?: string }} [opts]
 * @returns {Record<string, { value: string }>|null}
 */
function buildTimerEndSubscribeData(opts) {
  if (!getTimerEndTmplId()) return null;
  const o = opts && typeof opts === 'object' ? opts : {};
  const remindRaw = o.remindAt;
  let remindAt = formatRemindAt(
    remindRaw instanceof Date ? remindRaw : undefined,
  );
  if (typeof remindRaw === 'string' && remindRaw.trim()) {
    const candidate = clipThing(remindRaw, 40);
    if (/^\d{4}年\d{1,2}月\d{1,2}日 \d{2}:\d{2}$/.test(candidate)) {
      remindAt = candidate;
    }
  }
  const scene = clipThing(o.scene || o.habitName || '如厕计时器');
  return {
    [FIELD_TIMER_END.habitName]: { value: scene },
    [FIELD_TIMER_END.remindAt]: { value: remindAt },
    [FIELD_TIMER_END.tip]: {
      value: clipThing(o.tip || '时间到了，起身活动一下吧。'),
    },
  };
}

module.exports = {
  TMPL_ID,
  TMPL_ID_MILESTONE,
  TMPL_ID_TIMER_END,
  FIELD,
  FIELD_MILESTONE,
  FIELD_TIMER_END,
  getTmplIds,
  getMainTmplId,
  getMilestoneTmplId,
  getTimerEndTmplId,
  formatRemindAt,
  buildSubscribeData,
  buildMilestoneSubscribeData,
  buildTimerEndSubscribeData,
};
