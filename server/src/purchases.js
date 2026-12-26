'use strict';
// Gem purchases in the phone apps and on Steam (docs/context/WALLET.md). The game only passes on the store's own
// proof; nothing it says about the product, the price or the gems is believed:
//   Apple:  the signed transaction (JWS) StoreKit gives the app. Its certificates must lead to Apple's root, pinned here.
//   Google: a purchase token, which Google's own server is asked about.
//   Steam:  the number of an order we opened ourselves; Steam takes the money when we finish it, and says if it did.
// Each purchase gives its gems once (a unique row in `purchases`), and a refunded one takes them back (sweepRefunds).
// All calls go out to the stores: nothing here needs a public address.
//
// Settings (environment), all unset = the store is off and buying answers 'store_off':
//   PHONE_APP_ID                  com.bloxov.game: switches Apple purchases on
//   GOOGLE_PLAY_SERVICE_ACCOUNT   the service account's JSON key (or that in base64): switches Google purchases on
//   APPLE_IAP_KEY, APPLE_IAP_KEY_ID, APPLE_IAP_ISSUER   App Store Server API key (the .p8 text): finds Apple refunds
//   STEAM_GEMS                    'test': Steam's sandbox (no money moves), only for the usernames in BLOXOV_TEST_WALLET.
//                                 'on': real sales to everyone. Needs STEAM_WEB_API_KEY and STEAM_APP_ID (api.js) too

const crypto = require('node:crypto');

// Product ids are the same in both stores. The gems match WalletRules.GEM_PACKS (the smoke test compares them).
const PRODUCTS = { gems_500: 500, gems_1100: 1100, gems_2400: 2400, gems_6500: 6500 };
// Their prices on Steam in US cents, also WalletRules.GEM_PACKS. (Apple and Google keep their own price lists.)
const STEAM_PRICES = { gems_500: 499, gems_1100: 999, gems_2400: 1999, gems_6500: 4999 };

// Apple Root CA - G3 (https://www.apple.com/certificateauthority/), SHA-256.
const APPLE_ROOT = '63:34:3A:BF:B8:9A:6A:03:EB:B5:7E:9B:3F:5F:A7:BE:7C:4F:5C:75:6F:30:17:B3:A8:C4:88:C3:65:3E:91:79';
// What Apple marks its App Store signing certificates with (DER): the signer 1.2.840.113635.100.6.11.1, and the
// certificate above it 1.2.840.113635.100.6.2.1. Other certificates under the same root don't count.
const SIGNER_MARK = Buffer.from('060a2a864886f76364060b01', 'hex');
const ISSUER_MARK = Buffer.from('060a2a864886f76364060201', 'hex');
const APPLE_API = { Production: 'https://api.storekit.itunes.apple.com', Sandbox: 'https://api.storekit-sandbox.itunes.apple.com' };

const GOOGLE_API = 'https://androidpublisher.googleapis.com/androidpublisher/v3/applications';
const GOOGLE_SCOPE = 'https://www.googleapis.com/auth/androidpublisher';

// https://partner.steamgames.com/doc/webapi/ISteamMicroTxn (the sandbox is the same, with no money in it)
const STEAM_API = 'https://partner.steam-api.com/ISteamMicroTxn';
const STEAM_TEST_APP = '480'; // Valve's example app, which everybody has: nothing is ever sold in it
const STEAM_REVOKED = ['Refunded', 'PartialRefund', 'Chargedback', 'RefundedSuspectedFraud', 'RefundedFriendlyFraud'];
const STEAM_REPORT_MAX = 10000; // lines per report call
const STEAM_REPORT_DAYS = 30; // how far back refunds are looked for each time
const ORDER_WAIT = '5 minutes'; // an order still open after this is asked about without the game
const ORDER_LIFE = 86400000; // one the player still hasn't agreed to after this came to nothing (ms)
const ORDER_GONE = '14 days'; // and one Steam never says anything about isn't asked about any more
const ORDER_BATCH = 50;

