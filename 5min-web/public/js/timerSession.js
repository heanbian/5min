/**
 * Copyright 2026 MA HONG
 * Licensed under the Apache License, Version 2.0
 *
 * Persist an in-progress timer across tab discard (localStorage + sessionStorage).
 */

export const TIMER_SESSION_KEY = '5min.web.timer.v1';
/** Ignore snapshots older than history retention. */
export const MAX_AGE_MS = 14 * 24 * 60 * 60 * 1000;

const readJson = (store) => {
  if (!store || typeof store.getItem !== 'function') return null;
  try {
    const raw = store.getItem(TIMER_SESSION_KEY);
    if (!raw) return null;
    const data = JSON.parse(raw);
    if (!data || typeof data !== 'object') return null;
    return data;
  } catch {
    return null;
  }
};

const writeJson = (store, json) => {
  if (!store || typeof store.setItem !== 'function') return;
  try {
    store.setItem(TIMER_SESSION_KEY, json);
  } catch {
    /* private mode / quota */
  }
};

const removeKey = (store) => {
  if (!store || typeof store.removeItem !== 'function') return;
  try {
    store.removeItem(TIMER_SESSION_KEY);
  } catch {
    /* ignore */
  }
};

/**
 * @param {unknown} data
 * @param {number} [now]
 * @returns {boolean}
 */
export const isFreshSnapshot = (data, now = Date.now()) => {
  if (!data || typeof data !== 'object') return false;
  const savedAt = Number(/** @type {{savedAt?: unknown}} */ (data).savedAt);
  if (!Number.isFinite(savedAt) || savedAt <= 0) return false;
  if (now - savedAt > MAX_AGE_MS || savedAt > now + 60_000) return false;
  const totalMs = Number(/** @type {{totalMs?: unknown}} */ (data).totalMs);
  return Number.isFinite(totalMs) && totalMs >= 1000 && totalMs <= 3_600_000;
};

const savedAtOf = (data) => {
  const savedAt = Number(data && data.savedAt);
  return Number.isFinite(savedAt) ? savedAt : 0;
};

/**
 * Prefer the newer of this tab's sessionStorage and shared localStorage,
 * so another tab's running timer is not hidden by a stale same-tab copy.
 * @returns {Record<string, unknown> | null}
 */
export const readTimerSession = () => {
  const session = readJson(globalThis.sessionStorage);
  const local = readJson(globalThis.localStorage);
  const sessionOk = isFreshSnapshot(session);
  const localOk = isFreshSnapshot(local);
  if (sessionOk && localOk) return savedAtOf(local) > savedAtOf(session) ? local : session;
  if (sessionOk) return session;
  if (localOk) return local;
  return null;
};

/** @param {Record<string, unknown>} data */
export const writeTimerSession = (data) => {
  const payload = { ...data, savedAt: Date.now() };
  let json;
  try {
    json = JSON.stringify(payload);
  } catch {
    return;
  }
  writeJson(globalThis.sessionStorage, json);
  writeJson(globalThis.localStorage, json);
};

export const clearTimerSessionStore = () => {
  removeKey(globalThis.sessionStorage);
  removeKey(globalThis.localStorage);
};

/**
 * @param {Record<string, unknown>} data
 * @param {number} [now]
 * @returns {{
 *   totalMs: number,
 *   remainMs: number,
 *   endAt: number,
 *   running: boolean,
 *   finished: boolean,
 *   activeScene: string | null,
 *   inOvertime: boolean,
 *   overtimeAt: number,
 *   warnMinuteFired: boolean,
 *   lastRecordedSessionId: string,
 *   shouldFinish: boolean,
 *   completed: boolean,
 * } | null}
 */
export const interpretRestore = (data, now = Date.now()) => {
  if (!isFreshSnapshot(data, now)) return null;
  const totalMs = Math.floor(Number(data.totalMs));
  const sceneRaw = data.activeScene;
  const activeScene = sceneRaw == null || sceneRaw === '' ? null : String(sceneRaw);
  const completed = !!data.completed;
  const warnMinuteFired = !!data.warnMinuteFired;
  const lastRecordedSessionId = String(data.lastRecordedSessionId || '');
  const wasRunning = !!data.running;
  const savedEnd = Number(data.endAt);

  if (wasRunning && Number.isFinite(savedEnd) && savedEnd > 0) {
    const remainMs = savedEnd - now;
    if (remainMs <= 0) {
      if (completed) {
        return {
          totalMs,
          remainMs: 0,
          endAt: 0,
          running: false,
          finished: true,
          activeScene,
          inOvertime: true,
          overtimeAt: Number.isFinite(Number(data.overtimeAt))
            ? Math.floor(Number(data.overtimeAt))
            : now,
          warnMinuteFired: true,
          lastRecordedSessionId,
          shouldFinish: false,
          completed: true,
        };
      }
      return {
        totalMs,
        remainMs: 0,
        endAt: savedEnd,
        running: false,
        finished: false,
        activeScene,
        inOvertime: false,
        overtimeAt: 0,
        warnMinuteFired: true,
        lastRecordedSessionId: '',
        shouldFinish: true,
        completed: false,
      };
    }
    return {
      totalMs,
      remainMs,
      endAt: savedEnd,
      running: true,
      finished: false,
      activeScene,
      inOvertime: false,
      overtimeAt: 0,
      warnMinuteFired: warnMinuteFired || remainMs <= 60_000,
      lastRecordedSessionId: '',
      shouldFinish: false,
      completed: false,
    };
  }

  const savedRemain = Number(data.remainMs);
  const remainMs = Number.isFinite(savedRemain)
    ? Math.min(totalMs, Math.max(0, Math.floor(savedRemain)))
    : totalMs;
  const finished = !!data.finished || remainMs <= 0;
  const inOvertime = !!data.inOvertime && finished;
  return {
    totalMs,
    remainMs: finished ? 0 : remainMs,
    endAt: 0,
    running: false,
    finished,
    activeScene,
    inOvertime,
    overtimeAt: inOvertime && Number.isFinite(Number(data.overtimeAt))
      ? Math.floor(Number(data.overtimeAt))
      : 0,
    warnMinuteFired: warnMinuteFired || remainMs <= 60_000,
    lastRecordedSessionId,
    shouldFinish: false,
    completed: completed || finished,
  };
};
