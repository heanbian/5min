/**
 * Copyright 2026 MA HONG
 * Licensed under the Apache License, Version 2.0
 *
 * App settings (localStorage). Session history lives in history.js.
 */

import { getPreferredAmbient, setAmbientMode } from './ambient.js';
import {
  listCustomScenes,
  setCustomScenes as writeCustomScenes,
  clampMinutes,
} from './custom-scenes.js';
import * as retention from './retention.js';
import {
  getStandRitual,
  setStandRitual,
  getAlertProfile,
  setAlertProfile,
  getShowOvertimeInsight,
  setShowOvertimeInsight,
} from './p0Features.js';

const LOCALE_KEY = '5min.locale';
const CUSTOM_MIN_KEY = '5min.customMin';
const FINISH_TONE_KEY = '5min.finish_tone';
const FINISH_VIBRATE_KEY = '5min.finish_vibrate';
const FINISH_NOTIFY_KEY = '5min.finish_notify';
const STORAGE_MODE_KEY = '5min.storage_mode';
const DEVICE_ID_KEY = '5min.device_id';
const DEVICE_SECRET_KEY = '5min.device_secret';
const WARN_MINUTE_KEY = '5min.warn_minute';

const lsGet = (key) => {
  try {
    return localStorage.getItem(key);
  } catch {
    return null;
  }
};

const lsSet = (key, value) => {
  try {
    localStorage.setItem(key, value);
  } catch {
    /* ignore */
  }
};

const lsRemove = (key) => {
  try {
    localStorage.removeItem(key);
  } catch {
    /* ignore */
  }
};

export const getLocale = () => String(lsGet(LOCALE_KEY) || '');

export const setLocale = (code) => {
  lsSet(LOCALE_KEY, String(code || ''));
};

export const getAmbient = () => getPreferredAmbient() || 'off';

export const getCustomMin = (fallback = 5) => {
  const n = Number(lsGet(CUSTOM_MIN_KEY));
  if (!Number.isFinite(n) || n < 1) return fallback;
  return Math.min(90, Math.floor(n));
};

export const setCustomMin = (min) => {
  const n = clampMinutes(min || 5);
  lsSet(CUSTOM_MIN_KEY, String(n));
  return n;
};

export const getCustomScenes = () => listCustomScenes();

export const setCustomScenes = (scenes) => writeCustomScenes(scenes);

const migrateFinishAlertPrefsIfNeeded = () => {
  if (lsGet(FINISH_TONE_KEY) !== null) return;
  const ambient = getAmbient();
  const legacyTone = ambient !== 'off';
  lsSet(FINISH_TONE_KEY, legacyTone ? '1' : '0');
  lsSet(FINISH_VIBRATE_KEY, '1');
  lsSet(FINISH_NOTIFY_KEY, '1');
};

const readBool = (key, fallback) => {
  const v = lsGet(key);
  if (v === null || v === '') return fallback;
  return v === '1' || v === 'true';
};

export const getFinishTone = () => {
  migrateFinishAlertPrefsIfNeeded();
  return readBool(FINISH_TONE_KEY, getAmbient() !== 'off');
};

export const setFinishTone = (on) => {
  lsSet(FINISH_TONE_KEY, on ? '1' : '0');
};

export const getFinishVibrate = () => {
  migrateFinishAlertPrefsIfNeeded();
  return readBool(FINISH_VIBRATE_KEY, true);
};

export const setFinishVibrate = (on) => {
  lsSet(FINISH_VIBRATE_KEY, on ? '1' : '0');
};

export const getFinishNotify = () => {
  migrateFinishAlertPrefsIfNeeded();
  return readBool(FINISH_NOTIFY_KEY, true);
};

export const setFinishNotify = (on) => {
  lsSet(FINISH_NOTIFY_KEY, on ? '1' : '0');
};

/** One-minute remaining cue; default on. */
export const getWarnMinute = () => readBool(WARN_MINUTE_KEY, true);

export const setWarnMinute = (on) => {
  lsSet(WARN_MINUTE_KEY, on ? '1' : '0');
};

export const getStorageMode = () => {
  const v = String(lsGet(STORAGE_MODE_KEY) || 'local');
  return v === 'cloud' ? 'cloud' : 'local';
};

export const setStorageMode = (mode) => {
  lsSet(STORAGE_MODE_KEY, mode === 'cloud' ? 'cloud' : 'local');
};

export const getDeviceId = () => String(lsGet(DEVICE_ID_KEY) || '');

export const getDeviceSecret = () => String(lsGet(DEVICE_SECRET_KEY) || '');

export const setDeviceCredentials = (deviceId, deviceSecret) => {
  lsSet(DEVICE_ID_KEY, String(deviceId || ''));
  lsSet(DEVICE_SECRET_KEY, String(deviceSecret || ''));
};

export const clearDeviceCredentials = () => {
  lsRemove(DEVICE_ID_KEY);
  lsRemove(DEVICE_SECRET_KEY);
};

/** Recovery code: deviceId:deviceSecret */
export const formatRecoveryCode = () => {
  const id = getDeviceId();
  const secret = getDeviceSecret();
  if (!id || !secret) return '';
  return `${id}:${secret}`;
};

