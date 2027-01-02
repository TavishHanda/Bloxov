// Runs the setup against a pretend Discord: node --test discord/setup.test.js
'use strict';
const test = require('node:test');
const assert = require('node:assert');
const { setup, client, LAYOUT, GUILD, P } = require('./setup.js');

// A new server after "Enable Community": #general, a voice channel, the wizard's #rules and a private channel.
function pretend({ community = true, inServer = true } = {}) {
  let next = 100;
  const s = {
    calls: [], roles: [{ id: GUILD, name: '@everyone', permissions: String(P.MENTION_EVERYONE | P.SEND) }],
    channels: [
      { id: '1', name: 'general', type: 0 }, { id: '2', name: 'General', type: 2 }, { id: '3', name: 'rules', type: 0 },
      { id: '4', name: 'alarm', type: 0, private: true },
    ],
    rules: [{ id: 'a1', name: 'Block Mention Spam', trigger_type: 5 }], messages: [],
  };
  s.api = async (method, path, body) => {
    s.calls.push({ method, path, body });
    const fail = (status) => { throw Object.assign(new Error(String(status)), { status }); };
    if (path === '/users/@me') return { id: 'bot' };
    if (path === '/oauth2/applications/@me') return { id: 'app' };
    if (path === `/guilds/${GUILD}`) {
      if (!inServer) fail(404);
      return method === 'GET' ? { features: community ? ['COMMUNITY'] : [], rules_channel_id: '3' } : {};
    }
    const add = (list, extra) => { const made = { id: String(next++), ...body, ...extra }; list.push(made); return made; };
    if (path === `/guilds/${GUILD}/roles`) return method === 'GET' ? s.roles : add(s.roles);
    if (path === `/guilds/${GUILD}/channels`) return method === 'GET' ? s.channels : add(s.channels);
    if (path === `/guilds/${GUILD}/auto-moderation/rules`) return method === 'GET' ? s.rules : add(s.rules);
    if (/\/messages/.test(path)) return method === 'GET' ? s.messages : add(s.messages, { author: { id: 'bot' } });
    const channel = /^\/channels\/(\w+)$/.exec(path);
    if (channel) {
      const c = s.channels.find((x) => x.id === channel[1]);
      if (method === 'PATCH') Object.assign(c, body);
      return c;
    }
    return {};
  };
  return s;
}

const quiet = () => {};
const names = (s) => s.channels.map((c) => c.name).sort();

test('builds the whole layout, deletes and renames nothing', async () => {
  const s = pretend();
  await setup(s.api, quiet);
  for (const group of LAYOUT) for (const c of group.channels) assert.equal(s.channels.filter((x) => x.name === c.name).length, 1, c.name);
  assert.deepEqual(s.calls.filter((c) => c.method === 'DELETE'), []);
  assert.equal(s.channels.find((c) => c.id === '1').name, 'general');
  assert.ok(s.channels.find((c) => c.id === '1').parent_id, '#general is moved into HANG OUT');
  assert.ok(!s.calls.some((c) => c.path.startsWith('/channels/4')), 'the private channel is left alone');
  assert.equal(s.messages.length, 2);
  const onboarding = s.calls.find((c) => c.path.endsWith('/onboarding')).body;
  assert.equal(new Set(onboarding.default_channel_ids).size, 7);
});

test('the welcome is posted before #rules is locked', async () => {
  const s = pretend();
  await setup(s.api, quiet);
  const post = s.calls.findIndex((c) => c.method === 'POST' && c.path.includes('/messages'));
  const lock = s.calls.findIndex((c) => c.path === `/channels/3/permissions/${GUILD}`);
  assert.ok(post >= 0 && lock > post);
});

test('running it again makes nothing twice', async () => {
  const s = pretend();
  await setup(s.api, quiet);
  const before = [names(s), s.roles.length, s.rules.length, s.messages.length];
  await setup(s.api, quiet);
  assert.deepEqual([names(s), s.roles.length, s.rules.length, s.messages.length], before);
});

test('says what to do when the bot or Community is missing', async () => {
  await assert.rejects(setup(pretend({ inServer: false }).api, quiet), /authorize\?client_id=app&scope=bot/);
  const s = pretend({ community: false });
  await assert.rejects(setup(s.api, quiet), /Enable Community/);
  assert.ok(s.calls.every((c) => c.method === 'GET'));
});

test('waits and retries when Discord says slow down', async () => {
  const replies = [{ status: 429, ok: false, json: async () => ({ retry_after: 2 }) }, { status: 200, ok: true, json: async () => ({ a: 1 }) }];
  const waits = [];
  const api = client('t', async () => replies.shift(), async (s) => waits.push(s));
  assert.deepEqual(await api('GET', '/x'), { a: 1 });
  assert.deepEqual(waits, [2]);
});
