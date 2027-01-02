'use strict';
// Bloxov's Stash API (Stash update, 0.31; docs/STASH_UPDATE_PLAN.md sections 5-8).
//
// Only the Godot game server talks to it, over 127.0.0.1 with a service token: players never reach it. It knows
// nothing about items: the game server checks those (ItemDB lives in GDScript) and this stores the online profile in
// the game's own saved shape. What it does own: accounts, password hashes, remember-me sessions, recovery codes,
// lockouts, bans, deletion, and the revision that stops two writers overwriting each other.
//
// Passwords: scrypt (Node's built-in, memory-hard; no native packages to build on the server image). The plan said
// Argon2id; scrypt is the other hash OWASP recommends, and switching later only needs a prefix check on login.

const crypto = require('node:crypto');
const { Purchases, PurchaseError, lockedItems } = require('./purchases');

const SCRYPT = { N: 16384, r: 8, p: 1, maxmem: 64 * 1024 * 1024 };
const SESSION_DAYS = 30;
const LOCK_AFTER = 10;
const LOCK_MINUTES = 15;
const DELETE_GRACE_DAYS = 30;
const INACTIVE_MONTHS = 12;
const BAN_STEPS_HOURS = [24, 24 * 7]; // then permanent (owner, 2026-11-04)
const USERNAME_RE = /^[A-Za-z0-9_.-]{3,20}$/;
const SERVER_GONE_S = 15; // a game server that hasn't checked in for this long is gone (ServerRing beats every second)
const RENAME_DAYS = 30; // a username can change once in this many days (0.36.27)
const COMMON_PASSWORDS = new Set([
  'password', 'password1', 'password12', 'password123', '1234567890', '0123456789', '12345678910', 'qwertyuiop',
  'iloveyou12', 'qwerty1234', '1q2w3e4r5t', 'abcdefghij', 'aaaaaaaaaa', '1111111111', 'letmein123', 'welcome123',
  'football12', 'baseball12', 'princess12', 'sunshine12', 'passw0rd12', 'bloxovbloxov', 'bloxov1234',
]);

class ApiError extends Error {
  constructor(code, status = 400, extra = {}) {
    super(code);
    this.code = code;
    this.status = status;
    this.extra = extra;
  }
}

function sha256(text) {
  return crypto.createHash('sha256').update(text).digest('hex');
}

function hashPassword(password) {
  const salt = crypto.randomBytes(16);
  const key = crypto.scryptSync(password, salt, 64, SCRYPT);
  return `scrypt$${SCRYPT.N}$${SCRYPT.r}$${SCRYPT.p}$${salt.toString('base64')}$${key.toString('base64')}`;
}

function checkPassword(password, stored) {
  const parts = String(stored).split('$');
  if (parts.length !== 6 || parts[0] !== 'scrypt') return false;
  const [, N, r, p, salt, key] = parts;
  const want = Buffer.from(key, 'base64');
  const got = crypto.scryptSync(password, Buffer.from(salt, 'base64'), want.length,
    { N: Number(N), r: Number(r), p: Number(p), maxmem: SCRYPT.maxmem });
  return crypto.timingSafeEqual(want, got);
}

// A hash to compare against when the username doesn't exist, so a wrong name takes as long as a wrong password.
const DUMMY_HASH = hashPassword(crypto.randomBytes(12).toString('hex'));

// 12 characters like K7QP-3M9X-2RTW, no 0/O/1/I to misread.
function newRecoveryCode() {
  const letters = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  const bytes = crypto.randomBytes(12);
  let out = '';
  for (let i = 0; i < 12; i++) {
    if (i && i % 4 === 0) out += '-';
    out += letters[bytes[i] % letters.length];
  }
  return out;
}

function cleanCode(code) {
  return String(code || '').toUpperCase().replace(/[^A-Z0-9]/g, '');
}

function checkNewPassword(password) {
  if (typeof password !== 'string' || password.length < 10) throw new ApiError('weak_password');
  if (password.length > 128) throw new ApiError('weak_password');
  if (COMMON_PASSWORDS.has(password.toLowerCase())) throw new ApiError('common_password');
}

function checkProfile(profile) {
  if (!profile || typeof profile !== 'object' || Array.isArray(profile)) throw new ApiError('bad_profile');
  if (JSON.stringify(profile).length > 200000) throw new ApiError('bad_profile');
}

