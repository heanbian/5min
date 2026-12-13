/**
 * Copyright 2026 MA HONG
 * Licensed under the Apache License, Version 2.0
 *
 * Built-in scene template packs → custom scenes (editable), skip duplicates.
 */

import { SCENES } from './scenes-data.js';
import {
  listCustomScenes,
  setCustomScenes,
  sanitizeName,
  clampMinutes,
  MAX_COUNT,
  ID_PREFIX,
} from './custom-scenes.js';

/** @type {{ id: string, labelKey: string, sceneIds: string[] }[]} */
export const SCENE_PACKS = Object.freeze([
  {
    id: 'daily',
    labelKey: 'sceneGroupDaily',
    sceneIds: ['washHands', 'brush', 'toilet'],
  },
  {
    id: 'kitchen',
    labelKey: 'sceneGroupKitchen',
    sceneIds: ['noodles', 'microwave', 'tea', 'coffee'],
  },
  {
    id: 'care',
    labelKey: 'sceneGroupCare',
    sceneIds: ['skincare', 'stretch', 'meditation'],
  },
  {
    id: 'chores',
    labelKey: 'sceneGroupChores',
    sceneIds: ['dishes', 'takeTrash', 'tidyUp'],
  },
]);

const sceneById = (() => {
  /** @type {Map<string, { id: string, min: number, labelKey: string }>} */
  const map = new Map();
  for (const s of SCENES) {
    map.set(s.id, s);
  }
  return map;
})();

const makeId = () => {
  const uuid =
    typeof crypto !== 'undefined' && typeof crypto.randomUUID === 'function'
      ? crypto.randomUUID()
      : `${Date.now().toString(16)}-${Math.random().toString(16).slice(2, 10)}`;
  return ID_PREFIX + uuid;
};

/**
 * @param {string} packId
 * @param {(key: string) => string} t
 * @returns {{ added: number, scenes: { id: string, name: string, min: number }[] }}
 */
export const applyScenePack = (packId, t) => {
  const pack = SCENE_PACKS.find((p) => p.id === packId);
  if (!pack) return { added: 0, scenes: listCustomScenes() };
  const existing = listCustomScenes();
  const names = new Set(existing.map((s) => String(s.name || '').trim().toLowerCase()));
  const next = existing.slice();
  let added = 0;
  for (const sid of pack.sceneIds) {
    if (next.length >= MAX_COUNT) break;
    const def = sceneById.get(sid);
    if (!def) continue;
    const name = sanitizeName(typeof t === 'function' ? t(def.labelKey) : def.labelKey);
    if (!name) continue;
    const key = name.toLowerCase();
    if (names.has(key)) continue;
    names.add(key);
    next.push({ id: makeId(), name, min: clampMinutes(def.min) });
    added += 1;
  }
  if (added > 0) setCustomScenes(next);
  return { added, scenes: listCustomScenes() };
};
