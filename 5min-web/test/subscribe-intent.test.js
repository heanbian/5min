'use strict';

const { describe, it } = require('node:test');
const assert = require('node:assert/strict');
const {
  sanitizeSubscribeIntent,
  sanitizeSubscribeIntents,
  MAX_BATCH,
} = require('../bizjs/subscribe-intent');

describe('subscribe-intent sanitize', () => {
  it('accepts daily, milestone, and timer_end intents', () => {
    const daily = sanitizeSubscribeIntent({
      id: 'a1',
      kind: 'daily',
      tmplId: 'TMPL_DAILY',
      data: { thing1: { value: '今日打卡' } },
      at: 1000,
    });
    assert.ok(daily);
    assert.equal(daily.kind, 'daily');
    assert.equal(daily.data.thing1.value, '今日打卡');

    const milestone = sanitizeSubscribeIntent({
      id: 'b2',
      kind: 'milestone',
      tmplId: 'TMPL_M',
      data: { thing2: { value: '7 天' } },
    });
    assert.ok(milestone);
    assert.equal(milestone.kind, 'milestone');

    const timerEnd = sanitizeSubscribeIntent({
      id: 'c3',
      kind: 'timer_end',
      tmplId: 'TMPL_END',
      data: {
        thing1: { value: '如厕' },
        time2: { value: '2026年12月18日 09:50' },
        thing3: { value: '时间到了' },
      },
      clientAtMs: 2000,
    });
    assert.ok(timerEnd);
    assert.equal(timerEnd.kind, 'timer_end');
    assert.equal(timerEnd.at, 2000);
  });

  it('rejects invalid kind / empty data / oversize batch', () => {
    assert.equal(
      sanitizeSubscribeIntent({
        id: 'x',
        kind: 'promo',
        tmplId: 'T',
        data: { a: { value: '1' } },
      }),
      null
    );
    assert.equal(
      sanitizeSubscribeIntent({
        id: 'x',
        kind: 'daily',
        tmplId: 'T',
        data: {},
      }),
      null
    );
    const many = Array.from({ length: MAX_BATCH + 5 }, (_, i) => ({
      id: `id_${i}`,
      kind: 'daily',
      tmplId: 'T',
      data: { thing1: { value: 'x' } },
    }));
    assert.equal(sanitizeSubscribeIntents(many).length, MAX_BATCH);
  });

  it('dedupes by id within a batch', () => {
    const list = sanitizeSubscribeIntents([
      { id: 'same', kind: 'daily', tmplId: 'T', data: { a: { value: '1' } } },
      { id: 'same', kind: 'daily', tmplId: 'T', data: { a: { value: '2' } } },
      { id: 'other', kind: 'daily', tmplId: 'T', data: { a: { value: '3' } } },
    ]);
    assert.equal(list.length, 2);
    assert.equal(list[0].data.a.value, '1');
  });
});