// Steam sign-in (0.39.43): a ticket from the Steam build (ISteamUser::GetAuthTicketForWebApi, identity STEAM_IDENTITY)
// is checked with Steam's Web API, which answers with the player's Steam ID. Needs the publisher Web API key of the
// game's Steam app (STEAM_WEB_API_KEY, from Steamworks once the app exists) and its app id (STEAM_APP_ID). Without a
// key, Steam sign-in answers 'steam_off' and nothing else changes.
const STEAM_IDENTITY = 'bloxov';

function steamFromEnvironment(env = process.env, fetchImpl = globalThis.fetch) {
  const key = String(env.STEAM_WEB_API_KEY || '').trim();
  const appId = String(env.STEAM_APP_ID || '').trim();
  if (!key || !/^\d+$/.test(appId)) return null;
  return async (ticket) => {
    const url = 'https://partner.steam-api.com/ISteamUserAuth/AuthenticateUserTicket/v1/'
      + `?key=${encodeURIComponent(key)}&appid=${appId}&ticket=${ticket}&identity=${STEAM_IDENTITY}`;
    const reply = await fetchImpl(url, { signal: AbortSignal.timeout(10000) });
    const body = await reply.json().catch(() => ({}));
    const params = body && body.response && body.response.params;
    if (!params || params.result !== 'OK' || !/^\d{17}$/.test(String(params.steamid || ''))) return null;
    return String(params.steamid);
  };
}

// A wallet as the game server gets it. `owed`: gems still owed from a refund; `locked`: the owned things that locks.
async function walletOut(db, accountId, row) {
  if (!row) return { tokens: 0, gems: 0, owned: [], pass: {}, owed: 0, locked: [] };
  const owned = Array.isArray(row.owned) ? row.owned : [];
  const owed = Number(row.gems_owed);
  return { tokens: Number(row.tokens), gems: Number(row.gems), owned, pass: row.pass && typeof row.pass === 'object' ? row.pass : {},
    owed, locked: await lockedItems(db, accountId, owed, owned) };
}

class StashApi {
  // `steam`: async (ticket hex) -> Steam ID string, or null for a ticket Steam refused; leave it out for no Steam.
  // `stores`: the stores gems are sold in (purchases.js storesFromEnvironment); none by default.
  constructor(pool, { now = () => new Date(), steam = null, stores = {} } = {}) {
    this.pool = pool;
    this.now = now;
    this.steam = steam;
    this.purchases = new Purchases(pool, (work) => this._tx(work), stores);
  }

  async _steamId(ticket) {
    if (!this.steam) throw new ApiError('steam_off', 503);
    if (typeof ticket !== 'string' || !/^[0-9a-fA-F]{20,4096}$/.test(ticket)) throw new ApiError('bad_steam', 401);
    let id;
    try {
      id = await this.steam(ticket);
    } catch {
      throw new ApiError('unavailable', 503);
    }
    if (!id) throw new ApiError('bad_steam', 401);
    return id;
  }

  async _steamAccount(db, steamId) {
    const found = await db.query(`select a.* from credentials c join accounts a on a.id = c.account_id
      where c.kind = 'steam' and c.external_id = $1 and c.revoked_at is null for update of a`, [steamId]);
    return found.rows[0] || null;
  }

  async _tx(work) {
    const client = await this.pool.connect();
    try {
      await client.query('begin');
      const result = await work(client);
      await client.query('commit');
      return result;
    } catch (err) {
      await client.query('rollback').catch(() => {});
      throw err;
    } finally {
      client.release();
    }
  }

  async _newSession(db, accountId) {
    // One session per account (owner, 2026-11-04): signing in anywhere ends the others.
    await db.query('update sessions set revoked_at = now() where account_id = $1 and revoked_at is null', [accountId]);
    const token = crypto.randomBytes(32).toString('base64url');
    await db.query(
      `insert into sessions (account_id, token_hash, expires_at) values ($1, $2, now() + interval '${SESSION_DAYS} days')`,
      [accountId, sha256(token)]);
    return token;
  }

