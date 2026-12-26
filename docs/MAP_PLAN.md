# Map plan: Bloxov Frontlines (first real map)

Named **Bloxov Frontlines** by the owner on 2026-10-30 (first called "Old Bloxov", then "Bloxov Battlegrounds" from 2026-10-10; file names keep `old_bloxov`).
Agreed with the owner on 2026-10-09 (layout draft 5). Lore is the owner's; don't invent it.
Picture: [`maps/old_bloxov_layout.png`](maps/old_bloxov_layout.png) (drawn by `maps/old_bloxov_layout.py`; edit
the script and re-run it to change the picture). Coordinates in the script are meters, origin top-left, north up.

## Basics
- **Size:** 350 x 350 m. About 2:15 to walk across on a real route (walk speed 3.4 m/s).
- **Raids:** 10 minutes, up to 6 players (duos or solos). Daytime. Some rooftops; detailed buildings with lots of rooms.
- **Extracts:** farm road (north), highway (south-east), creek trail (south-west). 2 of 3 open each raid.
- **Player spawns:** 8, around the edges.

## Areas
- **Town (top left):** winding Main Street with side lanes (not a grid). Town square with lots of cover
  (fountain, planters, market stalls, parked cars, statue). Big houses on the hillside (north-west).
- **Farm (top right):** barn, silo, farmhouse, shed, fields. A few houses along the road between town and farm.
- **Middle:** railway running west to east (bridge over the creek), train station just south of the town,
  depot (engine shed) on side tracks, boxcars as cover.
- **Bottom right:** old houses, few and spread out; gas station, diner and garage on the highway.
- **Woods:** bottom left (with the creek) and east side (between the farm and the old houses).
  Woods cabins: 2 in the bottom-left woods, 1 in the east woods.

## Ground: hills and valleys (0.11.17, owner)
The ground rolls (about -3 to +11 m). Built by `terrain()` in `tools/gen_old_bloxov.py`: a gentle base (a rise
north of town, long waves) that roads follow, the creek's valley, `HILLS` (hills and hollows away from roads),
then flat pads under every building, yard, spawn, extract and outside loot spot, and the railway level at 0. Steep
spots are eased to about 23 degrees. To move a hill, edit `HILLS` and re-run the script. Everything placed by the
script is lifted onto the ground automatically (`anchors`: groups move together, road/fence pieces tilt). The M map
shades the hills (`relief` in the minimap data).

The creek (0.11.20, owner) is real water: a channel dug into its valley floor (`CREEK_DEPTH`, `CREEK_BED`,
`CREEK_BANK`) with a see-through water surface `WATER_DROP` below the banks (about 0.55 m deep in the middle).
`BoxMap` draws it from `water_points` and adds a `Water` area: anyone in it is wading (60% speed, no sprint).
Ground covers (building ground floors, yards, car parks: flat looks-only boxes built from height 0) are moved up to
`COVER_TOP` (7 cm) over the ground so they don't flicker against it, and the ground cells fully under one aren't
drawn (`terrain_hidden`; still solid). The generator asserts nothing pokes through.

## Loot by place (owner)
| Place | Loot |
|---|---|
| Town hall | mid upstairs; the bunker under it has the best of the best |
| Big houses, bank | expensive (different kinds in each) |
| Police station | armor, pistols |
| Gun store | guns, gun parts (when added) |
| Pharmacy | meds |
| Grocery, diner | food |
| School | backpacks, gear |
| Shops, offices, houses, station | mid |

## Roles
This project builds the layout (walls, cover, spawns, extracts, nav, scav spawns) as a gray box first. The designer
session does the look; the Artist session makes props and models per `ART_SPEC.md`.

