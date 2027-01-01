'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');
const path = require('node:path');
const { pathToFileURL } = require('node:url');

const publicJs = (name) =>
  pathToFileURL(path.join(__dirname, '../public/js', name)).href;

function mockWebStorage() {
  const make = () => {
    const map = new Map();
    return {
      getItem: (k) => (map.has(k) ? map.get(k) : null),
      setItem: (k, v) => {
        map.set(k, String(v));
      },
      removeItem: (k) => {
        map.delete(k);
      },
    };
  };
  globalThis.localStorage = make();
  globalThis.sessionStorage = make();
}

test('newer localStorage snapshot wins over a stale same-tab copy', async () => {
  mockWebStorage();
  const timer = await import(`${publicJs('timerSession.js')}?t=${Date.now()}`);
  const now = Date.now();
  const stale = {
    totalMs: 300_000,
    remainMs: 280_000,
    endAt: now + 280_000,
    running: true,
    finished: false,
    completed: false,
    activeScene: 'toilet',
    savedAt: now - 5_000,
  };
  const fresh = {
    ...stale,
    remainMs: 120_000,
    endAt: now + 120_000,
    savedAt: now,
  };
  globalThis.sessionStorage.setItem(timer.TIMER_SESSION_KEY, JSON.stringify(stale));
  globalThis.localStorage.setItem(timer.TIMER_SESSION_KEY, JSON.stringify(fresh));
  const read = timer.readTimerSession();
  assert.equal(read.endAt, fresh.endAt);
  assert.equal(read.savedAt, fresh.savedAt);
});

test('claimFinish lets only the first tab own a given end time', async () => {
  mockWebStorage();
  const bridge = await import(`${publicJs('timerBridge.js')}?t=${Date.now()}`);
  const endAt = Date.now() + 60_000;
  assert.equal(bridge.claimFinish(endAt), true);
  assert.equal(bridge.claimFinish(endAt), false);
  assert.equal(bridge.claimFinish(endAt + 1), true);
});

test('nudgeIsDue skips today when a session already exists', async () => {
  const bridge = await import(`${publicJs('timerBridge.js')}?t=${Date.now() + 1}`);
  const now = new Date('2027-01-01T20:00:00');
  const base = {
    enabled: true,
    hour: 19,
    days: 'everyday',
    todayKey: '2027-01-01',
    todayCount: 0,
  };
  assert.equal(bridge.nudgeIsDue(now, base), true);
  assert.equal(bridge.nudgeIsDue(now, { ...base, todayCount: 1 }), false);
  assert.equal(bridge.nudgeIsDue(now, { ...base, lastShownDay: '2027-01-01' }), false);
  assert.equal(bridge.nudgeIsDue(new Date('2027-01-01T18:00:00'), base), false);
});

test('ambient preference survives reload and stop clears it', async () => {
  mockWebStorage();
  const ambient = await import(`${publicJs('ambient.js')}?t=${Date.now()}`);
  assert.equal(ambient.getPreferredAmbient(), 'off');
  await ambient.setAmbientMode('rain');
  assert.equal(ambient.getPreferredAmbient(), 'rain');
  assert.equal(globalThis.localStorage.getItem('5min.ambient'), 'rain');
  const reloaded = await import(`${publicJs('ambient.js')}?t=${Date.now() + 2}`);
  assert.equal(reloaded.getPreferredAmbient(), 'rain');
  reloaded.stopAmbient();
  assert.equal(reloaded.getPreferredAmbient(), 'off');
});
