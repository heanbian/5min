import { common } from '@kit.AbilityKit';
import { promptAction } from '@kit.ArkUI';
import { pasteboard } from '@kit.BasicServicesKit';
import { SharedCatalog, SceneItem } from '../common/SharedCatalog';
import { PrefsStore, CustomScene } from '../common/PrefsStore';
import { HistoryStore, HistoryItem, SyncSession, HISTORY_DAYS } from '../common/HistoryStore';
import { CloudSync } from '../common/CloudSync';
import { insightMinutes } from '../common/P0Features';
import {
  WeekInsight,
  weekInsight,
  canRecoverStreakToday,
  milestoneForStreak,
  nextMilestone
} from '../common/RetentionFeatures';
import { WeeklyShareCard } from '../common/WeeklyShareCard';
import { resolveLocale } from '../common/I18n';
import { FiveMinDimens, FiveMinFont, FiveMinType } from '../common/FiveMinDimens';
import { HarmonyChrome, HarmonySheetHandle, HarmonySheetRadius } from '../common/HarmonyChrome';
import { FiveMinPickRow, FiveMinSectionTitle, FiveMinSheetClose } from './FiveMinUi';
import { i18n } from '@kit.LocalizationKit';

/** One list row: scene / duration / time on separate lines. */
class HistoryRowView {
  key: string = '';
  id: number = 0;
  sceneLine: string = '';
  durationLine: string = '';
  timeLine: string = '';
}

class FilterOption {
  id: string = '';
  label: string = '';

  constructor(id: string, label: string) {
    this.id = id;
    this.label = label;
  }
}

@Component
export struct RecordsTab {
  @StorageLink('appLocale') @Watch('onLocaleChange') locale: string = 'zh-CN';
  @StorageLink('appTabIndex') @Watch('onAppTab') appTab: number = 1;
  @Watch('onEpoch') @Prop epoch: number = 0;
  @State ready: boolean = false;
  @State historyRows: HistoryRowView[] = [];
  @State periodCount: number = 0;
  @State periodMins: number = 0;
  @State streakDays: number = 0;
  @State uiTick: number = 0;
  @State filterSceneId: string = '';
  @State filterLabel: string = '';
  @State filterOptions: FilterOption[] = [];
  @State showFilter: boolean = false;
  @State showOvertimeInsight: boolean = true;
  @State overtimeInsightLine: string = '';
  @State overtimeInsightNote: string = '';
  @State streakRecoverHint: string = '';
  @State streakMilestoneLine: string = '';
  @State weekInsightTitle: string = '';
  @State weekInsightLine: string = '';
  @State showWeekInsight: boolean = true;
  @State weekInsightEmpty: boolean = false;

  private catalog: SharedCatalog = new SharedCatalog();
  private prefs: PrefsStore = new PrefsStore();
  private history: HistoryStore = new HistoryStore();
  private cloud: CloudSync | null = null;
  private scenes: SceneItem[] = [];
  private customScenes: CustomScene[] = [];
  private context: common.UIAbilityContext | null = null;
  private recScroller: Scroller = new Scroller();

  aboutToAppear(): void {
    // ArkTS forbids `instanceof` on namespace types; cast host Context instead.
    const host = this.getUIContext().getHostContext();
    this.context = host ? host as common.UIAbilityContext : null;
    this.bootstrap();
    this.setFilterOpen(false);
  }

  private setFilterOpen(open: boolean): void {
    this.showFilter = open;
    AppStorage.setOrCreate('sheetRecordsOpen', open);
  }

  onEpoch(): void {
    if (this.ready) {
      this.reload();
    }
  }

  onAppTab(): void {
    if (this.appTab !== 0) {
      this.setFilterOpen(false);
      return;
    }
    // Hidden tabs can miss locale Watch; refresh baked history rows on show.
    if (this.ready) {
      this.reload();
      try {
        this.recScroller.scrollEdge(Edge.Top);
      } catch (_) {
      }
    }
  }

  onLocaleChange(): void {
    if (this.ready) {
      this.reload();
      this.uiTick = this.uiTick + 1;
    }
  }