const TIMEOUT = 6000;
const REFUND_DAYS = 90; // how long after a purchase its refund is still looked for
const REFUND_BATCH = 200; // Apple purchases asked about per sweep

class PurchaseError extends Error {
  constructor(code, status = 400) {
    super(code);
    this.code = code;
    this.status = status;
  }
}

function fromBase64Url(text) {
  return JSON.parse(Buffer.from(text, 'base64url').toString('utf8'));
}

// A JWT signed with a private key (ES256 for Apple, RS256 for Google).
function signJwt(header, claims, key) {
  const text = [header, claims].map((part) => Buffer.from(JSON.stringify(part)).toString('base64url')).join('.');
  const options = header.alg === 'ES256' ? { key, dsaEncoding: 'ieee-p1363' } : key;
  return `${text}.${crypto.sign('sha256', Buffer.from(text), options).toString('base64url')}`;
}

// What an Apple-signed text (JWS) says, or a 'bad_purchase' error if Apple didn't sign it.
function readAppleJws(jws, { root = APPLE_ROOT } = {}) {
  const bad = () => new PurchaseError('bad_purchase');
  if (typeof jws !== 'string' || jws.length > 20000) throw bad();
  const parts = jws.split('.');
  if (parts.length !== 3) throw bad();
  try {
    const header = fromBase64Url(parts[0]);
    if (header.alg !== 'ES256' || !Array.isArray(header.x5c) || header.x5c.length !== 3) throw bad();
    const [leaf, middle, top] = header.x5c.map((der) => new crypto.X509Certificate(Buffer.from(der, 'base64')));
    if (top.fingerprint256 !== root) throw bad();
    if (!middle.ca || !middle.checkIssued(top) || !middle.verify(top.publicKey)) throw bad();
    if (leaf.ca || !leaf.checkIssued(middle) || !leaf.verify(middle.publicKey)) throw bad();
    if (!leaf.raw.includes(SIGNER_MARK) || !middle.raw.includes(ISSUER_MARK)) throw bad();
    const good = crypto.verify('sha256', Buffer.from(`${parts[0]}.${parts[1]}`),
      { key: leaf.publicKey, dsaEncoding: 'ieee-p1363' }, Buffer.from(parts[2], 'base64url'));
    if (!good) throw bad();
    const body = fromBase64Url(parts[1]);
    // The certificates must have been in date when it was signed (they are replaced every year or two).
    const signed = Number(body.signedDate);
    for (const cert of [leaf, middle]) {
      if (!(signed >= Date.parse(cert.validFrom) && signed <= Date.parse(cert.validTo))) throw bad();
    }
    return body;
  } catch (err) {
    throw err instanceof PurchaseError ? err : bad();
  }
}

async function getJson(fetchImpl, url, options = {}) {
  let reply;
  let body;
  try {
    reply = await fetchImpl(url, { ...options, signal: AbortSignal.timeout(TIMEOUT) });
    body = await reply.json().catch(() => ({}));
  } catch {
    throw new PurchaseError('unavailable', 503);
  }
  return { status: reply.status, ok: reply.ok, body: body || {} };
}

class AppleStore {
  constructor({ appId, key = '', keyId = '', issuer = '', fetchImpl = globalThis.fetch, root = APPLE_ROOT }) {
    Object.assign(this, { appId, key, keyId, issuer, fetchImpl, root });
  }

  _purchase(body) {
    if (body.bundleId !== this.appId || body.type !== 'Consumable' || !/^\d{1,30}$/.test(String(body.transactionId))
        || !APPLE_API[body.environment]) {
      throw new PurchaseError('bad_purchase');
    }
    return {
      ref: String(body.transactionId), order: '', product: body.productId, quantity: Number(body.quantity ?? 1),
      account: String(body.appAccountToken || '').toLowerCase(), test: body.environment !== 'Production',
      refunded: Boolean(body.revocationDate), at: new Date(Number(body.purchaseDate)),
    };
  }

