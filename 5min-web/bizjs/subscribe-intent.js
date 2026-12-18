'use strict';

/**
 * Mini Program subscribe-message intent queue (persisted for cron/dispatch).
 */

const cloud = require('./cloud-storage');

const MAX_BATCH = 10;
const MAX_TMPL = 128;
const MAX_ID = 80;
const KIND_RE = /^(daily|milestone|timer_end)$/;

function clampStr(value, max) {
  return String(value == null ? '' : value).trim().slice(0, max);
}

function sanitizeFieldData(raw) {
  if (!raw || typeof raw !== 'object' || Array.isArray(raw)) return null;
  const out = {};
  const keys = Object.keys(raw);
  if (keys.length === 0 || keys.length > 12) return null;
  for (let i = 0; i < keys.length; i += 1) {
    const k = clampStr(keys[i], 32);
    if (!/^[a-zA-Z][a-zA-Z0-9_]{0,31}$/.test(k)) continue;
    const cell = raw[keys[i]];
    if (!cell || typeof cell !== 'object') continue;
    const value = clampStr(cell.value, 40);
    if (!value) continue;
    out[k] = { value };
  }
  return Object.keys(out).length ? out : null;
}

function sanitizeSubscribeIntent(raw) {
  if (!raw || typeof raw !== 'object') return null;
  const id = clampStr(raw.id, MAX_ID);
  const kind = clampStr(raw.kind, 16);
  const tmplId = clampStr(raw.tmplId, MAX_TMPL);
  const data = sanitizeFieldData(raw.data);
  // Prefer explicit at; fall back to clientAtMs (MP queue field for timer_end).
  const at = Math.max(
    0,
    Math.floor(Number(raw.at || raw.clientAtMs) || Date.now()),
  );
  if (!id || !KIND_RE.test(kind) || !tmplId || !data) return null;
  return { id, kind, tmplId, data, at };
}

function sanitizeSubscribeIntents(list) {
  if (!Array.isArray(list)) return [];
  const out = [];
  const seen = Object.create(null);
  const limit = Math.min(list.length, MAX_BATCH);
  for (let i = 0; i < limit; i += 1) {
    const item = sanitizeSubscribeIntent(list[i]);
    if (!item || seen[item.id]) continue;
    seen[item.id] = true;
    out.push(item);
  }
  return out;
}

/**
 * @param {string} deviceId
 * @param {object[]} intents sanitized
 * @returns {Promise<{ queued: number }>}
 */
async function enqueueIntents(deviceId, intents) {
  const db = cloud.pool();
  let queued = 0;
  for (let i = 0; i < intents.length; i += 1) {
    const it = intents[i];
    const res = await db.query(
      `INSERT INTO fivemin_subscribe_intents
        (id, device_id, kind, tmpl_id, payload, client_at_ms, status)
       VALUES ($1, $2, $3, $4, $5::jsonb, $6, 'pending')
       ON CONFLICT (id) DO NOTHING`,
      [it.id, deviceId, it.kind, it.tmplId, JSON.stringify(it.data), it.at]
    );
    if (res.rowCount > 0) queued += 1;
  }
  return { queued };
}

/**
 * @param {number} [limit]
 * @returns {Promise<object[]>}
 */
async function listPendingIntents(limit) {
  const db = cloud.pool();
  const lim = Math.max(1, Math.min(100, Math.floor(Number(limit) || 20)));
  // Only intents with a bound openid — avoids head-of-line blocking forever.
  const res = await db.query(
    `SELECT i.id, i.device_id, i.kind, i.tmpl_id, i.payload, i.client_at_ms, l.openid
     FROM fivemin_subscribe_intents i
     INNER JOIN fivemin_mp_links l ON l.device_id = i.device_id
     WHERE i.status = 'pending'
       AND l.openid IS NOT NULL
       AND l.openid <> ''
     ORDER BY i.created_at ASC
     LIMIT $1`,
    [lim]
  );
  return res.rows.map((row) => ({
    id: row.id,
    deviceId: row.device_id,
    kind: row.kind,
    tmplId: row.tmpl_id,
    data: row.payload,
    at: Number(row.client_at_ms) || 0,
    openid: row.openid || '',
  }));
}

async function markIntentStatus(id, status) {
  const db = cloud.pool();
  const st = status === 'sent' || status === 'failed' || status === 'expired' ? status : 'failed';
  await db.query(
    `UPDATE fivemin_subscribe_intents
     SET status = $2, sent_at = CASE WHEN $2 = 'sent' THEN NOW() ELSE sent_at END
     WHERE id = $1`,
    [id, st]
  );
}

/**
 * Bind WeChat Mini Program openid to a registered device.
 * @param {string} deviceId
 * @param {string} openid
 */
async function upsertMpLink(deviceId, openid) {
  const oid = clampStr(openid, 64);
  if (!deviceId || !oid) {
    return { ok: false, status: 400, message: '无效的 openid' };
  }
  const db = cloud.pool();
  // Same WeChat openid may reinstall with a new deviceId — move the link.
  await db.query(
    `DELETE FROM fivemin_mp_links WHERE openid = $1 AND device_id <> $2`,
    [oid, deviceId]
  );
  await db.query(
    `INSERT INTO fivemin_mp_links (device_id, openid, linked_at, updated_at)
     VALUES ($1, $2, NOW(), NOW())
     ON CONFLICT (device_id) DO UPDATE SET
       openid = EXCLUDED.openid,
       updated_at = NOW()`,
    [deviceId, oid]
  );
  return { ok: true, data: { linked: true } };
}

module.exports = {
  MAX_BATCH,
  sanitizeSubscribeIntent,
  sanitizeSubscribeIntents,
  enqueueIntents,
  listPendingIntents,
  markIntentStatus,
  upsertMpLink,
};