  async bootstrap(): Promise<void> {
    if (!this.context) {
      return;
    }
    await this.prefs.init(this.context);
    await this.history.init(this.context);
    this.cloud = new CloudSync(this.prefs, this.history);
    this.catalog = await SharedCatalog.load(this.context);
    this.scenes = this.catalog.scenes;
    if (!this.locale) {
      const saved = await this.prefs.getLocale();
      const systemTags: string[] = [];
      try {
        systemTags.push(i18n.System.getSystemLanguage());
      } catch (_) {
      }
      this.locale = resolveLocale(this.catalog, saved, systemTags);
    }
    await this.reload();
    this.ready = true;
  }

  /** Called by parent when tab becomes visible. */
  async reload(): Promise<void> {
    this.customScenes = await this.prefs.getCustomScenes();
    await this.buildFilterOptions();
    const hist = await this.history.getHistory(this.filterSceneId);
    this.historyRows = this.formatHistory(hist);
    // One history pass for period + streak (avoid 2–3 full reloads).
    const allHist = await this.history.getHistory();
    const summary = await this.history.shareSummaryValues();
    this.periodCount = summary[0];
    this.periodMins = summary[1];
    this.streakDays = summary[2];
    this.filterLabel = this.currentFilterLabel();
    this.refreshRetentionLines(allHist);
    this.showOvertimeInsight = await this.prefs.getShowOvertimeInsight();
    const ot = await this.prefs.readOvertimeStats();
    if (ot.count > 0) {
      const vars: Record<string, string> = {};
      vars['count'] = `${ot.count}`;
      vars['mins'] = `${insightMinutes(ot.ms)}`;
      this.overtimeInsightLine = this.t('overtimeInsightLine', vars);
      this.overtimeInsightNote = this.t('overtimeInsightTip');
    } else {
      this.overtimeInsightLine = this.t('overtimeInsightEmpty');
      this.overtimeInsightNote = this.t('overtimeInsightHint');
    }
  }

  private refreshRetentionLines(list: HistoryItem[]): void {
    const streak = this.streakDays;
    const milestone = milestoneForStreak(streak);
    if (streak <= 0 && canRecoverStreakToday(list)) {
      this.streakRecoverHint = this.t('streakRecoverHint');
    } else {
      this.streakRecoverHint = '';
    }
    if (streak > 0 && milestone > 0 && streak === milestone) {
      const hitVars: Record<string, string> = {};
      hitVars['n'] = `${streak}`;
      this.streakMilestoneLine = this.t('streakMilestoneHit', hitVars);
    } else {
      const next = nextMilestone(streak);
      if (next > 0 && streak > 0) {
        const nextVars: Record<string, string> = {};
        nextVars['n'] = `${next}`;
        this.streakMilestoneLine = this.t('streakMilestoneNext', nextVars);
      } else {
        this.streakMilestoneLine = '';
      }
    }

    const week: WeekInsight = weekInsight(list);
    this.showWeekInsight = true;
    this.weekInsightTitle = this.t('weekInsightTitle');
    if (week.thisCount <= 0 && week.lastCount <= 0) {
      this.weekInsightEmpty = true;
      this.weekInsightLine = this.t('weekInsightEmpty');
      return;
    }
    this.weekInsightEmpty = false;
    const lineVars: Record<string, string> = {};
    lineVars['this'] = `${week.thisCount}`;
    lineVars['last'] = `${week.lastCount}`;
    let line = this.t('weekInsightLine', lineVars);
    if (week.delta > 0) {
      const up: Record<string, string> = {};
      up['n'] = `${week.delta}`;
      line = `${line} · ${this.t('weekInsightUp', up)}`;
    } else if (week.delta < 0) {
      const down: Record<string, string> = {};
      down['n'] = `${-week.delta}`;
      line = `${line} · ${this.t('weekInsightDown', down)}`;
    } else if (week.lastCount > 0) {
      line = `${line} · ${this.t('weekInsightFlat')}`;
    }
    this.weekInsightLine = line;
  }

  private streakLine(): string {
    if (this.streakDays > 0) {
      const vars: Record<string, string> = {};
      vars['n'] = `${this.streakDays}`;
      if (this.streakDays === 1) {
        const one = this.t('streakDaysOne');
        if (one.length > 0 && one !== 'streakDaysOne') {
          return this.t('streakDaysOne', vars);
        }
      }
      return this.t('streakDays', vars);
    }
    if (this.streakRecoverHint.length > 0) {
      return this.streakRecoverHint;
    }
    return this.t('streakNone');
  }

