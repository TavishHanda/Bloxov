'use strict';
// Phone store purchases (src/purchases.js): Apple's signatures against certificates made here the way Apple's look,
// Google against a stand-in for its server, and the gems against a real Postgres (its own database, so it can run next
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
const { AppleStore, GoogleStore, storesFromEnvironment, readAppleJws, signJwt } = require('../src/purchases');

const DB = process.env.TEST_DATABASE_URL;
const APP = 'com.bloxov.game';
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
});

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

test('gem purchases', { skip: !DB && 'TEST_DATABASE_URL not set' }, async (t) => {
  // Its own database, next to the other test's.
  const url = new URL(DB);
  const name = `${url.pathname.slice(1)}_purchases`;
  const outer = makePool(DB);
  await outer.query(`drop database if exists ${name}`);
  await outer.query(`create database ${name}`);
  await outer.end();
  url.pathname = `/${name}`;
  const pool = makePool(url.href);
  t.after(() => pool.end());
  await migrate(pool);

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
    assert.deepEqual(wallet.owned, ['skin:x/y']);
    const next = await buy('apple', appleJws({ productId: 'gems_1100' }));
    assert.deepEqual([next.gems, next.owed_paid, next.wallet.gems], [200, 900, 200]);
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
});
