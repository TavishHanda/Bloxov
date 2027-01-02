'use strict';
// The owner's account tool, run on the server's own machine (it needs DATABASE_URL):
//
//   heroku run -a bloxov-server node /game/server/src/admin.js ban <username> [reason...]
//   heroku run -a bloxov-server node /game/server/src/admin.js unban <username>
//   heroku run -a bloxov-server node /game/server/src/admin.js export <username>
//   heroku run -a bloxov-server node /game/server/src/admin.js delete <username>
//   heroku run -a bloxov-server node /game/server/src/admin.js spectator <username> [off]
//
// ban: 24 hours the first time, then 7 days, then for good (owner, 2026-11-04). It ends their remembered sessions
// and stops them signing in; someone online right now plays on until they next sign in. unban lifts it (the count
// stays). export prints what "download my PvP data" gives, for a privacy request sent by email.
// delete: the same as deleting in the game (marked now, gone for good after the grace days, sessions ended), for
// someone who can't sign in and emailed the privacy contact.
// spectator: lets the account watch any raid with the dev camera, or no longer. Counts from their next sign-in. It sees
// through walls in PvP raids, so it's for the owner's own account only.

const { StashApi } = require('./api');
const { makePool } = require('./index');

// On the host with several game servers (deploy/):
//   admin.js servers          one line per game server: seat, players, raids
//   admin.js drain <seat>     no new players or raids there; its raids play out (deploy/update.sh)
async function servers(command, seat) {
  const pool = makePool(process.env.DATABASE_URL);
  const api = new StashApi(pool);
  if (command === 'drain') await api.drain({ seat: Number(seat) });
  for (const s of (await api.servers()).servers) {
    console.log(`${s.seat} boot=${s.boot} online=${s.status.online || 0} raids=${s.status.raids || 0}/${s.status.max_raids || 0} version=${s.status.version || '?'}${s.drain ? ' draining' : ''}`);
  }
  await pool.end();
}

async function main() {
  const [command, username, ...rest] = process.argv.slice(2);
  if (command === 'servers' || (command === 'drain' && username)) return servers(command, username);
  if (!['ban', 'unban', 'export', 'delete', 'spectator'].includes(command) || !username) {
    console.log('usage: node admin.js ban|unban|export|delete|spectator <username> [reason | off]');
    process.exit(2);
  }
  if (!process.env.DATABASE_URL) {
    console.error('DATABASE_URL is not set (run it with heroku run on the server app)');
    process.exit(1);
  }
  const pool = makePool(process.env.DATABASE_URL);
  const api = new StashApi(pool);
  try {
    const { account_id } = await api.find({ username });
    if (command === 'ban') {
      const reason = rest.join(' ') || 'cheating';
      const out = await api.ban({ account_id, reason });
      console.log(`${username} banned ${out.permanent ? 'for good' : `until ${out.until}`} (${reason})`);
    } else if (command === 'unban') {
      await api.unban({ account_id });
      console.log(`${username} unbanned`);
    } else if (command === 'delete') {
      const out = await api.remove({ account_id });
      console.log(`${username} marked for deletion; gone for good on ${out.delete_on}`);
    } else if (command === 'spectator') {
      const on = rest[0] !== 'off';
      await api.setSpectator({ account_id, on });
      console.log(`${username} ${on ? 'can watch raids' : 'can no longer watch raids'} (from their next sign-in)`);
    } else {
      console.log(JSON.stringify(await api.exportData({ account_id }), null, 2));
    }
  } catch (err) {
    console.error(err.code === 'no_account' ? `no account called ${username}` : `failed: ${err.message}`);
    process.exitCode = 1;
  } finally {
    await pool.end();
  }
}

main();