  // Which other game server has this account's player right now (its seat), or 0. `server` is the asking server's boot
  // id; without one (a single server) nothing is checked. Otherwise the account becomes `server`'s.
  async _claim(db, account, server) {
    if (!server) return 0;
    const row = await db.query('select live_on from accounts where id = $1 for update', [account.id]);
    const owner = row.rows[0].live_on;
    if (owner && owner !== server) {
      // (a newer run of the same seat means the old one is gone, whatever its last check-in says)
      const alive = await db.query(`select seat from servers s where boot = $1 and seen_at > now() - interval '${SERVER_GONE_S} seconds'
        and not exists (select 1 from servers n where n.seat = s.seat and n.boot <> s.boot and n.seen_at > s.seen_at)`, [owner]);
      if (alive.rowCount) return alive.rows[0].seat;
    }
    await db.query('update accounts set live_on = $2 where id = $1', [account.id, server]);
    return 0;
  }

  async _signedIn(db, account, token, extra = {}, server = null) {
    const seat = await this._claim(db, account, server);
    // (the game goes to that server and resumes there with this token: Net._move)
    if (seat) return { elsewhere: seat, token, username: account.username };
    const profile = await db.query('select * from profiles where account_id = $1', [account.id]);
    await db.query('update accounts set last_seen_at = now() where id = $1', [account.id]);
    const row = profile.rows[0];
    const steam = await db.query(`select 1 from credentials where account_id = $1 and kind = 'steam' and revoked_at is null`, [account.id]);
    return {
      steam_linked: steam.rowCount > 0,
      spectator: account.spectator === true,
      account_id: account.id,
      username: account.username,
      display_name: account.display_name,
      look: account.look,
      tutorial: account.tutorial,
      token,
      profile: row.data,
      revision: Number(row.revision),
      raid: { state: row.raid_state, id: row.raid_id, snapshot: row.raid_snapshot },
      ...extra,
    };
  }

  _gate(account) {
    if (account.banned_until && new Date(account.banned_until) > this.now()) {
      throw new ApiError('banned', 403, { until: account.banned_until, reason: account.ban_reason || '' });
    }
  }

  async signup({ username, password, display_name = '', profile, server = null }) {
    if (typeof username !== 'string' || !USERNAME_RE.test(username)) throw new ApiError('bad_username');
    checkNewPassword(password);
    checkProfile(profile);
    const code = newRecoveryCode();
    const hash = hashPassword(password);
    return this._tx(async (db) => {
      const taken = await db.query('select 1 from accounts where lower(username) = lower($1)', [username]);
      if (taken.rowCount) throw new ApiError('username_taken', 409);
      const made = await db.query(
        `insert into accounts (username, display_name, password_hash, recovery_hash) values ($1, $2, $3, $4) returning *`,
        [username, String(display_name).slice(0, 16), hash, sha256(cleanCode(code))]);
      const account = made.rows[0];
      await db.query('insert into profiles (account_id, data) values ($1, $2)', [account.id, profile]);
      const token = await this._newSession(db, account.id);
      return this._signedIn(db, account, token, { recovery_code: code }, server);
    });
  }

  async login({ username, password, cancel_delete = false, server = null }) {
    if (typeof username !== 'string' || typeof password !== 'string') throw new ApiError('bad_login', 401);
    return this._tx(async (db) => {
      const found = await db.query('select * from accounts where lower(username) = lower($1) for update', [username]);
      const account = found.rows[0];
      if (!account) {
        checkPassword(password, DUMMY_HASH);
        throw new ApiError('bad_login', 401);
      }
      if (account.locked_until && new Date(account.locked_until) > this.now()) {
        throw new ApiError('locked', 429, { until: account.locked_until });
      }
      if (!checkPassword(password, account.password_hash)) {
        const fails = account.failed_logins + 1;
        if (fails >= LOCK_AFTER) {
          await db.query(`update accounts set failed_logins = 0, locked_until = now() + interval '${LOCK_MINUTES} minutes' where id = $1`, [account.id]);
        } else {
          await db.query('update accounts set failed_logins = $2 where id = $1', [account.id, fails]);
        }
        // (the failed count must stick even though the call fails)
        await db.query('commit');
        await db.query('begin');
        throw new ApiError('bad_login', 401);
      }
      await db.query('update accounts set failed_logins = 0, locked_until = null where id = $1', [account.id]);
      if (account.deleted_at) {
        if (!cancel_delete) {
          throw new ApiError('deleted', 403, { delete_on: new Date(new Date(account.deleted_at).getTime() + DELETE_GRACE_DAYS * 86400000).toISOString() });
        }
        await db.query('update accounts set deleted_at = null where id = $1', [account.id]);
      }
      this._gate(account);
      const token = await this._newSession(db, account.id);
      return this._signedIn(db, account, token, {}, server);
    });
  }

