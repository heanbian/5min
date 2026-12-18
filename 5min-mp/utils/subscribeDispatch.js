/**
 * Copyright 2026 MA HONG
 * Licensed under the Apache License, Version 2.0
 *
 * Queue subscribe-message intent after user grants templates.
 * Posts to storage API when online; silent no-op on failure (local timer unaffected).
 */

const prefs = require('./prefs');
const {
  getMainTmplId,
  getMilestoneTmplId,
  getTimerEndTmplId,
  buildSubscribeData,
  buildMilestoneSubscribeData,
  buildTimerEndSubscribeData,
} = require('./subscribeNudge');

const QUEUE_KEY = '5min.subscribe_intent_queue';

function readQueue() {
  try {
    const raw = wx.getStorageSync(QUEUE_KEY);
    if (Array.isArray(raw)) return raw.slice(0, 20);
    if (typeof raw === 'string' && raw) {
      const parsed = JSON.parse(raw);
      return Array.isArray(parsed) ? parsed.slice(0, 20) : [];
    }
  } catch (e) {
    /* ignore */
  }
  return [];
}

function writeQueue(list) {
  try {
    wx.setStorageSync(QUEUE_KEY, list.slice(0, 20));
  } catch (e) {
    /* ignore */
  }
}

/**
 * @param {'daily'|'milestone'|'timer_end'} kind
 * @param {object} [extra]
 */
function enqueue(kind, extra) {
  const o = extra && typeof extra === 'object' ? extra : {};
  let payload = null;
  let tmplId = '';
  if (kind === 'milestone') {
    tmplId = getMilestoneTmplId();
    payload = buildMilestoneSubscribeData(o);
  } else if (kind === 'timer_end') {
    tmplId = getTimerEndTmplId();
    payload = buildTimerEndSubscribeData(o);
  } else {
    tmplId = getMainTmplId();
    payload = buildSubscribeData(o);
  }
  if (!tmplId || !payload) return false;
  const item = {
    id: `${Date.now()}_${Math.random().toString(36).slice(2, 8)}`,
    kind,
    tmplId,
    data: payload,
    at: Date.now(),
    clientAtMs:
      kind === 'timer_end' && o.endAt
        ? Math.max(Date.now(), Math.floor(Number(o.endAt) || Date.now()))
        : Date.now(),
    page: String(o.page || '/pages/index/index'),
  };
  const q = readQueue();
  q.push(item);
  writeQueue(q);
  return true;
}

/** Wire shape expected by storage API (omit local-only fields). */
function toWireIntent(item) {
  const o = item && typeof item === 'object' ? item : {};
  const at = Math.max(
    0,
    Math.floor(Number(o.clientAtMs || o.at) || Date.now()),
  );
  return {
    id: o.id,
    kind: o.kind,
    tmplId: o.tmplId,
    data: o.data,
    at,
  };
}

function postIntents(cloudSync, items) {
  return cloudSync.authenticatedPost('/subscribe-intent', {
    intents: items.map(toWireIntent),
  });
}

function flushOnce() {
  const q = readQueue();
  if (!q.length) return Promise.resolve({ skipped: true });
  const deviceId = prefs.getDeviceId();
  const deviceSecret = prefs.getDeviceSecret();
  if (!deviceId || !deviceSecret) return Promise.resolve({ skipped: true });

  let cloudSync;
  try {
    cloudSync = require('./cloudSync');
  } catch (e) {
    return Promise.resolve({ skipped: true });
  }
  if (cloudSync.isCloudDown()) return Promise.resolve({ skipped: true });

  const batch = q.slice(0, 5);
  const rest = () => q.slice(batch.length);
  return postIntents(cloudSync, batch)
    .then(() => {
      writeQueue(rest());
      return { ok: true, sent: batch.length };
    })
    .catch((err) => {
      const status = Number(err && err.status) || 0;
      // Older server builds reject timer_end → 400「无有效意图」.
      // Retry without timer_end so daily/milestone still flush; drop timer_end.
      if (status === 400) {
        const kept = batch.filter((it) => it && it.kind !== 'timer_end');
        const dropped = batch.length - kept.length;
        if (dropped > 0 && kept.length > 0) {
          return postIntents(cloudSync, kept)
            .then(() => {
              writeQueue(rest());
              return { ok: true, sent: kept.length, droppedTimerEnd: dropped };
            })
            .catch((err2) => {
              const st2 = Number(err2 && err2.status) || 0;
              if (st2 === 400) writeQueue(rest());
              return { ok: false, status: st2 };
            });
        }
        if (dropped > 0 && kept.length === 0) {
          writeQueue(rest());
          return { ok: false, status, droppedTimerEnd: dropped };
        }
        // Whole batch invalid — drop to avoid retry storms.
        writeQueue(rest());
      }
      return { ok: false, status };
    });
}

module.exports = {
  enqueue,
  flushOnce,
  readQueue,
};
