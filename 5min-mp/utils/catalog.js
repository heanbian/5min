/**
 * Copyright 2026 MA HONG
 *
 * Licensed under the Apache License, Version 2.0 (the "License");
 * you may not use this file except in compliance with the License.
 * You may obtain a copy of the License at
 *
 *     http://www.apache.org/licenses/LICENSE-2.0
 *
 * Unless required by applicable law or agreed to in writing, software
 * distributed under the License is distributed on an "AS IS" BASIS,
 * WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
 * See the License for the specific language governing permissions and
 * limitations under the License.
 */

const scenesJson = require('../shared/scenes.js');
const { t, getLocale } = require('./i18n');
const prefs = require('./prefs');
const history = require('./history');
const sceneRanker = require('./sceneRanker');
const {
  resolveSceneProfile,
  orderSceneGroups,
  isSceneHidden,
  mergePinnedSuggested,
} = require('./sceneProfiles');

const PRESET_MINS = Object.freeze(scenesJson.presetsMin || [3, 5, 10]);
const DEFAULT_MIN = scenesJson.defaultMin || 5;
const ALERT_DURATION_MS = scenesJson.alertDurationMs || 5000;
const VIBRATE_PATTERN_MS = Object.freeze(
  scenesJson.vibratePatternMs || [500, 150, 500, 150, 500]
);

const GROUPS = Object.freeze(scenesJson.groups || []);
const SCENES = Object.freeze(scenesJson.scenes || []);
const CUSTOM_GROUP_ID = 'custom';
const SUGGESTED_GROUP_ID = sceneRanker.GROUP_ID;

function sceneById(id) {
  return SCENES.find((s) => s.id === id) || null;
}

function knownSceneIds(customScenes) {
  const known = new Set(SCENES.map((s) => s.id));
  (customScenes || []).forEach((s) => known.add(s.id));
  return known;
}

function suggestedSceneIds() {
  const customScenes = prefs.getCustomScenes();
  const unit = t('customUnit');
  const known = knownSceneIds(customScenes);
  const sessions = history.getHistory().map((item) => ({
    sceneId: item.sceneId || '',
    at: item.at || 0,
  }));
  const profile = resolveSceneProfile(getLocale());
  const ranked = sceneRanker.rank(sessions, known);
  // Pin first (locale cold-start), then usage rank — drop IDs that no longer resolve.
  return mergePinnedSuggested(
    ranked,
    profile.pin,
    known,
    sceneRanker.TOP_N,
    profile.hideScenes
  ).filter((id) => !!sceneRow(id, customScenes, unit));
}

function stripDurationSuffix(name, min, unit) {
  const raw = String(name || '').trim();
  const suffix = ` · ${min} ${unit}`;
  if (raw.endsWith(suffix)) {
    const base = raw.slice(0, -suffix.length).trim();
    return base || raw;
  }
  return raw;
}

function sceneRow(id, customScenes, unit) {
  const custom = (customScenes || []).find((s) => s.id === id);
  if (custom) {
    const name = stripDurationSuffix(custom.name, custom.min, unit);
    if (!name) return null;
    return {
      id: custom.id,
      min: custom.min,
      label: `${name} · ${custom.min} ${unit}`,
      title: name,
    };
  }
  const scene = sceneById(id);
  if (!scene) return null;
  const label = t(scene.labelKey);
  if (!label || !String(label).trim()) return null;
  return {
    id: scene.id,
    min: scene.min,
    label,
    title: t(scene.titleKey),
  };
}

function buildScenePicker() {
  const customScenes = prefs.getCustomScenes();
  const unit = t('customUnit');
  const profile = resolveSceneProfile(getLocale());
  // One profile resolve + one rank pass for this build (suggestedSceneIds also uses them).
  const suggested = suggestedSceneIds();
  const range = [];
  const scenesByGroup = {};
  const byGroup = Object.create(null);
  SCENES.forEach((s) => {
    if (isSceneHidden(s.id, profile)) return;
    if (!byGroup[s.group]) byGroup[s.group] = [];
    byGroup[s.group].push(s);
  });

  // multiSelector: never push a group whose second-column list is empty (shows blank rows).
  const suggestedRows = suggested
    .map((id) => sceneRow(id, customScenes, unit))
    .filter(Boolean);
  if (suggestedRows.length > 0) {
    range.push({
      id: SUGGESTED_GROUP_ID,
      label: t(sceneRanker.LABEL_KEY),
    });
    scenesByGroup[SUGGESTED_GROUP_ID] = suggestedRows;
  }

  const customRows = customScenes
    .map((s) => sceneRow(s.id, customScenes, unit))
    .filter(Boolean);
  if (customRows.length > 0) {
    range.push({
      id: CUSTOM_GROUP_ID,
      label: t('sceneGroupCustom'),
    });
    scenesByGroup[CUSTOM_GROUP_ID] = customRows;
  }

  orderSceneGroups(GROUPS, profile).forEach((g) => {
    const rows = (byGroup[g.id] || [])
      .map((s) => sceneRow(s.id, customScenes, unit))
      .filter(Boolean);
    if (rows.length === 0) return;
    range.push({
      id: g.id,
      label: t(g.labelKey),
    });
    scenesByGroup[g.id] = rows;
  });

  return { range, scenesByGroup, suggested };
}

function resolveSceneTitle(id) {
  if (!id) return null;
  const custom = prefs.getCustomScenes().find((s) => s.id === id);
  if (custom) return stripDurationSuffix(custom.name, custom.min, t('customUnit'));
  const scene = sceneById(id);
  if (scene) return t(scene.titleKey);
  return null;
}

/** Scene tip, then group tip; null means generic done copy. */
function resolveDoneTipKey(sceneId) {
  const id = sceneId || 'toilet';
  const scene = sceneById(id);
  if (scene && scene.doneKey) return scene.doneKey;
  if (!scene || !scene.group) return null;
  const group = GROUPS.find((g) => g.id === scene.group);
  return (group && group.doneKey) || null;
}

function statusDoneText(sceneId) {
  const tipKey = resolveDoneTipKey(sceneId);
  return tipKey ? t('statusDoneTip', { tip: t(tipKey) }) : t('statusDone');
}

function notifyBodyText(sceneId, vars) {
  const tipKey = resolveDoneTipKey(sceneId);
  if (!tipKey) return t('notifyBody', vars);
  return t('notifyBodyTip', Object.assign({}, vars, { tip: t(tipKey) }));
}

module.exports = {
  PRESET_MINS,
  DEFAULT_MIN,
  ALERT_DURATION_MS,
  VIBRATE_PATTERN_MS,
  GROUPS,
  SCENES,
  CUSTOM_GROUP_ID,
  SUGGESTED_GROUP_ID,
  sceneById,
  buildScenePicker,
  suggestedSceneIds,
  resolveSceneTitle,
  resolveDoneTipKey,
  statusDoneText,
  notifyBodyText,
  CHIP_N: sceneRanker.CHIP_N,
};
