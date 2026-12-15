'use strict';

/**
 * Feature-level security + performance: SW scope, custom scenes, cloud circuit-breaker.
 */
const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const { pathToFileURL } = require('node:url');
const { performance } = require('node:perf_hooks');

const publicJs = (name) =>
  pathToFileURL(path.join(__dirname, '../public/js', name)).href;

function mockStorage() {
  const map = new Map();
  globalThis.localStorage = {
    getItem: (k) => (map.has(k) ? map.get(k) : null),
    setItem: (k, v) => {
      map.set(k, String(v));
    },
    removeItem: (k) => {
      map.delete(k);
    },
  };
}

test('service worker does not intercept API or non-GET', () => {
  const src = fs.readFileSync(path.join(__dirname, '../public/sw.js'), 'utf8');
  assert.match(src, /req\.method !== 'GET'/);
  assert.match(src, /url\.origin !== self\.location\.origin/);
  assert.equal(src.includes("pathname.startsWith('/api/')"), false);
  assert.match(src, /pathname\.startsWith\('\/js\/'\)/);
});

test('custom scene names strip markup and cap length', async () => {
  mockStorage();
  const scenes = await import(`${publicJs('custom-scenes.js')}?t=${Date.now()}`);
  assert.equal(scenes.sanitizeName('<script>alert(1)</script>'), 'scriptalert(1)/script');
  assert.equal(scenes.sanitizeName('a'.repeat(80)).length, scenes.MAX_NAME);
  const t0 = performance.now();
  for (let i = 0; i < 30; i += 1) {
    scenes.addCustomScene('场景' + i, 5 + (i % 10));
  }
  assert.ok(scenes.listCustomScenes().length <= scenes.MAX_COUNT);
  assert.ok(performance.now() - t0 < 200);
});

test('cloudSync trips circuit-breaker after repeated 503', async () => {
  mockStorage();
  globalThis.localStorage.setItem('5min.storage_mode', 'cloud');
  let n = 0;
  globalThis.fetch = async () => {
    n += 1;
    return new Response(JSON.stringify({ success: false, message: 'bad gateway' }), {
      status: 503,
      headers: { 'Content-Type': 'application/json' },
    });
  };
  const cloud = await import(`${publicJs('cloudSync.js')}?t=${Date.now() + 1}`);
  await assert.rejects(() => cloud.syncNow());
  assert.equal(n, 1);
  await cloud.pushSessionsOnly();
  assert.equal(n, 1);
});

test('cloudSync skips further fetches after transport failure', async () => {
  mockStorage();
  globalThis.localStorage.setItem('5min.storage_mode', 'cloud');
  let n = 0;
  globalThis.fetch = async () => {
    n += 1;
    throw new TypeError('Failed to fetch');
  };
  const cloud = await import(`${publicJs('cloudSync.js')}?t=${Date.now()}`);
  await assert.rejects(() => cloud.syncNow());
  assert.equal(n, 1);
  await cloud.pushSessionsOnly();
  await cloud.pushPrefsOnly();
  assert.equal(n, 1);
});

test('cloudSync does not trip circuit on a single bare 500', async () => {
  mockStorage();
  globalThis.localStorage.setItem('5min.storage_mode', 'cloud');
  let n = 0;
  globalThis.fetch = async () => {
    n += 1;
    return new Response(JSON.stringify({ success: false, message: 'error' }), {
      status: 500,
      headers: { 'Content-Type': 'application/json' },
    });
  };
  const cloud = await import(`${publicJs('cloudSync.js')}?t=${Date.now() + 3}`);
  await assert.rejects(() => cloud.pushPrefsOnly());
  assert.equal(n, 1);
  assert.equal(cloud.isCloudDown(), false);
  await assert.rejects(() => cloud.pushPrefsOnly());
  assert.equal(n, 2);
});

test('scene ranker scoring 200 sessions stays fast', async () => {
  mockStorage();
  const ranker = await import(`${publicJs('scene-ranker.js')}?t=${Date.now()}`);
  const now = Date.now();
  const sessions = [];
  for (let i = 0; i < 200; i += 1) {
    sessions.push({
      id: 's' + i,
      at: now - i * 3600_000,
      minutes: 5,
      sceneId: i % 3 === 0 ? 'toilet' : 'brush',
      elapsedMs: 300_000,
    });
  }
  const t0 = performance.now();
  const ranked = ranker.rank(sessions, ['toilet', 'brush'], now);
  const ms = performance.now() - t0;
  assert.ok(Array.isArray(ranked));
  assert.ok(ranked.length >= 1);
  assert.ok(ms < 250, 'ranker too slow: ' + ms);
});

test('local backup never restores cloud mode or secrets', async () => {
  mockStorage();
  const prefs = await import(`${publicJs('prefs.js')}?t=${Date.now() + 2}`);
  const backup = await import(`${publicJs('localBackup.js')}?t=${Date.now() + 2}`);
  prefs.setStorageMode('local');
  const parsed = backup.parseBackup(JSON.stringify({
    kind: backup.BACKUP_KIND,
    v: 1,
    prefs: { locale: 'en', storageMode: 'cloud', finishTone: true },
    history: [],
  }));
  assert.ok(parsed);
  assert.equal(backup.applyBackup(parsed), true);
  assert.equal(prefs.getStorageMode(), 'local');
  const json = backup.backupToJson();
  assert.equal(/deviceSecret|deviceId|recoveryCode/.test(json), false);
});

test('timer snapshot rejects stale, future, and oversized durations', async () => {
  mockStorage();
  globalThis.sessionStorage = globalThis.localStorage;
  const timer = await import(`${publicJs('timerSession.js')}?t=${Date.now() + 3}`);
  const now = Date.now();
  assert.equal(timer.isFreshSnapshot({ savedAt: now - timer.MAX_AGE_MS - 1, totalMs: 300_000 }, now), false);
  assert.equal(timer.isFreshSnapshot({ savedAt: now + 120_000, totalMs: 300_000 }, now), false);
  assert.equal(timer.isFreshSnapshot({ savedAt: now, totalMs: 9_999_999 }, now), false);
  const state = timer.interpretRestore({
    totalMs: 300_000,
    remainMs: Number.POSITIVE_INFINITY,
    endAt: now + 60_000,
    running: true,
    finished: false,
    completed: false,
    activeScene: '<img src=x onerror=alert(1)>',
    savedAt: now,
  }, now);
  assert.ok(state);
  assert.equal(Number.isFinite(state.remainMs), true);
  assert.ok(state.remainMs <= 300_000);
});

test('client modules do not eval or fetch absolute third-party APIs', () => {
  const files = ['cloudSync.js', 'alert.js', 'share.js', 'download.js', 'persistStorage.js', 'app.js'];
  for (const name of files) {
    const src = fs.readFileSync(path.join(__dirname, '../public/js', name), 'utf8');
    assert.equal(/eval\s*\(/.test(src), false, name + ' eval');
    assert.equal(/new Function\s*\(/.test(src), false, name + ' Function');
    assert.equal(/fetch\(\s*['"]https?:/.test(src), false, name + ' absolute fetch');
  }
  const cloud = fs.readFileSync(path.join(__dirname, '../public/js/cloudSync.js'), 'utf8');
  assert.match(cloud, /API_BASE = '\/api\/v1\/storage'/);
  const app = fs.readFileSync(path.join(__dirname, '../public/js/app.js'), 'utf8');
  assert.match(app, /timeText\.innerHTML = digitalWatchSvg/);
  assert.equal((app.match(/\.innerHTML\s*=/g) || []).length, 1);
});
