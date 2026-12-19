/**
 * Copyright 2026 MA HONG
 * Licensed under the Apache License, Version 2.0
 *
 * HarmonyOS NEXT–style shared chrome (sheet drag handle + list surfaces).
 * Brand colors remain FiveMin; shapes follow system sheet / settings language.
 */

import { RectShape } from '@kit.ArkUI';
import { FiveMinDimens } from './FiveMinDimens';

/** Shared sheet / card chrome constants aligned with HarmonyOS NEXT. */
export class HarmonyChrome {
  static readonly handleW: number = 36;
  static readonly handleH: number = 4;
  static readonly handleRadius: number = 2;
  static readonly handleTop: number = 8;
  static readonly triggerH: number = 40;
}

/**
 * Clip a bottom sheet to rounded top corners and square bottom corners.
 * RectShape radius order: top-left, top-right, bottom-left, bottom-right.
 */
export function HarmonySheetClip(): RectShape {
  const radii: number[] = [
    FiveMinDimens.radiusSheet,
    FiveMinDimens.radiusSheet,
    0,
    0
  ];
  return new RectShape({
    width: '100%',
    height: '100%',
    radius: radii
  });
}

/**
 * System-style bottom-sheet drag handle.
 */
@Builder
export function HarmonySheetHandle() {
  Row()
    .width(HarmonyChrome.handleW)
    .height(HarmonyChrome.handleH)
    .borderRadius(HarmonyChrome.handleRadius)
    .backgroundColor($r('app.color.line'))
    .opacity(0.95)
    .margin({ top: HarmonyChrome.handleTop, bottom: 4 })
    .alignSelf(ItemAlign.Center)
}
