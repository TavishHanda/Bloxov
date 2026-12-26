'use strict';
// Phone store purchases (src/purchases.js): Apple's signatures against certificates made here the way Apple's look,
// Google and Steam against stand-ins for their servers, and the gems against a real Postgres (its own database, so it can run next
// to api.test.js). Run: TEST_DATABASE_URL=postgres://postgres@127.0.0.1:5433/bloxov_test npm test

const test = require('node:test');
const assert = require('node:assert');
const crypto = require('node:crypto');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { execFileSync } = require('node:child_process');
const { StashApi } = require('../src/api');
const { migrate, makePool } = require('../src/index');
const { AppleStore, GoogleStore, SteamStore, storesFromEnvironment, readAppleJws, signJwt } = require('../src/purchases');

const DB = process.env.TEST_DATABASE_URL;
const APP = 'com.bloxov.game';
const STEAM_ID = '76561197972751825';
const PROFILE = { version: 1, money: 50000, stash_size: [8, 20], stash: [], loadout: {} };

// root -> middle -> leaf, with Apple's marks on the last two (unless `marks` is off).
function makeChain({ marks = true } = {}) {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'bloxov-certs-'));
  const run = (...args) => execFileSync('openssl', args, { cwd: dir, stdio: 'pipe' });
  const make = (name, issuer, ext) => {
    fs.writeFileSync(path.join(dir, `${name}.ext`), ext);
    run('ecparam', '-name', 'prime256v1', '-genkey', '-noout', '-out', `${name}.key`);
    run('req', '-new', '-key', `${name}.key`, '-subj', `/CN=${name}`, '-out', `${name}.csr`);
    const signer = issuer ? ['-CA', `${issuer}.crt`, '-CAkey', `${issuer}.key`, '-CAcreateserial'] : ['-signkey', `${name}.key`];
    run('x509', '-req', '-in', `${name}.csr`, '-days', '30', '-extfile', `${name}.ext`, '-out', `${name}.crt`, ...signer);
  };
  make('root', '', 'basicConstraints=critical,CA:TRUE\n');
  make('middle', 'root', `basicConstraints=critical,CA:TRUE\n${marks ? '1.2.840.113635.100.6.2.1=ASN1:NULL\n' : ''}`);
  make('leaf', 'middle', `basicConstraints=critical,CA:FALSE\n${marks ? '1.2.840.113635.100.6.11.1=ASN1:NULL\n' : ''}`);
  const certs = ['leaf', 'middle', 'root'].map((name) => new crypto.X509Certificate(fs.readFileSync(path.join(dir, `${name}.crt`))));
  const key = fs.readFileSync(path.join(dir, 'leaf.key'));
  fs.rmSync(dir, { recursive: true });
  return { key, root: certs[2].fingerprint256, x5c: certs.map((cert) => cert.raw.toString('base64')) };
}

const chain = makeChain();
let nextId = 2000000000000001n;

function appleJws(claims = {}, from = chain) {
  nextId += 1n;
  return signJwt({ alg: 'ES256', x5c: from.x5c }, { bundleId: APP, type: 'Consumable', environment: 'Production', quantity: 1,
    transactionId: String(nextId), productId: 'gems_500', purchaseDate: Date.now(), signedDate: Date.now() + 1000, ...claims }, from.key);
}

test('Apple: only what Apple signed is believed', () => {
  const read = (jws) => readAppleJws(jws, { root: chain.root });
  const good = appleJws({ productId: 'gems_1100' });
  assert.equal(read(good).productId, 'gems_1100');
  const refused = (jws, options = { root: chain.root }) => assert.throws(() => readAppleJws(jws, options), { code: 'bad_purchase' });
  refused(good, {}); // (the real Apple root is the one pinned)
  const [head, , sign] = good.split('.');
  refused(`${head}.${Buffer.from(JSON.stringify({ bundleId: APP, productId: 'gems_6500', signedDate: Date.now() })).toString('base64url')}.${sign}`);
  refused(appleJws({}, makeChain())); // (somebody else's root)
  const plain = makeChain({ marks: false });
  refused(appleJws({}, plain), { root: plain.root }); // (under the root, but not an App Store certificate)
  refused(appleJws({}, { ...chain, x5c: [chain.x5c[1], chain.x5c[1], chain.x5c[2]] }));
  refused(appleJws({ signedDate: Date.now() + 90 * 86400000 })); // (signed after the certificate ran out)
  refused(signJwt({ alg: 'none', x5c: chain.x5c }, {}, chain.key));
  for (const junk of [undefined, 5, '', 'a.b', 'a.b.c', `${head}..`]) refused(junk);
});

