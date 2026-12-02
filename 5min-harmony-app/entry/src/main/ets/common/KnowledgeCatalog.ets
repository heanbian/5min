import { util } from '@kit.ArkTS';
import { common } from '@kit.AbilityKit';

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

export class KnowledgeCatalog {
  groups: KnowledgeGroup[] = [];
  private articles: Map<string, KnowledgeArticle> = new Map();
  private static cached: KnowledgeCatalog | null = null;

  static async load(context: common.UIAbilityContext): Promise<KnowledgeCatalog> {
    if (KnowledgeCatalog.cached) {
      return KnowledgeCatalog.cached;
    }
    const cat = new KnowledgeCatalog();
    const text = await KnowledgeCatalog.readRaw(context, 'shared/knowledge-catalog.json');
    const root: Record<string, Object> = JSON.parse(text);
    cat.groups = root['groups'] as KnowledgeGroup[];
    const articlesObj = root['articles'] as Record<string, Object>;
    const slugs = Object.keys(articlesObj);
    for (let i = 0; i < slugs.length; i++) {
      const slug = slugs[i];
      cat.articles.set(slug, articlesObj[slug] as KnowledgeArticle);
    }
    KnowledgeCatalog.cached = cat;
    return cat;
  }

  private static async readRaw(context: common.UIAbilityContext, path: string): Promise<string> {
    const buf = await context.resourceManager.getRawFileContent(path);
    const decoder = util.TextDecoder.create('utf-8', { ignoreBOM: true });
    return decoder.decodeToString(buf);
  }

  listGroups(): KnowledgeGroup[] {
    return this.groups.slice();
  }

  getArticle(slug: string): KnowledgeArticle | null {
    const id = slug ? slug : '';
    if (!id || !this.articles.has(id)) {
      return null;
    }
    return this.articles.get(id) as KnowledgeArticle;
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
      const iter = this.articles.keys();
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