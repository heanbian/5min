/**
 * Copyright 2026 MA HONG
 * Licensed under the Apache License, Version 2.0
 *
 * HarmonyOS NEXT–style shared chrome (sheet drag handle + list surfaces).
 * Brand colors remain FiveMin; shapes follow system sheet / settings language.
 */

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
 * Bottom sheet outline: rounded top corners, square bottom corners.
 * Use with backgroundColor + clip(true) so the fill and children share one edge.
 * The dim mask must cover the full overlay, including behind the sheet, so the
 * rounded top corners reveal the same dimmed surface instead of a square ear.
 */
export const HarmonySheetRadius: BorderRadiuses = {
  topLeft: FiveMinDimens.radiusSheet,
  topRight: FiveMinDimens.radiusSheet,
  bottomLeft: 0,
  bottomRight: 0
};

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
