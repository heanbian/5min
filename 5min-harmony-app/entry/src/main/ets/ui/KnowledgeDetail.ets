import { common } from '@kit.AbilityKit';
import { router } from '@kit.ArkUI';
import { SharedCatalog } from '../common/SharedCatalog';
import { KnowledgeCatalog, KnowledgeArticle, KnowledgeSection } from '../common/KnowledgeCatalog';
import { FiveMinDimens, FiveMinFont, FiveMinType } from '../common/FiveMinDimens';
import { FiveMinSectionTitle } from './FiveMinUi';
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
          SymbolGlyph(this.locale.indexOf('ar') === 0 ? $r('sys.symbol.chevron_right') : $r('sys.symbol.chevron_left'))
            .fontSize(FiveMinType.pageTitle)
            .fontColor([$r('app.color.ink')])
        }
        .type(ButtonType.Circle)
        .width(FiveMinDimens.iconTap)
        .height(FiveMinDimens.iconTap)
        .backgroundColor(Color.Transparent)
        .onClick(() => this.goBack())
        Text(this.ready ? this.title : '…')
          .fontSize(FiveMinType.sheetTitle)
          .fontFamily(FiveMinFont.semiBold)
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.ink'))
          .layoutWeight(1)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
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
            Column({ space: FiveMinDimens.spaceSm }) {
              Text(this.title)
                .fontSize(FiveMinType.articleTitle)
                .fontFamily(FiveMinFont.semiBold)
                .fontWeight(FontWeight.Medium)
                .fontColor($r('app.color.ink'))
                .width('100%')
                .lineHeight(30)
              if (this.lede.length > 0) {
                Text(this.lede)
                  .fontSize(FiveMinType.bodyLg)
                  .fontColor($r('app.color.muted'))
                  .width('100%')
                  .lineHeight(24)
              }
              ForEach(this.sections, (sec: SectionView) => {
                Column({ space: FiveMinDimens.spaceXs }) {
                  if (sec.heading.length > 0) {
                    Text(sec.heading)
                      .fontSize(FiveMinType.bodyLg)
                      .fontFamily(FiveMinFont.semiBold)
                      .fontWeight(FontWeight.Medium)
                      .fontColor($r('app.color.ink'))
                      .width('100%')
                      .lineHeight(24)
                  }
                  ForEach(sec.paragraphs, (para: string) => {
                    Text(para)
                      .fontSize(FiveMinType.bodyLg)
                      .fontColor($r('app.color.ink'))
                      .width('100%')
                      .lineHeight(24)
                  }, (para: string) => `${this.locale}|${sec.heading}-${para.length}`)
                }
                .width('100%')
                .alignItems(HorizontalAlign.Start)
              }, (sec: SectionView) => `${this.locale}|${sec.heading}`)

              Text(this.footnote)
                .fontSize(FiveMinType.caption)
                .fontColor($r('app.color.muted'))
                .width('100%')
                .lineHeight(18)
            }
            .width('100%')
            .padding(FiveMinDimens.padBody)
            .alignItems(HorizontalAlign.Start)
            .backgroundColor($r('app.color.card_surface'))
            .border({ width: 1, color: $r('app.color.card_border') })
            .borderRadius(FiveMinDimens.radiusCard)

            if (this.related.length > 0) {
              Column({ space: FiveMinDimens.spaceXs }) {
                FiveMinSectionTitle({ title: this.relatedTitle })

                Column({ space: 0 }) {
                  ForEach(this.related, (row: RelatedRow) => {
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
                      .onClick(() => this.openRelated(row.slug))
                      if (row.slug !== this.related[this.related.length - 1].slug) {
                        Divider().color($r('app.color.line')).margin(this.locale.indexOf('ar') === 0 ?
                          { right: FiveMinDimens.padBody } : { left: FiveMinDimens.padBody })
                      }
                    }
                    .width('100%')
                  }, (row: RelatedRow) => `${this.locale}|${row.slug}`)
                }
                .width('100%')
                .backgroundColor($r('app.color.card_surface'))
                .border({ width: 1, color: $r('app.color.card_border') })
                .borderRadius(FiveMinDimens.radiusCard)
                .clip(true)
              }
              .width('100%')
            }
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