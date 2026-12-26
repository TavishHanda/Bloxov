'use strict';
// The front door (server/src/door.js), without a database: stand-in game servers that say which one they are.
const test = require('node:test');
const assert = require('node:assert');
const net = require('node:net');
const { Door } = require('../src/door');

const status = (online, raids, extra = {}) => ({ online, max_online: 40, raids, max_raids: 3, ...extra });

function make(servers, extra = {}) {
  let clock = 1000000;
  const door = new Door({ list: async () => ({ servers }), now: () => clock, log: () => {}, ...extra });
  return { door, tick: (ms) => { clock += ms; } };
}

test('fills servers one after the other, those with a raid free first', async () => {
  const servers = [{ seat: 1, status: status(10, 1) }, { seat: 2, status: status(0, 0) }];
  const { door } = make(servers);
  await door.refresh();
  assert.equal(door.pick(), 1);
  servers[0].status = status(20, 3);
  await door.refresh();
  assert.equal(door.pick(), 2, 'every raid taken on 1');
  servers[1].status = status(18, 3);
  await door.refresh();
  assert.equal(door.pick(), 1, 'every raid taken everywhere');
  servers[0].status = status(40, 3);
  await door.refresh();
  assert.equal(door.pick(), 2, '1 is full');
  servers[1].status = status(40, 3);
  await door.refresh();
  assert.equal(door.pick(), 0, 'all full');
  assert.equal(door.pick(2), 2, 'a named server takes its own players even when full');
});

test('an emptying server gets nobody new; a missing one is replaced; old news is dropped', async () => {
  const servers = [{ seat: 1, drain: true, status: status(5, 1) }, { seat: 2, status: status(0, 0) }];
  const { door, tick } = make(servers);
  await door.refresh();
  assert.equal(door.pick(), 2);
  assert.equal(door.pick(1), 1);
  assert.equal(door.pick(7), 2);
  servers[1].status = status(40, 3);
  await door.refresh();
  assert.equal(door.pick(), 1, 'better an emptying server than none');
  servers[1].status = status(0, 0);
  await door.refresh();
  door.list = async () => { throw new Error('down'); };
  tick(10000);
  await door.refresh();
  assert.equal(door.pick(), 2, 'the last answer stands for a while');
  tick(15000);
  assert.equal(door.pick(), 0);
  assert.equal(door.health().ok, false);
});

test('with two versions running, a game gets a server of its own version', async () => {
  const { door } = make([{ seat: 1, status: status(0, 0, { net_version: 7 }) }, { seat: 2, status: status(0, 0, { net_version: 8 }) }]);
  await door.refresh();
  assert.equal(door.pick(0, [], 8), 2);
  assert.equal(door.pick(0, [], 7), 1);
  assert.equal(door.pick(0, [], 6), 1, 'neither: a server says so');
});

test('players sent since the last count are counted', async () => {
  const { door } = make([{ seat: 1, status: status(39, 0) }, { seat: 2, status: status(0, 0) }]);
  await door.refresh();
  door.sent.set(1, 1);
  assert.equal(door.pick(), 2);
});

test('one address cannot take all the room', async () => {
  const { door, tick } = make([], { perIp: 2, newPerMinute: 3 });
  assert.equal(door.admit('a'), '');
  door.open.set('a', 2);
  assert.match(door.admit('a'), /too many/);
  assert.equal(door.admit('b'), '');
  door.open.clear();
  assert.equal(door.admit('a'), '');
  assert.match(door.admit('a'), /minute/);
  tick(60000);
  assert.equal(door.admit('a'), '');
});

test('passes a connection through, tries the next server when one is dead', async (t) => {
  const back = net.createServer((s) => s.once('data', (d) => {
    s.write(`first:${String(d).split('\r\n')[0]}|`);
    s.on('data', (more) => s.write(`echo:${more}`));
  }));
  await new Promise((r) => back.listen(0, '127.0.0.1', r));
  const { door } = make([{ seat: 1, status: status(0, 0) }, { seat: 2, status: status(0, 0) }]);
  // (seat 1's port has nobody on it)
  const targets = { 1: '127.0.0.1:1', 2: `127.0.0.1:${back.address().port}` };
  door.target = { replace: (_, seat) => targets[seat] };
  await door.refresh();
  const front = door.server();
  await new Promise((r) => front.listen(0, '127.0.0.1', r));
  t.after(() => { front.close(); back.close(); });
  const got = await new Promise((resolve, reject) => {
    const c = net.connect(front.address().port, '127.0.0.1');
    let text = '';
    c.on('error', reject);
    c.on('data', (d) => {
      text += d;
      if (text.endsWith('|')) c.write('hi');
      if (text.includes('echo:hi')) { c.destroy(); resolve(text); }
    });
    c.write('GET /s/1 HTTP/1.1\r\nHost: x\r\nConnection: Upgrade\r\nUpgrade: websocket\r\n\r\n');
  });
  assert.equal(got, 'first:GET / HTTP/1.1|echo:hi');
  await new Promise((r) => setTimeout(r, 50));
  assert.equal(door.open.size, 0, 'the count goes down again');
  const health = await fetch(`http://127.0.0.1:${front.address().port}/health`);
  assert.equal(health.status, 200);
  assert.equal((await health.json()).servers, 2);
});
