/**
 * Shared HarmonyOS NEXT list / section chrome.
 * Colors bind to $r so light / dark follow the system.
 */
import { FiveMinDimens, FiveMinFont, FiveMinType } from '../common/FiveMinDimens';

@Component
export struct FiveMinSectionTitle {
  @Prop title: string = '';
  @StorageLink('appLocale') locale: string = 'zh-CN';

  build() {
    Text(this.title)
      .fontSize(FiveMinType.section)
      .fontFamily(FiveMinFont.medium)
      .fontWeight(FontWeight.Medium)
      .fontColor($r('app.color.muted'))
      .width('100%')
      .textAlign(this.locale.indexOf('ar') === 0 ? TextAlign.RIGHT : TextAlign.Start)
      .padding({ left: FiveMinDimens.spaceTiny, right: FiveMinDimens.spaceTiny })
      .direction(this.locale.indexOf('ar') === 0 ? Direction.Rtl : Direction.Ltr)
  }
}

@Component
export struct FiveMinFooter {
  @Prop text: string = '';

  build() {
    if (this.text.length > 0) {
      Text(this.text)
        .fontSize(FiveMinType.hint)
        .fontColor($r('app.color.muted'))
        .width('100%')
        .lineHeight(21)
        .padding({ left: FiveMinDimens.spaceTiny, right: FiveMinDimens.spaceTiny })
    }
  }
}

@Component
export struct FiveMinNavRow {
  @Prop title: string = '';
  @Prop value: string = '';
  @Prop showDivider: boolean = true;
  @Prop rowEnabled: boolean = true;
  @Prop showChevron: boolean = true;
  @StorageLink('appLocale') locale: string = 'zh-CN';
  onTap: () => void = (): void => {
  };

  private rtl(): boolean {
    return this.locale.indexOf('ar') === 0;
  }

  build() {
    Column() {
      Row({ space: FiveMinDimens.spaceXs }) {
        Text(this.title)
          .fontSize(FiveMinType.listTitle)
          .fontFamily(FiveMinFont.medium)
          .fontWeight(FontWeight.Regular)
          .fontColor($r('app.color.ink'))
          .layoutWeight(1)
          .maxLines(2)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .textAlign(TextAlign.Start)
        if (this.value.length > 0) {
          Text(this.value)
            .fontSize(FiveMinType.listValue)
            .fontColor($r('app.color.muted'))
            .constraintSize({ maxWidth: '46%' })
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .textAlign(TextAlign.End)
            .flexShrink(0)
        }
        if (this.showChevron) {
          SymbolGlyph(this.rtl() ? $r('sys.symbol.chevron_left') : $r('sys.symbol.chevron_right'))
            .fontSize(FiveMinType.bodyLg)
            .fontColor([$r('app.color.muted')])
            .flexShrink(0)
        }
      }
      .width('100%')
      .constraintSize({ minHeight: FiveMinDimens.listRowH })
      .padding({
        left: FiveMinDimens.padBody,
        right: FiveMinDimens.padBody,
        top: FiveMinDimens.spaceXs,
        bottom: FiveMinDimens.spaceXs
      })
      .opacity(this.rowEnabled ? 1 : 0.45)
      .direction(this.rtl() ? Direction.Rtl : Direction.Ltr)
      .onClick(() => {
        if (this.rowEnabled) {
          this.onTap();
        }
      })

      if (this.showDivider) {
        Divider().color($r('app.color.line')).margin({ left: FiveMinDimens.padBody, right: FiveMinDimens.padBody })
      }
    }
    .width('100%')
    .direction(this.rtl() ? Direction.Rtl : Direction.Ltr)
  }
}

@Component
export struct FiveMinToggleRow {
  @Prop title: string = '';
  @Prop isOn: boolean = false;
  @Prop showDivider: boolean = true;
  @Prop rowEnabled: boolean = true;
  @StorageLink('appLocale') locale: string = 'zh-CN';
  onToggle: (on: boolean) => void = (_on: boolean): void => {
  };

  private rtl(): boolean {
    return this.locale.indexOf('ar') === 0;
  }

