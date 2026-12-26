import { util } from '@kit.ArkTS';
import { common } from '@kit.AbilityKit';
import { filterAppLocales } from './AppLocales';

export interface SceneGroup {
  id: string;
  labelKey: string;
  doneKey?: string;
}

export interface SceneItem {
  id: string;
  min: number;
  group: string;
  labelKey: string;
  titleKey: string;
  doneKey?: string;
}

export class SharedCatalog {
  defaultMin: number = 5;
  alertDurationMs: number = 5000;
  groups: SceneGroup[] = [];
  scenes: SceneItem[] = [];
  localeCodes: string[] = [];
  defaultLocale: string = 'zh-CN';
  private localeMaps: Map<string, Map<string, string>> = new Map();
  private static cached: SharedCatalog | null = null;

  /** Shared across Index / Records / Mine — parse scenes + locales once per process. */
  static async load(context: common.UIAbilityContext): Promise<SharedCatalog> {
    if (SharedCatalog.cached) {
      return SharedCatalog.cached;
    }
    const cat = new SharedCatalog();
    const scenesText = await SharedCatalog.readRaw(context, 'shared/scenes.json');
    const root: Record<string, Object> = JSON.parse(scenesText);
    cat.defaultMin = root['defaultMin'] as number;
    cat.alertDurationMs = root['alertDurationMs'] as number;
    cat.groups = root['groups'] as SceneGroup[];
    cat.scenes = root['scenes'] as SceneItem[];
    cat.localeCodes = filterAppLocales(root['localeCodes'] as string[]);
    cat.defaultLocale = 'zh-CN';
    for (let i = 0; i < cat.localeCodes.length; i++) {
      const code = cat.localeCodes[i];
      const text = await SharedCatalog.readRaw(context, `shared/locales/${code}.json`);
      const obj: Record<string, Object> = JSON.parse(text);
      const map = new Map<string, string>();
      const keys = Object.keys(obj);
      for (let j = 0; j < keys.length; j++) {
        const k = keys[j];
        map.set(k, String(obj[k]));
      }
      cat.localeMaps.set(code, map);
    }
    SharedCatalog.cached = cat;
    return cat;
  }

  private static async readRaw(context: common.UIAbilityContext, path: string): Promise<string> {
    const buf = await context.resourceManager.getRawFileContent(path);
    const decoder = util.TextDecoder.create('utf-8', { ignoreBOM: true });
    return decoder.decodeToString(buf);
  }

  t(locale: string, key: string, vars?: Record<string, string>): string {
    let pack = this.localeMaps.get(locale);
    if (!pack) {
      pack = this.localeMaps.get(this.defaultLocale);
    }
    let text = key;
    if (pack && pack.has(key)) {
      text = pack.get(key) as string;
    } else {
      const fallback = this.localeMaps.get(this.defaultLocale);
      if (fallback && fallback.has(key)) {
        text = fallback.get(key) as string;
      }
    }
    if (vars) {
      const keys = Object.keys(vars);
      for (let i = 0; i < keys.length; i++) {
        const k = keys[i];
        const token = `{${k}}`;
        const value = vars[k];
        while (text.indexOf(token) >= 0) {
          text = text.replace(token, value);
        }
      }
    }
    return text;
  }

  /** Scene tip, then group tip; empty means generic done copy. */
  resolveDoneTipKey(sceneId?: string): string {
    const id = sceneId && sceneId.length > 0 ? sceneId : 'toilet';
    let scene: SceneItem | undefined = undefined;
    for (let i = 0; i < this.scenes.length; i++) {
      if (this.scenes[i].id === id) {
        scene = this.scenes[i];
        break;
      }
    }
    if (scene && scene.doneKey && scene.doneKey.length > 0) {
      return scene.doneKey;
    }
    if (!scene || !scene.group) {
      return '';
    }
    for (let i = 0; i < this.groups.length; i++) {
      const group = this.groups[i];
      if (group.id === scene.group && group.doneKey && group.doneKey.length > 0) {
        return group.doneKey;
      }
    }
    return '';
  }

  statusDoneText(locale: string, sceneId?: string): string {
    const tipKey = this.resolveDoneTipKey(sceneId);
    if (!tipKey) {
      return this.t(locale, 'statusDone');
    }
    const vars: Record<string, string> = {};
    vars['tip'] = this.t(locale, tipKey);
    return this.t(locale, 'statusDoneTip', vars);
  }

  notifyBodyText(locale: string, sceneId: string | undefined, vars: Record<string, string>): string {
    const tipKey = this.resolveDoneTipKey(sceneId);
    if (!tipKey) {
      return this.t(locale, 'notifyBody', vars);
    }
    const merged: Record<string, string> = {};
    const keys = Object.keys(vars);
    for (let i = 0; i < keys.length; i++) {
      merged[keys[i]] = vars[keys[i]];
    }
    merged['tip'] = this.t(locale, tipKey);
    return this.t(locale, 'notifyBodyTip', merged);
  }

  /** Strip a trailing " · 15 min" style duration from a stored scene label. */
  stripDurationSuffix(name: string): string {
    const raw = name.trim();
    if (!raw) {
      return '';
    }
    const idx = raw.lastIndexOf(' · ');
    if (idx <= 0) {
      return raw;
    }
    const tail = raw.substring(idx + 3).trim();
    let i = 0;
    while (i < tail.length) {
      const ch = tail.charAt(i);
      if (ch < '0' || ch > '9') {
        break;
      }
      i += 1;
    }
    if (i > 0 && i < tail.length && tail.charAt(i) === ' ') {
      const unitPart = tail.substring(i + 1).trim();
      if (unitPart.length > 0 && unitPart.indexOf(' ') < 0) {
        const base = raw.substring(0, idx).trim();
        return base.length > 0 ? base : raw;
      }
    }
    return raw;
  }

  private matchesCatalogName(scene: SceneItem, name: string): boolean {
    if (!name) {
      return false;
    }
    for (let i = 0; i < this.localeCodes.length; i++) {
      const code = this.localeCodes[i];
      const title = this.t(code, scene.titleKey);
      if (title === name) {
        return true;
      }
      const label = this.t(code, scene.labelKey);
      if (label === name) {
        return true;
      }
      if (this.stripDurationSuffix(label) === name) {
        return true;
      }
    }
    return false;
  }

  /**
   * Pack / migrated custom scenes keep the locale they were created in.
   * If the stored name matches a built-in scene title, show the current locale.
   */
  localizeStoredSceneName(name: string, locale: string): string {
    const raw = name.trim();
    if (!raw) {
      return '';
    }
    const base = this.stripDurationSuffix(raw);
    for (let i = 0; i < this.scenes.length; i++) {
      const scene = this.scenes[i];
      if (this.matchesCatalogName(scene, raw) || this.matchesCatalogName(scene, base)) {
        const title = this.t(locale, scene.titleKey);
        if (title.length > 0 && title !== scene.titleKey) {
          return title;
        }
      }
    }
    return base.length > 0 ? base : raw;
  }
}