  // SIGN IN WITH STEAM (0.39.43): the account linked to this Steam ID. None yet: 'steam_not_linked' (the game then
  // offers linking it to an account they sign in to, or a new account).
  async steamLogin({ ticket, cancel_delete = false, server = null }) {
    const steamId = await this._steamId(ticket);
    return this._tx(async (db) => {
      const account = await this._steamAccount(db, steamId);
      if (!account) throw new ApiError('steam_not_linked', 404);
      if (account.deleted_at) {
        if (!cancel_delete) {
          throw new ApiError('deleted', 403, { delete_on: new Date(new Date(account.deleted_at).getTime() + DELETE_GRACE_DAYS * 86400000).toISOString() });
        }
        await db.query('update accounts set deleted_at = null where id = $1', [account.id]);
      }
      this._gate(account);
      const token = await this._newSession(db, account.id);
      return this._signedIn(db, account, token, {}, server);
    });
  }

  // A new account made from the Steam build: a username, no password (a random one nobody knows). The recovery code
  // it gets sets a password later, for playing on the website too.
  async steamSignup({ ticket, username, display_name = '', profile, server = null }) {
    if (typeof username !== 'string' || !USERNAME_RE.test(username)) throw new ApiError('bad_username');
    checkProfile(profile);
    const steamId = await this._steamId(ticket);
    const code = newRecoveryCode();
    const hash = hashPassword(crypto.randomBytes(24).toString('base64'));
    try {
      return await this._tx(async (db) => {
        if (await this._steamAccount(db, steamId)) throw new ApiError('steam_taken', 409);
        const taken = await db.query('select 1 from accounts where lower(username) = lower($1)', [username]);
        if (taken.rowCount) throw new ApiError('username_taken', 409);
        const made = await db.query(
          `insert into accounts (username, display_name, password_hash, recovery_hash) values ($1, $2, $3, $4) returning *`,
          [username, String(display_name).slice(0, 16), hash, sha256(cleanCode(code))]);
        const account = made.rows[0];
        await db.query('insert into profiles (account_id, data) values ($1, $2)', [account.id, profile]);
        await db.query(`insert into credentials (account_id, kind, external_id) values ($1, 'steam', $2)`, [account.id, steamId]);
        const token = await this._newSession(db, account.id);
        return this._signedIn(db, account, token, { recovery_code: code }, server);
      });
    } catch (err) {
      if (err.code === '23505') throw new ApiError('steam_taken', 409); // (two at once: the index decides)
      throw err;
    }
  }

  // LINK STEAM on the account page: a signed-in account takes this Steam ID (one Steam ID per account, and the other
  // way round). Linking again replaces an older Steam ID on the account.
  async steamLink({ account_id, ticket }) {
    const steamId = await this._steamId(ticket);
    try {
      return await this._tx(async (db) => {
        const owner = await this._steamAccount(db, steamId);
        if (owner && owner.id !== account_id) throw new ApiError('steam_taken', 409);
        if (!owner) {
          await db.query(`update credentials set revoked_at = now() where account_id = $1 and kind = 'steam' and revoked_at is null`, [account_id]);
          await db.query(`insert into credentials (account_id, kind, external_id) values ($1, 'steam', $2)`, [account_id, steamId]);
        }
        return { steam_linked: true };
      });
    } catch (err) {
      if (err.code === '23505') throw new ApiError('steam_taken', 409);
      throw err;
    }
  }

  // UNLINK STEAM: the account goes back to username and password only.
  async steamUnlink({ account_id }) {
    await this.pool.query(`update credentials set revoked_at = now() where account_id = $1 and kind = 'steam' and revoked_at is null`, [account_id]);
    return { steam_linked: false };
  }

  // Remember me: the token from an earlier sign-in. The 30 days start again each time it's used.
  async resume({ token, server = null }) {
    if (typeof token !== 'string' || token.length < 20) throw new ApiError('bad_session', 401);
    return this._tx(async (db) => {
      const found = await db.query(
        `select a.*, s.id as session_id from sessions s join accounts a on a.id = s.account_id
         where s.token_hash = $1 and s.revoked_at is null and s.expires_at > now() and a.deleted_at is null`, [sha256(token)]);
      const account = found.rows[0];
      if (!account) throw new ApiError('bad_session', 401);
      this._gate(account);
      await db.query(`update sessions set last_seen_at = now(), expires_at = now() + interval '${SESSION_DAYS} days' where id = $1`, [account.session_id]);
      return this._signedIn(db, account, token, {}, server);
    });
  }