  async check(proof) {
    return this._purchase(readAppleJws(proof, { root: this.root }));
  }

  // The app finishes the transaction itself once the server has answered.
  async finish() {}

  // Which of these paid purchases Apple has refunded since. Off without the App Store Server API key.
  async refunded(rows) {
    if (!this.key || !this.keyId || !this.issuer) return { refs: [], checked: [] };
    const now = Math.floor(Date.now() / 1000);
    const jwt = signJwt({ alg: 'ES256', kid: this.keyId, typ: 'JWT' },
      { iss: this.issuer, iat: now, exp: now + 1200, aud: 'appstoreconnect-v1', bid: this.appId }, this.key);
    const refs = [];
    const checked = [];
    for (const row of rows) {
      const host = APPLE_API[row.test ? 'Sandbox' : 'Production'];
      const reply = await getJson(this.fetchImpl, `${host}/inApps/v1/transactions/${row.store_ref}`,
        { headers: { authorization: `Bearer ${jwt}` } });
      if (reply.status === 404) {
        checked.push(row.store_ref);
        continue;
      }
      if (!reply.ok) throw new Error(`Apple answered ${reply.status}`);
      const bought = this._purchase(readAppleJws(reply.body.signedTransactionInfo, { root: this.root }));
      checked.push(row.store_ref);
      if (bought.refunded && bought.ref === row.store_ref) refs.push(bought.ref);
    }
    return { refs, checked };
  }
}

class GoogleStore {
  constructor({ appId, account, fetchImpl = globalThis.fetch }) {
    Object.assign(this, { appId, account, fetchImpl, token: '', tokenUntil: 0 });
  }

  async _call(path, method = 'GET') {
    if (Date.now() > this.tokenUntil) {
      const now = Math.floor(Date.now() / 1000);
      const assertion = signJwt({ alg: 'RS256', typ: 'JWT' }, { iss: this.account.client_email, scope: GOOGLE_SCOPE,
        aud: 'https://oauth2.googleapis.com/token', iat: now, exp: now + 3600 }, this.account.private_key);
      const reply = await getJson(this.fetchImpl, 'https://oauth2.googleapis.com/token', { method: 'POST',
        body: new URLSearchParams({ grant_type: 'urn:ietf:params:oauth:grant-type:jwt-bearer', assertion }) });
      if (!reply.ok || !reply.body.access_token) throw new PurchaseError('unavailable', 503);
      this.token = reply.body.access_token;
      this.tokenUntil = Date.now() + (Number(reply.body.expires_in || 3600) - 300) * 1000;
    }
    return getJson(this.fetchImpl, `${GOOGLE_API}/${this.appId}/purchases/${path}`,
      { method, headers: { authorization: `Bearer ${this.token}` } });
  }

  async check(proof) {
    if (typeof proof !== 'string' || !/^[A-Za-z0-9._-]{10,2000}$/.test(proof)) throw new PurchaseError('bad_purchase');
    const reply = await this._call(`productsv2/tokens/${encodeURIComponent(proof)}`);
    if ([400, 404, 410].includes(reply.status)) throw new PurchaseError('bad_purchase');
    if (!reply.ok) throw new PurchaseError('unavailable', 503);
    const { body } = reply;
    const state = body.purchaseStateContext && body.purchaseStateContext.purchaseState;
    if (state === 'PENDING') throw new PurchaseError('purchase_pending', 409);
    const lines = Array.isArray(body.productLineItem) ? body.productLineItem : [];
    if (!['PURCHASED', 'CANCELLED'].includes(state) || lines.length !== 1) throw new PurchaseError('bad_purchase');
    const offer = lines[0].productOfferDetails || {};
    return {
      ref: proof, order: String(body.orderId || ''), product: lines[0].productId, quantity: Number(offer.quantity ?? 1),
      account: String(body.obfuscatedExternalAccountId || '').toLowerCase(), test: Boolean(body.testPurchaseContext),
      refunded: state === 'CANCELLED', at: new Date(body.purchaseCompletionTime || Date.now()),
    };
  }

