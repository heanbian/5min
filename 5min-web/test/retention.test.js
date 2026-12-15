'use strict';

const { describe, it } = require('node:test');
const assert = require('node:assert/strict');
const path = require('node:path');
const { pathToFileURL } = require('node:url');

const retentionUrl = pathToFileURL(
  path.join(__dirname, '../public/js/retention.js'),
).href;

describe('retention helpers', async () => {
  // Isolate localStorage for ESM module under test.
  const store = new Map();
  globalThis.localStorage = {
    getItem: (k) => (store.has(k) ? store.get(k) : null),
    setItem: (k, v) => {
      store.set(String(k), String(v));
    },
    removeItem: (k) => {
      store.delete(String(k));
    },
  };

  const retention = await import(retentionUrl);

  it('milestone ladder', () => {
    assert.equal(retention.milestoneForStreak(0), 0);
    assert.equal(retention.milestoneForStreak(2), 0);
    assert.equal(retention.milestoneForStreak(3), 3);
    assert.equal(retention.milestoneForStreak(10), 7);
    assert.equal(retention.milestoneForStreak(30), 30);
    assert.equal(retention.nextMilestone(0), 3);
    assert.equal(retention.nextMilestone(7), 14);
    assert.equal(retention.nextMilestone(30), null);
  });

  it('consumeNewMilestone once per threshold', () => {
    store.clear();
    assert.equal(retention.consumeNewMilestone(7), 7);
    assert.equal(retention.consumeNewMilestone(7), null);
    assert.equal(retention.consumeNewMilestone(8), null);
    assert.equal(retention.consumeNewMilestone(14), 14);
  });

  it('nudge prefs round-trip', () => {
    store.clear();
    assert.equal(retention.getNudgeEnabled(), false);
    retention.setNudgeEnabled(true);
    retention.setNudgeHour(21);
    retention.setNudgeDays('weekdays');
    assert.deepEqual(retention.retentionPrefsPayload(), {
      nudgeEnabled: true,
      nudgeHour: 21,
      nudgeDays: 'weekdays',
      focusQuietEnabled: false,
      focusQuietStart: 22,
      focusQuietEnd: 7,
    });
    retention.applyRetentionPrefs({
      nudgeEnabled: false,
      nudgeHour: 8,
      nudgeDays: 'weekends',
      focusQuietEnabled: true,
      focusQuietStart: 22,
      focusQuietEnd: 7,
    });
    assert.equal(retention.getNudgeEnabled(), false);
    assert.equal(retention.getNudgeHour(), 8);
    assert.equal(retention.getNudgeDays(), 'weekends');
    assert.equal(retention.getFocusQuietEnabled(), true);
    assert.equal(retention.getFocusQuietStart(), 22);
    assert.equal(retention.getFocusQuietEnd(), 7);
    // Atomic swap must not no-op when applying reversed window.
    retention.applyRetentionPrefs({ focusQuietStart: 7, focusQuietEnd: 22 });
    assert.equal(retention.getFocusQuietStart(), 7);
    assert.equal(retention.getFocusQuietEnd(), 22);
    // Equal hours rejected by single setters.
    assert.equal(retention.setFocusQuietStart(22), 7);
    assert.equal(retention.getFocusQuietStart(), 7);
  });

  it('isNudgeDay modes', () => {
    // 2026-12-02 is Wednesday
    const wed = new Date(2026, 11, 2, 12, 0, 0);
    const sat = new Date(2026, 11, 5, 12, 0, 0);
    assert.equal(retention.isNudgeDay('everyday', wed), true);
    assert.equal(retention.isNudgeDay('weekdays', wed), true);
    assert.equal(retention.isNudgeDay('weekends', wed), false);
    assert.equal(retention.isNudgeDay('weekends', sat), true);
  });

  it('daily tip rotates', () => {
    const a = retention.dailyTipForToday(Date.UTC(2026, 0, 1));
    const b = retention.dailyTipForToday(Date.UTC(2026, 0, 2));
    assert.ok(a.slug);
    assert.ok(a.titleKey);
    assert.notEqual(a.slug, b.slug);
  });
});
