/**
 * Local verification for 5min-mp (Node, no WeChat runtime).
 * Run: node scripts/verify.mjs
 */

import { createRequire } from 'module';
import assert from 'assert';
import fs from 'fs';
import path from 'path';
import { fileURLToPath } from 'url';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const root = path.resolve(__dirname, '..');
const require = createRequire(import.meta.url);

const store = new Map();
const navigations = [];
global.wx = {
  getStorageSync(key) {
    if (!store.has(key)) return '';
    return store.get(key);
  },
  setStorageSync(key, value) {
    store.set(key, value);
  },
  removeStorageSync(key) {
    store.delete(key);
  },
  showToast() {},
  navigateTo(opts) {
    navigations.push(opts && opts.url);
  },
  switchTab(opts) {
    navigations.push(`switchTab:${opts && opts.url}`);
  },
  reLaunch(opts) {
    navigations.push(`reLaunch:${opts && opts.url}`);
  },
  setClipboardData() {},
  showTabBar() {},
  hideTabBar() {},
  getAppBaseInfo() {
    return { language: 'zh_CN' };
  },
  getRandomValues(opts) {
    // WeChat API: { length, success({ randomValues }) }
    if (opts && typeof opts.length === 'number') {
      const buf = new Uint8Array(opts.length);
      for (let i = 0; i < opts.length; i += 1) buf[i] = (i * 17 + 3) & 0xff;
      if (typeof opts.success === 'function') {
        opts.success({ randomValues: buf.buffer });
      }
      return;
    }
    // Legacy TypedArray misuse must not silently succeed with zeros.
    if (opts && opts.length != null && typeof opts.success !== 'function') {
      for (let i = 0; i < opts.length; i += 1) opts[i] = (i * 17 + 3) & 0xff;
      return opts;
    }
  },
  request() {},
};
global.getApp = () => ({ globalData: {} });

const { isAllowedHttps } = require('../utils/openUrl.js');
const { sceneById, PRESET_MINS, DEFAULT_MIN } = require('../utils/catalog.js');
const { t, initLocale, setLocale } = require('../utils/i18n.js');

const zhCN = require('../shared/locales/zh_CN.js');
const zhTW = require('../shared/locales/zh_TW.js');
const en = require('../shared/locales/en.js');

let failed = 0;
function check(name, fn) {
  try {
    fn();
    console.log('ok ', name);
  } catch (e) {
    failed += 1;
    console.error('FAIL', name, e.message);
  }
}

check('locale key parity', () => {
  const keys = Object.keys(zhCN).sort();
  assert.deepStrictEqual(Object.keys(zhTW).sort(), keys);
  assert.deepStrictEqual(Object.keys(en).sort(), keys);
});

check('supported locales are zh-CN / zh-TW / en only', () => {
  const { SUPPORTED, appLocaleCodes } = require('../utils/i18n.js');
  const { normalize } = require('../utils/appLocales.js');
  assert.deepStrictEqual([...SUPPORTED], ['zh-CN', 'zh-TW', 'en']);
  assert.deepStrictEqual(appLocaleCodes(), ['zh-CN', 'zh-TW', 'en']);
  assert.equal(normalize('fr'), 'zh-CN');
  assert.equal(normalize('ja'), 'zh-CN');
  assert.equal(normalize('zh-HK'), 'zh-TW');
  assert.equal(normalize('en-US'), 'en');
  const localeFiles = fs
    .readdirSync(path.join(root, 'shared/locales'))
    .filter((n) => n.endsWith('.js'))
    .sort();
  assert.deepStrictEqual(localeFiles, ['en.js', 'zh_CN.js', 'zh_TW.js']);
});

check('json/js locale sync', () => {
  for (const [jsName, jsonName] of [
    ['zh_CN.js', 'zh-CN.json'],
    ['zh_TW.js', 'zh-TW.json'],
    ['en.js', 'en.json'],
  ]) {
    const js = require(`../shared/locales/${jsName}`);
    const json = JSON.parse(
      fs.readFileSync(path.join(root, 'shared/locales', jsonName), 'utf8')
    );
    assert.deepStrictEqual(js, json, jsName);
  }
});

check('required copy keys', () => {
  const need = [
    'brandTitle',
    'sceneToilet',
    'invalidLink',
    'linkCopied',
    'aboutLabel',
    'tabHome',
    'tabMine',
    'docNotFound',
    'widgetTodayCount',
    'widgetTapOpen',
    'customSceneMinLabel',
    'customSceneDeleteConfirm',
  ];
  for (const k of need) {
    assert.equal(typeof zhCN[k], 'string', k);
    assert.ok(zhCN[k].length > 0, k);
  }
  assert.equal(zhCN.sceneToilet, '如厕 · 5 分钟');
  assert.ok(!zhCN.privacyLink);
  assert.ok(!zhCN.feedbackEmail);
  assert.ok(!zhCN.beianIcp);
});

check('default toilet scene', () => {
  const toilet = sceneById('toilet');
  assert.ok(toilet);
  assert.equal(toilet.min, 5);
  assert.equal(DEFAULT_MIN, 5);
  assert.deepStrictEqual(PRESET_MINS, [3, 5, 10]);
});