  // Used up, so the same pack can be bought again. Google refunds a purchase nobody confirms within 3 days, and this
  // confirms it too. Failing is fine: the app sends the purchase again next time, and gets here again.
  async finish(bought) {
    await this._call(`products/${encodeURIComponent(bought.product)}/tokens/${encodeURIComponent(bought.ref)}:consume`, 'POST');
  }

  // Every purchase refunded or charged back in Google's last 30 days.
  async refunded() {
    const refs = [];
    let page = '';
    for (let i = 0; i < 50; i++) {
      const reply = await this._call(`voidedpurchases?maxResults=1000${page && `&token=${encodeURIComponent(page)}`}`);
      if (!reply.ok) throw new Error(`Google answered ${reply.status}`);
      for (const row of reply.body.voidedPurchases || []) refs.push(String(row.purchaseToken));
      page = (reply.body.tokenPagination && reply.body.tokenPagination.nextPageToken) || '';
      if (!page) break;
    }
    return { refs, checked: [] };
  }
}

// Steam (https://partner.steamgames.com/doc/features/microtransactions/implementation). We open an order (InitTxn), Steam
// asks the player in its overlay, the game says they agreed, and finishing the order (FinalizeTxn) takes the money.
// Orders live in `steam_orders`, so one that was agreed to while the game or this server went down is still finished.
class SteamStore {
  constructor({ appId, key, test = false, testers = [], fetchImpl = globalThis.fetch }) {
    Object.assign(this, { appId, key, test, testers, fetchImpl });
  }

  // -> { ok, params, error (Steam's number for what went wrong) }. No answer at all: an 'unavailable' error.
  async _call(test, method, params, { post = false } = {}) {
    const url = `${STEAM_API}${test ? 'Sandbox' : ''}/${method}/`;
    const fields = new URLSearchParams({ key: this.key, appid: this.appId, ...params });
    const reply = await getJson(this.fetchImpl, post ? url : `${url}?${fields}`, post ? { method: 'POST', body: fields } : {});
    const { response } = reply.body;
    if (!reply.ok || !response || !['OK', 'Failure'].includes(response.result)) {
      console.error(`stash-api: Steam ${method} answered ${reply.status}`); // (403: the key or the app id is wrong)
      throw new PurchaseError('unavailable', 503);
    }
    const error = response.error || {};
    return { ok: response.result === 'OK', params: response.params || {}, error: Number(error.errorcode || 0), text: String(error.errordesc || '') };
  }

  // Can this account buy? In the sandbox gems cost nothing, so only test accounts can.
  async sells(db, accountId) {
    if (!this.test) return true;
    const found = await db.query('select username from accounts where id = $1', [accountId]);
    return found.rowCount > 0 && this.testers.includes(found.rows[0].username.toLowerCase());
  }

