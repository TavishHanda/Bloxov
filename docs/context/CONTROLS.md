# Controls: touch and keybinds

Moved out of `CLAUDE.md` on 2026-11-13. Read before adding or changing any control, button or on-screen key hint.

- **Touch controls** (0.29.9, `scripts/touch_controls.gd`, state/settings in `scripts/touch_input.gd`): on phones always,
  on computers after the first touch. Buttons send the same input actions as keys (`InputEventAction`); code that
  asked "is the mouse captured?" to mean "playing" asks `TouchInput.playing()` instead. New raid controls need a touch
  button or a spot in the ITEM wheel. The hideout walk has its own (`scripts/hideout_touch.gd`, 0.29.10).
  In the inventory, an item held still and let go opens its right-click menu (0.40.56, `loot_ui.gd`).
  `tools/touch_view.gd` takes screenshots.
- **The mouse** (0.41.106, `scripts/mouse_grab.gd`, its header has the browser's rules): never ask for a click to look round.
  The hideout and the raid's HUD each say when the game should have the mouse (`wants_mouse`) and MouseGrab takes it. A new
  screen over the hideout must make `HideoutWorld.wants_mouse` false while it's up, or its pointer is taken away.
- **Escape** closes what's open first. With nothing open: in the hideout the game menu (`scripts/game_menu.gd`: resume,
  options, main menu, quit), in a raid `scripts/pause_menu.gd` (quests, settings, controls, leave). Both are a `SideMenu` (the owner's pick): buttons
  down the left, a page beside them. Never the stash (owner), that's the inventory key. A new setting goes in
  `scripts/options_page.gd` and shows on every OPTIONS page. `tools/escape_menu_view.gd` takes screenshots.
- **Tips** (`scripts/tips.gd`): a new control a new player wouldn't find by themselves gets a tip there, worded for keys and touch.
- **Keybinds** (0.26, `scripts/keybinds.gd`): rebinding in OPTIONS, saved in the settings. Show keys with
  `Keybinds.name_of` / `cap`, never hard-coded letters. A new action whose default key a player may already use: give it
  spares in `NEW_SPARES`. The web build refuses Ctrl (owner);
  the computer version has crouch on Ctrl by default (0.41.90), every other default is `project.godot`'s.
- **Pings** (`scripts/ping_hud.gd`, its header has the rules): the `ping` action, middle mouse / PING on touch (shown
  only with a teammate in the raid). Marks go through the server to teammates only (`Network.send_mark`). Two rules
  to keep: an enemy's mark never follows them, and a press never tells an empty bush from one with someone in it.
- **The dev spectator** (`scripts/raid_camera.gd`) reuses the raid's actions for its camera (its header has the list) and adds
  none of its own. No touch buttons on purpose: only the owner's account has it, for recording on a computer.
