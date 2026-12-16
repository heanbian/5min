/**
 * Copyright 2026 MA HONG
 * Licensed under the Apache License, Version 2.0
 *
 * Canvas 周报分享卡。变体：weekly / milestone / empty。
 */

const growth = require('./mpGrowth');
const retention = require('./retention');
const { t } = require('./i18n');

const W = 750;
const H = 1000;

const C = Object.freeze({
  bg: '#ededed',
  surface: '#ffffff',
  ink: '#191919',
  muted: '#888888',
  brand: '#07c160',
  warn: '#c9862d',
  line: 'rgba(0, 0, 0, 0.08)',
});

function resolveVariant(summary) {
  if (!summary || summary.count <= 0) return 'empty';
  const streak = summary.streak || 0;
  const milestone = retention.milestoneForStreak(streak);
  if (milestone > 0 && streak === milestone) return 'milestone';
  return 'weekly';
}

/**
 * @param {WechatMiniprogram.Canvas} canvas
 * @param {CanvasRenderingContext2D} ctx
 * @param {{ sceneId?: string, sceneTitle?: string }} [opts]
 * @returns {Promise<string>} tempFilePath
 */
function drawWeeklyCard(canvas, ctx, opts) {
  const o = opts && typeof opts === 'object' ? opts : {};
  const { summary, week } = growth.shareSummary();
  const variant = resolveVariant(summary);
  const brand = t('brandTitle') || '如厕计时器';
  let subtitle = t('weekStatsLabel') || '近 14 日';
  let accent = C.brand;
  const sceneTitle = String(o.sceneTitle || '').trim();
  if (sceneTitle) {
    subtitle = sceneTitle;
  } else if (variant === 'milestone') {
    subtitle = t('mpShareCardMilestone') || subtitle;
    accent = C.warn;
  } else if (variant === 'empty') {
    subtitle = t('mpShareCardEmpty') || subtitle;
  }
  if (variant === 'milestone' && !sceneTitle) {
    accent = C.warn;
  }

  const streakLine =
    summary.streak > 0
      ? t('streakDays', { n: summary.streak })
      : t('streakNone') || t('dailyStatsEmpty');
  const countLine = t('weekInsightLine', {
    this: String(week.thisCount),
    last: String(week.lastCount),
  });
  const minsLine =
    variant === 'empty'
      ? t('mpShareCardEmpty')
      : t('shareText', {
          count: summary.count,
          mins: summary.minutes,
          streak: summary.streak,
        });
  const foot = String(t('footnote') || '').slice(0, 42);

  ctx.clearRect(0, 0, W, H);
  ctx.fillStyle = C.bg;
  ctx.fillRect(0, 0, W, H);

  roundRect(ctx, 40, 56, W - 80, H - 160, 16);
  ctx.fillStyle = C.surface;
  ctx.fill();
  ctx.strokeStyle = C.line;
  ctx.lineWidth = 2;
  ctx.stroke();

  ctx.fillStyle = accent;
  ctx.fillRect(40, 56, W - 80, 8);

  ctx.fillStyle = C.ink;
  ctx.font = 'bold 44px sans-serif';
  ctx.fillText(brand, 80, 140);

  ctx.fillStyle = accent;
  ctx.font = '28px sans-serif';
  ctx.fillText(subtitle, 80, 188);

  ctx.strokeStyle = C.line;
  ctx.lineWidth = 1;
  ctx.beginPath();
  ctx.moveTo(80, 220);
  ctx.lineTo(W - 80, 220);
  ctx.stroke();

  drawMetric(ctx, 80, 300, String(summary.count), t('weekStatsCountLabel') || '次数', accent);
  drawMetric(ctx, 290, 300, String(summary.minutes), t('weekStatsMinsLabel') || '时长', accent);
  drawMetric(ctx, 500, 300, String(summary.streak), t('streakLabel') || '连续', accent);

  ctx.fillStyle = C.muted;
  ctx.font = '26px sans-serif';
  wrapText(ctx, streakLine, 80, 420, W - 160, 36);
  if (variant !== 'empty') {
    wrapText(ctx, countLine, 80, 468, W - 160, 36);
  }

  ctx.fillStyle = C.ink;
  ctx.font = '28px sans-serif';
  wrapText(ctx, minsLine, 80, variant === 'empty' ? 500 : 560, W - 160, 40);

  if (foot && variant !== 'empty') {
    ctx.fillStyle = C.muted;
    ctx.font = '22px sans-serif';
    wrapText(ctx, foot, 80, 720, W - 160, 32);
  }

  ctx.fillStyle = accent;
  ctx.font = '24px sans-serif';
  ctx.fillText('5min.chat', 80, H - 120);

  return exportPng(canvas);
}

function exportPng(canvas) {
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
        fileType: 'jpg',
        quality: 0.92,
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

function drawMetric(ctx, x, y, value, label, accent) {
  ctx.fillStyle = accent || C.brand;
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
  resolveVariant,
  drawWeeklyCard,
};
