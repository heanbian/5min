import { common } from '@kit.AbilityKit';
import { router } from '@kit.ArkUI';
import { SharedCatalog } from '../common/SharedCatalog';
import { KnowledgeCatalog, KnowledgeGroup, KnowledgeArticle } from '../common/KnowledgeCatalog';
import { FiveMinDimens, FiveMinFont, FiveMinType } from '../common/FiveMinDimens';
import { FiveMinSectionTitle } from './FiveMinUi';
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
          SymbolGlyph(this.locale.indexOf('ar') === 0 ? $r('sys.symbol.chevron_right') : $r('sys.symbol.chevron_left'))
            .fontSize(FiveMinType.pageTitle)
            .fontColor([$r('app.color.ink')])
        }
        .type(ButtonType.Circle)
        .width(FiveMinDimens.iconTap)
        .height(FiveMinDimens.iconTap)
        .backgroundColor(Color.Transparent)
        .onClick(() => this.goBack())
        Text(this.ready ? this.t('knowledgeTitle') : '…')
          .fontSize(FiveMinType.sheetTitle)
          .fontFamily(FiveMinFont.semiBold)
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.ink'))
          .layoutWeight(1)
          .textAlign(TextAlign.Center)
        Row().width(FiveMinDimens.iconTap)
      }
      .width('100%')
      .height(FiveMinDimens.headerH)
      .padding({ left: FiveMinDimens.padX, right: FiveMinDimens.padX })
      .alignItems(VerticalAlign.Center)
      .backgroundColor($r('app.color.header_bg'))
      .border({ width: { bottom: 1 }, color: $r('app.color.header_line') })
      .direction(this.locale.indexOf('ar') === 0 ? Direction.Rtl : Direction.Ltr)

      if (!this.ready) {
        Text('…')
          .fontColor($r('app.color.muted'))
          .margin({ top: FiveMinDimens.spaceMd })
          .width('100%')
          .textAlign(TextAlign.Center)
      } else {
        Scroll() {
          Column({ space: FiveMinDimens.listSectionGap }) {
            if (this.intro.length > 0) {
              Text(this.intro)
                .fontSize(FiveMinType.body)
                .fontColor($r('app.color.muted'))
                .width('100%')
                .lineHeight(22)
                .padding({ left: FiveMinDimens.spaceTiny, right: FiveMinDimens.spaceTiny })
            }

            ForEach(this.groups, (group: KnowledgeGroupView) => {
              Column({ space: FiveMinDimens.spaceXs }) {
                FiveMinSectionTitle({ title: group.title })

                Column({ space: 0 }) {
                  ForEach(group.articles, (row: KnowledgeArticleRow) => {
                    Column() {
                      Row() {
                        Text(row.title)
                          .fontSize(FiveMinType.listTitle)
                          .fontFamily(FiveMinFont.medium)
                          .fontColor($r('app.color.ink'))
                          .layoutWeight(1)
                          .maxLines(2)
                          .textOverflow({ overflow: TextOverflow.Ellipsis })
                          .textAlign(TextAlign.Start)
                        SymbolGlyph(this.locale.indexOf('ar') === 0 ? $r('sys.symbol.chevron_left') : $r('sys.symbol.chevron_right'))
                          .fontSize(FiveMinType.bodyLg)
                          .fontColor([$r('app.color.muted')])
                      }
                      .width('100%')
                      .height(FiveMinDimens.controlH)
                      .padding({ left: FiveMinDimens.padBody, right: FiveMinDimens.padBody })
                      .direction(this.locale.indexOf('ar') === 0 ? Direction.Rtl : Direction.Ltr)
                      .onClick(() => this.openArticle(row.slug))
                      if (row.slug !== group.articles[group.articles.length - 1].slug) {
                        Divider().color($r('app.color.line')).margin(this.locale.indexOf('ar') === 0 ?
                          { right: FiveMinDimens.padBody } : { left: FiveMinDimens.padBody })
                      }
                    }
                    .width('100%')
                  }, (row: KnowledgeArticleRow) => `${this.locale}|${group.id}-${row.slug}`)
                }
                .width('100%')
                .backgroundColor($r('app.color.card_surface'))
                .border({ width: 1, color: $r('app.color.card_border') })
                .borderRadius(FiveMinDimens.radiusCard)
                .clip(true)
              }
              .width('100%')
            }, (group: KnowledgeGroupView) => `${this.locale}|${group.id}`)

            Text(this.footnote)
              .fontSize(FiveMinType.caption)
              .fontColor($r('app.color.muted'))
              .width('100%')
              .lineHeight(18)
              .padding({ left: FiveMinDimens.spaceTiny, right: FiveMinDimens.spaceTiny, top: FiveMinDimens.spaceTiny, bottom: FiveMinDimens.spaceLg })
          }
          .width('100%')
          .padding({
            left: FiveMinDimens.padX,
            right: FiveMinDimens.padX,
            top: FiveMinDimens.padBody,
            bottom: FiveMinDimens.sheetSafeBottom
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
    .direction(this.locale.indexOf('ar') === 0 ? Direction.Rtl : Direction.Ltr)
    .linearGradient({
      angle: 180,
      colors: [[$r('app.color.bg'), 0], [$r('app.color.bg2'), 0.48], [$r('app.color.bg_bottom'), 1]]
    })
  }
}