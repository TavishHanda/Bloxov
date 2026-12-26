'use strict';
// Gem purchases in the phone apps (docs/context/WALLET.md, "Phone purchases"). The phone only passes on the store's own
// proof; nothing it says about the product, the price or the gems is believed:
//   Apple:  the signed transaction (JWS) StoreKit gives the app. Its certificates must lead to Apple's root, pinned here.
//   Google: a purchase token, which Google's own server is asked about.
// Each purchase gives its gems once (a unique row in `purchases`), and a refunded one takes them back (sweepRefunds).
// All calls go out to Apple and Google: nothing here needs a public address.
//
// Settings (environment), all unset = the store is off and buying answers 'store_off':
//   PHONE_APP_ID                  com.bloxov.game: switches Apple purchases on
//   GOOGLE_PLAY_SERVICE_ACCOUNT   the service account's JSON key (or that in base64): switches Google purchases on
//   APPLE_IAP_KEY, APPLE_IAP_KEY_ID, APPLE_IAP_ISSUER   App Store Server API key (the .p8 text): finds Apple refunds

const crypto = require('node:crypto');

// Product ids are the same in both stores. The gems match WalletRules.GEM_PACKS (the smoke test compares them).
const PRODUCTS = { gems_500: 500, gems_1100: 1100, gems_2400: 2400, gems_6500: 6500 };

// Apple Root CA - G3 (https://www.apple.com/certificateauthority/), SHA-256.
const APPLE_ROOT = '63:34:3A:BF:B8:9A:6A:03:EB:B5:7E:9B:3F:5F:A7:BE:7C:4F:5C:75:6F:30:17:B3:A8:C4:88:C3:65:3E:91:79';
// What Apple marks its App Store signing certificates with (DER): the signer 1.2.840.113635.100.6.11.1, and the
// certificate above it 1.2.840.113635.100.6.2.1. Other certificates under the same root don't count.
const SIGNER_MARK = Buffer.from('060a2a864886f76364060b01', 'hex');
const ISSUER_MARK = Buffer.from('060a2a864886f76364060201', 'hex');
const APPLE_API = { Production: 'https://api.storekit.itunes.apple.com', Sandbox: 'https://api.storekit-sandbox.itunes.apple.com' };

const GOOGLE_API = 'https://androidpublisher.googleapis.com/androidpublisher/v3/applications';
const GOOGLE_SCOPE = 'https://www.googleapis.com/auth/androidpublisher';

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

function storesFromEnvironment(env = process.env, fetchImpl = globalThis.fetch) {
  const appId = String(env.PHONE_APP_ID || '').trim();
  const stores = {};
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
  // `tx`: StashApi's transaction helper. `stores`: { apple, google }, each only when it is set up.
  constructor(pool, tx, stores = {}) {
    Object.assign(this, { pool, tx, stores });
  }

  // Gives the gems of a purchase to `account_id`. The same purchase again answers `repeat: true` and gives nothing.
  async credit({ account_id, store, proof }) {
    const shop = Object.hasOwn(this.stores, store) ? this.stores[store] : null;
    if (!shop) throw new PurchaseError('store_off', 503);
    const bought = await shop.check(proof);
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
    await shop.finish(bought).catch((err) => console.error(`stash-api: ${store} purchase not finished yet: ${err.message}`));
    return result;
  }

  // Takes a refunded purchase's gems back. Gems already spent are owed; what they bought stays.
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

module.exports = { Purchases, PurchaseError, AppleStore, GoogleStore, storesFromEnvironment, readAppleJws, signJwt, addGems, PRODUCTS };
