/**
 * Copyright 2026 学记宝 / xuejibao.com
 * Licensed under the Apache License, Version 2.0
 * Pure timer helpers used by the home page controller.
 */

function pad2(n) {
  return String(n).padStart(2, '0');
}

function formatTime(ms) {
  const totalSec = Math.max(0, Math.ceil(ms / 1000));
  const m = Math.floor(totalSec / 60);
  const s = totalSec % 60;
  return `${m}:${pad2(s)}`;
}

function formatOvertime(ms) {
  const totalSec = Math.max(0, Math.floor(ms / 1000));
  const m = Math.floor(totalSec / 60);
  const s = totalSec % 60;
  if (m > 0) return `${m}:${pad2(s)}`;
  return `0:${pad2(s)}`;
}

function visualPhase(remainMs, running, finished, warnMs) {
  if (finished || remainMs <= 0) return 'done';
  if (remainMs <= warnMs) return 'warn';
  if (running) return 'running';
  return 'idle';
}

/** Dial palette — keep in sync with page CSS tokens (WeChat green brand). */
const PHASE = Object.freeze({
  brand: '#07c160',
  brandTrack: '#c8ebd8',
  warn: '#c9862d',
  warnTrack: '#f0dfc0',
  danger: '#fa5151',
  dangerTrack: '#f5d0cd',
  ink: '#000000',
});

function phaseColor(phase, kind) {
  if (kind === 'track') {
    if (phase === 'warn') return PHASE.warnTrack;
    if (phase === 'done') return PHASE.dangerTrack;
    return PHASE.brandTrack;
  }
  if (phase === 'warn') return PHASE.warn;
  if (phase === 'done') return PHASE.danger;
  if (kind === 'ring') return PHASE.brand;
  return PHASE.ink;
}

module.exports = {
  pad2,
  formatTime,
  formatOvertime,
  visualPhase,
  phaseColor,
  PHASE,
};
