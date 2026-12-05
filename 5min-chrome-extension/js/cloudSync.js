/**
 * Copyright 2026 学记宝 / xuejibao.com
 * Licensed under the Apache License, Version 2.0
 *
 * Device-bound cloud sync for prefs + 14-day history.
 */

import * as prefs from './prefs.js';
import {
  getHistory,
  replaceAll as replaceHistory,
} from './history.js';
import * as p0 from './p0Features.js';
import * as retention from './retention.js';
import { setAmbientMode, getAmbientMode } from './ambient.js';
import { CLOUD_ORIGIN_PATTERN, STORAGE_API_BASE } from './extConfig.js';

const API_BASE = STORAGE_API_BASE;
/** Skip further cloud fetches after a transport failure (e.g. server down, SW-cached page). */
const CLOUD_DOWN_MS = 5 * 60 * 1000;
/** Align with server register window (10/min) so reloads do not keep hammering. */
const RATE_LIMIT_MS = 65 * 1000;
const RATE_LIMIT_KEY = '5min_cloud_rl_until';
const HTTP_FAIL_TRIP = 3;
let cloudDownUntil = 0;
let registeredOk = false;
let httpFailStreak = 0;
/** @type {Promise<void> | null} */
let registerInflight = null;

const readRateLimitUntil = () => {
  try {
    const n = Number(sessionStorage.getItem(RATE_LIMIT_KEY) || 0);
    return Number.isFinite(n) ? n : 0;
  } catch {
    return 0;
  }
};

const isCloudDown = () => Date.now() < cloudDownUntil || Date.now() < readRateLimitUntil();

const markCloudDown = (ms = CLOUD_DOWN_MS) => {
  cloudDownUntil = Math.max(cloudDownUntil, Date.now() + ms);
  registeredOk = false;
  httpFailStreak = 0;
};

const markRateLimited = () => {
  const until = Date.now() + RATE_LIMIT_MS;
  try {
    sessionStorage.setItem(RATE_LIMIT_KEY, String(until));
  } catch {
    /* ignore */
  }
  markCloudDown(RATE_LIMIT_MS);
};

const clearRateLimit = () => {
  try {
    sessionStorage.removeItem(RATE_LIMIT_KEY);
  } catch {
    /* ignore */
  }
};

const requireWebCrypto = () => {
  if (typeof crypto === 'undefined' || typeof crypto.getRandomValues !== 'function') {
    throw new Error('Web Crypto required for device credentials');
  }
};

const randomBytes = (len) => {
  requireWebCrypto();
  const out = new Uint8Array(len);
  crypto.getRandomValues(out);
  return out;
};

const makeUuid = () => {
  if (typeof crypto !== 'undefined' && typeof crypto.randomUUID === 'function') {
    return crypto.randomUUID();
  }
  const bytes = randomBytes(16);
  bytes[6] = (bytes[6] & 0x0f) | 0x40;
  bytes[8] = (bytes[8] & 0x3f) | 0x80;
  const hex = Array.from(bytes, (b) => b.toString(16).padStart(2, '0')).join('');
  return (
    `${hex.slice(0, 8)}-${hex.slice(8, 12)}-${hex.slice(12, 16)}-` +
    `${hex.slice(16, 20)}-${hex.slice(20)}`
  );
};

const makeSecret = () =>
  Array.from(randomBytes(32), (b) => b.toString(16).padStart(2, '0')).join('');

export const ensureDeviceCredentials = () => {
  let deviceId = prefs.getDeviceId();
  let deviceSecret = prefs.getDeviceSecret();
  if (!deviceId || !deviceSecret) {
    deviceId = makeUuid();
    deviceSecret = makeSecret();
    prefs.setDeviceCredentials(deviceId, deviceSecret);
  }
  return { deviceId, deviceSecret };
};

/**
 * Ensure optional host permission before cloud fetch (Chrome Web Store).
 * Call from a user gesture when requesting for the first time.
 */
export const ensureCloudHostPermission = async () => {
  try {
    if (typeof chrome === 'undefined' || !chrome.permissions?.contains) return true;
    const ok = await chrome.permissions.contains({ origins: [CLOUD_ORIGIN_PATTERN] });
    if (ok) return true;
    if (typeof chrome.permissions.request !== 'function') return false;
    return !!(await chrome.permissions.request({ origins: [CLOUD_ORIGIN_PATTERN] }));
  } catch {
    return false;
  }
};

/** Drop optional host access when the user turns cloud sync off. */
export const revokeCloudHostPermission = async () => {
  try {
    if (typeof chrome === 'undefined' || !chrome.permissions?.remove) return;
    const has = await chrome.permissions.contains({ origins: [CLOUD_ORIGIN_PATTERN] });
    if (!has) return;
    await chrome.permissions.remove({ origins: [CLOUD_ORIGIN_PATTERN] });
  } catch {
    /* ignore */
  }
};