test('the stores are off until their settings are there', () => {
  const { privateKey } = crypto.generateKeyPairSync('rsa', { modulusLength: 2048, privateKeyEncoding: { type: 'pkcs8', format: 'pem' },
    publicKeyEncoding: { type: 'spki', format: 'pem' } });
  const account = JSON.stringify({ client_email: 'a@b.c', private_key: privateKey });
  assert.deepEqual(Object.keys(storesFromEnvironment({})), []);
  assert.deepEqual(Object.keys(storesFromEnvironment({ GOOGLE_PLAY_SERVICE_ACCOUNT: account })), []);
  assert.deepEqual(Object.keys(storesFromEnvironment({ PHONE_APP_ID: APP })), ['apple']);
  for (const text of [account, Buffer.from(account).toString('base64')]) {
    assert.deepEqual(Object.keys(storesFromEnvironment({ PHONE_APP_ID: APP, GOOGLE_PLAY_SERVICE_ACCOUNT: text })), ['apple', 'google']);
  }
  assert.deepEqual(Object.keys(storesFromEnvironment({ PHONE_APP_ID: APP, GOOGLE_PLAY_SERVICE_ACCOUNT: 'oops' })), ['apple']);
  // Steam sign-in's settings alone sell nothing, and nothing is ever sold in Valve's example app.
  const steam = { STEAM_WEB_API_KEY: 'k', STEAM_APP_ID: '1234560', STEAM_GEMS: 'on' };
  for (const less of [{ STEAM_GEMS: '' }, { STEAM_GEMS: 'yes' }, { STEAM_WEB_API_KEY: '' }, { STEAM_APP_ID: '480' }, { STEAM_APP_ID: '' }]) {
    assert.deepEqual(storesFromEnvironment({ ...steam, ...less }), {});
  }
  assert.equal(storesFromEnvironment(steam).steam.test, false);
  const trial = storesFromEnvironment({ ...steam, STEAM_GEMS: 'test', BLOXOV_TEST_WALLET: 'Me, other' }).steam;
  assert.deepEqual([trial.test, trial.testers], [true, ['me', 'other']]);
});

// Steam's server: `orders` by number, as the player and Steam leave them; `refuse` answers the next InitTxn with an error.
function fakeSteam() {
  const steam = { orders: {}, down: false, refuse: 0, loseAnswer: false, calls: [], base: 'https://partner.steam-api.com/ISteamMicroTxn' };
  const answer = (response) => ({ status: 200, ok: true, json: async () => ({ response }) });
  const failure = (errorcode) => answer({ result: 'Failure', params: {}, error: { errorcode: String(errorcode), errordesc: 'no' } });
  steam.fetch = async (url, options = {}) => {
    if (steam.down) throw new Error('down');
    const at = new URL(url);
    assert.ok(url.startsWith(`${steam.base}/`), url);
    const method = url.slice(steam.base.length + 1).split('?')[0];
    const post = options.method === 'POST';
    const fields = Object.fromEntries(post ? options.body : at.searchParams);
    assert.deepEqual([fields.key, fields.appid], ['secret', '1234560']);
    steam.calls.push(method);
    if (method === 'GetReport/v5/') {
      assert.match(fields.time, /^\d{4}-\d\d-\d\dT\d\d:\d\d:\d\dZ$/);
      assert.equal(fields.type, 'CHARGEBACK');
      const orders = Object.values(steam.orders).filter((o) => /Refund|Charge/.test(o.status) && o.time >= fields.time)
        .sort((a, b) => a.time.localeCompare(b.time)).slice(0, 2); // (two at a time: the rest is asked for)
      return answer({ result: 'OK', params: { count: orders.length, orders } });
    }
    if (method === 'InitTxn/v3/') {
      assert.ok(post);
      if (steam.refuse) return failure(steam.refuse);
      steam.orders[fields.orderid] = { orderid: fields.orderid, transid: `9${fields.orderid}`, status: 'Init', asked: fields, time: '' };
      return answer({ result: 'OK', params: { orderid: fields.orderid, transid: `9${fields.orderid}` } });
    }
    const order = steam.orders[fields.orderid];
    if (!order) return failure(3);
    if (method === 'QueryTxn/v3/') return answer({ result: 'OK', params: order });
    assert.equal(method, 'FinalizeTxn/v2/');
    assert.ok(post);
    if (order.status !== 'Approved') return failure(order.status === 'Succeeded' ? 6 : 5);
    order.status = order.broke ? 'Failed' : 'Succeeded';
    if (steam.loseAnswer) throw new Error('timeout');
    return order.broke ? failure(100) : answer({ result: 'OK', params: { orderid: order.orderid, transid: order.transid } });
  };
  return steam;
}

