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
const { resolveSceneTitle } = require('./catalog');

const ADD_MINE_DISMISS_KEY = '5min.add_mine_dismissed';
const FAVORITE_PROMPTED_KEY = '5min.favorite_prompted';
const ATTR_KEY = '5min.launch_attribution';
const SHARE_IMAGE = '/assets/share.png';

/**
 * Optional ops config — leave empty to hide Channels / OA profile rows.
 * Fill after WeChat admin setup (公众号 / 视频号).
 * <official-account> still follows platform visibility rules.
 */
const CONFIG = Object.freeze({
  /** 视频号 finderUserName；空则仅展示说明入口 */
  channelsFinderUserName: 'sphFmW9Z7LyPApI',
  /** 公众号原始 ID（gh_…）；空则依赖 <official-account> 自动展示条件 */
  officialAccountUsername: 'gh_1e8683251da6',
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

function shareTitle(opts) {
  const o = opts && typeof opts === 'object' ? opts : {};
  const { summary } = shareSummary();
  const brand = t('brandTitle') || '如厕计时器';
  const sceneTitle = o.scene
    ? resolveSceneTitle(String(o.scene)) || String(o.sceneTitle || '')
    : String(o.sceneTitle || '');
  if (sceneTitle) {
    if (o.start) {
      const startTitle = t('mpShareStartTitle', { scene: sceneTitle });
      if (startTitle && startTitle !== 'mpShareStartTitle') return startTitle;
      return `${brand} · ${sceneTitle} · 点开即开始`;
    }
    return `${brand} · ${sceneTitle}`;
  }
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

/** 好友分享：默认带 start=1，好友打开即进入场景并开始 */
function buildShareAppMessage(opts) {
  const o = opts && typeof opts === 'object' ? opts : {};
  const scene = String(o.scene || 'toilet');
  const startOn = o.start !== false && o.start !== 0 && o.start !== '0';
  const start = startOn ? '1' : '0';
  const path = `/pages/index/index?scene=${encodeURIComponent(scene)}&start=${start}`;
  return {
    title: shareTitle({ scene, start: startOn }),
    path,
    imageUrl: o.imageUrl || SHARE_IMAGE,
    desc: shareDesc(),
  };
}

/** 朋友圈：不可自定义 path，用 query；默认 start=1 */
function buildShareTimeline(opts) {
  const o = opts && typeof opts === 'object' ? opts : {};
  const scene = String(o.scene || 'toilet');
  const startOn = o.start !== false && o.start !== 0 && o.start !== '0';
  const start = startOn ? '1' : '0';
  return {
    title: shareTitle({ scene, start: startOn }),
    query: `scene=${encodeURIComponent(scene)}&start=${start}`,
    imageUrl: o.imageUrl || SHARE_IMAGE,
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

/**
 * Merge page onLoad options with launch/enter options (QR / timeline / channel).
 * Numeric WeChat `scene` codes are kept for attribution only.
 */
function parseLaunchOptions(pageOptions) {
  const page = pageOptions && typeof pageOptions === 'object' ? pageOptions : {};
  let launch = {};
  let enter = {};
  try {
    if (typeof wx.getLaunchOptionsSync === 'function') {
      launch = wx.getLaunchOptionsSync() || {};
    }
  } catch (e) {
    /* ignore */
  }
  try {
    if (typeof wx.getEnterOptionsSync === 'function') {
      enter = wx.getEnterOptionsSync() || {};
    }
  } catch (e2) {
    /* ignore */
  }
  const qLaunch = (launch && launch.query) || {};
  const qEnter = (enter && enter.query) || {};
  const merged = Object.assign({}, qLaunch, qEnter, page);
  // Compact QR scene string sometimes lands on options.scene as encoded query.
  if (!merged.scene && launch && launch.scene != null) {
    const raw = String(launch.scene);
    if (/^[a-zA-Z][a-zA-Z0-9_-]{0,31}$/.test(raw)) {
      merged.scene = raw;
    } else if (raw.indexOf('scene=') >= 0) {
      try {
        const decoded = decodeURIComponent(raw);
        const m = /(?:^|[?&])scene=([^&]+)/.exec(decoded);
        if (m) merged.scene = decodeURIComponent(m[1]);
      } catch (e3) {
        /* ignore */
      }
    }
  }
  const boot = parseBootQuery(merged);
  const attribution = {
    sceneId: boot.scene,
    start: boot.start,
    launchSceneCode: launch && launch.scene != null ? String(launch.scene) : '',
    path: String((enter && enter.path) || (launch && launch.path) || ''),
    at: Date.now(),
  };
  try {
    wx.setStorageSync(ATTR_KEY, attribution);
  } catch (e4) {
    /* ignore */
  }
  try {
    const app = typeof getApp === 'function' ? getApp() : null;
    if (app && app.globalData) app.globalData.launchAttribution = attribution;
  } catch (e5) {
    /* ignore */
  }
  return boot;
}

function readLaunchAttribution() {
  try {
    const app = typeof getApp === 'function' ? getApp() : null;
    if (app && app.globalData && app.globalData.launchAttribution) {
      return app.globalData.launchAttribution;
    }
  } catch (e) {
    /* ignore */
  }
  try {
    const raw = wx.getStorageSync(ATTR_KEY);
    if (raw && typeof raw === 'object') return raw;
  } catch (e2) {
    /* ignore */
  }
  return null;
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
  parseLaunchOptions,
  readLaunchAttribution,
  deepLinkPath,
};
