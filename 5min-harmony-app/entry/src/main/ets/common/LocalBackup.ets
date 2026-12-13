/**
 * Copyright 2026 MA HONG
 * Licensed under the Apache License, Version 2.0
 *
 * On-device JSON backup of prefs, custom scenes, and history.
 * Mirrors web localBackup.js — never includes cloud device secrets.
 */

import { PrefsStore, CustomScene } from './PrefsStore';
import { HistoryStore, SyncSession } from './HistoryStore';
import {
  NUDGE_DAYS_EVERYDAY,
  NUDGE_DAYS_WEEKDAYS,
  NUDGE_DAYS_WEEKENDS
} from './RetentionFeatures';

export const BACKUP_KIND: string = '5min.chat.backup';
export const BACKUP_VERSION: number = 1;
export const MAX_BACKUP_BYTES: number = 1000000;
export const MAX_HISTORY_ROWS: number = 500;

function isoNow(): string {
  return new Date().toISOString();
}

export function defaultBackupFileName(nowMs: number = Date.now()): string {
  const d = new Date(nowMs);
  const y = d.getUTCFullYear();
  const m = (d.getUTCMonth() + 1).toString().padStart(2, '0');
  const day = d.getUTCDate().toString().padStart(2, '0');
  return `5min-backup-${y}-${m}-${day}.json`;
}

export async function buildBackup(prefs: PrefsStore, history: HistoryStore): Promise<Record<string, Object>> {
  const scenes = await prefs.getCustomScenes();
  const scenesArr: Object[] = [];
  for (let i = 0; i < scenes.length; i++) {
    const s = scenes[i];
    const row: Record<string, Object> = {};
    row['id'] = s.id;
    row['name'] = s.name;
    row['min'] = s.min;
    scenesArr.push(row);
  }
  const prefPayload: Record<string, Object> = {};
  prefPayload['locale'] = await prefs.getLocale();
  const ambient = await prefs.getAmbient();
  prefPayload['ambient'] = ambient.length > 0 ? ambient : 'off';
  prefPayload['storageMode'] = await prefs.getStorageMode();
  prefPayload['finishTone'] = await prefs.getFinishTone();
  prefPayload['finishVibrate'] = await prefs.getFinishVibrate();
  prefPayload['finishNotify'] = await prefs.getFinishNotify();
  prefPayload['standRitual'] = await prefs.getStandRitual();
  prefPayload['alertProfile'] = await prefs.getAlertProfile();
  prefPayload['overtimeInsight'] = await prefs.getShowOvertimeInsight();
  prefPayload['nudgeEnabled'] = await prefs.getNudgeEnabled();
  prefPayload['nudgeHour'] = await prefs.getNudgeHour();
  prefPayload['nudgeDays'] = await prefs.getNudgeDays();
  prefPayload['customMin'] = await prefs.getCustomMin(5);
  prefPayload['customScenes'] = scenesArr;

  const syncRows = await history.exportForSync();
  const historyArr: Object[] = [];
  for (let i = 0; i < syncRows.length; i++) {
    const r = syncRows[i];
    const row: Record<string, Object> = {};
    row['id'] = r.clientId;
    row['at'] = r.at;
    row['minutes'] = r.minutes;
    row['sceneId'] = r.sceneId;
    row['elapsedMs'] = r.elapsedMs;
    historyArr.push(row);
  }

  const stats = await prefs.readOvertimeStats();
  const ot: Record<string, Object> = {};
  ot['weekKey'] = stats.weekKey;
  ot['count'] = stats.count;
  ot['ms'] = stats.ms;

  const out: Record<string, Object> = {};
  out['kind'] = BACKUP_KIND;
  out['v'] = BACKUP_VERSION;
  out['exportedAt'] = isoNow();
  out['prefs'] = prefPayload;
  out['overtimeStats'] = ot;
  out['history'] = historyArr;
  return out;
}

export async function backupToJson(prefs: PrefsStore, history: HistoryStore): Promise<string> {
  const snap = await buildBackup(prefs, history);
  return `${JSON.stringify(snap)}\n`;
}

export function parseBackup(raw: Object | string | null | undefined): Record<string, Object> | null {
  let data: Object | null = null;
  if (typeof raw === 'string') {
    let text = raw as string;
    if (text.length > 0 && text.charCodeAt(0) === 0xFEFF) {
      text = text.substring(1);
    }
    text = text.trim();
    if (!text || text.length > MAX_BACKUP_BYTES) {
      return null;
    }
    try {
      data = JSON.parse(text) as Object;
    } catch (_) {
      return null;
    }
  } else if (raw && typeof raw === 'object') {
    data = raw;
  }
  if (!data || typeof data !== 'object') {
    return null;
  }
  const obj = data as Record<string, Object>;
  if (String(obj['kind'] ?? '') !== BACKUP_KIND) {
    return null;
  }
  const v = Number(obj['v'] ?? 0);
  if (isNaN(v) || v < 1 || v > BACKUP_VERSION) {
    return null;
  }
  if (obj['deviceSecret'] || obj['deviceId'] || obj['recoveryCode']) {
    return null;
  }
  const prefsObj = obj['prefs'];
  if (prefsObj && typeof prefsObj === 'object') {
    const p = prefsObj as Record<string, Object>;
    if (p['deviceSecret'] || p['deviceId']) {
      return null;
    }
  }
  const historyRaw = obj['history'];
  if (Array.isArray(historyRaw) && (historyRaw as Object[]).length > MAX_HISTORY_ROWS) {
    const rows = (historyRaw as Object[]).slice();
    rows.sort((a: Object, b: Object): number => {
      const aa = a && typeof a === 'object' ? Number((a as Record<string, Object>)['at'] ?? 0) : 0;
      const bb = b && typeof b === 'object' ? Number((b as Record<string, Object>)['at'] ?? 0) : 0;
      return bb - aa;
    });
    obj['history'] = rows.slice(0, MAX_HISTORY_ROWS);
  }
  return obj;
}