  // Opens an order; Steam then asks the player (`steamId`, whose game this is) in its overlay. Answers its number.
  async start(db, accountId, steamId, product) {
    if (!Object.hasOwn(PRODUCTS, product)) throw new PurchaseError('bad_item');
    if (!(await this.sells(db, accountId))) throw new PurchaseError('store_off', 503);
    // (random, so two databases never use the same one; below 2^53, which JSON and Godot keep exactly)
    const id = String(crypto.randomInt(2 ** 47) * 32 + crypto.randomInt(1, 32));
    await db.query('insert into steam_orders (id, account_id, product, test) values ($1, $2, $3, $4)', [id, accountId, product, this.test]);
    const gems = PRODUCTS[product];
    let reply;
    try {
      reply = await this._call(this.test, 'InitTxn/v3', { orderid: id, steamid: steamId, itemcount: '1', language: 'en',
        currency: 'USD', usersession: 'client', 'itemid[0]': String(gems), 'qty[0]': '1', 'amount[0]': String(STEAM_PRICES[product]),
        'description[0]': `${gems} gems`, 'category[0]': 'Gems' }, { post: true });
    } catch (err) {
      await this._close(db, id, 'dropped'); // (no answer: Steam's advice is to forget this order and open another)
      throw err;
    }
    if (!reply.ok) {
      await this._close(db, id, 'dropped');
      console.error(`stash-api: Steam refused an order (${reply.error} ${reply.text})`);
      throw new PurchaseError(reply.error === 107 ? 'steam_open_order' : 'steam_refused', 409);
    }
    return id;
  }

  async _close(db, id, state) {
    await db.query(`update steam_orders set state = $2 where id = $1 and state = 'open'`, [id, state]);
  }

  // `proof` is the order's number, from a game whose player agreed to it.
  async check(proof, db) {
    if (typeof proof !== 'string' || !/^\d{1,16}$/.test(proof)) throw new PurchaseError('bad_purchase');
    const order = (await db.query('select id, account_id, product, test, state, created_at from steam_orders where id = $1', [proof])).rows[0];
    if (!order || order.state === 'dropped') throw new PurchaseError('bad_purchase');
    const bought = { ref: order.id, order: '', product: order.product, quantity: 1, account: order.account_id, test: order.test,
      refunded: false, at: order.created_at };
    if (order.state === 'paid') return bought; // (its gems are in already)
    // (no answer, or a no, can still be a payment that went through: what Steam says about the order decides)
    const done = await this._call(order.test, 'FinalizeTxn/v2', { orderid: order.id }, { post: true }).catch(() => ({ ok: false }));
    if (done.ok) return { ...bought, order: String(done.params.transid || '') };
    return this._look(order, bought, db);
  }

  // What became of an order.
  async _look(order, bought, db) {
    const reply = await this._call(order.test, 'QueryTxn/v3', { orderid: order.id });
    const status = reply.ok ? String(reply.params.status) : '';
    if (status === 'Succeeded') return { ...bought, order: String(reply.params.transid || '') };
    if (status === 'Failed' || STEAM_REVOKED.includes(status)) {
      await this._close(db, order.id, 'dropped');
      throw new PurchaseError(status === 'Failed' ? 'not_paid' : 'refunded', 409);
    }
    throw new PurchaseError('unavailable', 503); // (not agreed to yet, or Steam can't say: asked again)
  }

  async finish(bought, db) {
    await this._close(db, bought.ref, 'paid');
  }

  // Orders the game never came back about: which ones the player had agreed to.
  async unfinished(db) {
    await db.query(`update steam_orders set state = 'dropped' where state = 'open' and created_at < now() - interval '${ORDER_GONE}'`);
    const rows = (await db.query(`update steam_orders set checked_at = now() where id in (select id from steam_orders
      where state = 'open' and checked_at < now() - interval '${ORDER_WAIT}' order by checked_at limit ${ORDER_BATCH})
      returning id, account_id, test, created_at`)).rows;
    const agreed = [];
    for (const row of rows) {
      const reply = await this._call(row.test, 'QueryTxn/v3', { orderid: row.id }).catch(() => null);
      if (!reply) continue; // (no answer: next time)
      const status = reply.ok ? String(reply.params.status) : '';
      const old = Date.now() - new Date(row.created_at).getTime() > ORDER_LIFE;
      if (['Approved', 'Succeeded'].includes(status)) agreed.push(row);
      else if (old || status === 'Failed' || STEAM_REVOKED.includes(status)) await this._close(db, row.id, 'dropped');
    }
    return agreed;
  }

