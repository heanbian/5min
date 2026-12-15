/**
 * Lightweight history module correctness + performance smoke tests.
 */
const test = require('node:test');
const assert = require('node:assert/strict');
const path = require('node:path');
const { pathToFileURL } = require('node:url');

const historyUrl = pathToFileURL(
  path.join(__dirname, '../public/js/history.js'),
).href;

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

test('history record/list/streak stay fast for 500 sessions', async () => {
  mockStorage();
  const history = await import(historyUrl);
  const t0 = Date.now();
  for (let i = 0; i < 500; i += 1) {
    history.recordSession(60_000 + (i % 7) * 1000, i % 2 === 0 ? 'toilet' : 'brush');
  }
  const list = history.getHistory();
  const streak = history.getStreak();
  const period = history.periodStats();
  const summary = history.shareSummaryValues();
  const elapsed = Date.now() - t0;
  assert.ok(list.length > 0);
  assert.equal(typeof streak, 'number');
  assert.equal(period.count, list.length);
  assert.equal(summary.count, list.length);
  assert.equal(summary.minutes, period.minutes);
  assert.equal(summary.streak, streak);
  assert.ok(elapsed < 1500, `history ops too slow: ${elapsed}ms`);
});

test('getHistory persists prune when rows expire', async () => {
  mockStorage();
  const history = await import(`${historyUrl}?t=${Date.now()}`);
  const oldAt = Date.now() - (history.HISTORY_DAYS + 2) * 24 * 60 * 60 * 1000;
  globalThis.localStorage.setItem(
    history.STORAGE_KEY,
    JSON.stringify([
      { id: 'old', at: oldAt, minutes: 5, sceneId: 'toilet', elapsedMs: 300000 },
      { id: 'new', at: Date.now(), minutes: 3, sceneId: 'toilet', elapsedMs: 180000 },
    ]),
  );
  const list = history.getHistory();
  assert.equal(list.length, 1);
  assert.equal(list[0].id, 'new');
  const stored = JSON.parse(globalThis.localStorage.getItem(history.STORAGE_KEY));
  assert.equal(stored.length, 1);
  assert.equal(stored[0].id, 'new');
});