/** Applies backup. Does not change storageMode or cloud credentials. */
export async function applyBackup(
  snapshot: Object | string | null | undefined,
  prefs: PrefsStore,
  history: HistoryStore
): Promise<boolean> {
  const parsed = parseBackup(snapshot);
  if (!parsed) {
    return false;
  }
  const remoteRaw = parsed['prefs'];
  const remote: Record<string, Object> =
    remoteRaw && typeof remoteRaw === 'object' ? remoteRaw as Record<string, Object> : {};

  const locale = String(remote['locale'] ?? '');
  if (locale.length > 0) {
    await prefs.setLocale(locale);
  }
  const ambient = String(remote['ambient'] ?? '');
  if (ambient.length > 0) {
    await prefs.setAmbient(ambient);
  }
  if (remote['finishTone'] !== undefined && remote['finishTone'] !== null) {
    await prefs.setFinishTone(Boolean(remote['finishTone']));
  }
  if (remote['finishVibrate'] !== undefined && remote['finishVibrate'] !== null) {
    await prefs.setFinishVibrate(Boolean(remote['finishVibrate']));
  }
  if (remote['finishNotify'] !== undefined && remote['finishNotify'] !== null) {
    await prefs.setFinishNotify(Boolean(remote['finishNotify']));
  }
  const ritual = String(remote['standRitual'] ?? '');
  if (ritual === 'off' || ritual === 'basic') {
    await prefs.setStandRitual(ritual);
  }
  const profile = String(remote['alertProfile'] ?? '');
  if (profile === 'normal' || profile === 'quiet' || profile === 'silent') {
    await prefs.setAlertProfile(profile);
  }
  if (remote['overtimeInsight'] !== undefined && remote['overtimeInsight'] !== null) {
    await prefs.setShowOvertimeInsight(Boolean(remote['overtimeInsight']));
  }
  if (remote['nudgeEnabled'] !== undefined && remote['nudgeEnabled'] !== null) {
    await prefs.setNudgeEnabled(Boolean(remote['nudgeEnabled']));
  }
  if (remote['nudgeHour'] !== undefined && remote['nudgeHour'] !== null) {
    await prefs.setNudgeHour(Number(remote['nudgeHour']));
  }
  const nudgeDays = String(remote['nudgeDays'] ?? '');
  if (nudgeDays === NUDGE_DAYS_EVERYDAY ||
    nudgeDays === NUDGE_DAYS_WEEKDAYS ||
    nudgeDays === NUDGE_DAYS_WEEKENDS) {
    await prefs.setNudgeDays(nudgeDays);
  }
  if (remote['customMin'] !== undefined && remote['customMin'] !== null) {
    await prefs.setCustomMin(Number(remote['customMin']));
  }
  const scenesRaw = remote['customScenes'];
  if (Array.isArray(scenesRaw)) {
    const list = scenesRaw as Record<string, Object>[];
    const scenes: CustomScene[] = [];
    for (let i = 0; i < list.length && scenes.length < CustomScene.MAX_COUNT; i++) {
      const item = list[i];
      if (!item) {
        continue;
      }
      const name = CustomScene.normalizedName(String(item['name'] ?? ''));
      if (!name) {
        continue;
      }
      const idRaw = String(item['id'] ?? '');
      scenes.push(new CustomScene(
        idRaw.length > 0 ? idRaw : CustomScene.makeId(),
        name,
        CustomScene.clampMinutes(Number(item['min'] ?? 5))
      ));
    }
    await prefs.setCustomScenes(scenes);
  }

  const otRaw = parsed['overtimeStats'];
  if (otRaw && typeof otRaw === 'object') {
    await prefs.importOvertimeStats(otRaw as Record<string, Object>);
  }

  const histRaw = parsed['history'];
  if (Array.isArray(histRaw)) {
    const list = histRaw as Record<string, Object>[];
    const rows: SyncSession[] = [];
    const limit = Math.min(list.length, MAX_HISTORY_ROWS);
    for (let i = 0; i < limit; i++) {
      const o = list[i];
      if (!o) {
        continue;
      }
      let clientId = String(o['clientId'] ?? '');
      if (!clientId) {
        clientId = String(o['id'] ?? '');
      }
      if (clientId.length > 64) {
        clientId = clientId.substring(0, 64);
      }
      const at = Math.floor(Number(o['at'] ?? 0));
      const minutes = Math.floor(Number(o['minutes'] ?? 0));
      if (!clientId || at <= 0 || minutes <= 0 || isNaN(at) || isNaN(minutes)) {
        continue;
      }
      let elapsed = Math.floor(Number(o['elapsedMs'] ?? 0));
      if (isNaN(elapsed) || elapsed < 0) {
        elapsed = 0;
      }
      rows.push(new SyncSession(clientId, at, minutes, String(o['sceneId'] ?? ''), elapsed));
    }
    await history.replaceAll(rows);
  }
  return true;
}
