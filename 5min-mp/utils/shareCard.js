/**
 * Copyright 2026 MA HONG
 * Licensed under the Apache License, Version 2.0
 *
 * Canvas 周报分享卡（竖卡导出 PNG）。色彩对齐微信：#07c160 / #191919 / #888 / #ededed。
 */

const growth = require('./mpGrowth');
const { t } = require('./i18n');

const W = 750;
const H = 1000;

const C = Object.freeze({
  bg: '#ededed',
  surface: '#ffffff',
  ink: '#191919',
  muted: '#888888',
  brand: '#07c160',
  line: 'rgba(0, 0, 0, 0.08)',
});

/**
 * @param {WechatMiniprogram.Canvas} canvas
 * @param {CanvasRenderingContext2D} ctx
 * @returns {Promise<string>} tempFilePath
 */
function drawWeeklyCard(canvas, ctx) {
  const { summary, week } = growth.shareSummary();
  const brand = t('brandTitle') || '如厕计时器';
  const subtitle = t('weekStatsLabel') || '近 14 日';
  const streakLine =
    summary.streak > 0
      ? t('streakDays', { n: summary.streak })
      : t('streakNone') || t('dailyStatsEmpty');
  const countLine = t('weekInsightLine', {
    this: String(week.thisCount),
    last: String(week.lastCount),
  });
  const minsLine = t('shareText', {
    count: summary.count,
    mins: summary.minutes,
    streak: summary.streak,
  });
  const foot = String(t('footnote') || '').slice(0, 42);

  ctx.clearRect(0, 0, W, H);

  ctx.fillStyle = C.bg;
  ctx.fillRect(0, 0, W, H);

  // White card panel
  roundRect(ctx, 40, 56, W - 80, H - 160, 16);
  ctx.fillStyle = C.surface;
  ctx.fill();
  ctx.strokeStyle = C.line;
  ctx.lineWidth = 2;
  ctx.stroke();

  // Brand bar
  ctx.fillStyle = C.brand;
  ctx.fillRect(40, 56, W - 80, 8);

  ctx.fillStyle = C.ink;
  ctx.font = 'bold 44px sans-serif';
  ctx.fillText(brand, 80, 140);

  ctx.fillStyle = C.brand;
  ctx.font = '28px sans-serif';
  ctx.fillText(subtitle, 80, 188);

  // Divider
  ctx.strokeStyle = C.line;
  ctx.lineWidth = 1;
  ctx.beginPath();
  ctx.moveTo(80, 220);
  ctx.lineTo(W - 80, 220);
  ctx.stroke();

  drawMetric(ctx, 80, 300, String(summary.count), t('weekStatsCountLabel') || '次数');
  drawMetric(ctx, 290, 300, String(summary.minutes), t('weekStatsMinsLabel') || '时长');
  drawMetric(ctx, 500, 300, String(summary.streak), t('streakLabel') || '连续');

  ctx.fillStyle = C.muted;
  ctx.font = '26px sans-serif';
  wrapText(ctx, streakLine, 80, 420, W - 160, 36);
  wrapText(ctx, countLine, 80, 468, W - 160, 36);

  ctx.fillStyle = C.ink;
  ctx.font = '28px sans-serif';
  wrapText(ctx, minsLine, 80, 560, W - 160, 40);

  if (foot) {
    ctx.fillStyle = C.muted;
    ctx.font = '22px sans-serif';
    wrapText(ctx, foot, 80, 720, W - 160, 32);
  }

  ctx.fillStyle = C.brand;
  ctx.font = '24px sans-serif';
  ctx.fillText('5min.chat · 仅供习惯提醒', 80, H - 120);

  return new Promise((resolve, reject) => {
    try {
      wx.canvasToTempFilePath({
        canvas,
        x: 0,
        y: 0,
        width: W,
        height: H,
        destWidth: W,
        destHeight: H,
        fileType: 'png',
        quality: 1,
        success(res) {
          resolve(res.tempFilePath || '');
        },
        fail(err) {
          reject(err || new Error('canvasToTempFilePath failed'));
        },
      });
    } catch (e) {
      reject(e);
    }
  });
}

function drawMetric(ctx, x, y, value, label) {
  ctx.fillStyle = C.brand;
  ctx.font = 'bold 56px sans-serif';
  ctx.fillText(String(value), x, y);
  ctx.fillStyle = C.muted;
  ctx.font = '22px sans-serif';
  ctx.fillText(String(label || ''), x, y + 36);
}

function roundRect(ctx, x, y, w, h, r) {
  const radius = Math.min(r, w / 2, h / 2);
  ctx.beginPath();
  ctx.moveTo(x + radius, y);
  ctx.arcTo(x + w, y, x + w, y + h, radius);
  ctx.arcTo(x + w, y + h, x, y + h, radius);
  ctx.arcTo(x, y + h, x, y, radius);
  ctx.arcTo(x, y, x + w, y, radius);
  ctx.closePath();
}

function wrapText(ctx, text, x, y, maxWidth, lineHeight) {
  const chars = String(text || '').split('');
  let line = '';
  let yy = y;
  for (let i = 0; i < chars.length; i += 1) {
    const test = line + chars[i];
    if (ctx.measureText(test).width > maxWidth && line) {
      ctx.fillText(line, x, yy);
      line = chars[i];
      yy += lineHeight;
    } else {
      line = test;
    }
  }
  if (line) ctx.fillText(line, x, yy);
}

module.exports = {
  W,
  H,
  drawWeeklyCard,
};
