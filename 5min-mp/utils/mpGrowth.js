/**
 * Copyright 2026 MA HONG
 * Licensed under the Apache License, Version 2.0
 *
 * WeChat-only growth helpers: share payloads, add-to-mine, subscribe status,
 * favorites prompt, deep-link boot, optional OA / Channels config.
 */

const history = require('./history');
const retention = require('./retention');
const { t } = require('./i18n');

const ADD_MINE_DISMISS_KEY = '5min.add_mine_dismissed';
const FAVORITE_PROMPTED_KEY = '5min.favorite_prompted';
const SHARE_IMAGE = '/assets/share.png';

/**
 * Optional ops config — leave empty to hide entries.
 * Fill after WeChat admin setup (公众号 / 视频号).
 */
const CONFIG = Object.freeze({
  /** 视频号 finderUserName；空则不展示入口 */
  channelsFinderUserName: '',
  /** 公众号原始 ID（gh_…）；空则仅依赖 <official-account> 自动展示条件 */
  officialAccountUsername: '',
});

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

function shareSummary() {
  const summary = history.shareSummaryValues();
  const week = retention.weekInsight();
  return { summary, week };
}

function shareTitle() {
  const { summary } = shareSummary();
  const brand = t('brandTitle') || '如厕计时器';
  if (summary.streak > 0) {
    const milestone = retention.milestoneForStreak(summary.streak);
    if (milestone > 0 && summary.streak === milestone) {
      return `${brand} · ${t('streakMilestoneHit', {
        n: String(summary.streak),
      })}`;
    }
    return `${brand} · ${t('streakDays', { n: summary.streak })}`;
  }
  return brand;
}

function shareDesc() {
  const { summary, week } = shareSummary();
  const desc = t('shareText', {
    count: summary.count,
    mins: summary.minutes,
    streak: summary.streak,
  });
  const weekLine = t('weekInsightLine', {
    this: String(week.thisCount),
    last: String(week.lastCount),
  });
  return `${desc}\n${weekLine}`;
}

/** 好友分享：可带 scene / start，便于一键进入如厕场景 */
function buildShareAppMessage(opts) {
  const o = opts && typeof opts === 'object' ? opts : {};
  const scene = String(o.scene || 'toilet');
  const start = o.start ? '1' : '0';
  const path = `/pages/index/index?scene=${encodeURIComponent(scene)}&start=${start}`;
  return {
    title: shareTitle(),
    path,
    imageUrl: SHARE_IMAGE,
    desc: shareDesc(),
  };
}

/** 朋友圈：不可自定义 path，用 query */
function buildShareTimeline(opts) {
  const o = opts && typeof opts === 'object' ? opts : {};
  const scene = String(o.scene || 'toilet');
  const start = o.start ? '1' : '0';
  return {
    title: shareTitle(),
    query: `scene=${encodeURIComponent(scene)}&start=${start}`,
    imageUrl: SHARE_IMAGE,
  };
}

function buildFavorites() {
  return {
    title: shareTitle(),
    imageUrl: SHARE_IMAGE,
    query: 'scene=toilet&start=0',
  };
}

function enableShareMenus() {
  try {
    if (typeof wx.showShareMenu === 'function') {
      wx.showShareMenu({
        withShareTicket: true,
        menus: ['shareAppMessage', 'shareTimeline'],
      });
    }
  } catch (e) {
    /* ignore */
  }
}

/**
 * @returns {Promise<boolean|null>} true=已添加, false=未添加, null=不可用
 */
function checkAddedToMyMiniProgram() {
  return new Promise((resolve) => {
    if (typeof wx.checkIsAddedToMyMiniProgram !== 'function') {
      resolve(null);
      return;
    }
    try {
      wx.checkIsAddedToMyMiniProgram({
        success(res) {
          resolve(!!(res && res.added));
        },
        fail() {
          resolve(null);
        },
      });
    } catch (e) {
      resolve(null);
    }
  });
}

function isAddMineDismissed() {
  return wxGet(ADD_MINE_DISMISS_KEY) === '1';
}

function dismissAddMine() {
  wxSet(ADD_MINE_DISMISS_KEY, '1');
}

function shouldPromptFavorite() {
  return wxGet(FAVORITE_PROMPTED_KEY) !== '1';
}

function markFavoritePrompted() {
  wxSet(FAVORITE_PROMPTED_KEY, '1');
}

/**
 * 订阅消息开关状态（主模板）。
 * @param {string} tmplId
 * @returns {Promise<'accept'|'reject'|'ban'|'unknown'>}
 */
function readSubscribeMainStatus(tmplId) {
  const id = String(tmplId || '').trim();
  return new Promise((resolve) => {
    if (!id || typeof wx.getSetting !== 'function') {
      resolve('unknown');
      return;
    }
    try {
      wx.getSetting({
        withSubscriptions: true,
        success(res) {
          const item =
            res &&
            res.subscriptionsSetting &&
            res.subscriptionsSetting.itemSettings &&
            res.subscriptionsSetting.itemSettings[id];
          if (item === 'accept' || item === 'reject' || item === 'ban') {
            resolve(item);
            return;
          }
          resolve('unknown');
        },
        fail() {
          resolve('unknown');
        },
      });
    } catch (e) {
      resolve('unknown');
    }
  });
}

function openSubscriptionSettings() {
  return new Promise((resolve) => {
    if (typeof wx.openSetting !== 'function') {
      resolve(false);
      return;
    }
    try {
      wx.openSetting({
        withSubscriptions: true,
        success() {
          resolve(true);
        },
        fail() {
          resolve(false);
        },
      });
    } catch (e) {
      resolve(false);
    }
  });
}

/** 解析启动参数 → 场景 id + 是否自动开始 */
function parseBootQuery(options) {
  const o = options && typeof options === 'object' ? options : {};
  let scene = String(o.scene || o.s || '').trim();
  // 朋友圈单页 / 扫码 scene 字段有时是数字场景值，忽略非字母数字短 id
  if (scene && !/^[a-zA-Z][a-zA-Z0-9_-]{0,31}$/.test(scene)) {
    scene = '';
  }
  const startRaw = String(o.start || '').toLowerCase();
  const start = startRaw === '1' || startRaw === 'true' || startRaw === 'yes';
  return { scene, start };
}

function deepLinkPath(scene, start) {
  const sid = encodeURIComponent(scene || 'toilet');
  return `/pages/index/index?scene=${sid}&start=${start ? '1' : '0'}`;
}

module.exports = {
  CONFIG,
  SHARE_IMAGE,
  shareSummary,
  shareTitle,
  shareDesc,
  buildShareAppMessage,
  buildShareTimeline,
  buildFavorites,
  enableShareMenus,
  checkAddedToMyMiniProgram,
  isAddMineDismissed,
  dismissAddMine,
  shouldPromptFavorite,
  markFavoritePrompted,
  readSubscribeMainStatus,
  openSubscriptionSettings,
  parseBootQuery,
  deepLinkPath,
};
