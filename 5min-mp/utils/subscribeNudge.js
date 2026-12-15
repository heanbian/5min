/**
 * Copyright 2026 MA HONG
 * Licensed under the Apache License, Version 2.0
 *
 * 订阅消息模板：
 *  1) 每日回访（公共模板「每日习惯记录提醒」）
 *  2) 连续里程碑（可选；填入 TMPL_ID_MILESTONE 后参与授权与下发）
 *
 * 公众平台选用关键词顺序（每日回访）：
 *   1. 习惯名称  → thing1
 *   2. 提醒时间  → time2
 *   3. 温馨提示  → thing3
 *
 * 里程碑模板建议字段（提交后以控制台为准，可改 FIELD_MILESTONE）：
 *   1. 习惯名称  → thing1
 *   2. 连续天数  → number2
 *   3. 温馨提示  → thing3
 */

/** @type {string} 每日回访模板 ID */
const TMPL_ID = 'ZYKpYneDF4g-pmS4aaqN65EmSGTSw1d-3lPTRcYoAbM';

/**
 * 连续里程碑模板 ID（公众平台「我的模板」复制后填入；留空则仅使用每日回访）。
 * @type {string}
 */
const TMPL_ID_MILESTONE = '';

/** 下发 data 的字段名（每日回访） */
const FIELD = Object.freeze({
  habitName: 'thing1',
  remindAt: 'time2',
  tip: 'thing3',
});

/** 里程碑模板字段（可按控制台调整） */
const FIELD_MILESTONE = Object.freeze({
  habitName: 'thing1',
  days: 'number2',
  tip: 'thing3',
});

const THING_MAX = 20;

/**
 * @param {string} text
 * @param {number} [max]
 * @returns {string}
 */
function clipThing(text, max) {
  const s = String(text || '').trim().replace(/\s+/g, ' ');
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
  const d = date instanceof Date && !Number.isNaN(date.getTime()) ? date : new Date();
  const y = d.getFullYear();
  const m = d.getMonth() + 1;
  const day = d.getDate();
  const hh = String(d.getHours()).padStart(2, '0');
  const mm = String(d.getMinutes()).padStart(2, '0');
  return `${y}年${m}月${day}日 ${hh}:${mm}`;
}

/**
 * @returns {string[]} 已配置的模板 ID（主模板在前）
 */
function getTmplIds() {
  const ids = [];
  const main = String(TMPL_ID || '').trim();
  const mile = String(TMPL_ID_MILESTONE || '').trim();
  if (main) ids.push(main);
  if (mile && mile !== main) ids.push(mile);
  return ids;
}

function getMainTmplId() {
  return String(TMPL_ID || '').trim();
}

function getMilestoneTmplId() {
  return String(TMPL_ID_MILESTONE || '').trim();
}

/**
 * 组装 subscribeMessage.send / 云函数下发用的 data（每日回访）。
 * @param {{ habitName?: string, remindAt?: string|Date, tip?: string }} [opts]
 * @returns {Record<string, { value: string }>|null}
 */
function buildSubscribeData(opts) {
  if (!getMainTmplId()) return null;
  const o = opts && typeof opts === 'object' ? opts : {};
  const remindRaw = o.remindAt;
  let remindAt = formatRemindAt(remindRaw instanceof Date ? remindRaw : undefined);
  if (typeof remindRaw === 'string' && remindRaw.trim()) {
    const candidate = clipThing(remindRaw, 40);
    // Only accept our formatted time-like strings (reject arbitrary paste into queue).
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
 * 里程碑订阅下发 data。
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

module.exports = {
  TMPL_ID,
  TMPL_ID_MILESTONE,
  FIELD,
  FIELD_MILESTONE,
  getTmplIds,
  getMainTmplId,
  getMilestoneTmplId,
  formatRemindAt,
  buildSubscribeData,
  buildMilestoneSubscribeData,
};
