/**
 * Design tokens for 5min Harmony UI.
 * Fibonacci / φ (数学之美): 4 · 8 · 13 · 21 · 34.
 * Home: major siblings = spaceMd; dial↔cue = spaceSm; clusters = spaceXs.
 * Surfaces come from $r('app.color.*') so dark mode tracks the system.
 */
export class FiveMinDimens {
  static readonly radiusSm: number = 13;
  static readonly radius: number = 21;
  static readonly radiusCard: number = 13;
  static readonly radiusDialog: number = 21;
  static readonly radiusSheet: number = 28;

  static readonly controlH: number = 52;
  static readonly secondaryControlH: number = 40;
  static readonly fieldH: number = 52;
  static readonly rowH: number = 40;
  static readonly listRowH: number = 52;
  static readonly chipH: number = 40;
  static readonly suggestedChipH: number = 28;
  static readonly tabBarH: number = 55;
  static readonly headerH: number = 52;
  static readonly iconTap: number = 44;
  static readonly iconSm: number = 21;
  static readonly checkHit: number = 44;
  static readonly checkBox: number = 21;
  static readonly logo: number = 28;
  static readonly topbarH: number = 44;

  static readonly padX: number = 20;
  static readonly padY: number = 13;
  static readonly padBody: number = 13;
  /**
   * Fibonacci / φ stack (数学之美): 4 · 8 · 13 · 21 · 34.
   * Home: major siblings share spaceMd; dial↔cue = stageGap; chips = spaceXs.
   */
  static readonly spaceTiny: number = 4;
  static readonly spaceXs: number = 8;
  static readonly spaceSm: number = 13;
  static readonly spaceMd: number = 21;
  static readonly spaceLg: number = 34;
  /** Extra inset so sheet rows stay above the gesture / home indicator. */
  static readonly sheetSafeBottom: number = 55;
  static readonly stageGap: number = 13;
  static readonly sectionGap: number = 13;
  static readonly listSectionGap: number = 13;
  static readonly controlGap: number = 8;
  static readonly chipGap: number = 8;

  /** φ dial: ~61.8% of parent width, capped here (vp). */
  static readonly dialWidthPct: string = '61.8%';
  static readonly dialSize: number = 260;
  static readonly dialMin: number = 160;
  static readonly dialTimeW: number = 166;
  static readonly dialTimeH: number = 55;
  /** φ panel ≈ width × 0.618 × φ, capped */
  static readonly panelMax: number = 560;
  static readonly wideMinW: number = 560;

  static readonly sheetMaxH: number = 360;
  static readonly customScenesMaxH: number = 420;
  static readonly overlayMaxPct: string = '78%';
  static readonly overlayWPct: string = '88%';
  static readonly ritualWPct: string = '86%';

  static dialSide(pageW: number, pageH: number): number {
    const innerW = Math.max(0, pageW - FiveMinDimens.padX * 2);
    const phi = pageW * 0.618;
    const side = Math.min(phi, FiveMinDimens.dialSize, innerW, pageH * 0.42);
    return Math.max(FiveMinDimens.dialMin, side);
  }

  static panelSide(pageW: number): number {
    return Math.min(pageW * 0.618 * 1.618, FiveMinDimens.panelMax);
  }

  static isWide(pageW: number, pageH: number): boolean {
    return pageW > pageH && pageW >= FiveMinDimens.wideMinW;
  }
}

/**
 * Type scale aligned with 数学之美: 12 · 13 · 15 · 17 · 21.
 */
export class FiveMinType {
  static readonly pageTitle: number = 21;
  static readonly sheetTitle: number = 17;
  static readonly articleTitle: number = 21;
  static readonly listTitle: number = 15;
  static readonly listValue: number = 13;
  static readonly body: number = 15;
  static readonly bodyLg: number = 17;
  static readonly caption: number = 12;
  static readonly section: number = 13;
  static readonly tab: number = 12;
  static readonly stat: number = 21;
  static readonly cta: number = 17;
  static readonly hint: number = 13;
}

export class FiveMinFont {
  static readonly medium: string = 'HarmonyOS Sans';
  static readonly semiBold: string = 'HarmonyOS Sans';
}
