'use strict';

/**
 * WeChat Mini Program helpers: code2session + subscribeMessage.send.
 * Requires WECHAT_MP_APPID / WECHAT_MP_SECRET in env for live calls.
 */

const https = require('https');

let cachedToken = { value: '', expiresAt: 0 };

function appId() {
  return String(process.env.WECHAT_MP_APPID || '').trim();
}

function appSecret() {
  return String(process.env.WECHAT_MP_SECRET || '').trim();
}

function isConfigured() {
  return !!(appId() && appSecret());
}

function httpsGetJson(url) {
  return new Promise((resolve, reject) => {
    https
      .get(url, (res) => {
        const chunks = [];
        res.on('data', (c) => chunks.push(c));
        res.on('end', () => {
          try {
            resolve(JSON.parse(Buffer.concat(chunks).toString('utf8') || '{}'));
          } catch (e) {
            reject(e);
          }
        });
      })
      .on('error', reject);
  });
}

function httpsPostJson(url, body) {
  return new Promise((resolve, reject) => {
    const u = new URL(url);
    const payload = JSON.stringify(body || {});
    const req = https.request(
      {
        hostname: u.hostname,
        path: u.pathname + u.search,
        method: 'POST',
        headers: {
          'Content-Type': 'application/json',
          'Content-Length': Buffer.byteLength(payload),
        },
      },
      (res) => {
        const chunks = [];
        res.on('data', (c) => chunks.push(c));
        res.on('end', () => {
          try {
            resolve(JSON.parse(Buffer.concat(chunks).toString('utf8') || '{}'));
          } catch (e) {
            reject(e);
          }
        });
      }
    );
    req.on('error', reject);
    req.write(payload);
    req.end();
  });
}

/**
 * Exchange wx.login code for openid.
 * @param {string} code
 * @returns {Promise<{ ok: boolean, openid?: string, status?: number, message?: string }>}
 */
async function code2Session(code) {
  const jsCode = String(code || '').trim();
  if (!jsCode || jsCode.length > 128) {
    return { ok: false, status: 400, message: '无效的登录码' };
  }
  if (!isConfigured()) {
    return { ok: false, status: 503, message: '未配置微信小程序凭证' };
  }
  const url =
    'https://api.weixin.qq.com/sns/jscode2session' +
    `?appid=${encodeURIComponent(appId())}` +
    `&secret=${encodeURIComponent(appSecret())}` +
    `&js_code=${encodeURIComponent(jsCode)}` +
    '&grant_type=authorization_code';
  const data = await httpsGetJson(url);
  if (data && data.openid) {
    return { ok: true, openid: String(data.openid) };
  }
  const msg = String((data && (data.errmsg || data.errcode)) || 'code2session 失败');
  return { ok: false, status: 400, message: msg };
}

async function getAccessToken() {
  if (!isConfigured()) {
    throw new Error('WECHAT_MP_APPID/SECRET not configured');
  }
  const now = Date.now();
  if (cachedToken.value && cachedToken.expiresAt > now + 60_000) {
    return cachedToken.value;
  }
  const url =
    'https://api.weixin.qq.com/cgi-bin/token' +
    `?grant_type=client_credential` +
    `&appid=${encodeURIComponent(appId())}` +
    `&secret=${encodeURIComponent(appSecret())}`;
  const data = await httpsGetJson(url);
  if (!data || !data.access_token) {
    throw new Error(String((data && data.errmsg) || 'access_token failed'));
  }
  cachedToken = {
    value: String(data.access_token),
    expiresAt: now + Math.max(60, Number(data.expires_in) || 7200) * 1000,
  };
  return cachedToken.value;
}

/**
 * @param {{ openid: string, tmplId: string, data: object, page?: string }} opts
 */
async function sendSubscribeMessage(opts) {
  const o = opts && typeof opts === 'object' ? opts : {};
  const openid = String(o.openid || '').trim();
  const tmplId = String(o.tmplId || '').trim();
  const data = o.data && typeof o.data === 'object' ? o.data : null;
  const page = String(o.page || 'pages/index/index?scene=toilet&start=0').slice(0, 128);
  if (!openid || !tmplId || !data) {
    return { ok: false, message: '缺少 openid/tmplId/data' };
  }
  const token = await getAccessToken();
  const url = `https://api.weixin.qq.com/cgi-bin/message/subscribe/send?access_token=${encodeURIComponent(token)}`;
  const res = await httpsPostJson(url, {
    touser: openid,
    template_id: tmplId,
    page,
    data,
    miniprogram_state: String(process.env.WECHAT_MP_STATE || 'formal'),
  });
  if (res && Number(res.errcode) === 0) {
    return { ok: true };
  }
  return {
    ok: false,
    message: String((res && res.errmsg) || 'send failed'),
    errcode: res && res.errcode,
  };
}

module.exports = {
  isConfigured,
  code2Session,
  getAccessToken,
  sendSubscribeMessage,
};
