/**
 * Copyright 2026 MA HONG
 * Licensed under the Apache License, Version 2.0
 * Flatten + search/filter scene picker rows for the home sheet.
 */

/**
 * @param {ReturnType<typeof import('./catalog').buildScenePicker>} picker
 * @returns {{ id: string, label: string, title: string, min: number, groupId: string, groupLabel: string }[]}
 */
function flattenSceneRows(picker) {
  const p = picker || {};
  const groups = Array.isArray(p.range) ? p.range : [];
  const byGroup = p.scenesByGroup || {};
  const out = [];
  for (let i = 0; i < groups.length; i += 1) {
    const g = groups[i];
    if (!g || !g.id) continue;
    const list = byGroup[g.id] || [];
    for (let j = 0; j < list.length; j += 1) {
      const s = list[j];
      if (!s || !s.id) continue;
      out.push({
        id: s.id,
        label: s.label || s.title || s.id,
        title: s.title || s.label || s.id,
        min: Number(s.min) || 5,
        groupId: g.id,
        groupLabel: g.label || g.id,
      });
    }
  }
  return out;
}

/**
 * @param {ReturnType<flattenSceneRows>} rows
 * @param {{ query?: string, groupId?: string }} [opts]
 */
function filterSceneRows(rows, opts) {
  const list = Array.isArray(rows) ? rows : [];
  const o = opts && typeof opts === 'object' ? opts : {};
  const groupId = String(o.groupId || '').trim();
  const q = String(o.query || '')
    .trim()
    .toLowerCase();
  let out = list;
  if (groupId) {
    out = out.filter((r) => r.groupId === groupId);
  }
  if (q) {
    out = out.filter((r) => {
      const hay = `${r.title} ${r.label} ${r.groupLabel} ${r.id}`.toLowerCase();
      return hay.indexOf(q) >= 0;
    });
  }
  return out;
}

module.exports = {
  flattenSceneRows,
  filterSceneRows,
};