  async logout({ account_id }) {
    await this.pool.query('update sessions set revoked_at = now() where account_id = $1 and revoked_at is null', [account_id]);
    return { ok: true };
  }

  // A forgotten password: the one-time recovery code sets a new one, ends every session and gives a new code.
  async recover({ username, recovery_code, new_password, server = null }) {
    checkNewPassword(new_password);
    return this._tx(async (db) => {
      const found = await db.query('select * from accounts where lower(username) = lower($1) and deleted_at is null for update', [String(username)]);
      const account = found.rows[0];
      const given = sha256(cleanCode(recovery_code));
      if (!account || !account.recovery_hash
          || !crypto.timingSafeEqual(Buffer.from(given), Buffer.from(account.recovery_hash))) {
        throw new ApiError('bad_recovery', 401);
      }
      this._gate(account);
      const code = newRecoveryCode();
      await db.query('update accounts set password_hash = $2, recovery_hash = $3, failed_logins = 0, locked_until = null where id = $1',
        [account.id, hashPassword(new_password), sha256(cleanCode(code))]);
      const token = await this._newSession(db, account.id);
      return this._signedIn(db, account, token, { recovery_code: code }, server);
    });
  }

  // CHANGE USERNAME (0.36.27): a signed-in player picks a new sign-in name, with their password, once every
  // RENAME_DAYS. Sessions, the stash and the recovery code carry on; the old name is free for others at once.
  async rename({ account_id, password, username }) {
    if (typeof username !== 'string' || !USERNAME_RE.test(username)) throw new ApiError('bad_username');
    if (typeof password !== 'string') throw new ApiError('bad_password', 401);
    try {
      return await this._tx(async (db) => {
        const found = await db.query('select * from accounts where id = $1 and deleted_at is null for update', [account_id]);
        const account = found.rows[0];
        if (!account) throw new ApiError('no_account', 404);
        this._gate(account);
        if (!checkPassword(password, account.password_hash)) throw new ApiError('bad_password', 401);
        if (account.username === username) throw new ApiError('same_username');
        if (account.username_changed_at) {
          const next = new Date(new Date(account.username_changed_at).getTime() + RENAME_DAYS * 86400000);
          if (next > this.now()) throw new ApiError('rename_wait', 429, { next_change: next.toISOString() });
        }
        const taken = await db.query('select 1 from accounts where lower(username) = lower($1) and id <> $2', [username, account.id]);
        if (taken.rowCount) throw new ApiError('username_taken', 409);
        await db.query('update accounts set username = $2, username_changed_at = $3 where id = $1',
          [account.id, username, this.now().toISOString()]);
        return { username, next_change: new Date(this.now().getTime() + RENAME_DAYS * 86400000).toISOString() };
      });
    } catch (err) {
      if (err.code === '23505') throw new ApiError('username_taken', 409); // (two at once: the index decides)
      throw err;
    }
  }

  // Saves the online profile. `revision` must be the one it was based on (a stale write is refused with the stored
  // one). `raid` sets the raid state ({state, id, snapshot}); `result` adds a raid result line.
  async save({ account_id, revision, profile, raid = null, result = null, look = null, tutorial = null, display_name = null, server = null }) {
    checkProfile(profile);
    return this._tx(async (db) => {
      const found = await db.query('select revision from profiles where account_id = $1 for update', [account_id]);
      if (!found.rowCount) throw new ApiError('no_account', 404);
      // (another game server has this player now: this one's copy is old and must not overwrite anything)
      if (server && await this._claim(db, { id: account_id }, server)) throw new ApiError('not_owner', 409);
      const stored = Number(found.rows[0].revision);
      if (stored !== Number(revision)) throw new ApiError('conflict', 409, { revision: stored });
      const sets = ['data = $2', 'revision = revision + 1', 'updated_at = now()'];
      const values = [account_id, profile];
      if (raid) {
        values.push(raid.state === 'in_raid' ? 'in_raid' : 'idle', raid.id || null, raid.snapshot || null);
        sets.push(`raid_state = $${values.length - 2}`, `raid_id = $${values.length - 1}`, `raid_snapshot = $${values.length}`,
          raid.state === 'in_raid' ? 'raid_started_at = now()' : 'raid_started_at = null');
      }
      const saved = await db.query(`update profiles set ${sets.join(', ')} where account_id = $1 returning revision`, values);
      if (result) {
        await db.query('insert into raid_results (account_id, raid_id, result, loot_value) values ($1, $2, $3, $4)',
          [account_id, String(result.raid_id || ''), String(result.result || ''), Math.max(0, Math.trunc(Number(result.loot_value) || 0))]);
      }
      if (look || tutorial || display_name !== null) {
        await db.query(`update accounts set look = coalesce($2, look), tutorial = coalesce($3, tutorial),
          display_name = coalesce($4, display_name), last_seen_at = now() where id = $1`,
          [account_id, look, tutorial, display_name === null ? null : String(display_name).slice(0, 16)]);
      }
      return { revision: Number(saved.rows[0].revision) };
    });
  }

