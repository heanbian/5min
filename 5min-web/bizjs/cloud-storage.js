'use strict';

/**
 * 端侧云存储：按设备凭证绑定偏好与近 14 日会话。
 * 鉴权：X-Device-Id + X-Device-Secret（服务端仅存 secret 哈希）。
 * 数据部署于中国境内。
 */

const crypto = require('crypto');

const HISTORY_DAYS = 14;
const MAX_SESSIONS = 500;
const MAX_CUSTOM_SCENES = 30;
const DEVICE_ID_RE = /^[0-9a-f]{8}-[0-9a-f]{4}-[1-5][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i;
const SECRET_RE = /^[0-9a-f]{32,128}$/i;

function pool() {
  return require('./db');
}

/** null = unknown / not yet probed; true after success; false during backoff window */
let cloudReady = null;
let cloudSkipUntil = 0;
let cloudFailStreak = 0;

function isCloudReady() {
  return cloudReady === true;
}

/**
 * True only while inside a connectivity backoff window.
 * After TTL expires, resets to unknown so the next request can probe again.
 */
function isCloudUnavailable() {
  if (cloudReady !== false) return false;
  if (Date.now() >= cloudSkipUntil) {
    cloudReady = null;
    return false;
  }
  return true;
}

function isDbConnectivityError(err) {
  const code = String((err && err.code) || '');
  const msg = String((err && err.message) || err || '');
  return (
    code === 'ECONNREFUSED' ||
    code === 'ETIMEDOUT' ||
    code === 'ECONNRESET' ||
    code === 'ENOTFOUND' ||
    code === 'EAI_AGAIN' ||
    code === 'EPERM' ||
    code === '57P01' ||
    code === '57P03' ||
    /connect |EPERM|timeout|Connection terminated|not yet available/i.test(msg)
  );
}

function markCloudAvailable() {
  cloudReady = true;
  cloudFailStreak = 0;
  cloudSkipUntil = 0;
}

function markCloudUnavailable(err) {
  if (err == null || isDbConnectivityError(err)) {
    cloudReady = false;
    cloudFailStreak += 1;
    const backoffMs = Math.min(60_000, 2_000 * Math.pow(2, Math.min(cloudFailStreak, 5)));
    cloudSkipUntil = Date.now() + backoffMs;
  }
}

function mapDbError(err, fallbackMessage) {
  if (isDbConnectivityError(err)) {
    markCloudUnavailable(err);
    return { ok: false, status: 503, message: '云存储暂时不可用' };
  }
  return { ok: false, status: 500, message: fallbackMessage || '服务异常' };
}

const DEV_PEPPER = '5min-dev-pepper-change-me';

function pepper() {
  const raw = String(process.env.STORAGE_PEPPER || '').trim();
  const isProd = String(process.env.NODE_ENV || '').toLowerCase() === 'production';
  if (isProd) {
    if (!raw || raw === DEV_PEPPER || raw.length < 16) {
      throw new Error('STORAGE_PEPPER must be set to a strong secret in production');
    }
    return raw;
  }
  return raw || DEV_PEPPER;
}

function hashSecret(secret) {
  return crypto.createHash('sha256').update(String(secret) + '|' + pepper(), 'utf8').digest('hex');
}

/** Constant-time compare for equal-length hex digests. */
function hashesEqual(a, b) {
  const left = Buffer.from(String(a || ''), 'utf8');
  const right = Buffer.from(String(b || ''), 'utf8');
  if (left.length !== right.length || left.length === 0) return false;
  return crypto.timingSafeEqual(left, right);
}

function clampStr(value, max) {
  return String(value == null ? '' : value).trim().slice(0, max);
}

function cutoffMs() {
  return Date.now() - HISTORY_DAYS * 24 * 60 * 60 * 1000;
}

async function ensureCloudStorageTables() {
  const db = pool();
  try {
    await db.query(`
    CREATE TABLE IF NOT EXISTS fivemin_devices (
      device_id          TEXT PRIMARY KEY,
      device_secret_hash TEXT NOT NULL,
      created_at         TIMESTAMPTZ NOT NULL DEFAULT NOW(),
      updated_at         TIMESTAMPTZ NOT NULL DEFAULT NOW()
    )
  `);
    await db.query(`
    CREATE TABLE IF NOT EXISTS fivemin_cloud_prefs (
      device_id  TEXT PRIMARY KEY REFERENCES fivemin_devices(device_id) ON DELETE CASCADE,
      payload    JSONB NOT NULL DEFAULT '{}'::jsonb,
      updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
    )
  `);
    await db.query(`
    CREATE TABLE IF NOT EXISTS fivemin_cloud_sessions (
      device_id  TEXT NOT NULL REFERENCES fivemin_devices(device_id) ON DELETE CASCADE,
      client_id  TEXT NOT NULL,
      at_ms      BIGINT NOT NULL,
      minutes    INTEGER NOT NULL,
      scene_id   TEXT NOT NULL DEFAULT '',
      elapsed_ms BIGINT NOT NULL DEFAULT 0,
      deleted    BOOLEAN NOT NULL DEFAULT FALSE,
      updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
      PRIMARY KEY (device_id, client_id)
    )
  `);
    await db.query(`
    CREATE INDEX IF NOT EXISTS idx_fivemin_cloud_sessions_device_at
      ON fivemin_cloud_sessions (device_id, at_ms DESC)
  `);
    await db.query(`
    CREATE TABLE IF NOT EXISTS fivemin_subscribe_intents (
      id           TEXT PRIMARY KEY,
      device_id    TEXT NOT NULL REFERENCES fivemin_devices(device_id) ON DELETE CASCADE,
      kind         TEXT NOT NULL,
      tmpl_id      TEXT NOT NULL,
      payload      JSONB NOT NULL DEFAULT '{}'::jsonb,
      client_at_ms BIGINT NOT NULL DEFAULT 0,
      status       TEXT NOT NULL DEFAULT 'pending',
      created_at   TIMESTAMPTZ NOT NULL DEFAULT NOW(),
      sent_at      TIMESTAMPTZ
    )
  `);
    await db.query(`
    CREATE INDEX IF NOT EXISTS idx_fivemin_subscribe_intents_pending
      ON fivemin_subscribe_intents (status, created_at)
      WHERE status = 'pending'
  `);
    await db.query(`
    CREATE TABLE IF NOT EXISTS fivemin_mp_links (
      device_id    TEXT PRIMARY KEY REFERENCES fivemin_devices(device_id) ON DELETE CASCADE,
      openid       TEXT NOT NULL,
      linked_at    TIMESTAMPTZ NOT NULL DEFAULT NOW(),
      updated_at   TIMESTAMPTZ NOT NULL DEFAULT NOW()
    )
  `);
    await db.query(`
    CREATE UNIQUE INDEX IF NOT EXISTS idx_fivemin_mp_links_openid
      ON fivemin_mp_links (openid)
  `);
    markCloudAvailable();
  } catch (err) {
    markCloudUnavailable(err);
    throw err;
  }
}

function readAuth(req) {
  // Auth material only via headers — never from JSON body (logs/APM/proxies).
  const deviceId = clampStr(req.get('x-device-id'), 64);
  const deviceSecret = clampStr(req.get('x-device-secret'), 128);
  return { deviceId, deviceSecret };
}

function validateCredentials(deviceId, deviceSecret) {
  if (!DEVICE_ID_RE.test(deviceId)) return '无效的 deviceId';
  if (!SECRET_RE.test(deviceSecret)) return '无效的 deviceSecret';
  return null;
}

async function registerDevice(deviceId, deviceSecret) {
  const err = validateCredentials(deviceId, deviceSecret);
  if (err) return { ok: false, status: 400, message: err };
  if (isCloudUnavailable()) return { ok: false, status: 503, message: '云存储暂时不可用' };
  const hash = hashSecret(deviceSecret);
  const db = pool();
  try {
    const existing = await db.query(
      'SELECT device_secret_hash FROM fivemin_devices WHERE device_id = $1',
      [deviceId]
    );
    if (existing.rowCount > 0) {
      if (!hashesEqual(existing.rows[0].device_secret_hash, hash)) {
        return { ok: false, status: 403, message: '设备凭证不匹配' };
      }
      await db.query('UPDATE fivemin_devices SET updated_at = NOW() WHERE device_id = $1', [deviceId]);
      markCloudAvailable();
      return { ok: true, data: { deviceId, created: false } };
    }
    await db.query(
      `INSERT INTO fivemin_devices (device_id, device_secret_hash) VALUES ($1, $2)`,
      [deviceId, hash]
    );
    await db.query(
      `INSERT INTO fivemin_cloud_prefs (device_id, payload) VALUES ($1, '{}'::jsonb)
     ON CONFLICT (device_id) DO NOTHING`,
      [deviceId]
    );
    markCloudAvailable();
    return { ok: true, data: { deviceId, created: true } };
  } catch (e) {
    return mapDbError(e, '注册失败');
  }
}

async function authenticate(req) {
  const { deviceId, deviceSecret } = readAuth(req);
  const err = validateCredentials(deviceId, deviceSecret);
  if (err) return { ok: false, status: 401, message: err };
  if (isCloudUnavailable()) {
    return { ok: false, status: 503, message: '云存储暂时不可用' };
  }
  const db = pool();
  try {
    const res = await db.query(
      'SELECT device_secret_hash FROM fivemin_devices WHERE device_id = $1',
      [deviceId]
    );
    if (res.rowCount === 0) return { ok: false, status: 401, message: '设备未注册' };
    if (!hashesEqual(res.rows[0].device_secret_hash, hashSecret(deviceSecret))) {
      return { ok: false, status: 403, message: '设备凭证不匹配' };
    }
    markCloudAvailable();
    return { ok: true, deviceId };
  } catch (e) {
    return mapDbError(e, '鉴权失败');
  }
}

function sanitizePrefs(raw) {
  if (!raw || typeof raw !== 'object') return {};
  const ambient = clampStr(raw.ambient, 16);
  const storageMode = clampStr(raw.storageMode, 16);
  const locale = clampStr(raw.locale, 16);
  const standRitual = clampStr(raw.standRitual, 16);
  const alertProfile = clampStr(raw.alertProfile, 16);
  const nudgeDays = clampStr(raw.nudgeDays, 16);
  const quietStart = Math.max(0, Math.min(23, Math.floor(Number(raw.focusQuietStart) || 22)));
  let quietEnd = Math.max(0, Math.min(23, Math.floor(Number(raw.focusQuietEnd) || 7)));
  if (quietEnd === quietStart) {
    quietEnd = (quietStart + 1) % 24;
  }
  const out = {
    locale: locale || '',
    ambient: ['off', 'rain', 'waves', 'clock'].includes(ambient) ? ambient : 'off',
    storageMode: storageMode === 'cloud' ? 'cloud' : 'local',
    finishTone: raw.finishTone !== false,
    finishVibrate: raw.finishVibrate !== false,
    finishNotify: raw.finishNotify !== false,
    standRitual: standRitual === 'off' ? 'off' : 'basic',
    alertProfile:
      alertProfile === 'quiet' || alertProfile === 'silent' ? alertProfile : 'normal',
    overtimeInsight: raw.overtimeInsight !== false,
    // Default on when omitted so older MP clients do not wipe web/extension prefs.
    warnMinute: raw.warnMinute !== false,
    nudgeEnabled: raw.nudgeEnabled === true,
    nudgeHour: Math.max(0, Math.min(23, Math.floor(Number(raw.nudgeHour) || 9))),
    nudgeDays:
      nudgeDays === 'weekdays' || nudgeDays === 'weekends' ? nudgeDays : 'everyday',
    focusQuietEnabled: raw.focusQuietEnabled === true,
    focusQuietStart: quietStart,
    focusQuietEnd: quietEnd,
    customMin: Math.max(1, Math.min(90, Math.floor(Number(raw.customMin) || 5))),
    customScenes: []
  };
  const scenes = Array.isArray(raw.customScenes) ? raw.customScenes : [];
  for (let i = 0; i < scenes.length && out.customScenes.length < MAX_CUSTOM_SCENES; i += 1) {
    const s = scenes[i];
    if (!s || typeof s !== 'object') continue;
    const id = clampStr(s.id, 64);
    const name = clampStr(s.name, 24);
    const min = Math.max(1, Math.min(90, Math.floor(Number(s.min) || 5)));
    if (!id || !name) continue;
    out.customScenes.push({ id, name, min });
  }
  return out;
}

function sanitizeSession(raw) {
  if (!raw || typeof raw !== 'object') return null;
  const clientId = clampStr(raw.clientId || raw.id, 80);
  const at = Math.floor(Number(raw.at) || 0);
  const minutes = Math.floor(Number(raw.minutes) || 0);
  const elapsedMs = Math.max(0, Math.floor(Number(raw.elapsedMs) || 0));
  const sceneId = clampStr(raw.sceneId, 64);
  const deleted = raw.deleted === true;
  if (!clientId || at <= 0) return null;
  if (!deleted && minutes <= 0) return null;
  return { clientId, at, minutes: Math.max(1, minutes), elapsedMs, sceneId, deleted };
}

async function pruneOldSessions(deviceId) {
  const db = pool();
  const cut = cutoffMs();
  // Drop expired live rows and soft-deleted tombstones past the retention window.
  await db.query(
    `DELETE FROM fivemin_cloud_sessions
     WHERE device_id = $1
       AND (
         (deleted = FALSE AND at_ms < $2)
         OR (deleted = TRUE AND updated_at < to_timestamp($2 / 1000.0))
       )`,
    [deviceId, cut]
  );
}

async function getSnapshot(deviceId) {
  const db = pool();
  const cut = cutoffMs();
  const prefsRes = await db.query(
    'SELECT payload FROM fivemin_cloud_prefs WHERE device_id = $1',
    [deviceId]
  );
  const prefs = sanitizePrefs(prefsRes.rowCount ? prefsRes.rows[0].payload : {});
  const sessRes = await db.query(
    `SELECT client_id, at_ms, minutes, scene_id, elapsed_ms
     FROM fivemin_cloud_sessions
     WHERE device_id = $1 AND deleted = FALSE AND at_ms >= $2
     ORDER BY at_ms DESC
     LIMIT $3`,
    [deviceId, cut, MAX_SESSIONS]
  );
  const sessions = sessRes.rows.map((row) => ({
    clientId: row.client_id,
    at: Number(row.at_ms),
    minutes: Number(row.minutes),
    sceneId: row.scene_id || '',
    elapsedMs: Number(row.elapsed_ms) || 0
  }));
  return { prefs, sessions, historyDays: HISTORY_DAYS };
}

async function putPrefs(deviceId, rawPrefs) {
  const prefs = sanitizePrefs(rawPrefs);
  const db = pool();
  await db.query(
    `INSERT INTO fivemin_cloud_prefs (device_id, payload, updated_at)
     VALUES ($1, $2::jsonb, NOW())
     ON CONFLICT (device_id) DO UPDATE
       SET payload = EXCLUDED.payload, updated_at = NOW()`,
    [deviceId, JSON.stringify(prefs)]
  );
  return prefs;
}

async function upsertSessions(deviceId, list) {
  const db = pool();
  const cut = cutoffMs();
  const rows = (Array.isArray(list) ? list : [])
    .map(sanitizeSession)
    .filter(Boolean)
    .filter((row) => row.deleted || row.at >= cut)
    .slice(0, MAX_SESSIONS);
  if (rows.length === 0) {
    await pruneOldSessions(deviceId);
    return { written: 0 };
  }
  const clientIds = rows.map((r) => r.clientId);
  const ats = rows.map((r) => r.at);
  const minutes = rows.map((r) => r.minutes);
  const sceneIds = rows.map((r) => r.sceneId);
  const elapsed = rows.map((r) => r.elapsedMs);
  const deleted = rows.map((r) => r.deleted);
  await db.query(
    `INSERT INTO fivemin_cloud_sessions
      (device_id, client_id, at_ms, minutes, scene_id, elapsed_ms, deleted, updated_at)
     SELECT
       $1::text,
       t.client_id,
       t.at_ms,
       t.minutes,
       t.scene_id,
       t.elapsed_ms,
       t.deleted,
       NOW()
     FROM UNNEST(
       $2::text[],
       $3::bigint[],
       $4::integer[],
       $5::text[],
       $6::bigint[],
       $7::boolean[]
     ) AS t(client_id, at_ms, minutes, scene_id, elapsed_ms, deleted)
     ON CONFLICT (device_id, client_id) DO UPDATE SET
       at_ms = EXCLUDED.at_ms,
       minutes = EXCLUDED.minutes,
       scene_id = EXCLUDED.scene_id,
       elapsed_ms = EXCLUDED.elapsed_ms,
       deleted = EXCLUDED.deleted,
       updated_at = NOW()`,
    [deviceId, clientIds, ats, minutes, sceneIds, elapsed, deleted]
  );
  await pruneOldSessions(deviceId);
  return { written: rows.length };
}

async function deleteSession(deviceId, clientId) {
  const id = clampStr(clientId, 80);
  if (!id) return { ok: false, status: 400, message: '无效的会话 id' };
  const db = pool();
  await db.query(
    `INSERT INTO fivemin_cloud_sessions
      (device_id, client_id, at_ms, minutes, scene_id, elapsed_ms, deleted, updated_at)
     VALUES ($1,$2,$3,1,'',0,TRUE,NOW())
     ON CONFLICT (device_id, client_id) DO UPDATE SET
       deleted = TRUE, updated_at = NOW()`,
    [deviceId, id, Date.now()]
  );
  return { ok: true };
}

async function clearSessions(deviceId) {
  const db = pool();
  await db.query(
    `UPDATE fivemin_cloud_sessions SET deleted = TRUE, updated_at = NOW()
     WHERE device_id = $1 AND deleted = FALSE`,
    [deviceId]
  );
  return { ok: true };
}

module.exports = {
  HISTORY_DAYS,
  ensureCloudStorageTables,
  isCloudReady,
  isCloudUnavailable,
  isDbConnectivityError,
  markCloudUnavailable,
  markCloudAvailable,
  validateCredentials,
  registerDevice,
  authenticate,
  getSnapshot,
  putPrefs,
  upsertSessions,
  deleteSession,
  clearSessions,
  sanitizePrefs,
  sanitizeSession,
  readAuth,
  pool,
};
