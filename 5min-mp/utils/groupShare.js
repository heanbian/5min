/**
 * Copyright 2026 MA HONG
 * Licensed under the Apache License, Version 2.0
 * Capture shareTickets from group shares (best-effort local + optional cloud).
 */

const STORE_KEY = '5min.group_share_tickets';

function readTickets() {
  try {
    const raw = wx.getStorageSync(STORE_KEY);
    if (Array.isArray(raw)) return raw.slice(0, 30);
  } catch (e) {
    /* ignore */
  }
  return [];
}

function writeTickets(list) {
  try {
    wx.setStorageSync(STORE_KEY, (list || []).slice(0, 30));
  } catch (e) {
    /* ignore */
  }
}

/**
 * @param {string|string[]} ticketOrList
 * @param {{ from?: string, scene?: string }} [meta]
 */
function recordShareTicket(ticketOrList, meta) {
  const tickets = Array.isArray(ticketOrList)
    ? ticketOrList
    : [ticketOrList];
  const clean = tickets
    .map((t) => String(t || '').trim())
    .filter((t) => t.length > 0);
  if (!clean.length) return false;
  const m = meta && typeof meta === 'object' ? meta : {};
  const now = Date.now();
  const prev = readTickets();
  for (let i = 0; i < clean.length; i += 1) {
    prev.unshift({
      ticket: clean[i].slice(0, 256),
      at: now,
      from: String(m.from || ''),
      scene: String(m.scene || ''),
    });
  }
  writeTickets(prev);
  return true;
}

/**
 * Hook for onShareAppMessage success / share menu callbacks.
 * @param {*} res
 * @param {{ scene?: string }} [meta]
 */
function captureFromShareResult(res, meta) {
  if (!res || typeof res !== 'object') return false;
  const tickets = res.shareTickets || res.shareTicket;
  if (!tickets) return false;
  return recordShareTicket(tickets, {
    from: String(res.from || 'menu'),
    scene: meta && meta.scene,
  });
}

module.exports = {
  recordShareTicket,
  captureFromShareResult,
  readTickets,
};
