/**
 * Lightweight parity checks mirroring 5min-mp security helpers
 * (parseRecoveryCode / weak credentials / CSV escape) for Harmony ports.
 */
import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');

function parseRecoveryCode(raw) {
  const text = String(raw || '').trim().replace(/\s+/g, '');
  const idx = text.indexOf(':');
  if (idx <= 0) return null;
  const deviceId = text.slice(0, idx);
  const deviceSecret = text.slice(idx + 1);
  if (
    !/^[0-9a-f]{8}-[0-9a-f]{4}-[1-5][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i.test(
      deviceId,
    )
  ) {
    return null;
  }
  if (!/^[0-9a-f]{32,128}$/i.test(deviceSecret)) return null;
  if (/^0{8}-0{4}-4000-8000-0{12}$/i.test(deviceId)) return null;
  if (/^0+$/i.test(deviceSecret)) return null;
  return { deviceId, deviceSecret };
}

function isWeakDeviceCredentials(deviceId, deviceSecret) {
  if (!deviceId || !deviceSecret) return true;
  if (/^0+$/i.test(deviceSecret)) return true;
  if (/^0{8}-0{4}-4000-8000-0{12}$/i.test(deviceId)) return true;
  return false;
}

function escapeCsvCell(value) {
  let s = String(value == null ? '' : value);
  if (/^[=+\-@\t\r]/.test(s)) s = `'${s}`;
  if (/[",\n\r]/.test(s)) return `"${s.replace(/"/g, '""')}"`;
  return s;
}

const goodId = '550e8400-e29b-41d4-a716-446655440000';
const goodSecret = 'a'.repeat(64);

assert.ok(parseRecoveryCode(`${goodId}:${goodSecret}`));
assert.ok(parseRecoveryCode(`  ${goodId} : ${goodSecret}  `));
assert.equal(parseRecoveryCode(''), null);
assert.equal(parseRecoveryCode('nocolon'), null);
assert.equal(parseRecoveryCode(`${goodId}:short`), null);
assert.equal(
  parseRecoveryCode(`00000000-0000-0000-0000-000000000000:${goodSecret}`),
  null,
);
assert.equal(parseRecoveryCode(`${goodId}:${'0'.repeat(64)}`), null);
assert.equal(parseRecoveryCode(`${goodId}:${'g'.repeat(64)}`), null);

assert.ok(isWeakDeviceCredentials('', 'x'));
assert.ok(isWeakDeviceCredentials(goodId, '0'.repeat(64)));
assert.ok(
  isWeakDeviceCredentials('00000000-0000-4000-8000-000000000000', goodSecret),
);
assert.ok(!isWeakDeviceCredentials(goodId, goodSecret));

assert.equal(escapeCsvCell('=cmd'), "'=cmd");
assert.equal(escapeCsvCell('hello,world'), '"hello,world"');
assert.equal(escapeCsvCell('plain'), 'plain');

const prefs = fs.readFileSync(
  path.join(root, 'entry/src/main/ets/common/PrefsStore.ets'),
  'utf8',
);
const cloud = fs.readFileSync(
  path.join(root, 'entry/src/main/ets/common/CloudSync.ets'),
  'utf8',
);
const records = fs.readFileSync(
  path.join(root, 'entry/src/main/ets/ui/RecordsTab.ets'),
  'utf8',
);
const mine = fs.readFileSync(
  path.join(root, 'entry/src/main/ets/ui/MineTab.ets'),
  'utf8',
);
const index = fs.readFileSync(
  path.join(root, 'entry/src/main/ets/pages/Index.ets'),
  'utf8',
);
assert.ok(prefs.includes('[1-5][0-9a-f]{3}'));
assert.ok(cloud.includes('isWeakDeviceCredentials'));
assert.ok(records.includes("[=+\\-@\\t\\r]"));
assert.ok(mine.includes('prefOvertimeInsight'));
assert.ok(mine.includes('customSceneDeleteConfirm'));
assert.ok(mine.includes('mineSectionPrefs'));
assert.ok(mine.includes('standRitualLabel'));
assert.ok(mine.includes('mineSectionReminders'));
assert.ok(mine.includes('mineSectionData'));
assert.ok(mine.includes('focusQuietStart'));
assert.ok(records.includes('recordsInsightsSection'));
assert.ok(records.includes('.textAlign(TextAlign.Start)'));
assert.ok(records.includes(".direction(this.locale.indexOf('ar') === 0 ? Direction.Rtl : Direction.Ltr)"));
assert.ok(index.includes('this.running || this.inOvertime'));
assert.ok(index.includes('this.statsCountText'));
assert.ok(index.includes('dailyStatsCountUnitOne'));
assert.ok(records.includes('streakDaysOne'));
assert.ok(index.includes('FlexWrap.Wrap'));
assert.ok(index.includes('this.suggestedSceneIds.indexOf(c.id) >= 0'));
assert.ok(index.includes('sheetSafeBottom'));
assert.ok(mine.includes('sheetSafeBottom'));
assert.ok(mine.includes('.textAlign(TextAlign.Start)'));
assert.ok(index.includes(".direction(this.locale.indexOf('ar') === 0 ? Direction.Rtl : Direction.Ltr)"));
assert.ok(index.includes(".direction(this.locale.indexOf('ar') === 0 ? Direction.Rtl : Direction.Ltr)"));
const indexDirCount = index.split(".direction(this.locale.indexOf('ar') === 0 ? Direction.Rtl : Direction.Ltr)").length - 1;
assert.ok(indexDirCount >= 12);
assert.ok(!index.includes('chipScroller'));
assert.ok(index.includes(".justifyContent(FlexAlign.Center)"));
assert.ok(!index.includes('maxWidth: 160'));
const fiveMinUi = fs.readFileSync(path.join(root, 'entry/src/main/ets/ui/FiveMinUi.ets'), 'utf8');
assert.ok(fiveMinUi.includes("this.locale.indexOf('ar') === 0 ? Direction.Rtl"));
assert.ok(fiveMinUi.includes('TextAlign.RIGHT'));
assert.ok(fiveMinUi.includes('sys.symbol.chevron_left'));
assert.ok(index.includes('this.showIgnore && !this.finishDialogOpen'));
assert.ok(!index.includes('this.state.statsCount}${this.t(\'dailyStatsCountUnit\')}'));
assert.ok(records.includes('Hidden tabs can miss locale Watch'));
assert.ok(records.includes('localizeStoredSceneName'));
assert.ok(index.includes('localizeStoredSceneName'));
assert.ok(mine.includes('localizeStoredSceneName'));
const catalog = fs.readFileSync(
  path.join(root, 'entry/src/main/ets/common/SharedCatalog.ets'),
  'utf8',
);
assert.ok(catalog.includes('localizeStoredSceneName'));
assert.ok(catalog.includes('stripDurationSuffix'));
const localeDir = path.join(root, 'entry/src/main/resources/rawfile/shared/locales');
const keptLocales = ['zh-CN', 'zh-TW', 'en'];
const localeIndex = JSON.parse(fs.readFileSync(path.join(localeDir, 'index.json'), 'utf8'));
assert.deepEqual(localeIndex.codes, keptLocales);
const shipped = fs.readdirSync(localeDir).filter((name) => name.endsWith('.json') && name !== 'index.json').sort();
assert.deepEqual(shipped, ['en.json', 'zh-CN.json', 'zh-TW.json']);
const appLocales = fs.readFileSync(path.join(root, 'entry/src/main/ets/common/AppLocales.ets'), 'utf8');
assert.ok(appLocales.includes("export const APP_LOCALES: string[] = ['zh-CN', 'zh-TW', 'en'];"));
const scenesDoc = JSON.parse(fs.readFileSync(path.join(root, 'entry/src/main/resources/rawfile/shared/scenes.json'), 'utf8'));
assert.deepEqual(scenesDoc.localeCodes, keptLocales);
for (const code of keptLocales) {
  const pack = JSON.parse(fs.readFileSync(path.join(localeDir, `${code}.json`), 'utf8'));
  assert.ok(typeof pack.weeklyShareCard === 'string' && pack.weeklyShareCard.length > 0);
  assert.ok(typeof pack.streakRecoverHint === 'string' && pack.streakRecoverHint.length > 0);
  assert.ok(typeof pack.streakDaysOne === 'string' && pack.streakDaysOne.length > 0);
  assert.ok(typeof pack.recordsInsightsSection === 'string' && pack.recordsInsightsSection !== 'recordsInsightsSection');
  assert.ok(typeof pack.mineSectionReminders === 'string' && pack.mineSectionReminders !== 'mineSectionReminders');
  if (code !== 'en') {
    assert.ok(!pack.weeklyShareCard.includes('Weekly share card'));
    assert.ok(!pack.streakRecoverHint.includes('Missed yesterday'));
  }
}
assert.equal(JSON.parse(fs.readFileSync(path.join(localeDir, 'zh-CN.json'), 'utf8')).recordsInsightsSection, '洞察');
assert.equal(JSON.parse(fs.readFileSync(path.join(localeDir, 'zh-CN.json'), 'utf8')).mineSectionReminders, '提醒');
assert.equal(JSON.parse(fs.readFileSync(path.join(localeDir, 'zh-TW.json'), 'utf8')).nativeName, '繁體中文');
assert.equal(JSON.parse(fs.readFileSync(path.join(localeDir, 'en.json'), 'utf8')).nativeName, 'English');
assert.ok(!fs.existsSync(path.join(root, 'entry/src/main/resources/ja_JP')));
assert.ok(!fs.existsSync(path.join(root, 'entry/src/main/resources/ko_KR')));
const dimens = fs.readFileSync(
  path.join(root, 'entry/src/main/ets/common/FiveMinDimens.ets'),
  'utf8',
);
assert.ok(dimens.includes('static readonly spaceMd: number = 21'));
assert.ok(dimens.includes('static readonly padX: number = 20'));
assert.ok(dimens.includes('static readonly controlH: number = 52'));
assert.ok(index.includes('this.HomeActions()'));
assert.ok(index.includes('HarmonySheetRadius'));
assert.ok(records.includes('HarmonySheetRadius'));
assert.ok(mine.includes('HarmonySheetRadius'));
assert.ok(index.includes('barOverlap(true)'));
assert.ok(index.includes('this.dialVp()'));
assert.ok(index.includes('privacyDisagree'));
assert.ok(mine.includes('https://5min.chat/privacy.html'));
assert.ok(mine.includes('https://5min.chat/terms.html'));
assert.ok(mine.includes('https://5min.chat/about.html'));
assert.ok(index.includes('https://5min.chat/privacy.html'));
assert.ok(index.includes('https://5min.chat/terms.html'));
assert.ok(!fs.existsSync(path.join(root, 'entry/src/main/ets/pages/Legal.ets')));

console.log('verify-parity: ok');
