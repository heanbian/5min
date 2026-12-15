'use strict';

const express = require('express');
const cloud = require('../bizjs/cloud-storage');
const subscribeIntent = require('../bizjs/subscribe-intent');
const wechatMp = require('../bizjs/wechat-mp');

function sendOk(res, data) {
  res.setHeader('Cache-Control', 'no-store');
  res.json({ success: true, data });
}

function sendErr(res, status, message) {
  res.setHeader('Cache-Control', 'no-store');
  res.status(status).json({ success: false, message: String(message || '错误') });
}

/** 进程内限流（单实例）。每 IP 每分钟：写 60、读 60、注册 10。 */
const writeHits = new Map();
const registerHits = new Map();
const readHits = new Map();
const WRITE_LIMIT = 60;
const READ_LIMIT = 60;
const REGISTER_LIMIT = 10;
const WRITE_WINDOW_MS = 60 * 1000;

function clientIp(req) {
  return String((req && req.ip) || req.socket?.remoteAddress || '')
    .replace(/^::ffff:/i, '')
    .slice(0, 64);
}

function allowLimited(map, ip, limit) {
  const now = Date.now();
  const row = map.get(ip);
  if (!row || now - row.start >= WRITE_WINDOW_MS) {
    map.set(ip, { start: now, count: 1 });
    if (map.size > 5000) {
      for (const [k, v] of map) {
        if (now - v.start >= WRITE_WINDOW_MS) map.delete(k);
      }
    }
    return true;
  }
  if (row.count >= limit) return false;
  row.count += 1;
  return true;
}

function allowWrite(req) {
  return allowLimited(writeHits, clientIp(req) || 'unknown', WRITE_LIMIT);
}

function allowRegister(req) {
  return allowLimited(registerHits, clientIp(req) || 'unknown', REGISTER_LIMIT);
}

function allowRead(req) {
  return allowLimited(readHits, clientIp(req) || 'unknown', READ_LIMIT);
}

function rejectBodyAuth(req, res, next) {
  // Auth material only via headers — never accept in JSON body (logs/APM/proxies).
  const body = req.body;
  if (body && typeof body === 'object' &&
      (Object.prototype.hasOwnProperty.call(body, 'deviceSecret') ||
       Object.prototype.hasOwnProperty.call(body, 'deviceId'))) {
    return sendErr(res, 400, '请使用请求头传递凭证');
  }
  return next();
}

function sendStorageErr(res, err, fallbackMessage) {
  if (cloud.isDbConnectivityError(err)) {
    cloud.markCloudUnavailable(err);
    console.error('storage unavailable', err && err.message ? err.message : err);
    return sendErr(res, 503, '云存储暂时不可用');
  }
  console.error('storage error', err && err.message ? err.message : err);
  return sendErr(res, 500, fallbackMessage);
}

function requireCloud(res) {
  if (cloud.isCloudUnavailable()) {
    sendErr(res, 503, '云存储暂时不可用');
    return false;
  }
  return true;
}