  // The player left this game server (signed out, gone, or moved to another one): anyone may have the account now.
  async release({ account_id, server }) {
    await this.pool.query('update accounts set live_on = null where id = $1 and live_on = $2', [account_id, String(server || '')]);
    return { ok: true };
  }

  // A game server checks in (every second, ServerRing): how full it is. It hears about all the others, and whether it
  // should empty itself.
  async beat({ server, seat, status = {} }) {
    if (typeof server !== 'string' || !server || !Number.isInteger(seat) || seat < 1) throw new ApiError('bad_server');
    const mine = await this.pool.query(`insert into servers (boot, seat, status) values ($1, $2, $3)
      on conflict (boot) do update set seen_at = now(), status = excluded.status returning drain`, [server, seat, status]);
    return { drain: mine.rows[0].drain, servers: (await this.servers()).servers };
  }

  // The game servers running now (the newest run of each seat).
  async servers() {
    const rows = await this.pool.query(`select distinct on (seat) seat, boot, drain, status from servers
      where seen_at > now() - interval '${SERVER_GONE_S} seconds' order by seat, seen_at desc`);
    return { servers: rows.rows };
  }

  // Asks the server on `seat` to empty itself (no new players or raids; the raids it has play out). Its next run
  // starts as normal.
  async drain({ seat, on = true }) {
    const done = await this.pool.query(`update servers set drain = $2 where seat = $1 and seen_at > now() - interval '${SERVER_GONE_S} seconds'`, [seat, on]);
    return { ok: done.rowCount > 0 };
  }

  // DELETE ONLINE ACCOUNT: sessions end now; the stash is gone after the 30-day grace (signing in can cancel it).
  async remove({ account_id }) {
    return this._tx(async (db) => {
      const done = await db.query('update accounts set deleted_at = now() where id = $1 and deleted_at is null returning deleted_at', [account_id]);
      await db.query('update sessions set revoked_at = now() where account_id = $1 and revoked_at is null', [account_id]);
      await db.query('update credentials set revoked_at = now() where account_id = $1 and revoked_at is null', [account_id]);
      const at = done.rowCount ? new Date(done.rows[0].deleted_at) : this.now();
      return { delete_on: new Date(at.getTime() + DELETE_GRACE_DAYS * 86400000).toISOString() };
    });
  }

  // Bans step up: 24 hours, 7 days, then for good (owner, 2026-11-04).
  async ban({ account_id, reason = '' }) {
    return this._tx(async (db) => {
      const found = await db.query('select ban_count from accounts where id = $1 for update', [account_id]);
      if (!found.rowCount) throw new ApiError('no_account', 404);
      const count = found.rows[0].ban_count;
      const hours = count < BAN_STEPS_HOURS.length ? BAN_STEPS_HOURS[count] : null;
      const until = hours === null ? new Date('9999-12-31T00:00:00Z') : new Date(this.now().getTime() + hours * 3600000);
      await db.query('update accounts set banned_until = $2, ban_reason = $3, ban_count = ban_count + 1 where id = $1',
        [account_id, until.toISOString(), String(reason).slice(0, 200)]);
      await db.query('update sessions set revoked_at = now() where account_id = $1 and revoked_at is null', [account_id]);
      return { until: until.toISOString(), permanent: hours === null };
    });
  }