const request = async (method, path, body) => {
  if (isCloudDown()) {
    const offline = new Error('offline');
    offline.status = 0;
    throw offline;
  }
  if (!(await ensureCloudHostPermission())) {
    const denied = new Error('cloud host permission denied');
    denied.status = 0;
    throw denied;
  }
  const { deviceId, deviceSecret } = ensureDeviceCredentials();
  /** @type {Record<string, string>} */
  const headers = {
    'X-Device-Id': deviceId,
    'X-Device-Secret': deviceSecret,
  };
  /** @type {RequestInit} */
  const opts = { method, headers };
  if (body != null && method !== 'GET' && method !== 'DELETE') {
    headers['Content-Type'] = 'application/json';
    opts.body = JSON.stringify(body);
  }
  let res;
  try {
    res = await fetch(API_BASE + path, opts);
  } catch (err) {
    markCloudDown();
    throw err;
  }
  let data = {};
  try {
    data = await res.json();
  } catch {
    data = {};
  }
  if (res.ok && data && data.success) {
    httpFailStreak = 0;
    return data.data;
  }
  const status = res.status;
  if (status === 429) {
    markRateLimited();
  } else if (status >= 500) {
    httpFailStreak += 1;
    // 503 = cloud/DB unavailable; trip circuit immediately. Other 5xx after a few tries.
    if (status === 502 || status === 503 || status === 500 || httpFailStreak >= HTTP_FAIL_TRIP) {
      markCloudDown();
    }
  }
  // Never echo credentials; keep server message short.
  const msg = String((data && data.message) || `HTTP ${status}`).slice(0, 200);
  const err = new Error(msg);
  err.status = status;
  throw err;
};

export const prefsPayload = () => ({
  locale: prefs.getLocale() || '',
  ambient: getAmbientMode() || 'off',
  storageMode: prefs.getStorageMode(),
  finishTone: prefs.getFinishTone(),
  finishVibrate: prefs.getFinishVibrate(),
  finishNotify: prefs.getFinishNotify(),
  standRitual: p0.getStandRitual(),
  alertProfile: p0.getAlertProfile(),
  overtimeInsight: p0.getShowOvertimeInsight(),
  warnMinute: prefs.getWarnMinute(),
  ...retention.retentionPrefsPayload(),
  customMin: prefs.getCustomMin(5),
  customScenes: prefs.getCustomScenes(),
});

const sessionsPayload = () =>
  getHistory().map((row) => ({
    clientId: row.id,
    at: row.at,
    minutes: row.minutes,
    sceneId: row.sceneId || '',
    elapsedMs: row.elapsedMs || 0,
  }));

/**
 * @param {Record<string, unknown>} remote
 * @param {{ onLocale?: (code: string) => void }} [hooks]
 */
export const applyRemotePrefs = (remote, hooks = {}) => {
  if (!remote || typeof remote !== 'object') return;
  if (remote.locale) {
    const code = String(remote.locale);
    prefs.setLocale(code);
    hooks.onLocale?.(code);
  }
  if (remote.ambient) void setAmbientMode(String(remote.ambient));
  if (typeof remote.finishTone === 'boolean') prefs.setFinishTone(remote.finishTone);
  if (typeof remote.finishVibrate === 'boolean') prefs.setFinishVibrate(remote.finishVibrate);
  if (typeof remote.finishNotify === 'boolean') prefs.setFinishNotify(remote.finishNotify);
  if (remote.standRitual === 'off' || remote.standRitual === 'basic') {
    p0.setStandRitual(remote.standRitual);
  }
  if (
    remote.alertProfile === 'normal' ||
    remote.alertProfile === 'quiet' ||
    remote.alertProfile === 'silent'
  ) {
    p0.setAlertProfile(remote.alertProfile);
  }
  if (typeof remote.overtimeInsight === 'boolean') {
    p0.setShowOvertimeInsight(remote.overtimeInsight);
  }
  if (typeof remote.warnMinute === 'boolean') prefs.setWarnMinute(remote.warnMinute);
  retention.applyRetentionPrefs(remote);
  if (remote.customMin != null) prefs.setCustomMin(remote.customMin);
  if (Array.isArray(remote.customScenes)) prefs.setCustomScenes(remote.customScenes);
};

const MAX_REMOTE_SESSIONS = 500;
const MAX_CLIENT_ID_LEN = 64;
const MAX_SCENE_ID_LEN = 64;