  // Every order Steam took back (refunds, disputes, fraud) in its last 30 days.
  async refunded() {
    const refs = [];
    let from = `${new Date(Date.now() - STEAM_REPORT_DAYS * 86400000).toISOString().slice(0, 19)}Z`;
    for (let i = 0; i < 20; i++) {
      const reply = await this._call(this.test, 'GetReport/v5', { type: 'CHARGEBACK', time: from, maxresults: String(STEAM_REPORT_MAX) });
      if (!reply.ok) throw new Error(`Steam answered ${reply.error} ${reply.text}`);
      const orders = reply.params.orders || [];
      if (!Array.isArray(orders)) throw new Error("Steam's report looks different now");
      for (const order of orders) if (STEAM_REVOKED.includes(order.status)) refs.push(String(order.orderid));
      // (the next part starts at this one's latest time)
      const last = orders.map((order) => String(order.time)).sort().pop();
      if (!last || last <= from) break;
      from = last;
    }
    return { refs, checked: [] };
  }
}

function steamStoreFromEnvironment(env, fetchImpl) {
  const mode = String(env.STEAM_GEMS || '').trim().toLowerCase();
  if (!mode || mode === 'off') return null;
  const key = String(env.STEAM_WEB_API_KEY || '').trim();
  const appId = String(env.STEAM_APP_ID || '').trim();
  if (!['test', 'on'].includes(mode) || !key || !/^\d+$/.test(appId) || appId === STEAM_TEST_APP) {
    console.error("stash-api: gems are off on Steam: STEAM_GEMS is 'test' or 'on', with STEAM_WEB_API_KEY and Bloxov's own STEAM_APP_ID");
    return null;
  }
  const testers = String(env.BLOXOV_TEST_WALLET || '').split(',').map((name) => name.trim().toLowerCase()).filter(Boolean);
  return new SteamStore({ appId, key, test: mode === 'test', testers, fetchImpl });
}

function storesFromEnvironment(env = process.env, fetchImpl = globalThis.fetch) {
  const appId = String(env.PHONE_APP_ID || '').trim();
  const stores = {};
  const steam = steamStoreFromEnvironment(env, fetchImpl);
  if (steam) stores.steam = steam;
  if (!appId) return stores;
  // (hosts keep a multi-line key as one line with \n in it)
  const key = String(env.APPLE_IAP_KEY || '').replace(/\\n/g, '\n').trim();
  stores.apple = new AppleStore({ appId, key, keyId: String(env.APPLE_IAP_KEY_ID || '').trim(),
    issuer: String(env.APPLE_IAP_ISSUER || '').trim(), fetchImpl });
  const raw = String(env.GOOGLE_PLAY_SERVICE_ACCOUNT || '').trim();
  if (raw) {
    let account = {};
    try {
      account = JSON.parse(raw.startsWith('{') ? raw : Buffer.from(raw, 'base64').toString('utf8'));
    } catch {
      // (said below, without the key in it; accounts must still start)
    }
    if (account.client_email && account.private_key) stores.google = new GoogleStore({ appId, account, fetchImpl });
    else console.error('stash-api: GOOGLE_PLAY_SERVICE_ACCOUNT is not a service account key, so Google purchases are off');
  }
  return stores;
}

// What a refund's debt locks: the newest things bought with gems that they still own, only as many as it takes to cover
// what they owe (owner, 2026-12-26). Skins and pets only: stash space stays, and the paid pass pauses in the game.
async function lockedItems(db, accountId, owed, owned) {
  if (owed <= 0) return [];
  const rows = (await db.query(`select gems_delta, detail->'own' as own from wallet_ledger
    where account_id = $1 and reason = 'shop_buy' and gems_delta < 0 order by id desc`, [accountId])).rows;
  const locked = [];
  let left = owed;
  for (const row of rows) {
    if (left <= 0) break;
    const ids = (Array.isArray(row.own) ? row.own : []).filter((id) => owned.includes(id) && !locked.includes(id));
    if (!ids.length) continue;
    locked.push(...ids);
    left += Number(row.gems_delta);
  }
  return locked;
}