// Google's server: purchases by token, the voided list, and what was consumed.
function fakeGoogle() {
  const { privateKey, publicKey } = crypto.generateKeyPairSync('rsa', { modulusLength: 2048,
    privateKeyEncoding: { type: 'pkcs8', format: 'pem' }, publicKeyEncoding: { type: 'spki', format: 'pem' } });
  const google = { bought: {}, voided: [], consumed: [], signIns: 0, down: false };
  const answer = (status, body) => ({ status, ok: status < 300, json: async () => body });
  google.fetch = async (url, options = {}) => {
    if (google.down) throw new Error('down');
    if (url === 'https://oauth2.googleapis.com/token') {
      const [head, body, sign] = options.body.get('assertion').split('.');
      assert.ok(crypto.verify('sha256', Buffer.from(`${head}.${body}`), publicKey, Buffer.from(sign, 'base64url')));
      google.signIns += 1;
      return answer(200, { access_token: 'secret', expires_in: 3600 });
    }
    assert.equal(options.headers.authorization, 'Bearer secret');
    const at = new URL(url).pathname.replace(`/androidpublisher/v3/applications/${APP}/purchases/`, '');
    if (at === 'voidedpurchases') return answer(200, { voidedPurchases: google.voided.map((purchaseToken) => ({ purchaseToken })) });
    if (at.endsWith(':consume')) {
      google.consumed.push(at);
      return answer(200, {});
    }
    const found = google.bought[at.replace('productsv2/tokens/', '')];
    return found ? answer(200, found) : answer(404, {});
  };
  google.buy = (token, productId, more = {}) => {
    google.bought[token] = { orderId: `GPA.${token}`, purchaseStateContext: { purchaseState: 'PURCHASED' },
      productLineItem: [{ productId, productOfferDetails: { quantity: 1 } }], purchaseCompletionTime: '2027-02-01T10:00:00Z', ...more };
  };
  google.store = new GoogleStore({ appId: APP, account: { client_email: 'a@b.c', private_key: privateKey }, fetchImpl: google.fetch });
  return google;
}

// A database of its own, next to the other tests'.
async function freshDatabase(t, name) {
  const url = new URL(DB);
  const full = `${url.pathname.slice(1)}_${name}`;
  const outer = makePool(DB);
  await outer.query(`drop database if exists ${full}`);
  await outer.query(`create database ${full}`);
  await outer.end();
  url.pathname = `/${full}`;
  const pool = makePool(url.href);
  t.after(() => pool.end());
  await migrate(pool);
  return pool;
}

