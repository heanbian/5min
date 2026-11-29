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

test('E1: running timer survives localStorage after sessionStorage is cleared', async () => {
  mockWebStorage();
  const timer = await import(`${publicJs('timerSession.js')}?t=${Date.now()}`);
  const endAt = Date.now() + 120_000;
  timer.writeTimerSession({
    totalMs: 300_000,
    remainMs: 120_000,
    endAt,
    running: true,
    finished: false,
    completed: false,
    activeScene: 'toilet',
    inOvertime: false,
    overtimeAt: 0,
    warnMinuteFired: false,
    lastRecordedSessionId: '',
  });
  globalThis.sessionStorage.removeItem(timer.TIMER_SESSION_KEY);
  const read = timer.readTimerSession();
  const state = timer.interpretRestore(read, Date.now());
  assert.ok(state);
  assert.equal(state.running, true);
  assert.equal(state.activeScene, 'toilet');
  assert.equal(state.shouldFinish, false);
  assert.ok(state.remainMs > 0);
});

test('E1: expired running snapshot asks finish once, not double-complete', async () => {
  mockWebStorage();
  const timer = await import(`${publicJs('timerSession.js')}?t=${Date.now() + 1}`);
  const now = Date.now();
  const expired = timer.interpretRestore({
    totalMs: 300_000,
    remainMs: 0,
    endAt: now - 5_000,
    running: true,
    finished: false,
    completed: false,
    activeScene: 'toilet',
    savedAt: now - 10_000,
  }, now);
  assert.equal(expired.shouldFinish, true);
  assert.equal(expired.completed, false);

  const done = timer.interpretRestore({
    totalMs: 300_000,
    remainMs: 0,
    endAt: now - 5_000,
    running: true,
    finished: true,
    completed: true,
    activeScene: 'toilet',
    overtimeAt: now - 4_000,
    lastRecordedSessionId: 'row_1',
    savedAt: now - 1_000,
  }, now);
  assert.equal(done.shouldFinish, false);
  assert.equal(done.finished, true);
  assert.equal(done.inOvertime, true);
});

test('E2: iOS Safari hint hidden in standalone or after dismiss', async () => {
  mockWebStorage();
  const persist = await import(`${publicJs('persistStorage.js')}?t=${Date.now()}`);
  const ua = 'Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Mobile/15E148 Safari/604.1';
  assert.equal(persist.shouldShowPersistHint(ua, { standalone: false }), true);
  assert.equal(persist.shouldShowPersistHint(ua, { standalone: true }), false);
  persist.dismissPersistHint();
  assert.equal(persist.shouldShowPersistHint(ua, { standalone: false }), false);
});

test('E4: wizard shows for denied, skips granted, one-shot otherwise', async () => {
  mockWebStorage();
  const persist = await import(`${publicJs('persistStorage.js')}?t=${Date.now() + 2}`);
  const now = 1_700_000_000_000;
  assert.equal(persist.shouldShowAlertWizard({ permission: 'granted', now }), false);
  assert.equal(persist.shouldShowAlertWizard({ permission: 'denied', now }), true);
  assert.equal(persist.shouldShowAlertWizard({ permission: 'default', now }), true);
  persist.dismissAlertWizard(now);
  assert.equal(persist.shouldShowAlertWizard({ permission: 'default', now: now + 1000 }), false);
  assert.equal(
    persist.shouldShowAlertWizard({ permission: 'denied', now: now + 23 * 60 * 60 * 1000 }),
    false,
  );
  assert.equal(
    persist.shouldShowAlertWizard({ permission: 'denied', now: now + 25 * 60 * 60 * 1000 }),
    true,
  );
});

test('E3: backup round-trip excludes secrets and restores history', async () => {
  mockWebStorage();
  const prefs = await import(`${publicJs('prefs.js')}?t=${Date.now()}`);
  const history = await import(`${publicJs('history.js')}?t=${Date.now()}`);
  prefs.setWarnMinute(false);
  prefs.setFinishTone(true);
  history.recordSession(300_000, 'toilet');
  const backup = await import(`${publicJs('localBackup.js')}?t=${Date.now()}`);
  const json = backup.backupToJson();
  assert.equal(json.includes('deviceSecret'), false);
  assert.equal(json.includes('5min.chat.backup'), true);
  assert.equal(backup.parseBackup('{"kind":"nope","v":1}'), null);
  assert.equal(
    backup.parseBackup(JSON.stringify({
      kind: backup.BACKUP_KIND,
      v: 1,
      deviceSecret: 'abc',
      prefs: {},
      history: [],
    })),
    null,
  );

  globalThis.localStorage = {
    getItem: () => null,
    setItem() {},
    removeItem() {},
  };
  mockWebStorage();
  const parsed = backup.parseBackup(json);
  assert.ok(parsed);
  const ok = backup.applyBackup(parsed);
  assert.equal(ok, true);
  assert.equal(prefs.getWarnMinute(), false);
  assert.ok(history.getHistory().length >= 1);
});

test('E3: nested prefs secrets and oversized backup are rejected', async () => {
  mockWebStorage();
  const backup = await import(`${publicJs('localBackup.js')}?t=${Date.now() + 9}`);
  assert.equal(
    backup.parseBackup(JSON.stringify({
      kind: backup.BACKUP_KIND,
      v: 1,
      prefs: { deviceId: 'x', locale: 'zh-CN' },
      history: [],
    })),
    null,
  );
  assert.equal(backup.parseBackup('{"kind":"' + backup.BACKUP_KIND + '","v":1,' + 'x'.repeat(backup.MAX_BACKUP_BYTES) + '}'), null);

  const rows = [];
  for (let i = 0; i < backup.MAX_HISTORY_ROWS + 80; i += 1) {
    rows.push({ id: 'r' + i, at: 1_700_000_000_000 + i, minutes: 5, sceneId: 'toilet', elapsedMs: 300_000 });
  }
  const bulky = backup.parseBackup(JSON.stringify({
    kind: backup.BACKUP_KIND,
    v: 1,
    prefs: {},
    history: rows,
  }));
  assert.ok(bulky);
  assert.equal(bulky.history.length, backup.MAX_HISTORY_ROWS);
  assert.equal(bulky.history[0].id, 'r' + (rows.length - 1));
});

test('E5: warn-minute pref defaults on and is writable', async () => {
  mockWebStorage();
  const prefs = await import(`${publicJs('prefs.js')}?t=${Date.now() + 3}`);
  assert.equal(prefs.getWarnMinute(), true);
  prefs.setWarnMinute(false);
  assert.equal(prefs.getWarnMinute(), false);
});