const mergeRemoteSessions = (remoteSessions) => {
  if (!Array.isArray(remoteSessions) || remoteSessions.length === 0) return;
  const local = getHistory();
  const byId = new Map(local.map((r) => [r.id, r]));
  const limit = Math.min(remoteSessions.length, MAX_REMOTE_SESSIONS);
  for (let i = 0; i < limit; i += 1) {
    const s = remoteSessions[i];
    if (!s) continue;
    let id = String(s.clientId || s.id || '');
    if (!id) continue;
    if (id.length > MAX_CLIENT_ID_LEN) id = id.slice(0, MAX_CLIENT_ID_LEN);
    const at = Math.floor(Number(s.at) || 0);
    const minutes = Math.floor(Number(s.minutes) || 0);
    if (at <= 0 || minutes <= 0) continue;
    let sceneId = String(s.sceneId || '');
    if (sceneId.length > MAX_SCENE_ID_LEN) sceneId = sceneId.slice(0, MAX_SCENE_ID_LEN);
    const next = {
      id,
      at,
      minutes,
      sceneId,
      elapsedMs: Math.max(0, Math.floor(Number(s.elapsedMs) || 0)),
    };
    const prev = byId.get(id);
    if (!prev || next.at >= prev.at) byId.set(id, next);
  }
  const merged = Array.from(byId.values()).sort((a, b) => b.at - a.at);
  replaceHistory(merged);
};

export const register = async () => {
  // Credentials only in X-Device-* headers — body must not include them (server 400).
  ensureDeviceCredentials();
  await request('POST', '/register', {});
  registeredOk = true;
};

const ensureRegistered = async () => {
  if (registeredOk) return;
  if (!registerInflight) {
    registerInflight = register().finally(() => {
      registerInflight = null;
    });
  }
  await registerInflight;
};

/**
 * Run a cloud write/read. If the device is not registered yet (401), register once and retry.
 * Avoids calling /register on every page load when the device already exists.
 * @param {() => Promise<unknown>} op
 */
const withDeviceAuth = async (op) => {
  ensureDeviceCredentials();
  try {
    const out = await op();
    registeredOk = true;
    return out;
  } catch (err) {
    const status = Number(err && err.status) || 0;
    if (status !== 401) throw err;
    await ensureRegistered();
    const out = await op();
    registeredOk = true;
    return out;
  }
};

export const pushSnapshot = async () =>
  withDeviceAuth(() =>
    request('PUT', '/snapshot', {
      prefs: prefsPayload(),
      sessions: sessionsPayload(),
    })
  );

export const pullAndMerge = async (hooks) => {
  const snap = await withDeviceAuth(() => request('GET', '/snapshot'));
  if (snap && snap.prefs) applyRemotePrefs(snap.prefs, hooks);
  if (snap && Array.isArray(snap.sessions)) mergeRemoteSessions(snap.sessions);
  return snap;
};

export const syncNow = async (hooks) => {
  if (prefs.getStorageMode() !== 'cloud') return { skipped: true };
  if (isCloudDown()) return { skipped: true };
  await pushSnapshot();
  await pullAndMerge(hooks);
  return { ok: true };
};

export const pushPrefsOnly = async () => {
  if (prefs.getStorageMode() !== 'cloud' || isCloudDown()) return;
  await withDeviceAuth(() => request('PUT', '/prefs', { prefs: prefsPayload() }));
};

export const pushSessionsOnly = async () => {
  if (prefs.getStorageMode() !== 'cloud' || isCloudDown()) return;
  await withDeviceAuth(() => request('PUT', '/sessions', { sessions: sessionsPayload() }));
};

export const deleteRemoteSession = async (clientId) => {
  if (prefs.getStorageMode() !== 'cloud' || !clientId || isCloudDown()) return;
  await withDeviceAuth(() => request('DELETE', `/sessions/${encodeURIComponent(clientId)}`));
};

export const clearRemoteSessions = async () => {
  if (prefs.getStorageMode() !== 'cloud' || isCloudDown()) return;
  await withDeviceAuth(() => request('POST', '/sessions/clear', {}));
};

export const enableCloud = async (hooks) => {
  prefs.setStorageMode('cloud');
  cloudDownUntil = 0;
  registeredOk = false;
  clearRateLimit();
  try {
    await ensureRegistered();
    await syncNow(hooks);
  } catch (e) {
    prefs.setStorageMode('local');
    prefs.clearDeviceCredentials();
    throw e;
  }
};

export const disableCloud = () => {
  prefs.setStorageMode('local');
  prefs.clearDeviceCredentials();
  registeredOk = false;
  cloudDownUntil = 0;
  httpFailStreak = 0;
  clearRateLimit();
  void revokeCloudHostPermission();
};

/**
 * Restore from user-held recovery code, then sync.
 * @param {string} code
 * @param {{ onLocale?: (code: string) => void }} [hooks]
 */
export const restoreWithCode = async (code, hooks) => {
  const parsed = prefs.parseRecoveryCode(code);
  if (!parsed) {
    const err = new Error('invalid');
    err.code = 'invalid';
    throw err;
  }
  prefs.setDeviceCredentials(parsed.deviceId, parsed.deviceSecret);
  prefs.setStorageMode('cloud');
  cloudDownUntil = 0;
  registeredOk = false;
  clearRateLimit();
  try {
    await syncNow(hooks);
  } catch (e) {
    prefs.setStorageMode('local');
    prefs.clearDeviceCredentials();
    throw e;
  }
};