test('gem purchases', { skip: !DB && 'TEST_DATABASE_URL not set' }, async (t) => {
  const pool = await freshDatabase(t, 'purchases');

  const google = fakeGoogle();
  const appleAnswers = {};
  const { privateKey } = crypto.generateKeyPairSync('ec', { namedCurve: 'P-256', privateKeyEncoding: { type: 'pkcs8', format: 'pem' },
    publicKeyEncoding: { type: 'spki', format: 'pem' } });
  const apple = new AppleStore({ appId: APP, root: chain.root, key: privateKey, keyId: 'K', issuer: 'I', fetchImpl: async (at) => {
    const signed = appleAnswers[at.split('/').pop()];
    return { status: signed ? 200 : 404, ok: Boolean(signed), json: async () => ({ signedTransactionInfo: signed }) };
  } });
  const api = new StashApi(pool, { stores: { apple, google: google.store } });
  const me = (await api.signup({ username: 'Buyer', password: 'correct horse', profile: PROFILE })).account_id;
  const other = (await api.signup({ username: 'Other', password: 'correct horse', profile: PROFILE })).account_id;
  const fails = (promise, code) => assert.rejects(promise, (err) => err.code === code, `expected ${code}`);
  const buy = (store, proof, account_id = me) => api.purchase({ account_id, store, proof });
  const gems = async (account_id = me) => (await api.wallet({ account_id })).wallet.gems;

  await t.test('an Apple purchase gives its gems once, to the account it was bought for', async () => {
    const proof = appleJws({ appAccountToken: me.toUpperCase() });
    await fails(buy('apple', proof, other), 'other_account');
    const first = await buy('apple', proof);
    assert.deepEqual([first.gems, first.repeat, first.wallet.gems], [500, false, 500]);
    const again = await buy('apple', proof);
    assert.deepEqual([again.gems, again.repeat, again.wallet.gems], [0, true, 500]);
    const twice = appleJws({ productId: 'gems_1100' });
    await Promise.all([buy('apple', twice), buy('apple', twice), buy('apple', twice)]);
    assert.equal(await gems(), 1600);
    await fails(buy('apple', twice, other), 'other_account');
  });

  await t.test('Apple purchases that give nothing', async () => {
    await fails(buy('apple', appleJws({ bundleId: 'com.other.game' })), 'bad_purchase');
    await fails(buy('apple', appleJws({ productId: 'gems_9999' })), 'bad_purchase');
    await fails(buy('apple', appleJws({ productId: 'constructor' })), 'bad_purchase');
    await fails(buy('apple', appleJws({ environment: 'Xcode' })), 'bad_purchase');
    await fails(buy('apple', appleJws({ revocationDate: Date.now() })), 'refunded');
    await fails(buy('steam', 'x'), 'store_off');
    await fails(buy('constructor', 'x'), 'store_off');
    assert.equal(await gems(), 1600);
  });

  await t.test('a Google purchase is asked about, given once and used up', async () => {
    google.buy('token-aaaaaaaa', 'gems_2400', { obfuscatedExternalAccountId: me });
    google.buy('token-pending1', 'gems_500', { purchaseStateContext: { purchaseState: 'PENDING' } });
    const first = await buy('google', 'token-aaaaaaaa');
    assert.deepEqual([first.gems, first.wallet.gems], [2400, 4000]);
    assert.deepEqual(google.consumed, ['products/gems_2400/tokens/token-aaaaaaaa:consume']);
    assert.equal((await buy('google', 'token-aaaaaaaa')).repeat, true);
    await fails(buy('google', 'token-aaaaaaaa', other), 'other_account');
    await fails(buy('google', 'token-pending1'), 'purchase_pending');
    await fails(buy('google', 'token-made-up'), 'bad_purchase');
    await fails(buy('google', '../../voidedpurchases'), 'bad_purchase');
    google.down = true;
    await fails(buy('google', 'token-aaaaaaaa'), 'unavailable');
    google.down = false;
    assert.equal(google.signIns, 1);
    assert.equal(await gems(), 4000);
  });

  await t.test('a refund takes the gems back; spent ones come off the next purchase', async () => {
    google.voided = ['token-aaaaaaaa', 'token-unknown1'];
    assert.equal((await api.purchases.sweepRefunds()).refunded, 1);
    assert.equal((await api.purchases.sweepRefunds()).refunded, 0);
    assert.equal(await gems(), 1600);
    const proof = appleJws({ productId: 'gems_1100' });
    const id = String(nextId);
    await buy('apple', proof);
    await api.walletApply({ account_id: me, ref: 'spend:1', reason: 'shop_buy', gems: -2500, own: ['skin:x/y'] });
    appleAnswers[id] = appleJws({ transactionId: id, productId: 'gems_1100', revocationDate: Date.now() });
    await pool.query("update purchases set checked_at = now() - interval '1 day' where store = 'apple'");
    assert.equal((await api.purchases.sweepRefunds()).refunded, 1);
    const { wallet } = await api.wallet({ account_id: me });
    assert.equal(wallet.gems, 0); // (200 left of 1,100: 900 owed)
    assert.deepEqual([wallet.owned, wallet.owed, wallet.locked], [['skin:x/y'], 900, ['skin:x/y']]);
    const next = await buy('apple', appleJws({ productId: 'gems_1100' }));
    assert.deepEqual([next.gems, next.owed_paid, next.wallet.gems], [200, 900, 200]);
    assert.deepEqual([next.wallet.owed, next.wallet.locked], [0, []]);
    // A refunded purchase the app sends again is taken back at once.
    const late = appleJws({ productId: 'gems_500' });
    const lateId = String(nextId);
    assert.equal((await buy('apple', late)).wallet.gems, 700);
    const back = await buy('apple', appleJws({ transactionId: lateId, revocationDate: Date.now() }));
    assert.deepEqual([back.repeat, back.wallet.gems], [true, 200]);
  });

  await t.test('the money records add up, are in the data export, and outlive the account', async () => {
    const sum = await pool.query('select sum(gems_delta)::int as gems from wallet_ledger where account_id = $1', [me]);
    assert.equal(sum.rows[0].gems, await gems());
    const data = await api.exportData({ account_id: me });
    assert.equal(data.purchases.length, 6);
    await pool.query('delete from accounts where id = $1', [me]);
    assert.equal((await pool.query('select 1 from purchases')).rowCount, 6);
  });

  await t.test('a refund locks the newest things bought with gems, only as many as cover the debt', async () => {
    const who = (await api.signup({ username: 'Locker', password: 'correct horse', profile: PROFILE })).account_id;
    const own = async () => (await api.wallet({ account_id: who })).wallet;
    await buy('apple', appleJws({ productId: 'gems_2400', appAccountToken: who }), who);
    const id = String(nextId);
    const spend = (ref, gems, ids, reason = 'shop_buy') => api.walletApply({ account_id: who, ref: `lock:${ref}`, reason, gems, own: ids });
    await api.walletApply({ account_id: who, ref: 'lock:t', reason: 'test_grant', tokens: 300 });
    await api.walletApply({ account_id: who, ref: 'lock:0', reason: 'shop_buy', tokens: -300, own: ['pet:tokens'] });
    await spend('1', -500, ['skin:a/old']);
    await spend('2', -300, ['gun:b/mid']);
    await spend('3', -900, ['pet:new']);
    await api.walletApply({ account_id: who, ref: 'lock:4', reason: 'stash_gems', gems: -300 });
    appleAnswers[id] = appleJws({ transactionId: id, productId: 'gems_2400', appAccountToken: who, revocationDate: Date.now() });
    await pool.query("update purchases set checked_at = now() - interval '1 day' where store = 'apple'");
    assert.equal((await api.purchases.sweepRefunds()).refunded, 1);
    let wallet = await own();
    assert.deepEqual([wallet.gems, wallet.owed, wallet.locked], [0, 2000, ['pet:new', 'gun:b/mid', 'skin:a/old']]);
    // Paying part of it frees the oldest first; what tokens bought is never locked.
    wallet = (await buy('apple', appleJws({ productId: 'gems_1100', appAccountToken: who }), who)).wallet;
    assert.deepEqual([wallet.gems, wallet.owed, wallet.locked], [0, 900, ['pet:new']]);
    await fails(spend('5', -1, ['pet:other']), 'not_enough');
    // Gems from anywhere else pay it off too.
    wallet = (await api.walletApply({ account_id: who, ref: 'lock:6', reason: 'test_gems', gems: 1000 })).wallet;
    assert.deepEqual([wallet.gems, wallet.owed, wallet.locked, wallet.owned.length], [100, 0, [], 4]);
    const sum = await pool.query('select sum(gems_delta)::int as gems from wallet_ledger where account_id = $1', [who]);
    assert.equal(sum.rows[0].gems, 100);
  });
});

