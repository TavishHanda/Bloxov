# Hosting capacity and cheaper alternatives

**Status:** planning note. **Section 0 is current (measured 2026-12-26 at 0.41.82)**; sections 1 and 2 are the November
measurements (0.30.x) and are kept for history: their "4 raids fit" is no longer true. Nothing migrated.
**Read with:** `docs/DEV_HANDOFF.md` §5 (current hosting), `docs/archive/STASH_UPDATE_PLAN.md` §5 (the API and database, now
built).

This note exists because the Stash update added a database and an API to the same dyno, so the hosting bill and the
server's real capacity both matter. It records what the server actually uses, what the current caps mean, and what
the same money buys elsewhere.

---

## 0. What the server holds now (0.41.82, 2026-12-26)

**Our own server (OVH VPS-2, 4 older 2.4 GHz cores, 4 game servers), measured 2027-01-02 at 0.43.10: 8 raids = 48 players
raiding** (`MAX_RAIDS=2` in the pool's `.env`). Test players over the real internet, standing still; nobody was dropped in any run.

| Raids (players on) | Whole machine | A game server | Frames slower than 50 ms in 5 min, per server |
| --- | --- | --- | --- |
| 8 (54) | 85% | 65-85% of a core | 27 / 122 / 450 / 824 of 18,000 |
| 12 (80) | 99% | full | 2,250-2,430, the game ran 8-18% slow |
| 16 (96) | 100% | full | (not a full 5 minutes) |

The processor is the limit: 5 GB of memory stayed free, and other customers took no processor time. A raid costs about a third of a
core (0.41.83 and 0.43.10 alike, release and debug build within a few %). The door and Caddy take about 0.3 core together. Where
script time goes: moving the AI's bodies, then finding the closest walkable point (`AINav.closest`, ~0.7 ms each: the engine looks
at the whole map) and paths (`AINav.path`, ~1.5 ms, mostly the same search). More players: a plan with more cores (about 2 raids a core).

**Heroku Basic: 4 raids at once = 24 players raiding** (`MAX_RAIDS` 4). `MAX_ONLINE` stays 40. AI PMCs fill raids, so
4 raids can also be 4 lone players.

How: the real server pack with the Stash API and a Postgres, in a container-style memory limit, with real network clients that
walk the navigation mesh, send 20 states a second and shoot at AI. Sandbox: one 2.1 GHz Xeon core for the server.
"Memory" is the peak of game server + Stash API; "CPU" is of one core.

| Raids | 0.41.73 memory | 0.41.79 memory, CPU | 0.41.82 memory | 0.41.82 CPU | Player updates now (50 ms is perfect) |
| --- | --- | --- | --- | --- | --- |
| 0 | 440 MB | 334 MB | 298 MB | | |
| 3 (18 players) | 555 MB Frontlines, 744 MB park | 426-493 MB, 88-96% | 433-446 MB | 56% Frontlines | p95 61-71 ms |
| 4 Frontlines (24 players) | 670 MB | 532 MB, 98-100% | **488-493 MB** | 61-81% | p95 64-104 ms |
| 4 Riptide | | 524 MB, 98-100% | 412 MB | 79-86% | p95 86-112 ms |
| 4 park | | | 467 MB | 39% | p95 53 ms |
| 4 on all three maps | | | 467 MB | 63% | p95 62 ms |

- What made the difference (0.41.82): AI bodies aren't posed on the server (`Scav._unseen`), the sea check looks only at the
  water near by, and the server runs Godot's release build, not the editor (~70 MB less with 4 raids, ~6% less CPU).
- Four raids ran under a hard 512 MB limit with no swap, also for 4 minutes with raids ending and new ones starting (493 MB
  peak). **A 5th doesn't fit** (~45-50 MB a raid). Heroku itself only slows down past 512 MB (swap) and restarts the dyno at 1 GB.
- **Not measured: Heroku's processor.** Basic is a share of a busy machine, with no promise of a whole core. Held to
  two thirds of a core, 3 raids run well (p95 71 ms) and 4 get 14 updates a second instead of 20. The live server's log says how it does: "server frames (last 5 min): slowest ..., N slower than 50 ms".
- What grew since November: the server holds all three maps ready since 0.39.45, and a third map exists.
- **One server process uses one core.** More cores do nothing until several processes share the players out (not built).

Estimates from about 4 raids a core and 45-50 MB a raid (not measured; a faster core holds more):

| Host | Raiding at once |
| --- | --- |
| Heroku Standard-2X (1 GB, $50) | 24-30: the processor is the limit |
| Heroku Performance-M (2.5 GB, 2 cores, $250) | 24-30, about 48 with several processes |
| OVH VPS-2 (8 GB, 4 cores) | **48, measured** (above) |
| OVH VPS-3 (12 GB, 6 cores) | about 72, from the VPS-2's numbers |

---

## 1. What the server actually uses

Each online raid loads its own full copy of the map (`RaidWorld`, `scripts/raid_world.gd`) with navigation, the
spawner and AI. That is the cost driver, not the player count: a player in the hideout is nearly free, a raid is not.

