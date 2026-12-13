import { common } from '@kit.AbilityKit';
import { router } from '@kit.ArkUI';
import { SharedCatalog } from '../common/SharedCatalog';
import { KnowledgeCatalog, KnowledgeGroup, KnowledgeArticle } from '../common/KnowledgeCatalog';
import { FiveMinDimens, FiveMinFont } from '../common/FiveMinDimens';
import { HarmonyChrome } from '../common/HarmonyChrome';
import { resolveLocale } from '../common/I18n';
import { i18n } from '@kit.LocalizationKit';

class KnowledgeArticleRow {
  slug: string = '';
  title: string = '';

  constructor(slug: string, title: string) {
    this.slug = slug;
    this.title = title;
  }
}

class KnowledgeGroupView {
  id: string = '';
  title: string = '';
  articles: KnowledgeArticleRow[] = [];

  constructor(id: string, title: string, articles: KnowledgeArticleRow[]) {
    this.id = id;
    this.title = title;
    this.articles = articles;
  }
}

@Entry
@Component
struct KnowledgeList {
  @StorageLink('appLocale') locale: string = 'zh-CN';
  @State ready: boolean = false;
  @State intro: string = '';
  @State footnote: string = '';
  @State groups: KnowledgeGroupView[] = [];

  private catalog: SharedCatalog = new SharedCatalog();
  private knowledge: KnowledgeCatalog = new KnowledgeCatalog();
  private context: common.UIAbilityContext | null = null;

  aboutToAppear(): void {
    const host = this.getUIContext().getHostContext();
    this.context = host ? host as common.UIAbilityContext : null;
    this.bootstrap();
  }

  async bootstrap(): Promise<void> {
    if (!this.context) {
      return;
    }
    this.catalog = await SharedCatalog.load(this.context);
    this.knowledge = await KnowledgeCatalog.load(this.context);
    if (!this.locale) {
      const systemTags: string[] = [];
      try {
        systemTags.push(i18n.System.getSystemLanguage());
      } catch (_) {
      }
      this.locale = resolveLocale(this.catalog, '', systemTags);
    }
    this.refresh();
    this.ready = true;
  }

  t(key: string, vars?: Record<string, string>): string {
    return this.catalog.t(this.locale, key, vars);
  }

  refresh(): void {
    this.intro = this.t('knowledgeIntro');
    this.footnote = this.t('footnote');
    const rawGroups = this.knowledge.listGroups();
    const views: KnowledgeGroupView[] = [];
    for (let i = 0; i < rawGroups.length; i++) {
      const group: KnowledgeGroup = rawGroups[i];
      const rows: KnowledgeArticleRow[] = [];
      for (let j = 0; j < group.slugs.length; j++) {
        const slug = group.slugs[j];
        const article: KnowledgeArticle | null = this.knowledge.getArticle(slug, this.locale);
        if (article) {
          rows.push(new KnowledgeArticleRow(article.slug, this.t(article.titleKey)));
        }
      }
      views.push(new KnowledgeGroupView(group.id, this.t(group.titleKey), rows));
    }
    this.groups = views;
  }

  openArticle(slug: string): void {
    if (!slug) {
      return;
    }
    router.pushUrl({
      url: 'ui/KnowledgeDetail',
      params: { slug: slug }
    });
  }

  goBack(): void {
    router.back();
  }

  build() {
    Column() {
      Row() {
        Button() {
          SymbolGlyph($r('sys.symbol.chevron_left'))
            .fontSize(20)
            .fontColor([$r('app.color.ink')])
        }
        .type(ButtonType.Circle)
        .width(40)
        .height(40)
        .backgroundColor(Color.Transparent)
        .onClick(() => this.goBack())
        Text(this.ready ? this.t('knowledgeTitle') : '…')
          .fontSize(18)
          .fontFamily(FiveMinFont.semiBold)
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.ink'))
          .layoutWeight(1)
          .textAlign(TextAlign.Center)
        Row().width(40)
      }
      .width('100%')
      .height(FiveMinDimens.headerH)
      .padding({ left: 8, right: 8 })
      .alignItems(VerticalAlign.Center)
      .backgroundColor(FiveMinDimens.headerBg)
      .border({ width: { bottom: 1 }, color: FiveMinDimens.headerLine })

      if (!this.ready) {
        Text('…')
          .fontColor($r('app.color.muted'))
          .margin({ top: 24 })
          .width('100%')
          .textAlign(TextAlign.Center)
      } else {
        Scroll() {
          Column({ space: FiveMinDimens.listSectionGap }) {
            if (this.intro.length > 0) {
              Text(this.intro)
                .fontSize(14)
                .fontColor($r('app.color.muted'))
                .width('100%')
                .lineHeight(21)
                .padding({ left: 4, right: 4 })
            }

            ForEach(this.groups, (group: KnowledgeGroupView) => {
              Column({ space: 8 }) {
                Text(group.title)
                  .fontSize(13)
                  .fontWeight(FontWeight.Medium)
                  .fontColor($r('app.color.muted'))
                  .width('100%')
                  .padding({ left: 4 })

                Column({ space: 0 }) {
                  ForEach(group.articles, (row: KnowledgeArticleRow) => {
                    Column() {
                      Row() {
                        Text(row.title)
                          .fontSize(15)
                          .fontColor($r('app.color.ink'))
                          .layoutWeight(1)
                          .maxLines(2)
                          .textOverflow({ overflow: TextOverflow.Ellipsis })
                        SymbolGlyph($r('sys.symbol.chevron_right'))
                          .fontSize(16)
                          .fontColor([$r('app.color.muted')])
                      }
                      .width('100%')
                      .height(FiveMinDimens.controlH)
                      .padding({ left: FiveMinDimens.padBody, right: FiveMinDimens.padBody })
                      .onClick(() => this.openArticle(row.slug))
                      if (row.slug !== group.articles[group.articles.length - 1].slug) {
                        Divider().color($r('app.color.line')).margin({ left: FiveMinDimens.padBody })
                      }
                    }
                    .width('100%')
                  }, (row: KnowledgeArticleRow) => `${group.id}-${row.slug}`)
                }
                .width('100%')
                .backgroundColor(HarmonyChrome.cardSurface)
                .border({ width: 1, color: FiveMinDimens.cardBorder })
                .borderRadius(FiveMinDimens.radiusCard)
                .clip(true)
              }
              .width('100%')
            }, (group: KnowledgeGroupView) => group.id)

            Text(this.footnote)
              .fontSize(12)
              .fontColor($r('app.color.muted'))
              .width('100%')
              .lineHeight(18)
              .padding({ left: 4, right: 4, top: 4, bottom: 24 })
          }
          .width('100%')
          .padding({
            left: FiveMinDimens.padBody,
            right: FiveMinDimens.padBody,
            top: FiveMinDimens.padBody
          })
        }
        .layoutWeight(1)
        .width('100%')
        .align(Alignment.TopStart)
        .scrollBar(BarState.Off)
        .edgeEffect(EdgeEffect.Spring)
      }
    }
    .width('100%')
    .height('100%')
    .justifyContent(FlexAlign.Start)
    .linearGradient({
      angle: 180,
      colors: [[$r('app.color.bg'), 0], [$r('app.color.bg2'), 0.48], [$r('app.color.bg_bottom'), 1]]
    })
  }
}