/**
 * Copyright 2026 MA HONG
 * Licensed under the Apache License, Version 2.0
 *
 * On-device JSON backup of prefs, custom scenes, and 14-day history.
 * Never includes cloud device secrets. Mirrors web localBackup.js.
 */

const prefs = require('./prefs');
const { getHistory, replaceAll: replaceHistory } = require('./history');
const p0 = require('./p0Features');
const retention = require('./retention');
const { setAmbientMode } = require('./ambient');

const BACKUP_KIND = '5min.chat.backup';
const BACKUP_VERSION = 1;
const MAX_BACKUP_BYTES = 1000000;
const MAX_HISTORY_ROWS = 500;

function buildBackup() {
  return {
    kind: BACKUP_KIND,
    v: BACKUP_VERSION,
    exportedAt: new Date().toISOString(),
    prefs: {
      locale: prefs.getLocale() || '',
      ambient: prefs.getAmbient() || 'off',
      storageMode: prefs.getStorageMode(),
      finishTone: prefs.getFinishTone(),
      finishVibrate: prefs.getFinishVibrate(),
      finishNotify: prefs.getFinishNotify(),
      warnMinute: prefs.getWarnMinute(),
      standRitual: p0.getStandRitual(),
      alertProfile: p0.getAlertProfile(),
      overtimeInsight: p0.getShowOvertimeInsight(),
      ...retention.retentionPrefsPayload(),
      customMin: prefs.getCustomMin(5),
      customScenes: prefs.getCustomScenes(),
    },
    overtimeStats: p0.exportOvertimeStats(),
    history: getHistory(),
  };
}

function backupToJson(snapshot) {
  return `${JSON.stringify(snapshot || buildBackup())}\n`;
}

function defaultFileName() {
  return `5min-backup-${new Date().toISOString().slice(0, 10)}.json`;
}

/**
 * @param {unknown} raw
 * @returns {Record<string, unknown> | null}
 */
function parseBackup(raw) {
  let data = raw;
  if (typeof raw === 'string') {
    let text = raw;
    if (text.charCodeAt(0) === 0xfeff) text = text.slice(1);
    text = text.trim();
    if (!text || text.length > MAX_BACKUP_BYTES) return null;
    try {
      data = JSON.parse(text);
    } catch (e) {
      return null;
    }
  }
  if (!data || typeof data !== 'object') return null;
  const obj = data;
  if (obj.kind !== BACKUP_KIND) return null;
  const v = Number(obj.v);
  if (!Number.isFinite(v) || v < 1 || v > BACKUP_VERSION) return null;
  if (obj.deviceSecret || obj.deviceId || obj.recoveryCode) return null;
  if (obj.prefs && typeof obj.prefs === 'object') {
    const p = obj.prefs;
    if (p.deviceSecret || p.deviceId) return null;
  }
  if (Array.isArray(obj.history) && obj.history.length > MAX_HISTORY_ROWS) {
    const rows = obj.history
      .slice()
      .sort((a, b) => {
        const atA = Number(a && typeof a === 'object' ? a.at : 0) || 0;
        const atB = Number(b && typeof b === 'object' ? b.at : 0) || 0;
        return atB - atA;
      })
      .slice(0, MAX_HISTORY_ROWS);
    obj.history = rows;
  }
  return obj;
}

/**
 * @param {Record<string, unknown>} snapshot
 * @param {{ onLocale?: (code: string) => void }} [hooks]
 */
function applyBackup(snapshot, hooks) {
  const parsed = parseBackup(snapshot);
  if (!parsed) return false;
  const remote =
    parsed.prefs && typeof parsed.prefs === 'object' ? parsed.prefs : {};
  if (remote.locale) {
    const code = String(remote.locale);
    prefs.setLocale(code);
    if (hooks && typeof hooks.onLocale === 'function') hooks.onLocale(code);
  }
  if (remote.ambient) {
    try {
      setAmbientMode(String(remote.ambient));
    } catch (e) {
      prefs.setAmbient(String(remote.ambient));
    }
  }
  if (typeof remote.finishTone === 'boolean') prefs.setFinishTone(remote.finishTone);
  if (typeof remote.finishVibrate === 'boolean') {
    prefs.setFinishVibrate(remote.finishVibrate);
  }
  if (typeof remote.finishNotify === 'boolean') {
    prefs.setFinishNotify(remote.finishNotify);
  }
  if (typeof remote.warnMinute === 'boolean') {
    prefs.setWarnMinute(remote.warnMinute);
  }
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
  retention.applyRetentionPrefs(remote);
  if (remote.customMin != null) prefs.setCustomMin(remote.customMin);
  if (Array.isArray(remote.customScenes)) prefs.setCustomScenes(remote.customScenes);
  if (parsed.overtimeStats && typeof parsed.overtimeStats === 'object') {
    p0.importOvertimeStats(parsed.overtimeStats);
  }
  if (Array.isArray(parsed.history)) {
    replaceHistory(
      parsed.history.map((row) => {
        const r = row && typeof row === 'object' ? row : {};
        return {
          id: r.id,
          at: r.at,
          minutes: r.minutes,
          sceneId: r.sceneId,
          elapsedMs: r.elapsedMs,
        };
      }),
    );
  }
  return true;
}

module.exports = {
  BACKUP_KIND,
  BACKUP_VERSION,
  MAX_BACKUP_BYTES,
  MAX_HISTORY_ROWS,
  buildBackup,
  backupToJson,
  defaultFileName,
  parseBackup,
  applyBackup,
};