## Still to decide (owner: "there will be a lot of changes")
Spawns, extracts, loot spots and player spawns on the layout picture are **placeholders**.
- **AI spawn spots (owner: super important):** 0.12.0 (Scavs 2.0) gives the map **AI zones** (`AI_ZONES` in the
  generator: centre, radius, scavs and Raiders at the start, trickle weight for later arrivals). Each zone's spawn
  markers carry `metadata/zone`; its AI patrol only inside it. Hot zones: town core (hottest), rest of town, the
  bottom right; quiet ones: farm, church, woods, old houses; 3 roamers use the untagged markers. No zone may reach
  a player spawn (the generator asserts it). Since 0.41.105 `AI_ZONE_PARTS` splits a zone into the parts its AI really patrol (the city
  is three scav areas); `AI_ZONES` still places the spots, since moving one reshuffles the map. The spawner keeps new AI
  35 m from the others (`EnemySpawner.SPREAD`).
- Spawning in general, extracts, loot placement, when players spawn. Questions for the owner are in the project thread.

## Owner answers (2026-10-09)
- **Scavs:** don't wander the whole map (no random scav between hotspots: players learn where AI is). Each scav
  roams its own area like a scavenger, "searching" spots (not real looting), and carries random low-tier loot to
  simulate what it scavenged.
- **Raiders:** mostly at the high-value places (town hall/bunker, bank, police, gun store); a few elsewhere.
  Tough AI is most likely where the best loot is.
- **AI count:** a set number at raid start, then more trickle in. Make it harder than seems right for testing.
- **Players:** duos spawn together; everyone spawns at raid start (no late spawns).
- **Extracts:** preset spots; extracts close to where you spawned are closed for you. Special extracts: later. (Built in
  0.10.3: 6 extracts, closed within 120 m of your spawn, 2 of the rest open; 8 player spawns round the edges.)
  No train extract.
- **Keys:** probably yes for the bunker and bank vault (see the thread). Locked doors only at special places.

## Phases (owner, 2026-10-09)
- **0.10 the map:** Bloxov Frontlines as a walkable gray box (layout, buildings with rooms, cover, extracts, player spawns,
  loot spots), then iterations with the owner.
- **Scavs 2.0 (own update):** designated AI spawn spots per area, scavs roaming their area, Raiders at hotspots,
  low-tier "scavenged" loot on scavs, new AI numbers.
- **Items update (own update, 0.14.0):** keys (bunker, bank vault), loot by place (the table above). The key doors
  are `KeyDoor`s (`scenes/key_door.tscn`) under the map's `KeyDoors`; loot behind them has `metadata/locked` (the AI
  skip it). Each container's `place` picks its extra loot in `ItemDB.PLACE_LOOT`.

## How it's built (0.10.0)
- `tools/gen_old_bloxov.py` writes `scenes/maps/old_bloxov.tscn`. **The script is the source of truth:** edit it
  and re-run `python3 tools/gen_old_bloxov.py`; never hand-edit the scene. Coordinates in the script are the
  picture's map meters (x east, y south, origin top-left); Godot x = mx - 175, z = my - 175.
- Walls, floors, ramps and cover are plain boxes in one `BoxMap` node (`scripts/box_map.gd`): one mesh, one
  collision shape, and the nav baker reads its faces. Loot containers, extracts, spawns and the `KeyDoors`
  markers are normal nodes (each container has `metadata/place`).
- The raid scene (`main.tscn`) keeps its small test map; `RaidMap` (`scripts/raid_map.gd`, main.tscn's root script)
  swaps the map in when the scene is made (players and the server alike). `RaidMap.scene_path = ""` keeps the test
  map (the smoke test does). The map scene's `spawner` metadata sets the AI numbers.
- Buildings: `Building(...)` = storeys of 3 m, rooms in a grid with doorways between all neighbours, windows,
  ramps as stairs (2.2 m wide, 34 degrees, landing at the top) and optional walkable roofs. Doorways are 2+ m and
  ramps 2.2 m because the AI's paths keep 0.75 m from walls; the `old_bloxov` test section checks that every loot
  container can be walked to, so a change that blocks a room fails the test.