  build() {
    Column() {
      Row({ space: FiveMinDimens.spaceSm }) {
        Text(this.title)
          .fontSize(FiveMinType.listTitle)
          .fontFamily(FiveMinFont.medium)
          .fontColor($r('app.color.ink'))
          .layoutWeight(1)
          .maxLines(2)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .textAlign(TextAlign.Start)
        Toggle({ type: ToggleType.Switch, isOn: this.isOn })
          .selectedColor($r('app.color.brand'))
          .enabled(this.rowEnabled)
          .flexShrink(0)
          .onChange((on: boolean) => {
            this.onToggle(on);
          })
      }
      .width('100%')
      .constraintSize({ minHeight: FiveMinDimens.listRowH })
      .padding({
        left: FiveMinDimens.padBody,
        right: FiveMinDimens.padBody,
        top: FiveMinDimens.spaceXs,
        bottom: FiveMinDimens.spaceXs
      })
      .opacity(this.rowEnabled ? 1 : 0.45)
      .direction(this.rtl() ? Direction.Rtl : Direction.Ltr)

      if (this.showDivider) {
        Divider().color($r('app.color.line')).margin({ left: FiveMinDimens.padBody, right: FiveMinDimens.padBody })
      }
    }
    .width('100%')
    .direction(this.rtl() ? Direction.Rtl : Direction.Ltr)
  }
}

/** Shared single-choice row for dropdown sheets. */
@Component
export struct FiveMinPickRow {
  @Prop label: string = '';
  @Prop selected: boolean = false;
  @Prop radioValue: string = '';
  @Prop radioGroup: string = '';
  @Prop forceLtr: boolean = false;
  @StorageLink('appLocale') locale: string = 'zh-CN';
  onPick: () => void = (): void => {
  };

  private rtl(): boolean {
    return !this.forceLtr && this.locale.indexOf('ar') === 0;
  }

  build() {
    Row({ space: FiveMinDimens.spaceSm }) {
      Radio({ value: this.radioValue, group: this.radioGroup })
        .checked(this.selected)
        .radioStyle({
          checkedBackgroundColor: $r('app.color.brand')
        })
        .onClick(() => {
          this.onPick();
        })
      Text(this.label)
        .layoutWeight(1)
        .fontSize(FiveMinType.bodyLg)
        .fontFamily(FiveMinFont.medium)
        .fontWeight(this.selected ? FontWeight.Medium : FontWeight.Regular)
        .fontColor(this.selected ? $r('app.color.brand_strong') : $r('app.color.ink'))
        .textAlign(TextAlign.Start)
        .maxLines(2)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .direction(this.forceLtr ? Direction.Ltr : (this.rtl() ? Direction.Rtl : Direction.Ltr))
    }
    .width('100%')
    .constraintSize({ minHeight: FiveMinDimens.listRowH })
    .padding({
      left: FiveMinDimens.padBody,
      right: FiveMinDimens.padBody,
      top: FiveMinDimens.spaceXs,
      bottom: FiveMinDimens.spaceXs
    })
    .backgroundColor(this.selected ? $r('app.color.brand_soft') : Color.Transparent)
    .borderRadius(FiveMinDimens.radiusSm)
    .direction(this.forceLtr ? Direction.Ltr : (this.rtl() ? Direction.Rtl : Direction.Ltr))
    .onClick(() => {
      this.onPick();
    })
  }
}

@Component
export struct FiveMinSheetClose {
  onClose: () => void = (): void => {
  };

  build() {
    Button() {
      SymbolGlyph($r('sys.symbol.xmark'))
        .fontSize(FiveMinType.bodyLg)
        .fontColor([$r('app.color.muted')])
    }
    .type(ButtonType.Circle)
    .backgroundColor($r('app.color.ghost_bg'))
    .width(FiveMinDimens.secondaryControlH)
    .height(FiveMinDimens.secondaryControlH)
    .onClick(() => {
      this.onClose();
    })
  }
}

@Component
export struct FiveMinPageHeader {
  @Prop title: string = '';

  build() {
    Row() {
      Text(this.title)
        .fontSize(FiveMinType.pageTitle)
        .fontFamily(FiveMinFont.semiBold)
        .fontWeight(FontWeight.Medium)
        .fontColor($r('app.color.ink'))
        .layoutWeight(1)
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
    }
    .width('100%')
    .height(FiveMinDimens.headerH)
    .padding({ left: FiveMinDimens.padX, right: FiveMinDimens.padX })
    .alignItems(VerticalAlign.Center)
    .backgroundColor($r('app.color.header_bg'))
    .border({ width: { bottom: 1 }, color: $r('app.color.header_line') })
  }
}
