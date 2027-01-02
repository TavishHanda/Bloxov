# Design handoff (for the "designer" session)

The owner runs a separate Claude session, **designer**, for visual/UI design. This file catches it up. The main
session keeps doing gameplay, multiplayer and systems. Read `CLAUDE.md` first (the project rules apply to both).

## What Bloxov looks like today (0.8.16)
- **Game:** blocky voxel (16 px/m pixel textures) first-person extraction shooter, goofy but tense ("Loot weird stuff,
  get attached to it, try to make it out alive"). Web first (Godot 4.7, Compatibility renderer), mobile later.
  Tone and art rules: `docs/GAME_DESIGN.md`, `docs/ART_SPEC.md` (models are the owner's Blender work).
- **0.10.2 (dev session, owner): the map (M, `map_hud.gd`)** replaced the extract name tags; the O extract list came back in 0.11.1 (only on O, no auto-show at raid start). The map is a plain functional first pass in the Ammo Can plate: yours to restyle.
- **Raid HUD: being redone as "Ammo Can"** (owner picked it from 3 pitches, in the gunmetal color and the compact
  size). 0.8.4 = style + health + ammo, 0.8.5 = centering (`HudStyle.draw_centered`, measured), 0.8.6 = hotbar,
  0.8.7 = timer (`timer_hud.gd`), [F] prompt (`prompt_hud.gd`), extract list/status (`extract_hud.gd`), hit chevron
  (`damage_arrow_hud.gd`), hand-drawn key glyphs (`HudStyle.draw_key/draw_keycap`), 0.8.8 = light inventory pass
  (`LootUI._panel/_title/_section/style_button`) + extract name tags drawn in 2D by `extract_hud.gd` (Label3D
  blurred the pixel font), 0.8.10 = end-of-raid screen (stamp, value tag, stat chips). 0.8.11 = hideout top bar
  + trader (`LootUI.skin_panel/style_button`, tape messages). 0.8.12 = redrawn A in the
  number font ("Bloxov Jersey 10", `tools/make_bloxov_font.py`). 0.8.13 = pixel-perfect text: the
  Jersey family, one design per size (20/30/40/50 only, `HudStyle.font(size)`; see `assets/fonts/README.md`). 0.8.14 =
  pause menu (`pause_menu_style.gd`). 0.8.15 = the
  hideout's ONLINE panel. Every screen is now in the Ammo Can look. 0.8.16 = damage numbers +
  teammate tags drawn by `world_labels_hud.gd` (markers in group `Effects.WORLD_LABELS`; no Label3D for text).
  Screen scaling: kept as is (canvas_items stretch from 1280x720; owner OK'd after a 1080p comparison). Idea for
  later: a "UI scale" option (Auto / Sharp). Look: beveled voxel blocks of gunmetal-painted steel (`HudStyle.draw_block/draw_plate`), brass
  tags, hazard stripes (`draw_hazard`), masking-tape labels (`draw_tape`); fonts Bloxov Jersey 10/15/20/25 (text at sizes 20/30/40/50 only), Silkscreen
  Bold (tiny labels, `draw_label`), Pixelify Sans (tape). Owner: "make sure it looks super nice", not cramped.
  Pieces (some still from the 0.8.3 "Stenciled Field Kit" pass):
  - `scripts/hud_style.gd` (`HudStyle`): palette consts, the Jersey 10 pixel font (`assets/fonts/`, OFL, loaded
    crisp in code since `.import` files aren't committed), `draw_plate()` (notched plates), `draw_icon()` (pixel
    icons from `#`/`.` rows: rifle, pistol, med cross, knife, grenade, flag), `draw_text()`, `style_label()`.
  - `scripts/health_hud.gd`: health (10 blocks that chip off when hit, low-health pulse) + stamina bar.
  - `scripts/ammo_hud.gd`: bullet pips + loaded/reserve, reloading, unarmed.
  - `scripts/hotbar_hud.gd`: 6 slots (layout rules below), key tabs, icons, held-gun rise, switch name.
  - `scripts/crosshair_hud.gd`: pixel crosshair + hit marker.
  - `scripts/hud.gd`: wires everything; timer, extract list, [F] prompt, extract status, damage vignette and
    direction indicator, pause menu (`scenes/main.tscn` HUD nodes).
- **Inventory screen (0.8.2):** `scripts/loot_ui.gd` (+ `grid_view.gd`, `item_tile.gd`, `equip_slot_view.gd`).
  Owner likes it much more than the HUD: **change it only lightly.** Layout: gear (PMC character view + equipment
  slots) | carried (pockets, secure pocket, backpack) | container or stash (+ trader column in the hideout).
  Item details show on hover (no placeholder text: owner removed "Hover an item for details").
  0.19.6: "Glow" look (owner picked B of 3): `scripts/inv_look.gd` draws tiles (rarity color rising from the bottom),
  grids and gear slots; cells 48 px; tile and gear slot names small in the top-right corner
  (0.19.10, owner picked it over a top strip, no names, or a bottom strip). `tools/inventory_view.gd` screenshots the screen.
- **Hideout:** `scripts/hideout.gd` (top bar, stash/loadout/trader via LootUI, ONLINE panel: name + Go online,
  party code, QUEUE, Start now; the ONLINE button shows "IN QUEUE (1/2)" / "RAID IN 21s").
- **Other screens:** pause menu (in `main.tscn` + `hud.gd`), end-of-raid screen (`scripts/raid_end_screen.gd`).

## Owner rules for the UI (decided, don't undo without asking)
- **Hit feedback stays subtle:** no kill marker, no flashy damage numbers by default (toggle exists). Kill sound stays.
- **Hotbar layout:** 1 and 2 = guns, 3 = Meds (all heals; tap uses the one shown, hold switches it; Auto = best fit, same as H; 0.9.3), 4 = one free slot for later
  (grenades...), V = Knife (owner, 0.9.0; was 4 and 5 free, 6 = knife). Heals don't bind to keys one by one.
- **Health = a bar/blocks with the number on it.** No "Carrying $" on the raid HUD (only in the inventory).
- **Extract list** shows a few seconds at raid start and when O is pressed, then hides.
- **While the inventory is open** the HUD hides except the raid timer (the raid doesn't pause).
- Teammates' name tags are small; other players get none (PvP).
- No placeholder/instruction clutter on screen.
- Placeholder art until the vertical slice (M4); the owner makes models in Blender. Item icons will replace the text
  tiles later.

## Backlog items that are design work (see `docs/BACKLOG.md`)
- Redo the raid HUD (owner's main ask for the designer).
- Light polish of the inventory screen; item icons later; item descriptions (owner writes the text).
- Custom loading screen / boot splash (Bloxov logo instead of Godot's).
- Guns as separate models (owner, Blender) with a `GunSocket` on characters.
- Mobile: hold an item to see details; touch controls (later).

## How to work without breaking things
- **Versions:** 0.8 is the HUD & inventory phase (yours). The game is on **0.8.3**; your next update is 0.8.4, then
  0.8.5... (0.8.0-0.8.3 were first released as 0.7.12-0.7.15 and renumbered).
- Same rules as `CLAUDE.md`: a `docs/next/` note per change, tests before every push (gate the push on
  the test log), commits as `TavishHanda <tavishhanda@hotmail.com>`, **no Claude co-author trailer**.
- Look at it, don't guess: render real frames with `xvfb-run -a -s "-screen 0 1280x720x24" godot --rendering-driver
  opengl3 --resolution 1280x720 -s <script>` and save screenshots (check over bright sky, green ground, dark rooms).
- Game changes go to the `next` branch, with no version number (`CLAUDE.md`, "Big updates"): **pull right before you
  start and before you push**, keep commits small, and
  stay in the UI files above unless the change needs more. If you touch shared scripts (`hud.gd`, `loot_ui.gd`,
  `hideout.gd`), say so in the commit message.
- `scripts/net.gd` is an autoload: don't make it depend on UI/player scripts (fresh imports in CI break).
- Extend `tests/smoke_test.gd` for new UI states (e.g. the hotbar test uses `HotbarHUD.slot_info()`).