**Before 0.30.9 (the server ran the project folder).** Measured by loading real `RaidWorld` scenes headless and
sampling process memory (`Performance.MEMORY_STATIC` and the OS working set), empty vs. a 120-second raid with six
player proxies and spawned scavs:

| Raid worlds | Empty map (RSS) | Live raid (RSS) |
| --- | --- | --- |
| 0 (extrapolated) | ~308 MB | — |
| 1 | 383 MB | 384 MB |
| 4 | 609 MB | 614 MB |
| 8 | 911 MB | 922 MB |

Scavs and player proxies add only ~1–2 MB per raid. The map copy is almost all of it. The ~308 MB base is the
engine plus the map assets the first raid loads (static memory with no world is only ~61 MB); every raid after the
first costs ~77 MB on top.

**Rule of thumb:** `RSS ≈ 307 MB + 77 MB × active raids`.

**Where one raid's memory goes** (measured 2026-11-06 on Linux, Godot static memory, 1 vs 3 raid worlds; ~67 MB a
raid before 0.30.6):

| Part | Per raid | Notes |
| --- | --- | --- |
| Map collision triangle list (`BoxMap.collision_faces`) | ~10 MB | **Shared since 0.30.6** |
| Other map collision (2,200 box shapes for props, bars, bushes, windows) + level nodes | ~16 MB | |
| AI navigation map (NavigationServer, from the shared baked mesh) | ~17 MB | |
| AI bodies (spawned scavs/raiders with their models) | ~12 MB | |
| Doors, loot | ~7 MB | |

**Done in 0.30.9: the server runs a stripped pack.** Godot's "Dedicated Server" export (preset "Server",
*Strip Visuals*: meshes become `PlaceholderMesh` with their bounds, textures and materials placeholders); the
Dockerfile exports it and runs it on Godot's release build (0.41.82: `bloxov_server --headless -- --server`, the .pck beside it). Measured on Linux
(RSS, six players and two minutes of AI per raid):

| Raids | Project folder (before) | Stripped pack |
| --- | --- | --- |
| 0 (idle server) | 202 MB | 167 MB |
| 1 | 399 MB | 236 MB |
| 3 | 549 MB | 376 MB |
| 4 | — | ~440 MB |
| 6 | 767 MB | 572 MB |

New rule of thumb on the stripped pack: `RSS ≈ 170 MB + 67 MB × active raids`, so 512 MB fits 4 raids. CI runs
`tools/server_pack_check.gd` (four busy raids inside the pack) before every deploy. Server code must not need a real
mesh, texture or material: `get_aabb()` works, `surface_get_arrays()` and friends find no surfaces.

That puts these ceilings on the current (stripped) server:

| RAM | Raids that fit |
| --- | --- |
| 512 MB | **4** (~440 MB) |
| 1 GB | ~12 |
| 2.5 GB | ~35 |
| 4 GB | ~58 |
| 8 GB | ~120 (RAM-wise; CPU becomes the limit first) |

**Caveats:** the stripped-pack numbers were measured on Linux with Godot 4.7.2; the earlier project-folder numbers on
Windows. Treat both as order-of-magnitude. Beyond RAM, the Godot server's main loop is single-threaded, so one process
only uses one core well; big boxes need several processes, not one bigger one.

---

## 2. What the current caps mean

The caps are constants, not measurements:

| What | Constant | Value |
| --- | --- | --- |
| Players online at once | `MAX_ONLINE` (`scripts/net.gd`) | 40 |
| Raid lobbies at once | `MAX_RAIDS` (`scripts/matchmaker.gd`) | 4 since 0.41.82 (3 in 0.41.79-0.41.80, 4 from 0.30.9, 2 in 0.30.5-0.30.8) |
| Players per raid | `MAX_PLAYERS` (`scripts/matchmaker.gd`) | 6 |
| Party size | `MAX_PARTY` (`scripts/matchmaker.gd`) | 2 |

So the ceiling is 3 lobbies × 6 = 18 raiding, 40 online total.

**History (to 0.41.75):** before the stripped pack, a 512 MB Basic dyno held ~2 raids, so 0.30.5 set `MAX_RAIDS = 2`. 0.30.6
shared the map's collision triangles, and 0.30.9 moved the server to a stripped pack (no graphics) and set it back to
4 (~440 MB measured). Four raids now fit with ~70 MB of headroom; CI's `tools/server_pack_check.gd` runs four busy
raids inside the pack before every deploy. Raise `MAX_RAIDS` only after moving to a box with more RAM.

---

## 3. Heroku pricing vs. the alternatives

Prices checked 2026-11-06, USD unless noted. They change; recheck before buying.

### Heroku

| Plan | RAM | Price |
| --- | --- | --- |
| Basic (always on) | 512 MB | $7/mo |
| Standard-2X | 1 GB | $50/mo |
| Performance-M | 2.5 GB | $250/mo |
| Postgres Essential-0 | 1 GB, 20 connections | $5/mo |
| Postgres Essential-1 | 10 GB, 20 connections | $9/mo |

Basic + Essential-0 = **$12/mo** (about 25 months on a $300 balance, or 24 months if the credit is the
$13/month-for-24-months student kind). Standard-2X + Essential-1 = **$59/mo** for 1 GB.