/**
 * @param {string} raw
 * @returns {{ deviceId: string, deviceSecret: string } | null}
 */
export const parseRecoveryCode = (raw) => {
  const text = String(raw || '').trim().replace(/\s+/g, '');
  const idx = text.indexOf(':');
  if (idx <= 0) return null;
  const deviceId = text.slice(0, idx);
  const deviceSecret = text.slice(idx + 1);
  // Align with server DEVICE_ID_RE / SECRET_RE.
  if (
    !/^[0-9a-f]{8}-[0-9a-f]{4}-[1-5][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i.test(
      deviceId,
    )
  ) {
    return null;
  }
  if (!/^[0-9a-f]{32,128}$/i.test(deviceSecret)) return null;
  return { deviceId, deviceSecret };
};

// —— Light on-device profiles (prefs + custom scenes; never cloud secrets) ——

const PROFILES_KEY = '5min.profiles';
const ACTIVE_PROFILE_KEY = '5min.profiles_active';
export const MAX_PROFILES = 3;

const profileMakeId = () => {
  const uuid =
    typeof crypto !== 'undefined' && typeof crypto.randomUUID === 'function'
      ? crypto.randomUUID()
      : `${Date.now().toString(16)}-${Math.random().toString(16).slice(2, 10)}`;
  return `profile_${uuid}`;
};

const captureProfileSnapshot = () => ({
  locale: getLocale(),
  ambient: getAmbient(),
  finishTone: getFinishTone(),
  finishVibrate: getFinishVibrate(),
  finishNotify: getFinishNotify(),
  warnMinute: getWarnMinute(),
  customMin: getCustomMin(),
  standRitual: getStandRitual(),
  alertProfile: getAlertProfile(),
  overtimeInsight: getShowOvertimeInsight(),
  ...retention.retentionPrefsPayload(),
  customScenes: getCustomScenes(),
});

const applyProfileSnapshot = (snap) => {
  if (!snap || typeof snap !== 'object') return;
  if (typeof snap.locale === 'string') setLocale(snap.locale);
  if (typeof snap.ambient === 'string') void setAmbientMode(snap.ambient);
  if (typeof snap.finishTone === 'boolean') setFinishTone(snap.finishTone);
  if (typeof snap.finishVibrate === 'boolean') setFinishVibrate(snap.finishVibrate);
  if (typeof snap.finishNotify === 'boolean') setFinishNotify(snap.finishNotify);
  if (typeof snap.warnMinute === 'boolean') setWarnMinute(snap.warnMinute);
  if (snap.customMin != null) setCustomMin(snap.customMin);
  if (typeof snap.standRitual === 'string') setStandRitual(snap.standRitual);
  if (typeof snap.alertProfile === 'string') setAlertProfile(snap.alertProfile);
  if (typeof snap.overtimeInsight === 'boolean') setShowOvertimeInsight(snap.overtimeInsight);
  retention.applyRetentionPrefs(snap);
  if (Array.isArray(snap.customScenes)) setCustomScenes(snap.customScenes);
};

const readProfiles = () => {
  try {
    const raw = lsGet(PROFILES_KEY);
    if (!raw) return [];
    const parsed = JSON.parse(raw);
    if (!Array.isArray(parsed)) return [];
    return parsed
      .filter((p) => p && typeof p === 'object' && p.id && p.name)
      .slice(0, MAX_PROFILES)
      .map((p) => ({
        id: String(p.id),
        name: String(p.name).slice(0, 24),
        snapshot: p.snapshot && typeof p.snapshot === 'object' ? p.snapshot : {},
      }));
  } catch {
    return [];
  }
};

const writeProfiles = (list) => {
  lsSet(PROFILES_KEY, JSON.stringify((list || []).slice(0, MAX_PROFILES)));
};

export const listProfiles = () => readProfiles();

export const getActiveProfileId = () => String(lsGet(ACTIVE_PROFILE_KEY) || '');

export const saveActiveProfileSnapshot = () => {
  const id = getActiveProfileId();
  if (!id) return;
  const list = readProfiles();
  const idx = list.findIndex((p) => p.id === id);
  if (idx < 0) return;
  list[idx] = { ...list[idx], snapshot: captureProfileSnapshot() };
  writeProfiles(list);
};

/**
 * @param {string} name
 * @returns {{ id: string, name: string } | null}
 */
export const addProfile = (name) => {
  const list = readProfiles();
  if (list.length >= MAX_PROFILES) return null;
  const cleaned = String(name || '').trim().slice(0, 24);
  if (!cleaned) return null;
  saveActiveProfileSnapshot();
  const id = profileMakeId();
  list.push({ id, name: cleaned, snapshot: captureProfileSnapshot() });
  writeProfiles(list);
  lsSet(ACTIVE_PROFILE_KEY, id);
  return { id, name: cleaned };
};

/**
 * @param {string} id
 * @returns {boolean}
 */
export const switchProfile = (id) => {
  const sid = String(id || '');
  const list = readProfiles();
  const target = list.find((p) => p.id === sid);
  if (!target) return false;
  saveActiveProfileSnapshot();
  applyProfileSnapshot(target.snapshot);
  lsSet(ACTIVE_PROFILE_KEY, sid);
  return true;
};
