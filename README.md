# Bloxov: No Man's Land

**A free, blocky first-person extraction shooter that runs in your browser. Loot weird stuff, get attached to it, try to make it out alive.**

### ▶ [Play it at bloxov.com](https://bloxov.com)

[![Build and deploy](https://github.com/TavishHanda/Bloxov/actions/workflows/web.yml/badge.svg)](https://github.com/TavishHanda/Bloxov/actions/workflows/web.yml)
![Godot](https://img.shields.io/badge/Godot-4.7-478cbf?logo=godotengine&logoColor=white)

Gear up in your hideout, drop into a raid with your own loadout, grab whatever you can and decide when to run for an
exit. Make it out and you keep everything. Die and you lose it all, except what fits in your secure pocket. No
download: it starts in the browser, and it plays best with a mouse and keyboard.

[Beginner guide](https://bloxov.com/guide/) · [Maps](https://bloxov.com/maps/) · [Guns](https://bloxov.com/guns/) ·
[Bosses](https://bloxov.com/bosses/) · [FAQ](https://bloxov.com/faq/) · [Updates](https://bloxov.com/updates/) ·
[Discord](https://discord.gg/Fws9PYfqBT)

Bloxov is still being worked on and updated often. Every change is listed in [`CHANGELOG.md`](CHANGELOG.md).

---

## Contents
- [The world](#the-world)
- [Features](#features)
- [Controls](#controls)
- [Development](#development)
- [Project layout](#project-layout)

---

## The world

Two superpowers, **Novarra** and **Exion**, are locked in a global war. Years ago a Novarran strike on the Exion
Brotherhood's secret super-soldier program went wrong and laid huge regions to waste. Now most of the world is
abandoned, and the regions still worth something are picked over by contractors.

You are one of them: a **REVENANT** contractor, hired by whoever pays to pull resources out of the dead zones. Your
first stop is **Bloxov**, a border region far from ground zero. The full lore lives in [`docs/LORE.md`](docs/LORE.md).

---

## Features

- **Three raid maps:**

  | Map | What it is | Raid | Boss |
  |---|---|---|---|
  | Frontlines (easiest) | A war-torn border town and the hills round it | 10 min | Bon |
  | The Park | An amusement park watched by snipers | 12 min | Volt |
  | Riptide (hardest) | A port, a drillship and a lab below | 15 min | Raijin, Ace and Orbit |

- **Gear that's at risk:** thirteen guns, attachments, armor, helmets and backpacks that wear out, and a grid inventory
  where you decide what to leave behind.
- **Movement:** sprint, vault, climb, crouch, go prone and lean.
- **Enemies** that hear you, call each other, take cover, flank and push.
- **A hideout you walk around:** your stash, five traders, quests, a workbench and a shooting range.
- **PvE:** solo against AI, no account needed.
- **PvP:** online, alone or as a party of two, with up to six PMCs in a raid (AI PMCs fill the empty places). Needs a
  free account with a username and password.
- **Expeditions**, the long-term goal: build an armoured truck and drive out of the war.

---

## Controls

| Key | Action |
|---|---|
| Mouse | Look |
| Left click | Shoot / throw |
| Right click (hold) | Aim down sights (cancels a throw or heal) |
| W A S D | Move |
| Shift | Sprint (uses stamina) |
| Space | Jump / vault / climb |
| C (Ctrl in the computer version) | Crouch |
| Z | Prone |
| Q / E | Lean left / right (hold, or tap-to-toggle in the menu) |
| R | Reload (rotates an item while dragging it) |
| 1 / 2 | Primary / secondary weapon |
| 3 | Meds (uses the best fit) |
| 4 / 5 | Quick slots (e.g. grenades) |
| H | Heal |
| V | Knife |
| F | Search, loot, open doors |
| Tab | Inventory |
| M | Map |
| Middle click | Ping what you're looking at for your teammates (twice = enemy here) |
| O | Show open extracts |
| Esc | Menu |
| F3 | Debug overlay |

These are the defaults, and OPTIONS can change them. There are touch controls too, and phone apps are planned.

---

## Development

Built with **Godot 4.7** in **GDScript**, using the Compatibility renderer so it runs in browsers.

### Run it locally
1. Download **Godot 4.7** (standard, *not* .NET) from https://godotengine.org/download
2. In Godot: **Import** → pick this folder's `project.godot`
3. Press **F5**

### Tests
CI runs a headless gameplay test that plays through the game in named sections (shooting, recoil, the knife,
the AI, movement, vaulting, loot, the inventory, healing, extracting, dying, the hideout, online play with a
server and two clients, and more). From the repo root:

```
godot --headless --import
godot --headless --fixed-fps 60 -s tests/smoke_test.gd
```

It must print `SMOKE TEST: PASSED` with no `SCRIPT ERROR`. To run only some sections (plus what they depend on):
`godot --headless --fixed-fps 60 -s tests/smoke_test.gd -- section=knife,heal`. Your saved profile is backed up and
restored by the test.

### Deploys
Every push to `main` runs the tests, builds the web version and publishes it to
[bloxov.com](https://bloxov.com), and publishes the game server's image, which our own server fetches (`docs/OVH_MOVE.md`).
Run a server yourself with `godot --headless -- --server [--port=9080]`.

### Versions
`MAJOR.UPDATE.CHANGE`. The current version is `config/version` in `project.godot`; it's shown in the menu and the
top-right corner. Every change is in [`CHANGELOG.md`](CHANGELOG.md).

### Making changes
- **Items:** edit `ITEMS` and `LOOT_TABLES` in `scripts/item_db.gd`, then run `python3 tools/gen_item_list.py` to
  update `docs/ITEMS.md`.
- **The map:** generated by `tools/gen_old_bloxov.py`. Edit the script and re-run it; never edit the scene by hand.
- **Tuning:** most numbers (damage, fire rate, recoil, AI senses…) are `@export` vars you can change in the Inspector.
- **Sounds:** made by the `tools/make_*.py` scripts.

<details>
<summary>Coming from Unity</summary>

| Unity | Godot |
|---|---|
| GameObject + Components | **Node** (each node does one thing; build a tree of them) |
| Prefab | **Scene** (`.tscn`). Any scene can be instanced inside another |
| `MonoBehaviour` | Script attached to a node (`extends CharacterBody3D`) |
| `Start()` / `Update()` / `FixedUpdate()` | `_ready()` / `_process(delta)` / `_physics_process(delta)` |
| `[SerializeField]` | `@export` |
| `GetComponent<T>()` | `$ChildName` or `get_node("Path")` |
| `CharacterController` | `CharacterBody3D` + `move_and_slide()` |
| ProBuilder | **CSG nodes** (`CSGBox3D`, etc.) for gray-boxing |
| UnityEvents / C# events | **Signals** |
| Input Manager | Project Settings → **Input Map** |

</details>

---

## Project layout

```
scenes/      .tscn scenes (title = main scene, hideout, raid, player, AI, containers, doors, ladder)
scenes/maps/ the raid maps
scripts/     GDScript (player, guns, AI, inventory, profile, hideout, HUD, networking...)
assets/      models (.glb)
art_source/  Blender sources (ignored by Godot)
materials/   shared materials
audio/       sound effects
tests/       headless gameplay tests and checks
tools/       generators (map, item list, sounds)
docs/        design and planning docs
```

| Doc | What's in it |
|---|---|
| [`GAME_DESIGN.md`](docs/GAME_DESIGN.md) | The game design |
| [`LORE.md`](docs/LORE.md) | The world and story |
| [`ROADMAP.md`](docs/ROADMAP.md) / [`BACKLOG.md`](docs/BACKLOG.md) | What's next / parked ideas |
| [`ITEMS.md`](docs/ITEMS.md) | Every item and loot table (generated) |
| [`MAP_PLAN.md`](docs/MAP_PLAN.md) | Bloxov Frontlines |
| [`RELEASE_PLAN.md`](docs/RELEASE_PLAN.md) | Where the project stands and what's next |
| [`SCAVS_PLAN.md`](docs/SCAVS_PLAN.md) | The AI |
| [`MULTIPLAYER_PLAN.md`](docs/MULTIPLAYER_PLAN.md) | Online play and the server |
| [`INVENTORY_DESIGN.md`](docs/INVENTORY_DESIGN.md), [`STASH_TRADER_PLAN.md`](docs/STASH_TRADER_PLAN.md), [`GUNS_PLAN.md`](docs/GUNS_PLAN.md) | Feature plans |
| [`ART_SPEC.md`](docs/ART_SPEC.md) | Art pipeline and sizes |
| [`STORE_RULES.md`](docs/STORE_RULES.md) | App Store and Google Play rules every change follows |
| [`DEV_HANDOFF.md`](docs/DEV_HANDOFF.md) / [`DESIGN_HANDOFF.md`](docs/DESIGN_HANDOFF.md) | Catch-up for new dev and design sessions |