### VPS / containers

| Provider / plan | RAM | vCPU | Price | Notes |
| --- | --- | --- | --- | --- |
| Contabo Cloud VPS 4 | 8 GB | 4 | ~$5.30–6.60 | Best RAM per dollar; 24-month term is cheapest; slower support |
| Hetzner CX23 | 4 GB | 2 | ~$7.10 (€5.99) | Reliable, hourly billing; **CX line is EU-only** |
| Hetzner CX33 | 8 GB | 4 | ~$10.60 (€8.99) | Same caveat |
| Hostinger KVM 2 | 8 GB | 2 | ~$7 on a 2-year term | Renews higher (~$15) |
| RackNerd 8 GB | 8 GB | 7 | ~$10 on a 1-year term | US |
| DigitalOcean / Linode / Vultr 4 GB | 4 GB | 2 | ~$24 | Simplest docs; many regions |
| Oracle Cloud Always Free | 24 GB (ARM) | 4 | $0 | Can be reclaimed; ARM build needed; capacity is hit or miss |

The point: **$50 on Heroku buys 1 GB; ~$6 on Contabo buys 8 GB.** Heroku's Standard tier is poor value for a
single always-on container.

---

## 4. Recommendation

1. **Stay on Heroku for now.** It works, costs $12, and the credit covers it. Do not migrate just to save $6.
2. **The Stash update has landed** (0.31.0–0.31.15: `server/`, Postgres, the online stash). The API and database now
   exist, so moving them to a VPS is a deployment change, not a build. Do it when cost or the 512 MB ceiling starts
   to bite, not before.
3. **Pick by region and term, not specs.** Any of the options above holds 40 players easily. Put the server near
   the players. Contabo is cheapest; Hetzner is the best balance; DigitalOcean/Vultr have the widest region list.
4. **Run everything on one box:** Caddy (auto-TLS, `wss://`), the Godot server container (the existing
   `Dockerfile` already works on Fly.io), the Stash API, and Postgres. That removes the $5 database and the network
   hop to it. Add a nightly `pg_dump` to cheap object storage.
5. **Do not scale by buying a bigger Heroku dyno.** Above one process the answer is several server processes on one
   VPS (each owning a few raids) plus a small router, not a $250 dyno.

### Migration sketch (when the time comes)

```
Caddy (443, auto-TLS)
  ├── Godot server container   (--server, wss)
  ├── Stash API container      (127.0.0.1 only)
  └── Postgres container       (volume + nightly pg_dump)
```

- CI: build the image, push to GHCR, deploy over SSH (or Watchtower), keep the version match between web and server.
- Backups: `pg_dump` on a cron to object storage; test a restore once.
- Kill switch: stop the compose stack, same as turning the dyno off.

---

## 5. How to re-measure

The project-folder numbers above came from a temporary headless probe; the stripped-pack numbers come from
`tools/server_pack_check.gd`, which CI runs before every deploy. To reproduce the probe, run a script like this with
`godot --headless --script <probe> -- <raids> [empty|live]`, where `live` also adds six proxies per world and ticks
the spawner for 120 s:

```gdscript
extends SceneTree

var _n := 4
var _worlds: Array = []
var _base := 0
var _frame := 0
var _mode := "empty"

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_n = int(args[0])
	if args.size() > 1:
		_mode = args[1]
	_base = Performance.get_monitor(Performance.MEMORY_STATIC)
	for i in _n:
		var w := RaidWorld.new()
		root.add_child(w)
		_worlds.append(w)

func _setup_live() -> void:
	for w: RaidWorld in _worlds:
		if w.raid == null:
			continue
		for p in 6:
			w.update_proxy(p + 1, [Vector3(randf() * 20.0, 0.0, randf() * 20.0), 0.0, 0.0, 0.0, 0])
		var spawner: Node = w.raid.get_node_or_null("EnemySpawner")
		if spawner != null:
			for t in 120:
				spawner.tick(1.0)

func _process(_delta: float) -> bool:
	_frame += 1
	if _frame == 2 and _mode == "live":
		_setup_live()
	if _frame < 30:
		return false
	var after := Performance.get_monitor(Performance.MEMORY_STATIC)
	print("worlds=%d mode=%s static_delta_mb=%.1f static_total_mb=%.1f" % [
		_n, _mode, (after - _base) / 1048576.0, after / 1048576.0])
	return true
```

Sample the process working set from the OS while it runs (that is the number a dyno limit enforces), and compare
1 / 4 / 8 worlds. The slope is the per-raid cost.

---

## 6. Sources

- Capacity numbers: measured 2026-11-06 (project folder) and re-measured 2026-11-11 (stripped pack); see §1 and §5.
- Heroku pricing page (dynos, Postgres Essential): checked 2026-11-06.
- Hetzner cloud pricing (CX23/CX33, after the 2026 increases): checked 2026-11-06.
- Contabo pricing (Cloud VPS 4): checked 2026-11-06.
- Hostinger, RackNerd, DigitalOcean, Linode, Vultr, Oracle Always Free: checked 2026-11-06.
