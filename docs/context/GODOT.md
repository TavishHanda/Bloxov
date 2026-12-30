# Godot rules we follow

From a read of Godot's official 4.7 documentation against this project (2026-12-26, owner asked). Read before writing a new
script or system, or changing saving, input, physics, the server build or performance. Check the docs for the version we
use: `https://docs.godotengine.org/en/4.7/`. Most of the code already followed them; keep it that way.

## Scripts
- **Type everything:** variables (`var x := 1`), parameters and return types (`-> void`). Typed code runs faster and typos
  show up before the game runs. Untyped is fine for JSON and JavaScript values, which are checked where they come in.
- **A null or a zero is worse in players' builds.** Release builds (web, Steam, phones) drop most of the checks. Tested on 4.7.2:

  | Mistake | Editor / debug build | Release build |
  | --- | --- | --- |
  | Engine method on a typed variable that is null (`var n: Node = null; n.queue_free()`) | error, that function stops | **the whole game closes** |
  | Whole number `/` or `%` by 0 | error, that function stops | **the whole game closes** |
  | Freed object, missing dictionary key, null property, bad index | error, that function stops | silent, goes on with null |

  So check `get_node_or_null`, `as`, `instantiate` and lookups before use, use `is_instance_valid` for anything that may have been
  freed, `dict.get(key, default)`, and never `% list.size()` on a list that can be empty. Any `SCRIPT ERROR` in the tests is a
  real bug, even when the game seems to carry on. Don't use `assert` to protect players: release builds skip it.
- **The online server** runs in one process, so one such crash ends every raid on it. Heroku runs the release template (its
  memory is tight). `linux_debug.x86_64` from the same templates keeps the checks and logs the errors, for about 45 MB and
  8-9% more CPU with 4 raids: prefer it on a host with room.
- Look nodes up once (`@onready`), not every frame. Signals up, calls down: a child emits, its parent decides.
- `preload` what is always needed; `load` what is optional, big, or must not be pulled into the first web download.

## Frames, physics, movement
- Movement, shots and AI go in `_physics_process`; looks go in `_process`. Multiply by `delta`, except `velocity` before
  `move_and_slide()`, which does it itself.
- Rays and shape queries only from the physics step. Never scale a collision shape or body: change the shape's size.
- Smooth between physics ticks with `Engine.get_physics_interpolation_fraction()`, as the camera does. The project setting for
  physics interpolation stays off: turning it on as well would smooth twice.
- Thousands of the same thing: MultiMesh. Turn off `_process` on things that aren't doing anything.
- Measure before and after any speed work (`tests/perf_check.gd`, `tools/perf_view.gd`). No guessing.

## Drawing (Compatibility)
- Draw calls cost most: share materials, merge parts, hide what's far. A material's first use stops the game while its shader
  compiles, so never change a material's features (transparency and so on) in a raid; make the variant up front
  (`scripts/shader_warm.gd`).
  Firefox can't build shaders in the background (`ShaderWarm.one_by_one()`): there a new shader stops the picture, so the raid's are built while you stand still
  or behind the loading screen, never while you walk. Test it with shaders that take 150-400 ms each, one at a time.
- A SubViewport on `UPDATE_WHEN_PARENT_VISIBLE` draws every frame even inside a hidden menu: the "parent" is the game's window. Turn it
  off (`UPDATE_DISABLED`) while it can't be seen, as `CharacterPreview` does. A `_draw` with polygons redrawn every frame makes new
  buffers every frame: call `queue_redraw` only when it looks different.
- Never set `scaling_3d_scale` below 1 on the web (stalls every Windows browser).

## Input
- Mouse look uses `event.screen_relative`, never `relative`: `relative` changes with the window's size. Dragging something on
  screen (a menu's character preview) uses `relative`.
- Game actions go in `_unhandled_input`, so menus get them first.

## Saving
- Write a save beside the old one, close it, then rename it over (`Profile._write`, `SoloRaid.save`). Writing straight over it
  can leave half a save. Small files that can be made again (a cached address, a "seen" list) may be written directly.
- Write only to `user://`; `res://` is read-only in players' builds. Never load a `Resource` file from a player or the internet:
  it can carry code. Saves are JSON or plain variants, checked as they're read.
- Phones may close a paused game without asking, and send `NOTIFICATION_APPLICATION_PAUSED`, not a close request. Don't leave
  saving for the end: raids save every 3 seconds.

## Online
- The server decides. Every `@rpc("any_peer")` checks who sent it and what's in it. `unreliable_ordered` for positions, `reliable`
  for events. More: `ONLINE.md`.

## On purpose, though the docs suggest otherwise
- Full screen is `WINDOW_MODE_FULLSCREEN`, not exclusive: exclusive can break screen recording and flashes black when switching.
- Some helper calls ignore their return value and some JSON code is untyped. Those editor warnings stay off: turning them all on gave
  about 5,000 lines and no clear bug.