  // The owner's ban tool (server/src/admin.js): lift a ban (the count stays, so the next one is longer).
  async unban({ account_id }) {
    const done = await this.pool.query('update accounts set banned_until = null where id = $1', [account_id]);
    if (!done.rowCount) throw new ApiError('no_account', 404);
    return { ok: true };
  }

  // Who may watch raids with the dev spectator (scripts/net_watch.gd). Only the owner's tool on the server's own machine
  // calls this: never give it a route in index.js.
  async setSpectator({ account_id, on }) {
    await this.pool.query('update accounts set spectator = $2 where id = $1', [account_id, on === true]);
    return { ok: true };
  }

  // An account's id by its username (the owner's tools).
  async find({ username }) {
    const found = await this.pool.query('select id from accounts where lower(username) = lower($1)', [String(username || '')]);
    if (!found.rowCount) throw new ApiError('no_account', 404);
    return { account_id: found.rows[0].id };
  }

  // "Download my PvP data" (plan section 9, privacy): everything kept about the account, read-only. Never the
  // password or recovery hashes, session tokens or ban notes beyond the dates.
  async exportData({ account_id }) {
    const account = await this.pool.query(`select username, username_changed_at, display_name, email, created_at, last_seen_at, deleted_at,
      banned_until, ban_count from accounts where id = $1`, [account_id]);
    if (!account.rowCount) throw new ApiError('no_account', 404);
    const profile = await this.pool.query('select data, revision, raid_state, updated_at from profiles where account_id = $1', [account_id]);
    const raids = await this.pool.query(`select raid_id, result, loot_value, created_at from raid_results
      where account_id = $1 order by created_at desc limit 500`, [account_id]);
    const sessions = await this.pool.query(`select created_at, last_seen_at, expires_at from sessions
      where account_id = $1 and revoked_at is null`, [account_id]);
    const linked = await this.pool.query(`select kind, external_id, created_at from credentials
      where account_id = $1 and revoked_at is null`, [account_id]);
    const wallet = await this.pool.query('select tokens, gems, gems_owed, owned, pass, updated_at from wallets where account_id = $1', [account_id]);
    const ledger = await this.pool.query(`select reason, tokens_delta, gems_delta, tokens_after, gems_after, created_at
      from wallet_ledger where account_id = $1 order by created_at desc limit 1000`, [account_id]);
    const bought = await this.pool.query(`select store, order_id, product, gems, state, purchased_at, refunded_at
      from purchases where account_id = $1 order by created_at desc limit 1000`, [account_id]);
    return {
      format: 'bloxov-pvp-data',
      exported_at: this.now().toISOString(),
      account: account.rows[0],
      profile: profile.rowCount ? profile.rows[0] : null,
      raid_results: raids.rows,
      signed_in_sessions: sessions.rows,
      linked_accounts: linked.rows,
      wallet: wallet.rowCount ? wallet.rows[0] : null,
      wallet_history: ledger.rows,
      purchases: bought.rows,
    };
  }

  // The wallet (0.40.0, docs/context/WALLET.md): tokens, gems, owned cosmetics and the battle pass. The game server
  // works out each change (WalletRules); this keeps it atomic, never below zero, and once per `ref`.
  async wallet({ account_id }) {
    const found = await this.pool.query('select tokens, gems, gems_owed, owned, pass from wallets where account_id = $1', [account_id]);
    return { wallet: await walletOut(this.pool, account_id, found.rows[0]), selling: await this.purchases.selling(account_id) };
  }

