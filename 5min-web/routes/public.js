'use strict';

const cloud = require('../bizjs/cloud-storage');
const wechatMp = require('../bizjs/wechat-mp');

function sendOk(res, data) {
  res.json({ success: true, data });
}

function registerPublicRoutes(app) {
  app.get('/api/status', (req, res) => {
    sendOk(res, {
      name: '5min',
      product: '如厕计时器',
      origin: 'https://5min.chat',
      storage: {
        ready: cloud.isCloudReady(),
        unavailable: cloud.isCloudUnavailable(),
      },
      wechatMp: {
        configured: wechatMp.isConfigured(),
      },
    });
  });
}

module.exports = registerPublicRoutes;
