# Controls: touch and keybinds

Moved out of `CLAUDE.md` on 2026-11-13. Read before adding or changing any control, button or on-screen key hint.

- **Touch controls** (0.29.9, `scripts/touch_controls.gd`, state/settings in `scripts/touch_input.gd`): on phones always,
  on computers after the first touch. Buttons send the same input actions as keys (`InputEventAction`); code that
  asked "is the mouse captured?" to mean "playing" asks `TouchInput.playing()` instead. New raid controls need a touch
  button or a spot in the ITEM wheel. The hideout walk has its own (`scripts/hideout_touch.gd`, 0.29.10).
  In the inventory, an item held still and let go opens its right-click menu (0.40.56, `loot_ui.gd`).
  `tools/touch_view.gd` takes screenshots.
- **Keybinds** (0.26, `scripts/keybinds.gd`): rebinding in OPTIONS, saved in the settings. Show keys with
  `Keybinds.name_of` / `cap`, never hard-coded letters. A new action whose default key a player may already use: give it
  spares in `NEW_SPARES`. The web build refuses Ctrl (owner);
  the computer version has crouch on Ctrl by default (0.41.90), every other default is `project.godot`'s.
- **Pings** (`scripts/ping_hud.gd`, its header has the rules): the `ping` action, middle mouse / PING on touch (shown
  only with a teammate in the raid). Marks go through the server to teammates only (`Network.send_mark`). Two rules
  to keep: an enemy's mark never follows them, and a press never tells an empty bush from one with someone in it.