  // `tokens`/`gems`: how much to add (negative spends). `own`: cosmetic ids to add. `pass`: the whole new pass state
  // (or null to keep it). Gems added pay off what a refund left owed first. The same `ref` twice answers with the wallet as it is, `repeat: true`, and changes nothing.
  async walletApply({ account_id, ref, reason, tokens = 0, gems = 0, own = [], pass = null, detail = {} }) {
    if (typeof ref !== 'string' || ref.length < 1 || ref.length > 120) throw new ApiError('bad_wallet');
    if (typeof reason !== 'string' || !/^[a-z_]{1,40}$/.test(reason)) throw new ApiError('bad_wallet');
    const dt = Number(tokens);
    const dg = Number(gems);
    if (!Number.isInteger(dt) || !Number.isInteger(dg) || Math.abs(dt) > 1e7 || Math.abs(dg) > 1e7) throw new ApiError('bad_wallet');
    if (!Array.isArray(own) || own.length > 20 || own.some((id) => typeof id !== 'string' || !/^[a-z0-9_:/.-]{1,64}$/.test(id))) {
      throw new ApiError('bad_wallet');
    }
    if (pass !== null && (typeof pass !== 'object' || Array.isArray(pass) || JSON.stringify(pass).length > 20000)) {
      throw new ApiError('bad_wallet');
    }
    if (typeof detail !== 'object' || detail === null || JSON.stringify(detail).length > 2000) throw new ApiError('bad_wallet');
    return this._tx(async (db) => {
      const known = await db.query('select 1 from accounts where id = $1', [account_id]);
      if (!known.rowCount) throw new ApiError('no_account', 404);
      await db.query('insert into wallets (account_id) values ($1) on conflict (account_id) do nothing', [account_id]);
      const row = (await db.query('select tokens, gems, gems_owed, owned, pass from wallets where account_id = $1 for update', [account_id])).rows[0];
      const seen = await db.query('select 1 from wallet_ledger where ref = $1', [ref]);
      if (seen.rowCount) return { wallet: await walletOut(db, account_id, row), repeat: true };
      const newTokens = Number(row.tokens) + dt;
      const paid = Math.min(Number(row.gems_owed), Math.max(dg, 0));
      const newGems = Number(row.gems) + dg - paid;
      if (newTokens < 0 || newGems < 0) throw new ApiError('not_enough', 409, { wallet: await walletOut(db, account_id, row) });
      const owned = Array.isArray(row.owned) ? row.owned.slice() : [];
      for (const id of own) if (!owned.includes(id)) owned.push(id);
      const newPass = pass === null ? row.pass : pass;
      await db.query(`update wallets set tokens = $2, gems = $3, owned = $4, pass = $5, gems_owed = gems_owed - $6,
        updated_at = now() where account_id = $1`,
        [account_id, newTokens, newGems, JSON.stringify(owned), JSON.stringify(newPass), paid]);
      await db.query(`insert into wallet_ledger (account_id, ref, reason, tokens_delta, gems_delta, tokens_after, gems_after, detail)
        values ($1, $2, $3, $4, $5, $6, $7, $8)`, [account_id, ref, reason, dt, dg - paid, newTokens, newGems,
        JSON.stringify({ ...detail, own, ...(paid ? { owed_paid: paid } : {}) })]);
      return { wallet: await walletOut(db, account_id,
        { tokens: newTokens, gems: newGems, gems_owed: Number(row.gems_owed) - paid, owned, pass: newPass }) };
    });
  }

  // Opens an order for a gem pack on Steam (purchases.js): Steam then asks the player whose game sent the `ticket`.
  async purchaseStart({ account_id, store, product, ticket }) {
    if (store !== 'steam' || !this.purchases.stores.steam) throw new ApiError('store_off', 503);
    const steam_id = await this._steamId(ticket);
    try {
      return { order: await this.purchases.start({ account_id, store, steam_id, product }) };
    } catch (err) {
      if (err instanceof PurchaseError) throw new ApiError(err.code, err.status);
      throw err;
    }
  }

  // Gems bought in a store (purchases.js): `store` 'apple', 'google' or 'steam', `proof` what that store gave the game.
  async purchase({ account_id, store, proof }) {
    try {
      const result = await this.purchases.credit({ account_id, store, proof });
      return { ...result, ...(await this.wallet({ account_id })) };
    } catch (err) {
      if (err instanceof PurchaseError) throw new ApiError(err.code, err.status);
      throw err;
    }
  }

  // The daily clean-up: accounts past their 30-day grace go for good; accounts unused for 12 months start the grace.
  async sweep() {
    const gone = await this.pool.query(`delete from accounts where deleted_at < now() - interval '${DELETE_GRACE_DAYS} days'`);
    const idle = await this.pool.query(`update accounts set deleted_at = now()
      where deleted_at is null and last_seen_at < now() - interval '${INACTIVE_MONTHS} months'`);
    await this.pool.query(`delete from sessions where expires_at < now() - interval '1 day' or revoked_at < now() - interval '1 day'`);
    await this.pool.query(`delete from servers where seen_at < now() - interval '1 day'`);
    return { deleted: gone.rowCount, marked: idle.rowCount };
  }
}

module.exports = { StashApi, ApiError, steamFromEnvironment, STEAM_IDENTITY, hashPassword, checkPassword, newRecoveryCode, USERNAME_RE, RENAME_DAYS };
