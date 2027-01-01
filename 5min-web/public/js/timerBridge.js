/**
 * Copyright 2026 MA HONG
 * Licensed under the Apache License, Version 2.0
 *
 * Cross-tab timer sync and best-effort background alerts.
 * Service workers cannot read localStorage, so schedules live in IndexedDB.
 */

export const TIMER_CHANNEL = '5min-timer-sync';
export const FINISH_CLAIM_KEY = '5min.web.finishClaim';
export const ALERT_DB = '5min-alerts';
export const ALERT_STORE = 'kv';

const dayKey = (now = new Date()) => {
  const y = now.getFullYear();
  const m = String(now.getMonth() + 1).padStart(2, '0');
  const d = String(now.getDate()).padStart(2, '0');
  return `${y}-${m}-${d}`;
};

export const tabId = () => {
  const key = '5min.web.tab';
  try {
    const existing = sessionStorage.getItem(key);
    if (existing) return existing;
    const id =
      typeof crypto !== 'undefined' && typeof crypto.randomUUID === 'function'
        ? crypto.randomUUID()
        : `tab-${Date.now().toString(16)}`;
    sessionStorage.setItem(key, id);
    return id;
  } catch {
    return `tab-${Date.now().toString(16)}`;
  }
};

/** First tab to claim this end timestamp records and alerts. */
export const claimFinish = (endAt) => {
  const token = String(Math.floor(Number(endAt) || 0));
  if (!token || token === '0') return true;
  try {
    if (localStorage.getItem(FINISH_CLAIM_KEY) === token) return false;
    localStorage.setItem(FINISH_CLAIM_KEY, token);
    return localStorage.getItem(FINISH_CLAIM_KEY) === token;
  } catch {
    return true;
  }
};

const openAlertDb = () =>
  new Promise((resolve, reject) => {
    if (!globalThis.indexedDB) {
      reject(new Error('no-idb'));
      return;
    }
    const req = indexedDB.open(ALERT_DB, 1);
    req.onupgradeneeded = () => {
      const db = req.result;
      if (!db.objectStoreNames.contains(ALERT_STORE)) db.createObjectStore(ALERT_STORE);
    };
    req.onsuccess = () => resolve(req.result);
    req.onerror = () => reject(req.error || new Error('idb'));
  });

const idbPut = async (key, value) => {
  const db = await openAlertDb();
  await new Promise((resolve, reject) => {
    const tx = db.transaction(ALERT_STORE, 'readwrite');
    tx.objectStore(ALERT_STORE).put(value, key);
    tx.oncomplete = () => resolve();
    tx.onerror = () => reject(tx.error);
  });
  db.close();
};

const idbGet = async (key) => {
  const db = await openAlertDb();
  const value = await new Promise((resolve, reject) => {
    const tx = db.transaction(ALERT_STORE, 'readonly');
    const req = tx.objectStore(ALERT_STORE).get(key);
    req.onsuccess = () => resolve(req.result ?? null);
    req.onerror = () => reject(req.error);
  });
  db.close();
  return value;
};

const postWorker = async (message) => {
  try {
    const reg = await navigator.serviceWorker?.ready;
    const worker = reg?.active || navigator.serviceWorker?.controller;
    worker?.postMessage(message);
  } catch {
    /* no worker */
  }
};

export const writeFinishSchedule = async (schedule) => {
  try {
    await idbPut('finish', schedule);
  } catch {
    /* ignore */
  }
  await postWorker({ type: 'alerts-sync' });
};

export const clearFinishSchedule = async () => {
  try {
    await idbPut('finish', null);
  } catch {
    /* ignore */
  }
  await postWorker({ type: 'alerts-sync' });
};

export const readFinishSchedule = async () => {
  try {
    return await idbGet('finish');
  } catch {
    return null;
  }
};

export const markFinishNotified = async (endAt) => {
  const current = await readFinishSchedule();
  if (!current || Number(current.endAt) !== Number(endAt)) return;
  await writeFinishSchedule({ ...current, fired: true });
};

export const finishAlreadyNotified = async (endAt) => {
  const current = await readFinishSchedule();
  return !!(current && Number(current.endAt) === Number(endAt) && current.fired);
};

export const writeNudgeSchedule = async (schedule) => {
  try {
    await idbPut('nudge', schedule);
  } catch {
    /* ignore */
  }
  await postWorker({ type: 'alerts-sync' });
};

export const requestNudgeSync = async () => {
  try {
    const reg = await navigator.serviceWorker?.ready;
    if (reg && 'periodicSync' in reg) {
      await reg.periodicSync.register('5min-nudge', { minInterval: 60 * 60 * 1000 });
    }
  } catch {
    /* permission or unsupported */
  }
  await postWorker({ type: 'alerts-sync' });
};

/**
 * @param {Date} now
 * @param {{
 *   enabled?: boolean,
 *   hour?: number,
 *   days?: string,
 *   quietEnabled?: boolean,
 *   quietStart?: number,
 *   quietEnd?: number,
 *   todayKey?: string,
 *   todayCount?: number,
 *   lastShownDay?: string,
 * }} nudge
 */
export const nudgeIsDue = (now, nudge) => {
  if (!nudge || !nudge.enabled) return false;
  const today = dayKey(now);
  if (nudge.lastShownDay === today) return false;
  if (nudge.todayKey === today && Number(nudge.todayCount) > 0) return false;
  const dow = now.getDay();
  const weekday = dow >= 1 && dow <= 5;
  if (nudge.days === 'weekdays' && !weekday) return false;
  if (nudge.days === 'weekends' && weekday) return false;
  if (nudge.quietEnabled) {
    const hour = now.getHours();
    const start = Number(nudge.quietStart);
    const end = Number(nudge.quietEnd);
    if (Number.isFinite(start) && Number.isFinite(end) && start !== end) {
      const quiet = start < end ? hour >= start && hour < end : hour >= start || hour < end;
      if (quiet) return false;
    }
  }
  return now.getHours() >= Number(nudge.hour || 0);
};

export const publishTimerState = (snapshot) => {
  try {
    const channel = new BroadcastChannel(TIMER_CHANNEL);
    channel.postMessage({ type: 'timer', tab: tabId(), snapshot });
    channel.close();
  } catch {
    /* unsupported */
  }
};

export const subscribeTimerState = (onSnapshot) => {
  /** @type {BroadcastChannel | null} */
  let channel = null;
  try {
    channel = new BroadcastChannel(TIMER_CHANNEL);
    channel.addEventListener('message', (event) => {
      const data = event.data;
      if (!data || data.type !== 'timer' || data.tab === tabId()) return;
      onSnapshot(data.snapshot);
    });
  } catch {
    channel = null;
  }
  const onStorage = (event) => {
    if (event.key !== '5min.web.timer.v1' || !event.newValue) return;
    try {
      onSnapshot(JSON.parse(event.newValue));
    } catch {
      /* ignore */
    }
  };
  window.addEventListener('storage', onStorage);
  return () => {
    channel?.close();
    window.removeEventListener('storage', onStorage);
  };
};

export { dayKey };