test('gems on Steam', { skip: !DB && 'TEST_DATABASE_URL not set' }, async (t) => {
  const pool = await freshDatabase(t, 'steam');
  const steam = fakeSteam();
  const shop = new SteamStore({ appId: '1234560', key: 'secret', fetchImpl: steam.fetch });
  const signIn = async (ticket) => (ticket.startsWith('ff') ? null : STEAM_ID);
  const api = new StashApi(pool, { steam: signIn, stores: { steam: shop } });
  const me = (await api.signup({ username: 'Buyer', password: 'correct horse', profile: PROFILE })).account_id;
  const other = (await api.signup({ username: 'Other', password: 'correct horse', profile: PROFILE })).account_id;
  const fails = (promise, code) => assert.rejects(promise, (err) => err.code === code, `expected ${code}`);
  const ticket = 'ab'.repeat(20);
  const open = async (product, more = {}) => (await api.purchaseStart({ account_id: me, store: 'steam', product, ticket, ...more })).order;
  const buy = (proof, account_id = me) => api.purchase({ account_id, store: 'steam', proof });
  const gems = async (account_id = me) => (await api.wallet({ account_id })).wallet.gems;
  const state = async (id) => (await pool.query('select state from steam_orders where id = $1', [id])).rows[0].state;
  const later = () => pool.query(`update steam_orders set checked_at = now() - interval '6 minutes'`);

  await t.test('an order asks Steam for our price, and gives its gems once it is paid', async () => {
    assert.deepEqual((await api.wallet({ account_id: me })).selling, ['steam']);
    const id = await open('gems_1100');
    const { asked } = steam.orders[id];
    assert.deepEqual([asked.steamid, asked.currency, asked['amount[0]'], asked['itemid[0]'], asked['qty[0]'], asked.itemcount],
      [STEAM_ID, 'USD', '999', '1100', '1', '1']);
    await fails(buy(id), 'unavailable'); // (the player hasn't agreed)
    assert.equal(await gems(), 0);
    steam.orders[id].status = 'Approved';
    const first = await buy(id);
    assert.deepEqual([first.gems, first.repeat, first.wallet.gems], [1100, false, 1100]);
    assert.equal(steam.orders[id].status, 'Succeeded');
    assert.equal(await state(id), 'paid');
    const again = await buy(id);
    assert.deepEqual([again.gems, again.repeat], [0, true]);
    await fails(buy(id, other), 'other_account');
    const row = (await pool.query('select order_id, product, test from purchases where store_ref = $1', [id])).rows[0];
    assert.deepEqual(row, { order_id: `9${id}`, product: 'gems_1100', test: false });
    const twice = await open('gems_500');
    steam.orders[twice].status = 'Approved';
    await Promise.all([buy(twice), buy(twice), buy(twice)]);
    assert.equal(await gems(), 1600);
  });

  await t.test('what gives nothing', async () => {
    for (const proof of ['123', 'x', '', null, 5, { a: 1 }]) await fails(buy(proof), 'bad_purchase');
    await fails(open('gems_9999'), 'bad_item');
    await fails(open('constructor'), 'bad_item');
    await fails(open('gems_500', { ticket: 'ff'.repeat(20) }), 'bad_steam');
    await fails(open('gems_500', { store: 'apple' }), 'store_off');
    steam.refuse = 107;
    await fails(open('gems_500'), 'steam_open_order');
    steam.refuse = 11;
    await fails(open('gems_500'), 'steam_refused');
    steam.refuse = 0;
    steam.down = true;
    await fails(open('gems_500'), 'unavailable');
    steam.down = false;
    const broke = await open('gems_6500');
    Object.assign(steam.orders[broke], { status: 'Approved', broke: true });
    await fails(buy(broke), 'not_paid');
    assert.equal(await state(broke), 'dropped');
    await fails(buy(broke), 'bad_purchase');
    assert.equal(await gems(), 1600);
  });

  await t.test('paid orders survive lost answers, a closed game and the wrong account', async () => {
    const lost = await open('gems_500');
    steam.orders[lost].status = 'Approved';
    steam.loseAnswer = true;
    assert.equal((await buy(lost)).gems, 500);
    steam.loseAnswer = false;
    const closed = await open('gems_500'); // (agreed to, then the game was closed)
    const wrong = await open('gems_500'); // (agreed to, but the game had changed account)
    const idle = await open('gems_500');
    const no = await open('gems_500');
    for (const id of [closed, wrong]) steam.orders[id].status = 'Approved';
    steam.orders[no].status = 'Failed';
    await fails(buy(wrong, other), 'other_account');
    assert.deepEqual(await api.purchases.sweepOrders(), { finished: 0 }); // (too soon)
    await later();
    steam.down = true;
    assert.deepEqual(await api.purchases.sweepOrders(), { finished: 0 });
    steam.down = false;
    await later();
    assert.deepEqual(await api.purchases.sweepOrders(), { finished: 2 });
    assert.deepEqual([await state(closed), await state(wrong), await state(idle), await state(no)], ['paid', 'paid', 'open', 'dropped']);
    assert.deepEqual([await gems(), await gems(other)], [3100, 0]);
    await pool.query(`update steam_orders set created_at = now() - interval '25 hours' where id = $1`, [idle]);
    await later();
    assert.deepEqual(await api.purchases.sweepOrders(), { finished: 0 });
    assert.equal(await state(idle), 'dropped');
  });

  await t.test('what Steam takes back takes the gems back', async () => {
    const paid = (await pool.query(`select store_ref from purchases where gems = 500 order by id`)).rows.map((row) => row.store_ref);
    assert.equal(paid.length, 4);
    const day = (n) => `${new Date(Date.now() - n * 86400000).toISOString().slice(0, 19)}Z`;
    paid.slice(0, 3).forEach((id, i) => Object.assign(steam.orders[id],
      { status: ['Refunded', 'Chargedback', 'RefundedFriendlyFraud'][i], time: day(3 - i) }));
    assert.deepEqual(await api.purchases.sweepRefunds(), { refunded: 3 });
    assert.deepEqual(await api.purchases.sweepRefunds(), { refunded: 0 });
    assert.equal(await gems(), 1600);
  });

  await t.test('the sandbox sells to test accounts only', async () => {
    steam.base += 'Sandbox';
    Object.assign(shop, { test: true, testers: ['buyer'] });
    assert.deepEqual((await api.wallet({ account_id: me })).selling, ['steam']);
    assert.deepEqual((await api.wallet({ account_id: other })).selling, []);
    await fails(open('gems_500', { account_id: other }), 'store_off');
    const id = await open('gems_500');
    steam.orders[id].status = 'Approved';
    await buy(id);
    assert.equal((await pool.query('select test from purchases where store_ref = $1', [id])).rows[0].test, true);
    const off = new StashApi(pool, { steam: signIn });
    assert.deepEqual((await off.wallet({ account_id: me })).selling, []);
    await fails(off.purchaseStart({ account_id: me, store: 'steam', product: 'gems_500', ticket }), 'store_off');
  });

  await t.test('the orders go with the account, the money records stay', async () => {
    const before = (await pool.query('select 1 from purchases')).rowCount;
    await pool.query('delete from accounts where id = $1', [me]);
    assert.equal((await pool.query('select 1 from steam_orders')).rowCount, 0);
    assert.equal((await pool.query('select 1 from purchases')).rowCount, before);
  });
});
