# Moving the online game to our own server

For the Steam launch (owner, 2026-12-26). Works on any host that rents out a Linux server; nothing here is OVH's own.
How the parts fit together: `docs/context/ONLINE.md`, "Several game servers". No keys, passwords or IP addresses in this repo.

**Rules:** the owner orders and pays; the live accounts move only after the owner's yes to the plan; Heroku stays ready to take over.

## Where it stands
**Live since 2027-01-02 01:55 UTC (0.43.16).** OVH VPS-2 in Beauharnois (4 cores, 8 GB, Ubuntu 26.04), paid for 6 months from 2026-12-31. Pool
`pc`: 4 game servers, `play.bloxov.com`, 8 raids, 48 players raiding (`MAX_RAIDS=2`, `docs/HOSTING_CAPACITY.md`), encrypted backups every
6 hours to Backblaze B2. All 112 accounts moved. Heroku's game server is off; its app and database stay until at least 2027-02-02 as
the way back (section 4). Only the owner's PC has the SSH key.
The server keeps its own copy of these scripts: run `setup.sh` again (step 2.4) after changing `deploy/`.

## 1. Order (owner)
4 cores, 8 GB, **Ubuntu 24.04**, North America, month to month, no extras.
- First choice: OVH Canada VPS-2, Beauharnois. Sold out since at least 2026-12-26.
- Backup: netcup Root Server RS 1000 G12.5, Manassas (Virginia), dedicated cores, about CA$45 a month.
- A sudden need for more: OVH Public Cloud c3-8 (4 guaranteed cores, billed by the hour, about CA$107 a month).
- **Stop waiting for OVH on 2027-01-09**, or two weeks before the Steam release date if that is later.

## 2. Set it up (about a week before the switch)
1. An SSH key on the server (the order form or the host's panel asks for one).
2. Cloudflare DNS: an `A` record `play` with the server's address, **DNS only (grey cloud)**. An `AAAA` too if it has IPv6.
3. GitHub: repository variable `OVH_ON` = `test`, then run "Web build" on main. It publishes `ghcr.io/tavishhanda/bloxov-server`.
   Make that package public once (GitHub > Packages > bloxov-server > Package settings).
4. Copy the scripts from a copy of the repo on the owner's computer (the repo may be private): `scp -r deploy root@<server>:/tmp/deploy`.
   Then on the server, as root: `bash /tmp/deploy/setup.sh pc play.bloxov.com 4`
   (4 = game servers, one per core; 3 if the measurement in step 6 says so). `https://play.bloxov.com/health` then answers.
5. Backups: on the owner's computer `age-keygen -o bloxov-backup-key.txt` (**keep that file safe: without it the copies can't be
   opened**). Its public key goes in `/opt/bloxov/pools/pc/.env` as `BACKUP_KEY`. Storage off the machine: `rclone config` as root,
   a remote named `offsite` (Backblaze B2 or Cloudflare R2, both have a free amount). Run `deploy/backup.sh pc` once and look.
6. Rehearse: `/opt/bloxov/deploy/move_from_heroku.sh rehearse pc` copies the accounts; Heroku stays live. Play on it from the
   editor with the address `wss://play.bloxov.com`, and measure with full raids (`docs/HOSTING_CAPACITY.md`). Set `MAX_RAIDS` in `.env`.
7. An uptime checker on `/health` (it answers 503 when no game server is up).

## 3. The switch-over (owner's yes first; early morning, about 15 minutes offline)
1. Check that nobody is in a raid. Turning Heroku off ends raids.
   **Set `OVH_ON` to `live` first:** with `test`, the next push to main turns Heroku's server on again beside ours.
2. `/opt/bloxov/deploy/move_from_heroku.sh go pc`: turns Heroku's server off, copies the accounts and checks the counts.
3. Sign in on `play.bloxov.com` from the editor and look at a stash.
4. `web/server.json` to `{"address": "wss://play.bloxov.com"}`, push. Web and Steam players follow on their
   next start. (`ServerAddress.BUILT_IN` can follow in a later version.)
5. Leave the Heroku app and its database alone for at least a month.

## 4. The way back
`/opt/bloxov/deploy/move_from_heroku.sh back pc` stops our servers, copies the accounts as they are now into Heroku's database and
turns Heroku on. Then `OVH_ON` to `test`, the old address back in `web/server.json`, push. If our server is dead altogether:
decrypt the newest backup (`age -d -i bloxov-backup-key.txt -o b.dump <file>.age`), and load it on a new server with
`deploy/restore.sh pc b.dump`; at most 6 hours are lost.

(Our own servers run Godot's debug template: a script mistake is logged with where it happened, `docker compose logs`, instead of
ending the server. Heroku has no memory to spare for it. `GODOT_TEMPLATE` in the Dockerfile.)

## 5. A surge
- Full: players wait in line and see their place. Nobody is dropped.
- `docker stats` on the server. A core to spare and memory left: `setup.sh pc play.bloxov.com <more>`; it doesn't end raids.
- No room: the bigger plan in the host's panel (about 10 minutes offline; drain first), then `setup.sh` with more servers.
- No bigger plan to be had: a server elsewhere, steps 2.4 to 2.6 there, `backup.sh` here, `restore.sh` there, move the DNS record.

## 6. Later
- **Phones:** `setup.sh mobile <address> <servers>`: its own accounts, queue and version on the same machine.
- **Xsolla** needs a public address for its payment messages: a path in the pool's Caddy file to the Stash API.
- **A bad update:** `docker tag` an older `ghcr.io/tavishhanda/bloxov-server:<commit>` as `:live` and push it.

## Tested (2026-12-26, containers on a 4-core machine with 3 game servers)
- 90 players in 20 s: all signed in (half within 0.3 s, the slowest 2.6 s), 53 in raids, 37 in line, none dropped.
- All servers restarted in turn with 60 players on and raids cut short on purpose: everyone got back in by themselves.
- A backup made, checked and restored; accounts moved from a Postgres 16 like Heroku's to 18 and back, counts equal.
- Not tested: `setup.sh`'s system part (packages, firewall, SSH) on a real server, real Heroku, real internet lag.
