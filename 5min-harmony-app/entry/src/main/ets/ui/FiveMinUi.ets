/**
 * Shared HarmonyOS NEXT list / section chrome.
 * Colors bind to $r so light / dark follow the system.
 */
import { FiveMinDimens, FiveMinFont, FiveMinType } from '../common/FiveMinDimens';

@Component
export struct FiveMinSectionTitle {
  @Prop title: string = '';

  build() {
    Text(this.title)
      .fontSize(FiveMinType.section)
      .fontFamily(FiveMinFont.medium)
      .fontWeight(FontWeight.Medium)
      .fontColor($r('app.color.muted'))
      .width('100%')
      .padding({ left: FiveMinDimens.spaceTiny, right: FiveMinDimens.spaceTiny })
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
  onTap: () => void = (): void => {
  };

  build() {
    Column() {
      Row() {
        Text(this.title)
          .fontSize(FiveMinType.listTitle)
          .fontFamily(FiveMinFont.medium)
          .fontWeight(FontWeight.Regular)
          .fontColor($r('app.color.ink'))
          .layoutWeight(1)
          .maxLines(2)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
        if (this.value.length > 0) {
          Text(this.value)
            .fontSize(FiveMinType.listValue)
            .fontColor($r('app.color.muted'))
            .margin({ right: FiveMinDimens.spaceXs })
            .constraintSize({ maxWidth: '46%' })
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .textAlign(TextAlign.End)
        }
        SymbolGlyph($r('sys.symbol.chevron_right'))
          .fontSize(FiveMinType.bodyLg)
          .fontColor([$r('app.color.muted')])
          .flexShrink(0)
      }
      .width('100%')
      .height(FiveMinDimens.listRowH)
      .padding({ left: FiveMinDimens.padBody, right: FiveMinDimens.padBody })
      .opacity(this.rowEnabled ? 1 : 0.45)
      .onClick(() => {
        if (this.rowEnabled) {
          this.onTap();
        }
      })

      if (this.showDivider) {
        Divider().color($r('app.color.line')).margin({ left: FiveMinDimens.padBody })
      }
    }
    .width('100%')
  }
}

@Component
export struct FiveMinToggleRow {
  @Prop title: string = '';
  @Prop isOn: boolean = false;
  @Prop showDivider: boolean = true;
  @Prop rowEnabled: boolean = true;
  onToggle: (on: boolean) => void = (_on: boolean): void => {
  };

  build() {
    Column() {
      Row() {
        Text(this.title)
          .fontSize(FiveMinType.listTitle)
          .fontFamily(FiveMinFont.medium)
          .fontColor($r('app.color.ink'))
          .layoutWeight(1)
        Toggle({ type: ToggleType.Switch, isOn: this.isOn })
          .selectedColor($r('app.color.brand'))
          .enabled(this.rowEnabled)
          .onChange((on: boolean) => {
            this.onToggle(on);
          })
      }
      .width('100%')
      .height(FiveMinDimens.listRowH)
      .padding({ left: FiveMinDimens.padBody, right: FiveMinDimens.padBody })
      .opacity(this.rowEnabled ? 1 : 0.45)

      if (this.showDivider) {
        Divider().color($r('app.color.line')).margin({ left: FiveMinDimens.padBody })
      }
    }
    .width('100%')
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
  onPick: () => void = (): void => {
  };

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
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .direction(this.forceLtr ? Direction.Ltr : Direction.Auto)
    }
    .width('100%')
    .height(FiveMinDimens.listRowH)
    .padding({ left: FiveMinDimens.padBody, right: FiveMinDimens.padBody })
    .backgroundColor(this.selected ? $r('app.color.brand_soft') : Color.Transparent)
    .borderRadius(FiveMinDimens.radiusSm)
    .direction(this.forceLtr ? Direction.Ltr : Direction.Auto)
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
