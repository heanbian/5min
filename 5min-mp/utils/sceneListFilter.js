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
function dedupeRowsById(rows) {
  const list = Array.isArray(rows) ? rows : [];
  const seen = Object.create(null);
  const out = [];
  for (let i = 0; i < list.length; i += 1) {
    const r = list[i];
    if (!r || !r.id || seen[r.id]) continue;
    seen[r.id] = true;
    out.push(r);
  }
  return out;
}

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
  // 「全部」含「常用」与分类重叠，须按 id 去重，否则 wx:key 告警且列表重复。
  if (!groupId) {
    out = dedupeRowsById(out);
  }
  return out;
}

module.exports = {
  flattenSceneRows,
  filterSceneRows,
  dedupeRowsById,
};