check('https allowlist', () => {
  assert.equal(isAllowedHttps('https://www.5min.chat/about.html'), true);
  assert.equal(isAllowedHttps('https://5min.chat/download.html'), true);
  assert.equal(isAllowedHttps('https://5min.chat/faq.html'), true);
  assert.equal(isAllowedHttps('https://5min.chat/donate.html'), true);
  assert.equal(isAllowedHttps('https://5min.chat/privacy.html'), false);
  assert.equal(isAllowedHttps('https://5min.chat/terms.html'), false);
  assert.equal(isAllowedHttps('https://5min.chat/knowledge.html'), false);
  assert.equal(isAllowedHttps('https://5min.chat/unknown.html'), false);
  assert.equal(isAllowedHttps('http://5min.chat/about.html'), false);
  assert.equal(isAllowedHttps('https://evil.com/?u=https://5min.chat'), false);
  assert.equal(isAllowedHttps('https://5min.chat.evil.com/'), false);
  assert.equal(isAllowedHttps('javascript:alert(1)'), false);
  assert.equal(isAllowedHttps(''), false);
});

check('in-app about doc only', () => {
  const { getLegalDoc } = require('../utils/legalDocs.js');
  const about = getLegalDoc('about');
  assert.ok(about);
  assert.ok(about.title.length > 0);
  assert.ok(Array.isArray(about.blocks) && about.blocks.length >= 3);
  assert.ok(
    about.blocks.some((b) => b.type === 'lede'),
    'about needs a short lede',
  );
  assert.ok(
    !JSON.stringify(about).includes('联合国'),
    'about should stay MP-scoped',
  );
  assert.equal(getLegalDoc('privacy'), null);
  assert.equal(getLegalDoc('terms'), null);
  assert.equal(getLegalDoc('nope'), null);
  const app = JSON.parse(fs.readFileSync(path.join(root, 'app.json'), 'utf8'));
  assert.ok(app.pages.includes('pages/legal/legal'));
  assert.ok(!app.pages.some((p) => String(p).includes('boot')));
});

check('i18n interpolation', () => {
  initLocale();
  setLocale('zh-CN');
  assert.equal(t('minutes', { n: 5 }), '5 分钟');
  assert.ok(t('aboutLabel').length > 0);
  setLocale('en');
  assert.equal(t('tabHome'), 'Home');
});

check('dead beian page removed', () => {
  assert.equal(fs.existsSync(path.join(root, 'pages/beian')), false);
  const app = JSON.parse(fs.readFileSync(path.join(root, 'app.json'), 'utf8'));
  assert.ok(!app.pages.some((p) => p.includes('beian')));
  assert.equal(app.tabBar.list[1].text, '主页');
});

check('project name', () => {
  const cfg = JSON.parse(
    fs.readFileSync(path.join(root, 'project.config.json'), 'utf8')
  );
  assert.equal(cfg.projectname, '如厕计时器');
});

check('base library pinned to latest stable 3.18.0', () => {
  // 3.18.0 ≈76% users (2026-11-24); 3.18.1 still gray (~0.16%) — keep stable.
  const cfg = JSON.parse(
    fs.readFileSync(path.join(root, 'project.config.json'), 'utf8'),
  );
  assert.equal(cfg.libVersion, '3.18.0');
  const priv = JSON.parse(
    fs.readFileSync(path.join(root, 'project.private.config.json'), 'utf8'),
  );
  assert.equal(priv.libVersion, '3.18.0');
  // DevTools default for this project: SWC off (native-only, no npm UI kit).
  assert.equal(cfg.setting.swc, false);
  assert.equal(cfg.setting.disableSWC, true);
  assert.ok(
    !fs.existsSync(path.join(root, 'package.json')),
    'no npm UI kit to upgrade; native components only',
  );
});

check('standRitualLabel differs from section', () => {
  assert.notEqual(zhCN.standRitualSection, zhCN.standRitualLabel);
  assert.ok(zhCN.prefOvertimeInsight.length > 0);
});