  async shareSummary(): Promise<void> {
    const prompt = this.getUIContext().getPromptAction();
    if (!this.context) {
      try {
        prompt.showToast({ message: this.t('shareFailed'), duration: 2000 });
      } catch (_) {
      }
      return;
    }
    try {
      const values = await this.history.shareSummaryValues();
      const vars: Record<string, string> = {};
      vars['count'] = `${values[0]}`;
      vars['mins'] = `${values[1]}`;
      vars['streak'] = `${values[2]}`;
      const title = this.t('weeklyShareCard');
      const text =
        `${title}\n${this.t('shareText', vars)}\n${this.weekInsightLine}`;
      const mode = await WeeklyShareCard.share(this.context, title, text, '5min.chat');
      if (mode === 'clipboard') {
        prompt.showToast({ message: this.t('shareCopied'), duration: 2000 });
      } else if (mode === 'failed') {
        prompt.showToast({ message: this.t('shareFailed'), duration: 2000 });
      }
      // image / text: system share sheet already shown — no toast needed
    } catch (_) {
      try {
        prompt.showToast({ message: this.t('shareFailed'), duration: 2000 });
      } catch (__) {
      }
    }
  }

  /** Escape CSV cell; neutralize spreadsheet formula injection (=,+,-,@). */
  private escCsv(v: string): string {
    let s = String(v);
    if (/^[=+\-@\t\r]/.test(s)) {
      s = `'${s}`;
    }
    if (/[",\n\r]/.test(s)) {
      return `"${s.replace(/"/g, '""')}"`;
    }
    return s;
  }

  private buildExportCsv(rows: SyncSession[]): string {
    const lines: string[] = [];
    lines.push(this.t('exportCsvHeader'));
    for (let i = 0; i < rows.length; i++) {
      const row = rows[i];
      const at = new Date(row.at);
      const iso = isNaN(at.getTime()) ? String(row.at) : at.toISOString();
      const scene = this.resolveSceneTitle(row.sceneId);
      const planned = String(row.minutes);
      const elapsed = row.elapsedMs > 0 ? row.elapsedMs : row.minutes * 60000;
      const actual = String(Math.max(1, Math.round(elapsed / 60000)));
      lines.push([
        this.escCsv(iso),
        this.escCsv(scene),
        this.escCsv(planned),
        this.escCsv(actual)
      ].join(','));
    }
    return `${lines.join('\n')}\n`;
  }

  async exportCsv(): Promise<void> {
    const prompt = this.getUIContext().getPromptAction();
    try {
      const rows = await this.history.exportForSync();
      const csv = this.buildExportCsv(rows);
      const systemPasteboard = pasteboard.getSystemPasteboard();
      const pasteData = pasteboard.createData(pasteboard.MIMETYPE_TEXT_PLAIN, csv);
      await systemPasteboard.setData(pasteData);
      prompt.showToast({ message: this.t('exportDone'), duration: 2000 });
    } catch (_) {
      try {
        prompt.showToast({ message: this.t('exportFailed'), duration: 2000 });
      } catch (__) {
      }
    }
  }

  t(key: string, vars?: Record<string, string>): string {
    return this.catalog.t(this.locale, key, vars);
  }

  private resolveSceneTitle(sceneId: string): string {
    if (!sceneId) {
      return this.t('historySceneDefault');
    }
    const custom = this.customScenes.find((s) => s.id === sceneId);
    if (custom) {
      return this.catalog.localizeStoredSceneName(custom.name, this.locale);
    }
    const found = this.scenes.find((s) => s.id === sceneId);
    if (found) {
      return this.t(found.titleKey);
    }
    return this.t('historySceneDefault');
  }

  private formatHistory(items: HistoryItem[]): HistoryRowView[] {
    const out: HistoryRowView[] = [];
    for (let i = 0; i < items.length; i++) {
      const item = items[i];
      const scene = this.resolveSceneTitle(item.sceneId);
      const sceneVars: Record<string, string> = {};
      sceneVars['scene'] = scene;
      const durVars: Record<string, string> = {};
      durVars['n'] = String(item.minutes);
      const timeVars: Record<string, string> = {};
      timeVars['time'] = this.formatDateTime(item.at);

      const row = new HistoryRowView();
      row.id = item.id;
      row.key = `${item.id}-${item.at}-${i}`;
      row.sceneLine = this.t('historySceneLine', sceneVars);
      row.durationLine = this.t('historyDurationLine', durVars);
      row.timeLine = this.t('historyTimeLine', timeVars);
      out.push(row);
    }
    return out;
  }

  private async buildFilterOptions(): Promise<void> {
    const all = await this.history.getHistory();
    const seen: string[] = [];
    const opts: FilterOption[] = [];
    opts.push(new FilterOption('', this.t('historyFilterAll')));
    for (let i = 0; i < all.length; i++) {
      const sid = all[i].sceneId;
      if (!sid || seen.indexOf(sid) >= 0) {
        continue;
      }
      seen.push(sid);
      opts.push(new FilterOption(sid, this.resolveSceneTitle(sid)));
    }
    this.filterOptions = opts;
  }

  private currentFilterLabel(): string {
    const found = this.filterOptions.find((o) => o.id === this.filterSceneId);
    if (found) {
      return found.label;
    }
    return this.t('historyFilterAll');
  }

  async setFilter(sceneId: string): Promise<void> {
    this.filterSceneId = sceneId;
    this.setFilterOpen(false);
    await this.reload();
    this.uiTick = this.uiTick + 1;
  }

  async deleteRow(id: number): Promise<void> {
    try {
      const buttons: promptAction.Button[] = [
        { text: this.t('cancelLabel'), color: '#5F6F66' },
        { text: this.t('historyDelete'), color: '#D2554A' }
      ];
      const res = await this.getUIContext().getPromptAction().showDialog({
        title: this.t('historyDelete'),
        message: this.t('historyDeleteConfirm'),
        buttons: buttons
      });
      if (res.index !== 1) {
        return;
      }
    } catch (_) {
      return;
    }
    const clientId = await this.history.deleteSession(id);
    if (this.cloud && clientId) {
      this.cloud.scheduleDeleteSession(clientId);
    }
    await this.reload();
    this.uiTick = this.uiTick + 1;
  }

  async clearAll(): Promise<void> {
    try {
      const buttons: promptAction.Button[] = [
        { text: this.t('cancelLabel'), color: '#5F6F66' },
        { text: this.t('historyClear'), color: '#D2554A' }
      ];
      const res = await this.getUIContext().getPromptAction().showDialog({
        title: this.t('historyClear'),
        message: this.t('historyClearConfirm'),
        buttons: buttons
      });
      if (res.index !== 1) {
        return;
      }
    } catch (_) {
      return;
    }
    await this.history.clearHistory();
    if (this.cloud) {
      this.cloud.scheduleClearSessions();
    }
    await this.reload();
    this.uiTick = this.uiTick + 1;
  }

  /** yyyy-MM-dd HH:mm:ss */
  private formatDateTime(at: number): string {
    const d = new Date(at);
    const y = d.getFullYear().toString();
    const mo = (d.getMonth() + 1).toString().padStart(2, '0');
    const day = d.getDate().toString().padStart(2, '0');
    const hh = d.getHours().toString().padStart(2, '0');
    const mm = d.getMinutes().toString().padStart(2, '0');
    const ss = d.getSeconds().toString().padStart(2, '0');
    return `${y}-${mo}-${day} ${hh}:${mm}:${ss}`;
  }

  build() {
    Stack({ alignContent: Alignment.TopStart }) {
      Column() {
        Row() {
          Text(this.ready ? this.t('tabRecords') : '…')
            .fontSize(FiveMinType.pageTitle)
            .fontFamily(FiveMinFont.semiBold)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.ink'))
            .layoutWeight(1)
            .textAlign(TextAlign.Start)
            .key(`records-title-${this.uiTick}`)
          if (this.ready) {
            Button() {
              SymbolGlyph($r('sys.symbol.share'))
                .fontSize(FiveMinType.pageTitle)
                .fontColor([$r('app.color.brand_strong')])
            }
            .type(ButtonType.Circle)
            .width(FiveMinDimens.iconTap)
            .height(FiveMinDimens.iconTap)
            .backgroundColor(Color.Transparent)
            .accessibilityText(this.t('weeklyShareCard'))
            .onClick(() => this.shareSummary())
            Button() {
              SymbolGlyph($r('sys.symbol.ellipsis_circle'))
                .fontSize(FiveMinType.pageTitle)
                .fontColor([$r('app.color.brand_strong')])
            }
            .type(ButtonType.Circle)
            .width(FiveMinDimens.iconTap)
            .height(FiveMinDimens.iconTap)
            .backgroundColor(Color.Transparent)
            .accessibilityText(this.t('exportLabel'))
            .onClick(() => this.exportCsv())
          }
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
          Scroll(this.recScroller) {
            Column({ space: FiveMinDimens.listSectionGap }) {
              FiveMinSectionTitle({ title: this.t('weekStatsLabel') })

              Row() {
                Column({ space: FiveMinDimens.spaceTiny }) {
                  Text(this.t('weekStatsCountLabel'))
                    .fontSize(FiveMinType.caption)
                    .fontFamily(FiveMinFont.medium)
                    .fontColor($r('app.color.muted'))
                    .width('100%')
                    .textAlign(TextAlign.Center)
                  Row() {
                    Text(`${this.periodCount}`)
                      .fontSize(FiveMinType.stat)
                      .fontFamily(FiveMinFont.semiBold)
                      .fontWeight(FontWeight.Medium)
                      .fontColor($r('app.color.brand_strong'))
                  }
                  .width('100%')
                  .height(FiveMinDimens.logo)
                  .justifyContent(FlexAlign.Center)
                  .alignItems(VerticalAlign.Bottom)
                }
                .layoutWeight(1)
                .alignItems(HorizontalAlign.Center)

                Column()
                  .width(1)
                  .height(FiveMinDimens.spaceLg)
                  .backgroundColor($r('app.color.brand_border_soft'))

                Column({ space: FiveMinDimens.spaceTiny }) {
                  Text(this.t('weekStatsMinsLabel'))
                    .fontSize(FiveMinType.caption)
                    .fontFamily(FiveMinFont.medium)
                    .fontColor($r('app.color.muted'))
                    .width('100%')
                    .textAlign(TextAlign.Center)
                  Row({ space: FiveMinDimens.spaceTiny }) {
                    Text(`${this.periodMins}`)
                      .fontSize(FiveMinType.stat)
                      .fontFamily(FiveMinFont.semiBold)
                      .fontWeight(FontWeight.Medium)
                      .fontColor($r('app.color.brand_strong'))
                    Text(this.t('customUnit'))
                      .fontSize(FiveMinType.caption)
                      .fontFamily(FiveMinFont.medium)
                      .fontColor($r('app.color.muted'))
                  }
                  .width('100%')
                  .height(FiveMinDimens.logo)
                  .alignItems(VerticalAlign.Bottom)
                  .justifyContent(FlexAlign.Center)
                }
                .layoutWeight(1)
                .alignItems(HorizontalAlign.Center)

                Column()
                  .width(1)
                  .height(FiveMinDimens.spaceLg)
                  .backgroundColor($r('app.color.brand_border_soft'))

                Column({ space: FiveMinDimens.spaceTiny }) {
                  Text(this.t('streakLabel'))
                    .fontSize(FiveMinType.caption)
                    .fontFamily(FiveMinFont.medium)
                    .fontColor($r('app.color.muted'))
                    .width('100%')
                    .textAlign(TextAlign.Center)
                  Row() {
                    Text(this.streakDays > 0 ? `${this.streakDays}` : '—')
                      .fontSize(FiveMinType.stat)
                      .fontFamily(FiveMinFont.semiBold)
                      .fontWeight(FontWeight.Medium)
                      .fontColor($r('app.color.brand_strong'))
                  }
                  .width('100%')
                  .height(FiveMinDimens.logo)
                  .justifyContent(FlexAlign.Center)
                  .alignItems(VerticalAlign.Bottom)
                }
                .layoutWeight(1)
                .alignItems(HorizontalAlign.Center)
              }
              .width('100%')
              .alignItems(VerticalAlign.Top)
              .padding({ top: FiveMinDimens.padBody, bottom: FiveMinDimens.padBody, left: FiveMinDimens.spaceXs, right: FiveMinDimens.spaceXs })
              .backgroundColor($r('app.color.brand_soft_stat'))
              .border({ width: 1, color: $r('app.color.brand_border_soft') })
              .borderRadius(FiveMinDimens.radiusCard)
              .direction(this.locale.indexOf('ar') === 0 ? Direction.Rtl : Direction.Ltr)
              .key(`rec-period-${this.uiTick}-${HISTORY_DAYS}`)

              Column({ space: FiveMinDimens.spaceTiny }) {
                Text(this.streakLine())
                  .fontSize(FiveMinType.section)
                  .fontFamily(FiveMinFont.medium)
                  .fontWeight(FontWeight.Medium)
                  .fontColor($r('app.color.muted'))
                  .width('100%')
                  .textAlign(TextAlign.Start)
                if (this.streakMilestoneLine.length > 0) {
                  Text(this.streakMilestoneLine)
                    .fontSize(FiveMinType.caption)
                    .fontFamily(FiveMinFont.medium)
                    .fontColor($r('app.color.brand_strong'))
                    .width('100%')
                    .textAlign(TextAlign.Start)
                }
              }
              .width('100%')
              .padding({ left: FiveMinDimens.spaceTiny, right: FiveMinDimens.spaceTiny })
              .alignItems(HorizontalAlign.Start)
              .key(`rec-streak-${this.uiTick}-${this.streakDays}`)

              FiveMinSectionTitle({ title: this.t('recordsInsightsSection') })

              if (this.showWeekInsight) {
                Column({ space: FiveMinDimens.spaceXs }) {
                  Text(this.weekInsightTitle)
                    .fontSize(FiveMinType.caption)
                    .fontFamily(FiveMinFont.semiBold)
                    .fontWeight(FontWeight.Medium)
                    .fontColor($r('app.color.muted'))
                    .width('100%')
                    .textAlign(TextAlign.Start)
                  Text(this.weekInsightLine)
                    .fontSize(FiveMinType.bodyLg)
                    .fontFamily(this.weekInsightEmpty ? FiveMinFont.medium : FiveMinFont.semiBold)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(this.weekInsightEmpty ? $r('app.color.muted') : $r('app.color.ink'))
                    .width('100%')
                    .lineHeight(22)
                    .textAlign(TextAlign.Start)
                }
                .width('100%')
                .padding(FiveMinDimens.padBody)
                .alignItems(HorizontalAlign.Start)
                .backgroundColor($r('app.color.brand_soft_stat'))
                .border({ width: 1, color: $r('app.color.brand_border_soft') })
                .borderRadius(FiveMinDimens.radiusCard)
              }

              if (this.showOvertimeInsight) {
                Column({ space: FiveMinDimens.spaceXs }) {
                  Text(this.t('overtimeInsightTitle'))
                    .fontSize(FiveMinType.caption)
                    .fontFamily(FiveMinFont.semiBold)
                    .fontWeight(FontWeight.Medium)
                    .fontColor($r('app.color.muted'))
                    .width('100%')
                    .textAlign(TextAlign.Start)
                  Text(this.overtimeInsightLine)
                    .fontSize(FiveMinType.bodyLg)
                    .fontFamily(FiveMinFont.medium)
                    .fontWeight(FontWeight.Medium)
                    .fontColor($r('app.color.ink'))
                    .width('100%')
                    .textAlign(TextAlign.Start)
                  Text(this.overtimeInsightNote)
                    .fontSize(FiveMinType.body)
                    .fontColor($r('app.color.muted'))
                    .width('100%')
                    .lineHeight(24)
                    .textAlign(TextAlign.Start)
                }
                .width('100%')
                .padding(FiveMinDimens.padBody)
                .alignItems(HorizontalAlign.Start)
                .backgroundColor($r('app.color.warn_card_bg'))
                .border({ width: 1, color: $r('app.color.warn_card_border') })
                .borderRadius(FiveMinDimens.radiusCard)
              }

              Row() {
                Text(this.t('historyLabel'))
                  .fontSize(FiveMinType.section)
                  .fontFamily(FiveMinFont.medium)
                  .fontWeight(FontWeight.Medium)
                  .fontColor($r('app.color.muted'))
                  .layoutWeight(1)
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                Button(this.t('historyClear'))
                  .type(ButtonType.Normal)
                  .fontSize(FiveMinType.section)
                  .fontWeight(FontWeight.Medium)
                  .fontColor($r('app.color.danger'))
                  .backgroundColor(Color.Transparent)
                  .height(FiveMinDimens.secondaryControlH)
                  .padding(this.locale.indexOf('ar') === 0 ?
                    { left: 0, right: FiveMinDimens.spaceXs } :
                    { left: FiveMinDimens.spaceXs, right: 0 })
                  .flexShrink(0)
                  .onClick(() => this.clearAll())
              }
              .width('100%')
              .direction(this.locale.indexOf('ar') === 0 ? Direction.Rtl : Direction.Ltr)
              .padding({
                left: FiveMinDimens.spaceTiny,
                right: FiveMinDimens.spaceTiny,
                top: FiveMinDimens.spaceTiny
              })
              .alignItems(VerticalAlign.Center)

              Button() {
                Row() {
                  Text(this.t('historyFilterLabel'))
                    .fontSize(FiveMinType.body)
                    .fontColor($r('app.color.muted'))
                    .margin(this.locale.indexOf('ar') === 0 ?
                      { left: FiveMinDimens.spaceXs } : { right: FiveMinDimens.spaceXs })
                    .flexShrink(0)
                  Text(this.filterLabel)
                    .fontSize(FiveMinType.bodyLg)
                    .fontColor($r('app.color.ink'))
                    .layoutWeight(1)
                    .maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                    .textAlign(TextAlign.Start)
                  SymbolGlyph(this.showFilter ? $r('sys.symbol.chevron_up') : $r('sys.symbol.chevron_down'))
                    .fontSize(FiveMinType.body)
                    .fontColor([this.showFilter ? $r('app.color.brand_strong') : $r('app.color.muted')])
                }
                .width('100%')
                .alignItems(VerticalAlign.Center)
                .direction(this.locale.indexOf('ar') === 0 ? Direction.Rtl : Direction.Ltr)
              }
              .type(ButtonType.Normal)
              .width('100%')
              .height(HarmonyChrome.triggerH)
              .padding({ left: FiveMinDimens.padBody, right: FiveMinDimens.padBody })
              .backgroundColor($r('app.color.ghost_fill'))
              .border({
                width: 1,
                color: this.showFilter ? $r('app.color.brand_border_open') : Color.Transparent
              })
              .borderRadius(FiveMinDimens.radiusSm)
              .stateEffect(true)
              .onClick(() => {
                this.setFilterOpen(true);
              })

              Column({ space: 0 }) {
                if (this.historyRows.length === 0) {
                  Text(this.t('historyEmpty'))
                    .width('100%')
                    .fontSize(FiveMinType.bodyLg)
                    .fontColor($r('app.color.muted'))
                    .padding(FiveMinDimens.padX)
                    .textAlign(TextAlign.Center)
                } else {
                  ForEach(this.historyRows, (row: HistoryRowView) => {
                    Column() {
                      Row({ space: FiveMinDimens.spaceXs }) {
                        Column({ space: FiveMinDimens.spaceTiny }) {
                          Text(row.sceneLine)
                            .width('100%')
                            .fontSize(FiveMinType.listTitle)
                            .fontFamily(FiveMinFont.medium)
                            .fontWeight(FontWeight.Medium)
                            .fontColor($r('app.color.ink'))
                            .maxLines(2)
                            .textOverflow({ overflow: TextOverflow.Ellipsis })
                            .textAlign(TextAlign.Start)
                          Text(row.durationLine)
                            .width('100%')
                            .fontSize(FiveMinType.body)
                            .fontColor($r('app.color.ink'))
                            .maxLines(1)
                            .textOverflow({ overflow: TextOverflow.Ellipsis })
                            .textAlign(TextAlign.Start)
                          Text(row.timeLine)
                            .width('100%')
                            .fontSize(FiveMinType.caption)
                            .fontColor($r('app.color.muted'))
                            .maxLines(1)
                            .textOverflow({ overflow: TextOverflow.Ellipsis })
                            .textAlign(TextAlign.Start)
                        }
                        .layoutWeight(1)
                        .alignItems(HorizontalAlign.Start)

                        Button(this.t('historyDelete'))
                          .type(ButtonType.Normal)
                          .fontSize(FiveMinType.section)
                          .fontWeight(FontWeight.Medium)
                          .fontColor($r('app.color.danger'))
                          .backgroundColor(Color.Transparent)
                          .height(FiveMinDimens.secondaryControlH)
                          .onClick(() => this.deleteRow(row.id))
                      }
                      .width('100%')
                      .alignItems(VerticalAlign.Center)
                      .padding({
                        left: FiveMinDimens.padBody,
                        right: FiveMinDimens.padBody,
                        top: FiveMinDimens.padBody,
                        bottom: FiveMinDimens.padBody
                      })
                      .direction(this.locale.indexOf('ar') === 0 ? Direction.Rtl : Direction.Ltr)
                      Divider().color($r('app.color.line')).margin(this.locale.indexOf('ar') === 0 ?
                        { right: FiveMinDimens.padBody } : { left: FiveMinDimens.padBody })
                    }
                    .width('100%')
                  }, (row: HistoryRowView) => `${this.locale}|${row.key}|${row.sceneLine}|${row.durationLine}|${row.timeLine}`)
                }
              }
              .width('100%')
              .backgroundColor($r('app.color.card_surface'))
              .border({ width: 1, color: $r('app.color.card_border') })
              .borderRadius(FiveMinDimens.radiusCard)
              .clip(true)
            }
            .width('100%')
            .padding({
              left: FiveMinDimens.padX,
              right: FiveMinDimens.padX,
              top: FiveMinDimens.padBody,
              bottom: FiveMinDimens.spaceLg + FiveMinDimens.tabBarH
            })
          }
          .layoutWeight(1)
          .width('100%')
          .align(Alignment.Top)
          .scrollBar(BarState.Off)
          .edgeEffect(EdgeEffect.Spring)
        }
      }
      .width('100%')
      .height('100%')
      .justifyContent(FlexAlign.Start)
      .alignItems(HorizontalAlign.Start)
      .linearGradient({
        angle: 180,
        colors: [[$r('app.color.bg'), 0], [$r('app.color.bg2'), 0.48], [$r('app.color.bg_bottom'), 1]]
      })

      if (this.showFilter) {
        Stack({ alignContent: Alignment.Bottom }) {
          Column()
            .width('100%')
            .height('100%')
            .backgroundColor($r('app.color.overlay_dim'))
            .onClick(() => {
              this.setFilterOpen(false);
            })

          Column({ space: 0 }) {
            HarmonySheetHandle()

            Row() {
              Text(this.t('historyFilterLabel'))
                .fontSize(FiveMinType.sheetTitle)
                .fontFamily(FiveMinFont.semiBold)
                .fontWeight(FontWeight.Medium)
                .fontColor($r('app.color.ink'))
                .layoutWeight(1)
              FiveMinSheetClose({
                onClose: (): void => {
                  this.setFilterOpen(false);
                }
              })
            }
            .width('100%')
            .padding({ left: FiveMinDimens.padX, right: FiveMinDimens.padX, top: FiveMinDimens.spaceTiny, bottom: FiveMinDimens.spaceXs })
            .direction(this.locale.indexOf('ar') === 0 ? Direction.Rtl : Direction.Ltr)

            Scroll() {
              Column({ space: FiveMinDimens.spaceTiny }) {
                ForEach(this.filterOptions, (opt: FilterOption) => {
                  FiveMinPickRow({
                    label: opt.label,
                    selected: opt.id === this.filterSceneId,
                    radioValue: opt.id.length > 0 ? opt.id : '__all__',
                    radioGroup: 'records-filter',
                    onPick: (): void => {
                      this.setFilter(opt.id);
                    }
                  })
                }, (opt: FilterOption) => `filt-${this.locale}|${opt.id}|${opt.label}`)
              }
              .width('100%')
              .padding({ left: FiveMinDimens.padX, right: FiveMinDimens.padX, bottom: FiveMinDimens.sheetSafeBottom })
            }
            .width('100%')
            .constraintSize({ maxHeight: FiveMinDimens.sheetMaxH })
            .scrollBar(BarState.Off)
            .edgeEffect(EdgeEffect.Spring)
          }
          .width('100%')
          .backgroundColor($r('app.color.surface'))
          .borderRadius(HarmonySheetRadius)
          .padding({ bottom: FiveMinDimens.sheetSafeBottom })
          .clip(true)
        }
        .width('100%')
        .height('100%')
      }
    }
    .width('100%')
    .height('100%')
    .direction(this.locale.indexOf('ar') === 0 ? Direction.Rtl : Direction.Ltr)
  }
}