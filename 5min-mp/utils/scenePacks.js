/**
 * Built-in scene template packs → custom scenes. Skips name duplicates.
 */

const prefs = require('./prefs');
const scenesRoot = require('../shared/scenes');
const SCENES = scenesRoot.scenes || scenesRoot.SCENES || [];

const SCENE_PACKS = [
  { id: 'daily', labelKey: 'sceneGroupDaily', sceneIds: ['washHands', 'brush', 'toilet'] },
  { id: 'kitchen', labelKey: 'sceneGroupKitchen', sceneIds: ['noodles', 'microwave', 'tea', 'coffee'] },
  { id: 'care', labelKey: 'sceneGroupCare', sceneIds: ['skincare', 'stretch', 'meditation'] },
  { id: 'chores', labelKey: 'sceneGroupChores', sceneIds: ['dishes', 'takeTrash', 'tidyUp'] },
];

const sceneById = (() => {
  const map = {};
  (SCENES || []).forEach((s) => {
    if (s && s.id) map[s.id] = s;
  });
  return map;
})();

function applyScenePack(packId, t) {
  const pack = SCENE_PACKS.find((p) => p.id === packId);
  if (!pack) return { added: 0, scenes: prefs.getCustomScenes() };
  const existing = prefs.getCustomScenes();
  const names = {};
  existing.forEach((s) => {
    names[String(s.name || '').trim().toLowerCase()] = true;
  });
  const next = existing.slice();
  let added = 0;
  for (let i = 0; i < pack.sceneIds.length; i += 1) {
    if (next.length >= prefs.MAX_COUNT) break;
    const def = sceneById[pack.sceneIds[i]];
    if (!def) continue;
    const label = typeof t === 'function' ? t(def.titleKey || def.labelKey) : (def.titleKey || def.labelKey);
    const name = prefs.normalizeName(label);
    if (!name) continue;
    const key = name.toLowerCase();
    if (names[key]) continue;
    names[key] = true;
    next.push({
      id: prefs.makeId(),
      name,
      min: prefs.clampMinutes(def.min),
    });
    added += 1;
  }
  if (added > 0) prefs.setCustomScenes(next);
  return { added, scenes: prefs.getCustomScenes() };
}

module.exports = {
  SCENE_PACKS,
  applyScenePack,
};