// Adds gems inside a transaction, after paying off gems owed from a refund. Answers how the wallet changed.
async function addGems(db, accountId, gems) {
  await db.query('insert into wallets (account_id) values ($1) on conflict (account_id) do nothing', [accountId]);
  const row = (await db.query('select tokens, gems, gems_owed from wallets where account_id = $1 for update', [accountId])).rows[0];
  const paid = Math.min(Number(row.gems_owed), gems);
  const after = Number(row.gems) + gems - paid;
  await db.query('update wallets set gems = $2, gems_owed = gems_owed - $3, updated_at = now() where account_id = $1',
    [accountId, after, paid]);
  return { delta: gems - paid, tokens: Number(row.tokens), gems: after, paid };
}

async function ledger(db, accountId, ref, reason, change, detail) {
  await db.query(`insert into wallet_ledger (account_id, ref, reason, tokens_delta, gems_delta, tokens_after, gems_after, detail)
    values ($1, $2, $3, 0, $4, $5, $6, $7)`, [accountId, ref, reason, change.delta, change.tokens, change.gems, JSON.stringify(detail)]);
}

// A ledger ref: Google's tokens are longer than a ref may be, so it is a hash.
function ledgerRef(kind, store, ref) {
  return `${kind}:${store}:${crypto.createHash('sha256').update(ref).digest('hex').slice(0, 40)}`;
}

class Purchases {
  // `tx`: StashApi's transaction helper. `stores`: { apple, google, steam }, each only when it is set up.
  constructor(pool, tx, stores = {}) {
    Object.assign(this, { pool, tx, stores });
  }

  // Opens an order in a store where we do that (Steam). Answers its number.
  async start({ account_id, store, steam_id, product }) {
    const shop = Object.hasOwn(this.stores, store) ? this.stores[store] : null;
    if (!shop || !shop.start) throw new PurchaseError('store_off', 503);
    return shop.start(this.pool, account_id, steam_id, product);
  }

  // The stores this account can open orders in: its game shows the gem packs as on sale there.
  async selling(accountId) {
    const names = [];
    for (const [name, shop] of Object.entries(this.stores)) if (shop.sells && await shop.sells(this.pool, accountId)) names.push(name);
    return names;
  }

  // Gives the gems of a purchase to `account_id`. The same purchase again answers `repeat: true` and gives nothing.
  async credit({ account_id, store, proof }) {
    const shop = Object.hasOwn(this.stores, store) ? this.stores[store] : null;
    if (!shop) throw new PurchaseError('store_off', 503);
    const bought = await shop.check(proof, this.pool);
    // (bought for one account, sent while signed in to another: it waits for the right one)
    if (bought.account && bought.account !== String(account_id).toLowerCase()) throw new PurchaseError('other_account', 409);
    const gems = Object.hasOwn(PRODUCTS, bought.product) ? PRODUCTS[bought.product] * bought.quantity : 0;
    if (!Number.isInteger(gems) || gems <= 0 || bought.quantity > 100) throw new PurchaseError('bad_purchase');
    if (bought.refunded) await this.refund(store, bought.ref); // (StoreKit hands a refunded one to the app again)
    const result = await this.tx(async (db) => {
      const known = await db.query('select 1 from accounts where id = $1', [account_id]);
      if (!known.rowCount) throw new PurchaseError('no_account', 404);
      const seen = await db.query('select account_id, state from purchases where store = $1 and store_ref = $2', [store, bought.ref]);
      if (seen.rowCount) {
        if (seen.rows[0].account_id !== account_id) throw new PurchaseError('other_account', 409);
        return { gems: 0, repeat: true };
      }
      if (bought.refunded) throw new PurchaseError('refunded', 409);
      const row = await db.query(`insert into purchases (account_id, store, store_ref, order_id, product, gems, test, purchased_at)
        values ($1, $2, $3, $4, $5, $6, $7, $8) on conflict (store, store_ref) do nothing returning id`,
      [account_id, store, bought.ref, bought.order, bought.product, gems, bought.test, bought.at.toISOString()]);
      if (!row.rowCount) return { gems: 0, repeat: true }; // (sent twice at once: the other one counts)
      const change = await addGems(db, account_id, gems);
      await ledger(db, account_id, ledgerRef('buy', store, bought.ref), 'gems_buy', change,
        { purchase: Number(row.rows[0].id), store, product: bought.product, test: bought.test, owed_paid: change.paid });
      return { gems: change.delta, owed_paid: change.paid, repeat: false };
    });
    await shop.finish(bought, this.pool).catch((err) => console.error(`stash-api: ${store} purchase not finished yet: ${err.message}`));
    return result;
  }

