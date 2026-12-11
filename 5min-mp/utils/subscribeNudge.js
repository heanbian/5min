/**
 * Copyright 2026 MA HONG
 * Licensed under the Apache License, Version 2.0
 *
 * 每日回访 · 订阅消息（公共模板「每日习惯记录提醒」）
 *
 * 公众平台选用关键词顺序：
 *   1. 习惯名称  → thing1
 *   2. 提醒时间  → time2
 *   3. 温馨提示  → thing3
 *
 * 提交模板后：我的模板 → 复制模板 ID 填入 TMPL_ID；
 * 并核对详情里的字段名，若与下方 FIELD 不一致则改 FIELD。
 */

/** @type {string} 公众平台「我的模板」中的模板 ID */
const TMPL_ID = 'ZYKpYneDF4g-pmS4aaqN65EmSGTSw1d-3lPTRcYoAbM';

/** 下发 data 的字段名（与选用顺序对应；提交后以控制台为准） */
const FIELD = Object.freeze({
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
 * @returns {string[]}
 */
function getTmplIds() {
  const id = String(TMPL_ID || '').trim();
  return id ? [id] : [];
}

/**
 * 组装 subscribeMessage.send / 云函数下发用的 data。
 * @param {{ habitName?: string, remindAt?: string|Date, tip?: string }} [opts]
 * @returns {Record<string, { value: string }>|null} 未配置模板 ID 时返回 null
 */
function buildSubscribeData(opts) {
  if (!getTmplIds().length) return null;
  const o = opts && typeof opts === 'object' ? opts : {};
  const remindRaw = o.remindAt;
  const remindAt =
    typeof remindRaw === 'string' && remindRaw.trim()
      ? remindRaw.trim()
      : formatRemindAt(remindRaw instanceof Date ? remindRaw : undefined);
  return {
    [FIELD.habitName]: { value: clipThing(o.habitName || '如厕计时器') },
    [FIELD.remindAt]: { value: remindAt },
    [FIELD.tip]: {
      value: clipThing(o.tip || '今天还没用过计时，轻触打开即可开始。'),
    },
  };
}

module.exports = {
  TMPL_ID,
  FIELD,
  getTmplIds,
  formatRemindAt,
  buildSubscribeData,
};
