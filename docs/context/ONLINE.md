# Online: the server, multiplayer code, hosting, the website and CI

Moved out of `CLAUDE.md` on 2026-11-13. Read before touching `scripts/net*.gd`, `raid_world.gd`, `matchmaker.gd`,
`server/`, the Dockerfile, the export presets or `.github/workflows/`. Capacity and costs: `docs/HOSTING_CAPACITY.md`.
Accounts and the PvP stash: `docs/archive/STASH_UPDATE_PLAN.md`.

- Multiplayer (0.7.x, `docs/MULTIPLAYER_PLAN.md`): `scripts/net.gd` is the `Net` autoload; scripts use it as
  `Network.main` (autoload names don't compile in the `-s` test). Offline by default. Server:
  `godot --headless -- --server [--port=9080]`. The `net` test section runs a server + two clients in one process.
  **Live on our own server since 2027-01-02** (0.43.16): `wss://play.bloxov.com`, OVHcloud in Canada, 4 game servers, 8 raids ("Several game
  servers" below, `docs/OVH_MOVE.md`). CI job `server_image` publishes the image; the server fetches it within ~1 minute and lets raids
  play out. Heroku (app `bloxov-server`) is switched off and kept as the way back: **never turn it on, and leave the repository variable
  `OVH_ON` on `live`**, or players are split over two databases.
  CI makes a new server version right away only for a `config/net_version` raise, server infra (`server/`,
  `Dockerfile`, `heroku.yml`, `export_presets.cfg`) or a manual "Run workflow" on the Web build (job `plan`,
  `tools/server_deploy_check.sh`); other game changes wait for the nightly run (`server_nightly.yml`: once a night, about 08:07 UTC; on Heroku
  `tools/nightly_guard.sh` skips a scheduled run outside 08:00-12:59 UTC or one that finds the dyno restarted in the last 6 h), which
  also restarts an up-to-date dyno. A manual run of "Server nightly" or "Web build" always acts. Docs-only pushes run nothing.
  `net.gd` is an autoload: it must not reference player/gun scripts (directly or via class names), or a fresh
  import (CI) fails on their sound preloads. Check with a fresh clone: `git clone . /tmp/x && cd /tmp/x && godot --headless --import`.
  Server raids are SubViewports (`RaidWorld`) in one process: node groups are global, so AI/spawner/nav code looks
  up groups with `RaidScope.nodes(self, group)` (only its own raid), never `get_tree().get_nodes_in_group`.
  The server runs a stripped pack (0.30.9, export preset "Server", strip visuals): no real meshes/textures/materials
  on the server, only placeholders with bounds; CI's `tools/server_pack_check.gd` runs raids inside it.
  Local Docker works here after starting `dockerd` (container apt has no network; copy the local Godot binary in to test).
- Live game: https://tavishhanda.github.io/Bloxov/ (capital B; the lowercase URL 404s).
  Moving to bloxov.com (owner is buying it): `docs/DOMAIN_MOVE.md`. Saves follow players via `web/move_in.js`
  (on bloxov.com) and the move page `web/move/index.html` (hosted on the old site from its own repo, `bloxov-move`).
- CI (`.github/workflows/web.yml`; what runs when is in its header): job `plan` (`tools/ci_plan.sh`) picks the quick check, the full
  check or none. It recognizes code that already passed by its git tree, so a release PR's check counts for the merge. `main`
  builds the site (`tools/build_site.sh`), deploys to GitHub Pages, and ships only what passed the full check.
  The web export is split into content-named packs the browser keeps across updates (0.29.6, `tools/split_pck.py` via
  `cache_bust.py`; `scripts/web_packs.gd` mounts them and must stay the FIRST autoload, referencing no game scripts).
  Since 0.36.30 the map model packs (`split_pck.LATE`) download in the background after the game starts; START RAID
  waits for them (`LoadingScreen.wait_for_map`). The title and hideout must not use map models (smoke `web_packs`).
  Order: `LATE` is the download order (small ones first; the practice yard waits only for `Hideout.TRAINING_PACKS`). Ask
  `WebPacks.has("pictures")` before loading something from one group. A late file must be loaded when it's used, never
  with `preload`. Packs kept from an earlier visit are also read only once you're in the hideout.
  Since 0.41.25 the web page has no PLAY, and its loading picture (`web/seo/intro.html`) stays until
  `LoadingScreen.page_done()`. Since 0.45 the web starts on `scenes/web_boot.tscn` (`run/main_scene.web`), not the title.
  **The start must not freeze the page** (a Surface takes about 4 times as long as a fast PC; over ~5 s the browser says
  the page is unresponsive): `scripts/web_boot.gd` loads the hideout's scripts a piece a frame, `HideoutWorld._ready` makes
  its parts a frame apart (`_breathe`), raid shaders start after you're in (`ShaderWarm.start_raid`). Scripts that
  name each other in a circle can only load all at once: don't name `HideoutWorld`, `Tutorial` or `Hideout` in a
  script the hideout itself uses for a small helper (key words live in `Keybinds.words` for that reason). To see the pieces: print
  around `load()` in web_boot, export, and open it in a browser with the CPU slowed 4x.
  PRIVACY / CREDITS are in the hideout's OPTIONS too.
  Since 0.36.34 the web export uses a slim engine CI builds from `tools/web_engine/` (cached; falls back to the normal
  one if the build fails). Turning on something it leaves out (2D physics, .ogg/.mp3, video, VR...): edit those files
  (smoke `web_engine` names what's missing).
  CI also applies `tools/web_engine/pack_lookups.patch` (a missing res:// file no longer costs a JavaScript exception) and, since
  0.40.41, `tools/web_engine/async_shaders.patch` (shaders link in the background on the web; see its
  header). A Godot upgrade may need that patch redone: if it doesn't apply, the engine build fails and CI uses the stock one.
  Extend the smoke test when adding gameplay.

## Several game servers (0.41.83)
One game server uses one core and holds 2 to 4 raids (2 on our own server), so a bigger machine runs several whole servers ("seats"). Heroku runs one with
no seat and none of this. On our own host (`deploy/`, how-to: `docs/OVH_MOVE.md`):
`Caddy (TLS) -> door (server/src/door.js) -> game1..8 -> Stash API -> Postgres`, all containers of one image.
- **A pool** is one set of those, with its own database, address and version. PC and phones are two pools (`setup.sh` twice).
- `scripts/server_ring.gd` (made when `BLOXOV_SEAT` is set) tells the Stash API every second how full it is and hears about
  the others. It sends a party on by letting go of the account, then `_move` (seat + signed ticket) to the client, which
  reconnects to `<address>/s/<seat>`, resumes with its token and hands the ticket in (`_arrive`).
- **An account is on one server at a time:** `accounts.live_on` = that server's run (`boot`); saves from any other are refused
  (`not_owner`) and a sign-in elsewhere answers `elsewhere`. A run that stopped checking in, or was restarted, owns nothing.
- **Net versions side by side:** clients connect with `?net=<n>`, and the door and the ring only pair equal ones.
- **Updates:** CI tags the image `live`; `deploy/update.sh` drains and restarts one seat at a time, the emptiest first
  (`server/test/update.test.js`). Changes in `deploy/` only reach the server when `setup.sh` is run there again.
- Settings per server: `BLOXOV_MAX_RAIDS`, `BLOXOV_MAX_ONLINE`. New per-process state (a cache, a counter) is per seat: ask
  whether it must be shared.
- Who hosts the game: the repository variable `OVH_ON` (web.yml, job `server_image`).
- Smoke section `server_ring`; `server/test/door.test.js`. Host names under 4 letters don't work in Godot (hence `stash-api`).

## Cloudflare (0.41.51)
bloxov.com is GitHub Pages behind Cloudflare (Free plan). By itself Cloudflare keeps .js and pictures but not .wasm or
.pck, and GitHub's max-age=600 lets it keep anything for only 10 minutes. Cache Rules in the owner's dashboard fix that:
- **Game files:** paths starting `/pack-`, `/engine-`, `/index-` or `/move_in-`: kept for a year. Safe only because
  those names change whenever the content does (`tools/cache_bust.py`): **never put a file under one of these names whose
  content can change.** Pack names come from their sources, so a Godot upgrade must change them (put the version in the
  digest in `split_pck.split`), or players keep packs from the old Godot.
- **Pictures:** `/brand/` and the icons: kept for a day.
- **Never kept:** the page itself, `version.txt` and `server.json`, so an update or a server move is seen at once.
- Something wrong stuck there: dashboard > Caching > Configuration > Purge Everything.

The hit rate Cloudflare shows counts requests, bots and "not found" too, so look at the share of data served from cache.

## The text pages (0.41.77)
Guide, maps, guns, bosses, updates and FAQ for Google and new players: written in `web/pages/*.html` (first line = title,
description, picture and `updated` date), built by `tools/site_pages.py` during `web_seo.py`. Gun stats, prices, boss health
and the map drawings are read from the game's files; the sentences aren't. So when a map, extract, boss, gun or rule changes,
fix the sentences, move that page's `updated` date, and add a big update to `updates.html`. A broken link or a gun missing
from the page fails the build. Look: `python3 tools/site_pages.py --relative <folder>`, then open it.

Google can't play: on the home page it gets the card in `web/seo/cant_run.js`. Its live test has WebGL (seen 2026-12-26) and
stops at the game files robots.txt keeps from it; its docs say the normal crawler has none. Players whose download fails see
the same card, so keep it friendly, free of the word "error", and keep the intro text above it. Without WebGL none of the game
is downloaded (0.41.89, `cache_bust.py`).
`robots.txt` keeps crawlers off the packs, the wasm and `version.txt` (0.41.92): Google keeps old copies of files for weeks, and
an old `version.txt` made the page reload itself while Google was reading it. IndexNow (0.41.84): `web_seo.py` compares the new sitemap
with the live one and the deploy job tells Bing which pages changed, so a page's `updated` date is what triggers it.

## The Steam version (0.39.43)
`scripts/steam_build.gd` (APP_ID there; 480 = Valve's test app until Bloxov's exists). GodotSteam is downloaded by
`tools/get_godotsteam.sh` (desktop CI only; never committed, excluded from the Web and Server presets). Steam sign-in:
the game sends a Web API ticket (identity `bloxov`) through the `_account` RPC (`steam_sign_in`, `steam_sign_up`,
`steam_link`, `steam_unlink`); the Stash API checks it with Steam (`server/src/api.js`, env `STEAM_WEB_API_KEY` +
`STEAM_APP_ID` on Heroku; unset = `steam_off`) and keeps the Steam ID in `credentials` (kind `steam`). Steam Cloud
holds the PvE save (`Profile._write` / `load_profile`). Selling gems on Steam: `WALLET.md`, "Steam purchases".
The main screen (0.41.58; the web skips it) asks PvE or PvP: `scripts/mode_card.gd` in `title_screen.gd`, the last mode in
`GameSettings.play_mode` (`Hideout.switch_mode` keeps it too). PLAY PvP sets `TitleScreen.account_wish`: a remembered
session resumes, else Steam sign-in when Steam runs, else the sign-in panel. Pictures: `tools/title_view.gd`.

## Coming back to a raid (0.40.63)
The server keeps a dropped PvP player's place for `Network.RECONNECT_TIME` (3 min). `_away` = the connection is gone,
`_absent` = their character stands there without them (away, or back but still loading): hits on it are counted on the
server, 0 health or time up = `lose_raid` (body, result, gone). Their game reports health and loadout as it plays
(`_carrying` -> `_live`), cut to what the server counted (`OnlineProfile.trim`). A game still running reconnects by
itself (`resume` with `rejoin`); one that was closed signs in, gets `raid_waiting`, and answers `rejoin` + `fresh`
(`_raid_return`, then an ordinary `_raid_start`) or `take_over` (gives up). Solo: `scripts/solo_raid.gd`. The question:
`scripts/rejoin_panel.gd` (hideout `_offer_rejoin`, `_ask_pvp_rejoin`).

## Server address (0.40.16)
One place: `scripts/server_address.gd`. Clients connect to `ServerAddress.current()` = the address last read from the
site's `server.json` (cached in `user://server_address.json`), else `ServerAddress.BUILT_IN` (`Network.DEFAULT_ADDRESS`).
The web page carries the address itself (`window.BLOXOV_SERVER`, written by `cache_bust.py`, 0.41.51). Otherwise, at
startup (not on the server, headless or from the editor) the client fetches it in the background (4 s timeout, no waiting on the
title): web falls back to the page's own folder (same origin), desktop/Steam asks `https://bloxov.com/server.json` then the
github.io copy. The file is `web/server.json` (`{"address": "wss://host"}`), copied into the site by web.yml. Only plain
`wss://host[:port]` values are accepted. **To move the server:** deploy the new server, edit `web/server.json`, push;
shipped builds follow within one launch. Keep the old server up a few days for players on cached values.

## Anti-cheat kicks and bans (0.40.16)
`NetGuard.LAG_KINDS` (flood, speed, teleport, wall, god, extract) are strikes a bad connection can cause: a kick for
those alone says "Connection problem..." and is NOT counted toward auto-bans (`Network.kick(..., false)`). Any other
strike kind (item, bad_data) marks a clear cheat: "removed for cheating" message, counts (2 a day = ban). Ban messages
carry `NetGuard.APPEAL_TEXT` (contact@bloxov.com, the same address as the privacy page).
Admin tool: `node server/src/admin.js ban|unban|export|delete|spectator <username>`; `delete` = in-app deletion (grace period).

## The dev spectator (after 0.44.0)
The owner films the playtesters' raids with it. `NetWatch` (server, `scripts/net_watch.gd`) and `RaidCamera` (the screen).
- **Who may:** `accounts.spectator` in the database, set only with `admin.js spectator <username> [off]` on the server's own
  machine. No route, no setting and no message can set it, and the server reads it again for every request. It sees through
  walls in PvP, so never give it to a player, and never write in the repo which account has it.
- **Not in the raid:** a watcher's `players[peer]["raid"]` stays 0, so every raid message from them is refused, and they have
  no proxy the AI or a shot could find. They only hear: anything the server tells a whole raid goes to `_raid_ears(id)`
  (players + watchers), never to a list of players of your own making, or the spectator misses it.
- Their client sets `Network.spectating`; the raid scene then makes a RaidCamera instead of the HUD and the player's own things.

## Save versions (0.40.16)
`Profile.VERSION` / `OnlineProfile.VERSION` change only with a migration step added (rule in profile.gd's header);
a save is only backed up + reset if newer than the build or a migration fails.

## What you see is what's hit (0.41.31)
Every state is stamped with the server's time. `NetClock` (client) works out which moment to draw: 0.1 s back on a steady
connection, up to 0.25 s when updates come unevenly. Other players, the AI's puppets, shots and knife swings all use
`Network.client_view_time()`, and the server rewinds to it (`RaidWorld.trace_shot`, at most `MAX_REWIND`). A shot must start
on your side of a wall (`can_shoot_from`). The client measures its ping every 2 s (shown top left, with "weak connection"
when it matters); the server logs each player's average and worst per raid, to decide `MAX_REWIND` with real numbers.

## Ping, and players who fall behind (Browser lag 2, 0.43.1)
Measured 2026-12-30 with the server on Heroku (US East): Tavish's 90-100 ms from Calgary is about 75 ms of distance (Calgary to
Washington; Montreal 62, Seattle 18), up to a frame of theirs (17 ms at 60 FPS) and the server's turn (13 -> 10 ms with 4 raids). So only a server nearer
to a player makes a steady ping much lower. What the code must keep doing:
- **Never send updates blindly.** WebSocket is TCP: `unreliable` RPCs are reliable there, and what a connection can't take queues up on the way
  (a ping of 10,000 and climbing at 20 kB/s). Clients say with each state which update they have (`_state(..., seen)`); one more than
  `BEHIND` behind, or still loading, gets a few a second (`_update_due`).
- **Our own freeze isn't ping:** an answer that waited for a frame over `FROZEN` is asked again (`_pong`), and updates read after one don't
  count as late (`_states`).
- The AI goes out packed (`pack_enemies`, 28 bytes each), so an update nearly always fits in one packet: with 1% of packets lost, 95% of pings
  stay under 100 ms instead of 167. The server also reads its sockets in `_physics_process`. F3 in a raid shows how long the server's own work takes.

## Lag that isn't the connection, and damage numbers (0.43.7)
Measured in a real browser build with a proxy that delays, stalls or thins the connection: a bad connection costs no FPS by itself. What did:
- **A pile of late events.** After a stall a whole fight's shots come in one frame (60 = ~65 ms in a browser): `NetRaid._shows_shot` shows
  `SHOTS_A_FRAME`. New effects driven by a server message need the same care.
- **The label had it backwards.** Everything is read once a frame, so a low FPS looked like a weak connection: `connection_weak` takes a frame's
  time off, and `NetClock.got(..., waited)` ignores updates that waited for our own loading or freeze.
Every hit shows its number: bursts that arrive after a stall count (`_spend_shot`, `_stalls`), shots are aimed at the newest update on
screen (`client_aim_time`), and a hit on a player whose game doesn't report within `NUMBER_WAIT` shows the server's own number (`_late_numbers`).

## Ping spikes that came from the server (net 90)
Measured live 2027-01-02: clean connections (Tavish's 62 ms, 92 at worst, nothing lost), but each raid that started stopped its
whole server for 1.2 s (0.5 s in the sandbox), mostly building the navigation map again. Keep raid starts cheap:
- `NavBaker.kept`: one navigation map per map, built by `Network.warm_walking` when the server starts, used by all its raids. Ask for
  paths through `AINav` only, never `get_world_3d().navigation_map`. Nothing may change it during a raid.
- `BoxMap` builds no drawing on the server and shares its footstep lookups (`_indexed`).
- Godot never reports a `delta` over ~0.15 s: time the server's frames by the clock (the "server frames" log line does now).
- A ping holds up to two of the player's own frames (78 ms of connection shows 190 at 15 FPS). The server's log line "ping in a raid"
  ends with the length of their frames: compare them before blaming the connection.
- Measuring: pings faster than `NetGuard.RATES` allows (2 a second) are dropped unanswered and look like 2 s spikes.

## The net version (0.35.14)
`config/net_version` in `project.godot` is a whole number, separate from `config/version`. A client sends it in `_hello`
(as text); the server lets in the same number, tells a lower one (or an old game's "0.35.1") "update" and a higher one
"server_updating" (reserved `_rejected` reasons; the client words them for web or desktop, `Network.reason_text`).
Different game versions with the same net version play together, so ordinary updates don't lock anyone out.
- **Raise it** (and deploy the server and web together) when an @rpc is added, removed, renamed or changes arguments;
  message shapes change; item ids/sizes/prices, trader stock, recipes, quests or loadout rules change; the map list or a
  map's geometry, spawns, loot or extracts change; or a number the server judges changes (gun damage, health, speed).
- **When to merge one:** when few people are playing (`https://play.bloxov.com/health` shows `online` and `raids`), and
  several together where you can. The website has the new game a few minutes before a server does (3-5 minutes seen with
  net 87, longer while every server has a raid on), and until then players with it can't come online.
- **Don't** for menus, art, sound, hideout looks, controls, text, performance or PvE-only changes.
- The `netlock` smoke section fails when the @rpc list or a rule file in `tools/net_lock_core.gd` (`RULE_FILES`) differs
  from `tests/net_lock.txt` (comment and blank lines don't count). Decide, raise the net version if needed, then
  re-record: `godot --headless -s tools/net_lock.gd`. Map scenes aren't in the lock yet: raise it by hand for them.