function registerStorageRoutes(app) {
  const router = express.Router();
  router.use(express.json({ limit: '256kb' }));
  router.use(rejectBodyAuth);

  router.post('/register', async (req, res) => {
    try {
      if (!allowRegister(req) || !allowWrite(req)) return sendErr(res, 429, '请求过于频繁');
      const deviceId = String(req.get('X-Device-Id') || '');
      const deviceSecret = String(req.get('X-Device-Secret') || '');
      // Validate credential shape before cloud probe so bad headers → 400 even when DB is down.
      const result = await cloud.registerDevice(deviceId, deviceSecret);
      if (!result.ok) return sendErr(res, result.status, result.message);
      return sendOk(res, result.data);
    } catch (err) {
      return sendStorageErr(res, err, '注册失败');
    }
  });

  router.get('/snapshot', async (req, res) => {
    try {
      if (!allowRead(req)) return sendErr(res, 429, '请求过于频繁');
      if (!requireCloud(res)) return;
      const auth = await cloud.authenticate(req);
      if (!auth.ok) return sendErr(res, auth.status, auth.message);
      const data = await cloud.getSnapshot(auth.deviceId);
      return sendOk(res, data);
    } catch (err) {
      return sendStorageErr(res, err, '读取失败');
    }
  });

  router.put('/prefs', async (req, res) => {
    try {
      if (!allowWrite(req)) return sendErr(res, 429, '请求过于频繁');
      if (!requireCloud(res)) return;
      const auth = await cloud.authenticate(req);
      if (!auth.ok) return sendErr(res, auth.status, auth.message);
      const prefs = await cloud.putPrefs(auth.deviceId, req.body?.prefs || req.body || {});
      return sendOk(res, { prefs });
    } catch (err) {
      return sendStorageErr(res, err, '保存失败');
    }
  });

  router.put('/sessions', async (req, res) => {
    try {
      if (!allowWrite(req)) return sendErr(res, 429, '请求过于频繁');
      if (!requireCloud(res)) return;
      const auth = await cloud.authenticate(req);
      if (!auth.ok) return sendErr(res, auth.status, auth.message);
      const result = await cloud.upsertSessions(auth.deviceId, req.body?.sessions || []);
      return sendOk(res, result);
    } catch (err) {
      return sendStorageErr(res, err, '同步失败');
    }
  });

  router.put('/snapshot', async (req, res) => {
    try {
      if (!allowWrite(req)) return sendErr(res, 429, '请求过于频繁');
      if (!requireCloud(res)) return;
      const auth = await cloud.authenticate(req);
      if (!auth.ok) return sendErr(res, auth.status, auth.message);
      let prefs = null;
      if (req.body?.prefs != null) {
        prefs = await cloud.putPrefs(auth.deviceId, req.body.prefs);
      }
      let sessions = null;
      if (Array.isArray(req.body?.sessions)) {
        sessions = await cloud.upsertSessions(auth.deviceId, req.body.sessions);
      }
      const snap = await cloud.getSnapshot(auth.deviceId);
      return sendOk(res, { ...snap, written: { prefs: !!prefs, sessions } });
    } catch (err) {
      return sendStorageErr(res, err, '同步失败');
    }
  });

  router.delete('/sessions/:clientId', async (req, res) => {
    try {
      if (!allowWrite(req)) return sendErr(res, 429, '请求过于频繁');
      if (!requireCloud(res)) return;
      const auth = await cloud.authenticate(req);
      if (!auth.ok) return sendErr(res, auth.status, auth.message);
      const result = await cloud.deleteSession(auth.deviceId, req.params.clientId);
      if (!result.ok) return sendErr(res, result.status, result.message);
      return sendOk(res, { deleted: true });
    } catch (err) {
      return sendStorageErr(res, err, '删除失败');
    }
  });

  router.post('/sessions/clear', async (req, res) => {
    try {
      if (!allowWrite(req)) return sendErr(res, 429, '请求过于频繁');
      if (!requireCloud(res)) return;
      const auth = await cloud.authenticate(req);
      if (!auth.ok) return sendErr(res, auth.status, auth.message);
      await cloud.clearSessions(auth.deviceId);
      return sendOk(res, { cleared: true });
    } catch (err) {
      return sendStorageErr(res, err, '清空失败');
    }
  });

  /**
   * Queue subscribe-message intents from Mini Program for later WeChat send.
   * Requires registered device; persists when DB is available.
   */
  router.post('/subscribe-intent', async (req, res) => {
    try {
      if (!allowWrite(req)) return sendErr(res, 429, '请求过于频繁');
      if (!requireCloud(res)) return;
      const auth = await cloud.authenticate(req);
      if (!auth.ok) return sendErr(res, auth.status, auth.message);
      const items = subscribeIntent.sanitizeSubscribeIntents(
        req.body && req.body.intents,
      );
      if (!items.length) return sendErr(res, 400, '无有效意图');
      const result = await subscribeIntent.enqueueIntents(auth.deviceId, items);
      return sendOk(res, {
        queued: result.queued,
        accepted: true,
        received: items.length,
      });
    } catch (err) {
      return sendStorageErr(res, err, '队列失败');
    }
  });

  /**
   * Bind wx.login code → openid for this device (needed to send subscribe messages).
   */
  router.post('/mp-link', async (req, res) => {
    try {
      if (!allowWrite(req)) return sendErr(res, 429, '请求过于频繁');
      if (!requireCloud(res)) return;
      const auth = await cloud.authenticate(req);
      if (!auth.ok) return sendErr(res, auth.status, auth.message);
      const code = String((req.body && req.body.code) || '').trim();
      if (!code) return sendErr(res, 400, '缺少 code');
      const session = await wechatMp.code2Session(code);
      if (!session.ok) {
        return sendErr(res, session.status || 400, session.message || '绑定失败');
      }
      const linked = await subscribeIntent.upsertMpLink(auth.deviceId, session.openid);
      if (!linked.ok) return sendErr(res, linked.status, linked.message);
      return sendOk(res, { linked: true });
    } catch (err) {
      return sendStorageErr(res, err, '绑定失败');
    }
  });

  app.use('/api/v1/storage', router);
}

module.exports = registerStorageRoutes;
