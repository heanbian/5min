import { SharedCatalog } from './SharedCatalog';
import { isAppLocale, normalizeAppLocale } from './AppLocales';

export function resolveLocale(catalog: SharedCatalog, tag: string, systemTags: string[]): string {
  const direct = matchSupported(catalog, tag);
  if (direct) {
    return direct;
  }
  for (let i = 0; i < systemTags.length; i++) {
    const hit = matchSupported(catalog, systemTags[i]);
    if (hit) {
      return hit;
    }
  }
  return normalizeAppLocale(catalog.defaultLocale, 'zh-CN');
}

function matchSupported(catalog: SharedCatalog, tag: string): string | null {
  const matched = matchTag(catalog, tag);
  if (matched) {
    return normalizeAppLocale(matched, catalog.defaultLocale);
  }
  if (!tag) {
    return null;
  }
  const migrated = normalizeAppLocale(tag, '');
  if (migrated.length > 0 && isAppLocale(migrated) && catalog.localeCodes.indexOf(migrated) >= 0) {
    return migrated;
  }
  return null;
}

function matchTag(catalog: SharedCatalog, tag: string): string | null {
  if (!tag) {
    return null;
  }
  const lower = tag.trim().replace('_', '-');
  if (catalog.localeCodes.indexOf(lower) >= 0) {
    return lower;
  }
  const parts = lower.split('-');
  const base = parts[0].toLowerCase();
  const region = parts.length > 1 ? parts[1].toUpperCase() : '';
  if (base === 'zh') {
    if (region === 'TW' || region === 'HK' || region === 'MO' || lower.indexOf('hant') >= 0) {
      return 'zh-TW';
    }
    return 'zh-CN';
  }
  if (catalog.localeCodes.indexOf(base) >= 0) {
    return base;
  }
  return null;
}
