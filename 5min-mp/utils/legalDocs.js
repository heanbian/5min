/**
 * Copyright 2026 MA HONG
 * Licensed under the Apache License, Version 2.0
 * In-app About reader (native page, no business-domain web-view).
 */

/** @typedef {{ type: 'lede'|'p'|'h2'|'ul'|'ol', text?: string, nodes?: string, items?: string[] }} LegalBlock */
/** @typedef {{ title: string, meta: string, blocks: LegalBlock[] }} LegalDoc */

/** @type {Record<string, LegalDoc>} */
const DOCS = {
  about: {
    title: '关于如厕计时器',
    meta: '官网 https://5min.chat',
    blocks: [
      {
        type: 'lede',
        nodes:
          '<strong>如厕计时器</strong>是端侧倒计时工具。默认「如厕 · 5 分钟」，也可切换其他场景；结束后可在本机振动或播放提示音，提醒起身活动。<strong>仅供习惯提醒</strong>，不构成医疗或健康建议。',
      },
      { type: 'h2', text: '本小程序' },
      {
        type: 'ul',
        items: [
          '<strong>计时</strong>：开始、暂停、重置；前后台切换仍按绝对时间结算',
          '<strong>场景与提醒</strong>：多场景预设、自定义场景；结束提示音 / 振动 / 环境音可在「我的」设置',
          '<strong>记录</strong>：今日累计与近 14 日明细，默认保存在本机；可选开启云端同步',
          '<strong>语言</strong>：简体中文、繁體中文、English',
        ],
      },
      { type: 'h2', text: '说明' },
      {
        type: 'p',
        nodes:
          '「约 5 分钟」仅为常见习惯参考，并非统一标准，请按自身情况使用。更多渠道与介绍见官网 https://5min.chat 。',
      },
    ],
  },
};

function getLegalDoc(id) {
  const key = String(id || '').trim();
  return DOCS[key] || null;
}

function openLegal(docId) {
  const id = String(docId || '').trim();
  if (!DOCS[id]) return false;
  wx.navigateTo({
    url: `/pages/legal/legal?doc=${encodeURIComponent(id)}`,
    fail() {
      /* ignore */
    },
  });
  return true;
}

module.exports = { getLegalDoc, openLegal };
