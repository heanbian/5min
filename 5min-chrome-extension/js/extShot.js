/**
 * Copyright 2026 学记宝 / xuejibao.com
 * Licensed under the Apache License, Version 2.0
 *
 * Store screenshot staging via ?shot=idle|running|warn|done|scenes|records|settings
 * Mirrors Android FIVEMIN_SCREENSHOT scenes for consistent listing art.
 */

export const SHOT_PARAM = 'shot';

/** @typedef {'idle' | 'running' | 'warn' | 'done' | 'scenes' | 'records' | 'settings'} ShotId */

/** @type {ReadonlySet<string>} */
export const SHOT_IDS = new Set([
  'idle',
  'running',
  'warn',
  'done',
  'scenes',
  'records',
  'settings',
]);

/** @returns {ShotId | null} */
export const readShotId = () => {
  try {
    const raw = new URLSearchParams(location.search).get(SHOT_PARAM);
    if (!raw) return null;
    const id = String(raw).trim().toLowerCase();
    return SHOT_IDS.has(id) ? /** @type {ShotId} */ (id) : null;
  } catch {
    return null;
  }
};

/** Hide chrome that should not appear in store art. */
export const applyShotChrome = () => {
  document.documentElement.dataset.shot = '1';
  document.documentElement.classList.add('is-store-shot');
  for (const sel of [
    '#privacyGate',
    '#installHint',
    '#persistHint',
    '#alertWizard',
    '#nudgeBanner',
    '.beian',
  ]) {
    const el = document.querySelector(sel);
    if (el) {
      el.setAttribute('hidden', '');
      el.style.display = 'none';
    }
  }
};

/**
 * @typedef {{
 *   scenes: Array<{ id: string, min?: number, minutes?: number }>,
 *   setTotalMs: (ms: number) => void,
 *   setActiveScene: (id: string | null) => void,
 *   syncSceneUi: () => void,
 *   setRunning: (v: boolean) => void,
 *   setFinished: (v: boolean) => void,
 *   setInOvertime: (v: boolean) => void,
 *   setRemainMs: (ms: number) => void,
 *   setEndAt: (ms: number) => void,
 *   setOvertimeAt: (ms: number) => void,
 *   setOvertimeMs: (ms: number) => void,
 *   setWarnMinuteFired: (v: boolean) => void,
 *   scheduleTick: () => void,
 *   setRecordsOpen: (open: boolean) => void,
 *   setAnalysisOpen: (open: boolean) => void,
 *   setCustomScenesOpen: (open: boolean) => void,
 *   setSettingsOpen: (open: boolean) => void,
 *   setSceneListOpen: (open: boolean) => void,
 *   render: () => void,
 *   renderDailyStats: () => void,
 *   privacyGate?: Element | null,
 * }} ShotContext
 */

/**
 * @param {ShotId} shotId
 * @param {ShotContext} ctx
 */
export const applyStoreShot = (shotId, ctx) => {
  applyShotChrome();
  try {
    localStorage.setItem('5min.privacy_accepted', '1');
  } catch {
    /* ignore */
  }
  if (ctx.privacyGate) {
    /** @type {HTMLElement} */ (ctx.privacyGate).hidden = true;
  }

  const toilet = ctx.scenes.find((s) => s.id === 'toilet') || ctx.scenes[0];
  const minutes = toilet
    ? Number(toilet.min ?? toilet.minutes) || 5
    : 5;
  const totalMs = minutes * 60 * 1000;
  ctx.setTotalMs(totalMs);
  ctx.setActiveScene(toilet ? toilet.id : null);
  ctx.syncSceneUi();

  const closeSheets = () => {
    ctx.setRecordsOpen(false);
    ctx.setAnalysisOpen(false);
    ctx.setCustomScenesOpen(false);
    ctx.setSettingsOpen(false);
    ctx.setSceneListOpen(false);
  };

  if (shotId === 'idle') {
    ctx.setRunning(false);
    ctx.setFinished(false);
    ctx.setInOvertime(false);
    ctx.setRemainMs(totalMs);
    ctx.setEndAt(0);
    closeSheets();
  } else if (shotId === 'running') {
    const remain = Math.min(totalMs, 3 * 60 * 1000 + 20 * 1000);
    ctx.setRemainMs(remain);
    ctx.setEndAt(Date.now() + remain);
    ctx.setRunning(true);
    ctx.setFinished(false);
    ctx.setInOvertime(false);
    closeSheets();
    ctx.scheduleTick();
  } else if (shotId === 'warn') {
    const remain = 42 * 1000;
    ctx.setRemainMs(remain);
    ctx.setEndAt(Date.now() + remain);
    ctx.setRunning(true);
    ctx.setFinished(false);
    ctx.setInOvertime(false);
    ctx.setWarnMinuteFired(true);
    closeSheets();
    ctx.scheduleTick();
  } else if (shotId === 'done') {
    ctx.setRunning(false);
    ctx.setFinished(true);
    ctx.setInOvertime(true);
    ctx.setOvertimeAt(Date.now() - 12_000);
    ctx.setOvertimeMs(12_000);
    ctx.setRemainMs(0);
    ctx.setEndAt(0);
    closeSheets();
    ctx.scheduleTick();
  } else if (shotId === 'scenes') {
    ctx.setRemainMs(totalMs);
    ctx.setRunning(false);
    ctx.setFinished(false);
    closeSheets();
    ctx.setSceneListOpen(true);
  } else if (shotId === 'records') {
    ctx.setRemainMs(totalMs);
    ctx.setRunning(false);
    ctx.setFinished(false);
    closeSheets();
    ctx.setRecordsOpen(true);
  } else if (shotId === 'settings') {
    ctx.setRemainMs(totalMs);
    ctx.setRunning(false);
    ctx.setFinished(false);
    closeSheets();
    ctx.setSettingsOpen(true);
  }
  ctx.render();
  ctx.renderDailyStats();
};
