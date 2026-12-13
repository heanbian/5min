import { util } from '@kit.ArkTS';
import { common } from '@kit.AbilityKit';
import { AppStorage } from '@kit.ArkUI';
import { normalizeAppLocale } from './AppLocales';

export interface KnowledgeSection {
  heading: string;
  paragraphs: string[];
}

export interface KnowledgeArticle {
  slug: string;
  titleKey: string;
  lede: string;
  sections: KnowledgeSection[];
}

export interface KnowledgeGroup {
  id: string;
  titleKey: string;
  slugs: string[];
}

/**
 * Native knowledge catalog from rawfile/shared/knowledge-catalog.json
 * (+ .en for non-Chinese). Groups (including `stories`) come from JSON.
 */
export class KnowledgeCatalog {
  groups: KnowledgeGroup[] = [];
  private articlesZh: Map<string, KnowledgeArticle> = new Map();
  private articlesEn: Map<string, KnowledgeArticle> = new Map();
  private static cached: KnowledgeCatalog | null = null;

  static async load(context: common.UIAbilityContext): Promise<KnowledgeCatalog> {
    if (KnowledgeCatalog.cached) {
      return KnowledgeCatalog.cached;
    }
    const cat = new KnowledgeCatalog();
    const zhText = await KnowledgeCatalog.readRaw(context, 'shared/knowledge-catalog.json');
    const zhRoot: Record<string, Object> = JSON.parse(zhText);
    cat.groups = zhRoot['groups'] as KnowledgeGroup[];
    KnowledgeCatalog.fillArticles(cat.articlesZh, zhRoot['articles'] as Record<string, Object>);
    try {
      const enText = await KnowledgeCatalog.readRaw(context, 'shared/knowledge-catalog.en.json');
      const enRoot: Record<string, Object> = JSON.parse(enText);
      KnowledgeCatalog.fillArticles(cat.articlesEn, enRoot['articles'] as Record<string, Object>);
    } catch (_) {
      cat.articlesEn = cat.articlesZh;
    }
    KnowledgeCatalog.cached = cat;
    return cat;
  }

  private static fillArticles(target: Map<string, KnowledgeArticle>, articlesObj: Record<string, Object>): void {
    const slugs = Object.keys(articlesObj);
    for (let i = 0; i < slugs.length; i++) {
      const slug = slugs[i];
      target.set(slug, articlesObj[slug] as KnowledgeArticle);
    }
  }

  private static async readRaw(context: common.UIAbilityContext, path: string): Promise<string> {
    const buf = await context.resourceManager.getRawFileContent(path);
    const decoder = util.TextDecoder.create('utf-8', { ignoreBOM: true });
    return decoder.decodeToString(buf);
  }

  listGroups(): KnowledgeGroup[] {
    return this.groups.slice();
  }

  private articlesForLocale(): Map<string, KnowledgeArticle> {
    let raw = '';
    try {
      const stored = AppStorage.get('appLocale');
      if (typeof stored === 'string') {
        raw = stored as string;
      }
    } catch (_) {
      raw = '';
    }
    const code = normalizeAppLocale(raw || 'zh-CN');
    if (code.indexOf('zh') === 0) {
      return this.articlesZh.size > 0 ? this.articlesZh : this.articlesEn;
    }
    return this.articlesEn.size > 0 ? this.articlesEn : this.articlesZh;
  }

  getArticle(slug: string): KnowledgeArticle | null {
    const id = slug ? slug : '';
    const pack = this.articlesForLocale();
    if (!id || !pack.has(id)) {
      return null;
    }
    return pack.get(id) as KnowledgeArticle;
  }

  relatedSlugs(slug: string, limit: number = 3): string[] {
    const article = this.getArticle(slug);
    if (!article) {
      return [];
    }
    let pool: string[] = [];
  outer:
    for (let i = 0; i < this.groups.length; i++) {
      const group = this.groups[i];
      for (let j = 0; j < group.slugs.length; j++) {
        if (group.slugs[j] === article.slug) {
          for (let k = 0; k < group.slugs.length; k++) {
            const s = group.slugs[k];
            if (s !== article.slug) {
              pool.push(s);
            }
          }
          break outer;
        }
      }
    }
    if (pool.length === 0) {
      const pack = this.articlesForLocale();
      const iter = pack.keys();
      let next = iter.next();
      while (!next.done) {
        const key = next.value as string;
        if (key !== article.slug) {
          pool.push(key);
        }
        next = iter.next();
      }
    }
    const cap = Math.max(0, limit);
    return pool.slice(0, cap);
  }
}
