'use strict';
// node --test alarm/alarm.test.js
const test = require('node:test');
const assert = require('node:assert');
const { Alarm, check, send, howLong } = require('./alarm.js');

function rig(fails = 3) {
  const r = { why: '', sent: [], broken: false, time: 0 };
  r.alarm = new Alarm({
    checkNow: async () => r.why,
    tell: async (text) => { if (r.broken) throw new Error('x'); r.sent.push(text); },
    fails, now: () => r.time, log: () => {},
  });
  r.run = async (why, times = 1) => {
    for (let i = 0; i < times; i++) { r.why = why; await r.alarm.tick(); r.time += 60000; }
  };
  return r;
}

test('a blip says nothing', async () => {
  const r = rig();
  await r.run('x', 2);
  await r.run('');
  await r.run('x', 2);
  assert.deepStrictEqual(r.sent, []);
});

test('down once, then back once', async () => {
  const r = rig();
  await r.run("it can't be reached", 10);
  assert.strictEqual(r.sent.length, 1);
  assert.match(r.sent[0], /DOWN: it can't be reached/);
  await r.run('', 3);
  assert.strictEqual(r.sent.length, 2);
  assert.match(r.sent[1], /back up \(it was down about 10 min\)/);
});

test('a message that fails is sent at the next check', async () => {
  const r = rig();
  r.broken = true;
  await r.run('x', 4);
  r.broken = false;
  await r.run('x');
  assert.strictEqual(r.sent.length, 1);
  r.broken = true;
  await r.run('');
  r.broken = false;
  await r.run('');
  assert.strictEqual(r.sent.length, 2);
});

test('check reads /health', async () => {
  const answer = (status, body) => async () => ({ status, json: async () => body });
  assert.strictEqual(await check('u', answer(200, { ok: true })), '');
  assert.match(await check('u', answer(503, { ok: false })), /503/);
  assert.match(await check('u', answer(200, { ok: false })), /no game server/);
  assert.match(await check('u', async () => { throw new Error('no'); }), /reached/);
});

test('Discord gets JSON, anything else plain text', async () => {
  const got = [];
  const ok = async (url, o) => { got.push(o.body); return { ok: true }; };
  await send('https://discord.com/api/webhooks/1/a', 'hi', ok);
  await send('https://ntfy.sh/some-topic', 'hi', ok);
  assert.strictEqual(JSON.parse(got[0]).content, '@everyone hi');
  assert.strictEqual(got[1], 'hi');
  await assert.rejects(send('https://ntfy.sh/t', 'hi', async () => ({ ok: false, status: 404 })), /404/);
});

test('howLong', () => {
  assert.strictEqual(howLong(5000), '1 min');
  assert.strictEqual(howLong(125 * 60000), '2 h 5 min');
});
