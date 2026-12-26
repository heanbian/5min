/**
 * Copyright 2026 MA HONG
 * Licensed under the Apache License, Version 2.0
 *
 * Built-in scene template packs → custom scenes. Skips name duplicates.
 * Mirrors Android/iOS ScenePacks.
 */

import { PrefsStore, CustomScene } from './PrefsStore';
import { SharedCatalog, SceneItem } from './SharedCatalog';

export class ScenePack {
  id: string = '';
  labelKey: string = '';
  sceneIds: string[] = [];

  constructor(id: string, labelKey: string, sceneIds: string[]) {
    this.id = id;
    this.labelKey = labelKey;
    this.sceneIds = sceneIds;
  }
}

export const SCENE_PACKS: ScenePack[] = [
  new ScenePack('daily', 'sceneGroupDaily', ['washHands', 'brush', 'toilet']),
  new ScenePack('kitchen', 'sceneGroupKitchen', ['noodles', 'microwave', 'tea', 'coffee']),
  new ScenePack('care', 'sceneGroupCare', ['skincare', 'stretch', 'meditation']),
  new ScenePack('chores', 'sceneGroupChores', ['dishes', 'takeTrash', 'tidyUp'])
];

function findPack(packId: string): ScenePack | null {
  for (let i = 0; i < SCENE_PACKS.length; i++) {
    if (SCENE_PACKS[i].id === packId) {
      return SCENE_PACKS[i];
    }
  }
  return null;
}

function findScene(catalog: SharedCatalog, sid: string): SceneItem | null {
  for (let i = 0; i < catalog.scenes.length; i++) {
    if (catalog.scenes[i].id === sid) {
      return catalog.scenes[i];
    }
  }
  return null;
}

/** Apply pack using catalog minutes + localized labels. Returns count added. */
export async function applyScenePack(
  packId: string,
  prefs: PrefsStore,
  catalog: SharedCatalog,
  localize: (key: string) => string
): Promise<number> {
  const pack = findPack(packId);
  if (!pack) {
    return 0;
  }
  const next: CustomScene[] = (await prefs.getCustomScenes()).slice();
  const names: Record<string, boolean> = {};
  for (let i = 0; i < next.length; i++) {
    names[next[i].name.trim().toLowerCase()] = true;
  }
  let added = 0;
  for (let i = 0; i < pack.sceneIds.length; i++) {
    if (next.length >= CustomScene.MAX_COUNT) {
      break;
    }
    const def = findScene(catalog, pack.sceneIds[i]);
    if (!def) {
      continue;
    }
    const title = localize(def.titleKey);
    const name = CustomScene.normalizedName(title.length > 0 ? title : localize(def.labelKey));
    if (!name) {
      continue;
    }
    const key = name.toLowerCase();
    if (names[key]) {
      continue;
    }
    names[key] = true;
    next.push(new CustomScene(CustomScene.makeId(), name, CustomScene.clampMinutes(def.min)));
    added += 1;
  }
  if (added > 0) {
    await prefs.setCustomScenes(next);
  }
  return added;
}