  // Takes a refunded purchase's gems back. Gems already spent are owed, and lock what they bought (lockedItems).
  async refund(store, ref) {
    return this.tx(async (db) => {
      const found = await db.query(`update purchases set state = 'refunded', refunded_at = now()
        where store = $1 and store_ref = $2 and state = 'paid' returning id, account_id, gems`, [store, ref]);
      const row = found.rows[0];
      if (!row) return false;
      if (!row.account_id) return true; // (the account is gone)
      const wallet = (await db.query('select tokens, gems from wallets where account_id = $1 for update', [row.account_id])).rows[0];
      if (!wallet) return true;
      const taken = Math.min(Number(wallet.gems), Number(row.gems));
      const owed = Number(row.gems) - taken;
      await db.query('update wallets set gems = gems - $2, gems_owed = gems_owed + $3, updated_at = now() where account_id = $1',
        [row.account_id, taken, owed]);
      await ledger(db, row.account_id, ledgerRef('refund', store, ref), 'gems_refund',
        { delta: -taken, tokens: Number(wallet.tokens), gems: Number(wallet.gems) - taken }, { purchase: Number(row.id), store, owed });
      return true;
    });
  }

  // Finishes orders that were agreed to while the game or this server was gone (index.js runs it every few minutes).
  async sweepOrders() {
    let count = 0;
    for (const [store, shop] of Object.entries(this.stores)) {
      if (!shop.unfinished) continue;
      for (const order of await shop.unfinished(this.pool)) {
        try {
          if (!(await this.credit({ account_id: order.account_id, store, proof: order.id })).repeat) count += 1;
        } catch (err) {
          console.error(`stash-api: ${store} order ${order.id} not finished: ${err.message}`);
        }
      }
    }
    return { finished: count };
  }

  // Asks the stores which purchases were refunded (index.js runs it every few hours).
  async sweepRefunds() {
    let count = 0;
    for (const [store, shop] of Object.entries(this.stores)) {
      try {
        const rows = store !== 'apple' ? [] : (await this.pool.query(`select store_ref, test from purchases
          where store = $1 and state = 'paid' and created_at > now() - interval '${REFUND_DAYS} days'
          and checked_at < now() - interval '20 hours' order by checked_at limit ${REFUND_BATCH}`, [store])).rows;
        const { refs, checked } = await shop.refunded(rows);
        for (const ref of refs) if (await this.refund(store, ref)) count += 1;
        if (checked.length) {
          await this.pool.query('update purchases set checked_at = now() where store = $1 and store_ref = any($2)', [store, checked]);
        }
      } catch (err) {
        console.error(`stash-api: ${store} refunds not checked: ${err.message}`);
      }
    }
    return { refunded: count };
  }
}

module.exports = { Purchases, PurchaseError, AppleStore, GoogleStore, SteamStore, storesFromEnvironment, readAppleJws, signJwt, addGems, lockedItems, PRODUCTS, STEAM_PRICES };
