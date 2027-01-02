# Faster start in the browser

For Tavish: the website gets you into the hideout sooner, above all on weak computers like the Surface, without the page
freezing for ages. SKIP TUTORIAL always works, and the line in the corner says you can play while the maps download.

Changelog:
- **Smaller first download** (owner: over a minute on a Surface Pro 7): about 24 MB instead of 33 before you're in. Raid-only
  sounds, loot models, ground textures, loading pictures and quest photos now come in the background with the maps.
- **No long freeze at the start** (owner: "my page went unresponsive"): the hideout loads in small pieces, so the page
  keeps answering. Scripts load faster too: the game engine no longer looks for files that aren't there.
- **Later visits are quicker:** the raid maps your browser already has are read after you're in the hideout, not before.
- **SKIP TUTORIAL can always be pressed:** in a browser the game could take the mouse while the first card was up. While
  you walk round, Backspace skips it, since the mouse is looking round.
- **The corner line is honest:** "You can play now. Raid maps are downloading in the background" instead of "RAID GETTING READY"
  and a row of load times (those are on F3).
- **The Training Yard** loads in steps with a percentage instead of one freeze.
- Slow computers build fewer raid shaders at once while you walk round.
