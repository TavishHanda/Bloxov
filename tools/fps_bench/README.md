# TEST BRANCH ONLY: remove this folder before merging

Paused 2027-01-02. Goal: 60+ FPS on Tavish's Surface Pro 7 (2736x1824, integrated graphics) in a browser, yard and raids, for 0.45.0.
The smoke test has NOT been run on this branch.

Done here: HUD plates (hotbar, health, ammo, timer, tips) and your own shadow update 60 times a second, not every frame; enemy pose
rates in seconds instead of frames (scav.gd).

Measured in headless Chrome, AMD built-in graphics (`--force_low_power_gpu`), Low:
- The engine draws at `devicePixelRatio`. Frontlines: ratio 1 (1904x985) 12.4 ms, 0.8 10.0, 0.6 8.2, 2 41.8.
- Yard at the Surface's size, ratio 2: 70 FPS. Ratio 1: 257. Ratio 1 with the processor 4x slower: old 108, new 162, no HUD 259.
- Flat kit_atlas shader saves about 2.5 of 12 ms; fog, sky light, specular and ground save under 1 ms each.
- Godot's own scaling_3d_scale makes it slower in Windows browsers.

Next: a page script that caps `window.devicePixelRatio` (canvas pixels per graphics setting), lowered by itself when FPS is low; a cheaper
HUD and enemies under 4x slowdown in raids; a cheaper kit_atlas; then Riptide and the Park, the smoke test, and a build for the Surface.
The picture gets a little softer on high-density screens: show Tavish.

The engine build, shader_warm, loading_screen, web_packs, title_screen, startup_times, ambience, music and split_pck belong to the
loading screen thread. Scripts here have fixed paths to a scratch folder; `site/` uses the live site's engine-*.js and .wasm.
