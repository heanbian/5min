/**
 * Functional verification for 5min-mp (Node, no WeChat runtime).
 * Covers privacy gate, mine sheets, prefs/cloud/history/p0, and WXML contracts.
 * Run: node scripts/functional-verify.mjs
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
const requests = [];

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
  showTabBar() {},
  hideTabBar() {},
  showModal() {},
  navigateTo(opts) {
    navigations.push(opts && opts.url);
  },
  switchTab(opts) {
    navigations.push(`switchTab:${opts && opts.url}`);
  },
  reLaunch(opts) {
    navigations.push(`reLaunch:${opts && opts.url}`);
  },
  setClipboardData(opts) {
    if (opts && typeof opts.success === 'function') opts.success();
  },
  getAppBaseInfo() {
    return { language: 'zh_CN' };
  },
  getRandomValues(opts) {
    if (opts && typeof opts.length === 'number') {
      const buf = new Uint8Array(opts.length);
      for (let i = 0; i < opts.length; i += 1) buf[i] = (i * 17 + 3) & 0xff;
      if (typeof opts.success === 'function') {
        opts.success({ randomValues: buf.buffer });
      }
      return;
    }
  },
  request(opts) {
    requests.push({
      url: opts.url,
      method: opts.method,
      header: opts.header,
      data: opts.data,
    });
    const res = {
      statusCode: 200,
      data: { success: true, data: { ok: true } },
    };
    if (typeof opts.success === 'function') opts.success(res);
  },
};

global.getApp = () => ({
  globalData: {
    privacyAccepted: false,
    pendingSceneId: null,
  },
});

let failed = 0;
function check(name, fn) {
  try {
    const ret = fn();
    if (ret && typeof ret.then === 'function') {
      return ret
        .then(() => console.log('ok ', name))
        .catch((e) => {
          failed += 1;
          console.error('FAIL', name, e && e.message ? e.message : e);
        });
    }
    console.log('ok ', name);
    return Promise.resolve();
  } catch (e) {
    failed += 1;
    console.error('FAIL', name, e && e.message ? e.message : e);
    return Promise.resolve();
  }
}

function makePageHarness() {
  return {
    data: {
      dialog: '',
      dialogTitle: '',
      maskClosable: true,
      privacyAccepted: true,
      locale: 'zh-CN',
      ambient: 'off',
      localeOptions: [],
      soundOptions: [],
    },
    _sheetOpenedAt: 0,
    _maskUnlockTimer: 0,
    setData(partial) {
      Object.assign(this.data, partial);
    },
    openSheet(dialog, extra) {
      const name = String(dialog || '');
      if (!name) return;
      this._sheetOpenedAt = Date.now();
      this.data.maskClosable = false;
      this.data.dialog = name;
      this.setData(
        Object.assign({ dialog: name, maskClosable: false }, extra || {}),
      );
      if (this._maskUnlockTimer) clearTimeout(this._maskUnlockTimer);
      this._maskUnlockTimer = setTimeout(() => {
        this._maskUnlockTimer = 0;
        if (this.data.dialog === name) {
          this.data.maskClosable = true;
          this.setData({ maskClosable: true });
        }
      }, 20);
    },
    onMaskClose() {
      if (!this.data.dialog) return;
      if (!this.data.maskClosable) return;
      if (Date.now() - (this._sheetOpenedAt || 0) < 20) return;
      this.onCloseDialog();
    },
    onCloseDialog() {
      if (this._maskUnlockTimer) {
        clearTimeout(this._maskUnlockTimer);
        this._maskUnlockTimer = 0;
      }
      this.setData({ dialog: '', maskClosable: true });
    },
    onOpenCustomScenes() {
      this.openSheet('scenes', {
        dialogTitle: '自定义场景',
        sceneRows: [],
      });
    },
    onFeedback() {
      this.openSheet('feedback', {
        dialogTitle: '反馈',
        feedbackEmail: 'hi@example.com',
      });
    },
    onShowRecoveryCode() {
      this.openSheet('backup', {
        dialogTitle: '备份码',
        backupCode: 'AAAA-BBBB',
      });
    },
  };
}

await check('mine WXML uses root-portal and non-enhanced scroll-view', () => {
  const wxml = fs.readFileSync(path.join(root, 'pages/mine/mine.wxml'), 'utf8');
  assert.ok(wxml.includes('<root-portal'), 'missing root-portal');
  assert.ok(wxml.includes('</root-portal>'), 'missing root-portal close');
  assert.ok(
    !/<scroll-view[^>]*\benhanced\b/.test(wxml),
    'mine scroll-view must not use enhanced (blocks fixed overlays)',
  );
  const portalIdx = wxml.indexOf('<root-portal');
  const sheetIdx = wxml.indexOf('class="sheet-mask"');
  assert.ok(portalIdx > 0 && sheetIdx > portalIdx, 'sheet-mask must be inside root-portal');
  assert.ok(wxml.includes('catchtap="onOpenCustomScenes"'));
  assert.ok(wxml.includes('catchtap="onShowRecoveryCode"'));
  assert.ok(wxml.includes('bindchange="onLocaleChange"'));
  assert.ok(wxml.includes('bindchange="onStorageChange"'));
  assert.ok(wxml.includes('bindchange="onRitualChange"'));
  const appCss = fs.readFileSync(path.join(root, 'app.wxss'), 'utf8');
  assert.ok(appCss.includes('.sheet-mask') && appCss.includes('.sheet-head'));
});

await check('mine sheet open / tap-through guard / pick close', async () => {
  const page = makePageHarness();
  page.onOpenCustomScenes();
  assert.equal(page.data.dialog, 'scenes');
  assert.equal(page.data.maskClosable, false);
  assert.equal(page.data.dialogTitle, '自定义场景');

  page.onMaskClose();
  assert.equal(page.data.dialog, 'scenes', 'tap-through must not close sheet');

  await new Promise((r) => setTimeout(r, 30));
  assert.equal(page.data.maskClosable, true);

  page.onCloseDialog();
  assert.equal(page.data.dialog, '');

  page.onFeedback();
  assert.equal(page.data.dialog, 'feedback');
  await new Promise((r) => setTimeout(r, 30));
  page.onMaskClose();
  assert.equal(page.data.dialog, '');

  page.onShowRecoveryCode();
  assert.equal(page.data.dialog, 'backup');
  assert.equal(page.data.backupCode, 'AAAA-BBBB');
});

await check('privacy boot routing + consent accept', () => {
  store.clear();
  navigations.length = 0;
  global.getApp = () => ({ globalData: { privacyAccepted: false } });
  const privacy = require('../services/privacy.js');
  const { openLegal } = require('../utils/legalDocs.js');

  assert.equal(privacy.isAccepted(), false);
  assert.equal(privacy.ensureAcceptedOrBoot(), false);
  assert.ok(navigations.some((u) => String(u).includes('reLaunch:/pages/boot/boot')));

  navigations.length = 0;
  privacy.accept();
  privacy.enterApp();
  assert.equal(privacy.isAccepted(), true);
  assert.ok(navigations.some((u) => String(u).includes('switchTab:/pages/index/index')));

  openLegal('privacy');
  assert.ok(navigations.some((u) => String(u).includes('legal?doc=privacy')));
  navigations.length = 0;
  openLegal('about');
  assert.ok(navigations.some((u) => String(u).includes('legal?doc=about')));
});

await check('tab pages use privacyGuard; consent is boot-only', () => {
  const appJson = JSON.parse(fs.readFileSync(path.join(root, 'app.json'), 'utf8'));
  assert.equal(appJson.pages[0], 'pages/boot/boot');
  const bootWxml = fs.readFileSync(path.join(root, 'pages/boot/boot.wxml'), 'utf8');
  assert.ok(bootWxml.includes('bindtap="onToggleAgree"'));
  assert.ok(!bootWxml.includes('<button'));
  assert.ok(!bootWxml.includes('<checkbox'));
  assert.ok(!bootWxml.includes('cover-view'));
  const bootJs = fs.readFileSync(path.join(root, 'pages/boot/boot.js'), 'utf8');
  assert.ok(bootJs.includes('onToggleAgree'));
  assert.ok(bootJs.includes('onAccept'));
  for (const rel of [
    'pages/index/index.js',
    'pages/records/records.js',
    'pages/mine/mine.js',
  ]) {
    const js = fs.readFileSync(path.join(root, rel), 'utf8');
    assert.ok(js.includes('privacyGuard'), `${rel} needs privacyGuard`);
    const wxml = fs.readFileSync(path.join(root, rel.replace('.js', '.wxml')), 'utf8');
    assert.ok(!wxml.includes('privacy-gate'), `${rel} must not mount privacy overlay`);
  }
  const indexWxml = fs.readFileSync(path.join(root, 'pages/index/index.wxml'), 'utf8');
  assert.ok(indexWxml.includes('<canvas'));
  assert.ok(indexWxml.includes('<picker'));
});

await check('warnMinute + focusQuiet cloud prefs parity', () => {
  store.clear();
  const prefs = require('../utils/prefs.js');
  const retention = require('../utils/retention.js');
  assert.equal(prefs.getWarnMinute(), true);
  prefs.setWarnMinute(false);
  assert.equal(prefs.getWarnMinute(), false);
  prefs.setWarnMinute(true);
  retention.setFocusQuietWindow(22, 7);
  assert.equal(retention.getFocusQuietStart(), 22);
  assert.equal(retention.getFocusQuietEnd(), 7);
  // Swap bounds must apply atomically (sequential setters would no-op).
  retention.applyRetentionPrefs({ focusQuietStart: 7, focusQuietEnd: 22 });
  assert.equal(retention.getFocusQuietStart(), 7);
  assert.equal(retention.getFocusQuietEnd(), 22);
});

await check('cloudSync keeps credentials in headers only', async () => {
  store.clear();
  requests.length = 0;
  const cloudSync = require('../utils/cloudSync.js');
  cloudSync.clearCloudDown();
  const prefs = require('../utils/prefs.js');
  prefs.setStorageMode('cloud');
  prefs.setDeviceCredentials(
    '550e8400-e29b-41d4-a716-446655440000',
    'ab'.repeat(32),
  );
  await cloudSync.pushPrefsOnly();
  // Happy path: withDeviceAuth writes /prefs directly (no unconditional /register).
  const put = requests.find((r) => String(r.url).includes('/prefs'));
  assert.ok(put, 'prefs request missing');
  assert.ok(put.header['X-Device-Id']);
  assert.ok(put.header['X-Device-Secret']);
  assert.ok(!JSON.stringify(put.data || {}).includes('deviceSecret'));
  assert.equal(put.data.prefs.warnMinute, true);
});

await check('subscribe flush honors circuit and uses auth headers', async () => {
  store.clear();
  requests.length = 0;
  const cloudSync = require('../utils/cloudSync.js');
  const dispatch = require('../utils/subscribeDispatch.js');
  const prefs = require('../utils/prefs.js');
  const nudge = require('../utils/subscribeNudge.js');
  cloudSync.clearCloudDown();
  prefs.setDeviceCredentials(
    '550e8400-e29b-41d4-a716-446655440000',
    'ab'.repeat(32),
  );
  // Seed queue even if tmpl id empty by writing storage directly.
  const payload = nudge.buildSubscribeData({}) || {
    thing1: { value: '如厕计时器' },
    time2: { value: nudge.formatRemindAt() },
    thing3: { value: '今天还没用过计时，轻触打开即可开始。' },
  };
  wx.setStorageSync('5min.subscribe_intent_queue', [
    {
      id: 't1',
      kind: 'daily',
      tmplId: 'TMPL_TEST',
      data: payload,
      at: Date.now(),
    },
  ]);
  const flushed = await dispatch.flushOnce();
  assert.equal(flushed.ok, true);
  const hit = requests.find((r) => String(r.url).includes('/subscribe-intent'));
  assert.ok(hit);
  assert.ok(hit.header['X-Device-Secret']);
  assert.ok(!JSON.stringify(hit.data || {}).includes('deviceSecret'));

  // Trip circuit then flush must skip without network.
  const prevRequest = global.wx.request;
  global.wx.request = (opts) => {
    if (typeof opts.success === 'function') {
      opts.success({
        statusCode: 503,
        data: { success: false, message: '云存储暂时不可用' },
      });
    }
  };
  try {
    wx.setStorageSync('5min.subscribe_intent_queue', [
      {
        id: 't2',
        kind: 'daily',
        tmplId: 'TMPL_TEST',
        data: payload,
        at: Date.now(),
      },
    ]);
    await assert.rejects(() => cloudSync.authenticatedPost('/subscribe-intent', { intents: [] }));
    assert.ok(cloudSync.isCloudDown());
    requests.length = 0;
    const skipped = await dispatch.flushOnce();
    assert.deepStrictEqual(skipped, { skipped: true });
    assert.equal(requests.length, 0);
  } finally {
    global.wx.request = prevRequest;
    cloudSync.clearCloudDown();
  }
});

await check('cloudSync trips circuit on 503 register', async () => {
  store.clear();
  requests.length = 0;
  const cloudSync = require('../utils/cloudSync.js');
  cloudSync.clearCloudDown();
  const prefs = require('../utils/prefs.js');
  prefs.setStorageMode('cloud');
  prefs.setDeviceCredentials(
    '550e8400-e29b-41d4-a716-446655440000',
    'ab'.repeat(32),
  );
  const prevRequest = global.wx.request;
  let hits = 0;
  global.wx.request = (opts) => {
    hits += 1;
    requests.push({
      url: opts.url,
      method: opts.method,
      header: opts.header,
      data: opts.data,
    });
    if (typeof opts.success === 'function') {
      opts.success({
        statusCode: 503,
        data: { success: false, message: '云存储暂时不可用' },
      });
    }
  };
  try {
    await assert.rejects(() => cloudSync.pushSnapshot());
    assert.ok(cloudSync.isCloudDown(), 'circuit should open after 503');
    requests.length = 0;
    const skipped = await cloudSync.syncNow();
    assert.deepStrictEqual(skipped, { skipped: true });
    assert.equal(requests.length, 0, 'no further requests while circuit open');
    assert.ok(hits >= 1);
  } finally {
    global.wx.request = prevRequest;
  }
});

await check('recovery code parse + format', () => {
  store.clear();
  const prefs = require('../utils/prefs.js');
  const goodId = '550e8400-e29b-41d4-a716-446655440000';
  const goodSecret = 'ab'.repeat(32);
  assert.ok(prefs.parseRecoveryCode(`${goodId}:${goodSecret}`));
  assert.ok(prefs.parseRecoveryCode(` ${goodId} : ${goodSecret} `));
  assert.equal(prefs.parseRecoveryCode('bad'), null);
  assert.equal(prefs.parseRecoveryCode(`${goodId}:zz`), null);
  prefs.setDeviceCredentials(goodId, goodSecret);
  assert.equal(prefs.formatRecoveryCode(), `${goodId}:${goodSecret}`);
});

await check('history CSV formula escape + prune write skip', () => {
  store.clear();
  const history = require('../utils/history.js');
  assert.equal(history.escapeCsvCell('=cmd'), "'=cmd");
  history.replaceAll([
    {
      id: 'r1',
      at: Date.now(),
      minutes: 5,
      sceneId: '+inject',
      elapsedMs: 300000,
    },
  ]);
  let writes = 0;
  const orig = wx.setStorageSync;
  wx.setStorageSync = (k, v) => {
    writes += 1;
    orig.call(wx, k, v);
  };
  history.getHistory();
  wx.setStorageSync = orig;
  assert.equal(writes, 0);
  const csv = history.exportHistoryCsv((r) => r.sceneId, 'a,b,c,d');
  assert.ok(csv.includes("'+inject"));
});

await check('p0 prefs round-trip', () => {
  store.clear();
  const p0 = require('../utils/p0Features.js');
  p0.setStandRitual(p0.RITUAL_OFF);
  assert.equal(p0.getStandRitual(), p0.RITUAL_OFF);
  p0.setAlertProfile(p0.PROFILE_SILENT);
  assert.equal(p0.getAlertProfile(), p0.PROFILE_SILENT);
  p0.setShowOvertimeInsight(false);
  assert.equal(p0.getShowOvertimeInsight(), false);
  const stats = p0.recordOvertime(120000);
  assert.ok(stats.count >= 1);
});

await check('app.wxss has no local @font-face urls', () => {
  const css = fs.readFileSync(path.join(root, 'app.wxss'), 'utf8');
  assert.ok(!/@font-face[\s\S]*url\s*\(\s*['"]?\/fonts\//.test(css));
});

await check('https allowlist still rejects open redirects', () => {
  const { isAllowedHttps } = require('../utils/openUrl.js');
  assert.equal(isAllowedHttps('https://5min.chat/privacy.html'), true);
  assert.equal(isAllowedHttps('https://evil.com/?u=https://5min.chat'), false);
});

await check('mine.js uses native pickers + sheets for complex flows', () => {
  const js = fs.readFileSync(path.join(root, 'pages/mine/mine.js'), 'utf8');
  const wxml = fs.readFileSync(path.join(root, 'pages/mine/mine.wxml'), 'utf8');
  assert.ok(js.includes('openSheet(dialog, extra)'));
  assert.ok(js.includes("openSheet('backup'"));
  assert.ok(js.includes("openSheet('feedback'"));
  assert.ok(js.includes("openSheet('scenes'"));
  assert.ok(js.includes('onLocaleChange'));
  assert.ok(js.includes('onAmbientChange'));
  assert.ok(js.includes('onStorageChange'));
  assert.ok(js.includes('onRitualChange'));
  assert.ok(js.includes('onAlertProfileChange'));
  assert.ok(js.includes('privacyGuard'));
  assert.ok(!js.includes('navChrome'));
  assert.ok(wxml.includes('mode="selector"'));
  assert.ok(wxml.includes('bindchange="onLocaleChange"'));
  assert.ok(js.includes('onOpenPrivacy'));
  assert.ok(js.includes('onOpenTerms'));
  assert.ok(js.includes('onOpenAbout'));
  assert.ok(js.includes("openLegal('privacy')"));
  assert.ok(js.includes("openLegal('terms')"));
  assert.ok(js.includes("openLegal('about')"));
});

if (failed) {
  console.error(`\n${failed} functional check(s) failed`);
  process.exit(1);
}
console.log('\nAll functional checks passed.');
