import { common } from '@kit.AbilityKit';
import { router } from '@kit.ArkUI';
import { SharedCatalog } from '../common/SharedCatalog';
import { KnowledgeCatalog, KnowledgeArticle, KnowledgeSection } from '../common/KnowledgeCatalog';
import { FiveMinDimens, FiveMinFont } from '../common/FiveMinDimens';
import { HarmonyChrome } from '../common/HarmonyChrome';
import { resolveLocale } from '../common/I18n';
import { i18n } from '@kit.LocalizationKit';

class RelatedRow {
  slug: string = '';
  title: string = '';

  constructor(slug: string, title: string) {
    this.slug = slug;
    this.title = title;
  }
}

class SectionView {
  heading: string = '';
  paragraphs: string[] = [];

  constructor(heading: string, paragraphs: string[]) {
    this.heading = heading;
    this.paragraphs = paragraphs;
  }
}

@Entry
@Component
struct KnowledgeDetail {
  @StorageLink('appLocale') locale: string = 'zh-CN';
  @State ready: boolean = false;
  @State title: string = '';
  @State lede: string = '';
  @State sections: SectionView[] = [];
  @State footnote: string = '';
  @State relatedTitle: string = '';
  @State related: RelatedRow[] = [];

  private slug: string = '';
  private catalog: SharedCatalog = new SharedCatalog();
  private knowledge: KnowledgeCatalog = new KnowledgeCatalog();
  private context: common.UIAbilityContext | null = null;

  aboutToAppear(): void {
    const host = this.getUIContext().getHostContext();
    this.context = host ? host as common.UIAbilityContext : null;
    const params = router.getParams() as Record<string, Object>;
    const raw = params ? params['slug'] : undefined;
    this.slug = raw !== undefined ? String(raw) : '';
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
    const article: KnowledgeArticle | null = this.knowledge.getArticle(this.slug, this.locale);
    if (!article) {
      try {
        this.getUIContext().getPromptAction().showToast({
          message: this.t('docNotFound'),
          duration: 2000
        });
      } catch (_) {
      }
      router.back();
      return;
    }
    this.title = this.t(article.titleKey);
    this.lede = article.lede ? article.lede : '';
    const secViews: SectionView[] = [];
    const secs: KnowledgeSection[] = article.sections ? article.sections : [];
    for (let i = 0; i < secs.length; i++) {
      const sec = secs[i];
      const paras = sec.paragraphs ? sec.paragraphs.slice() : [];
      secViews.push(new SectionView(sec.heading ? sec.heading : '', paras));
    }
    this.sections = secViews;
    this.footnote = this.t('footnote');
    this.relatedTitle = this.t('knowledgeRelated');
    const relSlugs = this.knowledge.relatedSlugs(article.slug, this.locale, 3);
    const relRows: RelatedRow[] = [];
    for (let i = 0; i < relSlugs.length; i++) {
      const rel = this.knowledge.getArticle(relSlugs[i], this.locale);
      if (rel) {
        relRows.push(new RelatedRow(rel.slug, this.t(rel.titleKey)));
      }
    }
    this.related = relRows;
  }

  openRelated(slug: string): void {
    if (!slug) {
      return;
    }
    router.replaceUrl({
      url: 'ui/KnowledgeDetail',
      params: { slug: slug }
    });
    this.slug = slug;
    this.ready = false;
    this.refresh();
    this.ready = true;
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
        Text(this.ready ? this.title : '…')
          .fontSize(17)
          .fontFamily(FiveMinFont.semiBold)
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.ink'))
          .layoutWeight(1)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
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
            Column({ space: 14 }) {
              Text(this.title)
                .fontSize(22)
                .fontFamily(FiveMinFont.semiBold)
                .fontWeight(FontWeight.Medium)
                .fontColor($r('app.color.ink'))
                .width('100%')
                .lineHeight(30)
              if (this.lede.length > 0) {
                Text(this.lede)
                  .fontSize(15)
                  .fontColor($r('app.color.muted'))
                  .width('100%')
                  .lineHeight(24)
              }
              ForEach(this.sections, (sec: SectionView) => {
                Column({ space: 10 }) {
                  if (sec.heading.length > 0) {
                    Text(sec.heading)
                      .fontSize(16)
                      .fontFamily(FiveMinFont.semiBold)
                      .fontWeight(FontWeight.Medium)
                      .fontColor($r('app.color.ink'))
                      .width('100%')
                      .lineHeight(24)
                  }
                  ForEach(sec.paragraphs, (para: string) => {
                    Text(para)
                      .fontSize(15)
                      .fontColor($r('app.color.ink'))
                      .width('100%')
                      .lineHeight(24)
                  }, (para: string) => `${sec.heading}-${para.length}`)
                }
                .width('100%')
                .alignItems(HorizontalAlign.Start)
              }, (sec: SectionView) => sec.heading)

              Text(this.footnote)
                .fontSize(12)
                .fontColor($r('app.color.muted'))
                .width('100%')
                .lineHeight(18)
            }
            .width('100%')
            .padding(FiveMinDimens.padBody)
            .alignItems(HorizontalAlign.Start)
            .backgroundColor(HarmonyChrome.cardSurface)
            .border({ width: 1, color: FiveMinDimens.cardBorder })
            .borderRadius(FiveMinDimens.radiusCard)

            if (this.related.length > 0) {
              Column({ space: 8 }) {
                Text(this.relatedTitle)
                  .fontSize(13)
                  .fontWeight(FontWeight.Medium)
                  .fontColor($r('app.color.muted'))
                  .width('100%')
                  .padding({ left: 4 })

                Column({ space: 0 }) {
                  ForEach(this.related, (row: RelatedRow) => {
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
                      .onClick(() => this.openRelated(row.slug))
                      if (row.slug !== this.related[this.related.length - 1].slug) {
                        Divider().color($r('app.color.line')).margin({ left: FiveMinDimens.padBody })
                      }
                    }
                    .width('100%')
                  }, (row: RelatedRow) => row.slug)
                }
                .width('100%')
                .backgroundColor(HarmonyChrome.cardSurface)
                .border({ width: 1, color: FiveMinDimens.cardBorder })
                .borderRadius(FiveMinDimens.radiusCard)
                .clip(true)
              }
              .width('100%')
            }
          }
          .width('100%')
          .padding({
            left: FiveMinDimens.padBody,
            right: FiveMinDimens.padBody,
            top: FiveMinDimens.padBody,
            bottom: 28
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