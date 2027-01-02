'use strict';
// Stash API tests against a real Postgres (CI starts one; locally set TEST_DATABASE_URL). Each run starts from an
// empty schema. Run: TEST_DATABASE_URL=postgres://postgres@127.0.0.1:5433/bloxov_test npm test

const test = require('node:test');
const assert = require('node:assert');
const http = require('node:http');
const { StashApi, checkPassword, steamFromEnvironment } = require('../src/api');
const { makeServer, migrate, makePool } = require('../src/index');

const URL = process.env.TEST_DATABASE_URL;
const PROFILE = { version: 1, money: 50000, stash_size: [8, 20], stash: [{ id: 'ak', count: 1, x: 0, y: 0 }], loadout: {} };

test('stash api', { skip: !URL && 'TEST_DATABASE_URL not set' }, async (t) => {
  const pool = makePool(URL);
  await pool.query('drop schema public cascade; create schema public');
  await migrate(pool);
  await migrate(pool); // (a second boot changes nothing)
  let clock = new Date();
  const api = new StashApi(pool, { now: () => clock });
  const fails = async (promise, code) => {
    await assert.rejects(promise, (err) => err.code === code, `expected ${code}`);
  };

  await t.test('sign up makes an account, a profile, a session and a recovery code', async () => {
    const made = await api.signup({ username: 'Tavish', password: 'correct horse', display_name: 'Tav', profile: PROFILE });
    assert.equal(made.username, 'Tavish');
    assert.equal(made.profile.money, 50000);
    assert.equal(made.revision, 1);
    assert.match(made.recovery_code, /^[A-Z2-9]{4}-[A-Z2-9]{4}-[A-Z2-9]{4}$/);
    assert.ok(made.token.length >= 40);
    const row = (await pool.query('select password_hash, recovery_hash from accounts')).rows[0];
    assert.ok(!row.password_hash.includes('correct horse') && checkPassword('correct horse', row.password_hash));
    assert.ok(!row.recovery_hash.includes(made.recovery_code));
    const sessions = (await pool.query('select token_hash from sessions')).rows;
    assert.ok(sessions.every((s) => s.token_hash !== made.token), 'tokens are stored hashed');
  });

  await t.test('sign up refuses bad names, weak passwords and taken names (any case)', async () => {
    await fails(api.signup({ username: 'ab', password: 'correct horse', profile: PROFILE }), 'bad_username');
    await fails(api.signup({ username: 'bad name!', password: 'correct horse', profile: PROFILE }), 'bad_username');
    await fails(api.signup({ username: 'Someone', password: 'short', profile: PROFILE }), 'weak_password');
    await fails(api.signup({ username: 'Someone', password: 'password123', profile: PROFILE }), 'common_password');
    await fails(api.signup({ username: 'TAVISH', password: 'correct horse', profile: PROFILE }), 'username_taken');
  });

  await t.test('sign in, wrong passwords, lockout', async () => {
    const ok = await api.login({ username: 'tavish', password: 'correct horse' });
    assert.equal(ok.username, 'Tavish');
    await fails(api.login({ username: 'tavish', password: 'wrong one!!' }), 'bad_login');
    await fails(api.login({ username: 'nobody', password: 'wrong one!!' }), 'bad_login');
    for (let i = 0; i < 9; i++) await fails(api.login({ username: 'tavish', password: 'wrong one!!' }), 'bad_login');
    await fails(api.login({ username: 'tavish', password: 'correct horse' }), 'locked');
    await pool.query('update accounts set locked_until = now() - interval \'1 minute\'');
    assert.equal((await api.login({ username: 'tavish', password: 'correct horse' })).username, 'Tavish');
  });

  await t.test('one session: a new sign-in ends the old one; remember-me resumes', async () => {
    const first = await api.login({ username: 'tavish', password: 'correct horse' });
    const resumed = await api.resume({ token: first.token });
    assert.equal(resumed.account_id, first.account_id);
    const second = await api.login({ username: 'tavish', password: 'correct horse' });
    await fails(api.resume({ token: first.token }), 'bad_session');
    assert.equal((await api.resume({ token: second.token })).username, 'Tavish');
    await api.logout({ account_id: second.account_id });
    await fails(api.resume({ token: second.token }), 'bad_session');
  });

  await t.test('saves need the current revision; raids and results are stored', async () => {
    const me = await api.login({ username: 'tavish', password: 'correct horse' });
    const next = { ...me.profile, money: 40000 };
    const saved = await api.save({ account_id: me.account_id, revision: me.revision, profile: next });
    assert.equal(saved.revision, me.revision + 1);
    await fails(api.save({ account_id: me.account_id, revision: me.revision, profile: PROFILE }), 'conflict');
    await api.save({ account_id: me.account_id, revision: saved.revision, profile: next,
      raid: { state: 'in_raid', id: 'boot1-3', snapshot: { equipment: {} } } });
    let back = await api.login({ username: 'tavish', password: 'correct horse' });
    assert.deepEqual(back.raid, { state: 'in_raid', id: 'boot1-3', snapshot: { equipment: {} } });
    assert.equal(back.profile.money, 40000);
    await api.save({ account_id: me.account_id, revision: back.revision, profile: next, raid: { state: 'idle' },
      result: { raid_id: 'boot1-3', result: 'extracted', loot_value: 1234 }, look: { body: 2 }, display_name: 'Tav2' });
    back = await api.login({ username: 'tavish', password: 'correct horse' });
    assert.equal(back.raid.state, 'idle');
    assert.deepEqual(back.look, { body: 2 });
    assert.equal(back.display_name, 'Tav2');
    const results = (await pool.query('select result, loot_value from raid_results')).rows;
    assert.deepEqual(results, [{ result: 'extracted', loot_value: 1234 }]);
  });

  await t.test('the recovery code resets the password once', async () => {
    const made = await api.signup({ username: 'forgetful', password: 'first password', profile: PROFILE });
    await fails(api.recover({ username: 'forgetful', recovery_code: 'AAAA-BBBB-CCCC', new_password: 'second password' }), 'bad_recovery');
    const fixed = await api.recover({ username: 'forgetful', recovery_code: made.recovery_code.toLowerCase(), new_password: 'second password' });
    assert.notEqual(fixed.recovery_code, made.recovery_code);
    await fails(api.resume({ token: made.token }), 'bad_session');
    await fails(api.login({ username: 'forgetful', password: 'first password' }), 'bad_login');
    assert.equal((await api.login({ username: 'forgetful', password: 'second password' })).username, 'forgetful');
    await fails(api.recover({ username: 'forgetful', recovery_code: made.recovery_code, new_password: 'third password' }), 'bad_recovery');
  });

  await t.test('change username: password, rules, taken names, once every 30 days', async () => {
    const made = await api.signup({ username: 'renamer', password: 'rename password', profile: PROFILE });
    const id = made.account_id;
    await fails(api.rename({ account_id: id, password: 'wrong password', username: 'renamed' }), 'bad_password');
    await fails(api.rename({ account_id: id, password: 'rename password', username: 'x!' }), 'bad_username');
    await fails(api.rename({ account_id: id, password: 'rename password', username: 'TAVISH' }), 'username_taken');
    await fails(api.rename({ account_id: id, password: 'rename password', username: 'renamer' }), 'same_username');
    const done = await api.rename({ account_id: id, password: 'rename password', username: 'Renamed' });
    assert.equal(done.username, 'Renamed');
    assert.equal((await api.resume({ token: made.token })).username, 'Renamed', 'remember me carries on');
    await fails(api.login({ username: 'renamer', password: 'rename password' }), 'bad_login');
    assert.equal((await api.login({ username: 'renamed', password: 'rename password' })).account_id, id);
    await assert.rejects(api.rename({ account_id: id, password: 'rename password', username: 'again' }),
      (err) => err.code === 'rename_wait' && new Date(err.extra.next_change) > clock);
    const other = await api.signup({ username: 'renamer', password: 'other password', profile: PROFILE });
    assert.notEqual(other.account_id, id, 'the old name is free at once');
    clock = new Date(clock.getTime() + 31 * 86400000);
    assert.equal((await api.rename({ account_id: id, password: 'rename password', username: 'again' })).username, 'again');
    clock = new Date();
  });

  await t.test('bans step up 24 hours, 7 days, for good', async () => {
    const made = await api.signup({ username: 'cheater', password: 'cheater pass', profile: PROFILE });
    const first = await api.ban({ account_id: made.account_id, reason: 'speed' });
    assert.ok(Math.abs(new Date(first.until) - clock - 24 * 3600000) < 5000);
    await fails(api.login({ username: 'cheater', password: 'cheater pass' }), 'banned');
    await fails(api.resume({ token: made.token }), 'bad_session');
    const second = await api.ban({ account_id: made.account_id });
    assert.ok(Math.abs(new Date(second.until) - clock - 7 * 24 * 3600000) < 5000);
    assert.equal((await api.ban({ account_id: made.account_id })).permanent, true);
    await api.unban({ account_id: made.account_id });
    assert.equal((await api.find({ username: 'CHEATER' })).account_id, made.account_id);
    await api.login({ username: 'cheater', password: 'cheater pass' });
    await fails(api.find({ username: 'nobody_here' }), 'no_account');
  });

  await t.test('the data export has the account and profile, never the secrets', async () => {
    const made = await api.signup({ username: 'exporter', password: 'export pass 1', profile: { money: 7 } });
    const out = await api.exportData({ account_id: made.account_id });
    assert.equal(out.format, 'bloxov-pvp-data');
    assert.equal(out.account.username, 'exporter');
    assert.equal(out.profile.data.money, 7);
    const text = JSON.stringify(out);
    for (const secret of ['password_hash', 'recovery_hash', 'token_hash', made.token, made.recovery_code]) {
      assert.equal(text.includes(secret), false, secret);
    }
  });

  await t.test('delete: 30-day grace, cancelled by signing in, then gone', async () => {
    const made = await api.signup({ username: 'leaving', password: 'leaving pass', profile: PROFILE });
    const gone = await api.remove({ account_id: made.account_id });
    assert.ok(new Date(gone.delete_on) > clock);
    await fails(api.resume({ token: made.token }), 'bad_session');
    await fails(api.login({ username: 'leaving', password: 'leaving pass' }), 'deleted');
    const back = await api.login({ username: 'leaving', password: 'leaving pass', cancel_delete: true });
    assert.equal(back.username, 'leaving');
    await api.remove({ account_id: made.account_id });
    await pool.query('update accounts set deleted_at = now() - interval \'31 days\' where username = \'leaving\'');
    await pool.query('update accounts set last_seen_at = now() - interval \'13 months\' where username = \'forgetful\'');
    const swept = await api.sweep();
    assert.deepEqual(swept, { deleted: 1, marked: 1 });
    assert.equal((await pool.query('select 1 from profiles where account_id = $1', [made.account_id])).rowCount, 0);
  });

  await t.test('Steam: sign in, a new account, linking, unlinking (0.39.43)', async () => {
    // A stand-in for Steam's Web API: ticket 'aa..' + the Steam ID's last digits; 'ff..' is refused.
    const steam = async (ticket) => (ticket.startsWith('ff') ? null : `7656119800000${ticket.slice(-4)}`);
    const sapi = new StashApi(pool, { now: () => clock, steam });
    const ticket = (n) => `${'aa'.repeat(20)}${n}`;
    await fails(api.steamLogin({ ticket: ticket('0001') }), 'steam_off');
    await fails(sapi.steamLogin({ ticket: 'not hex' }), 'bad_steam');
    await fails(sapi.steamLogin({ ticket: `${'ff'.repeat(20)}0001` }), 'bad_steam');
    await fails(sapi.steamLogin({ ticket: ticket('0001') }), 'steam_not_linked');
    const made = await sapi.steamSignup({ ticket: ticket('0001'), username: 'SteamPal', display_name: 'Pal', profile: PROFILE });
    assert.equal(made.username, 'SteamPal');
    assert.equal(made.steam_linked, true);
    assert.match(made.recovery_code, /^[A-Z2-9]{4}-/);
    await fails(sapi.steamSignup({ ticket: ticket('0001'), username: 'SteamPal2', profile: PROFILE }), 'steam_taken');
    await fails(sapi.steamSignup({ ticket: ticket('0002'), username: 'steampal', profile: PROFILE }), 'username_taken');
    const back = await sapi.steamLogin({ ticket: ticket('0001') });
    assert.equal(back.account_id, made.account_id);
    await fails(sapi.resume({ token: made.token }), 'bad_session'); // (one session per account)
    // A password account links its Steam: Steam then signs in to it; one Steam ID can't go on two accounts.
    const pw = await sapi.login({ username: 'tavish', password: 'correct horse' });
    assert.equal(pw.steam_linked, false);
    await fails(sapi.steamLink({ account_id: pw.account_id, ticket: ticket('0001') }), 'steam_taken');
    assert.deepEqual(await sapi.steamLink({ account_id: pw.account_id, ticket: ticket('0003') }), { steam_linked: true });
    assert.deepEqual(await sapi.steamLink({ account_id: pw.account_id, ticket: ticket('0003') }), { steam_linked: true });
    assert.equal((await sapi.steamLogin({ ticket: ticket('0003') })).username, 'Tavish');
    const data = await sapi.exportData({ account_id: pw.account_id });
    assert.deepEqual(data.linked_accounts.map((c) => [c.kind, c.external_id]), [['steam', '76561198000000003']]);
    await sapi.steamUnlink({ account_id: pw.account_id });
    await fails(sapi.steamLogin({ ticket: ticket('0003') }), 'steam_not_linked');
    // Steam unreachable: 'unavailable', not a wrong-ticket answer.
    const down = new StashApi(pool, { steam: async () => { throw new Error('timeout'); } });
    await fails(down.steamLogin({ ticket: ticket('0001') }), 'unavailable');
  });

  await t.test('Steam: the Web API check reads Steam\'s answer', async () => {
    assert.equal(steamFromEnvironment({}), null);
    assert.equal(steamFromEnvironment({ STEAM_WEB_API_KEY: 'k', STEAM_APP_ID: 'x' }), null);
    let asked = '';
    const answer = (body) => async (url) => { asked = url; return { json: async () => body }; };
    const ok = steamFromEnvironment({ STEAM_WEB_API_KEY: 'key1', STEAM_APP_ID: '480' },
      answer({ response: { params: { result: 'OK', steamid: '76561198000000001' } } }));
    assert.equal(await ok('abcdef'), '76561198000000001');
    assert.match(asked, /^https:\/\/partner\.steam-api\.com\/ISteamUserAuth\/AuthenticateUserTicket\/v1\/\?key=key1&appid=480&ticket=abcdef&identity=bloxov$/);
    const refused = steamFromEnvironment({ STEAM_WEB_API_KEY: 'key1', STEAM_APP_ID: '480' },
      answer({ response: { error: { errorcode: 101, errordesc: 'Invalid ticket' } } }));
    assert.equal(await refused('abcdef'), null);
  });

  await t.test('the wallet adds and spends once per ref, never below zero, and survives in the export', async () => {
    const who = (await api.signup({ username: 'walleter', password: 'correct horse', profile: PROFILE })).account_id;
    assert.deepEqual((await api.wallet({ account_id: who })).wallet, { tokens: 0, gems: 0, owned: [], pass: {}, owed: 0, locked: [] });
    const got = await api.walletApply({ account_id: who, ref: 'r1', reason: 'test_grant', tokens: 300, gems: 1000 });
    assert.deepEqual([got.wallet.tokens, got.wallet.gems], [300, 1000]);
    const again = await api.walletApply({ account_id: who, ref: 'r1', reason: 'test_grant', tokens: 300, gems: 1000 });
    assert.equal(again.repeat, true);
    assert.equal(again.wallet.gems, 1000, 'the same ref is not applied twice');
    await fails(api.walletApply({ account_id: who, ref: 'r2', reason: 'buy', gems: -1001 }), 'not_enough');
    const bought = await api.walletApply({ account_id: who, ref: 'r3', reason: 'buy', tokens: -300, own: ['skin:vega/test'],
      pass: { season: 's1', xp: 10 } });
    assert.deepEqual(bought.wallet, { tokens: 0, gems: 1000, owned: ['skin:vega/test'], pass: { season: 's1', xp: 10 },
      owed: 0, locked: [] });
    await fails(api.walletApply({ account_id: who, ref: 'r4', reason: 'Bad Reason' }), 'bad_wallet');
    await fails(api.walletApply({ account_id: who, ref: 'r5', reason: 'buy', gems: 1.5 }), 'bad_wallet');
    const lines = (await pool.query('select ref, tokens_after, gems_after from wallet_ledger where account_id = $1 order by id', [who])).rows;
    assert.deepEqual(lines.map((l) => [l.ref, Number(l.tokens_after), Number(l.gems_after)]), [['r1', 300, 1000], ['r3', 0, 1000]]);
    const data = await api.exportData({ account_id: who });
    assert.equal(Number(data.wallet.gems), 1000);
    assert.equal(data.wallet_history.length, 2);
  });

  await t.test('the HTTP side checks the service token and maps errors', async () => {
    const server = makeServer(api, 'service-secret');
    await new Promise((done) => server.listen(0, '127.0.0.1', done));
    const port = server.address().port;
    const call = (url, body, token) => new Promise((done, fail) => {
      const req = http.request({ host: '127.0.0.1', port, path: url, method: 'POST',
        headers: { 'content-type': 'application/json', 'x-service-token': token } }, (res) => {
        let text = '';
        res.on('data', (c) => { text += c; });
        res.on('end', () => done([res.statusCode, JSON.parse(text)]));
      });
      req.on('error', fail);
      req.end(JSON.stringify(body));
    });
    assert.deepEqual(await call('/v1/login', { username: 'tavish', password: 'x' }, 'wrong'), [401, { error: 'service_token' }]);
    assert.deepEqual(await call('/v1/login', { username: 'tavish', password: 'wrong one!!' }, 'service-secret'), [401, { error: 'bad_login' }]);
    const [status, body] = await call('/v1/login', { username: 'tavish', password: 'correct horse' }, 'service-secret');
    assert.equal(status, 200);
    assert.equal(body.username, 'Tavish');
    server.close();
  });

  // Several game servers on one host (0.41.83, ServerRing): who has an account, and servers checking in.
  await t.test('one server at a time has an account', async () => {
    await api.beat({ server: 'one', seat: 1, status: { online: 3 } });
    const seen = await api.beat({ server: 'two', seat: 2, status: { online: 5, raids: 1 } });
    assert.deepEqual(seen.servers.map((s) => [s.seat, s.boot, s.status.online]), [[1, 'one', 3], [2, 'two', 5]]);
    const first = await api.login({ username: 'tavish', password: 'correct horse', server: 'one' });
    assert.ok(first.profile);
    const second = await api.login({ username: 'tavish', password: 'correct horse', server: 'two' });
    assert.equal(second.elsewhere, 1);
    assert.equal(second.profile, undefined, 'the stash stays with the server that has the player');
    const there = await api.resume({ token: second.token, server: 'one' });
    assert.equal(there.username, 'Tavish');
    const id = there.account_id;
    await fails(api.save({ account_id: id, revision: there.revision, profile: PROFILE, server: 'two' }), 'not_owner');
    const saved = await api.save({ account_id: id, revision: there.revision, profile: PROFILE, server: 'one' });
    await api.release({ account_id: id, server: 'two' }); // (not its to let go)
    assert.equal((await api.resume({ token: second.token, server: 'two' })).elsewhere, 1);
    await api.release({ account_id: id, server: 'one' });
    assert.equal((await api.resume({ token: second.token, server: 'two' })).revision, saved.revision);
    // The server that has it stops checking in: anyone may have the account.
    await pool.query("update servers set seen_at = now() - interval '1 minute' where boot = 'two'");
    assert.ok((await api.resume({ token: second.token, server: 'one' })).profile);
    await fails(api.save({ account_id: id, revision: saved.revision, profile: PROFILE, server: 'two' }), 'not_owner');
    // A single server (no `server`) works as it always did.
    assert.ok((await api.resume({ token: second.token })).profile);
  });

  await t.test('emptying a server is for that run only', async () => {
    await api.drain({ seat: 1 });
    assert.equal((await api.beat({ server: 'one', seat: 1 })).drain, true);
    assert.equal((await api.beat({ server: 'one-again', seat: 1 })).drain, false);
    // An account the first run still had is free as soon as the second one is up.
    const { rows } = await pool.query("update accounts set live_on = 'one' returning id");
    assert.equal(await api._claim(pool, rows[0], 'two'), 0);
    assert.deepEqual((await api.servers()).servers.map((s) => s.boot), ['one-again'], 'only the newest run of a seat');
    await fails(api.beat({ server: 'x', seat: 0 }), 'bad_server');
  });

  await t.test('only an account marked by the owner may spectate', async () => {
    const first = await api.login({ username: 'tavish', password: 'correct horse' });
    assert.equal(first.spectator, false);
    await api.setSpectator({ account_id: first.account_id, on: true });
    const second = await api.login({ username: 'tavish', password: 'correct horse' }); // (ends the first session)
    assert.equal(second.spectator, true);
    assert.equal((await api.resume({ token: second.token })).spectator, true);
    await api.setSpectator({ account_id: first.account_id, on: false });
    assert.equal((await api.resume({ token: second.token })).spectator, false);
  });

  await pool.end();
});