check('no @font-face local urls in app.wxss', () => {
  const css = fs.readFileSync(path.join(root, 'app.wxss'), 'utf8');
  assert.ok(!/@font-face\s*\{[^}]*url\s*\(\s*["']?\/fonts\//.test(css));
  assert.ok(!css.includes('.privacy-card::before'), 'no decorative privacy green bar');
  const appJs = fs.readFileSync(path.join(root, 'app.js'), 'utf8');
  assert.ok(
    !/loadFontFace\s*\(\s*\{[\s\S]*\/fonts\//.test(appJs),
    'do not loadFontFace package-local /fonts (breaks DevTools hit layer)',
  );
});

check('WeUI button / input / text tokens', () => {
  const css = fs.readFileSync(path.join(root, 'styles/weui-lite.wxss'), 'utf8');
  for (const cls of [
    'weui-btn_primary',
    'weui-btn_plain-primary',
    'weui-btn_default',
    'weui-btn_plain-default',
    'weui-btn_text',
    'weui-btn_warn',
    'weui-input',
    'weui-textarea',
    'weui-text_title',
    'weui-text_tips',
    'weui-text_link',
    'weui-btn-area',
  ]) {
    assert.ok(css.includes(`.${cls}`), `missing .${cls}`);
  }
  const app = fs.readFileSync(path.join(root, 'app.wxss'), 'utf8');
  assert.ok(app.includes('--link:'));
  assert.ok(app.includes('--placeholder:'));
  assert.ok(app.includes('--ft:'));
});

check('no unsupported glassEaselWebview keys (DevTools rejects them)', () => {
  const app = JSON.parse(fs.readFileSync(path.join(root, 'app.json'), 'utf8'));
  // Do NOT enable lazyCodeLoading: with DevTools 2.02 + lib 3.18 it yields
  // Component wx://not-found / Page not registered (even with no custom comps).
  // Code-quality「启用组件按需注入」可忽略；本项目无自定义组件，收益可忽略。
  assert.ok(!('lazyCodeLoading' in app));
  assert.ok(!('glassEaselWebview' in app));
  assert.ok(!('componentFramework' in app));
  for (const rel of [
    'pages/index/index.json',
    'pages/records/records.json',
    'pages/mine/mine.json',
    'pages/legal/legal.json',
    'pages/webview/webview.json',
    'pages/growth/card.json',
  ]) {
    const page = JSON.parse(fs.readFileSync(path.join(root, rel), 'utf8'));
    assert.ok(!('glassEaselWebview' in page), rel);
    assert.ok(!('componentFramework' in page), rel);
    assert.ok(
      !('usingComponents' in page) ||
        Object.keys(page.usingComponents || {}).length > 0,
      `${rel}: omit empty usingComponents`,
    );
  }
  const priv = JSON.parse(
    fs.readFileSync(path.join(root, 'project.private.config.json'), 'utf8'),
  );
  assert.equal(priv.setting.useGlassEaselForWxml, false);
});

check('no deprecated text selectable attribute', () => {
  const files = [];
  function walk(dir) {
    for (const name of fs.readdirSync(dir)) {
      const p = path.join(dir, name);
      const st = fs.statSync(p);
      if (st.isDirectory()) {
        if (name === 'node_modules' || name === 'scripts') continue;
        walk(p);
      } else if (name.endsWith('.wxml')) {
        files.push(p);
      }
    }
  }
  walk(root);
  for (const file of files) {
    const wxml = fs.readFileSync(file, 'utf8');
    assert.ok(
      !/\sselectable(\s|=|>)/.test(wxml),
      `${path.relative(root, file)}: use user-select instead of deprecated selectable`,
    );
  }
});

check('no privacy consent gate', () => {
  assert.ok(!fs.existsSync(path.join(root, 'pages/boot')));
  assert.ok(!fs.existsSync(path.join(root, 'services/privacy.js')));
  assert.ok(!fs.existsSync(path.join(root, 'behaviors/privacyGuard.js')));
  assert.ok(fs.existsSync(path.join(root, 'behaviors/pageLifecycle.js')));
  const prefs = require('../utils/prefs.js');
  assert.equal(typeof prefs.isPrivacyAccepted, 'undefined');
  assert.equal(typeof prefs.setPrivacyAccepted, 'undefined');
});

check('mine sheets use root-portal and global sheet styles', () => {
  const wxml = fs.readFileSync(path.join(root, 'pages/mine/mine.wxml'), 'utf8');
  assert.ok(wxml.includes('<root-portal'), 'root-portal required for sheets');
  assert.ok(!/<scroll-view[^>]*\benhanced\b/.test(wxml), 'no enhanced scroll-view');
  assert.ok(wxml.includes('catchtap="onOpenCustomScenes"'), 'scene opener uses catchtap');
  assert.ok(wxml.includes('bindchange="onLocaleChange"'), 'locale uses native picker');
  assert.ok(wxml.includes('bindchange="onAmbientChange"'), 'ambient uses native picker');
  const portalIdx = wxml.indexOf('<root-portal');
  const sheetIdx = wxml.indexOf('class="sheet-mask"');
  assert.ok(sheetIdx > portalIdx, 'sheet-mask inside root-portal');
  // root-portal ignores page wxss — sheet chrome must be in app.wxss
  const appCss = fs.readFileSync(path.join(root, 'app.wxss'), 'utf8');
  assert.ok(appCss.includes('.sheet-mask'), 'sheet-mask styles in app.wxss');
  assert.ok(appCss.includes('.sheet-head'), 'sheet-head styles in app.wxss');
  assert.ok(
    /background:\s*(?:#fff(?:fff)?\b|var\(--surface)/.test(appCss),
    'sheet solid background',
  );
  const mineCss = fs.readFileSync(path.join(root, 'pages/mine/mine.wxss'), 'utf8');
  assert.ok(
    /reward-wrap[\s\S]*margin-top:\s*var\(--section-gap/.test(mineCss),
    'reward wrap must use section-gap under 关于',
  );
  assert.ok(
    /<reward theme="white"\s*\/>/.test(wxml) && !/reward[^>]*width=/.test(wxml),
    'reward uses official default width so the card stays centered',
  );
  assert.ok(
    !/\.reward-wrap\s*\{[^}]*padding:\s*0\s+var\(--pad-x/.test(mineCss),
    'reward wrap must not add side padding that offsets the native card',
  );
  const appCssScene = fs.readFileSync(path.join(root, 'app.wxss'), 'utf8');
  assert.ok(
    appCssScene.includes('.scene-sheet'),
    'scene-sheet styles must live in app.wxss for root-portal',
  );
  assert.ok(
    !mineCss.includes('scene-sheet') &&
      !fs
        .readFileSync(path.join(root, 'pages/index/index.wxss'), 'utf8')
        .includes('.scene-sheet {'),
    'scene-sheet must not remain only in page wxss',
  );
  assert.ok(!mineCss.includes('.sheet-mask'), 'do not keep sheet-mask only in page wxss');
});

check('app entry is home tab; pages use pageLifecycle', () => {
  const appJson = JSON.parse(fs.readFileSync(path.join(root, 'app.json'), 'utf8'));
  assert.equal(appJson.pages[0], 'pages/index/index', 'home must be entry');
  assert.ok(!appJson.pages.some((p) => String(p).includes('boot')));

  for (const rel of [
    'pages/index/index.js',
    'pages/records/records.js',
    'pages/mine/mine.js',
  ]) {
    const pageJs = fs.readFileSync(path.join(root, rel), 'utf8');
    assert.ok(pageJs.includes('behaviors/pageLifecycle'), `${rel} missing pageLifecycle`);
    assert.ok(!pageJs.includes('privacyGuard'), `${rel} must not use privacyGuard`);
    const wxml = fs.readFileSync(path.join(root, rel.replace('.js', '.wxml')), 'utf8');
    assert.ok(!wxml.includes('privacy-gate'), `${rel} must not overlay privacy`);
  }
  const mineWxml = fs.readFileSync(path.join(root, 'pages/mine/mine.wxml'), 'utf8');
  assert.ok(mineWxml.includes('onOpenAbout'));
  assert.ok(!mineWxml.includes('onOpenPrivacy'));
  assert.ok(!mineWxml.includes('onOpenTerms'));
  assert.ok(!mineWxml.includes('onFeedback'));
  assert.ok(!mineWxml.includes('onOpenBeian'));
  const indexWxmlHome = fs.readFileSync(path.join(root, 'pages/index/index.wxml'), 'utf8');
  assert.ok(indexWxmlHome.includes('<canvas'));
  assert.ok(indexWxmlHome.includes('onOpenSceneSheet'));
  assert.ok(indexWxmlHome.includes('class="suggested-chips"'));
  assert.ok(indexWxmlHome.includes('scroll-x'));
  const indexWxssHome = fs.readFileSync(path.join(root, 'pages/index/index.wxss'), 'utf8');
  assert.ok(indexWxssHome.includes('.suggested-chips'));
  assert.ok(indexWxssHome.includes('white-space: nowrap'));
});

check('parseRecoveryCode rejects malformed secrets', () => {
  store.clear();
  const prefs = require('../utils/prefs.js');
  const goodId = '550e8400-e29b-41d4-a716-446655440000';
  const goodSecret = 'a'.repeat(64);
  assert.ok(prefs.parseRecoveryCode(`${goodId}:${goodSecret}`));
  assert.ok(
    prefs.parseRecoveryCode(`  ${goodId} : ${goodSecret}  `),
    'strips whitespace',
  );
  assert.equal(prefs.parseRecoveryCode(''), null);
  assert.equal(prefs.parseRecoveryCode('nocolon'), null);
  assert.equal(prefs.parseRecoveryCode(`${goodId}:short`), null);
  assert.equal(
    prefs.parseRecoveryCode(`00000000-0000-0000-0000-000000000000:${goodSecret}`),
    null,
    'rejects nil UUID version',
  );
  assert.equal(
    prefs.parseRecoveryCode(
      `00000000-0000-4000-8000-000000000000:${'0'.repeat(64)}`,
    ),
    null,
    'rejects broken CSPRNG all-zero code',
  );
  assert.equal(
    prefs.parseRecoveryCode(`${goodId}:${'g'.repeat(64)}`),
    null,
    'rejects non-hex secret',
  );
});

check('ensureDeviceCredentials regenerates all-zero data codes', async () => {
  store.clear();
  global.getApp = () => ({ globalData: {} });
  const prefs = require('../utils/prefs.js');
  const cloudSync = require('../utils/cloudSync.js');
  prefs.setDeviceCredentials(
    '00000000-0000-4000-8000-000000000000',
    '0'.repeat(64),
  );
  assert.ok(
    cloudSync.isWeakDeviceCredentials(
      prefs.getDeviceId(),
      prefs.getDeviceSecret(),
    ),
  );
  const creds = await cloudSync.ensureDeviceCredentials();
  assert.ok(creds.deviceId);
  assert.ok(creds.deviceSecret);
  assert.ok(!cloudSync.isWeakDeviceCredentials(creds.deviceId, creds.deviceSecret));
  assert.notEqual(creds.deviceId, '00000000-0000-4000-8000-000000000000');
  assert.ok(!/^0+$/.test(creds.deviceSecret));
  const code = prefs.formatRecoveryCode();
  assert.ok(code.includes(':'));
  assert.ok(!code.startsWith('00000000-0000-4000-8000'));
});

check('CSV escapes formula injection', () => {
  store.clear();
  const history = require('../utils/history.js');
  const cell = history.escapeCsvCell;
  assert.equal(cell('=1+1'), "'=1+1");
  assert.equal(cell('+cmd'), "'+cmd");
  assert.equal(cell('-2'), "'-2");
  assert.equal(cell('@SUM'), "'@SUM");
  assert.equal(cell('ok,quote"x'), '"ok,quote""x"');
  history.recordSession(120000, '=evil');
  const csv = history.exportHistoryCsv((row) => row.sceneId, 'Time,Scene,Planned,Actual');
  assert.ok(csv.includes("'=evil"), csv);
});

check('history getHistory skips rewrite when unchanged', () => {
  store.clear();
  const history = require('../utils/history.js');
  history.replaceAll([
    { id: 'a', at: Date.now(), minutes: 5, sceneId: 'toilet', elapsedMs: 300000 },
  ]);
  let writes = 0;
  const orig = wx.setStorageSync;
  wx.setStorageSync = (key, value) => {
    writes += 1;
    orig.call(wx, key, value);
  };
  history.getHistory();
  history.getHistory();
  wx.setStorageSync = orig;
  assert.equal(writes, 0, 'no rewrite when prune is noop');
});

check('cloudSync register body excludes credentials', () => {
  const src = fs.readFileSync(path.join(root, 'utils/cloudSync.js'), 'utf8');
  assert.ok(src.includes("request('POST', '/register', {})"));
  assert.ok(src.includes("'X-Device-Id'"));
  assert.ok(src.includes("'X-Device-Secret'"));
  assert.ok(!/register[\s\S]{0,120}deviceSecret\s*:/.test(src));
  assert.ok(src.includes('ensureDeviceCredentials'));
  assert.ok(src.includes('markCloudDown'));
  assert.ok(src.includes('isCloudDown'));
  assert.ok(src.includes('withDeviceAuth'));
  assert.ok(src.includes('status === 503'));
});

check('p0 ritual / alert / overtime packs', () => {
  store.clear();
  const p0 = require('../utils/p0Features.js');
  p0.setStandRitual(p0.RITUAL_OFF);
  assert.equal(p0.getStandRitual(), p0.RITUAL_OFF);
  p0.setStandRitual(p0.RITUAL_BASIC);
  assert.equal(p0.getStandRitual(), p0.RITUAL_BASIC);
  p0.setAlertProfile(p0.PROFILE_QUIET);
  assert.equal(p0.getAlertProfile(), p0.PROFILE_QUIET);
  p0.setShowOvertimeInsight(false);
  assert.equal(p0.getShowOvertimeInsight(), false);
  p0.setShowOvertimeInsight(true);
  assert.equal(p0.getShowOvertimeInsight(), true);
  const stats = p0.recordOvertime(90000);
  assert.ok(stats.count >= 1);
  assert.equal(p0.insightMinutes(90000), 2);
});

check('history export of 500 rows stays fast', () => {
  store.clear();
  const history = require('../utils/history.js');
  const now = Date.now();
  const rows = [];
  for (let i = 0; i < 500; i += 1) {
    rows.push({
      id: `row_${i}`,
      at: now - i * 1000,
      minutes: 5,
      sceneId: i % 2 === 0 ? 'toilet' : '=cmd',
      elapsedMs: 300000,
    });
  }
  history.replaceAll(rows);
  const t0 = Date.now();
  const csv = history.exportHistoryCsv((r) => r.sceneId, 'a,b,c,d');
  const elapsed = Date.now() - t0;
  assert.ok(csv.split('\n').length >= 500);
  assert.ok(elapsed < 250, `export took ${elapsed}ms`);
});

check('upload private key ignored by packOptions', () => {
  const cfg = JSON.parse(
    fs.readFileSync(path.join(root, 'project.config.json'), 'utf8'),
  );
  const ignore = (cfg.packOptions && cfg.packOptions.ignore) || [];
  assert.ok(
    ignore.some((p) => {
      const v = String((p && p.value) || p);
      return v.includes('private') || v.includes('.key');
    }),
    'packOptions should ignore upload key',
  );
});

check('retention prefs + milestones (no knowledge)', () => {
  store.clear();
  const retention = require('../utils/retention.js');
  assert.equal(retention.getNudgeEnabled(), false);
  retention.setNudgeEnabled(true);
  assert.equal(retention.getNudgeEnabled(), true);
  assert.equal(retention.setNudgeHour(9), 9);
  assert.equal(retention.getNudgeHour(), 9);
  assert.equal(
    retention.setNudgeDays(retention.NUDGE_DAYS_WEEKDAYS),
    retention.NUDGE_DAYS_WEEKDAYS,
  );
  assert.equal(retention.milestoneForStreak(7), 7);
  assert.equal(retention.nextMilestone(7), 14);
  assert.equal(retention.consumeNewMilestone(7), 7);
  assert.equal(retention.consumeNewMilestone(7), null);
  assert.equal(typeof retention.dailyTipForToday, 'undefined');
  assert.equal(typeof retention.tipBySlug, 'undefined');
  const snap = retention.retentionSnapshot();
  assert.ok(!('tip' in snap));
  const payload = retention.retentionPrefsPayload();
  assert.equal(payload.nudgeEnabled, true);
  assert.equal(payload.nudgeHour, 9);
  retention.applyRetentionPrefs({
    nudgeEnabled: false,
    nudgeHour: 11,
    nudgeDays: retention.NUDGE_DAYS_EVERYDAY,
  });
  assert.equal(retention.getNudgeEnabled(), false);
  assert.equal(retention.getNudgeHour(), 11);

  const app = JSON.parse(fs.readFileSync(path.join(root, 'app.json'), 'utf8'));
  assert.ok(!app.pages.some((p) => String(p).includes('knowledge')));
  assert.ok(fs.existsSync(path.join(root, 'utils/retention.js')));
  assert.ok(!fs.existsSync(path.join(root, 'utils/knowledge.js')));
  assert.ok(!fs.existsSync(path.join(root, 'pages/knowledge')));

  const cloudSrc = fs.readFileSync(path.join(root, 'utils/cloudSync.js'), 'utf8');
  assert.ok(cloudSrc.includes('retentionPrefsPayload'));
  assert.ok(cloudSrc.includes('applyRetentionPrefs'));

  const appJs = fs.readFileSync(path.join(root, 'app.js'), 'utf8');
  assert.ok(appJs.includes('subscribeTmplIds'));

  const mineWxml = fs.readFileSync(
    path.join(root, 'pages/mine/mine.wxml'),
    'utf8',
  );
  assert.ok(mineWxml.includes('onToggleNudge'));
  assert.ok(!mineWxml.includes('onOpenKnowledge'));
  assert.ok(!mineWxml.includes('knowledgeSection'));
  assert.ok(!mineWxml.includes('knowledge-entry'));
  assert.ok(!mineWxml.includes('onRequestSubscribe'));

  const indexWxml = fs.readFileSync(
    path.join(root, 'pages/index/index.wxml'),
    'utf8',
  );
  assert.ok(!indexWxml.includes('daily-tip'));
  assert.ok(indexWxml.includes('scene-block'));
  assert.ok(!indexWxml.includes('week-insight'));
  assert.ok(indexWxml.includes('nudge-banner'));
  assert.ok(indexWxml.includes('milestone-banner'));

  const recordsJs = fs.readFileSync(
    path.join(root, 'pages/records/records.js'),
    'utf8',
  );
  assert.ok(recordsJs.includes("require('../../utils/mpGrowth')"));
  assert.ok(recordsJs.includes('buildShareAppMessage'));
  assert.ok(recordsJs.includes('onShareTimeline'));
  assert.ok(recordsJs.includes('onOpenShareCard'));
  assert.ok(recordsJs.includes('weekInsightEmpty'));
  assert.ok(recordsJs.includes('weekInsightVisible: true'));
  assert.ok(recordsJs.includes("require('../../utils/systemInfo')"));
  assert.ok(!recordsJs.includes('getSystemInfoSync'));

  const recordsWxml = fs.readFileSync(
    path.join(root, 'pages/records/records.wxml'),
    'utf8',
  );
  assert.ok(recordsWxml.includes('insight-cell'));
  assert.ok(recordsWxml.includes('weekInsightTitle'));
  assert.ok(recordsWxml.includes('weekInsightLine'));

  for (const key of [
    'knowledgeSection',
    'knowledgeHint',
    'knowledgeIntro',
    'knowledgeRelated',
    'dailyTipLabel',
    'tipMyths',
    'tipDoctor',
  ]) {
    assert.ok(!zhCN[key], `zh_CN should not keep ${key}`);
    assert.ok(!en[key], `en should not keep ${key}`);
  }
});

check('mp growth helpers + pages', () => {
  const growth = require('../utils/mpGrowth.js');
  const subscribeNudge = require('../utils/subscribeNudge.js');
  assert.ok(typeof growth.buildShareAppMessage === 'function');
  assert.ok(typeof growth.buildShareTimeline === 'function');
  assert.ok(typeof growth.buildFavorites === 'function');
  assert.ok(typeof growth.parseBootQuery === 'function');
  assert.ok(typeof growth.parseLaunchOptions === 'function');
  assert.ok(typeof growth.deepLinkPath === 'function');
  const sceneFilter = require('../utils/sceneListFilter.js');
  assert.ok(typeof sceneFilter.flattenSceneRows === 'function');
  assert.ok(typeof sceneFilter.filterSceneRows === 'function');
  assert.ok(typeof sceneFilter.dedupeRowsById === 'function');
  {
    const dupRows = [
      { id: 'toilet', groupId: 'suggested', title: '如厕' },
      { id: 'toilet', groupId: 'daily', title: '如厕' },
      { id: 'brush', groupId: 'daily', title: '刷牙' },
    ];
    const all = sceneFilter.filterSceneRows(dupRows, {});
    assert.equal(all.length, 2, '全部视图须按 id 去重');
    assert.equal(all[0].id, 'toilet');
    assert.equal(all[1].id, 'brush');
    const dailyOnly = sceneFilter.filterSceneRows(dupRows, { groupId: 'daily' });
    assert.equal(dailyOnly.length, 2, '单分组不过度去重');
  }
  const groupShare = require('../utils/groupShare.js');
  assert.ok(typeof groupShare.captureFromShareResult === 'function');
  const systemInfo = require('../utils/systemInfo.js');
  assert.ok(typeof systemInfo.getWindowWidth === 'function');
  assert.ok(typeof systemInfo.getPixelRatio === 'function');
  assert.ok(typeof systemInfo.rpxToPx === 'function');
  assert.ok(!fs.existsSync(path.join(root, 'widget')));
  assert.ok(typeof growth.checkAddedToMyMiniProgram === 'function');
  assert.ok(typeof growth.readSubscribeMainStatus === 'function');
  const shareCard = require('../utils/shareCard.js');
  assert.strictEqual(shareCard.resolveVariant({ count: 0, streak: 0 }), 'empty');
  assert.ok(typeof shareCard.drawWeeklyCard === 'function');
  const shareCardSrc = fs.readFileSync(path.join(root, 'utils/shareCard.js'), 'utf8');
  assert.ok(
    !shareCardSrc.includes('deepLinkPath'),
    'share card must not paint deep-link paths',
  );
  const dispatch = require('../utils/subscribeDispatch.js');
  assert.ok(typeof dispatch.enqueue === 'function');
  assert.ok(typeof dispatch.flushOnce === 'function');
  const cloudSync = require('../utils/cloudSync.js');
  assert.ok(typeof cloudSync.authenticatedPost === 'function');
  assert.ok(typeof cloudSync.clearCloudDown === 'function');
  const prefsMod = require('../utils/prefs.js');
  assert.ok(typeof prefsMod.getWarnMinute === 'function');
  assert.ok(typeof prefsMod.setWarnMinute === 'function');
  assert.ok(typeof prefsMod.isScenePackOnboarded === 'function');
  assert.ok(typeof prefsMod.markScenePackOnboarded === 'function');
  const cardJs = fs.readFileSync(path.join(root, 'pages/growth/card.js'), 'utf8');
  assert.ok(cardJs.includes('Math.min(2'), 'share card must cap canvas dpr');
  const mineWxmlWarn = fs.readFileSync(path.join(root, 'pages/mine/mine.wxml'), 'utf8');
  assert.ok(mineWxmlWarn.includes('onToggleWarnMinute'));
  assert.ok(mineWxmlWarn.includes('prefWarnMinute'));
  const indexJsWarn = fs.readFileSync(path.join(root, 'pages/index/index.js'), 'utf8');
  assert.ok(indexJsWarn.includes('fireWarnMinuteIfNeeded'));
  const flushSrc = fs.readFileSync(path.join(root, 'utils/subscribeDispatch.js'), 'utf8');
  assert.ok(flushSrc.includes('authenticatedPost'));
  assert.ok(flushSrc.includes('isCloudDown'));
  assert.deepStrictEqual(growth.parseBootQuery({ scene: 'toilet', start: '1' }), {
    scene: 'toilet',
    start: true,
  });
  assert.deepStrictEqual(growth.parseBootQuery({ scene: '99999', start: '0' }), {
    scene: '',
    start: false,
  });
  assert.strictEqual(
    growth.deepLinkPath('toilet', true),
    '/pages/index/index?scene=toilet&start=1',
  );
  const msg = growth.buildShareAppMessage({ scene: 'toilet', start: true });
  assert.ok(msg.path.includes('scene=toilet'));
  assert.ok(msg.path.includes('start=1'));
  assert.ok(msg.title);
  assert.ok(msg.title.includes('点开即开始') || msg.title.includes('tap to start'));
  assert.ok(msg.imageUrl);
  const msgDefault = growth.buildShareAppMessage({ scene: 'toilet' });
  assert.ok(msgDefault.path.includes('start=1'), 'share defaults to one-tap start');
  const tl = growth.buildShareTimeline({ scene: 'toilet', start: false });
  assert.ok(tl.query.includes('scene=toilet'));
  assert.ok(tl.query.includes('start=0'));
  const indexShareJs = fs.readFileSync(path.join(root, 'pages/index/index.js'), 'utf8');
  assert.ok(indexShareJs.includes('start: true'));
  assert.ok(!/buildShareAppMessage\(\{\s*scene,\s*start:\s*false\s*\}\)/.test(indexShareJs));
  const mineShareJs = fs.readFileSync(path.join(root, 'pages/mine/mine.js'), 'utf8');
  assert.ok(mineShareJs.includes("buildShareAppMessage({ scene: 'toilet', start: true })"));
  assert.ok(Array.isArray(subscribeNudge.getTmplIds()));
  assert.ok(subscribeNudge.getMainTmplId());
  assert.ok(typeof subscribeNudge.getMilestoneTmplId === 'function');
  assert.ok(typeof subscribeNudge.getTimerEndTmplId === 'function');
  assert.ok(typeof subscribeNudge.buildTimerEndSubscribeData === 'function');
  if (subscribeNudge.getTimerEndTmplId()) {
    assert.strictEqual(
      subscribeNudge.getTmplIds()[0],
      subscribeNudge.getTimerEndTmplId(),
      'timer_end template should lead authorize sheet',
    );
  }
  // Template IDs may be empty until ops fills 公众平台 IDs.
  if (!subscribeNudge.getMilestoneTmplId()) {
    assert.ok(subscribeNudge.buildMilestoneSubscribeData() === null);
  }
  if (!subscribeNudge.getTimerEndTmplId()) {
    assert.ok(subscribeNudge.buildTimerEndSubscribeData() === null);
  }

  const appJsonGrowth = JSON.parse(
    fs.readFileSync(path.join(root, 'app.json'), 'utf8'),
  );
  assert.ok(appJsonGrowth.pages.includes('pages/growth/card'));
  assert.ok(!Object.prototype.hasOwnProperty.call(appJsonGrowth, 'widgets'));

  for (const rel of [
    'utils/mpGrowth.js',
    'utils/shareCard.js',
    'pages/growth/card.js',
    'pages/growth/card.wxml',
    'pages/growth/card.wxss',
    'pages/growth/card.json',
    'assets/share.png',
  ]) {
    assert.ok(fs.existsSync(path.join(root, rel)), `missing ${rel}`);
  }

  const mineWxml = fs.readFileSync(path.join(root, 'pages/mine/mine.wxml'), 'utf8');
  assert.ok(mineWxml.includes('mpGrowthSection'));
  assert.ok(!mineWxml.includes('onAddToMineGuide'));
  assert.ok(mineWxml.includes('onOpenSubscribeSetting'));
  assert.ok(!mineWxml.includes('open-type="contact"'));
  assert.ok(mineWxml.includes('official-account') || mineWxml.includes('onOpenOfficialAccountHint'));
  assert.ok(!mineWxml.includes('onDesktopHint'));
  assert.ok(!mineWxml.includes('mpDesktopEntry'));
  assert.ok(mineWxml.includes('mpOfficialAccount'));
  assert.ok(mineWxml.includes('onOpenChannels'));
  assert.ok(!mineWxml.includes('mpOfficialAccountHint'));
  assert.ok(!mineWxml.includes('mpCustomerService'));
  assert.ok(!mineWxml.includes('weeklyShareCard'));
  assert.ok(!mineWxml.includes('onOpenShareCard'));
  assert.ok(mineWxml.includes('profileSectionTitle') || mineWxml.includes('profile-cell-active'));

  const cardWxml = fs.readFileSync(
    path.join(root, 'pages/growth/card.wxml'),
    'utf8',
  );
  assert.ok(cardWxml.includes('shareCanvas'));
  assert.ok(cardWxml.includes('open-type="share"'));
  assert.ok(cardWxml.includes('onTimelineHint'));
  assert.ok(!cardWxml.includes('deepLink'));
  assert.ok(!cardWxml.includes('onCopyLink'));
  assert.ok(!cardWxml.includes('mpDeepLink'));
  assert.ok(!cardWxml.includes('wxacodeTip'), 'card page must not show wxacode tip');
  assert.ok(!cardWxml.includes('mpWxacodeTip'));

  const mineJs = fs.readFileSync(path.join(root, 'pages/mine/mine.js'), 'utf8');
  assert.ok(mineJs.includes("require('../../utils/mpGrowth')"));
  assert.ok(mineJs.includes('refreshGrowthStatus'));
  assert.ok(mineJs.includes('onShareTimeline'));
  assert.ok(mineJs.includes('onRequestSubscribe'));

  const indexJs = fs.readFileSync(path.join(root, 'pages/index/index.js'), 'utf8');
  assert.ok(indexJs.includes('parseLaunchOptions'));
  assert.ok(indexJs.includes('applyBootQueryOnce'));
  assert.ok(indexJs.includes('onShareTimeline'));
  assert.ok(indexJs.includes('maybePromptAddMine'));
  assert.ok(indexJs.includes('maybePromptFavorite'));
  assert.ok(indexJs.includes('onOpenSceneSheet'));
  assert.ok(indexJs.includes('onHomeLongPress'));
  assert.ok(indexJs.includes('requestSubscribeOnTimerStart'));
  assert.ok(indexJs.includes('reopenCanvasSoon'));
  assert.ok(
    /onCloseSceneSheet[\s\S]*reopenCanvasSoon/.test(indexJs),
    'closing scene sheet must remount dial canvas',
  );
  assert.ok(!indexJs.includes('onBannerSubscribe'));
  const indexWxml = fs.readFileSync(path.join(root, 'pages/index/index.wxml'), 'utf8');
  assert.ok(indexWxml.includes('scene-sheet'));
  assert.ok(indexWxml.includes('bindlongpress="onHomeLongPress"'));
  assert.ok(!indexWxml.includes('onBannerSubscribe'));
  assert.ok(indexWxml.includes('scenesLabel'));

  const recordsWxml = fs.readFileSync(
    path.join(root, 'pages/records/records.wxml'),
    'utf8',
  );
  assert.ok(recordsWxml.includes('onOpenShareCard'));
  assert.ok(recordsWxml.includes('insightTapShare'));
  assert.ok(!recordsWxml.includes('weeklyShareCard'));

  for (const key of [
    'mpGrowthSection',
    'mpAddToMine',
    'mpAddToMineGuide',
    'mpSubscribeStatus',
    'mpTimerEndTitle',
    'mpTimerEndHint',
    'mpShareStartTitle',
    'timerEndSubscribeReady',
    'timerEndSubscribeTip',
    'weeklyShareCard',
    'mpCustomerService',
    'mpFavoriteHint',
    'mpShareCardHint',
  ]) {
    assert.ok(zhCN[key], `zh_CN missing ${key}`);
    assert.ok(en[key], `en missing ${key}`);
    assert.ok(zhTW[key], `zh_TW missing ${key}`);
  }
  assert.ok(mineJs.includes('mpTimerEndTitle'));
  assert.ok(mineJs.includes('getTimerEndTmplId'));
  assert.ok(indexJs.includes('timerEndSubscribeReady'));
});

if (failed) {
  console.error(`\n${failed} check(s) failed`);
  process.exit(1);
}
console.log('\nAll checks passed.');
