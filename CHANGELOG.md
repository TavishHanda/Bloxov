# Changelog

Versions are `0.PHASE.CHANGE`: a new roadmap phase bumps the middle number, every change after that bumps the last.

<!-- Phases: 0.7 = multiplayer (0.7.0-0.7.11), 0.8 = HUD and inventory (0.8.0 onward). The first four 0.8
updates went out as 0.7.12-0.7.15 and were renumbered afterwards (owner). 0.11 = the Scorched Earth update
(owner's name: code cleanup, then the map turned into a war zone: craters, wrecks, blown-out buildings, trenches, hills). Update names (owner asked, 2026-10-11): 0.12 Hot Zone (Scavs 2.0), 0.13 Over the Top
(Movement), 0.14 Spoils of War (Items), 0.15 the Guns update, 0.16 the Economy update, 0.17 the World art update (built on a branch, released all at once as 0.18.0), 0.19 the Look update, 0.20 the Sound update (owner: only ADD sounds, today's stay as they are), 0.21 the Hideout update (the walkable hideout), 0.22 World Reacts (things that look solid are solid; lamps, bushes, curtains and cans react), 0.23 jointed characters (name to come from the owner), 0.24 the new-player tutorial (built on a branch while 0.23 is open), 0.25 **Checkpoint** (the security update: anti-cheat and server checks), 0.26 Keybinds (rebinding in OPTIONS), 0.27 Durability (wear and trader repairs), 0.29 the Engine update (Godot 4.7), 0.31 the Stash update (PvE and PvP stashes, accounts; `docs/STASH_UPDATE_PLAN.md`), 0.32 Crafting (the workbench, `scripts/crafting.gd`), 0.34 the Lively hideout update (0.33 is held by the Riptide map branch), 0.37 Characters (`scripts/characters.gd`). -->

## 0.44.0 (Boss Fights, Inside Jobs and our own sound)
The first big update (the owner, 2027-01-02: finished work goes out together as one version). No net version change.

### Boss fights
- The owner (2027-01-02): "you can like merge it, but make sure like I didn't already change the behavior", then picked this update for it. No net version
  change: the AI runs on the server.

**Bosses decide what to do instead of standing there** (the owner, 2026-12-30: "I don't like how bosses just stand still for 5 seconds. Like when they break
line of sight ... they should have like a list of things they do. If they think pushing is good, they should push. If they think healing is good, they should
heal. If they think repositioning is good, they should", and "make like the bosses fun to fight"). Bon, Raijin, Ace and Orbit (`scripts/boss_ai.gd`); Volt keeps his own:
- **They still hold their aim on your corner for a second** after you duck behind it (0.43.10) and fire 0.2 s after you peek there again, stepping from side to
  side meanwhile. Only then do they pick a plan. Of 12 quick peeks, every boss answers 12, as before.
- **Then they weigh five things** and do the best one: come after you, come round the other way, fire at your corner for about a second
  while they keep moving, run to a spot that watches where you'd come out, or get behind something and patch up. It used to be up to 5 seconds of firing at the corner
  on the spot, then up to three patch-ups in a row.
- **They answer what you do:** reload or heal and they're likelier to come; go back to the same corner and they're likelier to come round it. They don't repeat
  themselves, and they call out what they're doing.
- **Who they are:** Raijin comes after you while he's healthy and doesn't patch up; under 45% he stops coming, backs out of
  your sight and patches up, and with none left he comes at you again (the owner, Dec 30: "Raijin should come at u at high hp and heal at low like normal"). Ace goes round you and comes quietly. Bon comes at you but stays by his guards. Orbit keeps you
  pinned and moves; stuck in a corner he runs for a new spot, and with his guards dead he comes himself.
- **Your openings:** their guns run empty after a full magazine now and take 2.5 seconds to reload (they never did; Raijin gets two magazines' worth first, 60 shots), and one hit while they patch up stops it and
  costs them that patch-up. One patch-up at a time, at least 12 seconds apart in a fight.
- **In test fights** (same players, before and after): standing still 19% of a fight before, 5% after, nearly all of it patching up out of sight.
  Health, damage and aim are unchanged. As hard as before: of 72 duels each, a test player won 29 against Raijin before and 28 now, Ace 47 and 44,
  Bon 58 and 52, Orbit 48 and 48.
- **Shot over and over, an enemy comes back up between two jolts;** it was held leaning over for as long as the hits came.

**Bosses don't spin between two players any more** (the owner, 2026-12-30: "ive been hearing "weird" behavioru from raijin"):
- **Two of you shooting the same enemy:** every hit used to turn it round to whoever fired it, Raijin about twice a second, so he spun on the spot between
  you and shot sideways. It turns on whoever shoots it as before, then stays on them 2 to 3 seconds while it can see them. Every enemy, not only bosses.
- **Someone moving about on the deck above it:** each footstep stopped it to look round, so it turned on the spot and never got going. It looks round at
  a new quiet sound once every 4 seconds at most now. Shots still turn it at once.
- **After patching up,** nobody gets up and fires at the corner you left long before.

### Inside Jobs
- The owner (2027-01-02): "i wanted all the quests to match with traders, from rook feels really random". They picked
  the split and the name. No net version change.
- **Rook's Leads are now Inside Jobs, from the traders.** Supreme: the bank, its vault, the bunker, the lighthouse safe,
  the impound room and the Count Room. Big Don: the ways in and out (the switch extracts, The Works, the Monorail, the
  Flume Outflow). Ponta: the lab armory and the top of the Drop Tower. Mercy: Site Zero.
- They sit under each trader's QUESTS, next to their other jobs, with how many you've done. The RECORD page lists them
  with their trader too.
- Same jobs, order, pay and keys: what you've started or finished stays, and one is open per map.
- Rook talks like before.

### Every sound is Bloxov's own
- The rest of the plain sounds are Bloxov's own, each picked by the owner by ear from three takes (2027-01-01). As loud as before, and heard from as far.
- **Guns:** the Mauler and the Lancer are deep and heavy with an echo, the Wasp is a tight, blocky punch, also far away, indoors and through walls. The
  Hound, the Stinger and the Reaper stay (the owner's pick).
- **The grenade** has a real blast and falling stones in it. **Getting hit, the knife, throwing, getting a med out, dropping an item, swimming and
  splashes** have real cloth, steel, wood and water. Breaking glass and the looting sounds stay (the owner's pick).
- **Opening a safe** is all new: four slow clicks of the dial, the handle, the door letting go. No creak.
- **Bandage, medkit, trauma kit, painkillers and energy drink** sound like the real thing: cloth torn, a hard case snapped open, a zip and tape, a can cracked.
- **Going down, being patched up and getting back up**, **swapping guns and aiming**, **empty shells landing**, **cans and bottles**, **curtains and
  swinging lamps** have real cloth, brass, tin and glass in them. The grenade pin stays as it was (the owner's pick).
- **The background:** rain, creek, waterfall, birds, crows, far shelling and bodies falling have real recordings in them; flags are slower and softer.
- **The hideout:** bunker air, generator, a shell landing above you, switches, the clock, the punching bag, darts, the bench and snoring too. Drips and
  pipes are deeper. The market's crowd, the cat and the rats stay (the owner's pick).
- **New voices:** scavs, raiders, AI PMCs and Volt sound round and hollow, like a block talking; Bon is a big chest inside a helmet. Still gibberish, with
  the same callouts at the same loudness. Raijin, Ace, Orbit and the troopers keep theirs.
- **The pings** are a field radio's tones: two going up for a spot, three low ones for an enemy.
- **The heartbeat stops.** When you're badly hurt it beats six times, softer each time, then goes quiet so you can hear enemies (the owner: constantly in
  your ears is "annoying"). It comes back only after you've healed up and get badly hurt again.
- **The music** keeps its tunes, played by new bands: a campfire (guitar, harmonica, hands for drums) on the main screen and in the expedition's ending; soft
  wooden blocks and a whistle in the hideout, on the radio and the jukebox, and when you make it out. Going into a raid and dying stay (the owner's pick).
- Made by `tools/make_small_sounds.py`, `make_background.py`, `make_voices.py`, `make_action_sounds.py` and `make_band_music.py`; the old sounds are in `art_source/sounds/`, the
  recordings (CC0) in `art_source/sounds/recordings/`. No net version change.

## 0.43.23 (Discord)
The owner (2027-01-02) asked for the community Discord (https://discord.gg/Fws9PYfqBT) where players will find it.
- A DISCORD button on the main screen (top right) and in the hideout's Escape menu.
- A Discord link at the top and bottom of the website's pages, and on the game page's loading screen.
- Players the phone's age check puts under 13 don't get the button.

## 0.43.22 (Boots on the ground)
The owner (2027-01-01): some footsteps "are still like default ai sounds", "i like the style rn just want it to be my own", then "we should do them all,
keep the feel and style that we have". They picked each of these by ear from three takes. The first three batches of giving every plain sound its own.
- **New footsteps** on dirt, wood, metal, concrete, in water and through bushes, for you, other players and every enemy. Each keeps the low thud it
  had; the plain noise on top is now a real boot on real ground, with a strap creaking softly. Wood has a soft block under the heel.
- **Four takes of each instead of three** (bushes three, not two), so they repeat less.
- **Heard as far and as loud as before**, also through walls and floors: loudness measured against the old ones and matched.
- **Reloads, the shotgun's pump and the sniper's bolt** have real metal in them, on the same beats. Shotgun shells pop in.
- **Bullets hitting** dirt, wood and concrete: real earth, a thick log with splinters, heavy stone with crumbs falling; three takes of each instead
  of one. **Bullets flying past** are a soft pop, then the air. All as loud as before.
- **Jumping, landing and going prone** are heavier: push off, heel then toe, your bag on the ground. **Climbing over things, ladders, doors, the
  big bunker door and searching** have real cloth, hands, steel and wood in them. Three takes of a jump, landing and vault, two of a search.
- `tools/make_steps.py`, `tools/make_step_variants.py` (muffled steps; it had stopped working since 0.40.42, fixed), `tools/make_gun_handling.py` and
  `tools/make_movement.py` make them. The old sounds are in `art_source/sounds/`, the recordings (CC0) in `art_source/sounds/recordings/`. No net version change.

## 0.43.21 (Rook's Leads)
A playtester (through the owner, 2027-01-02): "it's hard to know about the vault without prior knowledge ... we should make quests or add ways to promote
finding more hidden places". The owner OK'd the list, and that the keys come with all their uses ("we shouldn't have special keys"). Net version 89.

- **Leads:** 13 one-time quests from Rook, the crew member by the hideout's map. One per map is open at a time, from your first raid, in PvE and PvP.
  Each one shows a place or a mechanic: Frontlines' bank, vault and bunker; Riptide's switch extracts, lighthouse safe, impound room, the way down to
  Site Zero and its armory; the Park's Works, monorail power, swimming extract, the top of the Drop Tower and the Count Room. A lead done in a raid opens the next one in that same raid.
- **Keys:** Case the Bank pays a Bank Vault Key, The Keeper's Safe an Impound Key, Top of the Tower a Count Room Key. The Bunker Key still only comes off Bon,
  and the Lab Armory Key off Ace and Orbit.
- **Moved:** Bank Job and Below the Town Hall were Supreme's 4th and 6th jobs and never mentioned a key. They're leads now, with the same pay. Done stays done.
- **The raid map** shows a "?" ring round where the open lead is. Places you've found keep their name on it for good (VAULT, BUNKER, THE WORKS...).
- **Where you see them:** a note on the war table, the RECORD page, the pause menu's quest list (this map's only), and Rook tells you when you talk to them.
  A line in the raid says when you've followed one: "now get out alive".
- An expedition keeps them: you only find a place once.
- **The waterfall gets no lead** (owner), just a rumor from Finch.
- **New tips:** where the key comes from, at a locked door; that a switch opens an extract and sounds the alarm; that you can't shoot in the water.
- **Fixed:** Below the Town Hall and Pharmacy Run could be done at the Park, whose loot there has the same tags. They count on Frontlines only.

## 0.43.20 (Key rooms)
A playtester (2027-01-02): "give the park a key in the works", "maybe a key in riptide near labs too?". The owner picked all three parts from a plan with
the numbers. **Net version 88** (new items, walls and loot: the website and the server change together).
- **The Count Room** (the park): a new room off the floor of The Works' machine hall, in Volt's troops' part, behind a round vault door. Two safes and a
  case of cash, gold, watches and rings: about $42k a visit, usually $26k to $60k. **Count Room Key**: 5 uses, sells for $3,500. 5% in the Ticket
  Office's safe, 5% in the Staff Offices' safe, 2% on the park's scavs.
- **The Armory** (Riptide): the back half of the security office at the front of Site Zero, behind a steel door. Two lockers and a weapon case of guns,
  heavy armor, attachments and trauma kits: about $32k, usually $16k to $48k. **Lab Armory Key**: 3 uses, sells for $6,000. 25% each on Ace and Orbit.
  The way round the east airlock through that office is closed; the west one, through the locker room, stays.
- **The Impound room** has a second safe: about $28k a visit (was $16k, less than some loot that needs no key).
- Enemies can't walk into the new rooms and leave their loot alone, as with the other key rooms.

## 0.43.19 (Church door)
The owner (2027-01-01), about a dark slab just inside the church: "is it just a glitch". It was the church's front door, one leaf modelled hanging
open inward, flat and nearly black, in front of the toilets door. It's gone (he picked "Remove it"); the other leaf still lies on the path. The
TOILETS and VESTRY signs move up so the new door frames no longer cover the bottom of the letters. Net version 87 (the map's collision changed).

## 0.43.18 (No more dots)
The owner (2027-01-01) asked for the rarity dots from 0.43.13 to go. Items look as they did before; the rarity colours stay.

## 0.43.17: Playtest fixes
- Damage numbers (if you have them on) now show while you look through a scope. The rest of the HUD still stays hidden.
- Point at a gun in your stash, bag, on a body or in a trader's sell list and a small card shows what is on it.
- Bandaging: your right hand no longer goes through your left arm.
- Stand still and your stamina comes back 1.5 times as fast.

## 0.43.16 (New home)
Online play moves from Heroku to our own server, `play.bloxov.com` (owner, 2027-01-01: "we can do it as soon as your done your checks"). Every
account comes along: stash, money, quests, gems. **Room for 8 raids at once, 48 players, instead of 4.** No net version change.
- `web/server.json` and the built-in address point at it. Players follow the next time they open or reload the game.
- The privacy texts name the new hosts (OVHcloud in Canada, Backblaze for encrypted backups) and how long backups are kept.
- Heroku stays switched off as the way back for at least a month (`docs/OVH_MOVE.md`).

## 0.43.15 (Fresh paint)
The owner (2027-01-02): "when we changed the gun models the skins never got updated, we need to make the skins with new gun models". Looks only,
no net version change: everyone keeps the skins they own, and prices are the same.
- **All 12 gun skins are on the new guns** (0.43.0): the same screws, slots, worn edges and shine as the plain Hound, Wasp and Lancer. They
  were still painted on the old blocky shapes.
- **Each keeps its idea, drawn finer.** Tiger stripes that taper, slime that drips, fallen leaves, moss growing down over the bark, and the Dragon has
  a proper head with an open jaw, teeth and horns. The crest, runes, star and hazard tape are painted on rather than stuck on.
- Each is one draw instead of up to a dozen, and the iron sights are as clear as on the plain gun.
- New SHOP pictures of all 12.
- Made by `art_source/scripts/gun_kit/skins.py`, from the guns themselves: after a gun changes, run it and its skins follow. `make_gun_skins.py` and its
  textures are gone. `tools/hands_view.gd` takes `skins=ak:tiger`.

## 0.43.14 (Golden hour)
The owner (2026-12-27): "make the graphics look a lot nicer with the most minimal changes", light on the browser, "maybe these could be like Steam
only things", and the same gameplay for both. They picked look C, "Golden, plus Steam extras", from pictures. No net version change (looks only).

**Every raid, browser and Steam:**
- **Brighter brights:** nothing in a raid ever got past 213 of 255, so sunlit walls and fire looked dull. Now they use the whole range; dark and
  middle tones are where they were.
- **A soft glow** on what's really bright: the sun, flames, muzzle flashes, lamps. Off on Low graphics.
- **Light from the sky** instead of one flat colour: shade is cool, sides toward the sun are warm, corners are deeper.
- **Rooms are lamplit** and lamps, bulbs and light strips shine. Colours are a little richer.
- **Riptide's ground is wet** with the rain.
- **Frontlines' haze is a touch thicker** (0.88 to 0.92), because brighter people stood out more through it: someone 90 m off is as faint as before.
  How far you and the AI see is the same.
- The hideout's light is as it was. The same number of things and triangles to draw as before.

**Steam and the computer versions, on High only:** smooth edges (4x), softer sun shadows, and full models further out. Nobody sees more than a
browser player does. Medium and Low leave them out.

## 0.43.13 (Rarity marks)
The owner (2027-01-01) OK'd rarity marks for colour-blind players. Items now show how rare they are without the colour:
one little block for common, up to five for legendary, in the rarity's colour. On inventory and stash tiles, gear slots
and attachments, the hotbar, the traders, Ming's boxes, the workbench, the locker, handing items in and shop skins.

## 0.43.11 (Username hint on password reset)
- **FORGOT PASSWORD? screen** now says to use the username you signed up with, not the name other players see in the game.
  A playtester got stuck on this (he had forgotten his username). Text only.

## 0.43.10 (Watch the corner)
The owner (2026-12-31): "It seems like the AI's have trouble when the player jiggle peaks them, i think its because they lose LOS", then picked
"AI PMCs, Raiders and bosses" (2027-01-01). That was the cause: each time they lost sight of you, their reaction and aim started over.

- **AI PMCs, Raiders (Exion Troopers and guards too) and bosses hold their aim on your corner** for a second after you duck behind it. Come back out at
  the same spot in that time and they fire 0.2 s later, a person's reaction. That first shot is still a rushed one.
- **What still works:** your first peek, waiting them out, and coming out somewhere else.
- **As before:** scavs, snipers and Volt (his full second of aim is the warning you get), and AI fighting each other. Aim and damage are unchanged.

## 0.43.9 (Stern workshop)
Web and Steam. **Net version 86** (walls and floors moved, so the server and the game must agree about them).
- **Riptide's back area is a new two-level workshop** (owner: "this back part of riptide with this wall and just whole area is
  so fucking awkward", then picked layout A of two). The long wall that ended in the open is gone. A gallery runs 4 m over
  the floor down the port side, with the foreman's office at its end; a bridge crosses to the tower stairs (a new door on their
  half landing) and on to the roof of a paint store on the starboard side.
- **Ways up:** a stair aft, two ladders and the tower stairs. **Ways in:** the same four as before.
- The floor has low cover and a landmark: the ship's spare propeller under an overhead crane, which also breaks the straight
  view from the cargo hold's door to the stern ramp.
- The same two loot boxes: one moved up into the office. Same enemies; the ones that come in later can also come in up there.

## 0.43.8 (Nowhere door)
The owner (2026-12-29): "This door here makes absoltuely no sense its blocked by a building". **Net version 85** (the Park's walls changed):
the website and the server change together.
- **The Park theater's west lobby door is gone.** It opened onto the candy shop's wall, 70 cm away: too tight to walk through. The lobby
  wall is solid there now. The theater keeps its two front doors and its back doors.

## 0.43.7 (Clear signal)
The owner (2026-12-28): "when the ping shows and it goes to weak connection it also causes an insane fps lag drop", "on online can you make sure
damage numbers show consistently", and (2026-12-27) the queue and its timer at the top left of the hideout. No net version change (old games still work).

**Online lag:** a real browser was played over a connection slowed down and cut off on purpose, on 0.42.5 and today's version.
- **What 0.43.1 had fixed already:** on a slow connection 0.42.5 fell 12 to 14 seconds behind the raid and threw updates away.
- **After a hiccup, the shots of a whole fight came in at once** and were all drawn and played in one frame. Now at most 6 a frame; the rest are over already.
- **"Weak connection" no longer shows for a low FPS.** Everything from the server is read once a frame, so a slow game looked like a slow
  connection: that warning came on with a perfect one, for the first seconds of a raid too.

**Damage numbers online:** every hit shows one now. They went missing when:
- shots arrived in a bunch after a hiccup: only the first four counted (the others did no damage either). Up to a second of fire counts now;
- updates were late, so you aimed at where someone had stood and the server checked where they were by then;
- the player you hit had a slow connection or had dropped out: after 0.4 s the server's own number shows;
- your game froze for a moment just as the number came up.

**In the queue, the hideout's top left corner says so:** IN QUEUE with the time, how many players are in it and the map (IN LINE and how many
are ahead of you when every raid is full). The menu's top bar says it too.

## 0.43.6 (Real company)
The owner (2026-12-27): "make sure that AI PMC are [programmed] to fight like the real players", then picked all five changes below, and "Do the AI
like lean, crouch, prone ... that type of behavior needs to be done." AI PMCs only: scavs, Raiders and bosses are as they were. **Net version 84**
(AI PMCs lie down and lean, so every player's game has to show it): the website and the server change together.

- **They move while they shoot:** side to side, instead of standing still in front of you.
- **Another spot for each peek,** not the same corner again.
- **Badly hurt, they back off** from a player to cover farther away and patch up.
- **The best-geared ones throw the grenade they carry** at someone who sits behind cover too long. Thrown, it isn't on their body.
- **They sprint between places** at a player's speed and stamina, **and loot AI they killed** (never a real player's body).
- **They lean round corners**, **crouch** now and then while shooting and when creeping up on you, and sometimes **lie down** to shoot from far off in the
  open. What you see is what you can hit, and they only see what someone in that pose could. Aim and damage are unchanged.

## 0.43.5 (Signs of life)
Web and Steam. **Net version 83** (the new pieces are solid, so the server and the game must agree about them).
- **The bare rooms inside Riptide are furnished** (owner: "so barren ... give it some life"). About 185 new pieces, each
  room showing what it was for: the lab's dock behind the observation room has a mini submarine, diving racks, pod carts
  and a crane; the incubation hall has a feed main, glowing floor channels, carts and knocked-over barricades; the ring,
  the labs, the offices and the medical rooms have their own equipment. The engine deck, pump room, stores and fore peak
  of the ship got boilers, filters, shafts, chains and switchboards.
- **The computers face the people using them** in the observation room and the control room (they had their backs to
  the chairs).
- The service deck's generator is drawn as a generator (it was a plain dark box).
- No loot, enemies, walls or doors changed.
- Tools: a Riptide model drawn by its own script now records which gray box it was drawn from (`built_from.py`), like
  the others.

## 0.43.4 (Steel bunker)
The owner (2026-12-26): "these big tunnel openings in the hideout. Do you think like we should change the design of them at all?"
Three looks were built and shown from the same spot; the owner picked the steel bunker. Looks only: the openings are the same size, and nothing is
sent online, so no net version change.
- **A riveted steel beam round all five openings**, with square lamps on it, feet in the tunnel's own color (hazard stripes on the
  garage) and a lit sign over each: RANGE, GARAGE, ARMORY, MARKET, MESS (`art_source/scripts/hideout_tunnels.py`).
- **Steel ribs down the tunnels** where the bare concrete ones were, as wide and as deep.
- **The range and garage walls aren't bare any more**: pipes, cables, posters, and a few crates along the range.
- The stats and quests boards hang on the new steel. Two bookshelves, a plant and a sofa moved a little to clear it.

## 0.43.3 (Packed bag)
On the web and Steam. No net version change (old games still work).
- **A new PvP player starts with a medkit and 30 Stinger rounds in the backpack** (owner), the same as a new PvE player.
  Accounts that already exist don't change.

## 0.43.2 (Closer range)
The owner (2026-12-30): "RELEASE IT". **Net version 82** (the server judges gun damage): the website and the server change together.

**The Arclight loses damage with distance now** (the owner, 2026-12-30: "Can we add some more damage falloff to the arc light? The damage falloff is currently almost non-existent."):
- **Full damage (88) to 40 m, 75 at 70 m, 62 from 100 m on.** It was full to 80 m and still 75 at 200 m. Three in four sightlines on Riptide and the
  Park are under 80 m, and Frontlines shows nobody past 100 m, so the old drop was hardly ever felt.
- **What you notice:** a headshot goes through an Old Helmet to about 73 m (was any range), Heavy Armor takes three to the body from about 67 m (was 185) and
  Assault Armor from about 44 m (was 94).
- **The same at any range:** two to the body with no armor or Light Armor, one to a bare head, two through a Combat or Assault Helmet.
- It still kills quicker than the Lancer at every range. The Talon needs one shot fewer against Heavy Armor between about 67 and 143 m.
- Volt's own shots are unchanged. Net version 82: older copies have to update before they can play online.

## 0.43.1 (No more flashbangs)
The owner (2026-12-30): "GOGO FIX IT" (the grenades), then "Use 240 and 320" (the bosses) and "reduce the knockback
from like getting hit by like 50%", and more on Dec 30 ("Wait for everything": one update, one server restart). **Net version 81** (the DMRs' damage is
judged by the server): the website and the server change together, and older copies have to update before they can play online.

**Firefox no longer freezes while the raid's files load, and a ping of 10,000 is gone** (a playtester on Firefox: "his game is super laggy and
it's freezing" and "he gets like 10,000 ping"; the owner: "can we make ppls ping better"):
- **Why Firefox froze:** a browser has to build every shader once. Chrome, Edge, Brave and Opera do it in the background; Firefox can't, so each of the
  raid's shaders stopped the whole game while you walked round the hideout, and each was built in four versions where one or two do.
- **Now the game never waits for one there.** Firefox builds about half as many while you load in, and the raid's only while you stand still or behind START RAID's
  loading screen. As Firefox, with a stand-in graphics card taking 0.15 s a shader: 20 freezes (up to 3.6 s) in the first 20 seconds in
  the hideout, now none; walking after 14-16 s instead of 25, and an online raid playing 30 s after START RAID instead of over a minute.
  Other browsers build shaders as before.
- **The 10,000 ping was two mistakes of ours.** A freeze of your own game counted as ping. And on a slow connection the server kept sending 20 updates a second
  whether they fit or not, so they queued up and everything came later and later: at 20 kB/s 21,600 ms after 44 seconds, now about 1,000 at worst.
- **Everyone:** updates about enemies are a third of the size, the server answers a little sooner, and things said only once (a door, a dropped
  bag) can't get lost any more when your game stands still for a second. With 1% of the data lost on the way, spikes stay near 100 ms instead of 167.
- A steady ping changes little: from Calgary about 75 of the 90 to 100 ms is the distance to the server in the eastern US.
- F3 in a raid also shows your ping and how long the server's own work takes; F3 in the hideout says "one at a time" where shaders can't build in the background.

**Snipers on the Park**: the owner: "turn some of the AIs on the park into snipers? I think there should be at least 5", then "make sure they have
like randomized paths and are not easy to snipe down them selves by being on edge, if they are on edge they are scouting and have purpose
then fall back if needed".
- **Five of the Park's scavs are snipers now,** every raid, there from the start. Same rifle and health as Frontlines' snipers: one 35-damage
  shot every 3 to 4 seconds after lining it up for over a second, a scope that glints when it looks your way, 100 health.
- **They move about.** Each has a whole roof, deck or hotel floor to itself. It rests out of sight, goes to a random lookout, looks the park over for
  4 to 6 seconds and drops back to another rest: about a fifth of its time at the edge. A noise takes it to the lookout that faces it.
- **In a fight** it steps up, never stands still, takes a shot or two and falls back out of your sight, then comes up somewhere else. Hit, it fires
  back at most once first; badly hurt it goes at once and stays down longer. You have it in view about 4 seconds at a time.
- **Eight places, five used each raid:** the Lift Hill, the Sky Wheel's tower, the clock tower's balcony, the slide tower, two floors of the hotel, the
  Haunted House's roof and the Coaster Station's platform. You can get up to every one. None is on Volt's tower.
- **The raid has as many enemies as before:** 18 scavs and 5 snipers instead of 23 scavs (the two that wandered the whole map and three that came
  later), so 22 enemies are there at 0:00 instead of 19. Raiders, Volt and his people are unchanged, and the rest still keep inside.
- For the first minute they keep off any lookout that sees where you start. "Kill 2 snipers" jobs can be done here now.
- Other maps' snipers are unchanged. Online raids need the server restarted.

**AI PMCs go their own way**: "Can you randomize the AI loop path? I feel like every single time I see someone on front lines, the loot in the
waterfall is taken":
- **Why it was always taken:** a raid's 5 AI PMCs start at most of the map's 8 starts, and the one at the west edge had a single route, with the
  waterfall's room as its first stop. It was emptied in 45 of 45 test raids, half of them within 42 seconds.
- **Every AI PMC now makes a route of its own** from the drawn paths: at each point it goes on along any path from there, either way round, and it
  walks past some places. It still only walks where the drawn paths go. On all three maps; Bloxov himself already roamed.
- **1 in 5 AI PMCs knows about the waterfall's room;** the rest walk past. Emptied in 5 of 45 test raids.
- 13 new paths on Frontlines, 5 on Riptide and 5 in the Park join the routes to each other and give every start more than one way out.
- Two AI PMCs from the same start make the same first three stops 10% of the time on Frontlines (34% before).
- They open about 17% fewer containers a raid there (19.7, was 23.7). You meet as many of them as before, and it costs the server nothing.

**The Frontlines waterfall looks like one, and hides its room** ("the waterfall still looks so bad. Like that, it's not hidden"):
- It was a flat, see-through sheet no wider than the doorway behind it. Now the water runs over the rock, parts round it and falls in a wide curtain, with foam on the pool
  and spray at its foot.
- The curtain wraps round to the cliff on both sides, so the doorway can't be seen from the front or the side, on any graphics setting. You still walk straight through it.
- **Enemies can't see through it either** ("Block their view too"): not in, not out. Shots still go through, and an enemy who saw you go in comes after you.
- The room, its safes and the way in are the same.

**The Talon and the Arclight are DMRs** ("make the talent a DMR", "make the arclight a dmr type sniper too"; on the Arclight, "i want it to be the best weapon in the game but
this is kinda insane"; damage no more than 5-10% down). No bolt to work: one shot per click. The Lancer stays the bolt-action.
- **Arclight:** damage 95 -> 88, 48 -> 55 shots a minute, 6 -> 5 rounds (extended mag 9 -> 7, drum 12 -> 10), reload 2.3 -> 3.2 s. One headshot still kills through an
  Old Helmet at any range; through a Combat Helmet it now takes two (head 2.3x -> 1.8x).
- **Talon:** damage 90 -> 83, 44 -> 50 shots a minute, 5 rounds (extended mag 8 -> 7), reload 2.3 -> 3.0 s. One headshot kills with no helmet; any helmet takes two (1.92x -> 1.55x).
- Three kills in a row with the Arclight take 7.9 s on the body (was 6.3) and 7.9 s on heads in Combat Helmets (was 2.5).
- The Arclight loads a new magazine now, like the Talon, instead of pushing rounds in from the top.
- Volt still always drops the Arclight, and his own shots are unchanged.

**Riptide starts calmer**: the owner: "can we make it more spread out, 27 at the beginning is too much i think", "~21 enemies is good and make sure
they spawn like near players still when they do (but still spread across the map to an extent and randomized)", "or maybe if not randomized please
research the best system for this":
- **21 enemies at the start instead of 27,** and still 34 in all. One Deckhand less at the Landing, its south end, the bow deck and the hold, one Exion
  Trooper less in the tower and in the lab. The three bosses, their guards and the sniper are as before.
- **13 come in later instead of 7:** 8 Deckhands, one every 65 to 85 seconds, and 5 Troopers at 2:30, 4:30, 6:30, 8:30 and 10:30.
- **They come in near a player now,** the way Left 4 Dead, Warframe and Helldivers 2 do it. The game takes the player who has had the fewest so far (players
  close together count as one), scores the hidden places round them and draws one of the best five. It used to be a random part of the map:
  half came in over 228 m away, and 6 in 10 were never met.
- **Distance is now how far they have to walk.** At least 40 m to walk to any player, and on another deck at least 25 m straight as well, so nobody
  appears right above or below you. Never in sight, nor where you could see them a step or two on, nor in a room you were in during the last minute.
- 200 places to come in at instead of 38, all over the map. Troopers still stay on the ship.
- In a fight, the next one waits up to 20 seconds (a Trooper up to a minute) for a calmer moment.
- Other maps are unchanged. Online raids need the server restarted.

**Riptide is out at sea now** ("make the water in Riptide look more like an ocean", "maybe the void on like the end of the map should be extended into
more water"):
- The water was one flat blue sheet. Now it's dark storm sea with rolling waves, whitecaps on the crests, and foam where it washes against the quay, the ship,
  the barges and the pier.
- It no longer ends at the map's edge: it runs out to the horizon on every side, the land side too. The gray wall round the water is gone.
- A line of buoys marks how far out you can swim, in the same place as the wall was.
- Looks only: swimming, the ladders, the ways onto the ship and what the AI does are the same.

**Sell what's in a Ming box right there** ("on the boxes, when you open them, can you give an option to like take ... but then also sell?"):
- **SELL, with its price, next to TAKE IT.** It sells that very item for what the trader who buys it pays: guns and gear 60% of their worth, valuables all of it.
  Something like it already in your stash is never touched (a worn gun of the same kind stays; one bolt comes off the pile, not the pile).
- **You can't sell by accident:** SELL starts working half a second after it comes up, and Space, Enter and Escape still take the item.
- The same in PvP, once the server's stash with the item in it has arrived. No server change.

**Paste your username and password, and a Remember me tick you can see** ("Allow players to copy paste their username and passwords when logging in. Also make
sure that like remember me tick is like actually like visible when people press it."):
- **Pasting works the first time in the browser.** Ctrl+V (Cmd+V on a Mac) did nothing the first time and then pasted what you'd copied BEFORE, so your username
  could end up in the hidden password box. Right click > Paste is fixed too. The same for the other text boxes in the hideout, like a friend's party code.
- **A PASTE button beside each sign-in box on touch screens.**
- Spaces and line breaks picked up at the ends of a copy are left out, and a paste too long for the box says so instead of being cut short.
- **Remember me:** a bigger box, yellow with a black tick when it's on, empty with a light edge when it's off. "I saved it" on the recovery code page looks the same.
- A hidden password still can't be copied out of its box.

**Riptide's alarm is half as loud up close** ("lower the alarm on Riptide, like the noise of it for the actual user by 50%"): 10 dB quieter within 15 m of a
klaxon, which the ear takes as half. Past that it eases back, and from 70 m on it is as loud as before, so people across the map still hear it. All three
switches (sub bay, lifeboat, pilot boat). The AI come to it from as far as they did. The Park's monorail alarm is unchanged.

**Volt and Raijin have less health.** Volt 240 (360 before), Raijin 320 (400). Raijin still has the most of any boss; Volt now has a little less than Bon's 250.
Their armor, damage and heals are the same.

**Half the knockback when you're hit.** The push, the kick to your aim and the camera shake are each half of what they were, from shots, blasts and melee hits.
Damage is the same, and so is how much a hit loosens your next shots and how long a melee hit stops you aiming. AI are pushed as before.

**Grenades no longer light up the whole screen** ("when grenades explode theres like a flashbang like visual bug", "a weird texture bug on the whole screen",
"a split second thing"):
- A blast was the only real light in a raid, and it shone through walls: every wall, floor and ceiling near it, and in the next room, jumped
  bright at once for a third of a second. Now the flash is at the blast itself: a white-hot middle, a glow round it and on the ground, stopped by walls.
- **The first grenade no longer stops the game.** The game had to build new shaders for everything that light touched (the same fault muzzle flashes had until 0.17.8).
- Pieces flying right past your eyes break up instead of covering the screen.
- Looks only: a grenade's damage, range, shake, sound and what AI hear are the same.
- Tests: a blast flashes without a real light, and its flash is gone a moment later.

## 0.43.0 (Heads up)
The owner (2026-12-30): "we should make this update a 0.43 update". Everything asked for on 2026-12-29 and 30, in one update with
one server restart. Net version unchanged (80): older copies can still join. The server runs the AI, so online raids need the server restarted; solo raids have it in the game itself.

**Volt**, "just missing too many sniper shots from far away", and "his secondary is just insane rn, so make sure he always
drops the jolt and is actually using the jolt":
- **His rifle shots no longer count as rushed.** An AI's first shot after it catches sight of you again lands 30% less often.
  Volt runs to another lookout after every shot, so that was nearly all of his (921 of 928 measured), though he aims a full
  second first. At 100 m he hits someone standing 57% of the time (35% before), sprinting 31% (17%). He is deadlier from far
  away for it: trading shots in the open you last about 22 s (29 before), peeking 31 s (41 before).
- **His Jolt fires once every 0.65 s, as it was meant to.** It fired every 0.33 s: walking away from you he counted the wait
  between shots twice. It also never ran dry. Now it holds six, then he reloads for 2.5 s like every AI (you see and hear it),
  and it loses damage with distance like yours. 30 a hit and his aim are unchanged. Up close he does about 31 damage a second
  to someone standing (81 before); in Light Armor you last about 4.3 s (1.8 before).
- **He always drops the Jolt** (it was half the time), with its ammo, as he does the Arclight and the Storm Cell.
- His guards, spotters and troops are no different here.

**Every enemy reacts to being shot**: "the AI should have a reaction to be getting shot no matter the distance", and "orbit was
walking up a ramp while getting shot at and he just wasnt shooting back":
- **Every hit shows, at once and at any distance:** the body snaps away from the shot, whichever side it came from (it only ever
  tipped backward), like other players' do. Hit on the move, an enemy also breaks its stride for a moment.
- **Then it does something that suits who it is.** Scavs and deckhands duck or bolt for cover. Raiders, Troopers and guards
  drop to a knee or step aside and shoot back. AI PMCs crouch or sidestep while firing, and zigzag when they run. Snipers drop to
  a knee and keep aiming. Bosses never duck: they turn on you. Volt keeps his own ways and only gets the jolt.
- **Orbit on the ramp.** Coming at you by a way that starts off away from you, an enemy walked it with its back to you and its fire
  held, however often you hit it. And one that had come too far from its area walked home without a glance. Both now turn,
  stand and fight; the second goes no farther from home for it.
- **Someone it can't see** gives away the direction, not the spot. Some fire a burst back that way. In the Frontlines fog nothing
  changes about how far they see (70 m) or what they know past that.
- **A fast gun can't hold anyone helpless:** one stumble in 1.6 s and one answer in 2.2 to 3.4 s; in between, only the jolt.
- Measured with 1,300 test hits before and after (13 things it could be doing, 10 to 100 m, all three maps): 97% are answered within
  0.6 s with something you can make out from far off (81% before). Orbit, under fire on Riptide's ramps, spent 36% of the time not
  shooting back; now 4%. Against a scripted player (110 to 160 fights with each kind) most fights are as hard as before, within the
  spread of the test; Orbit wins 32% (23% before).
- For tests: `tests/hit_react_report.gd` (what every kind does when hit, by distance and by what it was doing), smoke section
  `hit_answers`.

**AI PMCs against scavs**: "AI Pmc should never lose to scavs, i see them losing all the time". Only AI PMCs change, and only
against scavs (and deckhands, Riptide's):
- **Why they lost:** every hit from a scav spoiled their aim for 0.8 s. One scav rarely managed it; two or three kept it up all
  the time, while the AI PMC stood in the open trading shots and reloading.
- **A scav's hit no longer throws off their aim** or holds up their next shot. A player's, Raider's or boss's still does.
- **They wait 0.25 s between bursts at a scav** (0.5 to 0.75 s before), never firing faster than a player with that gun could.
- Test fights on all three maps, AI PMC killed: by one scav 5% -> 0% (0 of 165), by two 30% -> 8%, by three 46% -> 30%, by four
  54% -> 41%.
- Unchanged: scavs, Raiders, snipers and bosses, and the health and damage of AI PMCs. (Their aim and pace: next.)
- For tests: `tests/pmc_vs_scavs.gd`. The smoke test's raid clock is refilled between sections (its 10 minutes had run out).

**AI PMC difficulty**: "ai pmc difficulty should range from a bit better to scav to somewhat better than a raider, with the best being
bloxov by a longshot":
- **An AI PMC's gear now shows how good it is.** They all shot exactly like a Raider; only armor and heals differed. Basic gear: a little
  slower and less accurate. Medium gear: a steadier shot than a Raider. Best gear: steadier still, with quicker reactions and shorter pauses.
  Health, damage and speed are unchanged, and no hidden damage help was added.
- **Bloxov is the best of them by far:** he aims better, reacts faster and stays steady when hit.
- How often they beat a scripted player (30% of its shots hit, 138 to 238 fights each): basic gear 36% -> 28%, medium 40% -> 49%, best 46% -> 60%,
  Bloxov 47% -> 81%. For comparison, a scav 7% and a Raider 43%, both unchanged.
- For tests: `tests/boss_duel.gd` takes `foe=pmc_ai tier=light` (or kitted, geared) and `alert=1`.

**Frontlines' fog is a soft haze now**: the owner: the fog is "too thick and dense and just ruins the atmosphere of the map and makes it
hard to track where u are". From three looks they picked the soft haze.
- **You can make out the whole map** as outlines through it: the hills, the forest and the buildings on the far side, and the clouds. It
  takes on the sun's colour toward the sun.
- **Nobody sees farther than before.** Players are drawn to 100 m and enemies see 70 m, on every graphics setting and through scopes.
- **It draws less than the old fog did**, though you see more: on High about 10% fewer pieces and 30% less detail on average (22% fewer
  pieces in the busiest view), on Low 3% and 27%. The far side of the map is drawn as a few joined pieces, the land and fence round it
  aren't drawn whole any more, and shut loot boxes and doors are one piece from 14 m on. That last part makes Riptide and the Park about
  10% lighter too. On Low and Medium, boxes and doors inside buildings stop being drawn sooner (26 and 32 m, was 40).
- New loading picture for Frontlines. No net version change.

**Metal ladders**: "make some ladders metal where it makes sense and then have the J hook at the top where it makes sense like
to roofs". Looks only: no ladder moved, climbing is the same, and nothing new stops people or shots.
- **81 of the 86 ladders are metal.** All 56 on Riptide and 15 in the park are worn grey steel, and the park's 10 pool ladders are
  clean white steel. The barn's, the cabin's and the three on the lake's wooden jetties stay wood.
- **70 have hooked tops,** like real roof ladders: the rails go on up a metre, spread a little, curve over and come down on the
  roof, deck or poolside, so you walk out between them. Worn yellow on the steel ones, so you can see where a ladder is from the
  ground. The 11 metal ladders that come up through a hole in a floor or roof keep a plain top.
- Each is still one piece to draw. `tools/ladder_audit.gd` now checks that every hook stands on the floor with nothing in its way.

**New gun models**: the owner: "maybe upgrade the gun models a bit", the Hound first, then "Do the other guns too". Looks only: every gun
shoots, sounds and handles the same.
- **All 13 guns have finer models:** same shape, sights, grip and magazine, with real edges, screws and slots, worn paint and metal that
  catches the light. Attachments sit where they did.
- Each is 414 to 1,282 triangles, in one draw instead of 5 to 13. `art_source/scripts/gun_kit/` makes them (`hound.py`, and `guns.py` for the
  other 12); `make_gun.py` now makes only the attachments and the shapes the skins are built on.
- The 12 skins (four each for the Hound, the Wasp and the Lancer) are models of their own and keep the old shape for now.

**Tips for new players**: "I see new players and they just don't know what to do." The tutorial stays as it is.
- **Tips say what to press when you need it.** Low health: "Low health! Press 3 to use your Bandage", with your own key and what
  you really carry. Also: an empty gun, no rounds left, nothing to heal with, a full bag, better armor in front of you, a closed
  extract, a teammate down. 29 for raids (there were 11).
- **And after the raid:** 19 in the hideout and the menus: putting loot in the stash, selling, repairing, handing in, spending a point,
  the free kit, and one line on what each screen is for the first time you open it.
- **They come back until you've got it.** A tip that matters can show a few times; do what it says once and it's gone for good. One
  at a time, and only the urgent ones while you're being shot at.
- **Show tips turns them all off,** first in OPTIONS and in the pause menu. The first few tips say so, and in the menus have the button.
- **The button guide has one more stop,** at the end: what a tip looks like, and TURN TIPS OFF.
- **On for new players:** everyone new, and anyone with 10 raids or fewer. Regulars don't suddenly get them; off stays off.
- Store rules: nothing new is sent anywhere. Which tips you've had is saved with your profile on your own device.

**Far gunfire sounds like guns, and you can tell which side it's on** (the owner: far shooting "sounds like explosions ... it needs to be more
like gunshots", and you need "to be able to tell where ... it's coming from"):
- **The boom is gone.** Past 45 m every shot of every gun also played one shared deep boom, louder than the gun itself, so a fight
  across the map was a row of the same explosion. Each gun was also cut to its lowest notes out there.
- **Every gun has its own far shot now:** the Hound a hard crack with a chest behind it, the Reaper tighter and brighter, the Wasp a dry tap,
  the Stinger a hollow pop, the Mauler a wide low clap, the Lancer a crack and then a thump. Guns of the same type share it at their own pitch.
  Behind a building it's duller and softer, and duller again from behind you.
- **Left and right are plainer:** far shots come from further round to their side, and there's a crack in them to place.
- **The war is still there,** under the shots: a burst leaves a soft echo between the buildings, and the far-off rumbles swell in instead
  of thumping and wait while someone's shooting far off.
- Heard from as far as before, never more than four at once, and about as loud; at 50 to 70 m, where shots used to drop away, they stand out
  more. Nothing changes within 45 m, for your own gun or for what the AI hears.

**Guns' stat bars show what an attachment does**: a playtester: "if I hover over an attachment the stats of the gun disappear." The
owner: keep them, with "a little green bar for plus when the attachment helps something" and red for what it costs. Only what's
shown changes: no gun or attachment number does.
- **Pointing at an attachment keeps a gun's stats up and shows what it would change:** green and "+18%" for better, red and "-10%" for
  worse. Plus always means better for you, also where less is better (kick, reload, noise). The title says which gun: the one you last
  pointed at, else the one in your hands, else one you carry, have in the stash or are looting.
- **If that slot is taken, you see the difference** from what's on it. Pointing at one that's on a gun shows what taking it off changes,
  and after it goes on or comes off, what changed stays up a moment. Dragging one over a gun shows it on that gun, as do "Attach to" and
  "Remove" in the right-click menu. If it fits nothing you have, it says so.
- **Seven bars, no wider than the inventory above them:** damage, range, accuracy, control, aim speed (was "handling"), mag and reload.
  Accuracy, mag and reload are new: mags changed nothing on the old six. The owner found ten too many, so quiet and fire rate went
  (the rpm is still in the line above). Zoom and noise are words beside the title: "+94% zoom", "+50% quiet".
- **Wear is its own colour** (brown, "WORN") on ACCURACY, so it never looks like an attachment's fault. It hardly showed before.
- The same at the traders, on bodies in a raid, and by touch, with bigger bars on phones.

**Real squads start well apart**, on every map: "make sure they're far enough apart from each other" (Riptide's player spawns),
"make sure game picks them properly":
- **The spots were fine, the picking wasn't.** Riptide's 8 starts are all 102 m or more apart and none can see another, but squads
  were dealt random ones: two squads could get neighbours on an empty map (under 150 m apart in a third of raids).
- **Now the server spreads them out.** On Riptide two squads start 289 m apart on average (215 before) and never under 221 m (102
  before); three squads 227 m (143) and never under 206 m. Frontlines and the Park gain as much. With 5 or 6 squads the 8
  starts are nearly full, so there is less to gain.
- **Still a surprise:** every start stays in use, and there's always more than one way a raid can begin.
- No spawn point moved. A duo still starts side by side. Online only (solo raids have one squad).

**Quicker start in the browser**: a playtester (2026-12-30, Opera, a fast computer): "When I launch the game on my browser, it lags
and dies until i opened my inventory and it went back to normal."
- **The hideout draws less.** The menu's four character pictures (yours, CHARACTERS, the truck, Ming's box) were drawn again every frame
  behind the hideout, menu open or not. Now only while you can see them. Without a graphics chip a frame takes half as long.
- **The MENU hint and the tutorial's arrow** are redrawn only when they change, not every frame.
- **First visits load quicker (web engine).** The last 26 shaders that were waited for one by one before the hideout shows are built side
  by side. Everyone downloads the engine (7 MB) once more.
- **F3 in the hideout** shows the browser, the graphics chip, the load times and the longest freezes, for a screenshot. Nothing is sent.

## 0.42.5 (Evened out)
The owner (2026-12-29) on two character skills: KORR's Hip Fire is "too much", "make it ~20% fully maxed", and "nerf VEGA
too". No net version change. Points already spent stay where they are.
- **KORR's Hip Fire is weaker:** 8% less hip-fire spread at level 20 (was 20%), 20% with all 12 points (was 32%). A point is
  still worth 1%.
- **VEGA's Move Speed is weaker:** 6% at level 20 (was 8%), 12% with all 12 points (was 20%). A point is worth 0.5% on this
  skill (`Characters.UPSIDE_STEPS`); every other skill keeps 1%.
- AI PMCs playing as KORR or VEGA change with them: a little less accurate up close, a little slower.

## 0.42.4 (Body bags)
The owner (2026-12-28): a friend on 0.41.111 was killed by a player on 0.42.2, and "he went to look for his body bag and there was
nothing there". **Net version 80**, so copies older than this one have to update before they can play online.
- **Players killed in a PvP raid leave their body bag again**, with their gear, their backpack and their dog tag. It wasn't the two
  versions: since 0.40.49 nobody signed in left one when they were killed. Their game says what the secure pocket keeps just
  before it sends the body, and the server took nothing more from them after that. It now takes that one body, without the
  things they keep, so nothing can be kept and looted too. The fix is on the server.
- A test now plays a real death: a signed-in player in the raid scene, shot by another.

## 0.42.2 (Loose ends)
The owner (2026-12-26): "make sure anything else u forgot to do that i said is done". Looks only; no net version change.
- **The new house doors are on the Motel and the church toilets too,** which still had the old orange ones: chipped green on
  the Motel, dark oak in the church.
- **Volt's troops and guards keep their details from far away.** Their model was added after the fix for faces going blank at
  a distance (0.40.25) and missed it, so pouches and other small parts dropped off past a few metres. The smoke test now
  checks every character model.

## 0.42.1 (Lights on)
On the web and Steam. No net version change.
- **Boss guards leave their bags.** Bon's, Raijin's, Ace's and Orbit's guards dropped the plain loot bag: they go by their
  boss's name ("Raijin's Guard"), which wasn't in the list of who leaves which bag. Riptide's guards now leave the guard
  bag, Bon's the Raider bag. A test now spawns every boss's guards' names on all three maps.
- **Lamps in the Drop Tower** (owner: the rooms inside were too dark): wall lamps in every room of the park's tower, with a
  warm glow. The light is baked into the model, so there are no real lights to draw: a few more triangles, no more draw calls.

## 0.42.0 (Loading screen)
For the Steam version only; the website and phones are unchanged. No net version change.
- **The game opens on a loading screen**: the name and a bar with a percentage, nothing to press, until the hideout and
  the graphics for raids are ready. Then PvE / PvP, PLAY, OPTIONS and the rest come up. This replaces the small
  "RAID GETTING READY" line in the corner. It shows once each time you start the game.

## 0.41.111 (Age check)
For the phone apps only; nothing changes on the web or Steam. No net version change. Rules: `docs/STORE_RULES.md`, "Age checks".
- **The phone apps ask the store for the player's age range** (`scripts/age_check.gd`), which US states and Brazil want before
  Bloxov can be offered there. It's never saved or sent anywhere.
- **Under 13s play solo raids only**: no account, online raids or gems. Everyone else plays as before.

## 0.41.110 (Room between them)
The owner (2026-12-26): "make sure even when u get swarmed they are like somewhat separated when swarming, they arent just like
fully together". How many come, their aim, damage and push turns are unchanged. The server runs the AI, so no net version change.
- **Coming over:** friends called to the same noise or fight each head for a spot of their own, 4-8 m round it, instead of all
  within 3 m of it (`_spot_near`), and one right behind another on the way hangs back (`_file_in`).
- **In the fight:** out in the open they drift apart until they're 5 m from each other (`_separation`), sidestep away from a
  friend, and take cover of their own a little farther off rather than next to a friend (`_crowded`).
- Measured over 144 staged swarms before and 120 after (four scavs or Raiders against one player, all three maps): the time an
  enemy in the fight has another within 3 m of it went from 21% to 12%, and shoulder to shoulder (1.5 m) from 6% to 3%.
  Damage to the player (1237 and 1214 a swarm), how many reach you and how fast are the same.

## 0.41.109 (Paid back)
The owner (2026-12-26): what happens when somebody gets a refund for gems they already spent. One rule for every store. Nothing changes
for players until gems are on sale. No net version change; it changes the accounts part, so the server restarts once.
- **A refund locks what the gems bought**: skins, gun skins and pets, the newest first, only as many as it takes to cover the gems owed.
  A locked look comes off, for others and on the player's own device.
- **The shop says so**: the card reads LOCKED and "900 GEMS OWED" and leads to GET GEMS, which says why.
- **The next gems pay it off first**, then everything unlocks and goes back on by itself.
- **The paid pass's rewards wait** while gems are owed. The free ones don't, and stash space is never touched, so nobody loses gear.

## 0.41.108 (Rubble and brick)
The owner (2026-12-26): the brick ruins on Frontlines are "too square", their brick "a little weird", and the "gray fuzzy texture"
and the debris round the houses look "so off compared to everything". They picked look C of four. **Net version 79** (hitboxes changed).
- **All 37 ruins have their own broken shape:** high at the corner that still holds, stepping down brick by brick to a ragged end.
  Each has its own tone, damp foot and soot; some keep old plaster or a boarded-up window (solid: nothing shoots through it).
- **Rubble is real broken brick and stone:** heaps, fallen blocks and loose bricks instead of gray boxes, at the ruins and the 20 rubble piles.
- **The gray fuzz is gone everywhere on Frontlines** (`rubble_core` repainted), and three stone houses' debris now breaks into stone.
  The brick is repainted too: mixed firings, softer mortar.
- Hitboxes follow the new shapes. Ruins stay where they were. Measured at the ruins: about 4% fewer shots blocked at standing height, 3% crouched.
- Same draw calls (within 3) and triangles (within 1%) in the views measured.

## 0.41.107 (Not for sale)
For store reasons (`docs/STORE_RULES.md`, "The owner's store decisions"). The owner (2026-12-26): nothing is sold on Google Play, and
Bloxov isn't offered in the EEA or the UK there, or in the EU on the App Store, so that no store page shows a home address or phone.
The web, Steam and iPhone keep selling as before. No net version change.
- **The Android app has no GET GEMS tab**, and can't be sent to it from anywhere else in the game (`PhoneStore.sells_here`).
- **Everything that costs gems is hidden on Android** (the owner's pick): gem-priced skins, guns and pets, the STASH SPACE tab, the
  paid pass and its track, and the gem count. The free pass and everything bought with money stay.
- **Phone players are told their account is separate** (`PhoneApp.separate_note`): in the app and in a phone's browser, when making an
  account, on GET GEMS, on the purchase card and on the test card. Accounts, progress and purchases don't carry over.
- **Google's upload file is built without Google's purchase part**, and GitHub's check now fails if it's ever in there.
- The phone apps' build number has room for update 100 and up (`tools/build_phone.sh`): 0.41.107 is build 41107.
- The "help test the Android app" card (still hidden) says where the test isn't open.

## 0.41.106 (Hands free)
The owner (2026-12-26): "get rid of the click to look around feature completely" on Steam, "minimize it as much as possible in
the browser", and on Escape opening the stash: "a big no-no", it should be "like options, quit the game". No net version change.
- **No more clicking to look around.** On a computer the game takes the mouse by itself: walking into the hideout, starting a raid,
  closing a menu, coming back from another window. A raid starts when its loading screen is gone, with no PLAY to press.
- **In a browser** any key or click does it, and closing a menu usually needs neither. The message only shows if the browser
  still hasn't given the mouse and nothing was pressed.
- **Escape in the hideout opens a game menu:** RESUME, OPTIONS, MAIN MENU, QUIT GAME. Escape again closes it. In a browser it has
  RESUME and OPTIONS (there's no main screen there, and a page can't close itself). The stash stays on Tab.
- **Escape closes what's open first:** the stash and the shooting range's gun list too, which ignored it before.
- MAIN MENU and QUIT GAME save first, and leave the online server.

## 0.41.105 (Elbow room)
The owner (2026-12-26): "spread out the enemies a little bit more ... especially in the city ... it just feels like they're always
grouped up together". Same number of enemies, same strength, same fighting; only where they start and patrol. The server picks
the spots, so no net version change.
- **Why they bunched up:** each one took a random free spot, often the room next to another's, and the city's four scavs all
  shared one big patrol area with the same loot in it.
- **All maps:** an enemy now comes in at least 35 m from every other one when a spot allows it, otherwise at the spot with the
  most room (`EnemySpawner.SPREAD`). Later arrivals share out over the areas (`_pull`) instead of piling into one by luck.
- **Frontlines:** the city is split into three scav areas, the bank and the police station have a Raider each, and two of the
  city's enemies start elsewhere: a scav at the church and a Raider at the depot. The woods are two areas (`AI_ZONE_PARTS` in the generator).
- **Riptide:** the shore is three areas and the ship's deck two, with the same totals.
- **The Park:** fewer later scavs in the Prize Shop and the Haunted House, more where there are several buildings, and some at the
  east lawn's two huts, which nobody used to hold. Volt and his people are as they were.
- Measured over six raids a map: within 20 m of another group on Frontlines, 35% before and 0% now at the start, 45% and 29% after
  four minutes; in the city 57% and 21% after four minutes.

## 0.41.104 (In step)
The owner (2026-12-26): the footsteps made it sound "like you're running so fast", and didn't match the gun moving.
No net version change. How fast you move is unchanged.
- **One rhythm.** Your own footstep, the gun or fists swinging and the camera's small dip now run on the same step, and the
  step sounds as the gun reaches the bottom of its swing. Before, the sound ran about twice as fast as the gun.
- **The pace in between.** Steps a second: walking 2.1 to 1.6, sprinting 2.7 to 2.2, crouched 2.0 to 1.4. The gun's swing
  is quicker than before to meet them. The hideout uses the same pace.
- What other players and the AI hear (how often and how far) is unchanged.

## 0.41.103 (Wind in the trees)
The owner (2026-12-26): the wind "sounds like an ocean", then picked wind in the trees from three takes and asked for it
to be quiet. Sound only, no net version change.
- **New raid wind** on every map, cut from real recordings of wind in trees: leaves rustling, with gusts that come and
  go unevenly. It replaces the computer noise that swelled on a steady beat like surf.
- **Quieter:** 5 dB under the old wind. The Ambience slider still changes it.

## 0.41.101 (Green meadow)
The owner (2026-12-26), on Frontlines' grass and dirt: "they're like throwing me off"; picked B, "green meadow", from three looks
rendered in the map. Looks only: no net version change, nothing moved.
- **New grass, earth, mud, ash and gravel** (`art_source/scripts/make_ground.py`): soft clumps with small blades and pebbles instead of
  random single squares, in tiles twice as big (4 m). The grass drifts from cool to warm green over the map.
- **Dirt paths have ragged edges** with grass reaching over them, instead of a straight band, and are less orange (`ground.gdshader`).
- **Tufts match the ground they stand on** (they were brown on green) and grow in small clumps (`scripts/grass_tufts.gd`).
- **Fixed: fine stripes on sunlit ground, on every map.** The sun's shadows were catching on the ground itself (`main.tscn`,
  the Sun's `shadow_normal_bias` 2 -> 4).
- Same draw calls, about 0.4% more triangles in the views measured.

## 0.41.96 (Front door)
The owner (2026-12-26): Google's test of bloxov.com works now, but the picture was mostly a red box saying the game didn't load.
The website only; the game itself is unchanged. No net version change.
- **When the game can't start, the page looks like a welcome, not a crash:** a small card says what it's waiting for, with a
  TRY AGAIN button. Google sees the same card as players, because it isn't sent the game's files.
- A browser without WebGL gets the same card with what to change. The painted title no longer shows through behind it.

## 0.41.95 (Me and my shadow)
The owner (2026-12-26): "give the player a shadow as well". Looks only. No net version change.
- **You cast a shadow in raids** (`scripts/own_shadow.gd`): your character with its armor, helmet, backpack and the gun you hold,
  doing what you do (crouching, prone, leaning, running, reloading, healing). Its feet land with your own steps.
- Other players could already see your shadow; now you can too. Low graphics has no sun shadows, so none there.
- It doesn't darken your own gun and hands when the sun is behind you (`assets/own_shadow.gdshader`).
- Cost, measured at one sunny spot on each map: 11 or 12 more draw calls on top of about 240 to 300, and 0.2 ms or less of work a frame.
- The free camera no longer plays your going-down and getting-up sounds twice.

## 0.41.93 (Steam Wallet)
The owner (2026-12-26): gems are on sale on Steam at launch. This is the buying part, built and **switched off** until Bloxov's own
Steam app exists and it has been tried there. Nothing players see changed. No net version change (one new thing to ask the server,
which only the Steam version does).
- **Gems through Steam** (`scripts/steam_store.gd`): press a pack, Steam asks in its own window, and our card says when the gems are in.
  The packs and prices are the ones the shop already shows.
- **The server opens and finishes every order** (`server/src/purchases.js`, migration 0006). One you agreed to is finished even if the
  game closes right after, and each gives its gems once. Refunds and disputes take the gems back, as on phones.
- **Switched on from the server** (`STEAM_GEMS`): off, test (Steam's sandbox, test accounts only) or on, without a new version.
- What the phone and Steam stores share is now in `scripts/gem_store.gd`.

## 0.41.92 (Hold still)
The owner (2026-12-26): Google's test of bloxov.com still said "Something went wrong" after 0.41.89. The website only; the game
itself is unchanged. No net version change.
- **The home page no longer reloads itself while Google reads it.** The page checks for a newer version and reloads to get it.
  Google keeps old copies of small files for weeks, so its copy of that check could always say "out of date".
- **Crawlers are told to leave the game's files alone** (`robots.txt`): the packs, the engine and the version file.
- When the game's files don't arrive, players now read what to do instead of a bare "Failed to fetch".

## 0.41.90 (Duck with Ctrl)
The owner (2026-12-26): "make control the default crouch button" on the Steam version. No net version change.
- **Computer version:** crouch is now **Ctrl** by default (it was C), and RESET KEYS gives Ctrl. Saved settings that still
  had C move to Ctrl once; any other key you picked stays, and you can put C back in OPTIONS.
- **Browser:** still C, because Ctrl + W closes the tab.

## 0.41.89 (Travel light)
The owner (2026-12-26) got "Something went wrong" from Google's Search Console when testing bloxov.com. The website only; the
game itself is unchanged. No net version change.
- **A browser that can't run the game no longer downloads it.** Google's crawler is one: it only gets a message, but the page
  still fetched 20 MB of the game behind it, which is likely too slow for Google's quick test. Players' loading is the same.

## 0.41.88 (Testers wanted)
For the phone release. Google lets a new developer release an app only after 12 people have tested it for 14 days in a row. The
owner (2026-12-26) said yes to asking the game's own players. **Hidden for now:** nobody sees it until the test exists. No net
version change.
- **HELP TEST THE APP** (`scripts/app_test.gd`): a button in the hideout, and one in the menu's list, only for people playing the
  web game in an Android phone's browser. It opens a card that says what the test is, with Google's two pages to join it.
- NOT NOW puts the button away until the game is next opened; once you've opened the join page it stops asking.

## 0.41.87 (In a tab)
The owner (2026-12-26), on a page for people searching for a browser extraction shooter: "If you think it's a good idea, then do
it." The website only; the game itself is unchanged. No net version change.
- **A tenth text page, bloxov.com/browser-extraction-shooter/:** how you get from the page to a raid, what's free, solo and
  online, an honest comparison with Escape from Tarkov and what you need to play. The guide, the FAQ and every page's footer link to it.
- Its sizes (30 MB to get in, 130 MB with all maps) were measured on the live site at 0.41.86; check them when the game grows a lot.

## 0.41.86 (Behind the counter)
The owner (2026-12-26): the phone release is the full game with online raids and gem sales. This is the buying part, built and
**switched off** until both store accounts exist. Nothing players see changed. No net version change.
- **Gems through Apple and Google** (`scripts/phone_store.gd`): the store's own sheet and prices, then our card says when the gems
  are in. A purchase that was paid for but didn't get through is kept and sent again, so paid gems are never lost.
- **The server checks every purchase with the store** (`server/src/purchases.js`, migration 0005): right app, right account, once each.
  Refunded gems are taken back; ones already spent come off the next pack (proposed to the owner).
- **Google's upload file** (`tools/build_phone.sh aab`) with Google's purchase plugin, and our own small App Store part for the
  iPhone app (`tools/ios_store/`). "Phone builds" on GitHub makes both.
- "Download my PvP data" includes gem purchases.
- **Nothing hides behind a phone's camera notch** (`scripts/safe_area.gd`, phone apps only): the touch buttons, stick, health, ammo,
  kill feed, extract list, pings, menus and loading screen stay in from the left and right edges by as much as the phone asks.
  The picture still fills the screen, and nothing jumps when the phone is turned round.

## 0.41.85 (By the book)
The owner (2026-12-26): "do an extreme deep dive into the Godot coding and official documents, then read our database, make any
changes needed, and then use those principles from now on". Most of the code already did what the docs ask. No gameplay change,
no net version change.
- **Safer PvE saves:** the save is written beside the old one and swapped in, so a crash or a full disk halfway can't leave half a save.
- **The mouse turns you as far in the hideout as in a raid.** In a window bigger than 1280x720 the hideout turned slower.
- **For whoever builds next:** `docs/context/GODOT.md`, Godot's rules as they apply here.

## 0.41.84 (Easy to find)
The owner (2026-12-26): "I want to make sure my SEO is like the best of the best." The website only; the game itself is
unchanged. No net version change.
- **Google no longer sees an error on the home page.** Its crawler can't run 3D games, so it got Godot's "Error ... features
  are missing" box over a loading bar that never ended, and Google can leave out pages that show an error. That box now says in
  plain words what the browser needs and points to the text pages, for people too, and the loading bar stops.
- **Bing is told when a page changes** (IndexNow), right after the site updates.
- Search engines may show the pages' pictures full size, and the sitemap no longer gives the home page a new date every release.
- The loading screen's text says bosses across three maps; it still only named Bon.

## 0.41.83 (Room for a crowd)
The owner (2026-12-26): "get OVH ready for the Steam launch, because in case I get a player surge, I don't want anything going
wrong". The game can now run on several servers at once that feel like one. Heroku still runs one and plays as before.
Net version 78.
- **A line with your place in it:** when every raid is full, the queue says so and how many players are ahead of you, and the
  next free raid goes to the map whose players have waited longest.
- **Several servers, one game:** a queued party goes to a server with a free raid by itself, with its code, its leader and
  its time in line; a friend's code works whichever server they are on; a dropped player gets back to the raid they were in.
- **Updates without ending raids** (on the new host): servers are emptied and restarted one at a time.
- **For the new host** (`deploy/`, `docs/OVH_MOVE.md`): setup, updates, backups checked by loading them, and moving the accounts
  over and back. Nothing has been moved yet.

## 0.41.82 (Room for twenty-four)
The owner (2026-12-26): "just do what you can to speed it up right now, and then we can switch to OVH later". Nothing about how
the game plays changed. No net version change.
- **4 online raids at once (24 players) on the same small server, was 3.** Measured with full raids, on every map: up to ~490 MB of the
  512 it has, and 60-80% of a processor core. (Before, 4 raids took ~530 MB and the whole core.)
- **Enemies cost the server a third less.** It animated every enemy's body, which nobody sees there; now it only moves what
  you can hit. The same raids played out exactly the same, step by step, on all three maps.
- **Riptide:** the check that keeps enemies from stepping into the sea looks at the water near them, not all 80 pieces of it.
- **The server runs Godot's release build,** the one players' games run on, not the whole editor: ~70 MB less. The server
  image starts it once while it's being built, and so does CI, so one that can't start is never deployed.
- Numbers: `docs/HOSTING_CAPACITY.md`.

## 0.41.81 (Pocket edition)
The owner (2026-12-26) wants the phone version out as soon as possible, on Apple and Google Play at the same time. This is
the groundwork: the game now builds as a real Android app and a real iPhone app. Nothing about how the game plays changed,
and the web and Steam versions are the same. No net version change.
- **An Android test app** (`tools/build_phone.sh apk`, 160 MB, all three maps inside) and **the iPhone project**
  (`tools/build_phone.sh ios`). "Phone builds" on GitHub builds both and opens them on a pretend phone, by hand or when the
  phone setup changes. No store account or signing key is in the repo.
- **In the phone app, Back opens the pause menu in a raid** and closes what's open elsewhere. It never closes the game.
- **Leaving the app during a raid** (a call, another app) brings you back to the pause menu.
- The phone app turns either way round, always sideways. It has its own icon, so round icons don't cut the B.
- Store rules: the phone app's shop doesn't mention Steam.

## 0.41.80 (Filled in)
The owner (2026-12-26): on Frontlines "there's a lot of textures like this that just feel like unbuilt", you could "see through them or like are half
unfinished". Looks only: nothing to walk on, hide behind or shoot changed. No net version change.
- **No more hollow models:** the models left out undersides and backs to save drawing, and many of those could be seen from below. The
  farmhouse's hanging pots, the raised cache behind the trapper's cabin, ceiling beams, lamps, shelves, tables, roof edges, the rock ledge over the
  waterfall and thousands of small pieces are now drawn on every side you can see, in all 37 building models and outdoors.
- **It stays that way:** the model scripts now look at each piece from where a player could stand, crouch or lie and fill in what's missing
  (`art_source/scripts/fill_gaps.py`). `tools/see_through.gd` and `tools/see_through.py` check the finished map.
- The pots have handles, the cot's mobile hangs from the ceiling instead of from nothing, and the nursery's star picture no longer hangs across the doorway.
- About 4% more triangles on the whole map, in the same number of pieces to draw.

## 0.41.79 (Room for eighteen)
The owner (2026-12-26): "with 24, are you sure it could reach 24? Can you please like tell me the max it could reach ... for
sure, and then adjust for that many raids". No: measured with real raids, the server as it was ran far over its memory. No net
version change.
- **At most 3 online raids at once (18 players), was 4.** A 4th runs out of memory and processor; the next group waits in the
  queue. Online players in all: still 40.
- **The server needs about 100 MB less** (server/start.sh): it now gives back the memory it only needed while loading the maps.
- **The park takes 51 MB less per raid, on your own computer too.** Its huge ground pieces were listed in every 8 m square
  they cover, for footstep sounds. Same sounds (checked at 4,500 spots on the three maps).
- **The server no longer loads the title screen and the hideout** as it starts.
- CI: the server check now runs as many raids as the cap allows and fails if they don't fit Heroku's memory.
- Numbers, and what bigger servers would hold: `docs/HOSTING_CAPACITY.md`.

## 0.41.77 (On the map)
The owner (2026-12-26): "I want to maximize it": more people finding bloxov.com through Google. The website only; the game
itself is unchanged. No net version change.
- **Nine text pages on bloxov.com:** a beginner guide, the three maps (one page each, with every extract drawn on a map, and
  one that compares them), all 13 guns, the five bosses, updates and an FAQ. Until now Google had only the game and the privacy page.
- **They link to each other and to the game,** and the game's loading screen links to them. They're in the sitemap.
- **Gun stats, prices, boss health and the map drawings come from the game's own files** each time the site is built, so they
  can't go out of date. The rest is written by hand in `web/pages/`.
- For devs: `tools/site_pages.py` builds them (called by `web_seo.py`), `tools/make_site_pictures.py` makes the pictures.

## 0.41.74 (Eyes open)
The owner (2026-12-26): "I'm literally standing still in front of this AI after he went behind cover, and he's just not
shooting ... I just fully walked up to him ... and he just did not react at all." Bug fixes, no numbers changed. No net
version change.
- **Half behind a corner, enemies were blind.** They looked from the middle of their head only, so with that behind the wall
  you could see (and shoot) half of one that never saw you. In a fight or on the lookout they now see past the edge too, and
  shoot from that side. Ones that don't know you're about notice you as before.
- **Peeking at someone out of range, they just stared,** up to five times in a row (shotguns reach 22 m). They move up now.
- **At the park, an enemy with a shotgun stood in the open** looking at you from 22 to 30 m. It moves up now; farther than
  that it still keeps in, and looks a bit farther for something to hide behind.
- **Seeing only the top of your head, they held fire.** They shoot at what they see now.

## 0.41.73 (Picture perfect)
The owner (2026-12-26): "The loading screen pictures are so low quality. It looks like they're in 240p."
- **The three raid loading pictures (also shown on the map screen) are redone at 2560x1440 with smooth edges.** Frontlines
  was the worst: 1280x720, packed down to 64 KB.
- Same views on Riptide and The Park. Frontlines is framed much like before: down the road by the pharmacy.
- **A smaller first download on the web** (about 1.4 MB less): Riptide's and The Park's pictures were stored uncompressed.
- Looks only: nothing about how the game plays changed.

## 0.41.72 (Close the door)
The owner (2026-12-26): "I've always hated the way these doors look. I feel like they just don't match." Looks only: every
door is the same size, opens the same way and stops the same bullets. No net version change.
- **New doors in every Frontlines house:** dark oak panelled doors in the hill and old-town houses, chipped green ones in
  the farmhouse that match its wall panels (the owner's pick of four). They have real sunk panels and brass knobs.
- **They sit in the room's light now.** The walls are darkened for each room and the old doors weren't, so they glowed orange.
- **Every inner doorway in those houses has a wooden frame**, also where the door is broken or missing.
- Made by `art_source/scripts/make_house_doors.py`, one picture and one draw call each.

## 0.41.70: Less loose ammo
- Looting turns up about 20% less ammo on all three maps: ordinary crates, lockers and field caches roll it less
  often and hold junk or food instead. Gun stores, police, armories and bunkers keep their extra ammo, and bodies
  drop the same as before. (net version 77)

## 0.41.69 (Button guide)
The owner (2026-12-26), on watching new players: "when they look at the screen and trying to look at the entire layout, they
just don't know what each button does. So I think that's a very big priority." And the tutorial "should not be longer than 5
minutes". No net version change.
- **A guide through the menu:** the screen goes dark except for one part, with its name and one line on what it's for. Click
  anywhere for the next one, SKIP to stop. It covers your gear, the stash, the trader and every button on the bar: 14 stops,
  about a minute. On phones it covers the tabs too.
- **It's part of the tutorial** (the first time you open the menu after the practice raid), and **MENU > BUTTON GUIDE** plays it
  any time.
- **The whole tutorial is shorter,** meant to stay under 5 minutes: far fewer words in the practice raid, no step for searching
  a body (a raid tip has it), and the menu guide replaces the separate walks to a trader and the quest board.

## 0.41.68 (Practice raid)
The owner (2026-12-26): "The tutorial is not enough for someone who doesn't play extraction shooters or games at all. Like,
they barely know what to do." No net version change.
- **A practice raid for new players**, on its own small training yard. You do one thing at a time, for real: look, walk, run,
  climb, duck, search a crate, take the loot, shoot, aim, reload, fight one scav, heal, search him, read the map, extract. The
  next gate opens when you've done it. About 5 minutes, and it starts without waiting for the maps to download.
- **Nothing in it counts:** you bring nothing and keep nothing, you can't die, and a lost gun, ammo or bandage comes back.
- **New cards:** two or three big words, a picture of the key or mouse button to press, and one short line. A tip is added only
  if you're on the same step a while. On phones they name the on-screen buttons.
- **The hideout asks first:** START TRAINING, I KNOW SHOOTERS (straight to the hideout) or SKIP. Then a shorter walk: what you
  own, what you risk, a trader, the quest board (new), and what to bring and aim for in a first raid.
- **Four more raid tips**, once each: your gun is empty, search who you beat, you can leave early, two minutes left.
- Anyone who has played already still never gets it. REPLAY TUTORIAL in OPTIONS starts it from the top.
## 0.41.67 (Kitted out)
The owner (2026-12-25): new players "start with the bare bones and it looks so unfun to play". No net version change.
- **A new PvE player starts properly geared:** wearing a Hound, a Stinger, light armor, an old helmet and a medium
  backpack with a medkit, spare rounds and a bandage. In the stash: two more Hounds, two more Stingers, attachments,
  ammo and meds. It is the kit PvP already starts with. Money is unchanged ($65,000).
- **The same after an expedition**, when the PvE stash starts over.
- **A one-time gift for players who had just started:** a PvE save with 10 raids or fewer (and no expedition) gets all
  of the above added to its stash the next time the game opens, with a card saying so.

## 0.41.66 (Branching out)
The owner (2026-12-26): "can you please make the skill tree like more modern as well? The skill tree page looks so bad."
Looks and layout only: the skills, their numbers, costs and the reset price are the same. No net version change.
- **It looks like a tree now:** your character stands at the bottom and three glowing branches grow out of them, each in its
  own colour, lit as far as you've bought. Every skill has its own picture (18 new ones, `scripts/skill_icons.gd`).
- **A panel on the right explains the skill you press:** what it does in plain words, what you have now, what the next step
  gives, how much comes from your level and how far it goes, with one big UPGRADE button that says what it costs.
- Pressing the tree only shows a skill, so a stray tap can't spend a point; UPGRADE does. If you can't buy, it says why.

## 0.41.65 (Kit check)
The owner (2026-12-25): warn players going in without ammo or the bare essentials, and have the free kit take you to the
map screen first. No net version change.
- **MISSING GEAR warning:** before a solo raid or queueing, it lists what you lack (a gun, spare ammo for it, something to
  heal with, a backpack). GO ANYWAY still goes. In a party, members get a short message when the leader queues.
- **RAID WITH FREE KIT opens the war table,** so you pick your map before the raid starts.

## 0.41.64 (Street sweeper)
The owner (2026-12-25), on Frontlines: "little leaves or something that you're trying to add... they just look like gray,
white, like rectangles". They were loose paper. No net version change.
- **The loose paper is gone:** the pale sheets lying in the gutters, round the newsstands and in the fountain, and the
  scraps that blew about in town.
- The cans, bottles, cardboard boxes, posters and the leaves falling off the trees are all still there.

## 0.41.63 (Solid walls)
The owner (2026-12-26): "make sure the hit and registering on PvE is good and that you don't get shot through walls", and "I
just saw a guy through the wall". 1.5 million shot lines per map, plus live fights and enemies watched up close. Net version 76.
- **Frontlines: fewer shots through things that look solid.** The churchyard's stone wall stopped no shots at all; the junkyard
  cars' sides, the gas station's fallen roof and the broken tops of ruined walls let some through. Places where an enemy
  could shoot you while you saw none of it went from 2,338 to 516 (thin edges of props).
- **The AI can't see through painted glass:** the church's and bell tower's stained glass, Riptide's bus shelter, and planter shrubs.
- **Enemies' guns and hands don't stick out through walls:** up against one they pull the gun in, like other players do.
- **Raiders, AI PMCs and snipers bump into doors:** they walked straight through them, so one could stand inside a door.
- **Headshots on a looting enemy count:** bent over a container, its head was drawn in front of its head hitbox.
- Your knife doesn't reach through a shut door.

## 0.41.62 (Lost in the fog)
The owner (2026-12-26): "make sure the AI on Frontlines can't see you like through the fog. If they're too far and the fog
is in the way, they can't shoot you or follow you."
- **Every enemy on Frontlines sees 70 m at most** (`Look.AI_FOG_SIGHT`: 0.7 of where the fog turns solid): Scavs, Raiders,
  snipers, Bon and AI PMCs. They saw up to 100 m, but on screen a person is a faint shape at 75 m and gone by 85-90 m.
- **Past that they can't shoot at you or follow you:** they go by where they last saw you. Shoot one from inside the fog
  and it only knows roughly where from, and a boss gets out of sight instead of running straight at you.
- Hearing is as it was, and so are Riptide and the park (no fog there).

## 0.41.61 (Fire mode)
The owner (2026-12-26): add an icon by the ammo that tells you whether the gun is single fire, burst or automatic.
- **Three little bullets at the bottom right of the ammo plate:** all three lit means full auto (hold the trigger), one lit
  means single fire (one shot a click, pump and bolt guns included). No gun fires bursts yet.

## 0.41.60 (Smash)
The owner (2026-12-25): "When you're in front of a window and you melee it, make sure that it breaks". No net version change.

- **A knife swing smashes the window in front of you,** on every map, solo and online. A wall, a shut door or a person
  in the way stops the blade first.

## 0.41.59 (Room to breathe)
The owner (2026-12-25): "the walls and stuff do seem a little squished to me... I don't want it to take too long to walk end
to end either".
- **The mess, the bunks and the armory are 1 m wider with a higher roof,** as big across as the traders' hall. Nothing is
  longer, so every walk takes as long as before.
- **Your room and the crew's rooms are wider,** and so is the corridor between them.
- **Invisible walls are gone:** where each hall starts, a wall you couldn't see stuck out up to 1.4 m.
- Fixed an error in the log when someone near a sliding door had just left the hideout (since 0.41.46).

## 0.41.58 (Pick your war)
The owner (2026-12-25), on the Steam version: "give you an option to pick PvE or PvP". No net version change.
- **The main screen asks PvE or PvP:** two big cards say what each one is and where its stash is kept. PvE is solo and
  offline with no account; PvP is online with its own stash. A new player picks one before PLAY.
- **It remembers:** next time it opens on the mode you played last (switching in the hideout counts), so you just press PLAY.
- **PLAY PvP signs you in:** by itself if this computer remembers you, with your Steam account in the Steam version, else
  with a username and password. The cards take the place of the two SIGN IN buttons.
- The website is unchanged: it still goes straight into the hideout.

## 0.41.57 (Off the steps)
The owner (2026-12-25): enemies no longer hang around Riptide's stairways, "but a lot of fights happen around the stairways
because of where people stand and how they react". In 32 test raids the ship's deckhands were the ones: the only group still
free to stop on the stairs. They spent 34% of their fights there; bosses, guards, Raiders and AI PMCs 3 to 20%.
- **Deckhands** now use the stairs only to get around, like the rest of Riptide's enemies.
- **Fighting on the stairs:** an enemy that would stop on the steps to trade shots keeps firing and walks off them instead,
  and doesn't pick a spot on them to peek out from. (Firing on the move, it misses more.)
- They still come after you over the stairs. In the test raids, enemies' fight time spent on the stairs went from 22% to 13%.

## 0.41.56 (Faces of Riptide)
The owner (2026-12-25): make Riptide's enemies "a bit more different", with "special voices"; saw the looks and heard the
voices first ("The new people look good"), then "make sure the models are polished". Net version 75.
- **Raijin** is black and purple with a demon mask, gold horns and a ring of storm drums on his back.
- **Ace** wears a red flight jacket and helmet, a dark visor and a long white scarf, with a spade on his back.
- **Orbit** wears a cream coat and a black helmet with one big green eye, and carries a radio pack with an antenna.
- **Guards** have a white helmet and a white X1 plate, so a white helmet means a boss is near. **Troopers** are green with
  amber eyes. **Deckhands** wear work clothes and always show their face.
- **New voices:** Raijin growls with a drum on the beat, Ace is quick and cocky, Orbit talks over a radio, and troopers and
  guards bark inside a gas mask. As loud as before, so nobody is heard from further away.
- Their loot bags and the bosses' pictures on the war table match.
- **Fixed:** online, the bosses' guards were drawn as Troopers.
- Health, aim, how they fight and where bullets hit are unchanged. Drums, scarf and antenna don't stop bullets.
- For devs: `make_character.py` `settle` and `UV_INSET` stop flickering faces and coloured dashes along edges (only the six
  models in `SETTLED`); `Scav.kneel_model`; `tools/enemy_pose_sheet.gd`, `riptide_crew_view.gd`, `gen_boss_portraits.gd`.

## 0.41.55 (Pull up a chair)
The owner (2026-12-25): "when you're pressing F to like talk to people versus sitting down, like the hitboxes on those, and
then when you're sitting down, you can't really talk to people as well" and, on a move between the hideout and the menu,
"go ahead and build the transition ... in raids and everything, instant". No net version change.
- **F does what you look at:** with a person, a seat, the cat or a station close together, it's the one you look at most
  directly, not whichever is nearest. Beside someone sat down, the free seat next to them can be picked now.
- **People are as big as they are:** talking goes by their body as they sit, stand or lie, not the spot under them, and not
  through walls. Someone asleep keeps talking while you look at them.
- **Talk while sitting:** look at someone near you and F talks to them. The prompt says how to get up under it (jump; walking
  off works too), and looking away F gets you up as before. On touch: TALK, and a GET UP button.
- **The menu slides and fades in** over the hideout in about a fifth of a second, and back out. It takes clicks from the first
  frame, and closing it you can walk at once. With camera motion off it only fades. Your bag in a raid still opens instantly.

## 0.41.54 (Who's really playing)
The owner (2026-12-25) saw few people online on the player sheet and couldn't tell whether visitors play offline or just
leave. Approved: anonymous counts of how far they get.
- **bloxov.com counts visitor steps:** in the hideout, started a raid (offline or online), finished one, signed in.
  Totals only, once per page load. They show on the Cloudflare Web Analytics page as `/step/...` beside the visits, so
  nothing new to pay for or set up. How to read them: `docs/PLAYER_HISTORY.md`.
- Website only: the Steam and phone versions still have no analytics. The privacy page (in the game and on the site)
  says what's counted.
- A gameplay test that failed at random (an AI PMC on the stairs drawn into another fight) now tries again with a new one.

## 0.41.51 (Kept close)
The owner (2026-12-25): "let's increase the cache hit rate". Nothing changes in how the game plays. No net version change.
- **The big game files can be kept by Cloudflare, close to each player:** the engine files now carry a name made from what's
  in them, like the art packs already did, so a kept copy is always the right one and an update never mixes with an old one.
- If a "not found" ever gets kept in the middle of an update, the page goes past it to the real file by itself.
- The web page carries the game server's address, so the game no longer asks the site for it on every start; runs from the
  editor don't ask either.

## 0.41.47 (The trophy case)
The owner (2026-12-25): "The trophies case looks outdated. I also want to add like new trophies for all the new stuff we
added. Make sure people get rewarded when looking at that." The owner picked the look ("Build D I love that or make options for
customization?") and the trophy list. No net version change: the server counts new things, nothing it says changed.
- **A new trophy case:** steps up to a red curtain with a sign that counts your trophies. Press USE at it to change the look:
  red, blue or green curtain, a walnut case or a steel locker, all free.
- **16 new trophies:** Volt's, Raijin's, Ace's and Orbit's headgear, Bloxov's gold helmet, a model of each map (bronze, silver,
  gold at 1, 10, 25 extracts), a toy soldier for each character you've unlocked (gold base at level 20), the expedition truck
  and a calendar for daily quests (5, 25, 100). The old ones are redrawn; Bon's is now the hood he really wears.
- **Missing trophies stand there as dark shapes:** look at one to see how it's earned and how far you are. A new one waits
  with a NEW tag and lands with a sound when you look at it.
- **Trophies are for good:** an expedition no longer takes away Bon's, the traders' or the workbench's.
- Supreme's and Ming's tokens are gone from the list: those traders have one level, so they could never be earned.
- Boss kills, extracts by map and daily quests are counted from this version on (a Bon, Volt or Raijin quest you've done counts).

## 0.41.46 (Hideout tidy-up)
The owner (2026-12-25): "make sure hideout is in tip top shape for release".
- **Nothing stands in a wall any more:** the couch, both bookshelves, two footlockers, a plant and a lantern were partly
  inside the concrete. The standing lights moved back to the walls.
- **The quest and stats boards hang on the wall** either side of the shooting range, lit, straight ahead of where you start.
- **Your room is yours:** a red door with your name over it, lanterns, plants and a mat outside, a desk and a shelf inside,
  and about 40% more room.
- **The hidden door opens for the crew,** so you can spot it by watching them. They take a different way each time too,
  stopping here and there, and sit on the lounge sofas.
- **Traders' words show only while you look at them.**
- **A knocked lamp takes its glow along.**
- **Pets:** the robot dog's flickering ears are fixed, and the same on the calico, rat, shepherd, fox and raccoon.
- The plants grow out of their pots, the armory has lanterns and rugs, and the rows of black specks on the floor are gone.
- For devs: `make_hideout.py` prints "IN A WALL" for anything it puts in a wall; the smoke test finds flickering faces on pets.

## 0.41.45 (Paid in full)
The owner (2026-12-25): nothing confirms a purchase, "i dont want people double purchasing"; the PvE / PvP button is "just
weird"; the hideout's MENU (Tab) box "bothers me".
- **Purchases say so.** Everything in the SHOP, stash space, unlocking a character, the workbench and the materials locker
  now go through one card: what it is, the price and what you'll have left, then BUYING..., then a green PURCHASE COMPLETE
  (or a red NOT BOUGHT with why). A bought skin or pet can be put on from there.
- **No double purchases:** nothing can be pressed while the server answers, and a double click buys one thing at most.
  Before, the stash upgrade's button turned into the next, dearer upgrade the moment you bought one.
- **Trader goods** you buy one after another keep their quick buy; their message is green now.
- **ONLINE / OFFLINE** is written on the top bar and in the hideout's corner, with a light. The PvE / PvP button is gone:
  SIGN IN (GO ONLINE when this device remembers you) takes you online, and PLAY OFFLINE is under ACCOUNT.
- **The way to the menu** in the hideout is a yellow key cap with MENU and what's in it, instead of the grey box. On touch
  it's a yellow MENU button. **USE** matches: the key is a yellow cap by the words in the middle, and the grey box in the
  corner is gone (touch keeps a yellow USE button).

## 0.41.44 (Field radio)
The last custom sounds, picked by the owner by ear (2026-12-25) and cut from real recordings (`tools/bloxov_sound_recordings.py`).
- **Hits, headshots, kills and the extract countdown** keep their notes but are made of new things: a hit is a small block
  popping loose; headshots, kills and the countdown are blips of a field radio. Headshots and kills are a little quieter.
- **A teammate going down, a locked door and the happy robot dog:** a walkie-talkie's call tone, a heavy latch that won't
  give, and a dog panting.

## 0.41.43 (Fresh Paint)
The owner's notes on how the maps look (2026-12-24): "I think we just need to add a little bit more variety if possible to like
some places where the color scheme is like too similar."
- **Frontlines' church and bell tower no longer flicker.** Pieces of floor and wall lay in exactly the same plane; every building
  is now checked for that when it is built, and the ones that did are set 4 mm apart.
- **Real stained glass** in the church's windows: leaded panes, borders and medallions that glow from the inside.
- **Furniture stands against its wall:** the grocery's kitchen cabinet and about 70 other containers stood up to 40 cm off theirs.
- **Riptide's port has a dozen kinds of ground** instead of one: asphalt streets, old stone round the cannery, brick by the clinic and
  Harbor Tower, a timber wharf, rails under the trains, painted bays, repairs, oil and weeds.
- **Riptide's buildings have their own colours:** red boards and a salmon label on the cannery, an ochre net store, a whitewashed
  clinic, painted sheds, tin, felt and gravel roofs, nets, signal flags and lamps on the north street.
- **More variety on Frontlines and in the park:** stone, roofs, wallpaper and sheet metal differ from house to house, the park's
  buildings each have their own roof, and its lawns have dry, dark and trodden patches.
- `config/net_version` 74: moved containers and a few hitboxes on Frontlines.

## 0.41.42 (Quest cards)
The owner (2026-12-25): the record and quests screen "looks super ugly... make it a bit nicer, like the other ones".
- **Today's three quests are big picture cards** with an EASY, MEDIUM or HARD tag, a progress bar and the pay. Green once done.
- **Each trader's quests are cards too,** under the trader's face, with a picture of what it's about: the gun, the enemy,
  the boss, the item or the map.
- **Your record** shows your character with their level, your numbers in boxes and your trader levels as bars.
- For devs: faces come from `tools/gen_face_portraits.gd`, screenshots from `tools/record_view.gd`.

## 0.41.41 (Bloxov's own sounds)
The owner (2026-12-24): some sounds were "default sounds", make custom Bloxov ones and "let me hear it". These are the 25
picked (2026-12-25) after three rounds of old against new; eight more are being remade.
- **Fights:** an empty gun, armor stopping a bullet, armor breaking, bullets hitting metal, grenades bouncing.
- **Raids:** START RAID, making it out, dying, the result stamp, picking up a valuable, a key snapping, unlocking a door,
  Riptide's alarm and power switch.
- **Hideout:** equipping, buying, selling, repairs, Ming's boxes (landing, the light climbing, all three wins), and the
  robot dog's hello.
- **Healing has its own sound** (a breath and two drops). It used to borrow the magazine coming out.
- As loud as the sounds they replace, so nothing is heard from further away.

## 0.41.40 (One ping each)
- **Each player has one ping at a time** (the owner: "way too many pings allowed"): a new one replaces your old one, whatever
  kind it is. The three kinds (place, loot, enemy) stay.

## 0.41.39 (Daily quests)
The owner (2026-12-25): daily quests from a big pool instead of repeatable jobs, and more quests in general; said yes to the
whole list, its names and its pay. Net version 73.
- **Three daily quests a day** (easy $3,000, medium $6,000, hard $12,000), the same for everyone, new at midnight UTC, from
  a pool of 36 across all three maps. A group's whole list comes round before one repeats. They're at the top of the
  quest board, the JOBS screen and the pause menu's list, and pay when you extract.
- **Two new jobs from Ponta:** Storm Warning (kill Volt, $15,000) and Thunderstruck (kill Raijin, $25,000).
- **Fixed:** Volt's troopers and guards and Raijin's guards count as Raiders for quests, and Volt's spotters as snipers.
  They counted as nothing.

## 0.41.38 (Park cover where you see it)
- **Fixed:** 0.41.37 moved some of the park's sheds, hedges, benches and rocks on the lawns, but eight parts of the park were
  still drawn the old way: some cover was drawn in one place and solid in another. Those eight are redrawn to match.
- `config/net_version` 72: the park's hitboxes follow the new drawing.

## 0.41.37 (New Ground)
The owner asked for an expert look at all three maps' layouts and picked every change from it (2026-12-25, "All seven", plus the
car park).
- **Riptide's lighthouse has floors** (owner: "It's just one big ass ladder right now"): five rooms seven metres apart with a
  stair round the walls, cover in each, a keeper's house beside it and a ladder outside to the balcony.
- **The park's Drop Tower climbs inside and outside by turns** (owner: "all the fights on there happen on the stairwell and
  there's not much cover"). Two of the four stages are stairs on the outside; what was stairwell is now a winch hall and a
  control room. A second way in from beside the coaster, the stuck seats can be walked round, and there's cover on every deck.
- **Two new ways out of Riptide**, the Harbor Launch and the Freight Line: five of the eight starts always got the same two.
- **Fairer starts:** the ship's armory is up on B deck and the sick bay down where it was (the tug start was 13 s from it, now
  26), the tug start has a screen, and Frontlines' west start is 45 m further north, away from the waterfall's safes.
- **No more dead ends:** second ways up to the ship tower's B deck, the customs hall's roof and the coaster's Lift Hill.
- **Cover in the park's open north-west** (derailed coaster cars, queue shelters, ticket huts) and at the Main Gate and Flume
  exits. Two loot crates moved from the staff yard to a broken-down tour bus and some left cars in the empty south car park.
- **Fixed:** the ladder at the ship's bow came up against a store, and one on the quay behind a container (a playtester).
- `config/net_version` 71: the maps changed.

## 0.41.36 (Pings)
The owner (2026-12-25): "pinging for your teammates, I think that's really, really good". Net version 70.
- **Ping what you're looking at** with the middle mouse button (PING on touch screens, and it can be changed in OPTIONS).
  Your teammates see it on their screen with your name and how far it is, hear it, and find it on the map.
- **It knows what you mean:** a place is a blue diamond, loot a yellow square with its name, an enemy a red triangle.
- **Two quick presses always mean "enemy here"**, for the one who just ran behind that house.
- **Press on your own ping to take it away.** Places and loot stay 20 seconds, enemies 6.
- **Fair:** an enemy's ping stays where they were and doesn't follow them, only teammates get it, and pinging a bush looks
  the same whether someone is in it or not. It works while you're downed too.
- A new raid tip explains it the first time you have a teammate.

## 0.41.35 (Steady frames)
The owner (2026-12-24), from a playtester on the park: "when you look on the outside of the map, he gets up to 160 FPS. But
when he looks at the drop tower... it goes all the way down to 30", and "make the lows higher". Then: Frontlines too.
- **Only what's in view gets drawn.** The buildings were huge single pieces (up to 200 m), drawn whole if any corner was in
  view, and again for their shadows. They're cut into chunks when they're imported (`tools/mesh_cutter.gd`), on all three
  maps, and Frontlines' ground is drawn in squares.
- **Enemies' guns and backpacks, loot boxes and doors are drawn in one piece per part** instead of up to 11
  (`scripts/layered.gd`, `tools/gen_layered.gd`), and an extract's dashes and mast in one.
- Measured at 48 views a map, worst view: the park 801 -> 503 draw calls and 1.40M -> 0.79M triangles, Riptide 758 -> 449 and
  0.87M -> 0.58M, Frontlines 1,654 -> 743 and 1.12M -> 0.90M.
- Looks the same (compared picture by picture). Loose bits under half a metre on buildings stop drawing 80 m away.
  Nothing about how the game plays changed, and enemies stay where they were.

## 0.41.34 (One at a time)
The owner (2026-12-24): "if theres no cover near them it just makes them run away and dumb", "they kind of tweak out at finding
cover based on where they're getting shot at", and "if you get pushed by like 3 people back to back to back, it seems too trash".
- **Cover only when it's close.** With you in range, an enemy goes to cover only if it's about 6 m away or less. With none that
  close it keeps shooting, moving a few steps between bursts (before, it could run 10 to 20 m away).
- **Scavs and deckhands miss a lot more while doing that** (45% of their normal hit chance; other enemies 65%).
- **They come at you one at a time.** While one enemy pushes you the others shoot, hold their corner or flank. When that push is
  over, the next one waits 4 to 6 seconds. Bosses don't wait, and AI PMCs fighting other AI aren't affected.
- **Cover has to hide them from where you are now:** they check on the way, while sitting there, and before ducking back in.
- Under steady fire they sidestep one way, instead of jittering left and right.
- In the park, an enemy caught in the open goes for a building only if it's within about 25 m when it could shoot you instead.
- Bug fix: an enemy at the edge of a roof in the park could twitch on the spot without firing while you shot it.
- Bug fix: enemies picked cover and rooms they couldn't walk to, and stood in the open "in cover".

## 0.41.33 (What killed you)
From comparing the game with other shooters, with the numbers the owner said yes to (2026-12-25). Net version 69.
- **The end screen says what killed you:** "Killed by Raider, Reaper, 43 m away." Offline and online.
- **It also shows your best find** when you get out, and the quest you finished or are closest to finishing.
- **After your first deaths** it says your stash is safe and that there's a free kit for every raid.
- **The tutorial is 7 short steps** (was 15): walk, range, gear, trader, war table. The quest board, workbench and truck
  explain themselves when you open them.
- **Raid tips are shorter,** and the healing tip shows the moment you're hit instead of waiting its turn.
- **A downed teammate's name tag says DOWN,** not only in red.
- **COPY next to your party code,** to send it to a friend.
- **Viper fires faster:** 240 a minute (was 200). **Mauler:** 15 damage a pellet (was 14).
- **Crafting makes more ammo:** 30 sniper rounds (was 20), 120 SMG (was 90), 45 shells (was 30).
- **Season 1 ends April 18, 2027** for now (was March 21); it moves with the Steam launch.

## 0.41.31 (Fair fights online)
The owner (2026-12-25): "online fairness, that's the most important thing we can do". Net version 68.
- **What you see is what you hit.** Other players and the AI are drawn at the server's exact time and your shots and knife
  swings are checked at that same moment. Before, both were a guess that slipped when updates came unevenly.
- **Other players move smoothly on a shaky connection:** the game waits a little longer (0.1 s, up to 0.25 s) when updates
  come unevenly, instead of everyone stopping and jumping.
- **Your ping is shown** next to the player count, and it says "weak connection" when that could cost you a fight.
- **Nobody can shoot from the far side of a wall** with a changed game: the server checks where a shot starts.
- **Only your party sees your name.** Strangers in a raid see a call sign from the game's own list (AI PMCs use the same
  list). The app stores need this unless there are reports and blocks.
- **Field of view slider** in OPTIONS and the pause menu: 90 to 112 degrees. 112 is what everyone had, so nobody can see
  more than before, and aiming zooms the same for everyone.

## 0.41.29 (War table)
The owner (2026-12-24), on the menus and the maps.
- **The war table is remade** ("it looks like a prototype version"): a painted chart of the region with a photo of each
  map pinned to its place, and the picked map's file beside it: picture, danger, raid time, players and its bosses.
- **Queue straight from it.** Online its big button is QUEUE (LEAVE QUEUE with the time waited while you're in it); in PvE
  it's START RAID.
- **The raid map shows underground places.** In The Works it only showed the outside map with a rectangle on it. Now it
  turns into that place's floor plan, with its rooms' names and the stairs up. The same for Riptide's cargo hold, engine
  room deck and both decks of Site Zero, and Frontlines' bunker (`tools/gen_floor_plans.gd` draws them from the map itself).
- **The top bar's order makes sense:** MENU, money and SHOP on the left, TRADERS and your character in the middle, and the
  raid on the right (free kit, PvE/PvP, account, MAP, START RAID).
- **BUY on skins:** trying on a skin you don't have lights the character up in its rarity's colour and shows its name,
  price and BUY, which opens the SHOP right at that skin.
- **Skip box openings:** click, tap, Space, Enter or Escape goes straight to what was inside, on all of Ming's boxes.
- **Store in the workbench:** a button there puts your stash's materials in it: 10 of each for free, 50 of each with the
  $150,000 locker (the owner's pick).

## 0.41.28 (Snappier controls and comfort options)
From comparing the game with other shooters (2026-12-25). The owner said yes to the first line; nothing here changes damage,
fire rates or how fast you move.
- **Clicking while you sprint stops the sprint and shoots,** as soon as the gun is up. Before, the click did nothing. Hold
  sprint and you're running again after the shot.
- **A click just before the gun is ready counts** (up to 0.12 s early, single-shot guns): fast clicking no longer loses
  shots. No gun fires faster than its fire rate.
- **New in OPTIONS, and on the pause menu's CONTROLS page:** aim sensitivity, invert up and down, tap to aim, tap to sprint,
  and camera shake and head bob off. All start as the game was.
- **On the computer version: vsync and an FPS limit** (60, 120, 144, 240 or none).
- **Your game and the server swap positions a steady 20 times a second.** At 60 FPS it was really about 15.

## 0.41.26 (Living room)
The owner (2026-12-25): "change the hideout to layout C, that living room layout", keeping its lighting, with the lights'
design from the lantern market, and different carpets and rugs.
- **The hideout is a living room now** (it was the campfire of 0.41.20): cream plaster and stone over a teal band, terracotta
  tiles, a tent of cloth over the hall, bookshelves, plants, bunting, and three sofas and two floor cushions round a low table.
- **Paper lanterns** in six colours on ropes across the hall, down the traders' tunnel, over the mess and on the lamp posts.
  They glow in their own colours; the room's light stays warm white.
- **Six new rugs**, each after a real kind: a round braided one by the sofas, a Turkish medallion where you start, a faded blue
  one under the war table, cream Moroccan ones by the TV and the pillar, striped runners past the traders, green under the mess.
- **Lights off:** the lanterns go dark, except the one on the low table, which lights the sofas.
- The campfire and its crackle are gone. Looks only: rooms, traders and stations are where they were.

## 0.41.25 (Straight in)
The owner (2026-12-23), about the PLAY button on the web page's loading screen: "do we even need that if we are going to
download the game while in game? ... if we are able to get past that screen fast and then load stuff in game (without it
being laggy) thats the dream".
- **No PLAY button on the web.** The page takes you straight into the hideout. Your first click there turns on the sound
  and the mouse look (browsers need a click for both).
- **The loading picture stays up, with a moving strip, until the hideout is drawn**, instead of a frozen page.
- **PRIVACY and CREDITS are in the hideout's OPTIONS too**, as web players no longer pass the main screen. The Steam
  version still opens on the main screen.
- **Fixed:** in a browser, the hideout could open on the menu instead of letting you walk round.
- On a slow first visit, the hideout shows after 5 seconds at most (was 8): a few small things may pop in.

## 0.41.24 (Scopes, ladders, ammo and the station roof)
The owner (2026-12-24), four things from playing.
- **Looking through a scope, the HUD is gone** and comes back when you lower it. The scope, the direction you're being
  shot from, touch buttons and the shooting range's damage readout stay.
- **Ladders are slower going down:** 1.8 m/s (was 2.8), sliding with sprint 3 m/s (was 5). Climbing up is as before.
- **Enemies always carry ammo for their gun:** every AI body has rounds for it, whether or not the gun drops (a
  Volt guard's pistol too). The same amounts AI PMC bodies already had; the rest of their loot is as before.
- **The park's coaster station by the go-karts had a half-metre slit** under its upper floor, all round the ground floor,
  that you could see and shoot through. It's closed.

## 0.41.23 (Lanterns the right way round)
The owner (2026-12-23), about the lantern post by the mess tables: "this light in the hideout is like backwards".
- **The hideout's lantern posts reach out over the floor.** They all pointed the same way before, so some hung over the wall.

## 0.41.22 (Golden hour)
The owner (2026-12-23), from test pictures for the Steam page: picked the stronger light and to have it in the game.
- **Frontlines and the park are at sunset:** a low orange sun, long shadows, cool shade and an orange-to-purple sky
  (`assets/looks/sunset.tres`, `sunset_park.tres`).
- **Riptide's storm is bluer**, with a darker sky and a cold light that picks out the ship and the cranes (`storm_blue.tres`).
- Frontlines' thick fog is the sunset's colour now. How far you and the AI can see is the same (100 m), and the sky is
  exactly the fog's colour up past the rooftops, so nothing shows up behind it.
- Rooms are as bright as before, and it runs as fast as before. The old looks are kept (`Look.current`, the maps' `look`).
- The three loading pictures are redone in the new light (`tools/render_loading.gd`).
- Looks only: nothing about how the game plays changed.

## 0.41.21 (Paws on the floor)
- Bug fix: the pets' paws dipped up to 5 cm into the floor mid-step (the shepherd most), and the fox's tail sank in when it lay
  down. They stay on the floor now.
- The test that caught it failed at random, as it looked at one moment of a step. It checks every frame of two whole
  strides now, for every pet.

## 0.41.20 (Campfire cave)
The owner (2026-12-23): the hideout looks good but something is off, maybe the stone cave; make it more creative, more fun
and especially more cozy. Picked "Campfire cave" from four pictures.
- **A campfire in the hall's corner**, with flames that move, embers going up and a crackle you hear when you're close.
  Three sofas (six seats you can sit on), floor cushions and patterned rugs round it, and another sofa by the pillar opposite.
- **Warm light everywhere.** Bulbs, lanterns and the fire colour the walls and floor round them, every bulb has a soft
  glow, and there are tiny lights like stars on the hall's rock. The yellow work lamps are now lanterns on posts.
- **New rock, floor and walls:** big hand-cut stones and paving in place of the speckled brown, and rugs under the war
  table, the mess tables, the TV couch and down the traders' tunnel.
- **Lights off:** the bulbs go dark, but the campfire keeps burning and lights its corner.
- The cat has two more places to go: a spot by the fire, and a nap on a sofa.
- Bug fix: the armory's hidden door showed up as a pale square on the wall.
- Looks only: the rooms, traders and stations are where they were, nothing is sent online, and it runs as fast as before.

## 0.41.19 (Raiders off the stairs)
The owner (2026-12-23) said yes to the same rule for Riptide's Raiders, who hung around the stairs as much as the bosses did.
- **Riptide's Raiders don't stop on or right by the stairs.** As with the bosses: they still take them to get around and to come
  after you, still shoot back there, and mostly patrol the deck they're on.
- Scavs, Raiders on the other maps, and how anyone aims or how hard they hit: unchanged.

## 0.41.18 (Pets)
The owner (2026-12-23): "I want there to be skins in the shop for the pet... colors for the cat, or like different pets as
well." He picked all 11 from pictures, at these prices.
- **A PETS tab in the SHOP.** Six more cats and five other animals: Smoke, Midnight and Snow (200 tokens); Calico, Siamese and
  the Bunker Rat (400 tokens); Raccoon, Fox and Shepherd (600 gems); Starfall Cat and Robot Dog (1,000 gems). The ginger
  cat is still free.
- **Buy one, press USE, and it lives in your hideout** in place of the cat: same rounds, same naps, and you can pet it. It's
  yours for good. Party mates visiting your hideout see it too.
- **New sounds:** the dog barks and pants, the fox yips, the raccoon chitters, the rat squeaks, the robot dog beeps.
- Bug fix: the cat floated a little off the floor when it stood, walked or sat. Its paws touch it now.
- Net version 66: the server restarts for the new shop list.

## 0.41.17 (Off the stairs)
The owner (2026-12-23): on Riptide the AI PMCs and bosses hang around the stairways, and the fights there are bad. "Stairways
should be something that they go to just like move around the map."
- **AI PMCs, Raijin, Ace, Orbit and their guards don't stop on or right by Riptide's stairs.** They never pick a spot there to
  patrol to, search, take cover, watch or wait, and if they end up standing there with nobody in sight they walk off. They
  still take the stairs to get around, still come up or down after you, and still shoot back if you meet them there.
- **The bosses mostly patrol the deck they're on**, and only now and then change deck.
- Bug fix: Raijin's patrols sometimes went from the lab up every flight of stairs to the quay and back.
- Scavs, Raiders, the other maps, and how anyone aims or how hard they hit: unchanged.

## 0.41.16 (Names and naps)
The owner (2026-12-23): give the cat more places to go with different paths picked at random, give everyone in the
hideout a name, and let you talk to them.
- **The cat gets about.** 19 different rounds of the hideout, picked at random: the traders, the stash, the garage, the
  den, the gym, the generator and more. It hops up onto the couch, the booth, a mess bench, the war table or the end of
  the bunk to nap. It gets off a seat if you or one of the crew sits there.
- **Everyone has a name:** Dozer, Gus, Dutch, Ollie, Sparks, Hollis, Rook, Finch and Knuckles (the traders keep
  theirs). It shows over their head when you're close.
- **Talk to them.** Walk up and press USE: they stop, turn to you if they're on their feet, and say something in a box
  at the bottom. Press again for more. A trader says hello when you come up to their counter.
- Looks only, nothing sent online.

## 0.41.15 (Behind the fog)
The owner (2026-12-23), on Frontlines' FPS: "just use the fog to our advantage".
- **Map pieces wholly behind Frontlines' fog aren't drawn.** The fog already cut off everything past a flat line 105 m ahead (about
  14% fewer triangles than without it), but what lay further out to the sides was still drawn. That's another 6% fewer triangles
  on average, and 196 compared views came out identical. How far you and the AI can see is the same.

## 0.41.14 (Lighter ladders)
The owner (2026-12-23): a friend's FPS on Riptide halved since the night before, look at Riptide and the Park.
- **Ladders are one piece each to draw.** Every rung was drawn on its own: Riptide's 53 ladders were 968 objects and 4 in 10 of
  all its draw calls, and the Park's had doubled with the new stairs and halls. They look the same.
- Nothing from the last day halves the FPS in tests: 0.40.61 and 0.41.12 cost about the same on Riptide, the Park about a
  tenth more.

## 0.41.13 (Mutt heads)
The owner (2026-12-23): the Mutt, the cheapest rifle, hit far too hard in the head.
- A Mutt headshot does 36 instead of 60. Up to about 35 m it takes 3 to a bare head, 4 through an Old Helmet and 5 through a
  Combat Helmet (it was 2, 3, 3). Body damage stays 30.
- Net version 65 (gun damage).

## 0.41.12 (Full screen)
The owner (2026-12-23) said yes to a full screen setting for the computer version, which opened in a small window.
- The computer version (Windows / Steam) now opens full screen.
- F11 or Alt+Enter switches between full screen and a window, and so does "Full screen" in OPTIONS and the pause menu.
  The choice is remembered. Browsers and phones are unchanged.

## 0.41.11 (Glass jaw)
- **Grenades smash windows** (owner, 2026-12-23, picked "smash the glass and fly through"): a grenade thrown at a whole window used
  to pass through it without a mark or a sound. The pane breaks where it goes in, everyone in the raid sees and hears it, and the
  grenade flies on at the same speed. On every map with glass (Riptide and Frontlines), players' and AI's grenades alike.

## 0.41.10 (Solid ground)
The owner (2026-12-22): "do a big sweep of those two maps for any hitboxes, any inconsistencies in the map ... I don't want you to
check the same stuff". Five kinds of checks the older sweeps never did, on Riptide and the park: a real player walked, jumped and vaulted
over all of both maps, lay down at walls, threw grenades, and every container, switch, door and extract was compared with its drawing.

**Holes and ways out**
- The park's staff tunnel had no floor under its stairs' top landing: you fell out of the world there.
- Riptide's edge wall could be climbed from a container, and past it you fell off the map. An invisible wall goes on up, as in the park.
- You walked on nothing at both ends of Riptide's lab (the sea bed showed through), and the bridge tower's lowest stairs were
  drawn up to 0.9 m under where you walked. Both are drawn where they are solid now.

**Getting stuck**
- 35 crates, lockers and chests stood off a wall by less than a body's width: jump in and you were wedged, or put out on the
  roof. They stand against the wall now (`LOOT_NUDGE`, checked by `tools/loot_slots.gd`), and getting unstuck looks for a floor on
  your own level first (`BoxMap.free_spot`). The same for the hotel lobby's armchairs, a pipe stack on the quay and some drums.
- The ship's engines and the cable drums on the quay stop you where they're drawn, not up to 0.7 m off.

**Seeing and shooting**
- Lying down and turning to a wall put your eyes in it: you saw, and shot, out of its far side. They stay on your side now.
- Vaulting under a beam ducks your view under it instead of through it.
- A grenade thrown with your nose to a wall went off inside the wall and hurt nobody. It starts on your side of it now.
- Bullets fly on out of the park instead of leaving marks in the air at its edge. A small invisible block by the impound door is gone.

**Looks and sound**
- The power switches (sub bay, lifeboat, pilot boat, monorail) are a control box with a lever on a post, solid to players. They
  were plain yellow blocks hanging in the air.
- Extract masts fit under their roofs: the staff tunnel's stuck up out of the ground above it. The lifeboat's painted square is on its deck.
- Steel decks, the lab and paving sound like metal and concrete on both maps, not earth. Chests' lids open clear of the wall.
- The map shows THE WORKS when you're down in it, as it does for Riptide's decks.
- Net version 64 (both maps' shapes).

## 0.41.9 (What's in the box?)
Ming's boxes (owner, 2026-12-23: "add like an actual gearbox, like drawing of it" and an opening that is "more dopamine
rewarding"; the odds are the owner's pick, "same value, less junk"). Prices are the same.
- **New odds**: Gun Box 70% grey, 25% green, 5% blue (was 75/25/0), and every gun Ponta sells is in it: the Mutt, Viper, Hornet,
  Brawler, Jolt and Talon never were. Gear Box 75% green, 25% blue (as before). Loot Box 15/38/35/10/2, grey to gold (was
  30/30/25/12/3): half as much grey junk. Inside a rarity every item is equally likely, and new items join by themselves.
  Boss guns and gear stay out. What comes out is worth about the same on average as before. Net version 63.
- **Ming's screen shows the boxes**: a big picture of each (made from the same models that open), the lid lifts while you point
  at one, a bar split by how likely each rarity is, and every item or rarity that can be inside with its picture and chance.
  His boxes use the whole screen; the empty "sell to Ming" column is gone. Small pictures in the trader column beside the stash too.
- **A better opening**: the box drops in with a thud and rattles, then the light inside climbs from grey to the rarity of
  what's in there, a note higher each step, so a rarer item takes longer and you hear it coming. Then a burst that gets bigger
  with the rarity, confetti for purple and gold, the rarity on a tag and the worth counting up. Five new sounds.
- About 2.6 s for a grey item and 3.8 s for a gold one before TAKE IT, and still one box at a time. No spinning reel, and the
  light never goes past what's really inside (STORE_RULES.md section 5). One soft flash, nothing strobes.
- Tools: `tools/render_box_pictures.gd` (the pictures), `tools/make_box_sounds.py` (the sounds).

## 0.41.8 (Leaner lab)
- **Site Zero's lab holds less top loot** (owner, 2026-12-23, picked "trim the lab loot only"): one full lab run brought home
  about $310k, over twice what Bon or Volt pay, and the halls alone about $92k without fighting Raijin. Raijin's room: legendary
  valuables 25 -> 10, epic 35 -> 25. The lab halls: epic 10 -> 4, Exion Orders 12 -> 6, Military Chip 8 -> 4. A full run now
  brings home about $277k and the halls about $73k (simulated, everything looted and got out alive).
- The Formula ($100,000), Raijin's gear, NINE's files and every other place on every map are unchanged.
- Net version up (loot changed).

## 0.41.6 (Big piles)
- **Opening your inventory beside a big pile of dropped items no longer stalls the game** (owner, 2026-12-23: check the speed
  with lots of dropped items). Listing 60 of them took about 0.2 s on the test machine; it now takes a few thousandths.
  Everything lands in the same place on the list, and the items on the ground look and loot as before.

## 0.41.5 (Man down)
The last of three updates from the whole-AI review (owner, 2026-12-23). After this the AI is locked: only aim and burst numbers
change unless the owner asks.
- **Patrols notice bodies**: a scav, Raider, trooper or guard that comes across one of its own dead (18 m, in its view) stops,
  calls it out, looks around, and is wary for 30 s, as are its friends close by (they spot you faster). It doesn't learn where
  you are, and each body is found once. Bodies of ones that died beside friends in a fight don't count. Not bosses, sniper
  scavs or AI PMCs.

## 0.41.4 (Hunter and commander)
The second of three updates from the whole-AI review (owner, 2026-12-23). No health, damage or aim changes.
- **Ace is the hunter**: longer rushes, short breaks, and at the end of a rush he often comes round your side instead of pausing.
- **Orbit is the commander**: stays 20 to 35 m off where there's room, backs away if you come closer, keeps firing at where you
  ducked and sends his guards in more often. With no guards left he comes himself.
- **Bloxov stops hiding so much**: within 35 m he shoots back instead of ducking from your shots, as AI PMCs have since 0.40.95,
  and stays hidden 4 s at most unless he's healing. In 20 s test fights he's out of sight 8 s (was 15) and hurts you about as
  much as an AI PMC (he hurt you less than a scav).
- Test fights with their guards: Raijin is still the hardest, then Ace (as before), then Orbit, who hurts you about 40% less
  than he did, from farther off.

## 0.41.3 (Reloading!)
The first of three updates from the whole-AI review (owner, 2026-12-23: "Everything here is good ... continue on with the
plan"). No health, damage or aim changes.
- **Sniper scavs duck.** Hit, one gets a shot off (within 1.5 s), then goes out of sight on its perch for 2-4 s and comes up
  somewhere else; the same after two shots from one spot. No scope glint while it kneels. In 25 s of being shot at it's in view
  about 12.5 s (was 22.8) and fires about 4 shots (was 7).
- **Everyone runs from grenades** once one lands by them: out of its reach or behind a wall, then they fight on from there.
  Raiders, AI PMCs and bosses react in about 0.5 s, scavs in about 1 s, and 1 scav in 3 freezes. Volt goes to the other side
  of his tower. They used to only shout.
- **Enemies reload** after a full magazine: about 2.5 s without a shot, behind cover if there's some a few steps away, with a
  sound and the hand movement. They don't rush you with an empty gun. Not bosses or sniper scavs. In 20 s test fights Raiders
  and AI PMCs hurt you about a quarter less (48 fights each, noisy).
- Online the server tells screens about a reload in the AI's flags (`Scav.NET_RELOAD`); the net version stays the same.

## 0.41.2 (Don't go yet)
The owner (2026-12-22): "make it vary but balanced but all them leave past 5 mins, 5 mins is minimum". Before, most AI PMCs were
gone by 5:00, because they went home as soon as their route was walked or their pockets were full.
- No AI PMC heads for an extract before 5:00, whatever happened to it.
- When they leave is spread evenly from 5:00 to 85% of the raid (8:30 on Frontlines, 12:45 on Riptide, 10:12 on the Park): each
  of a raid's AI PMCs gets its own share of that time, so they go one by one.
- Done with its route before then, one takes another route nearby, to places it hasn't been to. Still at most 4 items each.

## 0.41.1 (Room to breathe)
The owner (2026-12-22): are the "spawns on riptide ... too close"? Measured: the nearest other PMC started under 100 m away in
58% of Riptide raids and 45% of Park raids (Frontlines: never). The owner picked starts at least 100 m apart and planned AI PMC
routes for both maps.
- **Riptide and the Park: every two of a map's 8 starts are at least 100 m apart** (the closest were 68 and 70). On Riptide
  three of the five on the west shore moved, one of them to the fuel depot in the north-east. The Park's go round its whole
  edge. New there: the north-west corner, the lake side by the studios, the Splash Zone.
- **16 planned routes on each map** for the AI PMCs, two from each start, through 3-5 places to an extract they can walk to.
  In 5 whole raids a map they wandered less (Riptide 5.9 to 3.5 places set off for, the Park 8.0 to 6.7), searched as many
  containers and spent about twice as long fighting.
- `gen_park.py` keeps the old starts for its scatter (`SCATTER_STARTS`), so moving a start doesn't reshuffle the bushes.
- Net version 61 (the starts).

## 0.41.0 (Shellfire)
The owner (2026-12-23): "u can pack this as a big 0.41 update". The war reaches Riptide's shore, the lab shows what went wrong
in it, and The Works under the park has its own enemies.

**The shore.** The owner (2026-12-22): "make ... the shore of riptide look more war torn. I think war torn shore for riptide makes
sense a lot", and picked all of the plan's pieces:
- **A quay crane is down** across the water, its boom's tip on the ship's rail: a fifth way onto the Leviathan, out in the
  open, with bent plates to stop behind. The stumps of its legs and its machinery house lie on the quay.
- **Harbor Tower's corner is shot away** on the top two floors. The roof and floor 5 hang down into the floor below each, so
  the roof, floor 5 and floor 4 have a way between them that isn't a stairwell, with a view over the port.
- **Shed 1 took a shell**: half its roof and a piece of both long walls are gone, so you can cut straight through it.
- Four shell craters with broken paving thrown up round them, two burnt-out lorries, six sandbag walls and heaps of rubble on
  the port's open ground: cover where there was none.
- The kiosk in front of Harbor Tower's front door moved over: the AI couldn't get in that way (it went 100 m round).
- Burn marks no longer draw as long stripes on the ship's rail and decks.

**The lab.** The owner (2026-12-22): "we should have some of those like pods in the lab be like destroyed too, to show that the like
science experiment went wrong. Like we need to leave hella like signs and Easter eggs of that."
- Two of the four big tanks have burst and one is cracked and drained. Small pods line the ring round the hall: some still
  glow, some are dark, some are broken open from the inside.
- Signs of it everywhere: a status board, breach warnings, memos, an empty cell with a tally on its wall, stopped clocks,
  footprints to follow (two sets, and one of them grows), and ducks.

**The Works.** The owner: "yeah we need enemies in the works for sure", "raiders and scavs more on outskirts and the volts troops
more on inner part".
- A scav and a raider start in its outer rooms and more come later; three of Volt's eight troops hold the machine hall (at the
  start, 3:20 and 6:40). They were moved from the rest of the park: its total stays the same.
- AI looking for a room to shelter in no longer picks one on another floor of its area.

**Fixes and speed** (a sweep over the new shore, the blast and the lab)
- The lab's dark pods and cracked tank stop people and shots, lamps no longer hang under missing roofs or in the hold's air,
  and rubble no longer has an invisible wall over its low corners.
- Riptide draws about an eighth fewer triangles: faces hidden inside other pieces are left out, and sandbag walls have simpler
  hit shapes.
- Net version 60 (Riptide's shape and routes).

## 0.40.99 (Smaller bags)
The owner (2026-12-22): "do u think some of them are too big?" Yes: the bags dead enemies leave are a fifth smaller, bosses' an
eighth (a duffel is 0.96 m long, was 1.2 m; a boss's 1.06 m). The box you aim at to search one fits the new size.

## 0.40.98 (Everybody's bag)
The owner (2026-12-22): "make sure we do a bag type for each type of enemy, theres a lot like depending on the maps".
- **Fifteen bags, one for each kind of enemy**, in what they wear. PMCs: the green camo duffel; Bloxov: black and gold.
  Frontlines: Raider (black and olive, a red band), Sniper (burlap with leaves, was a scav's backpack), Bon (grey camo, red belts).
  Riptide: Deckhand (an orange dry bag, its mouth rolled up), Trooper (slate, boxy), Guard (black, steel corners), Raijin (purple,
  a bolt), Ace (sand and leather, a gold star), Orbit (black and camo, a ring).
  The park: Volt's Trooper (blue tool bag), Guard (black and yellow), Spotter (low and olive, blue clips), Volt (yellow, a bolt).
- Scavs still leave their backpack. None of the bags shows what's in it.

## 0.40.97 (Bagged up)
The owner (2026-12-22): a dead body "needs to be a bag. It doesn't make sense being a pile of loot": you see a rifle and a vest
lying there, "you think that's what you're getting, and then you just get beans".
- **What a dead PMC, raider, guard or boss leaves is one closed kit bag** that shows nothing of what's in it: green for a PMC, tan
  for raiders and guards, black and purple for bosses. Searching it throws its top open. A dead scav still leaves its backpack.
- What's in it, how it's searched and its layout are as before.
- `art_source/scripts/make_kit_bag.py` (was `make_gear_pile.py`), `scripts/kit_bag.gd`, `scenes/kit_bag.tscn`.

## 0.40.96 (Blast Radius)
The owner (2026-12-22): "maybe even a blasted part of the boat because of the failed science experiment lore", and picked "all
eight bad ones" for the stairs and "hotel and ship" for the long halls. The ship's half:
- **The blast**: Raijin's tank burst and took the ship with it. One hole goes up from the lab's hall through the engine room,
  the hold and the main deck and out of the port side over the water. The torn decks hang down into each other, so you can
  climb from the main deck to the hold and the engine room. The last one hangs over Raijin's hall: from its end you drop in,
  and there is no way back up.
- **The ship's four closed stairwells have ways out**: the bow stairs onto a new service deck over the lab, the tower's stairs
  onto new stores and a gallery to the observation room, the grain headhouse onto a fire stair down to the quay, and the ship
  loader's stairs lost their walls.
- **No more views down the whole ship**: three more bulkheads across the engine deck (209 m clear before, 89 m now), seven across the
  side passages (166 m before, 84 m now) and crates along the hold's sides, the doors never in line.
- Two more loot spots, one in each new part of the lab.
- Net version 59 (the map's shape and routes).

## 0.40.95 (AI PMCs hit back)
The owner (2026-12-22): "AI PMC too stupid still?" Measured: in 96 test fights each, an AI PMC landed 3.8 hits a fight and
won 5, a Raider 11.2 and 20. It aimed worse than a Raider and hid for 3 s from every shot. The owner picked all three changes;
this is the first (planned routes and starts farther apart on Riptide and the Park come after the map rebuild).
- AI PMCs aim like Raiders (85 / 50 / 30% near / far / very far, was 70 / 35 / 20), and being shot at no longer costs them aim.
- A player closer than 35 m they press: they shoot back and come after you instead of ducking away from every shot. Farther
  off, and against other AI, they use cover as before. They still take cover to heal.
- Now about 11 hits a fight and 13 wins in 96.
- Bloxov has the same aim as any AI PMC, so he gets it too; how he fights is unchanged.

## 0.40.94 (Animations remade)
The owner (2026-12-22): "look into all animations and remake them with blender if they are bad". They picked all
six that were, and "enemies fall down too". Made in Blender. Every heal and reload takes exactly as long as before.
- **Medkit and trauma kit:** the kit opens on your palm. Scissors and tape in the lid, dressings and pills inside; you
  take out a dressing, bind your forearm, take the injector, use it, and shut the lid
  (`art_source/scripts/make_fp_medkit.py`).
- **Magazine reloads** (every rifle, SMG and pistol but the Lancer, Arclight and Jolt): the gun turns so you see the
  magazine come out, a new one come up in your hand and click in. Pistols drop a whole magazine, not just its foot. From
  empty you see the handle or slide worked.
- **Mauler and Brawler:** the gun rolls over and each shell comes up in your fingers and goes into the port. Loading more
  than one, the hand goes straight back for the next instead of back to the gun each time.
- **Dying:** players fall one of three ways, picked by where the last shot came from: onto the back, onto the knees and then
  the face, or folding up sideways. The gun drops out of their hands (`art_source/scripts/make_falls.py`,
  `BodyPose._fall_down`). It takes 0.85 s (was 0.5 s, stiff).
- **Enemies** fall the same ways instead of bursting into cubes the moment they die; then their backpack or gear pile takes
  their place in a little dust (`scripts/fallen_body.gd`). What they carried can be looted from the moment they die, as before.
- **Vaulting and reviving, seen on others:** a vault goes over on one arm with the legs swinging through; reviving, they bend
  over with a foot forward and press down with both arms.
- Reload sounds follow the hands (`GunViewModels.reload_sounds`). Clips: `art_source/scripts/make_fp_reloads.py`.

## 0.40.93 (Room service)
The owner (2026-12-22) picked "all eight bad ones" for the stairs and "hotel and ship" for the long halls. The park's half:
- **Three more stairs with a way out halfway**: the Lift Hill (a catwalk under the climbing track), the Sky Wheel's tower and
  the clock tower (a landing outside). Each has a ladder to the ground.
- **The hotel's lobby is open through every floor**, with a grand stair up the middle: over the fountain to the first floor, on
  to the second, back to the third, and a gallery round it on each.
- **The hotel's corridors bend**: upstairs they step sideways four times, on the ground floor once in each wing. The longest
  corridor view was 170 m on every floor; now 36 m upstairs and 57 m on the ground floor.
- Eight deep suites, a linen store and an ice room on each floor. As many loot spots as before. Lamps in the
  corridors, rooms and galleries: it was dark in there.
- Net version 58 (the map's shape and routes).

## 0.40.92 (The Works)
The owner (2026-12-22): "The tunnel in the park is so bad, dont make it just one big ass long hallway give it some depth to it,
have rooms, multiple routes", and "the stairway loops are bad game design". Picked The Works and the open decks from pictures.
- **The Works**, under the park where the staff tunnel was: a machine hall on two floors (a flywheel taller than the catwalk, a
  winding drum, generators, a boiler), lockers, a break room, a costume store, a winch room, a control room, a pump room and a
  loading bay with the Staff Tunnel extract where it always was.
- **Three ways in**: the Hub's stairs, a new stair in the coaster station, and the Drop Tower's stairs, which go on down.
  **Two ways on to the extract**: past the pumps, or through the upper passage and the control room.
- Eleven more loot spots down there. No enemies of its own yet.
- **The Drop Tower's stairs** stop at an open deck every 10.5 m (winch deck, balcony, ride controls, top): you go round the
  deck to the next flight. Every deck also has a ladder up from the one below. Look-outs at every turn. Volt has the same spots
  on top and on the balcony. The seats now hang on rails outside the decks.
- Boards over every door say where it goes; the rooms have their own lamps.
- Net version 57 (the map's shape, loot and routes).

## 0.40.91 (Drop it)
The owner (2026-12-22): what you drop should be the actual item, and "when you're walking past items on the ground and you're
in your inventory, it'll show you the dropped items, and then when you walk past them it'll stop showing them".
- A dropped item lies on the ground as itself: a rifle with its scope on, a medkit, a gold bar. Things dropped in one spot
  lie beside each other instead of going into one "Dropped Items" bag.
- In a raid the inventory has an ON THE GROUND list: every dropped item within 2.5 m of you (not through walls), together,
  updating as you walk. Drag things off it or onto it; TAKE ALL takes what you have room for. While you loot something it's
  under what you're looting. The use key on a dropped item opens it.
- Bodies and containers are searched as before, with the same layout.
- Online everyone sees the same items; if two players grab one at once, the first gets it. Net version 56.
- New: `scripts/ground_item.gd`, `ground_item_look.gd`, `ground_list.gd`; models from `art_source/scripts/make_ground_items.py`
  (about 1.7 MB, downloaded in the background with the maps). Pictures: `tools/ground_items_view.gd`.

## 0.40.89 (Gear piles)
The owner (2026-12-22): "we need to give dead ppl other than scavs proper dead body bags, right now it looks so ass". They
picked a pile of gear and a packed rucksack together out of six looks, "but make them more on the ground".
- Dead PMCs (players and AI), raiders, guards, troopers and bosses leave their gear lying low on the ground instead of a
  plain green box: a full rucksack on its back, with a vest, helmet, gun, boots and magazines round it. Green and grey
  for PMCs, tan for raiders, guards and troopers, black and purple with a gold bar for bosses. Scavs and snipers keep
  their backpack. Modelled in Blender (`art_source/scripts/make_gear_pile.py`). The pile is always the same few things.
- Searching one works as before, with the same layout; the rucksack's lid is thrown open.
- It lies along slopes and stairs and turns so its ends aren't in a wall (`scripts/gear_pile.gd`; looks only).
- A dead player falls first, then the pile takes the place of their body.

## 0.40.88 (The Jolt)
The owner (2026-12-22): "how does he shoot so fast at close range?" about Volt, and asked for a really good new pistol for
him. Picked the heavy revolver from three looks.
- **The Jolt**, an Advanced pistol (blue, Ponta level 3, worth $12,000): a heavy revolver with Volt's yellow in its rib.
  34 damage, 61 to the head, 240 shots a minute, six rounds, 2 s reload, Pistol Rounds. 3 body shots with no armor, 5 through
  Heavy Armor. Quicker than the Viper to kill, slower than the Hound.
- Its own reload: the cylinder swings out, rounds go in from behind, it snaps shut.
- **Volt** draws it instead of a Stinger. He used to fire bursts of 2-4, faster than a player can click that gun. Now it is one
  30-damage shot every 0.65 s, about the same danger. His body has the Jolt half the time, and always the Arclight.
- Its inventory picture is in the new gun picture style (0.40.85).
- Net version 55 (new item, trader stock, Volt's sidearm).

## 0.40.87 (Open the box)
The owner (2026-12-22): the workbench and truck screens "still look super outdated", and Ming's boxes need "an animation
of a box opening ... to prevent spam and make it more natural". Prices, recipes, odds and the server are unchanged.
- **The truck:** the truck itself, lit and turnable, with the parts still missing as a faint outline; a card per part with its
  picture, what it takes as little pictures that fill up, its price and BUILD; the haven's price as a bar; what starts over and
  what you keep side by side. (`truck_preview.gd`, pictures by `tools/gen_truck_part_icons.gd`)
- **Workbench:** a tile per recipe that says how many you can make, and the picked one big on the right with its parts, how
  many to make, and CRAFT. All twelve recipes fit on one screen.
- **Materials locker:** the same look: a tile per material with how full it is.
- **Ming's boxes open:** the box rattles, the lid flies back and the item rises out in its rarity's colour, then TAKE IT: about
  two and a half seconds a box, and no other box can be bought until it's taken. The item is in your stash before the lid moves,
  so nothing is lost by closing the game. In PvP the box rattles until the server answers. Three boxes, modelled and animated in
  Blender (`art_source/scripts/make_ming_boxes.py`, `box_opening.gd`).
- **Fixed:** a built part's "On the truck." was written one letter per line, which pushed the other parts off the screen.
- `tools/bench_view.gd` takes pictures of all of it.

## 0.40.85 (Gun pictures)
The owner (2026-12-22) wanted guns in the inventory to match the other items, and picked "A Finished" out of five looks.
- All 12 guns and 12 attachments have new inventory pictures: the same shapes and colours, with round barrels, screws,
  ribs, grooves and wood grain. Each attachment tier is its own drawing now, not a recoloured copy. The red dot and holo
  sight are turned so you see their window.
- Only the pictures changed. The guns you hold, and everything they do, are the same.
- Made by `art_source/scripts/make_item_guns.py` (Blender), next to `make_items.py`; `tools/item_models.gd` reads them.

## 0.40.84 (No more spam)
The owner (2026-12-22): "make sure there's a system to prevent glitches from spamming any button too much". Nothing
plays differently at normal speed (apart from stances), and nothing changes for the server.
- **Crouch and prone get slower the more you spam** (owner picked it over a stamina cost): you can switch again after
  0.25 s (crouch or stand), 0.6 s (going prone) or 0.8 s (getting up from prone). The 3rd switch in a row takes 1.5x,
  the 4th 2x, the 5th and on 2.5x; 1.5 s without switching starts over. A press during the wait happens when it ends.
  Standing up also rises your view that slowly. Going down your view moves at the plain pace, so it can't hang up high
  over a body that's already down. Jumping and sprinting up from a crouch wait their turn too.
- **PvP stash:** buying, selling or moving things very fast could pass the server's limit, which dropped changes for
  good. Now a burst goes straight through, and past that the newest stash is sent a moment later.
- **Ming's boxes in PvP:** pressing again before the box answered bought another and could set the stash back. One box
  at a time now.
- **Raids:** tapping reload or heal over and over could use up the limit that also reports your finished heals to the
  server. The extra reports are no longer sent.
- **Reviving:** tapping F by a downed teammate could make the server miss the revive. Starting again now waits half a
  second.

## 0.40.83 (Frontlines, four fixes)
The owner (2026-12-22) picked "Build all four" from the last sweep's list.
- **Railway:** the bridge in the west that crossed flat grass is gone; the track runs straight on. Both side tracks at the
  depot end in a buffer stop, which is also a bit of low cover (`siding_buffers`).
- **Doors:** furniture stands clear of six doors that used to swing through it: the police front desk, a kitchen table in the
  old quarter, desks in two rooms upstairs at the school, a bed on the hill, and a crate upstairs in the town hall.
- **Wreck piles:** you no longer bump into empty air next to fallen beams and roof slabs. The invisible block follows the pile
  (`tilted_steps`, `close_prop_gaps`) and is only tall where something tall stands. Shots already went by the drawn shape.
- Net version up: the map's collision changed.

## 0.40.82 (Playtest fixes)
From the owner's playtest list (2026-12-22).
- A gun on a body's loot screen keeps its shape: the Mauler and other one-row guns were drawn twice as tall.
- Descriptions that didn't match: the Brawler no longer says it fires as fast as you click; Sniper Rounds list the
  Arclight; the Holy Grail and Graphics Card no longer claim to beat things they don't; Med Parts sell to Supreme.
- Names too long for their space (the stash upgrade at The Big Don, rows in crafting, the locker and quests) wrap onto
  a second line instead of being cut off.
- Volt's scope no longer glints. Ordinary snipers' still do.
- The camera no longer drops for a moment each time you step up a kerb, stair or lump of rubble, and stepping down one
  no longer dips the view or thuds like a landing.

## 0.40.81 (Guns follow the aim)
The owner (2026-12-22): "the guns can tilt up and down, but like make sure it works properly".
- Other players' guns and arms point up and down with where they look, standing, crouched and lying down (0.40.73 left them
  level). While sprinting, or right up against a wall, the gun stays where it was.
- Enemies point theirs at what they shot at, so a sniper in a tower aims down at you.
- Pistols and SMGs are held further out, so you can see them in front of heavy armor.
- Arms no longer creep a few centimetres out of place on characters that have been around for a long time.
- Looks only: hitboxes, aim and damage didn't change.

## 0.40.80 (The way out)
The owner (2026-12-22): the ending of an expedition was "super bare bones"; make beating the game a proper cutscene,
with "a little bit of that safe haven... a bunch of NPCs there, like a nice little market". Looks and sound only:
the parts, the price, the wipe and the points are as they were. Nothing changes for the server.
- **A new ending, about 40 seconds:** the truck rolls out of the garage at dawn while the crew waves you off, goes down
  the ramp into the sea, crosses open water towards the haven's lights, and drives up into its harbour. Then you walk
  in through the gate and the market as your own character (in the skin you wear), and the camera lifts over the
  lights to the lighthouse and fades to black: OUT OF THE WAR.
- **The safe haven:** a harbour town behind a wall, with ten market stalls, a soup kitchen, a square to eat in,
  strings of flags and lights, and about 40 people serving, shopping, eating, talking and walking through.
- Its own music, written to the shots, and the sound of the crowd. Any key or a tap skips to the end card.
- In the browser the haven downloads in the background, so the game still starts as fast.

## 0.40.79 (Better fists)
The owner (2026-12-22): "Fists look so awkward especially when running ... the arms look just so weird."
- A new fist shape: a closed gloved fist with knuckle pads, which carries straight on from the forearm.
- On guard the thumbs tip inward and you see the backs of your hands.
- Running, the arms pump like a runner's: one fist comes up and in while the other drops out of view.

## 0.40.78 (The Mutt)
The owner (2026-12-22): picked "Build it, call it the Mutt" for the missing starter rifle, then asked for its own shape
instead of a worn Hound.
- **The Mutt**, a Starter rifle (grey, Ponta level 1, about $12,500): one shot per click, 30 damage, 60 to the head, 260
  rounds a minute, 15 rounds (22 extended). Loses to the Wasp in a room, better than it from about 30 m, always behind the Hound.
- Its own look: a home-made bullpup of bare, rusty sheet metal. Takes the Hound's attachments and Rifle Rounds, which Ponta now sells at level 1.
- Found in lockers and the gun store. No enemy carries one yet.
- Net version 53 (new item, trader stock).

## 0.40.77 (Raid background noise)
The owner (2026-12-22) asked for some noise in the back during raids, with a way to mute it.
- Raids have a steady, quiet sound of open air. It is fainter indoors and dips in fights, like the rest of the ambience.
- The old wind was mostly too deep for laptop and phone speakers, so raids could sound silent. It is still there.
- Mute it with the **Ambience** slider (OPTIONS, or MIX next to Volume in the pause menu).

## 0.40.76 (True hitboxes)
The owner (2026-12-22): "change the ramps to stairs where they make sense", on Riptide too, and hitboxes on "every model and
material on all the maps ... actually matching as it visually shows ... as pixel perfect as possible". The park had its turn in 0.40.75.
- **Riptide hitboxes:** tanks, reels, drums, shelves, railings, cranes and pipes collide with the shape you see, and shots go
  through the gaps you can see through. Beams and pipes overhead stop shots now. Mismatches are down by about 75%.
- **Riptide stairs:** the footway to the pier, the way onto the first barge and the slipway's scaffold are steps. They still walk
  smoothly. The cart ramp to the pier stays a ramp.
- **Frontlines hitboxes:** you stand on the roads, pavements, car parks and track beds instead of 5 to 40 cm inside them. Kerbs,
  train cars, hay, barriers, canopies, awnings and roof edges are solid where they are drawn. Mismatches are down by about 60%.
- **Enemies** step up kerbs without stopping at them.
- Net version up: both maps' collision changed.

## 0.40.75 (Park sweep)
The owner (2026-12-22): "in the staff tunnel here, there's just like a little area with like no textured place ... you can
just walk through and there's nothing", a big sweep of the park, more cover at its extracts, stairs where they make sense,
and hitboxes "as pixel perfect as possible".
- **The staff tunnel's stairwell** has its missing floor: half of it opened onto nothing. A rail closes the drop at the top.
- **Cover at every park extract:** buses, hedges and a kiosk at the Main Gate and the Bus Lot, containers, a lorry and
  barriers at the Service Gate, screens and luggage at the Monorail, windbreaks and crates on the Flume Outflow's pontoon,
  crates along the Staff Tunnel. The ground people can watch them from is down by about 70%.
- **Stairs:** the park's steep ramps are drawn as steps and still walk smoothly. Gentle slopes stay ramps.
- **Hitboxes:** walls, rides, roofs, railings and signs in the park collide with the shape you see. Shots go through the gaps
  you can see through. Spots where the two disagreed are down by about 90%.
- Net version up: the park's collision changed.

## 0.40.74 (Arm bob and fists)
The owner (2026-12-22): walking and sprinting "just looks so flat right now"; bob the arms, not the head, and "when you
have nothing out ... you should have your fists out in front of you as well". With an option to turn it off.
- Your gun, hands and held items now swing with each step, more when you sprint, and barely at all while aiming.
- With no gun you hold both fists up, and they pump as you sprint. Looks only: there's no punching.
- **Arm bob** in OPTIONS and the pause menu (on by default) turns the swing off, back to the small old wobble.

## 0.40.73 (See what they wear)
The owner (2026-12-22): make other players' animations "look like proper and natural ... go crazy with that", and make it
"visible what equipment each person online" has: "what backpack, what armor, what gun they're holding, all that stuff
needs to match".
- **Gear shows on the body.** Every armor, helmet and backpack has a model that fits all six characters and every skin
  (`assets/models/characters/gear.glb`, `scripts/worn_gear.gd`). Other players, AI PMCs and your character in the inventory
  wear what they really have on. The outfit's hat comes off under a helmet and its vest under an armor.
- KORR's frame backpack was only decoration: it's left off in raids, so a pack on a back is always a real one.
- An AI PMC's armor and backpack now come from its id, as its helmet did (same odds), so every screen shows the real ones.
  Bloxov's kit is dyed black.
- **Legs:** they step the way someone moves (sideways, diagonally, backward) instead of always running forward, the knee
  bends on the leg coming through (it used to bend the standing one), and the steps match the speed so feet don't skate.
- **New to see on others:** jumping, falling and landing, vaulting, swimming, reloading (the magazine comes out), loading
  shells, bandages and kits, drinks, pills, grenades, knife swings, reviving, the gun's kick, and bringing up another gun.
- At ease a gun points a little down; it comes level when they aim or shoot. A body tips over when it dies, forward if
  the last shot came from behind.
- **Scavs, raiders, bosses and AI PMCs** move the same way, and show patching up and searching with their hands. How they
  think and fight didn't change.
- Hitboxes didn't change. The net version is 50.

## 0.40.72 (Menu fixes)
Three menu things the owner reported (2026-12-22):
- Scrolling the mouse wheel in the pause menu no longer jumps you back into the game (the wheel counted as a "click to
  keep playing"). The same in the walkable hideout.
- Back in the hideout after a raid, the text and HUD are full size again. They stayed tiny until you opened and closed
  the menu: the hidden stash screen was measuring itself and shrinking everything to fit.
- SHOP sits on the left with your money, and TRADERS moved over with the other game buttons.

## 0.40.71 (Frontlines swept again)
The owner (2026-12-22): "can we do one more sweep of frontlines to make sure its all nice, swarm, use subagents".
Every building, floor, street and field was looked at from eye height, plus checks for invisible walls, doors and holes.
Looks and one missing hitbox: no layout, loot, cover or AI changes.
- **Signs:** the letter V looked like a U, so signs read "BLOXOU". It's five pixels wide now on every Frontlines sign, poster and
  safe. The station's lamp posts no longer stand across its name boards, and the NOVA tags are easier to read.
- **Soot:** a cloud of black dots hung in the air across the blown-out walls of the diner, the highway gas station and the
  garage. The soot stays on the wall round the hole now (`scorch_wall`).
- **Bunker:** you walked straight through the four shelves of supplies under the town hall. They're solid to players now.
- **Houses:** no toilet sign over a family's bathroom, no patches of upstairs wallpaper over downstairs doors, No. 7's roof
  is no longer blue gym floor, shutters no longer stand sideways out of the wall, the burnt floor upstairs no longer looks
  like a black hole, fallen front doors look like doors, and the farmhouse's isn't buried in its porch.
- **Other buildings:** stone poles in every corner of the bank's rooms, light lines across the barn's end walls, and a
  wedding arch in loose pieces at the town hall are fixed.
- **Outside:** the shops' pavement is paved (it was one bare cream slab), the land behind the waterfall slopes down
  instead of ending in a tall flat wall, no bushes grow through the depot's side tracks, and old tyres have a hole in the
  middle (they looked like frying pans).
- **Doors:** shut double doors no longer have a thin gap down the middle (every map and the hideout).
- Net version 49 (the bunker shelves are solid).

## 0.40.70 (Park gift stalls)

- The park: the little gift stalls no longer have a see-through strip in their walls.
- The park: stalls and food carts that stood on the paths now stand beside them.

## 0.40.69 (Backpack loot no longer vanishes)
The owner (2026-12-22): a playtester online put an AI PMC's loot in a medium backpack, dropped it for a small one, and
when they put the medium one back on "all the stuff in the medium backpack that he looted was gone".
- **Pressing the open key again while a slow server is still answering can't lose loot any more.** The server answered
  each press, and the second answer put the body on screen back as it was before the backpack swap just made: the
  backpack and its loot were on neither side, and the next thing taken made that final on the server. Now a body or crate
  is asked for once, and only the answer to the last one asked for opens anything (`NetRaid._asks`). Every kind of
  container had this, not only bodies with backpacks.
- A body you asked for just before one someone else had open is let go, so others can loot it.
- Test: online backpack swaps with late answers, there and back, counting every item on both sides. No net version change.
- Test: the scav patrol and bot-against-scav checks no longer fail now and then on bad luck.

## 0.40.68 (Assault gear only off Raijin)
The owner (2026-12-22): "Volt can't drop the assault armor or assault helmet because that's only from Raijin."
- **Volt** wears and drops Heavy Armor and a Combat Helmet now, the same as Bon. He still drops the Arclight and the Storm Cell.
- His health went from 300 to 360 to make up for the weaker armor, so he takes about as many hits as before.
- His guards, troops and spotters never carried Assault gear, and no loot roll gives it. A test now checks both.

## 0.40.67 (Gun tiers)
The owner (2026-12-22): "We need a proper gun system/structure I think it's missing". Picked "Tiers plus both fixes", then
asked for the sniper and SMG changes and left the exact numbers to us.
- **Four gun tiers**, and a gun's colour is its tier: Starter (grey, Ponta level 1), Standard (green, level 2), Advanced
  (blue, level 3), Boss (purple, never sold). The Wasp and the Mauler turn from green to grey. Ponta's cards and a gun's
  details say the tier.
- **Lancer**, now the Standard sniper: Ponta level 2, value 22,500 -> 18,000 (Sniper Rounds and the 4x Scope move to
  level 2 with it). Damage 90 -> 70, heads 180 -> 109 (60 through a new Combat Helmet). One headshot still kills with no
  helmet at any range; any helmet takes two. Three body shots through Heavy Armor.
- **Talon**, now the Advanced sniper and a bolt-action (was semi-auto): damage 45 -> 90, heads 173 (95 through a Combat
  Helmet), 5 rounds, 44 a minute, takes the 8x. One headshot kills through an Old Helmet at any range.
- **Arclight:** body 100 -> 95, so it no longer kills in one body shot; heads 200 -> 218, one headshot through a Combat
  Helmet at any range.
- **SMGs fade sooner:** the Wasp from 15-40 m to 10-30 m (down to 50%), the Hornet from 20-50 m to 10-30 m (55%). They
  win indoors and lose to the Hound from about 15 m.
- **Hound:** 600 -> 550 rounds a minute, damage stays 25. It tied or beat both SMGs on body shots even up close.
- **Shotguns:** a blast that hits the head and the body counts each part on its own, head pellets against the helmet and
  body pellets against the armor. One pellet in the head used to take the whole blast past body armor.
- Shotguns' RANGE bar is shorter, so it still reads below the SMGs'.
- Enemies' own damage is unchanged. Net version 53 (gun numbers, and the hit message says how much hit the head).

## 0.40.66 (Volt's troops, and a smarter park)
The owner (2026-12-22): "volt needs guards as well, and also like volts troops which are a bit weaker than raiders";
"that map is a sniper haven so make sure most ai stay inside", and Volt shouldn't be "standing still on the edge getting
sniped". The new enemies' numbers were picked from a table ("Yes, build both as shown"). Net version 47.
- **Volt's Guards:** two, always up on his tower: one at the top of the stairs with a Mauler, one on the middle balcony
  with a Wasp. 150 health, Light Armor, Combat Helmet, one heal, a Raider's aim; they always drop their gun.
- **Volt's Troops:** 8 a raid (4 at the start, 2 at 3:20, 2 at 6:40) at the bottom of the Drop Tower, the coaster station
  and the lift hill. 80 health, Light Armor, Old Helmet, one heal, 16 damage (Mauler 44), 3-shot bursts, 70% aim up close
  and 38% far; 1-3 Raider items, their gun 1 time in 5. The park has 23 scavs a raid instead of 31 (8 at the start, was 12).
- Both wear Volt's charcoal, yellow and cyan. They count as Raiders for XP and bounties.
- **Park enemies stay inside:** 9 in 10 start in one of the park's buildings and patrol its rooms; now and then they run
  over to another one. With no roof over them they run. They don't walk out to trouble more than 30 m away, and seen or
  shot from farther than that in the open they run for cover or the nearest building, shooting on the way as before.
  Test raids: 11% of their time out in the open (was 70%). Volt's two spotters still watch from the ground.
- **Volt** stands back from the rail, where you can't see him from below. Calm, he sometimes looks over it for 2-3 seconds.
  In a fight he steps up only when his next shot is ready, keeps moving, fires, and runs (faster: 5.2 m/s, was 3.8) to
  another lookout. Test fights: 1.2 s on one spot in your sight at most (was 4.7), and he shoots back more often.
  His health, damage, aim time and time between shots are the same.
- Other maps' enemies are unchanged (`tests/ai_same_check.gd`: the same, line for line).

## 0.40.65 (Gun skins)
The owner (2026-12-22): "do we have gun skins? Need to work on that", then picked "Yes, build all 12" from the sample
pictures, with these rules and prices. Looks only: no gun numbers changed.
- **12 gun skins** in a new GUN SKINS tab of the SHOP. Hound: WINTER, TIGER, COMMANDER, WILDWOOD. Wasp: DUST, TOXIC,
  HAZMAT, STARFALL. Lancer: NIGHT, AUTUMN, POLAR, DRAGON. Epics and legendaries have extra parts, and the legendaries
  and HAZMAT glow; five of them match a character skin of the same name.
- **Prices:** uncommon 200 tokens, rare 400 tokens, epic 600 gems, legendary 1,000 gems. Straight buys, nothing random.
- A skin is for one kind of gun and is yours for good. Press USE and it shows on every gun of that kind you hold, for you
  and for everyone else. Losing the gun doesn't lose the skin; whoever loots it sees their own skin or the plain gun.
- The iron sights look the same in every skin.
- Net version 46: the server checks who owns which gun skin.

## 0.40.64 (Frontlines fog)
The owner (2026-12-22): "On frontlines I want to add fog to it so you can't just kill ppl from anywhere."
- Frontlines has thick fog: clear up close, thickening from 35 m, and nothing at all can be seen past 100 m, scopes
  included. It's the same on every graphics setting. The sky is the same haze, so nothing stands out against it.
- The AI can't see through it either (only the two snipers could see further: 120 m before).
- Nothing past the fog is drawn, so Frontlines runs a little lighter.
- Net version 45: a game from before this would see through the fog.

## 0.40.63 (Rejoin a raid)
The owner (2026-12-22): get back into a raid after the game closes or crashes (rules picked from a plan). Net version 44.
- **PvP:** the server keeps your place for 3 minutes (was 2). Open the game again and sign in: "You're still in a raid"
  asks REJOIN RAID or GIVE UP. You come back to the same spot, health, gear, loot and kills. While you're gone your
  character stands there: enemies can hurt it now (before, dropping out made you safe from them). If it dies, or you
  don't come back or give up, your gear is lost and is on the body for others to loot (before, there was no body).
- **Solo:** the raid is saved every few seconds and waits, clock stopped, with no time limit. Same question, same spot,
  health, gear, time and extracts. Searched containers and dropped bags stay as they were, opened key doors stay open,
  killed bosses stay dead; ordinary enemies come in fresh. Giving up loses the gear, as closing the game did before.
- Fixed: online, squadmates could get different open extracts (they were put in order differently on each computer).

## 0.40.62 (Sign in, spectate, gear on your character)
The owner (2026-12-22) said yes to the three finishing touches, and picked "Around the body" for the gear slots.
No numbers or rules changed.
- **Title screen:** a SIGN IN FOR PvP button under PLAY (PLAY still needs no account). It takes you to the hideout with
  the PvP sign-in open. A remembered account shows as PvP: your name and signs in by itself. The Steam version also has
  SIGN IN WITH STEAM.
- **Spectating:** FIRST PERSON (the jump key, or the button) looks out of your teammate's eyes, with the gun and parts
  they're holding, their character's sleeves and gloves, and aiming when they aim.
- **Gear slots:** helmet, armor and backpack now sit beside your character, with both guns underneath. Looted bodies
  look as they did.

## 0.40.61 (Finished item pictures)
The owner (2026-12-22), on the blocky item pictures: "I like the way the old ones look, but they just don't look like
detailed or finished"; and yes to the backpacks and armor matching. Pictures only: no numbers changed.
- New inventory pictures for every item that isn't a gun or an attachment with its own gun model: ammo, mags, meds, food,
  helmets, crafting parts, tech, papers, keys, tags (Bloxov's too) and valuables. The shapes stay close to the old ones, now with round
  parts and real details (straps, buckles, labels, stitching, engraving).
- The Large Backpack, Raid Pack, Small Backpack and all three vests are redone in the same look, in the same colours as
  0.40.53 (green and grey army camo, black and purple for the best ones).
- The models are made in Blender by `art_source/scripts/make_items.py` (`item_kit.py` has the shapes); `make_gear.py`
  and the old models in `tools/item_models.gd` are gone.

## 0.40.60 (Bloxov)
The owner (2026-12-22) liked the idea of a super AI PMC named after the old kill feed bug, "once in like 5 raids", then:
"not give him better stats but instead just make him super smart", and picked "Yes, plus grenades".
- **Bloxov** takes one AI PMC's place in about 1 raid in 5, on every map. A raid full of real players never has him.
  No message says he's there: he wears black and gold, and his name is gold in the kill feed.
- His health, aim, damage and heals are any AI PMC's. What's different is how he fights: he moves side to side while
  shooting, changes cover after each peek, fires at the corner you ducked behind and comes round it, waits in ambush, keeps
  off shotguns, closes in on snipers, backs off to heal and comes back, watches other AI fight before he joins in, and
  throws a grenade (he has 2, the same as yours) if you sit behind one spot too long. He only knows what he sees and hears.
- He wears Heavy Armor and a Combat Helmet, carries a Hound with purple attachments and stays until the raid ends. His body
  sells for about $71,000 and has a new item, **Bloxov's Dog Tag** ($12,000). He counts as a PMC kill for quests and XP.
- Nobody can sign up as "Bloxov".
- In test fights (36 each) against a scripted player he won 13; an ordinary AI PMC won 3.
- Net version 43 (a new item and a new enemy).

## 0.40.58 (Riptide: rails on the last open stairs)
The owner said yes to railings on the three stairs that still had none ("if you feel like it would be good and match").
- The gangway up to the ship (both sides, joining the ship's own rail), the customs hall's stair and the cannery's
  office stair, in the same yellow bars. The holes in the floor over the two indoor stairs are railed too.
- The cannery's stair stopped 2 m short of the office deck, so you had to step off it sideways: it has a top landing now.
- The customs hall's stair moved 1 m east and is 0.2 m wider, so the AI still gets round the foot of the new rail and up.
- Navigation re-baked. **Net version 42** (the rails and the landing are solid).

## 0.40.57 (Bosses answer snipers)
The owner (2026-12-22), about Raijin taking shots from far away without doing anything, picked "Come at you, or get out
of sight".
- Raijin, Bon, Ace and Orbit, shot from beyond their guns' range (80 m), run at the shooter, well into range (about
  68 m), firing as soon as they can.
- If they can't get closer (no way there, more than 60 m to run, out of their area or too far from their guards), they
  get fully out of sight and lie low for 20 s, as other enemies do. Only then: up close they still never hide.
- Test on Riptide, sniped from 82-130 m for 20 s (72 fights each): 1.2 shots back before, 14.9 after; he stood still in
  view for 3 s or more in 16 fights before, 3 after.
- Volt and every other enemy: unchanged.

## 0.40.56 (Hands full)
The owner (2026-12-22) picked "Build items 1 to 11" from the big sweep's list of gameplay choices.
- **One thing at a time:** healing or drinking stops a reload. Climbing, vaulting or swimming stops one too, and a ladder
  or deep water stops a heal. No rounds are lost and you keep the med, also when you're downed partway through using it.
- **Gun swaps:** each gun waits out its own last shot, so the pistol comes out in the normal swap time after a
  bolt-action shot (it waited for the rifle's bolt, up to 1.5 s). Swapping back doesn't skip the bolt.
- **Phones:** hold an item still, then let go, for its options (use, split, sell, drop). The hint lines say so.
- **Hand-in window:** warns when a gun in the box has attachments or rounds, which go with it.
- **Jobs:** "Extract with $10,000 / $25,000" counts what you gained in the raid in PvE too, not the gear you brought.
- **Bandage:** its text no longer talks about bleeding (there is none).
- **AI PMCs:** out of sight of an AI they aren't allowed to chase, they get on with their raid after 8 s instead of standing
  there up to a minute (players: as before). They stay away from Riptide's three bosses and Volt's tower too.
- **The Park:** all 7 Raiders come: 2 at the start, 2 at 3:20, 2 at 6:40, 1 at 9:00 (only 5 came before).

## 0.40.55 (Riptide: real stairs, railings that meet)
The owner: on Riptide "there's a railing on the actual floor and the second floor going out and not actually connecting
to the ramp"; "a lot more of the ramps to be textured as stairs ... but keep them as a smooth movement"; "the railing on
the stair itself, make it connect all the way to the top".
- **Stairs:** every steel and concrete ramp on Riptide is drawn as a flight of stairs with yellow step edges: the
  ship's decks, drill floor, forecastle, stern and gangway, the moon pool, Site Zero, and every stairwell ashore and
  aboard. You still walk the same smooth slope (as on Frontlines). Only the wooden boards (the pier's, the barge's, the
  scaffold) stay ramps.
- **Railings:** the two boat door stairs had a level guard sticking out over the first 5.5 m; now one rail follows the
  stair from its foot to the landing and joins the landing's own rail. The stern stair's rails reach the barge plate's.
  Rails end straight above the top and bottom step instead of leaning past them.
- **New rail pieces where an edge stopped short of a stair's rail:** the pier door's platform, the landing at the top
  of Site Zero's inner stair, and hand rails joining the posts down the moon pool (you can see and shoot through those,
  and vault them).
- `stair_flight()` in `art_source/scripts/make_riptide.py` draws them all. Navigation re-baked. **Net version 41** (rails
  are solid, so the server has to have the same map).

## 0.40.54 (Bosses shoot back from afar)
The owner (2026-12-22): "Raijin was just literally standing still outside, taking all the shots, not doing anything ...
Maybe it's only from far away."
- Bosses (Raijin, Bon, Ace, Orbit) spot people from 60 m but can shoot to 80 m. Shot from in between, they never saw who
  it was and mostly stood there. Now, once in a fight, they see as far as they can shoot and fire back. Unaware ones
  still only notice you from 60 m. Other enemies already saw farther than they shoot: unchanged.
- Farther than 80 m they still can't answer; what they should do there is the owner's call.
- A smoke check that failed on luck now and then (a scav against an AI PMC) no longer does.

## 0.40.53 (Blocky backpacks and armor)
The owner (2026-12-22): "the large backpack and armour look so bad", then of the first new models "way too realistic for
bloxov" and "more blocky pls", then picked the army camo look. Pictures only: no numbers changed.
- New inventory pictures for the Large Backpack, Light Armor and Heavy Armor: plain square blocks in big-pixel camo
  (green, and grey for the heavy one), with straps, buckles, pouches, a square bedroll and a neck you can see into.
- Assault Armor and Raid Pack get the same shapes in black and purple.
- The models are made in Blender (`art_source/scripts/make_gear.py`, files in `art_source/items/`); only the pictures ship.

## 0.40.52 (Inventory character)
The owner (2026-12-21): "make the character on this page look similar to how it does on the characters page? and same
thing in game when your in inventory". Looks only.
- The character in the equipment column (stash and in-raid inventory) is drawn like the CHARACTERS screen's: faces the
  front on a dark box with a brass glow, showroom lighting with a shadow, breathes, and drag turns it. It fills the
  column's spare height; the screen is the same size as before.
- Code: both screens share `scripts/character_preview.gd`.

## 0.40.51 (The kill feed names the real killer)
The owner thought one AI PMC called "Bloxov" was winning every fight: the feed wrote that for every kill no PMC made.
- **Kill feed:** a PMC killed by an enemy now shows which kind did it ("Scav", "Raider", "Sniper", "Bon", "Raijin"...).
  With no killer (a fall, leaving) it says "Brisket died". Nothing about how the AI plays changed.
- Names moved to `scripts/kill_names.gd`, so the server can use them. Net version stays 40: same messages.

## 0.40.50 (Shooting on the run)
The owner (2026-12-22): "I feel like they can shoot when running away if we can pull it off without ruining AI
behaviour", then picked "tougher enemies more often".
- Enemies shoot on their way to cover: they turn to you for one quick burst at half accuracy, then turn back and run
  properly before the next. Raiders, Troopers and guards on 80% of cover runs, scavs and Deckhands on a third
  (`run_fire`). On those runs this replaces the long backwards walk while shooting (0.40.35).
- Unchanged: enemies sneaking round your side stay quiet, bosses and snipers, and AI PMCs (they already did it).
- Test fights (360 scav and Raider ones before and after): Raiders fire about 2 shots per fight on the run instead of
  almost none, and win about as often as before.
- `tests/boss_duel.gd` can put any enemy in the boss's place (`foe=raider run_fire=0.8`).

## 0.40.49 (The big sweep)
The owner (2026-12-21): "do another sweep of frontlines, riptide and the park and the hideout, as well as all the
mechanics in the game and the HUDS and check for bugs as well as improving things". Bugs and looks only: no numbers,
prices, quests or layouts changed. Most fixes have a smoke check.
- **Items:** a full backpack on a body can be taken with no backpack on (nothing happened before). A med you cancel, or
  have in hand as you go out, comes back to you instead of vanishing or going back in the crate. The right-click menu
  closes with the loot screen (online it could copy an item). Emptied bags go.
- **Raids:** going down, dying or extracting stops a reload; nothing hurts you once you're out; solo grenade kills
  count; no lying down on a ladder; letting go of 3 in the pause menu no longer leaves the med slot switching.
- **HUD and menus:** the pause menu fits a 720 px screen (it scrolls if taller), the raid timer stays in view with the
  inventory open, alerts sit under tips instead of on them, hints show your own keys, windows open on top and Esc
  closes them, sign-in says why it failed instead of "Connecting...", START RAID fits on phones, upgrade point text is
  right, the end screen's squad line stays current.
- **Maps:** windows an AI shoots out break for everyone online; a shot through two windows breaks both; Riptide's
  boat waits while a solo raid is paused; no creek sound where there's no creek; crows and leaves don't jump.
- **Hideout:** a full PvP stash no longer grows a row the server refuses (that stopped saving); unloading the free
  kit's gun in PvP works and its rounds stay free kit; a reward waiting for room arrives once you make some; dying at
  the range brings you back to the gun bench; party mates see range shots; trophy stars sit on their shelf.
- **Online:** grenade kills count for the thrower, every death is in the kill feed, slow loaders and players who
  reconnect get the bags, doors and windows from before they were in, a dropped player's crate is free at once, and a
  party can't queue while someone is still on the last raid's end screen.
- **Anti-cheat:** refuses broken positions and shots, crates opened from afar, shooting while down, dog tag farming, and
  two ways to copy items while extracting.
- **Enemies:** they no longer get stuck on doors (Bon pushed one for 50 seconds) or at kerbs, a bash whose target is
  gone no longer freezes them, AI PMCs skip an extract they'd have to swim to, and Volt no longer snaps back to his
  first lookout after a walk or backs off without firing.

## 0.40.48 (Top guns toned down)
The owner: with the best guns "you just like stomp everything". He saw the numbers and picked guns only.
- **Damage a hit:** Hound 28 -> 25, Hornet 24 -> 22, Reaper 30 -> 28. The full-auto rifles and the Hornet were far
  ahead of every other gun. One enemy at a time is as easy as before; taking on a group is riskier.
- The Hound still kills an unarmored target in 4 body shots or 3 to the head; the Reaper is still the best rifle.
- **Unchanged:** the Wasp, pistols, shotguns, snipers, attachments and armor (Heavy Armor still stops 40%).
- Net version 40 (gun damage, which the server decides).

## 0.40.47 (Smarter bosses)
The owner (2026-12-21): "the bosses are kind of stupid, especially when they get shot, like the new boss on the park map,
when he gets shot, he just runs away, he doesn't even shoot back"; Riptide's boss must stay the hardest.
- **Volt fights back.** A hit used to send him to the far side of his tower, where he couldn't see you (0 of 24 test
  fights had him fire back). Now he fires back first (about a second after the hit), then moves to another lookout that
  can still see you. He steps up to the rail in a fight, so he sees people much closer to his tower. Badly hurt he drops
  out of sight for 2-3 seconds, then comes back at you. He keeps looking for you for 25 seconds instead of going back
  to his patrol, and hits throw his aim off half as much. Health, damage and aim time unchanged.
- **Bon, Raijin, Ace and Orbit** weave from side to side while they fire instead of walking straight at you, fire at the
  corner you went behind, sometimes come round another way (a short way round only), and send their guards round your
  sides. Bon still never takes cover, still pauses and stays near his guards. Health and damage unchanged.
- Scavs, Raiders and snipers fight exactly as before (same-seed log identical with the boss settings off); the new
  settings are off for AI PMCs too.
- `tests/boss_duel.gd`: a report of one scripted player against any boss. Raijin wins 24 of 24 against the player Volt
  beats about half the time.

## 0.40.46 (BUY and QUESTS tabs)
The owner: buying from the stash screen means scrolling down, "it's like kind of out of the way". Picked "BUY and
QUESTS tabs".
- The trader column has two tabs. **BUY** (open first) lists what the trader sells; **QUESTS** has the job, the level
  quests and LEVEL UP. QUESTS shows "!" when a level is waiting or you have found items a quest wants.

## 0.40.45 (Viper and enemy shotgun balance)
The owner asked for a check of all the guns, enemies and damage, saw what was off, and picked which to change.
- **Viper:** 170 -> 200 rounds a minute. It cost twice the Stinger and killed no faster. Damage stays at 24.
- **Raiders, Troopers and AI PMCs with a Mauler or Brawler** hit for 50 (was 40): they took about twice as long to
  kill you as the same enemy with a Hound. Scavs, Deckhands and the guards of Raijin, Ace and Orbit are unchanged.
- **Lancer unchanged (owner):** a headshot on a new Combat Helmet should take two shots, as it does now.
- Net version 39 (a gun's fire rate changed, which the server checks).

## 0.40.44 (Traders button, and the inventory holds still)
The owner: "add like a traders button in the menu tab on the top", and the inventory "changes the size ... and it like
throws everything off".
- **TRADERS** button on the hideout's top bar, beside SHOP: opens the traders screen on the last trader you looked at
  (phones already have the tab).
- The inventory screen no longer resizes. It happened when the trader column's GEAR tab (Big Don) had more text than
  720p held, when you wore a Large Backpack or Raid Pack, when an item had a very long description, and when looting a
  body with a backpack. Now the trader's stock list takes only the room left over, big backpacks draw smaller cells
  (same number of slots), the details area is a fixed size, and the body or crate you loot scrolls.

## 0.40.43 (The Park: final touch-up)
The owner (2026-12-19): new wall and floor textures, "imagine an amusement park ... make it look like that ... one more
final big touch up to the entire map". He saw options rendered in the game (paths, interiors) and said to go with the
recommended ones.
- **Every land has its own paving**, like real parks: red-brown basketweave brick on the Hub, mixed cobbles on Frontier
  Street, herringbone brick on the gate street and the Midway, mossy flagstones at the Haunted House, cut stone round
  the hotel, a pale pool deck at the Splash Zone, stained service concrete in the Backlot, tinted concrete between.
- **Every kind of room has its own floor and walls**: carpet, wood wainscot and striped wallpaper in the hotel, a
  confetti carpet and a neon band in the arcade, checker floors in the diner and food courts, dark walls and a
  patterned carpet in the theater, terrazzo in the shops, parquet and old wallpaper in the Haunted House, tiles in
  first aid, the kitchen and the changing rooms, painted block in the staff buildings.
- **The hotel lobby is filled out** (owner OK'd the added cover): a reception with key cubbies, a dry fountain with
  benches, two rows of columns with planters, more seating, chandeliers, a queue and luggage carts. Navigation re-baked.
- Built by `art_source/scripts/park_themes.py` (`ROOM_LOOKS`, the paving per land); the ground shader reads which tile
  to draw from a small lookup picture. Still one material for the whole park.

## 0.40.42 (Fuller guns, blasts and glass)
The owner (2026-12-21) heard the oldest placeholder sounds next to full-quality remakes and picked which to swap.
- **Remade:** the Hound, Stinger, Wasp, Mauler and Lancer shots, the grenade blast, breaking glass, getting hit, and
  the hit ticks (hit, headshot, kill). Each is the old sound with what it couldn't hold added on top: a sharper crack,
  more body, the action moving, a natural tail, more shards. The other guns that share these shots get them too.
- **Kept as they were (owner):** footsteps, the reload, the pump and the bolt.
- **Nothing is louder or heard from further.** Each remake is matched to the old sound's loudness, and the guns'
  distance, indoor, through-floor and behind-you versions were made again from the new shots at the old levels. The
  ones heard from afar keep their old length, so just as many far shots are heard at once as before.
- `tools/make_hifi_sounds.py` makes them from the old sounds, now kept in `art_source/sounds/`.

## 0.40.41 (No more freezing while it loads)
The owner (2026-12-19): "if you press play and you start doing stuff while it's loading and downloading stuff, your
game is just dead". Measured on the owner's PC (Windows, RTX 4060 Ti, in a browser): every new shader froze the whole
game for 0.6 to 1.2 seconds (7.7, 4 and 2 s freezes walking into the hideout), however gently they were spaced,
because the engine waited for the browser to finish each one. The owner picked the real fix over a loading screen.
- **Shaders build in the background (web).** Our web engine (built by CI) now lets the browser build them on its own
  threads and keeps the game running; a thing whose shader isn't in yet is skipped for those moments instead of the
  whole game stopping (`tools/web_engine/async_shaders.patch`). Browsers without that ability work as before.
- **Far fewer shaders to build.** The engine also no longer builds a set of shader versions nothing draws with (each
  3D look built four of them up front): walking into the hideout built 80 instead of 256 in the test browser.
- The graphics warm-up (ShaderWarm) starts several at once now (up to 8 building) and keeps what it built for the
  real things that share it; the hideout's curtain and the raid's loading cover also wait for shaders still building,
  so you don't walk in on things that aren't drawn yet.
- Test browser (software graphics), title then PLAY into the hideout: about 24 s of freezes in the first 38 s before,
  about 5 s now (the engine starting and the hideout loading, not shaders).

## 0.40.40 (The Park: AI over time, furnished buildings, Splash Zone pools)
The owner's park playtest (2026-12-18).
- **AI arrive over the raid** ("I just spawned in and got jumped by like 5 people"; owner picked "Riptide-like start,
  trickle in"): the zones start 10 scavs (Hub 2, Coaster 2, Hotel 2, Frontier, Midway, Haunted, Splash 1 each, Gate
  none) plus the 2 roamers and 2 Raiders in the Backlot (was 21 scavs, 2 roamers and 4 Raiders, plus Volt and his
  spotters, all at 0:00; Frontlines starts 18, Riptide 17). The same raid totals (31 scavs, 7 Raiders) come in over
  the raid: a scav every 25-40 s (was 40-60), Raiders at 3:20, 6:40 and 9:00. Volt is unchanged.
- **Splash Zone** ("I don't know if ... the slides are even going into water"): both slides now run out over sunken
  splash-down pools with ladders, the wave pool is a real sunken pool with a beach, the flume is filled, and you can swim
  in all of them.
- **Cover in the grass** ("why all like the coverage is big ass rocks ... you got like benches, gazebo type things"):
  most lawn rocks are now park furniture: hedge nooks with benches, hedged bench pairs, topiary, statues on plinths,
  picnic shelters, bin stores, sheds, bandstands, fountains, map boards and maintenance carts. Themed rockwork stays
  round Frontier Street, the Haunted House and the coaster. Same cover spots; long sightlines 14% (limit 15%).
- **Every building furnished, loot where it belongs** ("Just walked into an absolutely barren building, nothing
  inside, and 2 random loot spots"): the hotel (guest rooms, lobby, offices, gift shop, lounge, kitchen, diner), the
  gate, Frontier Street, the Haunted House, the BIG TOP theater, the prize shop, the Midway booths, the Raiders'
  control room, the Backlot warehouse, workshop and staff offices, first aid, changing rooms, the shooting gallery,
  food courts, huts, the tunnel and the ride stations all have furniture. All 141 loot spots moved to fitting places
  (fridges in kitchens, filing cabinets in offices, toolboxes on workbenches...) with matching looks. Shops and kiosks
  show their goods in their windows and hatches. Furniture you can walk into is solid, shaped like what it is; small
  things are looks only. Furniture is drawn only within 45 m and casts no sun shadow, so the busiest view stays under
  1M triangles. The park mistake-finder checked every piece of furniture (no floating, see-through or flickering
  pieces left from it).
- `gen_park.py` pins each park model's origin (`MODEL_ORIGIN`), so changing a model's boxes no longer shifts its
  hand-placed details (the haunted mansion's front and Frontier's signs had moved 1-3 m in testing).
- Navigation re-baked for the park.

## 0.40.39 (End of raid and skill tree in the SHOP's look)
The owner (2026-12-19): "anything with the menu... just go for it".
- **End of raid:** who you raided as gets a card (their picture, +XP, LEVEL UP!, bounty, level badge and bar), the
  stat chips' names are in the big pixel font (they were a blur), loot pictures are bigger and stay on one row ("+N"
  past ten, so the panel always fits a 720 px screen), and BACK TO HIDEOUT is the big yellow button.
- **Skill tree:** all words in the pixel font, a big brass points number, each branch's name on a dark card, square
  blocky nodes, the character's picture by the root, the downsides on two lines, a warm glow behind, and the upside
  bars' empty steps show against the background.
- `tools/end_view.gd` shoots both (and prints how much room the end panel needs).

## 0.40.38 (The stash's trader column in the SHOP's look)
The owner (2026-12-19): "anything with the menu" that still looks plain, keeping the inventory layout. The trader
column beside the stash: the open trader's tab is lit with a brass edge, the level is a brass badge and a row of blocks,
the words are in the pixel font (selling on one line), quest cards give their words the full width with the count on
the title line and HAND IN as a full-width button under them (brass once you have something to hand in), and the
JOB / QUESTS FOR LEVEL headings are readable. The inventory itself is unchanged.
`tools/shop_view.gd -- sizes` prints how much room the stash screen needs.

## 0.40.37 (Unlock cards)
The owner (2026-12-19): what a locked character needs looked like "a red blob" under the picture. Each thing needed is
now its own dark card: an icon for its kind (cash, a trader's level, a Subject 09 file, the first pick), the thing in
plain words, what you have under it in grey, a bar for money and trader levels, and a lock that turns into a green tick
and edge once it's done.

## 0.40.36 (The showroom stands still)
The owner (2026-12-19) on 0.40.33: the arms were "all wonky", characters faced sideways, and it shouldn't spin by
itself ("people want to see one spot") but should turn all the way round. The characters now face the front with their
arms hanging as they do in a raid (no extra bend), only breathe, and stay put; drag (or swipe) turns them a full 360
and they stay where you leave them. Looks only.

## 0.40.35 (AI cleanup: cleaner behaviour)
Part B of the enemy AI cleanup (plan: https://claude.ai/artifact/PEQVHvqza9vCWdmrZrVj2f); the owner picked "build all
of part B" (2026-12-19). No accuracy, health or damage numbers changed.
- **Shot AI fire back on cover runs** (owner: a scav he shot walked 5-7 s to cover and never fired back): on the way to
  cover it re-checks every half second; seeing you in range with the cover still more than 2 s off, it fires back on
  the move at half its accuracy (`RUN_AND_GUN_ACCURACY`). Right after a hit it only takes cover within about 6 m of
  walking (`HIT_COVER_RADIUS`); none that close, it fights where it is. Badly hurt, it runs to cover 20% faster.
  Coming at it on such a run still makes it stop and fight.
- **Healing:** it turns to face you if you show up, and stops patching up to fight if you come within 12 m.
- **Holding in cover:** you walk up within 12 m, it fights instead of waiting out the hold.
- **Closing in from far off:** it no longer backs away to hide when the only cover is behind it.
- **Looking around:** searching and hunting AI sweep about 70 degrees each way with short pauses instead of spinning
  at a constant speed; AI held back on alert turn smoothly to the trouble and keep watching it.
- **No spawns in sight:** with no hidden spawn point free, a scav waits a few seconds and tries again instead of
  appearing in view (beyond 18 m) of a player.
- **AI PMCs:** on their way out they note noises but keep going (no leaving the extract to check a footstep); once
  their places are searched or their pockets are full they head out 20 s later (`DONE_LEAVE`) instead of re-searching
  empty boxes; held back from chasing another AI (`CHASE_LEASH`) they take cover instead of standing in the open; the
  route wait near other AI is 7 s (was 20, `ROUTE_WAIT`); and they keep a new leg at least 3 s near other AI unless
  they're closing in fast (`LEG_MIN`).
- AI PMCs hide only once each time they lose sight of a foe (hiding again and again restarted the lost-sight clock,
  so in fights with other AI they never gave up: a Frontlines report showed 4x the fighting time before this).
  Report (4 Frontlines raids, 12 bots): 84 s fighting per raid (main 82), 4 extracted (main 5).
- Smoke `ai_cleanup` checks the cover run, holding and the look-around.
## 0.40.34 (Built-in cabinets open too)
The owner (2026-12-19, after 0.40.26): the drawers, lockers and trunks drawn into the building models should open like
the other containers. 95 of Frontlines' 104 searchable props are now drawn by the game with moving parts instead of
by the building model:
- **What each one is:** filing cabinets (the town hall, offices, police, bank, school, grocery; the junk office's row;
  the pharmacy's wall of medicine drawers is five), dressers (nightstands, motel dressers as a pair, vanities, the
  plan chests, the record cabinet, the fisher's drawers), chests (trunks, toy chests, footlockers), rows of staff
  lockers (school, police, grocery), wardrobes (the fisher's, the trapper's hutch as two), the garage's tool chest,
  hard cases (ammo crates and cans, the town hall's supply crates), cargo crates (the cabin loft) and the small safes.
  Each fills the box the old piece stood in, facing into the room; wide ones are a row.
- They block you and stop bullets as before (the nightstands' and vanities' old drawn shapes did that; their boxes do
  now). Loot, names and amounts are unchanged.
- Left as drawn: the trapper's raised cache, the depot's crate piles and the coolers and freezers (nothing fits them).
- **Lids open to just short of upright** (85°, was 110°): most containers stand against a wall, and a lid swinging
  past upright went into it.
- How: `make_building.py` LOOT_PROP_KINDS are left out of the model and listed in `<name>_loot.json` (box, front);
  `gen_old_bloxov.py` gives their containers `prop_kind`/`prop_front`; `LootContainer.PROP_LOOKS` picks the look and
  `_stretch` fits it (lids and doors stay square while they swing). 19 buildings rebuilt, far meshes re-baked.
  `tools/window_audit.gd` skips the new sidecars and Riptide's openings (it stopped with an error on them).

## 0.40.33 (A showroom for the characters)
The owner (2026-12-19): on the Characters screen the character "seems like it's a placeholder". The character now
stands big in a showroom on the left of their page: a warm key light with shadows and a cool light from behind, a soft
spot on the floor, smoothed edges, a relaxed stand (arms loose, breathing, looking about) and a slow turn to and fro.
Drag it (or swipe on a phone) to turn it yourself. Their skins, or what unlocking them needs, sit under the picture; the
level, story, traits and passive are beside it, so every character's page fits the screen. Looks only.
`tools/shop_view.gd` also shoots every character's page.

## 0.40.32 (Characters and traders in the SHOP's look)
The owner (2026-12-18) on 0.40.27: "looks so fire, continue with the trader and character screens and anything else
missed"; the small yellow POPULAR / BEST VALUE tags "look a little weird".
- **Gem pack tags:** POPULAR and BEST VALUE are brass banners across the card in the big pixel font (the skin cards'
  rarity tags too).
- **Characters:** each character is a card with their picture (in the skin they wear) and a PLAYING / READY / CHOOSE /
  LOCKED tag. The middle has a level badge and XP bar, skins as picture tiles edged in their rarity colour (a lock on
  shop skins you don't own; pressing one still tries it on), traits as green and red number chips, the passive on its
  own card, and PLAY AS / CHOOSE / UNLOCK as a big yellow button. Upgrades show points to spend as a big number and
  each upgrade as a row of blocks. All words in the pixel font.
- **Traders:** the open trader's tab is lit, the level is a brass badge and a row of blocks, prices have a cash icon (a
  lock and the level when it's not open yet), SELL buttons are green with a cash icon, and quests sit on dark cards
  with the reward in brass and a progress bar, in the pixel font (the trader column beside the stash too).
- Pictures of every skin now (`tools/gen_skin_portraits.gd`, was gen_shop_portraits; `assets/textures/skins/`).
  The screens' shared pieces are in the new `scripts/ui_kit.gd`. `tools/shop_view.gd` also shoots these two screens.

## 0.40.31 (Clean movement: jump, vault, ladders, rubble, stairs)
The owner (2026-12-18): jumping and vaulting feel "clunky", "you shouldn't be able to just fully jump on cars", rubble
should be walked over holding W, and walking up the station's steps got stuck at the last stair. Plan with numbers in
the thread, measured with a ladder audit and a vault audit of all three maps.
- **Walking over things:** steps up to knee high (0.6 m, was 0.35 m) are walked over, so rubble chunks no longer stop
  you; the eyes ease up over a moment instead of popping. The station's steps end 0.26 m under the platform (the
  slope made it 0.44 m from the feet): walked up now. Vaulting starts above that (0.6 m, was 0.5 m).
- **Jumping:** about 0.8 m high (was 1 m), gravity x1.35 on the way down (less floaty), the
  0.25 s jump cooldown counts from landing (was 0.45 s from takeoff, which ate quick jumps), and a press up to 0.2 s
  before landing still jumps (was 0.15 s).
- **Vaulting:** Space at cover vaults when walking in or standing facing it (W no longer needed); reach 0.9 m (was
  0.7 m), 1.1 m sprinting. Space pressed or held in the air at a ledge climbs it. Your speed carries in and out (a
  sprint vault takes 0.35 s, walking 0.45 s; climbing on 0.55 s, was 0.7 s, and you walk on instead of stopping dead).
  One smooth move (`Vault.glide_at`) with a small dip and tilt of the view.
- **Cars:** Space climbs you onto a car (owner: "make the vault on top instead of over"); a jump from the ground
  doesn't reach a car roof.
- **Ladders:** climbing out at the top is one glide that hands you off walking (it raced, stopped dead and bobbed over
  the floor); getting on from the top takes 0.7 s (was 0.5 s, a 180-degree spin); no sideways glide after grabbing;
  climbing eases in and out over about 0.1 s (was 0.05 s); Space lets go with a small hop back (up 2.6 m/s, was 1.5).
- Smoke test `step_over`: rubble walked over, a 0.75 m wall not, the station's lip, a ledge caught mid-jump, a car
  climbed onto with Space and not jumped onto. `jump` now expects about 0.8 m.
## 0.40.30 (Loading screens for every map)
The owner (2026-12-18): every raid showed the Frontlines picture, which was confusing. Riptide (the Leviathan from
the sea, storm look) and The Park (bumper cars, wheel and tower, dusk look) now have their own loading picture and
map name (`LoadingScreen.MAP_SCREENS`, picked by `RaidMap.scene_path`; owner picked Riptide B, Park A). Frontlines
is unchanged. Pictures come from `tools/render_loading.gd`.

## 0.40.29 (The garage lines up)
The owner (2026-12-18): the garage "just sits in the corner looking in one direction, not even flush in the corner",
when every other way out of the hall is a straight tunnel. Three layouts were drawn (project file
`hideout/garage-entrance/options.png`); the owner picked A, straight out of the corner.
- The garage tunnel now runs straight out from the hall's middle through the north-east corner (`GARAGE_D` in
  `art_source/scripts/make_hideout.py`), its concrete mouth set into the rock like the other four, so from the war
  table you look straight down it at the truck and its shutter. Everything in it (bay lines, shutter, tyres, toolbench,
  crates, generator, work lamps, the truck's spot and its USE spot) is placed along it with `garage_at(u, a)`.
- The quests board moved a little west (3.2, -7.2), out of the line from the war table down the garage.
- A tunnel on the slant gets collision boxes turned along it (`Tunnel.rows`), not their axis-aligned bounds (which
  would have filled it). The generator can stand turned (`LIFE` `generator_dir`: its fan, guard and exhaust follow,
  and the crew's mechanic kneels on its near side).
- Nav and roof re-baked. Looks only: nothing synced, nothing on the server, no gameplay change.
- The smoke test's watchdog is 900 game seconds (was 600): the test now runs about 550, and a Windows CI run hit the
  limit part-way through with no error.

## 0.40.28 (AI cleanup: bug fixes)
The owner (2026-12-18) asked for the AI of every enemy to be cleaned up so it feels real ("scavs need to be easy, but
they need to feel real"). An audit of scavs, Raiders, snipers, the bosses and AI PMCs found these bugs, where the AI
didn't do what it was built to do. No accuracy, damage or behaviour numbers changed; the behaviour changes from the
audit wait for the owner (plan: https://claude.ai/artifact/PEQVHvqza9vCWdmrZrVj2f).
- A bash wound up and then cut off (lost sight, off to cover) froze half-done: that AI never healed again and could
  land the bash later from any range. It's dropped now.
- Suppressing fire: it no longer starts on a spot behind a wall (bursts into the wall), no longer comes back after a
  heal to fire at an old spot, what it saw while in cover counts (no pinning down a spot it saw you leave), and its
  shots break glass like aimed ones.
- Snipers (and Volt) that lost you spun on the spot for up to 30 s; they now look out slowly as on their perch.
- Cover only counts as full standing cover if it hides the head too: behind chest-high walls the AI crouches instead
  of standing with its head showing.
- Pushing AI no longer walk sideways or backwards across your view while firing (the 0.12.28 rule now covers pushes).
- A hit taken during a cover run no longer makes it think it was sniped later (and hide for 20 s).
- A duo partner or guard whose leader died could walk off to the map's middle; it starts its own patrol.
- A call for help in an AI PMC fight could use up the fight's one helper on an AI that then didn't come.
- AI checking a far noise gave up halfway (a flat 15 s); now they get the walk's time, and a new noise restarts it.
- The spawner retried a spawn with no safe spot every frame, and a Raider waiting for a spot held up every scav.
- An AI that heard a noise while searching a container stayed slow to spot you on its way over.
- On stairs and in buildings with floors, a spot right above or below counted as reached.
- A far gunshot made an AI PMC finish searching a container instantly.
- Cover search skips path work for spots that can't beat the best one so far (less server time).
- Smoke section `ai_cleanup`; the senses section's strafe-to-cover block is bigger (the old one only hid the chest).

## 0.40.27 (The new SHOP)
The owner (2026-12-18): the SHOP "looks so nooby", a grey screen with rows of text ("FREE $5000", "PAID 60 tokens");
wants it cooler, an obvious place to buy gems, and TAKE FREE KIT on the main bar. Three mock-ups were shown; the owner
picked B, tabs.
- **Tabs:** BATTLE PASS, SKINS, GET GEMS (always purple, so it's easy to find) and STASH SPACE, with your tokens and
  gems as pills on the right.
- **Battle pass as reward tiles:** pixel icons for cash, tokens and gems, a free row and a paid row, ten tiers a page
  with arrows, a tick on claimed rewards, a lock on the paid track until it's bought, and a gold frame on rewards
  ready to claim. A segmented XP bar, the tier in a brass badge, the top reward (NINE STARFALL) big on the left with
  the UNLOCK PAID PASS button, and how to earn pass XP as five number chips.
- **Skins as cards:** each shop skin's picture (new `tools/gen_shop_portraits.gd`, `assets/textures/shop_skins/`) on a
  glow of its rarity colour, grouped LEGENDARY to UNCOMMON, the price on the buy button with its gem or token icon.
- **GET GEMS:** the four gem packs as big cards (500 / 1,100 / 2,400 / 6,500, bonuses, POPULAR, BEST VALUE). Not on
  sale yet: the buttons are greyed and say "on sale with the Steam release" (store rules: real purchases go through
  Steam, Xsolla or the phone stores, none wired yet).
- **TAKE FREE KIT on the top bar** in green (it was hidden in MENU). It shows while you can take it.
- **Worth tags:** the stash's WORTH and your CARRYING value are brass price tags instead of loose text.
- New `scripts/pixel_icons.gd` (coloured pixel icons), `tools/shop_view.gd` (screenshots of each tab).

## 0.40.26 (Containers that open)
The owner (2026-12-18): "look at the entire game" and give opening and shutting things a proper animation; the duffel
bag on Frontlines "is not rendered in properly". Every container look was checked shut and open.
- **The duffel bag is a real bag:** a rounded canvas roll lying on its side (it was a green block), darker ends,
  webbing bands, a grab handle, a name tag and a shoulder strap lying slack on the floor. Its zip flap folds back over
  a lining with kit packed inside.
- **Lids no longer vanish when they open:** a lid's underside wasn't drawn, so an opened chest, hard case, weapon case,
  tool chest or duffel showed a lid that turned into a thin line (the tool chest's looked like it flew off). Every lid
  draws its underside now, the chest's swings from its back edge (it floated above the chest), and the tool chest's
  top box stays put while its own lid lifts.
- **Insides:** every cabinet, chest and case is hollow with an inside colour and things kept in it, instead of a flat
  dark panel (or the floor showing through the locker's back): shelves of bottles in the medicine and lab cabinets,
  coats on a rail in the wardrobe, rifles racked in the gun cabinet and the arms locker, jackets and boots in the
  lockers, tins in the kitchen cabinet, bars and boxes in the safe, folded clothes in the chest and the dresser drawer,
  ammo and boxes in the hard case, a rifle in the weapon case's foam, tools in the tool chest, cargo on packing straw,
  vials in the sample case. Looks only: what you find is still rolled from the loot table.
- **More things open:** the filing cabinet's drawer slides out (it used to sit out all the time), and the top carton
  of the shop's box piles and the pharmacy's medicine boxes fold their flaps open (the front flap forward: "LidF").
- **The motion:** lids and doors swing open with a little bounce and shut with a firm stop; when there are two doors
  or flaps, the second follows a moment later. Opening then shutting quickly no longer leaves two moves fighting.
- `art_source/scripts/make_loot.py`: `hollow`, `goods`, `lid_style`, `loft_x` (round things), the duffel's canvas.
  Smoke test (containers): a front flap folds forward, and shutting straight after opening wins.

## 0.40.25 (Hideout sweep: faces, arms, crew walks)
The owner (2026-12-15) asked for the same sweep the maps got, for the hideout ("arms going through their model", "the
faces don't load until you're close up").
- **Faces from far away:** the engine made its own simpler versions of every character model (an import setting) and
  showed them past a few metres, and those dropped the eyes, mouths and brows. On LOW graphics a face went blank from
  about 7 m. The character models now import without them (their `.glb.import` files are kept in the repo so it
  sticks), so faces show at every distance, in the hideout and in raids. The models are small, so it costs next to nothing.
- **Arms out of the chest:** the crew and the traders put their hands in front of them (a mug, cards, a game pad,
  folded arms) close enough that the elbow or forearm went 10-20 cm into the chest (from the side, the arm vanished).
  `HideoutCrew.reach_clear` now swings the elbow round (as little as it takes) and, if that's not enough, moves the hand
  a little further out and to its own side, so the arm stays outside the body. The sleeper's hand rests on the chest.
- **No more sliding through walls:** a crew member walking a path round a wall counted as "stuck" when the straight-line
  distance didn't shrink for 3 s, and the second time they slid to their spot through the wall (4 times in 10 minutes in
  a test run, 0 now). Progress is now measured along the path.
- Checked and fine: 53 spots x 4 views over the whole hideout with a flicker test (no z-fighting; the black views were
  spots inside walls nobody can reach), and the player walking from every spot to the next (no snags), so the layout
  is unchanged.
- Smoke test: the crew and trader hand checks compare to where the hand really went, and check it never moves more than 0.4 m.
## 0.40.24 (The Park gets its art)
The owner (2026-12-15): finish and texture the amusement park map, "no silly little graphic mistakes". Layout,
collision and gameplay are unchanged (one bug fix below).
- **Art pipeline:** `tools/gen_park.py` now wraps the park in 22 zone models (`modeled()`/`kinded()`, like Riptide);
  `art_source/scripts/make_park.py <model>|all` draws them on the park's own texture sheet (`park_kit.py`,
  `assets/textures/park_atlas.png`), with shared modules `park_props.py` (rockwork, junk piles, benches, fences, cars),
  `park_shops.py` (shops, kiosks, carts, awnings, booths, their signs), `park_rides.py` and one
  `make_park_<zone>.py` per zone. Frontlines and Riptide are untouched.
- **What's drawn:** block masonry, paving, lawn and asphalt everywhere; the Main Gate (WONDERLAND PARK arch, clock
  tower with real clock hands, ticket booths, turnstiles); the GRAND LAKESIDE HOTEL and the monorail; the carousel,
  teacups, swings and kiddie train in the Hub; the Sky Wheel; THE CYCLONE coaster; the DROP ZONE tower (Volt's
  lookout); paratrooper, spinner and the stunt arena; Midway game booths (decoration only: no prizes odds, no money),
  bumper cars and the food court; Frontier Street's saloon, sheriff, jail and wagons; the haunted mansion, go-karts,
  pirate ship and mini golf; Splash Zone flume, wave pool and slides; the lake's docks; the Backlot's yard, rooms and
  parade floats; parking, buses and the highway; the town, fields and hills outside. Names are placeholders.
- **Mistake finder:** `tools/park_art_audit.gd` (+ `.py`) checks any map for flicker (coplanar faces), drawn things you
  can walk into, see-through gaps and missing faces, floating pieces, stretched textures and invisible walls. The park
  went from 1,381 findings after the build to 107 (49 are thin collision strips along fences with nothing drawn on
  them, the rest tiny); 1,987 intentional ones are listed with reasons.
- Park models import uncompressed (`force_disable_compression`): compression snapped faces ~5 mm and made them flicker.
- `drop_buried` (shared with Riptide's art scripts) keeps cut pieces of turned faces on their own plane (only matters
  for the next Riptide rebuild; axis-aligned faces are unchanged).
- **Fix:** the Backlot's monorail power switch hung 0.65 m up in the air in front of its panel; it now sits on it.
- The map card no longer says "gray boxes, no art yet" or "Volt coming soon".

## 0.40.23 (Frontlines rebuilds match the live map)
The owner (2026-12-15) picked "find the cause first" after the map sweep found that re-running
`tools/gen_old_bloxov.py` gave a different Frontlines (ground near the church moved up to 1.3 m, spawns and bushes moved).
- **The cause:** 0.35.7 cut the scav start counts (Town 6 -> 4, Woods 3 -> 2, Church 1 -> 0) in the generator without
  re-running it. The generator makes spawn spots from those counts, and each spot levels a little pad of ground, so a
  re-run dropped 2 open-ground spots and the Church's 2 indoor spots, and the ground, bushes and props round them moved.
- **The fix:** `SPOTS_KEPT` (Town +2, Woods +1) and `ROOMS_KEPT` (Church) keep the spots the live map has. A re-run now
  gives the live map exactly, apart from the change below. Nothing in the game moves.
- **Gas station canopy:** the fallen canopy's people-only box now fits it (from 0.40.20's generator fix), so you no
  longer walk through it where it lies on the forecourt or bump into nothing above it.
- Navigation re-baked for Frontlines, and for Riptide, whose bake was out of date since 0.40.20 rebuilt its models
  (raids were baking it at the start instead, a little slower).

## 0.40.22 (Fast loading: no lag, a smaller download, instant PLAY)
The owner's three-step fast-loading plan (OK'd 2026-12-14), built as one update.

### Instant PLAY (step 3)
Step 3 of the fast-loading plan the owner OK'd (2026-12-14; owner: "these days things need to be instant or else you're
gonna lose people's attention... maybe you load right into the hideout").
- The web page shows a big red PLAY the moment it opens, under the download bar. Press it while the game downloads
  and it says GETTING THE HIDEOUT READY...; once the game is in, you go straight into the hideout (the game's own
  title screen is skipped). Not pressed yet: the title screen comes up as before.
- No more automatic trip to the old site for brand-new players (move_in.js): every new player was sent there and back
  (three page loads) before the download could even start, because they had no save. The move page still works when
  opened by hand.

### A smaller first download (step 2)
Step 2 of the fast-loading plan the owner OK'd (2026-12-14). What a new player downloads before the game starts,
not counting the engine: about 16.2 MB gzipped before, about 11 MB now.
- The raid maps (Frontlines alone is 1.7 MB), their tree lists and the raid's navigation were in the main pack, so
  they came before the game could start and again after every update. They're a background pack now ("maps"), with the
  cars and the tree textures ("raid"). START RAID waits for them as it does for the buildings; the raid's trees start
  building once they're in.
- The engine's boot picture (0.94 MB, plus a 0.72 MB copy nobody loaded) is a tiny dark square on the web: the web
  page shows its own loading picture there anyway. The design docs' map picture isn't exported to the web any more.
- The raid's loading picture is stored lossy (0.86 MB lossless before), and the hideout's model no longer carries
  far-away versions of itself (you're always inside it): 2.84 to 1.91 MB.

### No more browser lag while it loads (step 1)
The owner (2026-12-13): "when I'm in the website, it lags everything out of my browser while I was downloading
stuff". Step 1 of the fast-loading plan they OK'd (2026-12-14: lag fix, smaller first download, instant PLAY).
- The graphics get ready gently everywhere now (title, hideout, menus): one at a time every few frames, only after a
  quick frame. Browsers build them in a graphics process every tab shares, so building lots at once froze the whole
  browser. On a slow computer "quick" means about as quick as its usual frame, so it still finishes.
- The raid's map files (about 55 MB) no longer download flat out from the title screen: the page waits until you're
  walking round the hideout (or 20 s), then downloads them at low priority, resting between pieces so it uses about
  half the connection. START RAID switches to full speed if any are still to come. Each file goes straight into one
  buffer of its size (no second copy joined at the end).

## 0.40.21 (Volt, the park's sniper boss)
The owner OK'd building Volt (2026-12-12) with the plan's numbers and picked his drops; after the first build
(2026-12-13) asked for his own look and for him to patrol his tower instead of walking 2 minutes between perches.
- **Volt** (`scripts/volt.gd`, `scenes/boss_volt.tscn`) lives on the Drop Tower. Calm, he walks the top deck from
  lookout to lookout (8 round the edge, 15-30 s at each looking out over that side of the park), now and then ducks
  into the stair core at the top for 8-15 s, or goes down to the mid balcony. Hit, within seconds he puts the core
  between him and the shooter: round to the far side, or inside for a few seconds. 300 health, Raijin's assault armor
  and helmet, 75 a shot with his rifle (head hits 2x). Fair warning: his scope glints the whole time he aims and he
  holds aim 1 second before firing; losing sight of you starts that second again. Anyone within 15 m: he draws a pistol
  and backs off to the far side, firing.
- **His own look** (`make_character.py` build_volt, `assets/models/characters/volt.glb`): a charcoal hooded suit with
  electric-yellow lightning marks on the arms, legs and chest rig, yellow gloves, a big glowing yellow rangefinder eye
  and an antenna, and the park's power cell glowing cyan on his back.
- **Two spotters** (`scenes/spotter_volt.tscn`: 150 health, Hound, light armor) keep watch on the ground under the
  tower. Whoever they see, Volt goes to the side of the deck that looks that way.
- **New items** (owner OK'd): the **Arclight**, a purple bolt-action rifle only Volt carries (100 damage, 6 rounds,
  quicker to aim and work than the Lancer, $30,000; never sold by a trader, takes the 8x scope), with its own model
  (`make_gun.py`: black with electric-yellow trim); the **Storm Cell**, a $60,000 legendary valuable, the park's
  old power cell. Volt drops both, his armor and helmet, and boss loot.
- The park: Volt's spots on the Drop Tower (`gen_park.py` "volt_spot" markers), each perch has a "ground" spot, and no
  sniper scavs. Online, Volt is a new AI kind (7), so **net version 38**.
- Smoke: new `volt` section (numbers, moving round his tower, aim time and glint, dodging behind the core when hit, the
  pistol up close, the rifle back, spotters sending him to look your way, the Arclight and Storm Cell); `park` checks
  Volt and his spotters are on the map.

## 0.40.20 (Map polish: Riptide flicker)
The owner (2026-12-13) asked for a sweep of the maps for texture glitches, art consistency and hitboxes.
- **Riptide flicker fixed:** `make_riptide.py` has a `drop_buried()` pass that removes faces lying flat on, and
  covered by, other faces (wall tops flush with the floor above and the like). All 8 Riptide models were rebuilt.
  Flicker spots in a 2,026-spot scan went from 39 to 5, and the models have 18% fewer triangles (332,538 -> 272,036).
- **Lab signs:** the biohazard signs by the lab's side doors no longer sit on the INCUBATION HALL door signs.
- **Frontlines gas station:** the fallen canopy's people-only box now fits the canopy (you walked through it where it
  lies on the forecourt). Generator only: it reaches the game at the next Frontlines regenerate (the committed scene
  doesn't currently match its generator; see the thread).
- Checked and clean: Riptide collision and ladders, the hideout (walk-through scan), Frontlines far-mesh switches.

## 0.40.19 (Crew hands in reach)
Fix for 0.40.17: main's CI failed the crew hands check (a hand up to 6 cm short of where it was put, depending on who
was where). Hands are now never put more than 0.6 m from where the shoulder ended up (`HideoutCrew.HAND_REACH`, the arm
is 0.63 m), so the arm always gets there; the check now passes with 2 cm or less to spare across runs.
## 0.40.18 (Release polish)
The owner (2026-12-13) OK'd everything in the Dec 13 deep-dive (eight agents read every part of the game) except
The Park, which is still being built. net_version 36 -> 37 (boss kinds, gun parts and shots changed on the wire).
- **Riptide's bosses are their own people:** Raijin (all black, Altyn helmet, heavy vest, gas mask), Ace (tan kit,
  glasses) and Orbit (black helmet, pale beard, multicam) no longer use Bon's body and voice. Online, clients build
  each boss from his own scene (`NetRaid.ENEMY_SCENES` is now a kind -> scene table; Raijin 10, Ace 11, Orbit 12).
- **Other guns show their attachments:** AI guns show the parts they'll drop; other players' fitted parts are sent
  when they change (server-checked) and shown on their gun. Other players' shots now have a muzzle flash.
- **Server shot noise matches solo:** the Muzzle Brake's louder shot applies online, and a Heavy Suppressor only
  counts when it's fitted, not just carried.
- **Sound pass:** water splashes, swim strokes, climb-out drips and a water bullet impact with spray; pickup sounds by
  item kind (was the magazine sound for everything); the knife's own swing, stab and wall hit with sparks; trauma kit
  and drop sounds; scav deaths thud instead of pop; ladder grab and let-go and varied rungs; the Reaper has its own
  shot. (`tools/make_polish_sounds.py`)
- **Music:** a title theme, a quiet hideout bed (fades out while the radio or jukebox plays) and raid-start, extract
  and death stings; no music during raids. New Music slider. (`scripts/music.gd`, `tools/make_music.py`; the slim web
  engine turns OGG back on for it.)
- **Spectating** moves on to the next teammate when the one you watch dies or leaves; NEXT TEAMMATE (N, or a touch
  button) cycles.
- **The raid map knows floors:** arrows on markers above or below you, and the bunker, cargo hold, engine room deck
  and Site Zero light up when you're in them.
- **Tutorial** covers quests, the workbench and materials locker, and the expedition truck.
- **The crosshair opens with your spread**; gun stat bars include wear.
- **Small fixes:** "F3 debug" gone from the controls hint; NO SPARE AMMO when you reload with none (reserve turns
  red); RESET TO DEFAULTS in OPTIONS; KEYS in the in-raid pause menu; a proper grenade model with a flash; four decor
  unlocks that could never be earned now need $250k / 40 raids / $500k / 40 extracts; "jobs done" counts only jobs;
  the gem-pack buttons are hidden until they go on sale (`GEM_PACKS_ON`); friendly error messages; tidy-ups.
- **Launch safety:** the server address can be moved by editing `web/server.json` on the website (`ServerAddress`);
  connection-type strikes kick with a neutral message and no longer count toward bans, and ban/cheat messages say
  how to appeal (contact@bloxov.com); save migrations instead of a reset on a version change; `admin.js delete`; the
  Windows exe gets the Bloxov icon and name; a 1024 px icon for the stores.

## 0.40.17 (Hideout crew polish)
The owner (2026-12-13): the hideout felt unpolished: arms see-through on people walking past, necks turned too far,
odd arm moves, and the couch pair not even holding controllers. Looks only (never synced, never on the server).
- **Hands go where they're put:** the crew's arms are no longer fixed angles waving in the air. Like the traders
  (0.36.40), each thing they do puts their hands on something (`HideoutCrew._want`) and the arms reach there
  (`BodyPose._reach`): a game pad held in the lap on the couch (thumbs going, leaning in when it gets tense), a hand of
  cards fanned up out of each fist, a spoon from the bowl to the mouth with the other hand on the table, a mug sipped
  at the bar, in the booth and by the range (held in both hands stood up), stirring the pot with a hand on the hip,
  both hands on the war table map, arms folded or hands on hips stood about, a hand to talk with.
- **A games console** under the old TV in the mess corner, to go with the pads.
- **Props fit the hands:** they follow the hands each frame (`_carry`) and are sized for the blocky hands (the mug
  and cards were hidden inside the fist before).
- **Heads turn like necks:** at most 50° at the neck, and when they look round at you the chest turns for the rest (75°
  in all; was up to 125° at the neck). Nobody looks at you when you're behind them; walking, they only glance.
- **They step round you:** a walker passing you steps up to 0.35 m aside to keep 0.85 m off, instead of walking through
  you (that cut their arm open on the camera: the see-through arms). Walking arms swing a little out from the body.
- Smoke test: the crew's hands land within 5 cm of where they're put across every pose, necks stay under 50°, and
  walkers step aside. `tools/hideout_crew_view.gd` now skips the first-character picker and adds close-ups and a
  stood-in-the-way picture.

## 0.40.15 (Hands for grenades, meds and the knife)
The owner OK'd (2026-12-12) replacing the placeholder first-person animations (0.14.17's floating boxes and the
knife's lone blade) with real ones. Your own gloved hands from the gun (`make_hands.py`, dressed in your character's
gloves and sleeves) now do it, with new blocky models for what they hold: a fist (`grab_R`/`grab_L`, `small_R`/`small_L`),
an open left palm (`palm_L`) and the items (`item_grenade`, `item_pin`, `item_can`, `item_pills`, `item_bandage`,
`item_medkit`, `item_trauma_kit`, `item_syringe`, `item_gauze`, `item_knife`) in `hands.glb`.
- Grenade: the right hand brings it up and the left hooks the ring and pulls the pin off to the side; click and the arm
  cocks back over the shoulder, then swings through as it flies.
- Energy drink: up and tipped back toward your mouth, a few gulps, back down.
- Painkillers: the bottle is tipped and shaken into the left palm, then the palm goes up to your mouth.
- Bandage: the left forearm comes across and the right hand takes the roll round the wrist three times, the wrap
  growing as it goes.
- Medkit / trauma kit: the kit sits on the left palm; the right hand takes out an injector or a dressing and presses
  it on below the view (at the leg), back for more (2 trips for the medkit, 3 for the trauma kit).
- Knife: the right hand slashes across the screen with the blade, alternating a forehand and a backhand. The gun now
  drops right out of view while the knife swings (your right hand has the knife).
Looks only: no timings, damage or rules changed (the knife still connects 0.12 s in; heals take as long as before).
Render frames with `tools/hand_anim_view.gd`. Smoke test checks the hands show for the grenade and the knife.

## 0.40.14 (Launch skins)
The owner (2026-12-10): skins by rarity, including whole new outfits; skins stay in the shop for good, and each new
season adds some. 17 launch skins, every one a straight buy with its rarity and price shown (no boxes, no luck).
- **Uncommon** (new colour, 300 tokens): VEGA Storm, VOSS Ash, SABLE Urban, PATCH Forest, NINE Rust, KORR Navy.
- **Rare** (bolder colour, 600 tokens): VEGA Aurora, VOSS Emerald, SABLE Autumn, PATCH Hi-Vis, NINE Void, KORR Plum.
- **Epic** (a whole new outfit, 900 gems): VEGA Polar (fur-hood parka, snow goggles, radio), VOSS Commander (fur-collar
  greatcoat, gold epaulettes, sash), PATCH Hazmat (orange suit, visor hood, twin-filter respirator).
- **Legendary** (whole outfit with glow, 1,500 gems): NINE Starfall (glowing visor helmet and seams, gold plates, cape;
  also the paid pass's last-tier reward), SABLE Wildwood (moss ghillie with antlers, glowing eyes and runes).
- The 18 skins from before stay free. On the CHARACTERS screen a shop skin shows "(SHOP)" in its rarity's colour;
  pressing it tries it on and says its price. The SHOP lists skins by rarity.
- **The server checks ownership:** others only see a shop skin on an account that owns it. AI PMCs wear free skins.
  Owned skins are remembered on the device, so solo raids show them too. First-person sleeves and gloves for each.
- No skin changes a hitbox (all use the same body). **Net version 36.**
- Smoke test `wallet` covers prices, buying, ownership and the look check.
## 0.40.12 (Riptide loot containers)
The owner (2026-12-12): "the loot containers and their placements are just completely off, like we need loot
containers matching riptides vibes and also the positioning". They picked "Yes, as shown" on the pictures.
- Every Riptide container had Frontlines' default look (the green skull case, plain box lockers and safes). Now each
  one fits its place (`LOOT_LOOKS` in `tools/gen_riptide.py`): five new looks in `art_source/scripts/make_loot.py`,
  a wooden Cargo Crate (port sheds, the holds, the bow store, the barges), an orange Deck Box (open decks), an Arms
  Locker (the ship's armory), a white Lab Cabinet and an Exion Sample Case (Site Zero), plus Frontlines looks where
  they fit: tool chests in workshops and the engine and pump rooms, filing cabinets in offices, kitchen cabinets in
  the galley and diner, medicine cabinets and boxes in the sick bay and clinic, weapon cases in the armory and the
  impound, real safes instead of black boxes.
- All 91 moved off the middle of the floor (`LOOT_SPOT`): back to a wall, a cargo stack or a container, out of
  doorways, with room in front to search, corners first. Lockers that faced the wall now face the room.
- What's inside is unchanged (same loot tables and amounts). The cargo crate (0.86 m) and deck box (0.67 m) are taller
  than the old case (0.5 m), so they give crouch-high cover (owner OK'd).

## 0.40.11 (Play while it loads)
The owner (2026-12-12): "it takes like 45 seconds to a minute to load and u cant do anything... load in instantly,
where u can kinda mess around (maybe in the hideout?) while everything is loading". They picked "timing line, then
hideout".
- The title screen has no loading bar any more: PLAY is up as soon as the game starts, and goes straight into the
  hideout. The graphics keep getting ready behind you (ShaderWarm): the hideout's are dropped once you're in (the
  hideout builds its own as it draws), the raid's carry on there, a little at a time while you walk round, at full
  speed while a menu (stash, traders, Tab) is open, and not while the hideout fades in. START RAID still waits for the
  map files if they aren't in yet, and the raid builds any shaders left, as before.
- A small line in the bottom-left corner of the title screen and the hideout: "RAID GETTING READY 64%" while the
  raid's shaders and map files load, then "RAID READY" for a few seconds. Under it, the load times: how many seconds
  after opening the page the game files, the hideout's look, the raid's look and the raid's files were ready (also
  printed to the browser console). A screenshot of it shows what's slow on that computer.
- The first walk round the hideout may hitch a little the first time on a new browser (its shaders are built as it
  draws them), the trade the owner accepted for not waiting.

## 0.40.10 (The Medic is Mercy)
The owner (2026-12-12) picked a name for the meds trader: **Mercy** (was the placeholder "Medic"). Her trader tab,
quests ("Mercy: Hand in 3 bandages...") and hideout station use it. Nothing else changes.

## 0.40.7 (The extract moment and other unfinished bits)
The owner (2026-12-11) OK'd fixing everything on the unfinished-parts list (project doc "Bloxov: unfinished parts
before Steam"). This update does the small ones; the big ones (first-person animations, sounds, rejoining, Steam
achievements) get their own updates.
- **The extract moment** (owner: the extract was "completely barebone"): the end screen no longer just appears. The
  world fades out (black when you got out; a slower dark red when you didn't, so the fall shows), the panel comes up,
  the stamp thumps down from big, the loot's value counts up with ticks (a till sound at the end when you kept it),
  and the stats chips come in one by one. Any key, click or tap skips to the end. Coming back from spectating shows
  the screen as it ends.
- **Loot as pictures** on the end screen: item icons with counts (the name on hover), "+N" past 20, instead of one long
  line of names.
- **Dying**: the knees sag first, then you drop and roll onto your side looking a little down (was a quick tip-over).
- **Squad line** online: "SQUAD  BRAVO: EXTRACTED · CHARLIE: KILLED" (or DOWN / STILL IN / LEFT), names through NameFilter.
- **Teammate down alert** online: a red "BRAVO IS DOWN" plate under the timer with a warning beep for 4 s
  (`scripts/teammate_alert_hud.gd`). Their name tag already turns red through walls.
- Riptide's card on the map picker no longer says "gray boxes, no art yet" (its art is in).
- Credits name GodotSteam (the Steam version) and Valve's trademark.
- Quest names and the wardrobe's outfit names are no longer marked as placeholders (owner approved them).
- Smoke: `extract` checks the moment plays and settles on the full value and the loot tiles; `net` checks the
  squad line and the teammate-down alert.

## 0.40.5 (Map 3: the park's outside)
The owner (2026-12-10) asked for something outside the park, easy to draw, since it's a sniping map and you can see
out from the high ground. `tools/gen_park.py` `outside()` adds the land round the fence (a ring road, fields), the lake
going on east past the fence, the highway going on both ways (piers over the water), a town of plain blocks round the
park (warehouses north, houses west and south, the far shore east), a city skyline about 1 km west and low stepped hills
all round about 1.4 km out, softened by the fog. All of it is looks only (box flag 0): no collision, nothing for the
server or the AI, about 3,300 plain boxes in the map's one box mesh. An invisible wall (flag 2) over the fence, up to
80 m, keeps players from dropping out of the map from a roof. Navigation re-baked.

## 0.40.4 (Polish sweep: pause menu, Riptide ground)
The owner (2026-12-08) asked for a sweep of the HUD, inventory, both maps and the hideout for see-through spots, odd
textures and things that don't look finished. Inventory screens, Frontlines (audited 2026-11-23) and the hideout (214
camera spots; every dark view was a camera inside a wall, which a capsule test confirmed a player can't reach) came up clean.
- Pause menu: the top button reads RESUME (was PLAY); the controls list follows the player's own key bindings
  (`HUD.controls_text()`, was hard-coded letters); the quest list stops at the bottom of the screen and shows
  "+N more (the traders list them all)" instead of running off it (`quest_tracker.gd` `_fit`).
- Riptide: the shore ground above the waterline is paved concrete slabs (`assets/materials/port_ground.tres`, a world-space
  shader; sand colour stays below 1 m) instead of one flat sand colour. Set in `tools/gen_riptide.py`.
- Smoke: the keybinds section checks the pause-menu list shows a rebound key.

## 0.40.3 (Frontlines shadows to 40 m)
The owner (2026-12-08, raise Frontlines' average FPS; picked "Shadows to 40 m now" from before/after pictures): on
Frontlines the sun's shadows reach 40 m on HIGH graphics (were 60 m; MEDIUM was already 40). Measured (perf_view, web):
about 7% fewer triangles drawn on average, busiest view 1,353k -> 1,251k. Far-off shadows fade a little sooner.
Riptide and the hideout keep 60 m (`GameSettings.FRONTLINES_SHADOW_MAX`). Smoke test `settings`.

## 0.40.2 (Map 3: the park, gray box)
The owner (2026-12-08): map 3 is an abandoned amusement park with a sniper boss, Volt, and it ships before the Steam
release. This is its gray box (layout draft 2, which the owner approved): every building, ride and path in plain
blocks, playable solo from the hideout's MAP button and online. Names other than Volt are placeholders. Volt and his
spotters are the next step; his four perches are already built.
- **The park** (`tools/gen_park.py` writes `scenes/maps/park.tscn`, 360 x 360 m, 12-minute raids): no wall round it.
  The elevated highway and a staff yard on the north, the resort hotel (four storeys, roof plant) and the monorail on
  the west, the lake on the east, the parking lots and bus loop on the south. Inside: the Main Gate and its clock
  tower, Frontier Street (saloon, sheriff, arcade, photo studio, candy shop), the Midway's game booths, prize shop,
  bumper cars and swings, the Hub with its carousel and food courts, the theater, the coaster round the Drop Tower
  (45 m), the Sky Wheel, the stunt arena, the Haunted House (spooky, not gory), go-karts, kiddie land, the spinner,
  the pirate ship, mini golf, the Splash Zone (slide tower, wave pool, the flume to the lake) and the Backlot (control
  room, float warehouse, workshop, staff offices).
- **Extracts** (6): Main Gate, Bus Lot, Service Gate, the Monorail (needs the power switch in the Backlot's control
  room), the Flume Outflow (swim out across the lake) and the Staff Tunnel (under the park; a key door comes later).
- **Sightlines** (the Riptide rule): shop rows along every path, kiosks along them, themed rockwork in the lawns,
  vans and buses in the parking lots, containers in the staff yard, boathouses on the lake walk and high roof
  parapets. 13% of open spots are seen from far away (Riptide 11%, the target was under 15%). Collision about
  49,500 triangles (budget 60,000).
- AI uses placeholder zone numbers (Scavs round the zones, the Raiders' base in the Backlot) until the owner sets them.
- `config/net_version` 35: the map list is shared between client and server.
- Tools: `riptide_audit.gd`, `riptide_swim.gd` and `riptide_sight.gd` take `-- map=park`; `tools/park_view.gd` takes
  pictures of the park.

## 0.40.1 (Faster raid starts online)
The owner (2026-12-08): "loading into an online raid on frontlines it took me 30+ seconds ... on the loading screen".
The server built the whole Frontlines map (loading it and its ~300k-triangle collision shape) while everyone waited,
whenever no Frontlines raid was already running, and every other raid on the server froze meanwhile. Measured in the
sandbox: 7.5 s, slower on the real server. Gameplay is unchanged.
- The real server now loads every map and builds its collision shape once, when it starts (`Network.warm_maps`, about
  5 s before anyone can join), and keeps them. Starting a Frontlines raid: 7.5 s -> 0.24 s (Riptide 0.3 s -> 0.03 s).
- The server log says how long each raid's map took ("map ready in N s"), and when the maps are ready.

## 0.40.0 (The wallet: tokens, gems and the battle pass)
The owner (2026-12-08): start what earns money, without spending any yet. Two new currencies on top of earned money:
**tokens** (free, from the battle pass) and **gems** (bought; not on sale yet), and **Season 1's battle pass**. No paid
random boxes, and every skin in the game today stays free. The owner OK'd the numbers below.
- **SHOP** on the menu bar (and the phone tabs): your tokens and gems, the gem packs and their prices (shown, not on
  sale until the Steam release), the battle pass's 50 tiers with CLAIM REWARDS and UNLOCK PAID TRACK (950 gems), the
  skins shop (empty until the new skins are made) and the PvP stash's next upgrade for gems (150 / 350 / 700, the same
  upgrades earned money buys). Spending gems asks once more on the button, with the price. Needs the PvP account.
- **Pass XP** from PvP raids, counted by the server: 100 for playing, 300 more for extracting, 50 a kill (100 a PMC,
  150 the boss), up to 10 kills. 1,000 XP a tier. Free track: $5,000 or 40 tokens a tier, 150 tokens every 10th.
  Paid track: 70 gems every 5th tier (700 a season), 60 tokens on the rest.
- **The wallet is account-wide** and kept by the server's database apart from the PvP stash, so an expedition never
  wipes it. Every change is checked and made by the server, writes a history line, and counts once even if retried.
- **A tidier top bar** (owner: "the top bar is so cluttered"): OPTIONS, CRAFT, LOADOUTS and the free kit move into a
  MENU drop-down by AS / MAP / START RAID; SHOP becomes a purple gem counter beside your money ("1250 GEMS").
- **Test gems** for playtesting: accounts named in the server's `BLOXOV_TEST_WALLET` setting get a TEST button.
- DOWNLOAD MY PvP DATA includes the wallet and its history; the privacy page says what's kept.
- **Net version 34** (new account actions; `scripts/wallet_rules.gd` is a shared rule file). `docs/context/WALLET.md`.
- Smoke test `wallet`; Stash API tests for the wallet.

## 0.39.44 (Playtest settings off)
The owner (2026-12-08, polish for Steam: "Riptide raids should be 15 mins, we can make AI normal in it again too"):
the friends' playtest settings from 0.35.18-0.35.29 are switched off.
- Riptide raids last 15 minutes again (were 60), online and solo (`Network.PLAYTEST_RAID_TIME` 0).
- Riptide has its full AI again (were about half; `Network.playtest_ai_scale` 1.0).
- The free camera (F2) is back to solo raids only, leashed and stopped by walls; it no longer works in the hideout
  (`FreeCam.playtest_anywhere` false).

## 0.39.43 (The Steam version)
The owner (2026-12-04, "We can start steam build"): the desktop build becomes the Steam version, on Valve's free test
app (480) until Bloxov's own Steam app exists after the $100 fee. Gameplay is unchanged.
- **GodotSteam** (4.24, the GDExtension plugin) goes in the Windows build only: `tools/get_godotsteam.sh` downloads it
  (pinned version and checksum) into `addons/godotsteam/`, which isn't committed. CI's desktop job runs it, checks the
  Steam libraries ship next to the .exe, and starts the game. The web game and the server never have it.
- `scripts/steam_build.gd` (SteamBuild) starts Steam from the title screen and is a harmless no everywhere without it.
  **The app id is one line there (`APP_ID := 480`)**; the server's check reads `STEAM_APP_ID`.
- **The Steam overlay** (Shift+Tab) works once Steam starts (GodotSteam runs Steam's callbacks every frame).
- **SIGN IN WITH STEAM** on the PvP sign-in page: the game gets a ticket from Steam, the server's Stash API checks it
  with Steam's Web API and signs in to the linked account. No linked account: CREATE ACCOUNT WITH STEAM (a username,
  no password, a recovery code that can set one for the website), or sign in with a password and press **LINK STEAM**
  on the account page (UNLINK STEAM undoes it). One Steam account per PvP account. Needs `STEAM_WEB_API_KEY` and
  `STEAM_APP_ID` on the server (Steamworks gives the key once the app exists); without them it says Steam sign-in
  isn't on yet. DOWNLOAD MY PvP DATA lists the linked Steam ID.
- **Steam Cloud for the PvE save**: every save also goes to Steam Cloud, and the game loads whichever copy (this
  computer's or the cloud's) was saved last.
- The privacy page (in game and on bloxov.com) says what Steam adds: the Steam ID for Steam sign-in, the cloud copy.
- Smoke test `steam`; Stash API tests for Steam sign-in, sign-up, linking and the Web API answer.

## 0.39.42 (Lighter far detail sooner)
The owner (2026-12-01, Frontlines speed: "yes as long as it doesn't look bad for player"): far models switch to their
lighter levels of detail sooner. Godot's default allows 1 pixel of difference on screen; now HIGH allows 4, MEDIUM 6
and LOW 8 (`GameSettings.LOD_PIXELS`, set on the game's viewport with the graphics setting).
- Measured (perf_view, web, xvfb, HIGH): average view 1,021k -> 945k triangles, busiest view 1,570k -> 1,349k (-14%).
  Draw calls unchanged. Pictures (project files frontlines-speed/lod-sooner-0.39.42-*.png): no difference seen, even
  zoomed in on the far town.

## 0.39.41 (Outdoor pieces drawn in squares, lighter far building meshes)
The owner (2026-12-01, Frontlines speed, next step: cut the triangles of building outsides and outdoor pieces). Looks
the same: same triangles, the engine just skips more of them. Nothing changes for collision, cover or the AI.
- The big outdoor pieces (ruins, walls, containers, trucks, rocks, berms, the train, kerbs and the rest that doesn't
  sway) were one mesh per 100 m chunk, so any bit of a chunk in view or in the sun's shadow range drew all of it. They
  are now `Cell_x_z` nodes, one per 30 m square (art_source/scripts/make_outdoor.py `CELL`), like the small clutter's
  `Small_x_z`. What sways in the wind (wires, tents, nets) stays in the chunk's own mesh.
- Building far meshes get levels of detail like an imported model (tools/far_bake.gd `with_lods`; `-- lods` adds them
  to the baked meshes without re-baking): a lighter one is drawn only where the difference is under about a pixel.
- Smoke test: the online loot part no longer waits 15 s of real time for a scav in a backpack that may never come
  (it timed the whole test out on CI); if none spawned at the start, the test brings one in at a spawner spot.
- Measured (perf_view, web, xvfb): average view 1,163k -> 1,021k triangles (-12%), busiest view 1,742k -> 1,570k.
  Draw calls go up a little (busiest view 1,311 -> 1,452): more, smaller pieces. Pictures:
  project files frontlines-speed/outdoor-cells-0.39.41-before-after.png. perf_view's parts now print triangles too.

## 0.39.40 (Small outdoor clutter hidden when far)
The owner (2026-12-01, Frontlines speed idea 4): the small outdoor clutter (sandbags, junk, rubble, litter, drums, tank
traps, crates, hesco, barriers, road burns and skid marks, dumpsters, stones, logs, benches, hay, planters) isn't drawn
beyond about 80 m. Looks only: every piece still collides, blocks shots and covers the AI exactly as before.
- The `Small_x_z` pieces from 0.39.39 now have a draw distance of 80 m (to each 30 m square's middle, so a piece
  goes somewhere between about 60 and 100 m) with an 8 m margin so nothing flickers at the edge. Fence bits and
  ruins, walls, containers, trucks, rocks and berms are big enough to read from far away and stay drawn.
- Measured (perf_view, web, xvfb): average view 1,175k -> 1,162k triangles, busiest view 1,775k -> 1,741k, draw
  calls in the busiest view 1,451 -> 1,274 (below the 1,362 before 0.39.39). A small gain: the clutter is only a
  fifth of the outdoor triangles.

## 0.39.39 (Lighter sun shadows)
The owner (2026-12-01, Frontlines speed idea 3, OK'd a small look change): fewer things cast sun shadows. The sun's
shadow pass drew about 100 ms of a busy Frontlines frame (measured on the web build under xvfb).
- **Bushes, the far versions of trees and small outdoor clutter no longer cast sun shadows** (sandbags, junk, rubble,
  litter, drums, tank traps, crates, hesco, barriers, road burns and skid marks, dumpsters, stones, logs, benches, hay,
  planters). Big pieces (ruins, walls, containers, trucks, rocks, berms), buildings, near trees and characters keep
  theirs. Tufts already had none.
- The outdoor models draw that small clutter as separate pieces (30 m squares of each chunk, named `Small_x_z`), which
  the import script (`tools/building_import.gd`) switches shadow-less; step 4 will hide them when far. Same
  triangles, same textures, same collision (`collision.json` and the border model are unchanged).
- Measured (perf_view, web, xvfb): average view 1,252k -> 1,175k triangles (-6%), busiest view 1,876k -> 1,775k.
  Draw calls in the busiest view went up (1,362 -> 1,451) because of the separate clutter pieces; frame times there
  are too noisy to compare.

## 0.39.38 (Ladders catch you at a gapped edge)
Found by the Riptide audit: climbing a ladder up, turning round at the top and walking back off the edge over it, the
ladder didn't catch you and you fell (14 m from the tower, which kills).
- **Walking off the top edge over a ladder catches you even when the ladder is set a little out from the deck.** The
  catch only fired within 0.25 m of the ladder's line, but with the deck's edge further back than that you were on the
  floor right up to the drop and never got that close. Now it also fires within a metre of the ladder when there's no
  floor just ahead of you. A bug fix (it restores the catch you were meant to get), no new numbers.

## 0.39.37 (Building insides drawn only up close)
The owner (2026-11-30, on a speed study: Frontlines has about twice Riptide's triangles): split each Frontlines
building into its outside and its insides and draw the insides only within about 30 m, looking the same.
- Each building already had an outside-only version (its far mesh: the outside and whatever shows through its
  windows and doors). It is now used from 30 m past the building's sides (was 70 m from its middle), so the rooms you
  can't see from out there aren't drawn. From inside or up close it's the full model, as before. On lower graphics
  settings it switches sooner, as before.
- The far meshes are re-baked from the 0.39.36 buildings (they were still the older, heavier ones), and the bake
  now also looks from where you'd stand at the switch, in perspective, so every bit of room seen through a window
  from there is kept. Checked with the new `tools/far_compare.gd` (every building, 32 views just past its switch,
  outside-only vs full model): the only differences are swaying leaves and water.
- Fixed: a building could be missing entirely if a raid started with you within 5 m of its switch distance (both
  versions waited for you to move 5 m). The outside-only version now starts a little early instead.
- Measured (`tools/perf_view.gd web`, 32 views round town): 1,287k -> 1,252k triangles a frame on average (-2.7%);
  frame times were within the run-to-run noise. Building insides turned out to be a small part of the frame: hiding
  every inside on the map would only reach -5.4%.

## 0.39.36 (Lighter Frontlines: fewer triangles, same look)
The owner (2026-11-22): "is there anything we can do to clean up the triangles while keeping quality or stuff to do
to increase performance?" ("Yesss do these things").
- Buildings: the baked sky light (`art_source/scripts/bake_light.py`) cuts big walls and floors into 1 m cells; now
  the cells are joined back into bigger rectangles wherever the light over them is even (`_merge`), so the picture is
  the same (checked pixel by pixel on 10 views) with fewer triangles. All 37 Frontlines buildings rebuilt:
  899,320 -> 795,222 triangles (-11.6%), the models 103.8 -> 91.8 MB (a smaller download on the web).
- Trees: the full trees are drawn within about 45 m (was 75 m); further out the existing cheap far version is shown
  (`scripts/trees.gd` `FAR_FROM` 110 -> 80). Looks only, nothing in a fight changes.
- Checked first (2026-11-22, same thread): hidden faces inside walls are only ~1% of the buildings, so they stay; no
  flickering or see-through spots were found on the map.

## 0.39.35 (AI PMC routes)
The owner (2026-11-23): AI PMCs "die off spawn so much", asked for a set of paths the bots pick from at random, and
(on the plan) that bots on a route still fight and kill what they run into.
- `scripts/pmc_routes.gd`: 12 hand-made Frontlines routes (start area, loot stops, turns, the extract at the end). A bot
  picks one at random from those starting within 80 m of it and walks it stop by stop, searching at loot stops. No
  routes on Riptide yet (bots are off there).
- A blocked route (other AI near the next stop) makes the bot hide nearby and wait up to 20 s, then carry on, instead
  of rerouting across open ground.
- Fighting AI: bots still fight to the kill, from cover, but no longer chase a Scav or Raider more than 15 m from where
  the fight started. Players are chased as before.
- Shot from far away (over 45 m, e.g. a sniper): the bot takes cover at once instead of trading shots in the open.
- Test raids (10 Frontlines raids, 3 bots each, before / after): containers searched per bot 1.8 / 2.9, places
  visited 7 / 2.9, bots killed 12 / 13 of 30 (snipers 1 / 0), extracted 15 / 13. Raiders are now the main killer.
- Smoke test: new `pmc_routes` section.

## 0.39.34 (No AI in your face as you load in)
The owner (2026-11-24): "I've had multiple raids where a player is loading in and dies before they can even move to
an AI."
- At raid start, no AI now starts within `min_distance_from_player` of where a player will spawn (40 m on Frontlines
  and Riptide) or anywhere that start can see. A visible spawn point is no longer a fallback while the start guard
  is on, so a scav can't be placed in a loading player's view just because no hidden spot was left.
- The start guard now stays on past its first 60 seconds while someone in the raid is still loading in (no body
  yet), up to 2 minutes, so a slow first load is covered too. Offline nothing changes: the player is there from the
  start.
- Snipers held back from a perch that looks down on a start come in once the guard is over. Bosses are held back
  only if their room can be seen from a start; they still start in their lairs as before.
- AI PMCs (bots) still use player spawn points as before: no AI combat behavior, map or bot-placement changes.
- Search: the web build's sitemap now lists the privacy page (https://bloxov.com/privacy/) as well as the game.
- Smoke test: a visible spawn point is never used while a player loads in; one behind cover is; the guard ends
  after the start.

## 0.39.33 (Your secure pocket comes home as you left it)
The owner's play tester (2026-11-23): "I have things in my secure container; when I replace those items in raid with
valuables and die, they get replaced with what I had in them before loading in. I replaced 2 energy drinks in raid
with 2 diamond rings and I died but I lost diamond rings and energy drinks stays."
- Online, dying, leaving or going MIA now saves the secure pocket as it was at the end of the raid, not as it came
  in. The server checks it against what it counted you carrying, so nothing appears from nowhere.
- Extracting is unchanged: you keep everything you came out with.
- If the game can't send its last word (a crash or a lost connection), the pocket you came in with comes home, as
  before.
- Quest items still never survive a death.
- Smoke test: 2 energy drinks swapped for 2 diamond rings in the secure pocket survive a death; with no last word,
  the drinks come home.

## 0.39.32 (Frontlines loads faster)
The owner (2026-11-23): "It seems like frontlines takes forever to load but not riptide?" Measured in a web build
(tools/map_load_probe.gd natively; a probe autoload in a throwaway web export): Frontlines simply has far more to set
up than Riptide: 7x the collision triangles (304k vs 43k), 1.9M tree vertices built from the tree list (Riptide has no
trees), and more building and outdoor models. In the browser, START RAID to the first frame took ~5.9 s of game work
on Frontlines (2.6 s getting ready + 3.3 s frozen making the raid) vs ~2.1 s on Riptide, and the first drawn frame
was ~2.5x Riptide's. No gameplay, map or look changes.
- The raid's trees start building behind the title screen's buttons (a few ms a frame, as the hideout already did),
  and whatever's left is finished by START RAID's counted loading steps (RaidPrep) instead of inside the frozen
  frame that makes the raid.
- The raid's box map reuses the collision triangles RaidPrep already built instead of building and fingerprinting
  all 912k corners again (BoxMap `_prepped`).
- The raid's cover prints "Raid load (map): N s from START RAID to playing" to the browser console, to read real
  machines' load times.
- Web build, same machine: the frozen frame that makes a Frontlines raid 3.3 s -> 1.4 s; START RAID's game work
  5.9 s -> 4.7 s when the title screen / hideout had time to build the trees (unchanged total when START RAID comes
  straight away, but the bar counts instead of freezing). Smoke test: the reused triangles match building them again.

## 0.39.31 (Raijin holds his ground)
Owner, 2026-11-23: a friend ran straight at Raijin in blue armor with a kitted Hornet and won; "raijin needs to be a
bit stronger". Test duels (blue armor and combat helmet, Hornet, rushing from 20 m, guards left out) showed why: his
Assault Armor wore out like a player's in about 12 Hornet hits, and he fired about 4 shots a second. Owner picked
"armor holds + fires harder":
- **His armor and helmet hold up while he's alive.** The hits are still counted: they end up on his body as worn as
  they would have been, so the loot is the same as before.
- **He fires harder:** 7-round bursts (was 5) with 0.25-0.4 s pauses (was 0.5-0.75 s). Health stays 400.
- In 60 test duels a rusher landing 60% of their shots now wins about 1 in 3 (was every time); one landing 40%
  wins about 1 in 60 (was about 1 in 3).
- Smoke test: Raijin's bursts and his armor holding, then wearing in on his body.
## 0.39.30 (A cleaner skill tree)
The owner (2026-11-23): the skill tree "looks ugly cuz theres so many boxes". Each upside is now one bar of 12 thin
segments that fills up green, with a single +1% button above it (MAXED when full) and its count beside the value
(e.g. "+9.0%  (7 / 12)"). The passive keeps its three rank boxes. Same rules and prices; only the look changed.
## 0.39.29 (Richer AI PMCs, Orbit and Ace)
The owner (2026-11-23): AI PMCs were "a little too homeless", they should have better loot overall and well-geared ones
should be a bit more common ("you should be rewarded from killing a PMC (sometimes)"); Orbit and Ace's loot was
underwhelming. The owner picked the plan as written.
- **Three kit levels for AI PMCs**, rolled from the bot's id: **Light** (half of them, about today's kit: light armor
  70%, an Old Helmet 30%, a small backpack half the time, 0-1 attachments, 2-3 items), **Kitted** (35%: light armor,
  heavy 15%; a helmet 70%, Combat 1 in 4; a small or medium backpack; 1-2 attachments; 3-5 items; a medkit; a valuable
  of uncommon or better) and **Geared** (15%: heavy armor, Combat Helmet, a medium or large backpack, 2-3 attachments
  with a purple one 1 time in 4, a Hornet, Brawler or Viper 1 time in 3, 4-6 items, 2 medkits, a grenade, a valuable of
  rare or better). A bot's body is worth about $27k on average (was about $17k); a Geared one about $60k.
- **Richer bot items**: the AI PMC loot table's rare valuables go from 10 to 14 and epic from 2 to 4.
- **Orbit and Ace**: their Hound gets a third attachment (Ace a Drum Mag, Orbit a Heavy Suppressor); they wear a Large
  Backpack with their loot inside; 5-7 items from a new boss table (rare and epic doubled, legendary added); one more
  epic or legendary valuable on top of their Orders or Chip. Bon, Raijin and the guards are unchanged.
- The economy sim (`tools/economy_sim.gd`) rolls the new kits and lists Ace and Orbit.
- Net version 33 (loot changed).

## 0.39.28 (Best attachments are found, never bought)
The owner (2026-11-22): "The new purple attachments should not be able to be bought, these should be rarer items only
found." Drop rates stay as they were; the owner picked filling the gaps.
- **Out of the shop**: Ponta level 3 no longer sells the Tactical Grip, Heavy Suppressor, Full Choke or Drum Mag.
  No quest, recipe or Ming box gives them either. The 8x Scope stays in the shop.
- **Full Choke found in more places**: it now drops off Raider and AI PMC bodies and in Site Zero's core, like the
  other three (it was Bunker-only).
- **Riptide's ship armory**: its lockers now hold a Best attachment about 1 roll in 45.
- Net version 32 (trader stock and loot changed).

## 0.39.27 (Skill points per character)
The owner (2026-11-22): "per character you get 20 in total (level 1-20 1 per level) and then when you prestige you
can get more", +2 per prestige, a cap of 30 per character (owner's pick). Long-time players are stronger, but not by
so much that new players can't win.
- **Each character has its own points**: 1 per level, levels 1 to 20, the first time only (20), and 2 per expedition
  escape (a prestige), 30 at most. There is no shared pool any more: a character's points only go on that character
  (and never on one you don't own; the server checks it).
- **A bigger tree, smaller steps**: each upside takes 12 points at +1% each (was 5 at +2%), passive ranks 2 and 3
  cost 3 points each (was 2). A full tree costs exactly 30, so a capped character fills everything and a 20-point
  one has to choose. The tree's nodes shrink to fit a short screen.
- **Old saves**: each character's level points come from the highest level it reached (the old 2 at level 10 and 3
  at level 20 say how far it got before an expedition), expedition points stay, and every spent point comes back free
  to place again.
- **AI PMCs** get 1 point per level like a player (levels 5-15, so 5-15 points), placed at random.
- Net version 31 (the server's point check changed).
## 0.39.26 (Raijin and his guards fight you on the stairs)
The owner's friend shot Raijin and his guards down from a stairway while they stood in the open and did nothing.
- **Why:** a boss zone's height band (0.35.34: Riptide's lab, Fore and Aft stop at the decks above and below) had no
  slack. It was meant for where they patrol, but it was also used for where they fight and what they hear. So a shooter
  just above the lab's band (the moon pool ramp, the stairwells' upper flights) was "outside their area": his shots
  went unheard, calls for help were ignored, and the moment Raijin followed you up a step past the band he gave up the
  fight on the spot, turned his back and couldn't spot you again for 6 s.
- **Fix:** the band gets the same 40 m leash the zone already had sideways: they still patrol only their own decks, but
  fight, hear and come after you up and down stairs as far as they already did past the edge of their area. Applies to
  every boss crew with a height band (Raijin, Ace, Orbit). Test raid (player on the moon pool ramp): before, Raijin
  went idle 1 m from the player after 29 shots; now he keeps fighting (60 shots in 15 s).
- Smoke test: Raijin doesn't give up a fight on the stairs just above the lab.
## 0.39.24 (No crouching or lying down while swimming)
The owner found you could crouch and go prone in deep water, and doing it dropped your eyes under the surface so you
could see under the water. Now, afloat:
- Crouch and prone do nothing, and going into the water always stands you straight up (no ceiling check, so being
  crouched under a pier doesn't keep you low).
- Your eyes stay at standing height, even downed, and never go less than 0.15 m above the surface (also while you sink
  for a moment after jumping in).
- Smoke test (riptide): crouch and prone afloat are refused and the camera stays above the water (before the fix it
  was 0.87 m under).
- Smoke test (sound): the far-boom check now counts from an empty sound mix, so sounds still playing from earlier
  sections on a slow runner (46 on Windows CI) can't make the crowd limit skip the boom.
## 0.39.23 (A triangle stock on the Hound)
Owner, 2026-11-22: "The back of the hound still looks so ugly, it needs to be more triangle, its like droopy from
the back". The owner picked look A of three (`/mnt/project-files/guns/models/hound-stock-options-2026-11-22.png`).
- The stock's top edge now runs level straight back from the receiver, and only the bottom slopes down to the butt.
  The 0.38.8 wedge sloped down along its top edge, so it hung off the gun. Same length, same in every look; only the
  model changed (`make_gun.py`, `hound.glb`).
- The Hound's inventory icon is re-rendered. It still showed the old slab stock from before 0.38.8.

## 0.39.22 (Damage drop-off, pistol nerf, SMG kick, ammo names)
Owner, 2026-11-22: a Hound bullet doing 56 to the head at any range was too much. Player guns now lose damage with
distance, and full-auto heads count less (the bots' own damage is unchanged):
- **Drop-off on every gun** ("falloff": full damage up to the first range, weakest from the second and beyond):
  Hound and Reaper 30 m to 80 m (65%), Wasp 15 m to 40 m (55%), Hornet 20 m to 50 m (60%), Stinger and Viper 15 m to
  40 m (60%), Talon 60 m to 150 m (80%), Lancer 80 m to 200 m (85%). Mauler and Brawler unchanged (12 m to 30 m, 40%).
- **Full-auto headshots 1.6x** (Hound, Reaper, Wasp, Hornet; was 2x). A close Hound headshot does 45 (was 56), so a
  scav takes 3 Hound headshots instead of 2; body shots up close are unchanged (4). Pistols and rifles keep theirs.
- The Lancer still kills with one to the head or two to the body at any range, the Talon with three to the body.
- **Pistol nerf** (owner, 2026-11-22: "Viper damage is like WAYY too strong"): Viper 24 damage (was 30), 1.8x heads
  (was 2.5x), 170 rpm (was 200): 5 body shots or 3 headshots to kill (was 4 or 2). Stinger 14 damage (was 17), 1.8x
  heads (was 2.5x): 8 body shots or 4 headshots (was 6 or 3).
- **SMGs kick more** (owner, 2026-11-22: kitted SMGs had almost no recoil; a fully kitted Hornet should feel like
  the old Wasp): Wasp 750 rpm (was 900), kick 1.3 (was 0.9), side kick 0.55 (was 0.4); Hornet kick 1.4 (was 1.15),
  side kick 0.6 (was 0.5). Fully kitted, either one now kicks about like the old bare Wasp.
- **Ammo named by gun type** (owner, 2026-11-22): Rifle Rounds (Hound, Reaper), Pistol Rounds (Stinger, Viper),
  SMG Rounds (Wasp, Hornet), Shotgun Shells (Mauler, Brawler), Sniper Rounds (Lancer, Talon). Names only: the items
  are the same, so ammo already in stashes keeps working.
- The stat bars' range bar now measures where a gun's damage has fallen off the most.
Net version 30 (the server judges gun damage).
## 0.39.21 (AI PMCs: sharp ears)
The owner: AI PMCs "need to be way better at detecting if there are players around them". Plan approved 2026-11-22.
Only the AI PMCs change, and only for noises a player makes; scavs, Raiders, snipers and Raijin hear as before, and
bots hear other AI's noises as before.
- **Gunshots** carry 2.5x the gun's noise to a bot (AK ~88 m, sniper 150 m; a suppressor halves it). Within 50 m
  every bot reacts: curious ones jog over to look, cautious ones (and ones on their way out) get into cover and watch
  that way for 8 s. Farther off, cautious bots steer round the fight as before.
- **Footsteps** carry 2x: walking 20 m, sprinting 56 m, crouch-walking 3 m (online it was silent; now bots only),
  prone silent.
- **New noises** only bots hear: reloading 10 m, a heal 6 m, a door opening or shutting 15 m (the server is told about
  reloads and heals: new `_made_noise` call, net version 29).
- **Walls**: a noise through a wall carries 60% as far. Its guess of where the noise was is off by ~1 m per 10 m.
- **Reactions**: it turns to the noise in about a quarter of a second, then jogs over (not the scavs' slow walk).
  Steps coming its way within 20 m: it stops and aims that way for 6 s, then goes to look.
- **Eyes**: for 20 s after hearing a player it spots anyone toward that noise twice as fast.
- **Memory**: having lost someone in a fight it hunts round where it last saw them for 45 s (was 30 s); hearing a
  player beats its "keep away from other AI" rule while it investigates.
- **Shot at** (owner's pick, "suppression + hide"): a player's bullet passing within 5 m (was 2.5 m) or hitting it pins
  a bot down for 3 s: it ducks into cover first, stays down instead of peeking, and its shots land 70% as often.
  Hit by someone it can't see, it gets into cover from them and waits 10 s watching where the shot came from,
  instead of walking toward them in the open.

## 0.39.20 (Riptide: the ship's insides, railings and clutter)
The owner asked for more in the ship (2026-11-22: "big open hallways. ramps without railings like there needs to be
more noise in that boat"). Looks and a little cover only; doors, ladders, ramps and walking room stay clear.
- **Railings** down every open side of the ship's ramps: the pier platform's ramp into the hold, both sides of the
  stern ramp, the forecastle ramp, both drill floor ramps, the rest of the two boat door ramps, and both ramps in Site
  Zero. Yellow rails with posts, 1 m over the slope, the same as the companionways'.
- **Side passages**: 18 more stores (shelves, drums, crates, tool cabinets), now on the bulkhead side too, never
  opposite another one, so there is still 4 m to walk.
- **Passage walls**: the hull's frames every 3 m, deck beams across the ceiling every 6 m, valve stations with red
  wheels and fire hose boxes on the hull side, junction boxes on the bulkheads, a cable tray and a bundle of pipes along
  each bulkhead, yellow walkway lines on the floor. These have no collision (they sit flat to the walls or overhead).
- Net version 28: the railings and the new stores collide.

## 0.39.19 (Riptide: detail pass, furnished rooms)
The owner agreed to a detail pass (2026-11-22, "yea lets do it"). The small buildings from art passes 3b-5 were bare
rooms. They now have furniture: 36 pieces against their walls, kept clear of doors, gates, low windows and loot, with
the middle of each room left open. This adds a little indoor cover, which the owner approved for Riptide's interiors
on 2026-11-20.
- **Weighbridge office**: the clerk's desk and chair, a filing cabinet, shelves of dockets.
- **Signal box**: the lever frame on the north wall with the signalman's chair, a desk, shelves.
- **Barge office**: the manager's desk, files, a counter by the south door, a chart table.
- **Rail shed, lane shed, south shed, garage**: tool cabinets, workbenches, racks, drums, crates.
- **Shipyard workshop and fab shed**: a workbench, a tool cabinet, racks, drums and crates.
- Floors are laid inside these buildings: lino in the offices, concrete in the sheds. Before, they showed bare ground.
- Net version 27: the furniture collides.

## 0.39.18 (Riptide: art pass 5, the ship's bow, the loader and the boats)
The last pieces of Riptide still drawn as grey boxes now have a model (added to `south_port`):
- **The forecastle**: the bosun's hut in white with a steel inside, the two windlasses, the white foremast.
- **The ship loader**: its tower against the ship's side in corrugated sheet, the yellow boom post, the steel plate
  over to the main deck.
- **The boats**: the pilot cutter (orange hull), the launch and the stern dinghy (white), the tug (red hull, white
  wheelhouse), each with a dark boot topping at the water and a planked or steel deck; the dinghy's canopy.
- **The map's edges**: the fence round the land side and the sea wall round the water.
Nothing that collides moved (same navigation and net version). After this pass no part of Riptide is drawn as a
plain box.

## 0.39.17 (Riptide: art pass 4, the last plain boxes on the shore)
Everything on Riptide's shore that was still drawn as a grey box now has a model (added to `south_port`), using only
the textures already on Riptide's sheet:
- **Seven small buildings**: the weighbridge office (buff block, lino floor), the rail shed (corrugated sheet), the
  signal box (buff block, green panels inside), the lane shed and the south edge shed (grey block), the south street
  garage (corrugated sheet) and the barge office (sandstone). Signs over their doors, a lamp inside each.
- **The rail line's wagons**: freight wagons with ribbed bodies, dark roofs, doors and an iron underframe.
- **Loose containers** round the port: drawn like the terminal's (line names, doors, corner posts).
- **Roof props**: the AC units, vent stacks and water tanks on the roofs from 0.39.8.
- **The spawn strip's fences and woodpiles**, **the breakwater** (concrete top, rock below the quay's edge, its wave
  wall and broken blocks), its **signal hut** and the **pilot boat's wheelhouse**.
Nothing that collides moved: the map plays exactly as before (same navigation and net version).

## 0.39.16 (Skill tree without downsides)
The owner's notes (2026-11-22, picked "Tree without downsides"):
- **Downsides are no longer bought down.** Each character's two downsides grow with level on their own and are shown
  in red beside the character in the skill tree. The tree keeps the two upside branches and the passive (a full build
  is 14 points). Points already spent on downsides come back to your pool, free.
- **No points on a character you don't own**, checked in the character rules too (the screen and the server already
  refused it).
- The skill tree's branch titles no longer hide their value when the name takes two lines.
- Net version 26.
## 0.39.15 (Gun balance and attachment tiers)
Owner (2026-11-22): the guns were too strong, the new SMG had almost no kick; bare guns should be "mid" and attachments
should make them better, with tiers. The rule now: **damage and fire rate belong to the gun, handling belongs to the
attachments.** A fully kitted Hound kicks less than a bare Reaper, but the Reaper still hits harder and fires faster.
- **Guns (bare):** Hound kick 1.2 -> 1.35, aimed spread 0.15 -> 0.17. Reaper kick 1.0 -> 1.15, side kick 0.38 -> 0.42.
  Wasp kick 0.7 -> 0.9, damage drop-off from 20 m (was 25). Hornet kick 0.85 -> 1.15, side kick 0.42 -> 0.5, drop-off
  25-50 m (was 30-60). Brawler 150 -> 120 rounds a minute, pellet spread 3.6 -> 4.0. Talon damage 55 -> 45 (three body
  shots, no one-shot heads), 150 -> 120 rounds a minute, kick 2.6 -> 3.0. Stinger, Viper, Mauler and Lancer unchanged.
- **Today's attachments are the Good tier:** Foregrip kick -18% (was -20%), Suppressor kick -5% (was -10%), Red Dot
  (Basic) aims 10% faster (was 15%).
- **8 new attachments.** Basic (Ponta level 1, Gun Store, Raider drops): Taped Grip (kick -10%), Muzzle Brake (kick -8%,
  15% louder), Fast Mag (reload 15% faster). Good (Ponta level 2): Holo Sight (aims 15% faster, aimed spread -5%). Best
  (Ponta level 3, Raiders and AI PMCs rarely, the bunker, Site Zero's core, Bon now drops a Tactical Grip instead of a
  Foregrip): Tactical Grip (kick -25%, aims 5% faster), Heavy Suppressor (60% quieter, kick -12%, aims 5% slower), Full
  Choke (pellets 25% tighter), Drum Mag (double rounds, reload 25% and aim 10% slower). Taped Grip can be crafted at
  bench level 1. Each uses an existing model in its tier's finish (Basic bare steel, Good olive, Best coyote tan).
- Any suppressor counts for "quiet" kills and quieter shots, online too. Net version 53 (gun numbers and items changed).
- Smoke test: tiers get better in order, a kitted Hound vs a bare Reaper, attachments never touch damage or fire rate.
## 0.39.14 (AI PMCs fight like players)
Owner (2026-11-22): AI PMCs are "standing still, not shooting back that much, not taking proper cover (like cover over
a tree)". They fight with the Raider brain (a duel test against a player gave the same shots and moves as a Raider);
three of its habits look wrong on a PMC. Owner OK'd all three fixes (2026-11-22), for AI PMCs only (scavs, Raiders, snipers and bosses
unchanged: same-seed AI log identical before and after, `tests/ai_same_check.gd`):
- **Real cover:** a spot only counts when it hides the bot's head and both shoulders (`PmcAI._hides_at`), not one
  line to the middle of its chest (a tree trunk did, with both shoulders showing).
- **Shoots on the way to cover** (`_fires_on_cover_runs`; the other AI only do after trading shots in the open), and
  **doesn't run from a shooter within 30 m** (`NO_BREAK_NEAR`; was 12 m): 5 of 18 bot deaths in a raid check were bots
  shot in the back while breaking off a fight with AI.
- **Hurt, it gets into cover** when it loses sight of you (`_wait_for_target`) instead of standing in the open for up
  to 15 s.
- Duel test (14 spots, player 18-35 m off shooting it): shots per 20 s 21 -> 30, bots killed 7 -> 4, body showing
  while "in cover" 37% -> 28% of the time.

## 0.39.13 (Hideout tidy: the garage hole, props in the walls)
Owner 2026-11-22: "the new truck area has like this hole in the side making us able to see through the map ... make
sure nothing is stuck in walls and all the things are put in spots properly". Looks and placement only, no gameplay.
- **The garage hole**: east of the garage's mouth the cave rock bulged in past the garage's wall, which left a slot at
  the mouth's corner you could see out of the map through (from inside the garage, and from the hall). The rock there
  now steps out to meet the mouth's concrete frame (`Tunnel.snap` in `make_hideout.py`), leaving a small nook beside
  the door; the work lamp that stood buried in the armory's frame now stands in it, lighting the way in.
- **Props buried in the concrete**: most of the duffel heaps, both crate stacks and three work lamps round the hall's
  wall had ended up inside the tunnel mouths' frames (the frames stand 2.4 m out beside each mouth), some with a drum
  half sticking out. Each now slides along the wall to the nearest spot clear of the frames, the pillars (still a way
  round them) and each other; the two crate stacks and one duffel heap had no room left in the cave's corners and go.
- The crates at the armory's far end sit 0.5 m further from its end wall (their drum was inside it); the tyres in the
  garage 0.15 m further off its wall (the turned ones poked into it).
- Re-baked: the hideout's light, the crew's walk mesh, the roof grit map. New tool `tools/hideout_tidy_view.gd`
  (pictures from any spots in the hideout). Before/after: project file `hideout/tidy-0.39/before-after.png`.

## 0.39.12 (Free camera off online)
The playtest free camera (F2 / CAM) now works only offline, in PvE (owner: "turn off free camera in online"). It was
already off in online raids; now it's also off in the hideout while connected to the server and on the PvP stash. Offline
PvE raids and the PvE hideout keep it as before (flies anywhere while the playtest switch is on). If it's on when you go
online, it switches itself off. Smoke test checks each case.

## 0.39.11 (Riptide: art pass 3b, the grain terminal, the shipyard and the transit sheds)
The south of the port gets its model (`south_port`, `art_source/scripts/make_riptide_south.py`), as the north point did
in 3a, using only the textures already on Riptide's sheet:
- **Grain terminal**: the silo bank in slip-formed concrete (pour lines, a joint between each bin, an iron band round
  the top), the covered conveyor to the headhouse, the headhouse in concrete with a GRAIN TERMINAL sign, the grain
  store in buff block (concrete inside, high-bay lamps, heaps of grain), the hopper wagons on the siding.
- **Shipyard**: the unfinished hull on the slipway (red hull paint and a boot topping outside, bare steel inside),
  the steel deck, the plank scaffold and yellow posts; the fab shed in pale cladding; the block workshop; the plank
  boathouse; timber stacks.
- **Transit sheds 1-3**: corrugated sheet on a block plinth, numbered on both ends and the quay side, lamps, pallets.
- **Windows** (the tester's "badly placed windows"): the grain store and the fab shed had none, so they get a row of
  high windows down their long walls. The transit sheds get high windows on the port side only, so the ship still
  sees a blank wall. The workshop gets two. All of them sit above head height: they let light in but give no new
  sightlines at eye level.
- Net version 24 (the map changed).
## 0.39.10 (NINE's files can't be pocketed)
- The secure pocket won't take the Subject 09 files (owner 2026-11-21), so you have to get out alive to keep them.
  Online the server also drops one from the secure pocket on a death.

## 0.39.9 (NINE's files)
The owner's ask (2026-11-21: "add subject 09 files in site zero", picked "every raid"):
- **Three Subject 09 files** in Site Zero, on Riptide, in the same spot every raid: **File 1: Intake** in the director's
  safe, **File 2: Trials** in the holding block's receiving crate, **File 3: Escape** in the server room crate. Each is
  a small 1x1 folder with a few lines of NINE's story. They only count once you bring them out; die and they're lost
  like any loot. Online there's one of each per raid, so other players can get there first.
- **NINE unlocks for free** once all three are in your stash (the CHARACTERS screen shows which you have, "UNLOCK WITH
  THE FILES"); the unlock uses them up. Traders won't buy them.
- Server checks the unlock (net version 23).

## 0.39.8 (Riptide: windows and roof access)
The tester's notes and the owner's answers (2026-11-20: "move badly placed windows ... you're an architect"; "roof
access on most buildings", roof props only, no roof cover):
- **Windows**: the cannery's 46 m hall had just one window at each end. It now has a row of high factory windows down
  each long side, between the gates, and the two by the office deck light its offices. Its west window sat where the
  clerks' office wall meets the outside wall and has moved onto the office. In the bridge tower's bosun's store, a long
  run of shelving covered the window; it's now two runs with the window between them. A check of every Riptide window
  (inside walls, floors, props or buildings in front of it, crowded corners and doors) finds nothing else.
- **Roof access**: a ladder up the 19 buildings that had no way onto the roof (canteen, garage, the sheds, the transit
  sheds, the grain store, the shipyard's buildings...). Each one is on a blank stretch of outside wall, clear of doors,
  windows and anything at its foot. Every roof gets an AC unit and a vent stack, and the big ones a water tank, all
  under a metre: something to see, not a wall to hide behind. The ladder and map audits climb every one.
- Net version 22 (the map changed).

## 0.39.7 (Riptide: the lifeboat, the impound room, the Port Clinic, new meds)
Owner's answers to the tester's Riptide feedback (2026-11-20, "Yea looks good" to the numbers):
- **Lifeboat extract** replaces the Stern Ladder: a boat deck off A deck's corridor end on the bridge tower, the
  lifeboat hung in its davits over the side. Throw the winch: the alarm blares (the AI come to look) and the boat is
  ready 30 s later. The stern ladder and dinghy stay as a way on and off the ship.
- **Bow Pilot Boat** now needs its engine started from the wheelhouse: the same alarm, ready in 20 s.
  `MapSwitch.open_delay` (the prompt counts down "Wait... N s", then "Ready").
- **Harbor Tower impound room**: off the harbourmaster's office (floor 1), behind a steel door the new
  **Impound Key** opens (rare: ship's bridge safes, the workshops, 2% of Riptide's scavs). A weapon crate, a safe and
  the seized cargo; its loot is out of the AI's reach.
- **Port Clinic** (no key): the north street's middle shed. A waiting room (benches, reception) and two treatment
  bays, a med cabinet and a crate, mostly medical loot. Signs over both doors, on the map as PORT CLINIC.
- **Painkillers** (heal 15, 1 s, six to a stack, uncommon, $900) and the **Trauma Kit** (heal 100, 7 s, 2x2, rare,
  $5,500): found in the clinic and the ship's sick bay. Icons, hand models, a pill-bottle sound. No real drug names;
  the kit's cross is green (a red cross on white is a protected emblem).
- Owner's notes (2026-11-21): **no more flickering strips**. A wall, the hull's side or the wall under a stairwell's
  doorway had its top face level with the floor or roof it ran into, and the two fought over every pixel (the strip
  across a stairwell doorway). Every such top now stops 2 cm short, map-wide (`settle_tops`).
- **No spy slot beside the stairs**: every stairwell flight is now its lane's full width (3.8 m). It used to leave a 10 cm
  gap down each side that looked onto the flight below.
- **An open vault door is solid** where it stands (Frontlines' bunker and bank). Its hitbox only appears once it has
  swung and nobody is in its way or in the corner behind it, so nobody is ever shut in. Riptide has no vault door (owner):
  the impound room has a plain steel door that swings into the room (`KeyDoor.look`) and is solid the same way.
- Net version 21 (the map changed). Tests for each; the map audits now skip loot behind a key door.

## 0.39.6 (Relentless Raijin)
Owner (2026-11-21): a friend shot Raijin down "while he was just moving / repositioning but there wasnt enough cover
... he needs to be more aggro for sure and more decisive". Raijin was a copy of Bon's fight style: 3-5 s of chasing,
then a 1.5-2.5 s pause, half the time side-stepping in the open, and he waited for his guards within 15 m. The owner
picked "Relentless push" (Raijin's scene only; Bon, Ace, Orbit and the guards are unchanged):
- **Chases from 60 m** (was 45) and **keeps coming 6-9 s** between breaks (was 3-5).
- **Breaks last 0.5-1 s** (was 1.5-2.5), still firing, and **no side-steps** in the open (was half the time).
- **Full speed while firing** on the push (was 80%), and **he doesn't wait for his guards** (no 15 m leash).

## 0.39.5 (AI PMCs don't stand around)
Owner (2026-11-21): a playtester killed an AI PMC that "was just standing still". Not from 0.38.11 (the six
characters): a raid check that logs every bot standing on one spot for 12 s or more (10 Frontlines raids, 30 bots)
found bots boxed in by other AI standing still for 30 s to over 2 minutes, several times a raid, waiting for every
place and every way there to be clear of other AI (the steer-round-AI rule). A bug, not a rule change:
- **Held up 12 s, a bot goes anyway** (`PmcAI.HOLD_GIVE_UP`): for 30 s (`COMMIT_TIME`) it stops steering round other
  AI and walks to a place, fighting whoever it meets (the owner's rule: "steer around AI, fight if they meet"). Same
  check after: no unhurt bot out of a fight stood still for more than ~25 s, bar one caught on something on its way to an extract (47 s). Bots still stand still while they
  search a container (4-8 s), in an extract, hiding hurt in cover, or lying low after being sniped (the AI's own
  fight rules, unchanged). No numbers the owner set changed; scavs, Raiders and bosses untouched.

## 0.39.4 (Full lobbies after a minute)
Owner (2026-11-21): "make sure it says in queue for like the first minute, and if after a minute the players dont
find 6 people total to start a raid, the players in q are q'd up with the real players in q + AI bots".
- **One minute in the queue:** the button says IN QUEUE (n/6) the whole time (real players only, no countdown). The
  minute starts with the first player who queued; anyone who joins later doesn't restart it (`Matchmaker.BOT_WAIT`
  and `queue_countdown`, both 60 s; were 90 s alone and 30 s for a group). 6 real players start the raid at once.
- **Bots fill the lobby to 6 PMCs** (`Matchmaker.bots_fill`, on Frontlines and Riptide): a solo player gets 5 AI
  PMCs, a duo 4, and so on; was 3 PMCs in all (4 in 1 raid in 4), which `bots_fill = 0` still gives.
- The PvP smoke test runs without AI PMCs now (a full lobby of bots could hit the test players).
- Load check (4 raids at once, sandbox, full project): 2 bots a raid 17.2 ms a frame, 5 bots 20.0 ms, no bots 15.1 ms.

## 0.39.3 (The skill tree)
Owner (2026-11-20): "the traits screen to kinda be like a skill tree in its own menu".
- **OPEN SKILL TREE** on the CHARACTERS screen opens the points in their own menu (`scripts/skill_tree.gd`): the
  character at the bottom, five branches growing up from it: its two upsides (5 steps of +2%), its passive (rank 1,
  then ranks 2 and 3 for 2 points each) and its two downsides (2 steps, each a quarter smaller). Bought steps are lit
  (green upsides, brass passive, red downsides), the next one you can buy has a yellow edge, the rest are dim; each
  branch's current value sits on top. Hover a step to see what it does and costs; click the next one to buy it.
  RESET POINTS moved into the tree. The rules and numbers are the same as before.
- The CHARACTERS screen's right panel now shows the points left, the button, and what this character has bought.
- Test: the tree's branches, buying from the bottom up, points spent, BACK.
- Fix: the hideout cat could get boxed in (every straight line out grazing something) and stop walking for good;
  it now backs out the way it came (`HideoutCat._wander`). This also made the cat test fail now and then.
## 0.39.2 (Looting fixes: dropped items, found attachments, a body's gun parts)
Owner's playtest (2026-11-21).
- **Things taken out of a body and dropped at once no longer vanish online** ("my friend was swapping out backpacks
  and he dropped a golden item, and then it disappeared"): the game sent the drop before the loot move, so the server
  thought the item wasn't carried yet and threw the drop away. Now any change to the open container goes first
  whenever you drop, throw or use something (`Network.items_leaving`, `NetRaid._send_container_change`).
- **Taking a found-in-raid attachment off a gun in the PvP hideout works** ("The server didn't accept that change, so
  your PvP stash is back as it was"): the server's hideout check didn't count an attachment's found mark while it
  sat on the gun, so taking it off looked like a made-up found mark (`OnlineProfile.tally` counts `fatt`).
- **A body's gun shows its attachments** (owner: "you should be able to see the attachments on the gun in the body so
  u can take them off the gun easily without having to take the whole gun"): the same attachment slots as your own
  gun along the bottom of the body's Primary / Secondary slot; click or tap one to take it off into your inventory
  (`scripts/gun_parts_bar.gd`). Right-click "Remove ..." still works on any gun.
- **Frontlines: the half-buried dumpster by the school is gone** (it stood on a slope at map (48, 82)). Removed in the
  generator, the map's boxes and the outdoor model (`outdoor_00`); navigation re-baked. (Re-running the whole
  generator today changes other scattered pieces too, so only this dumpster was taken out of the scene.)
## 0.39.1 (Smooth view on fast screens)
Owner (2026-11-21): low FPS and dips even on strong PCs with hardware acceleration ("its not like smooth FPS i can
feel the dips"), lag spikes online, a friend's first load taking minutes, random disconnects. Measured, not guessed:
- **The view now glides on screens faster than 60 Hz.** The game moves your body 60 times a second; on a 144 Hz
  screen the camera stood still on 125 of 215 frames and then jumped (`tools/pace_probe.gd`, walking at a steady
  speed: frame-to-frame spread 118% at 144 Hz, 133% at 165 Hz, 178% at 240 Hz). That reads as dips even when the FPS
  counter is high. The camera is now drawn between the last two physics steps (`Player._smooth_view`, on the Recoil
  node): no frame stands still, spread 13% / 18% / 26% (what's left is the walking bob). Looks only: the body, shots
  and everything the server checks stay at the physics position (at most one step, ~5 cm walking, behind). 60 Hz
  screens look the same as before. Teleports aren't smoothed.
- **F3 overlay** also shows the slowest frame of the last second, draw calls and, online, the longest wait between
  server updates (about 50 ms is normal), so a tester can tell whether a hitch was their machine or the connection.
- **The server logs how it keeps up** with each 5-minute stats line while raids run: its slowest frame and how many
  frames took over 50 ms (Heroku logs).
- **The web page asks the browser to keep the downloaded game** (`navigator.storage.persist()`, not on Firefox,
  which would show a prompt), so it and the save aren't cleared when space runs low or the site wasn't visited.
- Tools: `tools/pace_probe.gd` (frame pacing), `tools/server_tick_probe.gd` (server frame time with N raids:
  one Frontlines raid with AI PMCs p50 4 ms / p99 15 ms here, two raids p50 9 / p99 37 ms, 6% of frames over budget),
  `tools/live_server_probe.gd` (joins the live server's lobby or a lone raid and times its updates: live, one raid,
  p50 55 ms / p99 62 ms, steady).

## 0.39.0 (Hideout visits)
Owner (2026-11-21): "how hard is it to make it so people can join each other's hideouts? I wanna add that", then
"for visiting friends PvP only". A new phase, built on a branch while 0.38 (Expeditions, Characters 2) went on.
- **Walk round together:** in a PvP party, your party mates in the hideout walk round it with you as their character
  in its skin, with a small name tag and footsteps (`scripts/hideout_visits.gd`). Your place goes to the server 10
  times a second and only to your party mates who are in the hideout too (`Network._hideout_state`, flags trimmed to
  crouch/prone/sprint/aim/gun). A mate who goes into a raid or leaves disappears after 3 seconds.
- **The leader's hideout:** everyone sees the party leader's hideout: their corner's decor, their trophy shelf and the
  truck parts they've built (`scripts/host_view.gd`; `HideoutDecor`/`HideoutTrophies`/`HideoutGarage` read through
  it). A banner says "VISITING <NAME>'S HIDEOUT" (or who's in yours). The stash, traders, bench and every station
  still open your own things; your corner can't be decorated while you're visiting.
- **Hanging out:** at the range your mate holds their gun and you hear and see their shots; their punches swing the
  punching bag (`Network._hideout_act`).
- Looks only: the server just passes positions and these few events along (no hideout runs there, nothing is saved
  or counts for anything), so it costs no extra hosting. No chat or player-written text (store rules); names come
  from the server, already filtered. **Net version 20** (new messages).
## 0.38.14 (Your hands match your character)
Owner (2026-11-21): the first-person hands should match the character you're playing.
- Every character's skin has its own first-person sleeves and gloves, painted from that skin's jacket and gloves
  (`art_source/scripts/make_hand_skins.py` -> `assets/models/hands/outfit/<sleeve|glove>-<id>-<skin>.png`), so VOSS
  in his officer's uniform has slate sleeves and white gloves, KORR's quartermaster coat is teal, and so on (36 new
  textures). `PlayableModels.hands_look` names them; `GunViewModels.wear` uses them as they are (the old mapping onto
  the four wardrobe colours is gone). Climbing hands too.
- `tools/hands_view.gd` takes `char=<id>/<skin>` and `keys=` for pictures. Test: every character and skin has both.

## 0.38.13 (Looser shots on the move, less war far off, key 5, Med Parts, no breath woosh)
Owner, 2026-11-21 (all four proposed and OK'd): "when jumping and shooting and moving and shooting u need to get way
more bullet spread"; PvP shooting "sounds like a straight up war"; "lets add a key 5"; the "meds" item confuses
playtesters.
- Spread: moving spread doubled on every gun (Hound hip while moving 1.6 -> 2.3 degrees, aimed while moving 0.8 ->
  1.35); in the air +4 -> +7 degrees. Standing, crouching, prone and the AI's aim are unchanged.
- Far gunfire (`Hearing.shot_heard`): someone else's shots past 150 m aren't heard, at most 4 far shots (past 45 m)
  sound at once and the rest are skipped, and the far boom is 4 dB softer. Shots that come at you, close shots and
  your own gun are unchanged. (PvE too: the same scav and AI shots.)
- Key 5: a second quick slot on the hotbar (1, 2, 3, 4, 5, V), rebindable in OPTIONS, tappable on touch screens.
  Energy drinks go on it by themselves when it's free; anything else binds there with right-click > Bind once key 4
  is taken. Its empty slot shows a faint can. Old saves keep their bindings.
- "Medical Supplies" (short "Meds") is now **Med Parts**, its description says it's a crafting part (same item id,
  same uses and price).
- No more out-of-breath "woosh" at low stamina, on any map (owner, 2026-11-21: "remove the wooshing noise at low
  stamina completely"; it was already off on Riptide). The heartbeat when badly hurt stays.
- Net lock re-recorded (no net version change: the hotbar list grew by one at the end, old games read the first three).

## 0.38.12 (The materials locker)
Owner (2026-11-21): "a place in the hideout where you can store all your craftable items like the nuts and bolts
... so it's not cluttering your main inventory. You can buy it and it's really expensive." Price and size picked by
the owner: $150,000, up to 50 of each.
- **The materials locker** (`scripts/material_locker.gd`, `scripts/locker_screen.gd`): bought once from the
  workbench's new MATERIALS LOCKER button (phones: CRAFT tab, then MATERIALS LOCKER). It holds up to 50 of each
  crafting material as a plain count, no grid: bolts, wires, scrap, duct tape, powder tins, medical supplies, car
  batteries and fuel cans. STORE ALL (or STORE per row) moves them out of the stash; TAKE 1 / TAKE ALL put them
  back. Free-kit stacks never go in; found-in-raid marks stay and come out first, for jobs.
- **The workbench and the truck use it:** recipes, the bench upgrade and truck parts count and take parts from the
  stash first, then the locker (`Crafting.have/craft/_use`, `Expedition.build` take the locker).
- **Saved with the stash** (`"locker"` in the profile), PvE and PvP. Leaving on an expedition starts it over like the
  workbench. The server's PvP hideout check counts what's in it with the stash (so moving things in and out is
  free), charges $150,000 when it appears and refuses it disappearing or being over-filled
  (`MaterialLocker.clean/changes`, `OnlineProfile.entries/audit`). **Net version 19** (the profile's shape).
## 0.38.11 (Characters 2, part 2: AI PMCs are the six characters)
Owner (2026-11-20): "AI pmc will be randomly chosen between those 6 ... with their actual stats"; level 5-15 (owner's
pick, 2026-11-21).
- **Who it is:** `Characters.ai_pick(seed)` picks the character, skin and level (5-15) from the AI's server id, and
  spends its level points (2 at level 10+) on random traits, so every screen agrees without sending anything new.
- **Looks:** a puppet AI PMC wears that character's model in that skin (`PmcAI.dress_as_character`, before it joins
  the tree; never on the server). It no longer shows its real helmet (the skin is the whole outfit).
- **Stats** (`PmcAI.apply_character`): its traits at its level on the AI's nearest numbers: move/sprint speed ->
  move speed, hearing -> hearing, time to aim -> aim time, recoil and spread -> hit chances (by the same share),
  full-auto rate -> time between shots, meds time -> heal time, search time -> container searches, steps -> how far
  its footsteps carry (`footstep_range`, VEGA's Light Feet too). The AI has no stamina and doesn't reload, jump or
  swap guns, so those traits (and the other passives) do nothing on it.
- Tests: all six turn up, levels 5-15, points spent, the same pick on every screen, the stats, a dressed puppet.
## 0.38.10 (No more AI shooting you as you spawn)
Owner, 2026-11-21: "when i spawned in frontlines in a pvp raid ... the sniper scav was shooting at me before i even
could move"; "my friend spawn in and he instantly got killed by an AI before being able to move".
- The cause: online, the server makes a raid's AI before any player is in its copy of the raid, so the spawner's
  "away from and out of sight of every player" rule had nobody to keep away from. Zone scavs could start right next to
  a squad's spawn and snipers could take a perch looking straight down on one.
- Now the server tells the spawner where each real squad will start (`RaidWorld.set_player_starts`, the same spots the
  players' games use) before the AI comes in. For the first 60 s (`EnemySpawner.START_GUARD`) those spots count as
  players: no AI starts within `min_distance_from_player` (18 m, unchanged) of one, spots one can see are only used
  when nothing hidden is left, and snipers prefer perches that don't look down on one. Offline nothing changes (the
  player is already standing there). No gameplay numbers changed.
- Smoke test: the spawner keeps off a start spot, the spots stop counting after the start, and the server's raid tells
  its spawner where its player starts.

## 0.38.9 (Swap backpacks with a body)
Owner (2026-11-21): "you should be able to drag the backpack on the looted body to replace your backpack ... see the
contents of the backpack when looting ... your contents go to the body/bag on the ground and the backpack goes to
you with its contents".
- A body keeps what was in its backpack inside that backpack (before, it all went loose in the body's pockets). The
  loot screen shows it under the body's gear, as its own grid named after the backpack.
- Drag the body's backpack onto yours (or Shift+click it, or right-click > Equip): they swap, each with what's inside.
  Your backpack can also be dragged onto the body's backpack slot. Either side can have no backpack. Things keep
  their spots.
- A body's backpack with things in it can't be pulled away from them any other way ("Drag it onto your backpack to
  swap"); an empty one moves like before.
- AI PMCs: what they picked up from containers is in their backpack too, like a player's.
- Online: the body's backpack grid goes over the network; a dead player's backpack contents are sent apart from the
  rest (`_drop_items` has a third argument), checked against what they carry like before. Net version 18.

## 0.38.8 (A CRAFT button and a sharper Hound stock)
Owner, 2026-11-21: "we need to add a crafting button on the menu to make it more accessible"; the Hound's stock
"more triangly the back looks kinda ugly".
- The menu's top bar has a CRAFT button next to OPTIONS: it opens the workbench from anywhere in the menu, and
  pressing it again goes back to the stash. Phones keep their CRAFT tab.
- The Hound's stock is a wedge now: thin where it meets the gun, deep at the butt (was an even slab sloping down).
  Same length, same in every look; only the model changed (`make_gun.py`, `hound.glb`).

## 0.38.7 (Characters 2, part 1: the six models, and you raid as your character)
Owner (2026-11-20): every PMC is one of the six characters, picked before the raid like an agent, each with skins;
the first pick says clearly it's VEGA or VOSS, and what the others need is shown. This is the first part.
- **Six character models** (`art_source/scripts/make_character.py`: `build_vega` ... `build_korr`, written to
  `assets/models/characters/<id>.glb`), on the PMC's body and joints, so poses and hitboxes are the PMC's (the
  hitbox test now measures the PMC model itself). Each slot's options are the character's skins, so a skin is the
  whole outfit: VEGA nova/dusk/night, VOSS officer/parade/field, SABLE woodland/desert/snow, PATCH field/city/winter,
  NINE subject/escaped/lab, KORR quartermaster/scrounger/frost (`Characters.SKINS`). KORR got his own face after the
  owner's look (ginger braided beard, brass glasses). Pictures: `tools/playable_sheet.gd`.
- **You are your character:** other players see you as your character in your skin (`PlayableModels.replace` swaps
  the remote body's model; the look tag gained a 4th digit, the skin: `Characters.net_tag`/`clean_tag`/
  `character_of_look`), the stash screen and free cam show it, and your first-person sleeves and gloves follow the
  skin (`PlayableModels.hands_look`). **Net version 17** (the tag's format).
- **The wardrobe is the CHARACTERS screen:** the wardrobe station and tab open it (the WARDROBE phone tab is gone);
  it has a 3D preview of the character and its skins (`CharacterScreen.pick_skin`, saved in the characters' state,
  free to change, looks only).
- **Pick before the raid:** an "AS <NAME>" button next to START RAID opens the CHARACTERS screen, and the START
  RAID question says who you go as.
- **First pick:** a banner "CHOOSE YOUR FIRST CHARACTER: VEGA (Nova) or VOSS (Exion)" until you pick.
- **Unlock needs shown:** a locked character lists each need (trader level, money) as DONE or NEEDED, with what you
  have (`Characters.requirements`).
- Not yet: AI PMCs still wear the old PMC outfits (next part: one of the six, with that character's stats), and the
  traits' skill-tree menu.

## 0.38.6 (Riptide: the container yard opens up, a taller lighthouse)
Owner's playtest feedback (2026-11-20: containers "cutting off a whole lane ... place them sideways"; "some have one
side open some have both some have none"; the lighthouse "should for sure be taller ... a really cool sniper spot").
- The container yard's loose containers no longer cross the aisles (owner: "cutting off a whole lane ... place them
  sideways", "make it more natural", "dont be afraid to add cover"): each spot is now a small work area set against
  one row's side, along the aisle: the container being worked (open at one end with crates set out by its doors, open
  both ends, a pair side by side, or shut and two high), a second container end to end with it 1.5 m off, drums in
  the gap, crates and drums along the aisle side. The aisle keeps 3 m to go by (1.4 m past the pair). A few stacks
  have a container open at the end of the run, a nook off the cross gaps. Open containers are drawn inside and out by
  `open_cont` in `make_riptide_plaza.py` (`open_container()` in `tools/gen_riptide.py`); drums are drawn in the plaza
  model now.
- The lighthouse is a real lighthouse (owner: "its toooo square ... a bit taller"): an eight-sided tower in two
  stages (4 m across the flats at the foot, 3.4 m from 14 m up), white with red bands, 28 m to its watch room (was
  14): one long ladder up the inside, the watch room glazed all round with a door onto the gallery round it, the
  lantern on top. One way up, so it can be camped. Its AI perch moved up with it.
- The open containers' doors stand swung open like real ones (solid, a little out past the sides).
- Stairs vs ladders checked: every building's main way up is stairs; ladders are only for water, boats, roof hatches
  and the lighthouse (no change).
- Net version 16 (map geometry).

## 0.38.5 (The truck's model)
Owner (2026-11-20): "make the vehicle look nicer with proper model". The expedition truck was a handful of plain
boxes; now it's a proper model in the game's kit (`art_source/scripts/make_truck.py`, one model per part, ~6k
triangles whole): a boat-shaped hull with a raked bow and six big off-road wheels on axles, an armoured cab with a
sloped windscreen, doors, mirrors and a roof hatch, an engine deck with louvres and an exhaust stack, and two
propeller tunnels at the stern. Armor adds bolted skirts over the wheels, the bow's trim vane and bars over the windows;
the radio adds two whip aerials, the set and a searchlight; supplies fill the bed with jerry cans, crates, rations,
water, a med case and a tarp, plus a spare wheel and a roof rack. The garage still shows only the parts you've built,
and the leaving cutscene uses the whole truck. Looks only, nothing about building or leaving changed.
## 0.38.4 (New guns rare by map)
Owner's numbers (2026-11-20): the Viper, Hornet, Brawler and Talon are better variants, so they're hard to find.
- **Frontlines:** scavs and Raiders never carry them and containers never hold them; about 1 AI PMC in 35 carries a
  Viper, Hornet or Brawler (and drops it, like any PMC gun).
- **Riptide:** about 1 Deckhand in 17 carries a Viper, Hornet or Brawler (they drop their gun 15% of the time), about
  1 Exion Trooper in 9 a Hornet or Brawler (30%). The Ship Armory lockers hold one about 1 raid in 10, and the Lab
  Core is the only place a Talon turns up in a raid (about 1 raid in 20). New AI loadout tables `deckhand` and `trooper`.
- Ming still sells all four as before.
## 0.38.3 (Characters: the first pick, and expedition points per character)
Owner (2026-11-20), two changes to the characters:
- **The first pick:** a new player chooses VEGA (Nova) or VOSS (Exion) for free; the CHARACTERS screen opens for it
  once the hideout walk round is done. The other starter unlocks for $50,000, no trader level
  (`Characters.STARTERS`, `STARTER_PRICE`, `pick_starter`). Saves from before (no `picked`) keep both starters.
  Online, `Characters.changes` lets the first pick through free and charges $50,000 for the other.
- **Expedition points up to 10 per character:** the 10-point cap on expedition points is per character, not for the
  whole account. Each character keeps its own `exp_points` (2 per escape it makes, up to 10); the upgrade pool is still
  shared and spent on any unlocked character. Saves from 0.37.0-0.38.2 give their account-wide expedition points to
  the picked character. The server's check refuses changed expedition points per character.
- The smoke test's prone/door sound check now says which of its three parts failed.

## 0.38.2 (The garage)
Owner picked a new tunnel off the hall for the expedition truck (2026-11-20). Looks and a station only, nothing synced.
- A **garage tunnel** runs north from the hall's north-east side, beside the range: a painted parking bay, a roller
  shutter across the far end (the way out), tyres, a toolbench and crates. The hall's generator moved in there (the
  crew's mechanic still tends it); the quests board moved 2.8 m west so it doesn't hide the garage's mouth, and one pile
  of duffel bags went.
- The **truck** is parked in the bay and shows only the parts you've built (the bare frame at first). USE beside it
  opens THE TRUCK.
## 0.38.1 (Riptide art: the north point, and models matched to their hitboxes)
Owner asked (2026-11-20: "keep going with the art pass"; "check the riptide map ... for any rough spots" and "make sure
all the models match hitboxes"). Shore pass 3a: one new model, `north_point` (origin -110, 0, -145; in `FarView.NO_FAR`),
drawn by `art_source/scripts/make_riptide_north.py` (`python3 art_source/scripts/make_riptide.py north_point`).
- The cannery in corrugated cladding with its canning lines, retorts on saddles, a raised office deck; its ground floor
  gets an east wall with two doors, and the deck two furnished offices (clerks' and manager's) with ceilings. A ladder
  up the west side to the cannery roof. The lighthouse in white with a red band, the fuel depot's three round tanks
  (rail round the top, a ladder cage over head height), the bund wall, the north street's three sheds in grey block,
  rocks on the point. Furniture and stock in every room.
- The fuel tanks' collision is now an octagon (four crossed boxes) that fits the round tank; it was one square turned
  45 degrees, with solid corners poking out of the drawn tank.
- The offices' loot crate moved into the clerks' office (it was on the open deck with no way to it).
- New `tools/riptide_model_audit.py`: checks every Riptide model against its collision both ways (drawn but not solid,
  solid but not drawn). Fixed from it: the ship's pipe racks (pipes spread over their whole rack), the deck cranes'
  posts (a chamfered square post filling its box, was a round one), the drill pipe (as wide as its box), the
  drawworks (guards down its sides), the derrick's crown (a box for the sheaves), the quay cranes (their side and top
  beams and machinery house are now solid), crates (every stack as tall as its box) and drums (a grid filling the box).
  Left as they are: thin steelwork out of reach (derrick lattice, crane booms, masts, rails on tank tops) and a few cm
  of slack on sofas and chairs.
- Rough-spot sweep: stuck-spot walk, see-through probe, ladder audit and map audit all clean.
- Net version 15 (map geometry).

## 0.38.0 (Expeditions: the way out)
Owner's design and numbers (2026-11-20). Earned money and loot only: gems never buy a part, the entry or a skip
(`docs/STORE_RULES.md` section 5).
- **The truck:** an amphibious armoured truck built from five parts at the workbench (THE TRUCK): Frame (20 scrap,
  25 bolts, 15 duct tape, $60k), Engine (4 car batteries, 20 wires, 10 bolts, 2 processors, $90k), Armor plates (1 heavy
  armor, 10 scrap, 5 duct tape, $60k), Radio and route (4 old phones, 2 laptops, 3 hard drives, 3 field reports,
  1 Exion orders, $40k), Fuel and supplies (10 fuel cans, 8 rations, 12 water, 4 medkits, $30k). Parts go on the
  truck, so they can't be sold, dropped or lost. About 35-40 raids all in (`economy_sim` material counts).
- **Leaving:** with all five parts and the safe haven's $500,000, LEAVE ON EXPEDITION (type LEAVE to confirm) starts
  that stash over: stash, money, loadouts, traders, jobs and the workbench, and the character who went goes back to
  level 1. The account's shared pool earns 2 upgrade points (up to 10 from expeditions, `Characters`). Settings,
  looks, unlocked characters, upgrade points, the hideout's decor and your record stay. Repeatable; PvE and PvP each have their own truck and only wipe themselves.
- **PvP:** the server checks each part build against the stash and money, and does the wipe itself. Net version 14.
- A short cutscene: the truck rolls down to the shore, into the water and off to the haven.

## 0.37.0 (Characters)
Owner designed them with Claude (2026-11-20, "start this and merge"): six playable REVENANT contractors. Numbers are a
start; the owner tunes them after playing. Design page: project file `characters/roster-proposal-2026-11-20.html`.
- **VEGA** (Nova, free): faster walk/crouch/sprint and reloads; more stamina used sprinting, more recoil. Passive
  *Light Feet* (footsteps carry less far). **VOSS** (Exion, free): more stamina, less recoil; slower sprint and aim.
  Passive *Hold Steady* (aimed and still: less recoil and spread; rank 1 standing, 2 also lying down, 3 also crouched).
- **SABLE** ($400,000 + Ponta level 3): faster aim, hears footsteps further; slower full-auto, slower moving while
  aiming. Passive *Bounty* (every kill pays when you extract: Scav $1k, Raider $2.5k, PMC $5k (players and AI PMCs
  alike), Boss $10k; x1.5 and x2 at ranks 2 and 3). **PATCH** ($250,000 + Medic level 2): faster meds and gun swaps;
  less stamina, slower reloads. Passive *Steady Hands* (walk at full speed while using meds; rank 2 sprint; rank 3
  meds 10% faster). **KORR** ($500,000 + Big Don level 2): searches faster, less hip-fire spread; more aimed spread,
  less stamina. Passive *Pack Rat* (+1/+2/+3 pocket slots). **NINE**: stamina comes back faster, jumps higher;
  louder footsteps, slower meds. Passive *Overdrive* (once per raid, below 30% health: a sprint that uses no stamina).
  NINE unlocks with the Subject 09 files from Site Zero, which come in the next update (locked until then).
- Traits grow with the character's level (1-20, by playing raids as them; +100 XP for an extract, +30 otherwise, kills
  you get out with +10 scav, +25 Raider, +50 PMC, +100 boss): a quarter of full size at level 1, full at 20, the good
  and the bad together.
- Upgrade points, spent by the player, in one pool for the whole account (owner): any character earns them (2 at
  level 10 and 3 at level 20, the first time only; 2 per expedition escape up to 10, through
  `Characters.add_expedition_points`) and they can be spent on any unlocked character. A point adds 2% to an upside (5 at most),
  takes a quarter off a downside (2 at most: halved, never removed) or buys a passive rank (2 points). Moving them
  around costs $25,000.
- The hideout's **CHARACTERS** screen (the CHARS tab on phones, a button in the wardrobe): pick, unlock, spend points.
  The end screen shows the XP and any Bounty. Health and damage are the same for everyone. Characters are never sold
  for real money (`docs/STORE_RULES.md`). Their own models come in a later update (everyone still wears the wardrobe look).
- Online: the server checks unlocks and points (`Characters.changes`) and adds the XP and Bounty itself; others hear
  your footsteps as your character's. **Net version 13.**

## 0.36.42 (Four new guns: Viper, Hornet, Brawler, Talon)
Owner asked (2026-11-20: "2 of each weapon type at least"; names OK'd, no Mk II versions, the Jackal left for now).
Numbers are a start, to tune after playing. Made-up names, no real gun brands (`docs/STORE_RULES.md`).
- **Viper** (pistol, secondary): 30 damage, 7 rounds, slower and kicks more than the Stinger. Stinger rounds. Ponta L2, $6,500.
- **Hornet** (SMG): 24 damage at 700 rpm, 30 rounds (40 with the extended mag), less falloff than the Wasp. Wasp
  rounds. Ponta L2, $14,000.
- **Brawler** (semi-auto shotgun): no pump, 8 shells, pellets 12 each with a wider spread. Mauler shells. Ponta L2, $15,000.
- **Talon** (semi-auto marksman rifle): 55 damage, 10 rounds, 4x scope at most. Lancer rounds. Ponta L3, $26,000.
- Each has its own model (`make_gun.py`), first-person hands (`make_hands.py`) and icon; it uses its type's shot and
  reload sounds at its own pitch (`GunSounds.SOUND_OF`).
- The AI sometimes carries a Hornet, Brawler or Viper (5 each on top of the old odds; Raiders Hornet 8, Brawler 5).
  They fight like the gun of their type (`AILoadouts.STYLE_OF`), so the AI's fighting is unchanged.
- Net version 12 (new item ids, trader stock and AI guns).

## 0.36.41 (Riptide art: Harbor Tower and the plaza)
Owner asked (2026-11-19, shore pass 2: "yes"; on the pictures, 2026-11-20: "looks good", the tower's rooms "all have to
be built up", and "roof access ... on buildings where it makes sense"). One new model, `harbor_plaza` (origin -100, 0,
-40; in `FarView.NO_FAR`), drawn by `art_source/scripts/make_riptide_plaza.py` (`python3 art_source/scripts/make_riptide.py harbor_plaza`).
- Harbor Tower in pale grey block with a concrete band at every floor and HARBOR TOWER on top; the customs hall in
  sandstone block, the canteen in buff brick, the garage, gatehouse and the road's kiosks in corrugated sheeting; real
  asphalt on the road; the lorries' cabs white with dark windows; the terminal's gantry crane in the quay cranes' blue.
  Window and door frames, sills, a dark plinth, signs (CUSTOMS, CANTEEN, GARAGE, GATE 1, PORT AUTHORITY).
- Inside: panel walls, lino and tile floors, ceiling tiles and lamps (tower, customs, canteen, gatehouse); the garage in
  bare concrete.
- The tower's 24 rooms are furnished, floor by floor (`PLAZA_PROPS`/`PLAZA_CHAIRS` in `tools/gen_riptide.py`, drawn by
  the ship tower's furniture code): post room, goods in, reception, security; the open office, harbor master, break
  room, washroom; archive, records, print room, washroom; meeting room, offices, kitchen, radio room; the director,
  boardroom, secretary, washroom; harbor and traffic control (consoles under the quay-side windows, the chart table,
  radar), radio room, stores. A sign over every room's door, the floor's name by the stairs, a clock in each corridor.
  The furniture is solid (cover, like the ship tower's). The ground floor's loot crate moved to the post room's north
  wall (the stairs now open where it stood).
- Roof access: stairwell A goes on up to a stair hut and a door onto the tower roof (inside its parapet); a ladder up
  the customs hall's south wall to its roof. Navigation re-baked. **Net version 11** (map geometry).
## 0.36.40 (Trader idles)
Owner asked (2026-11-20): the traders behind their counters were "dilly dallying around doing some weird stuff with
their arms". Their arms were swung by fixed angles, so hands waved about in mid-air. Now each hand is put somewhere
real and the arm bends to reach it (`scripts/trader_idle.gd`, `TraderIdle`, using `BodyPose._reach`):
- Each trader goes from one thing to the next every few seconds, easing between them: mostly their own job, between
  it leaning on the counter, drumming their fingers, arms folded, chin in a hand, a look back at the shelves.
- Their jobs: Ponta wipes down a rifle lying on the counter, Big Don counts a wad of cash, Supreme looks a gold watch
  over by his eyeglass, Ming shuffles a deck over the counter, the Medic writes on a clipboard on the counter.
- Walk up to the counter and they stop, lean on it and look at you (the nod is kept).
- Looks only, nothing saved or sent online. `tools/trader_idle_view.gd` renders them (stills, each thing, clips).

## 0.36.39 (The gym)
Owner picked it from the hideout ideas (2026-11-19: "3 i like"): the trader market's empty far end is a gym now.
- A rubber floor, a steel beam across the tunnel with a punching bag on a chain, a pull-up bar on the end wall with a
  chalk tin, a bench under a loaded bar on its rack, a dumbbell rack, plates against the wall, kettlebells, a water drum
  with a towel, two lamps and a GYM sign. Nothing wooden. (`gym()` in `make_hideout.py`; the old crates and duffels
  there are gone, the work lamp moved to the corner.)
- The bag swings when it's hit: look at it and USE ("Hit the bag"), and shots and blasts knock it too
  (`scripts/punching_bag.gd`, a thump from `make_sounds.py` `bag_hit`). Looks only, nothing saved or sent online.
- A new crew member, the boxer, works the bag in bursts of jabs and goes off to do other things like the rest
  (`HideoutCrew` "gym"/"punch", `TraderLooks.CREW` "boxer"). Crew walk mesh and roof grit re-baked.

## 0.36.38 (Riptide art: the quay front)
Owner asked (2026-11-19, "keep going with riptide art"; OK'd the pictures: "looks fire"). Shore art pass 1: what the
ship looks at across the water. One new model, `quay_front` (origin -30, 0, 0; in `FarView.NO_FAR`), drawn by
`art_source/scripts/make_riptide_quay.py` (`python3 art_source/scripts/make_riptide.py quay_front`).
- The quay wall: cast concrete blocks over a dark, weedy tide band, black rubber fender pads, a concrete cap; the
  parapet with hazard paint at every gap.
- The cover along the quay edge: real containers, concrete blast walls and broken slabs, crates, corrugated watchmen's
  huts, pipe stacks, the wrecked lorry, cable drums.
- The five quay cranes in faded blue (the ship's own are yellow): hazard-painted feet, portal beams and X braces, a
  machinery house, the operator's cab, a lattice boom over the water with its trolley and spreader (all out of reach).
- The pier (plank deck on steel piles, the corrugated pipe gallery, the white pier shed), the grain gallery and its
  trestles, the pontoon, and the barge line (dark steel hulls, red below the waterline, grey decks, white cabins).
- Nothing that collides changed (same gray boxes; `riptide_audit` OK, walk-through audit 0). Riptide's busiest web view
  stays about the same in draw calls (1,113 vs 1,199 before, measurement noise), +23k triangles.
- `tools/gen_riptide.py`: a `kinded(kind)` context tags boxes for the art script. `tools/riptide_view.gd` has quay views.

## 0.36.37 (Room at the mess tables)
Owner (2026-11-19): the hideout mess's tables were too close together, so the crew sat back to back.
- The three mess tables are 3 m apart instead of 2.2 m, so there's a walkable gap (about 1.3 m) between one table's
  bench and the next instead of 0.3 m. Centred 0.3 m further north so the south bench still clears the couch.
  (`MESS_GAP` and `mess_tables()` in `make_hideout.py`; the seats, lamps and dinner follow; crew walk mesh re-baked.)
- New `tools/hideout_mess_view.gd`: pictures of the mess with the crew sat down.

## 0.36.36 (AI PMC bots on for Riptide)
Owner asked (2026-11-19): after a check of Riptide, turn the AI PMC bots on there too.
- `Matchmaker.bot_maps` is now Frontlines and Riptide: a lone Riptide player gets bots after the same 90 s wait, and
  raids that aren't full get topped up the same way as on Frontlines. Riptide keeps the bots' standard tuning (no
  Frontlines handicap). Smoke test: both maps get bots, a map left out of `bot_maps` still keeps a lone player waiting.
- The check before it (no gameplay change): the map audit (every container, extract, switch and spawn reachable, every
  ladder climbable), the walk-through-props audit and a see-through scan from 1,229 spots below deck found nothing a
  player can reach; 10 full bot raids on the finished art: 27 of 30 bots alive at 5:00, 24 extracted, 5.8 containers each
  (`/mnt/project-files/ai-pmcs/raid-report-0.36.34-riptide.txt`).

## 0.36.35 (START RAID without the frozen picture)
Owner said yes (2026-11-19): pressing START RAID on Frontlines sat on a still picture for a few seconds in the browser.
- Measured: loading the map and raid scenes (~1 s in a browser), building the map's collision (the physics engine's
  side, ~0.4 s on a fast PC, plus ~0.3 s more the first time it's put on a collider), then setting the raid up.
- The web build now does the big pieces a step at a time (`scripts/raid_prep.gd`), so the loading screen counts up
  (LOADING THE RAID... 40%) instead of sitting still, and only then makes the raid. Making the raid itself went from
  ~2.1 s to ~0.3 s on a fast PC.
- When a raid ends, what it loaded is kept for the next raid on the same map, so a second raid in a row skips the
  loading: on a test export, getting into the second raid took a third of the time of the first.
- `BoxMap` builds its collision triangles in one place (`_solid_faces`, same triangles in the same order, checked)
  and can build its shape ahead (`prebuild`). Desktops, the server and how the game plays are unchanged.
- New smoke test section `raid_prep`.

## 0.36.34 (Slimmer web engine)
Owner asked (2026-11-19, the second half of "load as fast as Krunker"): the browser's engine download is now 30% smaller.
- The web build uses Godot's web engine rebuilt without the parts Bloxov never uses while playing (VR, video, 2D
  physics and 2D nodes, the right-to-left text engine, editor-style controls, GI and other unused 3D features):
  39.5 MB -> 28.3 MB, the download 10.1 -> 7.1 MB, and less for the browser to compile at start. Settings in
  `tools/web_engine/` (custom.py: modules, bloxov.gdbuild: classes). Same Godot version, nothing about how it plays.
- CI builds it once per Godot version and change to those files, then keeps it in the Actions cache (free). If that
  build ever fails, the deploy goes ahead with Godot's normal engine and a warning.
- New smoke test section `web_engine`: fails if a scene, resource or script uses something the slim engine leaves
  out. Desktop, phones and the server are unchanged.
- Tested on a local export at 25 Mbps: the game starts after 10.7 s (21.5 MB) instead of 12.6 s (24.5 MB); title,
  hideout, menus and a Frontlines raid all load with no errors.

## 0.36.33 (Menus fit any window)
Owner: in browser fullscreen (F11) the trader / job column on the right of the stash screen ran off the edge.
- The stash screen's columns have a smallest width they can't squeeze below (a Raid Pack is 7 cells wide, the trader
  column is as wide as its widest trader), and that could be more than a 16:9 window has room for, so the right-hand
  column was cut off. Now, while the inventory/stash screen is open, the whole window's UI is drawn just small enough
  for it to fit (never under half size), and back to normal when it closes. Clicks, drags and drops stay lined up.
  The same goes for the in-raid inventory. Checked at 1920x1080, 1366x768, 2560x1440, ultrawide 3440x1440 and phone
  landscape 2400x1080 (`tools/ui_fit_view.gd` takes the screenshots).

## 0.36.32 (Repairs show right away)
Owner: "when you repair something u have to pick it up and put it back for the durability to update."
- After a repair (right-click "Repair for $X", or the trader's repair list), the item's details now show its new
  condition straight away, and a worn armor or helmet you're wearing updates its "40/60" on the slot at once.
- The same slot also updates the moment a hit wears your armor down, if the inventory is open.
- No gameplay change; client-only, so no server restart.

## 0.36.31 (Riptide art: Site Zero)
Art step 4 of the Riptide pass: the lab under the Leviathan gets its real look, on the 0.35.33 layout (unchanged).
- A clean corporate lab built into a ship: white wall panels with a teal stripe and a dark skirting, pale vinyl floors,
  tiled ceilings with lamp panels; tiled washrooms and locker room; the ship's steel in the air plant, the dock, the sub
  bay and the moon pool's trunk; a raised floor in the server room. Panels line the hull's plate inside the lab.
- The incubation hall: dark slate walls, glow strips, four growth tanks of glowing green fluid (empty: store rules), the
  smashed tank in the middle with its fluid spilt and its lid hanging from the ceiling, BIOHAZARD signs at its doors.
- A teal sign over every doorway naming the room it leads into (sized to its words), frames round every door (hazard
  stripes at the airlocks and the hall), sills; big names on the walls (SITE ZERO at intake, MAIN LAB, HOLDING,
  INCUBATION, CONTROL, DOCK, SUB BAY, OBSERVATION); teal guide lines down the corridors.
- Furniture drawn as the real thing: lab benches with microscopes and glassware, freezers, sequencers, shelving, the
  security counter and weapons cage, lockers, showers, the sample lift, notice boards with the lab's plan, planters,
  washroom stalls and basins, the break room's kitchenette and vending machine, cell bunks, med bay beds, bunks,
  control room consoles and its wall of screens, server racks, battery cabinets, the mini sub on its cradle.
- New furniture (solid, along the walls, clear of doors, loot, the AI's spots and the ways through): a filing cabinet
  and desk in security, basins and stalls in the washrooms, the kitchenette, crates in receiving, a medicine cabinet,
  gas bottle racks in the ring, a desk and lockers in quarters, a planter in the lobby, crates and shelving on the dock,
  chairs at the observation consoles, a bookcase in the director's office, a filing cabinet in the offices.
- Breakable glass (as the tower's windows and Frontlines'): the cleanroom's walls above waist height, the cell fronts,
  the director's office windows, the security window, the hall's side windows and the observation windows (29 panes).
  These openings were open before: you now break the glass (shoot, push or vault through) to shoot or climb across.
- Model `site_zero` (`art_source/scripts/make_riptide_lab.py`), 47k triangles; it also draws the keel plate and the
  moon pool's trunk below the engine room deck.
Net version 10 (the lab's geometry changed: new furniture, glass); navigation re-baked.
## 0.36.30 (Faster first load)
Owner asked (2026-11-19): load as fast as Krunker. A first visit downloaded 77 MB before the game could start (about
30 s on a 25 Mbps connection); the map models were 53 MB of that, and the title and hideout never use them.
- The web build now starts with just the engine, the game and the hideout's art (about 24 MB) and downloads the map
  models in the background while you're on the title and in the hideout (`tools/split_pck.py` LATE,
  `tools/cache_bust.py`, `scripts/web_packs.gd` mounts each as it arrives). Measured at 25 Mbps on a test export: the
  game starts after 12.6 s instead of 30 s.
- START RAID before they're all in: the loading screen shows DOWNLOADING THE MAP... with a percentage (or CONNECTION
  LOST, TRYING AGAIN... while it retries), then goes in as usual.
- Repeat visits are as before (about 3.5 s, nothing downloaded): map packs already kept in the browser load with the
  rest. The background downloads are kept in the browser by hand, since the usual way stalled while the game was busy.
- The hideout's model has its own pack. A new smoke test section (`web_packs`) fails if the title or hideout starts
  using a map model. Desktop, phones and the server are unchanged.
## 0.36.29 (Riptide: no more see-through door frame; the companionway rail follows the ramp)
- (Owner: you could see through a door frame in the hold by the riser pipes) The bow stairwell's door on the hold deck
  had no sides: the Riptide model maker left out any face whose middle and four corners were all inside other boxes,
  and that wall end ran past two doors one above the other, so its bottom, middle and top were covered while the
  doorways between weren't. `Model.hidden()` in `make_riptide.py` now also checks a grid every 0.4 m across the face
  before leaving it out. All three Riptide models were rebuilt with it (it also put back two slab edges by the tower
  stairs on the hold and engine room decks).
- (Owner: the yellow railing beside the below-deck ramp "runs flat instead of following the slope"; owner picked a
  solid rail, 2026-11-19) Each companionway ramp from the main deck down to the hold has a solid yellow rail down its
  open side now, 1 m over the ramp all the way down, with a handrail along its top. The guard round the hole on the
  main deck stays. You can't hop off the ramp's side into the passage any more. Navigation re-baked; net version 9
  (the map's collision changed, so client and server must match).

## 0.36.28 (Drag items out to drop them, everywhere beside the panels)
Owner: "You should be able to drag and drop items out of your inventory like drop it in empty space."
- Dragging one of your items (or something you're wearing) out of the inventory and letting go on empty space drops it
  on the ground, as since 0.16.10, but it only worked left of the panels and above or below them: the row the panels
  sit in stretches to the footer's width, so the empty space to the right of them (all of the right side when only
  your own inventory is open) did nothing. Now only the panels themselves and the footer's buttons swallow the drop.
  Online it's the same server-checked drop as right-click > Drop. In the hideout the item still just goes back.

## 0.36.27 (Change your PvP username)
Owner asked (2026-11-19): players can change the username they sign in to PvP with.
- The PvP ACCOUNT page has CHANGE USERNAME: a new username and your password. Same rules as making an account
  (3-20 letters, numbers, `_ . -`, the name filter, no AI player names), not taken by anyone (any case), not during a
  raid, and once every 30 days (owner's pick). The stash, remember-me and the recovery code carry on; the old name is
  free for others at once. Nobody else sees usernames (they see the ONLINE panel name).
- Stash API: `/v1/rename` and migration `0002` (one column, `username_changed_at`, also in DOWNLOAD MY PvP DATA). No
  new hosting or cost. The net version stays: old games never send it.

## 0.36.26 (AI PMC bots on for Frontlines)
- (Owner: "Turn it on for frontlines please") AI PMC bots now fill Frontlines PvP raids on the server: a lone player
  waits 90 s and then gets a raid with 2 bots (3 in about 1 raid in 4); 2 real players get 1 (or 2). Riptide stays off.
- The switch is per map now: `Matchmaker.bot_maps` (map numbers, `[0]` = Frontlines). The server's `--bots` still turns
  them on for every map (testing). Server-only, so no net version change.
- Also removed leftover merge-conflict marks at the top of this changelog (0.36.24/0.36.25 entries kept).

## 0.36.25 (Riptide: the boathouse floor stops flickering)
- (Owner: the extract's floor was "super glitchy with textures") The Boathouse extract's wood floor sat exactly level
  with the sand under it, so the two fought over every pixel and drew as flickering stripes (worst on the web). The
  same was true of the gatehouse plaza and the bottom landings of the three stairwells. `lift_ground_floors()` in
  `gen_riptide.py` now keeps each of these floors' collision where it was (solid, not drawn) and draws a looks-only
  copy 2 cm higher. Walking, shooting and navigation don't change (same collision), so no net version change.
  The other five extracts were checked and had no such floor.

## 0.36.24 (Footsteps muffled behind walls)
Owner: "Footstep audio needs to be more muffled when enemies are behind walls, but still hearable."
- Behind a wall, a shut door or a whole pane, someone else's footsteps (players, scavs, bots) now play a muffled copy
  of the step: the click and scuff gone, the thump kept, a short smear. Through a floor or ceiling they are darker still.
  Before this the muffle was a runtime low-pass that the web build skips (it plays sounds as samples), so on the web a
  step behind a wall was only 5 dB quieter, and the 900 Hz cutoff barely touched the steps anyway (most of a step's
  sound is 100-400 Hz). The muffled files are baked by `tools/make_step_variants.py` into `audio/steps/muffled/`
  (34 new files, nothing replaced) and kept above 100 Hz so phone and laptop speakers still carry them.
- Loudness: the same -5 dB as before on top; the muffled sound itself is about 0-6 dB quieter to the ear (wall) and
  2-7 dB (floor), depending on the surface (all in: 5-11 dB quieter through a wall, 7-12 through a floor). Range, doorways (sound comes round an opening, not muffled) and your own
  steps are unchanged. Bush rustles behind a wall are dulled too.

## 0.36.23 (Riptide: bridge tower fixes, round 2; glass in the windows)
Owner's notes on the tower after 0.36.19/0.36.20:
- The dark strip by the stairs at the corridor's east end (and green sick-bay paint leaking into the corridor and the
  office): an outside wall stretch running past a corner took the paint of the room it mostly faced. The generator now
  cuts each outside wall where an inside wall meets it (`split()` in `gen_riptide.py`), so every room paints its own.
- Room signs are bigger, sized to their words (`sign_w`); the cut-off text was the stale sign picture fixed in 0.36.21.
- The bridge's terminals look like terminals: grey cabinets, lit screen panels, a keyboard lip; the ones out in the
  room carry monitors on stands. The radio room's console against the wall is a radio desk now (it faced the wall).
- The meeting room: seven chairs round the table, a screen at the far end, a bookcase and a filing cabinet by the door.
- A steel sill across each outside doorway on the main deck.
- (Owner: "i want glass, breakable, like stops u and breaks if u shoot or vault through it") every outside window of
  the tower is glazed with Frontlines' breakable panes (BoxMap `window_panes`, 50 panes): they stop people, and break
  when shot, pushed into or vaulted through; online the break goes to everyone.
Net version 8 (the map's geometry changed: chairs, the screen); navigation re-baked; map audit OK.
## 0.36.22 (Fix: beams sticking out of the Leviathan)
A row of long grey beams stuck out of the ship's east side over the sea (Riptide). They were the hold's ceiling beams
from 0.36.20: a beam that reached the hold's east wall ran on to the end marker of the loop that laid it out (85 m
past the hull). `hold_beams()` now ends each beam at the last spot with deck over it; rebuilt `below_decks`. Looks
only: nothing collides with the beams, no gameplay change. (The flat brown raft on that side is the moored launch,
a player spawn with a ladder up, still in its grey-box look.)

## 0.36.21 (Fix: the bridge tower's signs)
The tower's door signs showed blank or the wrong piece of the sign sheet after 0.36.19: the model kept the old saved
sign picture (`art_source/textures/bridge_tower_decals.png`) while the room names changed. Repainted it and rebuilt
the model. Note for later: delete that picture whenever `ROOM_NAMES` or the tower's signs change.

## 0.36.20 (Riptide art: below decks)
Riptide art step 3 (plan: the "Riptide art plan" doc; clean pass first). The Leviathan's two decks under the main deck
get their model (`below_decks`, 55k triangles), drawn by `art_source/scripts/make_riptide_below.py`.
- The hold deck: painted steel bulkheads with stiffeners and a hazard band along their foot, grey deck plate, deep
  beams and caged lamps under the main deck, pipe runs along the hull up out of reach, HOLD 1 / HOLD 2 stencils and
  MAX STACK 2 HIGH signs, the containers drawn as on the deck, dark frames round every door and a sign over each one
  naming where it goes (CARGO HOLD, PORT / STBD PASSAGE, FORE PEAK, MACHINE SHOP, WORKSHOP, STAIRS).
- The engine room deck: green engine-room floor paint, pipe runs under the ceiling, the six main engines (crankcase,
  cylinder heads with red rocker covers, exhaust manifold, flywheel, turbo), the ballast tanks (FO / FW / BW
  stencils), the sub bay's power cabinet with its sign, yellow keep-clear lines round the machinery, PUMP ROOM /
  TANK DECK / ENGINE ROOM stencils, WEAR EAR DEFENDERS, HIGH VOLTAGE and NO SMOKING signs, extinguishers by the
  doors. The bow stairwell gets the same look as the tower's, with the deck's name inside each door.
- Furniture (`BELOW_PROPS` in the generator), each piece in its own solid box: shelving, drums, crates, tool chests
  and benches along the hull in the side passages, and (owner: "dont be afraid") pieces out in the middle of the
  rooms with 2 m round them: pallets, drums, a cable reel and a forklift in the hold, a lathe, a press, a work table
  and a compressor in the workshops, rows of pumps, pipe manifolds and switchboards in the pump room, a generator,
  pumps, crates and a cable reel on the tank deck, a control desk, switchboards, a manifold and a generator in the
  engine room. None stands on a loot spot, a ladder, an AI spot or a doorway; the rooms, doors, ladders, loot and
  routes are where they were. The AI's navigation is re-baked round every piece; every loot spot is still reachable
  (riptide_audit OK).
- The hold's cargo (owner, on the pictures: containers in a drillship's hold "doesnt make sense"): the same stacks,
  same sizes and places, are now the ship's own cargo: yellow riser pipe on steel frames, pallets of drilling mud
  sacks, and Exion's big equipment crates. The forward stack is 60 cm shorter and 30 cm further west (it stuck 15 cm
  into the bow stairwell's wall).
- Net version 7 (the furniture is new map geometry: client and server must match). Navigation re-baked.

## 0.36.19 (Riptide: the bridge tower's rooms laid out properly)
Owner: the tower's rooms "just dont make sense" (a gap between the stairs and the rooms, a window and the aft door
with an inside wall running through them, near-empty rooms, the upper floors the weakest). Every floor now has the
same bones, like a real deckhouse: the stair core in the north-east corner, one corridor right across the back, rooms
both sides with their doors facing each other, windows lined up floor to floor and centred on their rooms.
- Main deck: the stores (centre shelving kept), the armory, the workshop, the bosun's store; a hall from the north
  door to the stairs (that door moves 2.5 m east to line up with it).
- A deck: the mess and the galley (a serving hatch between), the bunk room, the crew lounge, a washroom.
- B deck: the sick bay, the ship's office, the chief's cabin, the captain's cabin, the meeting room.
- Bridge: one open wheelhouse across the front; the chart room, the radio room, the switchboard room behind.
- New furniture kinds (sofa, TV, toilet cubicles). Loot counts per place unchanged; tower AI spots moved into the
  new rooms; navigation re-baked; map audit OK. Net version 6 (the map's geometry changed).

## 0.36.18 (Riptide art: the bridge tower)
Riptide art step 2 (plan: the "Riptide art plan" doc; clean pass first). The bridge tower gets its model
(`bridge_tower`, 38k triangles), outside and in.
- Outside: white deckhouse plate like the drill shack, a dark band round the bridge's windows, dark steel frames and
  sills on every window and door, LEVIATHAN across the bridge front, room signs over the main deck's doors, NO
  SMOKING, MUSTER STATION and LIFEJACKETS signs, lifebuoys, a radar mast on the stairs' head house (out of reach), and
  the helideck painted dark green with a yellow touchdown ring and a white H.
- Inside, deck by deck: steel on the main deck (armory, stores, workshop), panelled walls with a dark skirting board,
  lino, ceiling tiles and lamps above it (red tiles in the mess and galley, pale green in the sick bay). Signs over
  every corridor door (ARMORY, STORES, WORKSHOP, MESS, GALLEY, CABINS, SICK BAY, CAPTAIN, OFFICERS, BRIDGE, CHART
  ROOM, RADIO ROOM), STAIRS on the stairwell doors and the deck's name inside (MAIN DECK, A DECK, B DECK, BRIDGE,
  HELIDECK).
- Furniture, each piece in its own solid box against a wall, clear of the doors, windows and loot: a gun rack and
  ammo crates in the armory, shelving and drums in the stores, benches, a tool chest and a pump in the workshop, mess
  tables, a galley (counter, sink, stove, fridge), bunks, sick-bay beds and a medicine cabinet, desks and filing
  cabinets, the bridge's consoles and helm, a chart table, a radio desk. The rooms, doors, ladders, loot and AI
  routes are where they were. Owner, after the first pictures: "add more furniture to middle... dont be afraid", so
  rooms also get pieces out in the middle (a work table in the armory, a shelving row in the stores, a pump and drums
  in the workshop, a galley island, lounge tables in the cabins, a treatment bed in the sick bay, a meeting table in
  the captain's office, desks, and a second row of consoles on the bridge), each with 2 m round it. The AI's
  navigation is re-baked round every piece; every loot spot is still reachable (riptide_audit OK).
- Net version 5 (the furniture is new map geometry: client and server must match). Navigation re-baked.

## 0.36.17 (Riptide: the Leviathan gets a ship's shape)
Owner: "the boat shape is like too square". Riptide art, the Leviathan's outside.
- The bow narrows over its last 10.5 m to a 2.8 m stem (the bow ladder still climbs it from the breakwater's pad), and
  the stern's corners are rounded (5 m). Inside and out it is the same ship: the sides, decks, rails, hold, pump room
  and lab are where they were; only the empty corners at the very bow and stern went (the bow store's two crates moved
  in 3 m, the forecastle's windlasses 2 m). Water, swimming and the map screen follow the new outline.
- The plate is drawn round the curve in the hull's colours (red outside, the black waterline band, white inside the
  rail, a yellow cap); the anchors, draft marks and rubbing strake follow it.
- Net version 4 (the map's shape changed: client and server must match).

## 0.36.16 (AI PMCs join main)
The AI PMC phase (0.36.0-0.36.15) is merged into main with Riptide's 0.35.32-0.35.34 (owner, 2026-11-17: "push this to
main"; he picked "Frontlines fix, Riptide as is"). The bot switch (`Matchmaker.bots_on`, server `--bots`) stays OFF, so
players see no bots yet.
- AI PMCs are now net kind 6 (Riptide's Deckhand and Exion Trooper took 4 and 5 on main); `NetRaid.ENEMY_SCENES[6]`.
- Net version 2 -> 3 (item, account and matchmaking rules changed on the branch): old games are asked to update.

## 0.36.15 (AI PMCs: Frontlines tuning for extracting)
Built on the AI PMC branch (switch still off). Owner's target (2026-11-17): about 1/3 to 1/2 of AI PMCs extract.
Numbers pending the owner's OK; only `scripts/pmc_ai.gd` and the tests changed.
- **Per-map tuning** (`PmcAI.MAP_TUNING`, by the map's `map_name`): on Frontlines (36 AI) a bot heads for an extract
  after it has broken off 2 fights with AI ("this raid is too hot"), and AI hits do 0.6 of their damage to it (hidden
  handicap, players' and other bots' hits untouched). Riptide and other maps are unchanged.
- Frontlines extracted: 0.36.14 2 of 30 (7%); now 34 of 90 over three 10-raid runs (38%). Riptide stays at 24 of 30
  with no players in the test (keep-apart steering off there gave 6 of 30 and little loot). Reports:
  `/mnt/project-files/ai-pmcs/raid-report-0.36.15-*`.
- Report tool: `BOT_DMG`, `BOT_BREAKS`, `BOT_LEAVE=min,max` and `BOT_APART=0` override every map for trials.
- Smoke test `pmc_fights_ai`: Frontlines bots get their own tuning, Riptide's are untouched.

## 0.36.14 (AI PMCs: steer around AI, fight if they meet)
Built on the AI PMC branch (switch still off). The owner's pick after 0.36.13 (2026-11-17). Only `scripts/pmc_ai.gd`
changed: scavs, Raiders, snipers and Bon are untouched.
- **Keep-apart steering is back** (the 0.36.9 rule, git 9bfa8e1): unaware, a bot picks places with no non-bot AI within
  40 m (other bots 60 m), takes ways that stay 30 m off them, turns away and runs when one comes within 30 m, doesn't
  walk over to a noise with AI near it, moves off after a fight, and won't stand in a busy extract.
- **Fighting stays**: when AI do meet it, the 0.36.10-13 fight rules apply (break off when outnumbered or hurt, heal,
  no fight started with a group or a far scav). The 0.36.12 "drop the place for a group ahead" look is gone (the
  steering does that job); its threat weights still count enemies in a fight.
- 20 raid report (10 per map, 3 bots each, `/mnt/project-files/ai-pmcs/raid-report-0.36.14-wip.txt`): Riptide 26 of
  30 bots alive at 5:00, 24 extracted, 4.7 containers each (0.36.13: 8 of 15, 5). Frontlines 17 of 30 alive at 5:00
  (0.36.13: 2 of 15) but only 2 extracted and 1.4 containers each: on the busy map bots still die before their leave time.
- Smoke test: the bot sections cover the steering again.

## 0.36.13 (AI PMCs: scavs hunt bots less, bots sneak)
Built on the AI PMC branch (switch still off). The owner's pick after 0.36.12 (2026-11-17). Scavs, Raiders, snipers
and Bon are unchanged against real players: `tests/ai_same_check.gd` logs are identical before and after.
- **Scavs only fight a bot they see**: an AI that hasn't seen the AI PMC it is fighting for 4 s (`Scav.BOT_GIVE_UP`)
  lets it go and returns to what it was doing. Against a player it hunts as ever.
- **A bot's fight pulls in 1, not 4** (`scripts/bot_fight.gd`, `BotFight.BUDGET`): a bot's gunfire, the help call of
  an AI that spots a bot, and a buddy dropped by a bot hand out one ticket per fight between them; the rest carry on
  as if nothing happened. A real player's fights keep FightBudget (4), untouched.
- **Bots don't shoot first at far scavs**: unaware, a bot lets a scav, Raider, sniper or Bon farther than 25 m
  (`PmcAI.BOT_OPEN_FIRE`) be unless it is after the bot. Players and other bots: unchanged.
- **Reserve dial, off**: `PmcAI.AI_DAMAGE_TO_BOT` (1.0 = no change): the share of damage AI hits do to a bot. The
  raid report can try values with `BOT_DMG=0.5`. Pending the owner.
- Trial runs (5 raids per map, 15 bots): Riptide 8 alive at 5:00, 5 extracted (was 10 of 30 and 5 of 30). Frontlines
  2 alive at 5:00, 1 extracted; with damage x0.75: 5 alive, 2 extracted; x0.5: 8 alive, 1 extracted, but bots there
  still loot little (1.3 containers) because they keep dropping places. Loosening the avoid rules to 3+ AI made both
  maps worse (0 and 2 alive at 5:00), so those stay at 2.
- Smoke test: `pmc_apart` and `pmc_breakoff` cover the new rules.

## 0.36.12 (AI PMCs: smarter bots against AI)
Built on the AI PMC branch (switch still off). The owner picked "smarter bots" (2026-11-16); every new number is a
named constant in `scripts/pmc_ai.gd` and waits for the owner's OK. Only the bot's own brain changed: scavs, Raiders,
snipers and Bon, bot health and aim, the fight budget and hearing are untouched.
- **Why bots died** (`DIAG=1 tests/bot_raid_report.gd`, 0.36.11, 10 raids): nearly all in their first 2 minutes, on the
  way to a place, almost never having healed (2 heals left in most deaths). The fight closes to 2-15 m: the bot pushes
  in, or 2-7 AI it never saw (pulled in by its gunfire) walk up on it and shoot first.
- **Threat**: other AI weigh scav 1, Raider 2, sniper 1, Bon 2, bot 1. A bot doesn't pick a place with threat 2 or
  more within 40 m (was 3 or more AI); all over: the least threatening. Bon's area: never, as before.
- **Groups**: unaware, once a second, a group (threat 2+ within 15 m of one of them) it sees, or that is within 40 m,
  ahead on its way or within 40 m of its place, makes it drop that place (not picked again for 90 s) and pick
  another. It doesn't start a fight with a group it spots that isn't after it yet (farther than 12 m). A lone scav
  it fights as before.
- **Breaking off** (fights with AI only): outnumbered (those fighting it, or within 30 m in view, weigh 2+) or hurt
  (under 50%, someone fighting it), it runs flat out to a spot 40-70 m from them, 30 m clear of other AI and out of
  their sight if it can; still chased within 40 m when it gets there, it runs on (3 runs at most). Then it heals if it
  has heals and nobody is after it close by, and plans again (or leaves, hurt with no heals, as before). Running, it
  turns to fight only for an enemy within 12 m (that fight it fights out: no breaking off again); it never breaks off
  with an enemy within 12 m that sees it, nor within 10 s of a run.
- **Players**: with a real player in the fight (its target, a player within its sight range, or a player's hit in the
  last 10 s) none of this applies and it fights exactly as in 0.36.11; a player turning up stops a run.
- **Result** (10 raids per map, `raid-report-0.36.12.txt`): Frontlines 0 of 30 bots alive at 5:00, 0 extracted, 0.8 containers searched per bot (0.36.11: 1 alive, 0 extracted, 0.9 searched); Riptide 10 of 30 (33%) alive at 5:00, 5 extracted, 1.5 searched (0.36.11: 4, 1). Bots break off 1.7-2.4 fights each. The working targets (half the bots alive at
  5:00, a third extracting) are NOT reached by these rules alone; see the report.
- **Proof**: `tests/ai_same_check.gd` log identical before and after (14141 lines). New smoke section `pmc_breakoff`;
  `pmc_apart` checks the threat rule. The report counts break-offs and dropped places; `DIAG=1` prints a note on every
  bot death. The smoke test's watchdog is 600 game seconds (the test is ~445 now).

## 0.36.11 (AI PMCs: no more keeping apart, and gunfire is heard)
Built on the AI PMC branch (switch still off). The owner's rules (2026-11-16); no new gameplay numbers except those below.
- **Keep-apart rule removed**: with AI fighting AI, bots no longer stay 30-40 m from other AI or 60 m from bots, turn away,
  check their way against others, refuse a busy extract or avoid noises near AI. A bot walks straight to its places and
  out by the nearest open extract, and fights what it meets (the inherited brain). Raid plan, searching and taking loot,
  leave times, quiet extract, curious/cautious reactions to shots (80 m) and planning again after a fight are as before.
- **Kept cautions** (owner): a bot doesn't pick a place with 3 or more other living AI (bots or not) within 40 m of it
  (every place crowded: the one with the fewest AI near); never Bon's area; never a place another bot is going to.
  Later scav spawns still keep 40 m and out of sight of bots.
- **Gunfire is heard like a player's**: a bot's shots are a gunshot noise (`hear_noise(pos, radius, true)`, the radius
  of the gun it carries, 25 if unknown) to every other AI in its raid, so scavs nearby come over (the limit of 4 a fight
  holds) and curious bots go and look. Non-bot AI shooting is heard by bots only; scavs, Raiders, snipers and Bon still
  don't hear each other, and nothing changes in raids without bots.
- **Proof**: `tests/ai_same_check.gd` log identical before and after (14141 lines). Smoke `pmc_apart` rewritten for the
  new rules; `pmc_leave` checks the nearest extract is taken with AI near it. `tests/bot_apart_check.gd` is now
  `tests/bot_raid_report.gd`, a fight report (survival, kills by kind, loot taken, time fighting, ms per frame).

## 0.36.10 (AI PMCs: the AI fight AI PMCs, and bots fight everyone)
Built on the AI PMC branch (switch still off). The owner's rules (2026-11-16); no new numbers.
- **Who fights whom**: an AI PMC fights real players, other bots, scavs, Raiders, snipers and Bon; every other AI
  treats a bot like a player (snipers and Bon too) and still never fights another non-bot AI. Each picks the closest
  one it may fight; a real player it can see always wins over an AI it can't (no staring at a wall with a bot behind
  it while a player walks past). A player it was after stays its player, as before; a closer AI can take over (looked
  at again with every sight check, only while bots are in the raid).
- **Same fight**: same hit chances, aiming and bursts as against players. The opening-burst mercy is for real players
  only. A hit or bash lands on an AI the way a player's bullet does (its health through its armor and helmet, so hit
  reactions, death, body and loot all follow) and turns it on its shooter; a miss passing close turns it that way, as
  a player's does. An AI answers the questions the brain asks of a player (where its eyes and chest are, crouched at
  low cover, running, patching up, under 40% health). Dead bots and bots that left are dropped as targets.
- **Kill feed**: a bot counts as a PMC. A bot killing a bot is named like a player killing a player; a scav, Raider,
  sniper or Bon killing a bot shows as it does for a player ("Bloxov"); a real player who hurt the bot in the last
  10 s gets the kill and the feed line, as with a player. A bot killing a scav shows nothing (a player's scav kill is
  only on their own screen). Nothing marks a bot as a bot.
- **Proof that scav, Raider, sniper and Bon behaviour against players is unchanged**: the new same-seed check
  (`tests/ai_same_check.gd`: 2 maps x 2 seeds, 120 s raids as the server runs them, no bots, one player standing and
  one walking, every AI's state, plan, position, facing, health, target and shots logged each second) gives a log
  identical line for line before and after (14141 lines; two runs of the old code matched each other too).
- Smoke test: new `pmc_fights_ai` section, and kill feed cases in `online_bots`.

## 0.36.9 (AI PMCs: a scav walking the same way no longer keeps up)
Built on the AI PMC branch (switch still off). Keep-apart tuning in the bot's own script; the owner's numbers (30 m,
40 m, 60 m) are unchanged.
- On Riptide a patrolling scav walking the same way as a bot could stay inside 30 m for 10-20 s (the bot jogged
  away no faster than the scav walked after it). Now a bot that turns away from someone runs (its full speed, as in
  a fight) for 6 s, looks 3 s ahead of walkers instead of 1.5 s, and checks its way against where they are heading
  as well as where they are.
- **Proof** (`tests/bot_apart_check.gd`, 10 raids per map, way out included): Frontlines 0.49% of bot time within
  30 m of other AI, closest 16.1 m, 15 of 30 bots extracted. Riptide 0.39%, closest 17.0 m, 30 of 30 extracted. No
  time near other AI on the way out on either map. Both pass (under 1%, never within 15 m).

## 0.36.8 (AI PMCs: no walking out through other AI)
Built on the AI PMC branch (switch still off). A fix to the keep-apart rule the owner approved; no new numbers.
- **The way out keeps apart too**: in 0.36.7 a bot that found no clear extract took the nearest one anyway and stopped
  turning away from other AI on its last 25 m, so on Frontlines it spent 12% of its way out within 30 m of scavs. Now
  it only heads for an extract whose way is clear and that has no other AI within 40 m (30 m if none is clearer, a
  bot 60 m); otherwise it carries on and tries again a few seconds later. Other AI coming within 30 m on the way or
  in the extract turns it away like anywhere else.
- **Proof** (`tests/bot_apart_check.gd`, 10 raids per map): the way out now counts in the totals, and the check says
  how many bots extracted. Frontlines 0.50% of bot time within 30 m, closest 17.8 m, 25 of 30 extracted (way out: 0
  s near). Riptide 1.31%, closest 17.1 m, 30 of 30 extracted (way out: 4 s near): still just over the 1% mark there
  while looting, being looked at next.
- Smoke test `pmc_leave`: a busy extract is refused, a 30-40 m one is taken when none is clearer, a scav coming near
  turns the bot away from its extract.

## 0.36.7 (AI PMCs, piece 6b: taking loot, extracting, gear odds)
Built on the AI PMC branch (switch still off). Owner approved every number (2026-11-14). Scavs, Raiders, snipers and
Bon are untouched (the only change outside the bot's own script is an empty list on the AI base class).
- **Taking loot**: when a bot finishes searching a container its lid opens and stays open (everyone sees it) and it
  takes one whole stack, the most valuable one, for real: gone from the server's container, on its body when it dies.
  At most 4 a raid; never keys or special items, never from a locked container, and nothing if a player has that
  container open at that moment (the lid still opens).
- **Extracting**: each bot rolls a leave time, 50-85% of the raid's length (Frontlines 5:00-8:30, Riptide 7:30-12:45;
  seeded by the raid), or leaves early when under 40% health with no heals left and not in a fight. When it is time
  it jogs to the nearest open extract whose surroundings (no other AI within 40 m, a bot 60 m) and way pass the
  keep-apart checks (none clear: the one whose way leaves the most room from other AI), turns away from AI near it on
  the way like anywhere else (not on the last 25 m, or in the extract), stands in it for the extract's time, and is gone: no body, no loot bag, no
  kill feed line, no kill credit, no death sound (the raid's screens are told "left", not "died"). A fight on the way
  or in the extract is fought as before, the stand time starts again after, then it carries on out. On its way out it
  doesn't go and look at noises.
- **Gear odds**: armor light 65 / none 30 / heavy 5 (was 60/25/15), the Combat Helmet 1 in 10 helmets (was 1 in 5),
  backpack none 55 / small 40 / medium 5 (was 55/35/10). The `pmc` loot table is now the Raider table's weights
  without the medium backpack, so bodies can hold good loot (rare and epic finds, grenades, attachments). Map and
  container loot are unchanged. Economy sim: an AI PMC body averages $16.6k (was $17.0k; the lighter gear and the
  richer table roughly cancel); `sim-0.36.7.txt`.
- New smoke test sections `pmc_leave` and more in `online_bots`. `tests/bot_apart_check.gd` copes with bots that leave
  and counts the walk to an extract apart (it passed: 0.2-0.6% within 30 m while looting, closest 24 m; on the walk
  out the closest was 16 m, 20% of those seconds within 30 m).

## 0.36.6 (AI PMCs: keeping apart, tuned on the real maps)
Built on the AI PMC branch (switch still off). Tuning from the proof runs (`tests/bot_apart_check.gd`), none of the
owner's numbers changed:
- A bot that has turned away from someone keeps going only while the gap is actually growing (it used to walk
  alongside a scav for a while), and the way it picks has to gain distance from them as it goes.
- Cornered (every way out passes near someone), it slips out along the way that keeps at least 20 m from them, or
  failing that the way that leaves it the most room, instead of standing still while a scav walks up to it.
- It reacts to AI walking towards it a moment earlier (it looks 1.5 s ahead), and checks the way ahead every second.
- Fix: the check of the rest of the way started from the waypoint behind the bot, so it kept turning down good ways.
- Bots start at the calmest free player spawn points (fewest AI spawn spots within 60 m); a Riptide bot that started
  by the ship's stern spent the raid boxed in by the hold's scavs.

## 0.36.5 (AI PMCs, piece 6a: a raid plan and keeping apart)
Built on the AI PMC branch; the server switch is still off, so no player meets a bot yet. Owner approved every number
(2026-11-14). Scavs, Raiders, snipers and Bon are untouched: the bot's new brain is its own script, `scripts/pmc_ai.gd`.
- **Raid plan**: a bot waits a few seconds, goes to the nearest place it may loot, then picks places by what their
  loot is worth (the best about 3 times as likely as the poorest), 2 to 4 places a raid, searching 2 to 4 containers
  at each for 4 to 8 s. Places are buildings, from their loot containers; never locked ones, never the boss's zone.
  It jogs between places and walks the last 15 m indoors. Once its places are done it carries on looting (extracting
  and really taking items are the next pieces).
- **Keeps away from other AI**: no place with a scav, Raider, sniper or Bon within 40 m (another bot: 60 m, or one
  already going there); no way there that passes within 30 m of one (bot: 60 m); and on the move or looting, one
  within 30 m (bot: 60 m) makes it drop what it's doing and head the other way. In a fight it fights as before.
- **Noises**: it never walks over to a noise with other AI within 40 m of it. Half the bots are curious (they go to
  gunshots as before), half cautious (they don't, and pick their next place away from them).
- **Later arrivals**: scavs and Raiders that spawn later never appear within 40 m of a bot or where one can see, like
  with players. Raids without bots spawn exactly as before.
- New smoke test sections `pmc_plan` and `pmc_apart`; `tests/bot_apart_check.gd` runs 20 full raids with 3 bots and
  measures how close they get to other AI.

## 0.36.4 (AI PMCs, piece 5: gear kits)
Built on the AI PMC branch; the server switch is still off, so no player meets a bot yet.
- **What a bot carries**: a gun from its own table (Hound 40, Wasp 25, Mauler 20, Stinger 15, the scav odds), armor
  (light 60, none 25, heavy 15), a helmet 3 bots in 10 (Old Helmet 4 in 5, Combat Helmet 1 in 5) and a backpack
  (none 55, small 35, medium 10). **These odds are my proposal**: the plan only said "light armor most of the time,
  sometimes none or heavy, sometimes a helmet, a small backpack". They are plain tables at the top of
  `scripts/ai_loadouts.gd` (`PMC_ARMOR`, `PMC_HELMET_CHANCE`, `PMC_BACKPACK`), waiting for the owner's OK.
- **Its hat matches its helmet**: a bot in a helmet wears one of the helmet outfits, a bot without wears a cap. The
  helmet is decided from the bot's id alone, so the server and every screen agree.
- **Its body** holds its gun (always, worn 40-100%), its armor and helmet as they ended up, its backpack, rounds for
  its gun, a bandage stack (a medkit too 15% of the time), 1 to 3 rolled items (the scav table's odds, new `pmc`
  loot table) and "Name's Dog Tag".
- Economy sim (`tools/economy_sim.gd`) now prices an AI PMC body. Scavs, Raiders, snipers and Bon are untouched.

## 0.36.3 (AI PMCs, piece 4: honest wording)
Built on the AI PMC branch; the server switch stays off until piece 6, so players see only the wording.
- **Queue screen**: while you wait it says "Finding a raid... 0:42" (elapsed time) instead of "Waiting for more
  players (N in the queue, needs 2)", and the countdown says "Raid starts in 30 s" without a player count. The idle
  "N players in the queue right now" stays (real players only; bots are never in a count).
- **PMC Dog Tag** text: "Taken off a PMC you killed online."
- **One public line**: "Online raids can include AI-controlled PMCs" in the in-game privacy text, on
  bloxov.com/privacy, and in the bloxov.com intro list. `docs/STORE_RULES.md` records the store-page wording.

## 0.36.2 (AI PMCs, piece 3: bots in the raid)
Built on the AI PMC branch; nothing changes for players yet (the server switch `--bots` stays off until piece 6).
- **The server spawns the raid's AI PMCs** (the count from piece 1): each bot alone, at the free player spawn point
  farthest from the real squads, never told where a player is. They don't count toward the scav spawner's limit, so
  scavs and Raiders arrive exactly as before.
- **Names**: 152 made-up player-style names (`scripts/bot_names.gd`), every one through NameFilter. A bot never gets a
  name a real player in its raid uses, and sign-up refuses them as usernames.
- **Kill feed**: a bot's death shows as "You > Brisket", and a player a bot killed shows as "Brisket > Name", the
  same lines a player kill makes.
- **Body**: "Name's Body" with "Name's Dog Tag" in the tag slot, like a player killed by another player. (Its kit and
  drops are still the placeholders from piece 2; piece 5 does them.)
- **Kill credit**: a bot kill counts as a PMC kill ("player") for quests, on the player's game and the server. A real
  player kill is now passed to the server's quest count the same way (it wasn't before; no quest asks for one yet).
- Fix: a grenade kill on an AI never counted for grenade quests (the AI had left the "enemies" group by the time
  the grenade checked). No quest asks for grenade kills yet.
- The smoke test has a new `online_bots` section.

## 0.36.1 (AI PMCs, piece 2: the bot itself)
Built on the AI PMC branch; nothing changes for players yet (no raid spawns one until piece 3, and the server switch stays off).
- **`scenes/pmc_ai.tscn`**: the AI PMC. The player model on the shared AI brain, net kind 4 (the fifth puppet scene
  online). Owner's numbers: hit chance 70% close, 35% at 28 m, 20% far, 100 HP; each bot rolls its skill once, +/- 10%,
  so they don't all shoot alike. Its other fight numbers are the Raider's for now (piece 7 tunes them). Light armor,
  a Raider's gun roll and a plain "PMC Body" until pieces 3 and 5 (names, tags, kits).
- **Always alone** (owner): each bot is its own side, so it never calls for help, answers a call, warns anyone or teams
  up to suppress and flank. It doesn't take the fight tickets scavs and Raiders share (FightBudget), so a bot never
  uses up the room another AI had to join a fight. **Silent**: no callouts or chatter. **Looks like a player**: one
  of the wardrobe's ready-made outfits, the same one on every screen online.
- These are new AI settings that are off by default (`loner`, `uses_fight_budget`, `silent`, `operator_look`,
  `skill_spread`); scavs, Raiders, snipers and Bon are unchanged (their scenes aren't touched, the sideways check passes).
- The smoke test has a new `pmc_ai` section; the server pack check now runs three bots in each raid.

## 0.36.0 (AI PMCs, piece 1: the queue fill rule)
Built on a branch while 0.35.0 is the current phase; nothing changes for players yet (the rule is off until the server check, piece 6).
- With AI PMCs on, a player alone in the PvP queue waits 90 seconds and then gets a raid; AI PMCs make it 3 PMCs in all, real players counted (4 in about 1 raid in 4). So a lone player meets 2 bots, 3 now and then. Two or more real players keep the 30 second group countdown and are topped up the same way; a raid with 3+ real players gets none. Bots are always alone, never in pairs. `Matchmaker` only records the count (`bots`); the bots themselves come in the next pieces.
- Server switches `--bots` and `--bot-wait=`; the smoke test covers the rule.

## 0.35.34 (Riptide's three bosses)
Owner, 2026-11-17: "raijin, orbit and ace should be like 3 bosses", each with "2 kinda somewhat non threatening
guards", all tougher than Bon, Raijin the toughest; and Riptide's own scavs and Raiders "to show we are in a different
place". Plan OK'd the same day.
- **Three boss groups, every raid.** Raijin holds Site Zero (the lab's two decks) with his two guards following him.
  **Ace** patrols the north end of the lower hull (the pump room and the front of the cargo hold), **Orbit** the south
  end (the engine room, the back of the hold, the workshops), each with two guards. Before, Ace and Orbit were
  Raijin's guards.
- **Health:** Raijin 400 (was 250; he keeps his assault armor), Ace and Orbit 300, Bon stays 250. Ace and Orbit
  fight like Bon (Hound, heavy armor, never take cover) and drop a guaranteed valuable: Ace the Exion Orders, Orbit a
  Military Chip.
- **Guards** (scenes/guard_riptide.tscn): weak on purpose: 100 hp, light armor, a scav's aim, a Raider's guns.
- **Deckhands and Exion Troopers:** Riptide's scavs are Deckhands (the ship's crew left behind: work overalls, hi-vis,
  hard hats) and its Raiders Exion Troopers (near-black fatigues with the X1 mark). Same AI and numbers, new looks
  (art_source/scripts/make_character.py `deckhand`, `trooper`) and names in the kill feed and on bodies. Quests count
  a Deckhand as a scav and a Trooper as a Raider. Picture: project files riptide/ai/.
- The hold starts with 2 scavs (was 4) now the bosses' crews are below; max alive 28 -> 34 to make room for the 6 new
  boss AI (the playtest AI cut leaves the bosses and their room alone).
- Map screen: "BOSSES: RAIJIN, ACE, ORBIT".
- Code: EnemySpawner `bosses` (several bosses, each in its own zone; `boss_zone` on a boss start marker) and `looks`
  (a map's own scav/Raider scenes); zones can have a `height` (the AI's area stops at the decks above and below:
  Riptide's lab, Fore and Aft). Online: AI kinds 4 (Deckhand) and 5 (Trooper) have their own puppets; **net version 2**.

## 0.35.33 (Site Zero's new layout)
Riptide's lab redesigned (owner: "the layout is completely random"; plan v2 OK'd 2026-11-17, pictures in the project
files riptide/lab/). Laid out like a real containment lab, clean to dirty from the bow:
- **Intake**: the bow stairs and the service tube come out at a security checkpoint; a locker room (with showers) and a
  security office either side.
- **Decon**: two airlocks into the lab (the side rooms flank them), the air plant between them.
- **Main Lab**: one open, two-storey lab floor (owner: not "a bunch of rooms together"): a glass cleanroom pod in the
  middle, freezer racks (cold store) and specimen benches on the west wall, sequencers, bench islands, and an office
  mezzanine on the east wall (a ramp up, a ladder at its north end) with the director's office (the safe) looking down.
- **Hub** under the moon pool (washrooms, break room, the sample lift), then **Holding**: cells either side of a third
  lane down the middle; Receiving (the dock's freight ramp) and the med bay either side.
- **Incubation Hall** (the boss room, same size; owner's favourite): the four corner tanks are growth tanks on plinths
  with consoles, Raijin's own tank broken open in the middle; 4 doors plus the balcony ladder, windows from the ring
  and from the new **Observation** room upstairs.
- **Operations** aft: control room, the tower stairs' lobby, server room, quarters, power room.
Same three ways in, the same sub bay extract, the same loot counts per place, guards and Raijin; some loot and guard
spots moved into the new rooms. The corridors bend round the hall and stop at the hub, so no lane runs the whole lab
(before: one 72 m straight corridor).

## 0.35.32 (Riptide: no floating container)
- The container terminal's gantry crane carried a container-blue box hanging in the air under its girders (owner:
  "a floating shipping container"). It is now the crane's trolley, rust like the crane, riding between the girders.
- A container stack in the cargo hold (by the bow stairs) stood half inside the bow stairwell; it moved 5 m east,
  clear of the stairs. A check over every container on the map found no others off the ground.

## 0.35.31 (Riptide art: the Leviathan's outside)
Riptide art step 1 (plan: the "Riptide art plan" doc; owner picked hull scheme C and a clean pass first, 2026-11-17).
Looks only: every box still collides exactly as before (same layout, cover, ladders, loot, AI).
- The Leviathan gets its model (`leviathan_hull`, 26k triangles of a 60k budget): a red drillship hull with weld
  seams and rust runs, dark anti-fouling under the water and a black band at the waterline, white inside the rails,
  yellow rail caps; LEVIATHAN on both bows (under the strake, owner: the strake hid the letters' tops) and the stern, draft marks fore and aft, anchors in their pockets, a
  rubbing strake (broken at every hull door and ladder).
- Grey non-slip deck with painted walkways, hazard bands round the hatches and on the coamings, ramps with anti-slip
  bars; real 20-foot containers (corrugated, doors, corner posts, three made-up lines: ORMA LINE, KESTREL, TIDELINE);
  pipe racks; the three deck cranes (round pedestal, cab, box jib with its load mark and a hook out of reach).
- The drill floor: white legs with hazard stripes, girders underneath, a yellow derrick with bracing (from 4 m over
  the floor, out of reach: shots go through its gaps as they look), the crown, travelling block and top drive, flood
  lights (baked, no real lights), the drawworks, the riser, the driller's shack with its sign, DRILL FLOOR and NO
  SMOKING signs. The moon pool's rails on the main deck and drill floor and the riser joined the model.
- Riptide has its own texture sheet (`assets/textures/riptide_atlas.png`, the same shader as Frontlines' atlas), so
  nothing on Frontlines changed. New `art_source/scripts/make_riptide.py`.
- Speed: busiest Riptide view 1,107 -> 1,132 draw calls (web, under Frontlines' 1,450). The hull has no far mesh
  (`FarView.NO_FAR`: you can stand in it 100 m from its middle).
- Tools: `riptide_view.gd` ship and sign views, `perf_view.gd -- map=riptide`.

## 0.35.30 (playtest free camera: PvE only)
Owner: "can we make sure its only in PvE for now".
- The free camera is off in online (PvP) raids again, as before 0.35.29. Solo (PvE) raids keep the playtest's free
  flying (no leash, through walls), and the walkable hideout keeps it too.

## 0.35.29 (playtest: free camera anywhere)
Owner: "since the free cam is temporary for play testers right now anyways, can you make it so you can free cam
anywhere? just to help explore and find bugs/issues faster".
- TEMP, for the playtest: the free camera (F2, or FREE CAMERA in the pause menu) now works in online raids and in the
  walkable hideout too, and flies anywhere: no 25 m leash, and through walls, doors and the ground. Online it has no
  slow motion or stopped time (the server keeps time). In the hideout it's keys only (no touch button there) and has
  slow motion but not stopped time; opening the menu ends it.
- One switch: `FreeCam.playtest_anywhere` in `scripts/free_cam.gd`. Set it to `false` before release (online it lets
  you see through walls); that puts back solo-raids-only with the leash and walls, and the smoke test checks both.

## 0.35.28 (no lag spike switching guns)
Owner: "whenever you switch from primary to secondary it always lags as well, like huge lag spike for a couple seconds".
- The gun you weren't holding was first drawn when you switched to it, so its look (and its attachments' look: a red
  dot's is drawn nowhere else) was built right then; on the web that froze the game. Every first-person gun is now drawn
  once, too small to see, behind the loading screen at raid start, with your other gun's attachments already on
  (`Gun._warm_models`, like `Effects.warm_up` for the shots).
- Switching also took the gun's attachments off and loaded and built them again every time. Now they stay on when
  they haven't changed, and attachment models are loaded once (`GunViewModels.dress`). Looks only: nothing about how
  guns play changed. New probe: `tools/swap_probe.gd`.

## 0.35.27 (the barn ladder faces the loft)
Owner: "the ladder in the barn makes u climb it backwards, so you cant actually get to the top".
- The barn's ladder (Bloxov Frontlines) was put in turned the wrong way round: it leaned out into the barn instead of
  onto the hayloft, so you climbed with your back to the loft and couldn't step off at the top. It now leans on the
  loft (one number in `tools/gen_old_bloxov.py`; the map line patched to match).
- New `tools/ladder_audit.gd` checks every ladder on both maps has the floor it leads to on the side it leans on. All
  of Riptide's ladders and the cabin's hatch ladder were already right. The smoke test checks the barn's ladder.

## 0.35.26 (No out-of-breath woosh on Riptide)
Owner: "on riptide, theres like this woosh woosh noise that happens when you run for a long time, its so annoying please get rid of it".
- **The out-of-breath sound no longer plays on Riptide.** It was the low-stamina breathing (0.31.14), a soft "woosh" every
  1.3 s once stamina drops under a quarter. A map now turns it off with `no_breath` metadata (`tools/gen_riptide.py`);
  Frontlines keeps it. Stamina itself is unchanged.

## 0.35.25 (the safe-pocket key goes first)
Owner: "Can we make it prioritize the key in your safe pocket?"
- With two or more of the same key, a key in the secure pocket is now used before one in the pockets or backpack,
  even if the other is more used. Among keys in the same place, the one with the fewest uses left still goes first
  (0.35.22). `Inventory.key_for`; the smoke test checks it.

## 0.35.24 (TEMP: the one-hour raids are on Riptide only)
Owner: "only hour long on riptide. please leave frontlines as 10 minutes".
- **Frontlines raids are back to 10 minutes.** Riptide raids still last 60 minutes for the playtest (0.35.18), online
  and solo. Setting `PLAYTEST_RAID_TIME` in `scripts/net.gd` to `0.0` returns Riptide to 15.

## 0.35.23 (Field Test counts every AI)
Owner: "For the mauler quest can you please change it to not just scavs but all raiders/scavs/bonsguards/raijin/guards/etc".
- **Field Test (Gunsmith level 3) now counts any AI killed with a Mauler**: scavs, snipers, Raiders, Bon and his guards,
  Raijin and his guards Ace and Orbit. Its text reads "Kill 3 AI enemies with a Mauler, then extract." Player kills
  still never count (no quests for killing players). A new kill-quest target, "ai", means any AI (`scripts/quests.gd`).
  The server counts quest kills, so it was restarted. Close Quarters (2 Raiders with a Mauler) is unchanged.

## 0.35.22 (two of the same key: only one wears)
Owner: "when you have two of the same key in the inventory only one of the keys durability is being used".
- Unlocking a door already took a use off one key only, but which one was just the first found. Now it always uses the
  key with the fewest uses left, so the most-used copy runs out first and the others stay full
  (`Inventory.key_for`). Smoke test checks two vault keys: only one loses a use.

## 0.35.21 (TEMP: half the AI on Riptide for a playtest)
Owner: "Can we also reduce the amount of AI in the map temporarily?" (picked: half, on Riptide).
- **Riptide has about half its AI** for now: each zone's scavs and Raiders, the roamers, the
  total budgets and the most alive at once (14 instead of 28) are halved and rounded. The one sniper, the lab boss and its two guards
  are unchanged. Frontlines is unchanged. **Temporary:** set `playtest_ai_scale` in `scripts/net.gd` back to `1.0`
  after the playtest (with `PLAYTEST_RAID_TIME` from 0.35.18).

## 0.35.20 (the Reaper, restyled from the owner's photo)
Owner sent a photo of a compact suppressed carbine: "Make the reaper look like this".
- **The Reaper has a new look** (look k in `art_source/scripts/make_gun.py`, still blocky and all black and dark grey):
  one flat top rail the whole length with flip-up sights, a short squared handguard with long slots and a side charging
  handle, a stubby barrel with a small muzzle cap, a flared magwell, a longer curved mag, a grooved pistol grip and a
  skeleton brace stock (a tube, a thin rod and a triangle pad). No brand names or markings.
- **The suppressor looks long and fat on the Reaper**, like the photo's (`att_suppressor_reaper.glb`). It is the same
  suppressor item with the same numbers; `GunViewModels.dress` uses a gun's own look of an attachment
  (`att_<id>_<gun>.glb`) when there is one.
- Looks only: no stat, sound or gun feel changes. Grip, fore-end, sight line, optic and mag spots are where they were,
  so the hands and aiming fit as before. Inventory icon re-rendered.

## 0.35.19 (Riptide: Raijin everywhere)
Owner: "Can you replace Zero with Raijin everywhere".
- **The map screen names Riptide's boss Raijin** (it still said "BOSS: ZERO"). The test's checks and the release plan
  call him Raijin too. The lab is still Site Zero. Older changelog entries keep the name he had then.

## 0.35.18 (TEMP: one-hour raids for a playtest)
Owner: "Can we temporarily set the map time to one hour so my friends can play test everything for the greybox version".
- **Every raid lasts 60 minutes for now**, on every map (Frontlines and Riptide), online and solo, so friends can
  look round the whole gray-box map. **Temporary:** set `PLAYTEST_RAID_TIME` in `scripts/net.gd` back to `0.0`
  after the playtest and the normal clocks return (10 minutes, Riptide 15).

## 0.35.17 (Riptide: a tidier map screen)
Owner: "when you open the map and look at all the names on the map its super cluttered".
- **Riptide's map (M) shows 16 names instead of 43**: the places you'd call out. Gone from the map: room and deck
  names stacked on top of each other on the ship (pump room, engine room, cargo hold, hatches, main deck, moon pool,
  helideck, the lab's wings and core...), and the smaller port buildings. The slipway and fab shed are one
  "SHIPYARD"; the forecastle is "BOW"; the lab is one "SITE ZERO" on the ship. Extract names are unchanged.
  (`MAP_LABELS` in `tools/gen_riptide.py` picks them.)

## 0.35.16 (Riptide: no more teleporting near the lab, ladders you can climb out of)
Owner: "everytime my friend would get low enough to get to the lab he would teleport up. So I wanna make sure all
these kinks are worked out."
- **Going down to the lab no longer puts you back at your spawn.** Every map shared one "fell out of the world"
  height, -20 m, and the lab was at -22 and -28 m, so walking into it counted as falling out. 0.35.2 moved the lab up
  into the hull (to -18 m at its lowest), which hid the problem with under 2 m to spare. A map now sets its own
  height (`kill_height` on the map scene, read by `RaidMap.load_map` and the player); Riptide's is -45 m, under the
  sea bed. Frontlines keeps -20.
- **Seven ladders you couldn't get off at the top** now face the floor you step onto: the four side ladders from the
  engine room deck up into the hold (they faced the hull wall), the riser ladder in the moon pool (it faced the
  pipe), the lighthouse ladder (it faced the wall), and the stern ladder up from the dinghy extract (the canopy
  caught your head a few rungs up).
- A crate in the cannery stood in its room's doorway, so the AI couldn't get in: moved into the corner.
- New check, `tools/riptide_audit.gd`: every loot container, extract, switch and AI spawn has a walking route from
  the shore, every spawn stands on a floor in free space, nothing is under the kill height, and a player climbs
  every dry ladder to the top. Navigation re-baked.

## 0.35.15 (Riptide: Ace and Orbit)
Owner: "make him have two guards that are more op than right now called Ace and Orbit"; numbers OK'd on a card.
- **Raijin's guards are Ace and Orbit**: two of them (he had three Raiders, each named "Raijin's Guard"). 150 health
  (a Raider has 100; Raijin 250), Heavy Armor and a Combat Helmet (Light Armor, Old Helmet), always a Hound (a
  Raider's gun is random), 20 damage a shot in 5-round bursts (18, 4), Raijin's aim (90% near, 60% far; a Raider
  85%, 50%), 3 heals (2). They drop what they wear. Frontlines' Bon and his guards are unchanged.
- `ELITE_GUARDS` in `tools/gen_riptide.py` is now on (the scene and the spawner's `guard_scene` / `guard_names`
  shipped switched off in 0.35.6).
## 0.35.14 (Net version: updates no longer lock out open games)
No gameplay change. The server used to turn away any game whose version differed from its own, so every update locked
out everyone with the old page open. Now there is a separate whole number, the **net version** (`config/net_version`,
1 to start), that goes up only when client and server must agree.
- A game on the same net version joins, whatever its game version.
- An older game (or one from before this update) is told: web "An update is out. Reload the page to get it." with a
  RELOAD button in the online panel; desktop "An update is out. Close the game and let it update."
- A newer game (the server is still being updated) is told: "The server is updating. Try again in a few minutes."
- The server log and the player history post carry the net version too (`net_version` field; the sheet script ignores it).
- **Lock test** (`netlock` section, `tests/net_lock.txt`, re-record with `godot --headless -s tools/net_lock.gd`): the smoke
  test fails when an @rpc or a shared rule file (items, accounts, traders, quests, recipes, health, matchmaking, anti-cheat)
  changes, so nobody forgets to decide about the net version. Rule: `docs/context/ONLINE.md`.

## 0.35.13 (Smoother ladder hands)
Owner: the ladders felt glitchy, "like your character starts jerking it on the ladder".
- **Your hands no longer thrash on a ladder.** Going up, the upper hand sits well above your eyes, and the hand code
  took that as "reach back down", so the hands pumped up and down and a forearm swung across the screen every
  fraction of a second. Now the hands only reach the way you're going: up when climbing up, down when climbing down
  (about 4 reaches a second instead of 10, never backwards, and never so high the sleeve fills the screen). Looks
  only, no change to how climbing works.

## 0.35.12 (the Reaper's own look)
- **The Reaper has its own model.** It was the Hound's model with a different name. Now it is a short, compact carbine
  in black and grey: a flat top rail with flip-up sights, a slotted handguard, a short barrel with a slotted flash hider,
  a tube stock with a cheek rest and a curved mag. It has no built-in suppressor, so a suppressor attachment still adds one.
  Owner picked the look from option sheets (project files `guns/models/reaper-options*.png`). Held by Raijin and other
  players, in the hands, in first person and in the inventory icon. Looks only: no stat or gun feel changes.
  The model is `reaper` in `art_source/scripts/make_gun.py` (looks a-j kept as the option sheets; `PICKED` is c), its
  hands are in `make_hands.py`, and it has its own first-person view model (`GunViewModels`, reload style "rock").

## 0.35.11 (Long Shot counts online in the quest tracker)
Owner: a friend killed an AI from very far online and the Long Shot job didn't count. The server did count far
kills (75 m or more) for the job, but the player's own quest tracker online only knew "quiet", so it never showed
one. Now the client works the distance out from where the killing hit landed, so the tracker matches what the
server credits. (Long Shot is also only open once Quiet Work is done: jobs go one at a time, as before.)

## 0.35.10 (PvP: REMEMBER ME)
- **A REMEMBER ME tick on the PvP sign-in and create-account pages** (owner: "add a remember me button so they don't
  have to keep logging in"). On by default: the server's revocable session token (never the password) is kept on
  the device and signs you straight back in; the server keeps it 30 days from your last visit. Untick it on a
  shared computer and nothing is kept (any kept session is wiped). If the connection drops while you're in the PvP
  stash, a remembered session signs you back in by itself instead of asking for the password again.
  Store rules: no new data (the token was already in `docs/STORE_PRIVACY_FORMS.md`); SIGN OUT and DELETE still wipe it.

## 0.35.9 (S climbs down ladders)
- **S always takes you down a ladder.** Before, S climbed UP if you were looking steeply down (W followed the look,
  and S was the opposite). Now only W follows where you look; S (and the back stick on a phone) always goes down.

## 0.35.7 (Frontlines: half the scavs at the start, the rest trickle in)
Owner: "WAY too many scavs at the beginning... like half the amount in the beginning and they slowly spawn in".
- **Frontlines starts with 12 scavs (was 20), and the other 13 arrive over the raid** (still 25 in all): one every
  30 to 45 s (was 50 to 70 s, so the last lands around minute 8). Start counts: Town 4, Woods 2, Station 1, Farm 1,
  Old Houses 1, Road Houses 1, Church 0, and 2 roamers.
- **Later scavs now arrive in every scav zone**, not mostly Town (weights: Town 2, Woods 1.5, Station 1, Farm 1,
  Old Houses 1, Road Houses 0.5, Church 0.5).
- Unchanged: the 9 Raiders, Bon and his guards, the 2 snipers.
## 0.35.6 (Riptide: Zero is now Raijin)
(0.35.4 and 0.35.5 are held by open pull requests.)
- **Riptide's boss is named Raijin** (owner; was Zero): his body, the map's "RAIJIN'S CORE" label and the item
  descriptions that named him. The lab is still Site Zero. `scenes/boss_zero.tscn` is now `scenes/boss_raijin.tscn`.
- Not live yet, waiting on the owner's OK of the numbers: his two guards, Ace and Orbit (`scenes/guard_raijin.tscn`;
  a map's boss can now bring its own guard scene and guard names, `guard_scene` / `guard_names`). Until then he keeps
  three Raider guards. Switch: `ELITE_GUARDS` in `tools/gen_riptide.py`.
- Test fix: the new "scavs stay out of the sea" check could fail when the test scav wandered off the pier's edge first.

## 0.35.3 (Riptide: stairs down to the lab, scavs stay out of the sea)
- **Both of the ship's stairwells now go all the way down to the lab** (owner: "stair cases going up and down near
  the front/backs of the ship"). They stopped at the engine room deck, so the only ways into the lab were the moon
  pool and two ladders. The bow stairs carry on down four short flights to a passage into the service tunnel and the
  north wing; the tower stairs (stern) come down into a lobby that opens onto the south wing's corridor. The south
  wing's east rooms were re-cut round the stairs, and the aft engine moved clear of them. Navigation re-baked.
- **Scavs no longer fall in the sea** (owner: "they walk on the ground in the water and behave normally lol we need
  them to not fall"). Their paths never left the decks, but a dodge, backing off, a shove from a friend or a blast
  could carry one over an edge. A move that would step off an edge with deep water under it is now stopped
  (`Scav._keep_out_of_water`, using the map's `SwimZone`s). Nothing changes on a map without deep water, so
  Frontlines' AI is untouched.

## 0.35.2 (Riptide: the lab is part of the ship)
Owner: "the lab is supposed to be a part of the cargo ship... there was just a huge gap between the bottom floor of the
ship, then the lab deep down".
- **Site Zero is now the ship's two lowest decks.** The dock is the deck straight under the engine room and the ring,
  the wings and Zero's core are one deck below that, all inside the hull, which now goes down round them with a keel
  plate underneath. Before, the lab sat on the sea bed 14 m under the hull, joined only by the moon pool's trunk.
- The moon pool is one deck deep from the engine room: two ramps round the walls, or the riser ladder. Falling in
  lands you on the dock's deck. The side pod halfway down the old trunk is gone (its crate is at the foot of the well).
- Zero's core is 10 m tall (was 12) so it fits under the engine room deck. Rooms, loot, spawns and the three ways into
  the lab are otherwise the same. Navigation re-baked.
- **The map screen (M) on Riptide:** the sea is drawn as a flat rectangle, so it ends at the map's border. It was a
  very wide line with round ends, which bulged out past the frame at the top and bottom.

## 0.35.1 (Tidy-up and a calmer server)
No gameplay change. Clean-ups from the codebase check (owner OK'd them).
- **CI no longer restarts the game server for nothing.** Pushes that only change notes (`*.md`, `docs/`) run nothing at all.
  The Heroku server is redeployed (players in a raid are kicked) only when server files changed: scripts, scenes, assets,
  `server/`, `project.godot` (it holds the version, and server and web must match) or the Docker files. Pushes touching only
  tools, tests, web or CI leave it alone. The web page still deploys as before.
- The unused Fly.io setup is gone (`fly.toml` and its CI job). The server runs on Heroku only.
- Removed the committed `tools/__pycache__` file and `tools/_probe2.gd`; three tool helpers got return types.
- The hideout doors look up who is near a few times a second instead of every frame.
- The finished Stash update and Sound 2 plans moved to `docs/archive/`.
## 0.35.0 (Riptide: map 2, an early test map)
The second map is in the game, as a gray box (owner: release it for playtesters with the war table's map). It was
built on a branch as 0.33.0-0.33.9; those entries are further down, under 0.34.0, and say what each step added.
- **RIPTIDE**: the port (The Landing), the drillship Leviathan and the lab under the sea (Site Zero). 15-minute raids,
  6 players, a storm with rain, swimming with ladders out of the sea, the sub bay extract that needs its power
  switch (and sets off an alarm), and the boss Zero with his own gun and loot (The Formula, the Reaper, assault
  armor and helmet, the Raid Pack: only off him). No art yet: every building and the ship are plain boxes.
- **The war table's map**: the MAP button opens a full-screen chart; tap Frontlines or Riptide. START RAID says which
  map you're on. Riptide is marked there as an early test map.
- **Online**: the server runs each raid on its own map. The party's leader picks; each map has its own queue.
- Server: a Riptide raid takes less memory than a Frontlines one in the stripped pack (4 raids: 298 MB against
  449 MB), so `MAX_RAIDS` stays 4. `tools/server_pack_check.gd` now runs raids on both maps (CI).
- The shader warm-up lists were rebuilt.

## 0.34.15 (Crate gear comes new)
Owner (from a playtester: "items I find in crates and chests shouldn't be low durability"): guns, armor and helmets
found in crates and other containers are always at 100%. Gear on a body (scavs, Raiders, Bon) is still worn, 40-100%.

## 0.34.14 (Scavs settle in, bullet holes in the bus shelters)
Owner's picks from the playtester's list:
- **A scav's first shots at you are less likely to hit** (playtester: "I'm getting hit by a scav's first shot every
  time"). Each time a scav starts shooting at someone (no shot for 5 s), its first shot's hit chance is x0.4 and its
  second x0.7, then normal: at 28 m that's about 11%, 19%, then 27%. Scavs only (`opening_shot_accuracy` in
  scav.tscn); Raiders, Bon, guards and snipers are unchanged.
- **The bus shelters' glass takes bullet holes** (owner: "like reinforced glass, but yeah shoot through it"). Shots
  still pass through; where one crosses the glass it leaves a hole with cracks (BoxMap `hole_glass`, from gen
  `hole_glass()`; looks only, never synced, the newest 80 kept).

## 0.34.13 (PLAY comes up sooner)
Owner: "its the getting ready that takes a long time".
- **The title screen no longer waits for the raid's shaders.** The hideout's shaders are built first (a quarter of the
  list), so PLAY appears in a few seconds instead of after the whole set; the raid's finish building behind the
  buttons. The hideout's scene also loads in the background while its shaders are built, so the two waits overlap.
  Leaving the title stops the rest: the raid builds whatever's left itself, as it did before.

## 0.34.12 (No more gaps, and the washroom tap runs)
Owner: "Theres also tiny gaps in the walls like this, can we look into this please" and "can you make the sink in
the washroom an actual sink and water comes out when u press use button lol".
- **The gaps in the walls are gone.** The dotted line down the concrete was not a hole in the model: the kit atlas
  shader sampled exactly on a texture cell's edge where the texture wrapped, and nearest filtering picked the
  neighbouring atlas cell (the yellow hazard stripes showed as dots). Samples now stay half a texel inside their
  cell, so every tiled wall, floor and ceiling in the game loses that seam. The nook's partition and the crew rooms'
  walls also run into the tunnel walls now, closing the 2 cm slits at their ends.
- **The washroom sink is a real sink.** The trough is open steel with standing water, a drain, three taps (the middle
  one a gooseneck over the drain) and three mirrors. Walk up to it and press USE: water runs from the tap, splashes
  in the trough and trickles close by; USE again turns it off (it also stops itself after 25 seconds).

## 0.34.11 (The crew get rooms too)
Owner: "physically make this area bigger so we can give others rooms too? we can push the bathroom back a bit".
- **The quarters are 5 m longer.** The mess tunnel carries on south to z 41 and the washroom now sits at its end,
  behind a new front wall and its own WASHROOM door, so the space it used to take up is free.
- **Four crew rooms.** Off a 2.4 m corridor (CREW sign over its entrance) are two rooms a side, each with a bunk, a
  shaded lamp, kit on the floor and a curtained 1.2 m doorway in its own colour. A concrete divider splits each pair.
- **Your nook gets a proper south wall.** The open washroom side it used to lean on is closed off, so your corner is
  a real room on all four sides.

## 0.34.10 (Your bunk is its own room)
Owner: "expand the bunk area ... so it's more obvious that you have your own area".
- **Your corner is a nook now.** The bottom bunk at the west end of the quarters sits behind a concrete partition
  (just past the next bunk) and an east wall with a curtained doorway, so the poster, flag, lamp, plant and rug are
  inside your own little room instead of on the open wall. The doorway opens straight onto the bunk; the curtain
  parts round you like every other one.
- **The washing line no longer crosses your corner** (it now runs from the nook's wall east), the fairy lights stop
  on the nook wall instead of dipping through it, and the nook has its own short string inside. The rug moved inside
  the new wall.

## 0.34.9 (Hideout clean-up, fairer AI first shots)
Owner: "Lots of slightly glitching textures going through each other... one guy hair going through hat and... the
sunflower pot".
- **Hair through hats fixed.** The cap, flatcap and bandana put their back face on exactly the hair's back plane, so
  the two fought for the same pixels (brown hair flickering through the hat). Every hat now stands a clear 3 cm proud
  of the hair, so none of them share a plane with it. `make_character.py`'s `build_trader` rebuilt `trader.glb`.
- **Sunflower pot fixed.** The rim's top and the soil's top were the same plane at y=0.22, and the stem started on it
  too. The soil now sits 1 cm proud of the rim and the stem starts inside it, so nothing fights or pokes through.
- **AI reaction scales with distance.** Spotted at your feet it aims in 0.2 s, at 45 m and beyond in 0.8 s
  (`reaction_time`, `reaction_time_far`, `reaction_range`), so far AI can't snap onto you. Getting shot while unaware
  still startles it in 0.15 s.
- **No free shot after a quick pass.** Re-acquiring you in a fight (you crossed a window or a gap) adds the same
  distance-scaled prep before it fires, even from an already-primed AI, and that rushed first shot lands at 70%
  (`first_shot_accuracy_mult`).

## 0.34.8 (Cover round Bon's yard)
Owner: "when bon roams, hes still very easy to snipe and camp and kill without him noticing, we need more cover around
that area". Bon's crew have walled the open sides of the town hall's yard, where Bon walks his round (and over to the
bank). Every wall leaves a way through, its gap covered by a second row, so Bon, his guards, scavs and players all
still walk in and out (AI paths are at most ~5 m longer). His AI is unchanged.
- **East** (toward the hill, the worst spot): two stacked containers with hesco between and past them, the gap
  baffled by a second hesco row.
- **South** (the fields past the railway, the ground falls away so hesco was too low): two overlapping rows of
  containers, mostly stacked, past the old barricade.
- **West** (the map's west edge): a container stack and hesco rows between the offices and the road, a stack by the
  road's bend.
- **North** (the north of town looks down the square): two hesco rows on the square's road side, the gap baffled, and a
  container stack at each corner.
- Ground 60-160 m out (past Bon's 60 m sight) that can see someone standing on his round: down 63%. The east hill's
  best spot saw 54 spots of his round and was the worst; now the worst spot anywhere sees 28. Measured with the new `tools/bon_route.gd`.

## 0.34.7 (Playtester fixes: long shots, cabin corners, glass)
From a playtester's bug list:
- **Long sniper shots count now.** Every player shot stopped at 150 m (offline and on the server), so on a 350 m map a
  shot right on someone's head past that hit nothing. Shots now reach 600 m, across the whole map (`ItemDB.SHOT_RANGE`).
  Damage falloff is unchanged.
- **The log cabins' corners stop eyes and shots.** The crossed log ends stick out ~0.3 m past the walls' collision, so
  someone tucked against a wall by a corner was seen and shot through logs that looked solid. Each corner of the three
  cabins gets a post the size of the log ends (gen `cabin_corners`); sight lines through the cabins' drawing that the
  collision let through dropped from ~1150 to ~320 (the rest are windows and porch rails you can see through).
- **Vaulting through a window breaks its glass.** The glass was only checked along one line 1 m up, which passed under
  most panes, so you went through 32 of the 58 vaultable glazed windows and the pane stayed whole. Now every leg of
  the vault is checked from knee to head height.

## 0.34.6 (Trees hide you from the AI)
Owner: "AI can see perfectly through the leaves of trees". The leaves block the AI's sight already checked only sits
in the crowns, 4-6.5 m up, so eye-level lines across the woods went under every crown. Now, before an AI has spotted
you, each tree trunk within 1.5 m of the line between you (and between you) makes you 50% slower to spot (x1.5 each),
and 3 or more such trees past 25 m hide you from spotting altogether (owner picked "spotting only": fights are as
before). `BoxMap.trees_between` (a flat check of the trunks by map square), `Scav._trees_in_way` (4 times a second,
only while spotting); numbers are `woods_*` in scav_base.gd. Pines' leaves blocks now reach down to their lowest
drawn branches (h - 2.6 m, s * 1.1 wide) as trees.gd draws them. Smoke test: a scav 32 m away through three trees
doesn't spot you.

## 0.34.5 (Hideout shell and generator can be heard)
Owner: "when the bomb drops every 2-4 mins it didnt have any noises just effects". The shell's boom (0.34.0) was
almost all under 80 Hz, which phone and laptop speakers and most earbuds can't play, so it was silent for most people.
It now has a dull crump and a rumble at 100-400 Hz and a soft rattle of things shaken loose (still muffled through
the rock, no highs, same loudness setting). The generator's chug had the same problem (all 55 Hz) and now carries its
overtones. Other hideout sounds (drip, pipes, rat, snore, wrench, cat, grit) were already in the range speakers play.

## 0.34.4 (Extract cover)
- **Every Frontlines extract got its own cover** (owner: the extracts were "WAY too easy to extract camp"; then
  "make them a bit unique ... leave some lines where u can shoot from but make sure there are like safe corners"):
  - **Farm Road**, a container yard: two containers in an L (one stacked) cover the back left, sandbags on the right.
  - **Highway**, a roadblock: an army truck across the road in front, hesco on one side, concrete barriers on the other.
  - **Creek Trail**, dug in at the woods: a hesco L toward the hill, a second row out front, sandbags on the open side.
  - **Town Road**, the fort: walled all round in head-high hesco, in through a gap with a wall across it.
  - **Mill Lane**, a zig-zag: in at the front left behind a second row, stacked containers toward the church tower.
  - **South Road**, a container canyon: containers two high on both sides and across the front, in behind a hesco row.
- Each one still has lines in (over sandbags, past the truck, through the way in), and each has a corner of the square
  almost nobody further off can see. The ground a camper could watch a crouched player in the square from (20-130 m
  out, `tools/extract_camps.gd`, `corners=1` for each spot of the square) went from about 28,300 m² over the six
  extracts to about 6,300 m² (Farm Road, the most open, keeps about 4,500 of it).
- The tent camps beside the squares moved a few metres along the edge to make room; a power pole at Farm Road and
  Highway and a street lamp at Town Road went too. The rest of the map is unchanged; AI navigation re-baked.
## 0.34.3 (Crew get up)
- **Everyone in the hideout moves now** (owner: "are these two perma in this spot? they should move too", "one guy can
  be sleeping a lot but he should get up", "everyone can sleep but not at the same time", "do what's best as an expert
  game designer"): the crew no longer each own one spot. The hideout has 15 things to do, one person each: the bunk,
  the stove, two card seats, two places at the mess table to eat, the couch in front of the TV (two), the den's booth
  and two bar stools, the den itself, the war table, the generator and a coffee by the range. Everyone has a favourite
  they go back to more often and stay longer at (the sleeper still sleeps a lot), and when they're done they pick
  something free and walk there. Only one can be in the bunk, nobody takes a seat you're sat on, and the seat they're
  on isn't offered to you. What they hold goes with what they're doing (a spoon cooking or eating, the wrench at the
  generator, a mug with a coffee, the TV or at the bar, cards at the card table). Looks only, as before.
- **Faster walking** (owner: "they walk way too slow"): 1.25 m/s to 2.4 m/s.
- **No more standing about gesturing at nothing** (owner: "the npcs just kinda sit here like this sometimes"): the old
  walkers' stop by the stash was a spot with nothing to do. Stood about now means arms crossed or hands on hips, and
  talking with their hands only when someone else is there. Someone held up on the way finds the route again.
- `tools/hideout_crew_view.gd` takes a picture of someone at each thing to do.

## 0.34.2 (Hideout fixes)
- **Arms the right way round** (owner: "that guy's one arm is backwards, same with all the traders"): the crew's and
  traders' poses bent their elbows backwards. On the character models a positive elbow angle brings the forearm
  forward; `HideoutCrew._elbows` flips the ones written the other way, and what they hold moved with their hands.
- **Two of the crew walk round** (owner: "everyone seems to be still", "make sure the dudes can path to the secret room
  and chill there"): they go from spot to spot (war table, workbench, range, mess, the traders' row, the den), the
  den most often, and hang about at each: arms crossed, hands on hips or talking. They walk over the hideout's
  walkable area, `assets/hideout/nav.res`, baked by `tools/hideout_nav_bake.gd` (re-run it after `make_hideout.py`
  changes the cave). Everyone else glances about when you're not near, and the traders' idles are bigger.
- **The trophy shelf has its own spot** (owner: "in the middle of nowhere", wants it "up where stash/wardrobe is"):
  at the far end of the armory, past the workbench, against the wall.

## 0.34.1 (Clean raid models)
The scavs, raiders (Bon too) and your PMC get the clean look the hideout's traders got in 0.34.0 (owner: "looks fire").
Looks only: the bodies and hitboxes are exactly the same.
- Twice the pixels (32 px per metre, 256 px textures) and flat colours with only a faint mottle, so the random speckle
  is gone and the shapes read.
- Small real details: faces with eye whites, pupils and mouths, ears and proper haircuts; belts and buckles, drawstrings
  on tracksuit bottoms, boot soles, toes and laces; zips, buttons, collars, cuffs, chest and sleeve patches; pouch flaps
  and buckles on rigs and plate carriers; two-part knee pads; headset cups and a mic on helmets; a framed Altyn visor;
  a sharper skull mask and gas mask.
- Every outfit option keeps its name, so wardrobe looks and saved operators still work. Each part fits inside the box
  the old one had (details sit in shallow insets): `tools/check_character_bounds.py` checks it against git, and the
  smoke test's hitbox fit still matches. About 1,150 triangles per character at most (was ~480).
- `tools/character_sheet.gd` renders a row of outfits for each character (before/after pictures).

## 0.34.0 (Lively hideout)
The hideout felt dead (owner: "it does feel kinda dead"); he picked all six ideas. Everything here is looks only:
nothing collides, nothing is sent online, the server and headless runs build none of it.
- **The war upstairs**: every 2-4 minutes a shell lands far above (owner: "rare and tied to things"). Grit trickles
  off the roof around you, the hanging lamps swing, the lights dip and stutter and the view jolts a little
  (`scripts/hideout_war.gd`; where the roof is comes from `assets/hideout/roof.res`, baked by
  `tools/hideout_roof_bake.gd`: re-run it after `make_hideout.py` changes the cave).
- **Small things, each heard only near it**: a dripping tap in the washroom, water pipes that knock, the generator's
  fan turning with exhaust and a chug, a rat running under the washroom trough (`scripts/hideout_life.gd`).
- **The crew**: other PMCs living there: one asleep in a bunk (snoring), a cook at the stove, two playing cards in the
  mess, a mechanic at the generator (wrench sounds), one with a coffee by the range. They look round at you as you
  come close (`scripts/hideout_crew.gd`).
- **Traders behind their counters** in the owner's picked looks (Ponta: Old soldier, Big Don: Fixer, Supreme:
  Jeweller, Ming: Showman, Medic: Old doc), each busy with something and nodding when you walk up. Traders and crew
  use their own cleaner model, `assets/models/characters/trader.glb` (32 px a metre, flat clean colours, faces,
  hands, belts, boots), built by `make_character.py`'s `build_trader`; designs in `scripts/trader_looks.gd`, picture
  sheet from `tools/trader_sheet.gd`. Players', scavs' and raiders' models are unchanged.
- **The hideout cat**: a ginger tabby that lives by the stove. It wanders the quarters, sits and washes, loafs,
  naps by the fire and sometimes comes over to you; walk up and press USE to pet it and it purrs
  (`scripts/hideout_cat.gd`). Name to come from the owner.
- **The trophy shelf** beside the STATS board fills up as you play, only from what the profile already keeps: Bon's
  mask (Big Game), a token from each trader past level 1, medals for 1/10/25/50/100 extracts, a cash pile, a jar of
  casings for your raids, a gold wrench for a maxed workbench, folders for finished jobs. Look at one to see what
  it's for (`scripts/hideout_trophies.gd`).
- **Your corner** (owner picked "your corner, unlocked decor"): the bottom bunk at the end of the quarters is yours.
  USE there to pick a poster, flag, rug, lamp, plant and blanket; the first of each is free, the rest unlock with
  milestones (raids, extracts, money made, jobs, trader levels, killing Bon), nothing to buy. Saved with your
  profile like your look, so the same corner in PvE and PvP (`scripts/decor.gd`, `scripts/hideout_decor.gd`,
  `scripts/decor_picker.gd`).
- New sounds (all added, none changed): shell_far, grit, drip1/2, pipe_knock, generator, rat, snore, wrench, purr, meow
  (`tools/make_sounds.py` `main_lively`).
- Tools: `tools/hideout_life_view.gd`, `tools/hideout_cat_view.gd`, `tools/hideout_trophy_view.gd`,
  `tools/hideout_decor_view.gd` take screenshots.

## 0.33.9 (The war table's map, on the branch)
- **Pick your raid on a big map** (owner: "when they open the war table there will be a huge map where they can
  select the map"): the MAP button opens a full-screen chart of the region with a marker for each map
  (`scripts/map_select.gd`); tap one to pick it, with its raid length, player count and boss beside it. Solo and
  PvP alike; in a party the leader picks, out of the queue, and members see the leader's choice.
- **START RAID says which map you're on** ("START RAID: RIPTIDE"), and so does the queue text.

## 0.33.8 (Riptide online, on the branch)
- **The server can run a raid on either map** (owner: "do 2"). Each raid has a map (`Matchmaker` raid `map`, an index
  into `RaidMap.MAPS`); the server points `RaidMap.scene_path` at it just before it builds that raid's copy, and
  tells the players, whose games load the same map. Riptide raids run 15 minutes online too (`map_times`).
- **Picking the map in PvP**: the MAP button now shows online as well. The party's leader picks, out of the queue;
  each map has its own queue and countdown (a raid needs two players waiting for the same map).
- **The sub bay's power switch is the server's** (`RaidWorld.throw_switch`): a player must be standing at it; it then
  comes on for the whole raid, the server's scavs hear the alarm, and the server only takes a sub bay extract once
  it's on. Someone reconnecting hears about switches already thrown.
- Swimming needed nothing: it's slower than walking, well inside the server's movement allowance.
- Not measured yet: how much memory a Riptide raid takes on the live server (`MAX_RAIDS` was sized on Frontlines).

## 0.33.7 (Riptide: the quay edge, the stern door, more ways below, on the branch)
- **The quay edge isn't one line of containers** (owner: "one dimensional"): each piece of cover along it is now one
  of eight kinds in a mixed order (`quay_cover`): containers (some doubled), blast walls with a blown-out notch,
  stepped crate stacks, watchman's huts you can go in, pipe piles, a wrecked lorry cab and its load, broken concrete
  slabs, cable drums and barriers.
- **The flickering stripe down the middle of the port is gone**: it was the seam between the ground's two halves at
  z 0; the ground is one piece across now.
- **The stern door sits at the barge's height** (owner: a hole in the hull under the water with a ramp in it): the hull
  is shut below the waterline, the ramp stays inside and a bridge plate crosses to the barge.
- **Four more ways down a floor** (owner: one side of the ship had no way in): a ramp through the deck into the
  hold's sea-side passage aft and another into the port-side passage forward (`COMPANIONS`), and a hull door off the
  launch and off the tug onto a landing with a ramp down (`BOAT_DOORS`). The AI can walk all of them.

## 0.33.6 (Riptide: swimming, on the branch)
- **You can swim** (owner: "swim slowly to a ladder"). Riptide's sea is deep water (`scripts/swim_zone.gd`,
  `Player._update_swim`): fall or jump in and you float with your head out and paddle at 1.6 m/s (walking is 3.1).
  No sprint, jump, crouch, gun, meds or looting while you swim, and the drop into the water doesn't hurt. Players
  only: the AI never goes in, but it sees and shoots swimmers as usual.
- **15 ladders out of the sea** (place `Water`): five up the quay (gaps cut in its parapet), the pier, the pontoon,
  the mole, three on the barges, the launch, the tug, the stern dinghy and the pilot cutter. A low sea wall rings
  the far water so nobody swims off the map. `tools/riptide_swim.gd` swims to every ladder and climbs out.
- Touch: nothing new to press (the stick swims, walking into a ladder grabs it).

## 0.33.5 (Riptide: the storm, on the branch)
- **Riptide is stormy** (owner OK'd): its own look, `assets/looks/storm.tres` (dark overcast sky, a weak cold sun,
  sea haze), picked by the map's `look` metadata; Frontlines keeps late afternoon. **Rain** (`scripts/rain.gd`, the
  map's `rain` metadata): streaks round the camera that stop under a roof, and a rain loop that drops low indoors
  (new sound, only added: `ambience/rain.wav`). Looks and sound only: never on the server, and the AI sees and
  hears as before.

## 0.33.4 (Riptide: Zero and his loot, on the branch)
- **Zero is his own boss** (`scenes/boss_zero.tscn`, on Bon's scene; a map's `boss` can name its `scene`). He fights
  like Bon (the AI is locked in) but carries the **Reaper** and wears **Assault Armor** and an **Assault Helmet**,
  and his guards are "Zero's Guard".
- **Zero's loot** (owner's list): **The Formula** (legendary, $100,000), the **Reaper** (epic rifle on Hound rounds,
  $30,000: damage 30 vs 28, 650 vs 600 rpm, a little less spread and kick, takes the Hound's parts), **Assault Armor**
  (0.5, $35,000), **Assault Helmet** (0.55, $25,000), **Raid Pack** (7x6, $18,000). Only off Zero: never in crates,
  crafts or traders. Icons are gray-box stand-ins (the Reaper uses the Hound's model for now).

## 0.33.3 (Riptide: 15-minute raids, the sub bay's power, on the branch)
- **Riptide raids last 15 minutes** (owner OK'd, 2026-11-09). A map can now tune its raid through `raid` metadata
  (`RaidMap.load_map`), like `spawner` tunes its AI. Frontlines stays at 10.
- **The sub bay needs power** (owner: "sub bay + alarm yes"): its extract stays shut (red) every raid until someone
  throws the power switch in the engine room (Hull B, by the stern, `scripts/map_switch.gd`). That opens it and sets
  off a klaxon over the switch and the sub bay for ~15 s, and every scav in earshot comes to look. It's never one of
  the random open extracts (`ExtractZone.needs_power`). New sounds (only added): `alarm.wav`, `power_on.wav`.
  Solo only for now, like Riptide itself; online it will need the server to throw it for everyone.

## 0.33.2 (Riptide: extracts and the moon pool, on the branch)
- **Extracts are harder to camp** (owner, 2026-11-09). The cove is a nook in tall rocks, the road-out gate is a
  walled truck bay with containers across the road in front, the boathouse has screens inside so neither its doors
  nor the water side look onto the zone, the bow pilot boat (now a cutter level with the pad) and the stern dinghy
  are covered. Every extract but the gate now has a spot inside that no outdoor spot can see (`tools/riptide_sight.gd`
  reports it); spots that can see into the zones from 8-150 m: cove 87 -> 1, gate 130 -> 11, boathouse 64 -> 35.
- **The way down to the lab is the moon pool now** (owner: "not a huge staircase, endlessly turning corners"): an
  open well through the whole ship, from the drill floor to the bottom of the hull, railed on every deck, then one lap
  of long ramps (each a different slope) round the walls of the trunk below, open to the middle so you see who's
  above and below; a side pod halfway; the riser (the drill pipe) down the middle with a catwalk out to it and a
  ladder down it, the fast and exposed way (until the lift is built). The trunk opens wide onto the dock. The old
  moon pool stairwell and the lift's placeholder ladder are gone; the drill floor is a ring round the well.

## 0.33.1 (Riptide v3: cover and a bigger port, on the branch)
- **The port is rebuilt** (owner, 2026-11-09: "too open, too small, more cover, tall buildings, no dying from across
  the map"). The quay now sits 60 m from the ship (was 120 m of open water) and the port behind it is 150 m deep: the
  cannery, fuel depot and lighthouse in the north, the container terminal (staggered stacks 1-3 high, a gantry crane),
  the harbor plaza with the six-floor **Harbor Tower** (two stairwells, closed roof) and the customs hall, the grain
  terminal (a 30 m silo bank, the headhouse), and the shipyard (an unfinished hull on the slipway, the fab shed).
  Transit sheds and a row of containers line the quay, so the ship can't see into the port.
- **Every way across has cover**: a shed on the pier, the breakwater got a wave wall, a signal hut and blocks, the
  barges carry cargo on alternating sides so the way across zigzags. New: the **grain gallery**, a covered walkway
  14 m up from the headhouse to a ship loader tower that steps down onto the deck, and the **pontoon** under it at the
  water (ladders at both ends, and up to the gallery halfway).
- **The ship's deck is broken up**: the **drill floor** (12 m up over the middle, the derrick on it, three ways up:
  two ramps and the moon pool stairs) roofs the midship and splits the deck; pipe racks and containers placed so no
  lane runs its length; cover on the forecastle.
- Measured with the new `tools/riptide_sight.gd`: open-air spots seen from far away (60-260 m) by 30+ others went from
  89% of the map to 9% (the port: 99% to 8%).

## 0.33.0 (Riptide, gray box: built on a branch, not released)
- (The 0.33.x numbers are the map branch's own; main went on to 0.34.0 meanwhile, so Riptide gets renumbered as its
  own phase when it is released.)
- **Map 2, RIPTIDE, as a gray box** (owner, 2026-11-09; plan in the "Map 2: the offshore lab" doc). The ship
  LEVIATHAN off THE LANDING, with SITE ZERO under it. Plain boxes only, to check the layout before any art.
  Generated by `tools/gen_riptide.py` -> `scenes/maps/riptide.tscn` (edit the script, never the scene).
- Four ways across (pier and gallery, breakwater to the bow, barge line to the stern ramp, sea-side boats with
  ladders), several ways up and down the ship (no single lift or stairwell), three ways into the lab, three into
  its core. 6 extracts (2 on the ship: bow pilot boat, stern; sub bay in the lab), 8 player spawns, 36 enemy spots.
- **Map picker** in the hideout (solo only: MAP button beside START RAID). PvP raids stay on Frontlines for now.
- New loot places for the ship and lab (existing items only). `tools/nav_bake.gd` bakes every map.
- Not built yet: swimming, the real lift, the sub bay power switch and alarm, Zero's loot and loadout, the storm
  look, 15-minute raids, online raids on Riptide, the AI on ladders.
## 0.32.3 (Pixel smoke)
- **The smoke over Frontlines' burning wrecks looks like smoke now** (owner: "less blocky and more like smoky", then "a
  bit too real, match the vibe of bloxov"; picked option D of four). The column was see-through cubes; each puff is now
  a flat pixel-art puff that always faces you, lighter on top and greyer below like the blocky clouds, drawn
  pixel-sharp and never turned so its pixels stay square. Same 80 puffs and one draw per column, but 2 triangles a
  puff instead of 12, plus one 16 x 16 picture (`assets/textures/smoke_puff.png`, from
  `art_source/scripts/make_smoke_puff.py`). Its shader is in the title screen's warm-up list. Embers and glow unchanged.
- `tools/smoke_view.gd` takes screenshots of a column (close, across town, from underneath).

## 0.32.2 (Fuller hands)
- **First-person hands are a bit fatter** (owner: "the hands in the first person model are too skinny"): thicker
  fingers (22 mm, were 17), palms, thumbs and wrists, and forearms and sleeves about a fifth wider. On every gun and
  on ladders (`make_hands.py`, `hands.glb`).

## 0.32.1 (Ladders, reworked)
- **Ladders got an overhaul** (owner: "ladder mechanics are ass and need to be overhauled"; the top was weird, they
  grabbed you when you didn't want them, a bit slow, felt dead). On Frontlines' ladders (the barn loft, the woods
  cabin) and every one to come (Riptide).
- **Getting on:** walk straight into one, or press E (your interact key) next to it (a **CLIMB** prompt shows; on phones the USE
  button). At the top, press it anywhere within a meter of the edge, or walk off the edge over the ladder, and
  you're swung round onto it facing it in one smooth move (it used to mean turning round, looking down and walking
  off). Walking past one at an angle, or falling or jumping past one, no longer snaps you onto it.
- **Getting off at the top:** one smooth climb up and over onto the floor, like a vault (it used to shove you).
  At the bottom you step off. Space lets go, pushed back off it, or off to the side holding A or D.
- **Climbing:** a little quicker, **2.8 m/s** (was 2.2), easing in and out instead of starting and stopping dead,
  held steady in the middle of the ladder. Hold **sprint** going down to slide (5 m/s). W still climbs the way you
  look (0.20.13). The view rocks gently with each pull.
- **Hands on the rungs:** both gloved hands grip the rungs and go hand over hand as you climb (in your character's
  gloves and sleeves, `scripts/climb_hands.gd`; new `climb_R`/`climb_L` in `make_hands.py`). The gun is slung out
  of view meanwhile. Other players see you climb too: facing the ladder, hands on the rungs, knees working (worked
  out from where you are, nothing new sent online).
- Tools: `tools/ladder_view.gd` (first-person screenshots on a ladder), `remote_view.gd only=climb`.

## 0.32.0 (Crafting)
- **The workbench works** (owner, 2026-11-09). Walk up to it in the hideout (or tap the new **CRAFT** tab on
  phones) and turn loot you bring home into gear. **Instant** (owner: no timers), with a selector (-, +, MAX) to make
  one or many at once. Parts come from your stash, never free-kit items; plain stacks are used before found-in-raid
  ones, so items a job wants go last. Crafted items are like bought ones: not found in raid.
- **No new items** (owner): every recipe uses and makes items already in the game. Level 1: bandages (2), medkit,
  energy drink, Hound / Wasp rounds (90), Mauler shells (30), Lancer rounds (20). Level 2 ($10,000 + 10 bolts,
  3 wires, 3 scrap): frag grenade, foregrip, suppressor, 4x scope. Heavy armor, the combat helmet and the large
  backpack stay loot-only (owner), so there's no level 3 for now. The list is in `docs/ITEMS.md` ("Crafting").
- **PvE and PvP have their own bench** (it's part of each stash). Online, the server checks every craft and bench
  upgrade (`Crafting.changes` in the hideout check): a craft without its parts, above the bench's level, or a free
  bench level is refused.
- Tests: new `crafting` section (parts taken, refused without parts / above the level / no room, free-kit parts
  ignored, found parts last, the screen's CRAFT, UPGRADE and selector), and the PvP hideout check crafts, upgrades
  and refuses faked crafts. The spent-case sound test no longer fails now and then (its 0.12 s gap is real time,
  so a shot just before it could skip the case).

## 0.31.15 (Trader jobs)
- **19 new quests, called jobs** (owner OK'd the list; Ming has none, owner). One-time side quests that pay money or
  gear but unlock nothing. They're open from the start, next to the level quests; each trader shows one job at a time
  and the next opens when it's done. Ponta 5 (Quiet Work, Long Shot, Gun Show, Powder Keg, Close Quarters), the
  Medic 3 (Restock, Pharmacy Run, Clean Record), The Big Don 5 (Fuel Run, Scrap Collector, Battery Life, Heavy
  Lifting, Long Haul), Supreme 6 (Pocket Change, Paper Trail, Trophy Shelf, Bank Job, Brotherhood Secrets, Below the
  Town Hall). Same rules as before: kills and extracts count once you're out, hand-ins take found-in-raid items, no
  quests for killing players. Names are placeholders.
- **New kinds of quest:** kills with a suppressor on, kills from 75 m or farther, grenade kills, searching something
  in a place (the Pharmacy, the bank vault, the bunker), extracting at a certain extract, and extracting raids in a
  row (dying or leaving starts it again). Online the server decides all of them from what it saw (its own count of a
  suppressor on you, where you and the AI were, which containers it let you open, the extract it accepted).
- **Reward items** (a 4x Scope, Medkits, a backpack...) go in your stash in the hideout; with no room they wait until
  there is. Online the server lets them in for free only for quests you've finished.
- Trader screens show "JOB x OF y" above the level quests; the quest board, records screen and pause-menu tracker
  list the jobs too.

## 0.31.14 (More sounds)
- **New sounds only** (owner: "do all of it", and none of it too loud, since you mostly want to hear other people
  and the AI). Nothing that was already in the game changed; 21 new files from `tools/make_sounds.py` (`main_more`),
  in the same synthesised style as the rest.
- **Armor and helmets:** a short clink on the plate when a hit is stopped (a touch louder on the helmet), and
  a crack with bits rattling when that hit wears it out. Only you hear your own.
- **Grenades** clunk as they land and bounce (heard 30 m, softer as they slow), so you hear one coming.
- **Downed and revived:** a body drop when you (or a teammate, heard where they are) go down, a cloth-and-bandage
  sound when a revive starts (on both sides), and a swish and a boot planting when you're back up.
- **The world's life:** crows caw now and then from the flock nearest you, the officer's flag flaps when you're
  close, cans and bottles clink when kicked, shot or bouncing (at most three a frame), hanging lamps creak when set
  swinging, curtains swish as someone pushes past. All looks-and-sound only, never on the server. (Bushes already
  rustled under your feet since 0.20.0.)
- **Spent cases** tink on a hard floor after you fire (softer on the ground, none in water; the Mauler's shells lower
  and softer). Yours only, at most one every 0.12 s.
- **Your body:** a soft breath when your stamina is low (a little louder when worn out), and a soft heartbeat under
  30% health. Owner asked these only if they fit the style: they're quiet, short and synthesised like the rest; easy
  to drop if they don't.
- **Repairs:** a wrench ratchet with the buy sound when a trader fixes your gear. **Keys:** a small snap on a key's
  last use.
- The new sounds roll their pitch on their own dice (`WorldSounds.rng`), so they don't shift the game's seeded rolls.
- Tests: an armor hit clinks and a wearing-out one cracks, a grenade clunks on landing, your case tinks on a wood
  floor, the heartbeat plays when badly hurt.

## 0.31.13 (Free camera: no scouting)
- **The free camera can't be used to scout** (owner: "make sure it's not exploitable"): it stays within 25 m of
  your character, stops at walls, doors, windows and the ground (sliding along them), and only goes where your
  character is still in sight, so no flying round a corner or in through a door to look for scavs or loot.
  (Online it stays off, as in 0.31.12; hide HUD is looks-only and gives nothing away.)
- Smoke test: the 25 m limit, a wall it can't pass, no moving out of sight.

## 0.31.12 (Recording tools)
- **Clips for videos** (owner): two new keys, both rebindable in OPTIONS (a new "Recording" group) and both in the
  raid's pause menu as buttons for touch screens:
  - **Hide HUD (F1):** everything off the screen but your first-person view, for clean footage. Works in any raid,
    solo or online, and while spectating a teammate. On touch, nothing is drawn but a faint pause button; every
    button still works where it was, and the pause menu's SHOW HUD brings them back.
  - **Free camera (F2, solo raids only):** fly round the raid. Move keys fly where you look, jump / crouch go
    straight up / down, sprint goes faster, the mouse wheel picks the speed (1 to 20 m/s), aim zooms in, and moves
    and turns ease in so clips come out smooth. **T** cycles slow motion, stopped time and back. Your character
    stays where you left them (shown as the body other players see, in your wardrobe outfit), takes no input and
    can still be shot. Touch: the stick flies, drag to look, UP / DOWN / SLOW buttons, CAM to come back.
    Online it's off: it would let you see round walls and corners (the Checkpoint rules).
- `tools/free_cam_view.gd` takes screenshots of it. Smoke test: the free camera flies while you stay put and can't
  shoot, touch looks turn it, slow motion / stop, and everything is put back after.

## 0.31.11 (Tutorial on phones)
- **The new-player tutorial runs on phones** (owner): the hideout walk no longer skips touch screens. Its steps
  name the on-screen controls (left thumb to move, drag to look, USE, MENU, FIRE, the range's pause button,
  < HIDEOUT) and switch between key and touch wording the moment the controls do (touch-screen laptops).
  SKIP TUTORIAL no longer starts a look drag when tapped.
- Raid tips: the search and movement tips have touch wording too (USE, BAG, JUMP, hold CROUCH to go prone).

## 0.31.10 (Sign in first)
- **PvP before signing in, the stash is covered** (owner): no moving, selling or buying with a stash that isn't
  yours yet, just "Sign in to use your PvP stash" and a SIGN IN button.

## 0.31.9 (Account button)
- **ACCOUNT / SIGN IN button next to the PvE/PvP switch** (PvP only, owner): opens the account page (sign out,
  download your data, delete) or the sign-in page, without going through the queue panel.

## 0.31.8 (One switch)
- **No separate ONLINE button** (owner): the PvE/PvP switch decides. In PvE, START RAID is a solo raid; in PvP,
  START RAID asks you to sign in, then opens the queue and party panel (and shows where you are in the queue).
  TAKE FREE KIT in PvP puts the kit on and opens the queue.

## 0.31.7 (Confirm password)
- **CREATE ACCOUNT has its own page** with a confirm-password box (owner); SET NEW PASSWORD asks twice too. Passwords
  that don't match are caught before anything is sent.

## 0.31.6 (fix: 0.31.5's checks)
- The server no longer prints an error each time it skips a player who dropped out of a raid (it failed the CI
  checks, so 0.31.5 never went out; 0.31.6 is 0.31.5 plus this).

## 0.31.5 (Stash update, step 4: reconnect, bans, your data)
- **2-minute reconnect in PvP** (owner, 2026-11-04): if your connection drops mid-raid, the server keeps your place
  (your body stays and can still be shot) and the game reconnects by itself and carries on where you are, with the
  same kit. Not back within 2 minutes, or killed meanwhile: the raid is lost, as before.
- **Bans** (24 hours, then 7 days, then for good, owner): an account the anti-cheat kicks twice in a day is banned;
  the owner can ban, unban or look up an account with `server/src/admin.js` (`heroku run`). Banned accounts can't
  sign in and are told until when.
- **DOWNLOAD MY PvP DATA** (ONLINE > PvP ACCOUNT): everything the database keeps about your account, as a file.
  The privacy pages say so; the store privacy form answers are drafted in `docs/STORE_PRIVACY_FORMS.md`.
- Smoke test: reconnecting carries on in the same raid; shot dead while away is lost; the data download; two kicks
  make a ban. Stash API tests: unban, find, the export never has a password or token.

## 0.31.4 (PvP for everyone, server-counted quests)
- **The PvE/PvP switch is on for everyone** (owner): plain bloxov.com has it, no `?pvp_stash` needed. PLAY / PvE
  stays your stash on this device; ONLINE switches to PvP, asks you to sign in or make an account, and opens your PvP
  stash (its own starter kit) and the queue.
- **PvP kill and extract quests are counted by the server** (owner: make what was still trusted server-side): the
  server counts each player's AI kills (and the gun) and moves the quests when they extract; the game can no longer
  report its own quest progress.

## 0.31.3 (Stash update, step 3: cheat-proof PvP hideout, sign-in flow, privacy)
- **The server checks every PvP hideout change** (`OnlineProfile.audit`): money, items, trader levels, repairs,
  stash rows and quests must add up to real buys and sells at the server's prices, starter kit stays unsellable, and
  found-in-raid marks can't be made up. A save that doesn't add up is refused and the hideout goes back to the
  server's copy.
- **Ming's boxes are opened on the server** in PvP.
- **ONLINE asks you to sign in**: pressing ONLINE switches to PvP, opens sign in / create account (or resumes a
  remembered session), then shows your PvP stash and the queue. New **PvP ACCOUNT** button on the online panel.
- **Privacy**: the in-game PRIVACY page and a new public page (`bloxov.com/privacy`, with a #delete section for the
  store forms) say what the PvP account keeps, how long, and how to delete it.
- Fix: the test run no longer crashes Godot as it quits (it failed the Windows CI check on 0.31.2).
- Smoke test: new `pvp_hideout` section (made-up money, items, levels, free repairs, found marks and quests are refused).

## 0.31.2 (Stash update, step 2: PvP accounts and the online stash)
- **PvP accounts** (still behind `?pvp_stash` until they go live): CREATE ACCOUNT (username + password, 10+
  characters; no email), SIGN IN, remember me (`SessionStore`), one session per account with **TAKE OVER HERE**, a
  one-time **recovery code** (shown once, "I saved it") and FORGOT PASSWORD?, SIGN OUT, and DELETE PvP ACCOUNT (type
  DELETE; 30-day grace, signing in cancels it). The PvE stash is never touched by any of it.
- **The Stash API** (`server/`, Node + Postgres): accounts, scrypt password hashes, hashed session tokens and
  recovery codes, lockout after 10 wrong passwords (15 min), bans (24 h, 7 days, for good), the 30-day delete and
  the 12-month inactive sweep, and the online profile with a revision check. Runs beside the game server on
  127.0.0.1 only when Heroku Postgres is attached (`server/start.sh`); its tests run in CI against a real Postgres
  (new job `stash_api`, the Heroku deploy waits for it).
- **The game server keeps the PvP stash** (`scripts/net_accounts.gd`, `OnlineProfile`): the signed-in player's
  profile lives on the server and is saved through the API after every change. As a raid starts the server **issues
  the kit** from the saved loadout (the game's own kit list no longer counts for PvP players) and saves the gear as
  at risk; dying or leaving saves the loss; extracting saves what came out, and coming out with more than the server
  counted is a strike. A raid lost to a server restart gives the gear back (owner, 2026-11-04).
- **PvP has no START NOW** (owner): PvP raids only come from the queue, with other players.
- Still on trust until the server runs the hideout (plan Phase 3): buys, sells and moves in the PvP hideout are sent
  as a whole profile and only checked for shape (real items, sane sizes). The server keeps its own raid stats.
- Smoke test: new `pvp_accounts` section (server + two players + an in-memory Stash API).

## 0.31.1 (PvP starter kit: 3 Stingers)
- The PvP starter stash has 3 Stingers, not 5 (owner): one worn, two in the stash. Still 3 Hounds and 250 Stinger
  rounds.

## 0.31.0 (Stash update, step 1: the PvE/PvP switch, hidden)
- **First step of the Stash update** (`docs/STASH_UPDATE_PLAN.md` Phase 1). Players see no change: the switch is
  hidden until PvP accounts go live. To try it, add `?pvp_stash` to the game's address (or `-- --pvp-stash` on
  desktop).
- **Two stashes.** `Profile.mode` is SOLO (the PvE stash: today's save on this device, unchanged format) or ONLINE
  (the PvP stash). `Profile.use_online` / `use_solo` swap them; saving while in PvP only writes the solo save's look
  and tutorial (account-wide), never PvP money or items.
- **The PvP starter stash** (`Profile.pvp_start_data`, plan §4.6): $50,000, 3 Hounds, 5 Stingers, a red dot, foregrip
  and extended mag per Hound, a suppressor, 360 Hound and 250 Stinger rounds, 5 bandages, 2 medkits, 3 energy drinks,
  a small backpack, and one ready kit worn (light armor, old helmet, medium backpack). For now PvP is a preview of it,
  never saved.
- **Hideout:** a `PvE · SOLO` / `PvP · ONLINE` button next to OPTIONS. START RAID and the free kit raid only from PvE,
  ONLINE only from PvP. Switching to PvP shows the sign-in panel (username, password, SIGN IN / CREATE ACCOUNT) with
  the "your current stash is now your PvE stash" message; it doesn't sign in yet.
- **Save backups are always the PvE stash**, even made or loaded while in PvP.
- New `SessionStore` (`scripts/session_store.gd`): the remember-me session for PvP sign-in, kept in
  `user://session.json` and localStorage. Not used yet.
- Smoke test: new `stash_modes` section.

## 0.30.9 (Server without graphics: 4 raids at once)
- **The online server now runs a stripped build with no graphics in it.** Godot's dedicated-server export (new
  preset "Server", *Strip Visuals*) swaps every model, texture and material for a placeholder (meshes keep their
  bounds), and the Dockerfile now builds that 10 MB pack and runs it instead of the whole project folder. The server
  never drew anything, so nothing about the game changes.
- Measured with real raids (six players and two minutes of AI each): idle server 202 -> 167 MB, one raid 399 -> 236 MB,
  three raids 549 -> 376 MB, four raids ~440 MB.
- **So the server takes 4 raids at once again** (`MAX_RAIDS` back to 4 from 0.30.5's 2) and still fits Heroku's
  512 MB Basic dyno with room to spare: up to ~24 people raiding at once.
- New CI check: `tools/server_pack_check.gd` exports the server pack and runs four busy raids inside it, failing on any
  error, so server code that would need a real model is caught before deploy.

## 0.30.8 (Smooth loading: everything is built behind a loading bar, not while you play)
- Owner: "people keep lagging when entering the game, in the hideout, and in raid... I want a way more clean
  experience loading on to the site, getting in to the hideout without any lag". Measured on a web build: the lag
  was the game building its graphics (shaders) while you were already playing. The title screen built them one a
  frame while you clicked round it (choppy for ~10-25 s on a first visit or after an update), the hideout's were
  built for the raid's sunlight, so the hideout built them all again as you walked in, and on LOW graphics the raid's
  were built for sun shadows LOW doesn't have.
- **The title screen opens with a loading bar** where PLAY and the buttons go, picking up from the web page's red
  bar ("GETTING READY", or "FIRST-TIME SETUP: GETTING THE GRAPHICS READY" the first time). Behind it the game builds
  the raid's and the hideout's shaders as fast as the machine allows (quick once the browser has built them before),
  then loads the hideout. Then the buttons fade in and the picture starts drifting: nothing is left to build. On a
  test web build the title had 14 hitches while its buttons were up before; now none.
- Each shader list is built under its own light: the raid's with the raid's look and the graphics setting's sun
  shadows, the hideout's underground with the hideout's own light (`Look.hideout_environment`, used by both).
- **Walking into the hideout** (from PLAY or back from a raid) fades in from the title picture once it's drawing
  smoothly, so its first frames' setup is hidden.
- **The raid's loading picture stays up until the raid draws smoothly** (12 frames in a row with no hitch, at least
  0.8 s as before, at most 8 s), instead of lifting after a fixed 0.8 s while the raid was still setting up.
- Tests: the title's buttons are up and the bar is gone once everything's built (headless), the hideout's light comes
  from one place, the loading covers lift within their limit.

## 0.30.7 (Player history)
- Owner asked for a history of how many people have been online, numbers only. With the `STATS_URL` setting on
  Heroku, the server now posts its counts (online, in the hideout, in raids, raids, version) every 5 minutes to a
  free Google Sheet (`tools/player_history.gs`, steps in `docs/PLAYER_HISTORY.md`). No names or addresses. Unset =
  nothing is sent. Nothing changes for players.

## 0.30.6 (Server: raids share the map's collision triangles)
- **Each online raid now uses ~10 MB less memory on the server.** Every raid kept its own copy of the map's solid
  triangles (`BoxMap.collision_faces`, ~909k corners, ~10 MB on Bloxov Frontlines) even though the collision shape
  itself was already shared (0.29.3). They now point at one copy kept with that shared shape. Nothing changes in game.
- Measured headless with real raid worlds: 3 raids 467 -> 443 MB (Godot static memory), 6 raids ~756 MB in all. Where
  the rest goes is in `docs/HOSTING_CAPACITY.md`.

## 0.30.5 (Server fits its dyno: two raids at once)
- **The online server now runs at most 2 raids at once (was 4).** Each raid is its own copy of the map on the server
  (~77 MB each on top of ~307 MB), so a 3rd raid would push Heroku's 512 MB Basic dyno over its memory limit and get
  the whole server restarted, dropping everyone. A 3rd group now waits in the queue until a raid ends. Measurements
  and the plan for more players (a VPS with several server processes) are in `docs/HOSTING_CAPACITY.md`.

## 0.30.3 (Sound 2.0: the ambience dips in a fight, and two sounds find their bus)
- **The ambience now ducks in a fight.** Any shot you can hear within **50 m** (your own, a scav's or another
  player's) takes the raid's wind, woods, water and room tone down **5 dB** for **4 s**, ramping over a quarter of a
  second. Someone else's footsteps within **8 m** add a shorter **-2.5 dB** dip on top, so they stand out over the wind.
  Rumbles keep their own level; the hideout's bunker beds do not duck.
- The timer is real seconds and runs from the player's own frame, so opening the menu pauses it, and it is cleared when
  you leave a raid.
- **The clock ticks and the hideout doors were on a bus that does not exist** (`SFX`), so they silently fell back to
  Master and ignored the MIX settings and the indoor echo. They now use `World`, like every other world sound. No bus
  was added (the layout still has Master, World, Voices, Ambience and UI).
- Tests: a near shot sets the duck and a far one does not; the duck reaches -5 dB and is back after ~4 s of simulated
  frames; a close enemy step dips it and a far one does not; clock ticks and hideout doors are on the World bus; there
  is no `SFX` bus.

## 0.30.2 (Hideout ambience: a steady underground bunker)
- The hideout's background sound was remade (owner: it sounded like the ocean). The three beds are now a **deep room
  rumble**, a **low ventilation rumble** and a **steady 50 Hz electrical hum**, all at the same quiet levels. The old
  surf-like swell, the vent hiss and the generator chug are gone.
- **All the random one-off noises are gone**: drips, pipe ticks, creaks, the far clank, vent breaths, falling dust and
  the occasional war rumble. The three beds are steady and of different lengths, so the loop still does not line up.
- Removed the nine unused one-off WAVs and their generator code.
- Next, planned in `docs/SOUND_2_PLAN.md`: 0.30.3, the ambience ducking in a fight and the two sounds on a nonexistent
  `SFX` bus.

## 0.30.1 (Sound 2.0: through a wall, a floor, or round the doorway)
- Sound 2.0, step 2: **through-the-floor** and **behind-you** versions of every gun's shot (10 new files in
  `audio/guns/`), made from that gun's own file. The floor one is a low thud with no crack; the behind one takes about
  4 dB off above 4 kHz. They are -2 dB and -1.5 dB against the base, as planned.
- **What is in the way is now known**, not just "something": `Hearing.block_of()` tells a wall, a floor/ceiling, a shut
  door and a whole window pane apart (doors and panes used to be acoustically invisible to the old single ray), and a
  five-ray fan finds the **opening** sound comes round.
- A shot through an opening uses the normal distance version, 3 dB down and 20 ms late; a wall/door/whole pane uses the
  far version (the room version indoors) with today's -5 dB. A shot from behind you, up close outdoors, is a little
  duller.
- **Gunshots are no longer muffled twice**: the muffle is baked into the variant file, so desktop and web hear the same
  thing (`Hearing.RUNTIME_MUFFLE` keeps the old filter one line away for an A/B). Footsteps and impacts still use the
  runtime filter for now.
- Tests: the new gap check and the older lost-close AI check now build their walls between the actual positions (and
  the box checks use a fixed probe camera), so neither flakes.
- Next, planned in `docs/SOUND_2_PLAN.md`: the ambience ducking in a fight, and the two sounds on a nonexistent `SFX`
  bus.

## 0.30.0 (Sound 2.0: the same shot near, far and indoors)
- Owner's Sound 2.0 brief, first step: each gun's shot has a **mid**, **far**, **indoor** and **indoor-far** version,
  made from that gun's own file by `tools/make_sound_variants.py`. No new recordings and nothing replaced: up close
  it is still today's sound, untouched. The variants are RMS-matched to it, so the existing distance attenuation still
  decides loudness instead of quietening a shot twice.
- **The Stinger has its own shot** (it played the Hound's file until now), so every gun is distinguishable by ear.
- Baked into the files, not filtered at runtime: the web build skips bus effects, so the room tail and the distance
  colour are in the WAVs and desktop and web hear the same thing (owner's call).
- A shot picks its version once, when it is fired, so nothing changes mid-flight: your own shot is the indoor one under
  a roof, and shots from AI or other players use the distance to your ear (mid past 20 m, far past 50 m).
- Next, planned in `docs/SOUND_2_PLAN.md`: through-the-floor and behind variants, sound through openings, and the
  ambience ducking in a fight.

## 0.29.15 (Housekeeping: the AI editor plugin)
- `addons/godot_ai_bridge/` (the local editor plugin that lets an AI drive Godot over a WebSocket) is ignored by git
  in `.gitignore` instead of only in this machine's `.git/info/exclude`. It is editor tooling, not part of the game,
  it has no licence file to redistribute, and it opens a local server; a fresh clone or a reset can no longer bring
  it back as an untracked folder. Reinstall it on a new machine when it is needed.

## 0.29.14 (Moving parts on the game's clock)
- Fix: the moving parts (clock pendulums, weathervanes, the porch swing, crane hooks) ran on the wall clock while the
  game's own time stopped behind the pause menu, so they jumped to a new position when you closed the menu. They now
  run on the game's clock like everything else.
- The smoke test's pendulum check sampled a fixed number of frames instead of real time; because the test runs faster
  than real time it caught the pendulum at the bottom of its swing and failed at random (seen while re-checking 0.29.13).
  It passes every run now.

## 0.29.13 (Housekeeping)
- `brag-output/` (the local capture/recording scratch folder: reels, screenshots, temp userdata) is ignored by git
  instead of showing up as untracked.

## 0.29.12 (Sharp loading screen)
- Owner: the loading screen's text looked low quality. The web page showed the poster with its lettering baked in,
  shrunk to the boot splash's 1280 px and then stretched back up by the browser, so it went soft twice. The page now
  shows the full-size poster with the lettering painted out (`web/brand/splash.jpg`, a smaller download than before)
  and lays BLOXOV, the red bar, NO MAN'S LAND and the gold line over it as a vector picture
  (`web/brand/splash_text.svg`), so the text stays pixel-sharp at any window size and on high-DPI screens. Same
  layout and look; made by `tools/make_web_branding.py --splash`, swapped in by `tools/web_seo.py`.
- The loading bar sits just under the gold line instead of over it on wide windows.

## 0.29.11 (Touch: walking and looking at once no longer jumps)
- Owner, on a phone: walking with the stick while dragging to look made the view freak out. The browser build works
  out each finger's movement against the wrong finger when two are down (Godot 4.7's web touch code keeps the last
  positions by order in the event, not by finger), so the look finger's moves were measured from the stick thumb.
  The touch controls (raid and hideout) now track each finger's last position themselves, and a single jump bigger
  than a quarter of the screen is ignored.

## 0.29.10 (Touch controls: the hideout, and a bigger HUD on phones)
Owner: "finish mobile for now". The two things 0.29.9 left:
- Walking round the hideout by touch (`scripts/hideout_touch.gd`): the same stick and look drag as the raid, JUMP
  and CROUCH (hold = prone), and the hideout's own USE and MENU buttons (they read just "USE" / "MENU" with touch).
  Phones now start in the walkable hideout like computers do (they used to open straight on the menu, which can't be
  closed there any more); the menu's phone tabs stay as a shortcut. Darts get a THROW button (hold to wind up, let
  go to throw); the shooting range uses the raid's touch controls (its pause button brings back the gun picker).
- On small phone screens the hotbar, health and ammo are drawn bigger (by the same amount as the touch buttons),
  each growing from its own corner. Computers and big screens are unchanged.
- The new-player tutorial still skips phones (its steps talk about the mouse and keys; rewording it for touch is
  its own job).
- Checked: smoke test (the hideout section walks and turns by touch), and a phone-sized web export in Chromium:
  the hideout walk, turning, MENU, and the bigger raid HUD.

## 0.29.9 (Touch controls)
Owner: build the mobile controls now, so they're ready (and work on touch screens in the browser). Follows the
mobile plan the owner OK'd: every feature kept, buttons merged. Mouse and keyboard play doesn't change at all.
- On phones the touch controls are always on. On a computer they turn on the first time the screen is touched and
  off again with a mouse click or a key (touch-screen laptops work either way). `scripts/touch_controls.gd`,
  settings and on/off state in `scripts/touch_input.gd`.
- Left thumb: a stick that appears where you put it down; push it past the edge going forward to sprint.
  Right thumb: drag anywhere to look (holding FIRE looks too, so you can aim while shooting).
- Six fight buttons: FIRE (hold; also aims down sights while held, can be turned off), AIM (tap on/off, CANCEL
  while a heal can be stopped), RELOAD, JUMP (vaults, climbs and lets go of ladders where it can), CROUCH (tap;
  hold = prone), ITEM (a quick wheel of every med, drink and grenade you carry, plus the knife).
- Only when they apply: USE (hold to search, open, unlock or revive) and LEAN left/right (next to cover by
  default; "always" or "off" in the pause menu). The hotbar slots take taps too: guns, meds, quick item, knife.
- Top edge: pause, BAG (inventory) and MAP (the full map, which shows the extracts).
- Pause menu (touch only): "Aim while holding FIRE", lean buttons, and TOUCH LAYOUT: drag any button to move it,
  make it bigger or smaller, or hide it; saved with the settings. On small phone screens the buttons are drawn
  bigger so they stay a comfortable thumb size.
- Prompts and raid tips name the touch buttons instead of keys while touch is on ("USE", "BAG").
- Checked: smoke test section `touch`, and a real web export in Chromium with a phone's touch screen and a
  touch laptop (walk, look with a second finger while walking, fire, pause). Screenshots: `tools/touch_view.gd`.
- Not yet: the hideout walk still opens straight on the menu on phones (moving round the hideout by touch is next),
  and the rest of the HUD (hotbar, health, ammo) isn't scaled up for small phones yet.

## 0.29.8 (Trees built while you're in the hideout)
Owner, after the loading fixes: "if we can build the trees faster then yeah do that". The raid no longer builds the
map's 8,089 trees while it loads (~1.3-1.9 s natively, more on the web): the hideout builds them a few milliseconds
each frame while you're there (`scripts/tree_prebuild.gd`, ~8 s of hideout time natively), and the raid only puts
them in place (~7 ms). Leave sooner and the raid finishes the rest; later raids in the same session reuse them.
- The map's tree list is now its own small file, `scenes/maps/old_bloxov_trees.tres`, written by the generator
  beside the map (the hideout reads it without loading the whole map).
- The exact same trees: checked vertex by vertex against 0.29.2's (`tools/tree_probe.gd` builds them both ways).

## 0.29.7 (The Big Don)
Owner: the supplies trader goes by "THE BIG DON" now. His trader screen title, the "SELL TO" header, the quest
board and quest tracker, and messages (bought, sold, repaired, level up) say "The Big Don". Short trader tabs,
buttons and lists keep "BIG DON" so they still fit on phones. `Traders.title(id)` gives the long name (a trader's
`"title"`, else its `"name"`).

## 0.29.6 (Updates download only what changed)
Owner: loading is slow, first of all the first load. Every update made every player download the whole game again
(~107 MB, ~60 MB compressed): the game data was one big pack renamed each update, and GitHub Pages gives every file
a new version tag on every deploy, so even the unchanged engine file was downloaded again after ten minutes.
- The web build's data is now split (`tools/split_pck.py`, run by `cache_bust.py`): a small main pack (scripts,
  scenes, the map: ~8 MB) and nine content packs for the big art (buildings, outdoor pieces, far views, the rest),
  each named by what's in it. `scripts/web_packs.gd` (the first autoload) mounts them before anything loads.
- The page keeps the engine and every pack in the browser's Cache Storage under its content hash. A return visit
  downloads nothing; an update downloads only what changed, usually just the main pack. A changed building model
  re-downloads only its quarter of the buildings. If the browser can't store them (private window, no space), the
  game downloads as before.
- Checked in Chromium on an exported build: first visit downloads everything, a reload downloads nothing, a new
  version downloads only the 8 MB main pack, and the hideout and the raid load and draw normally.
- Desktop and the server are unchanged (one pack as before).

## 0.29.5 (First raid loads faster: shaders built early)
- Owner: "i just want the first time you load into raid not to take so long, it took like 30 seconds first time".
  A browser builds each shader the first time something using it is drawn and keeps it for next time; after the
  Godot 4.7 update nothing was kept, so the first raid built ~390 shaders while it loaded (the second raid was fast).
- Now the game builds the raid's and the hideout's shaders while you're on the title screen and walking round the
  hideout, one stand-in a frame in a tiny hidden view with the raid's light and look (`scripts/shader_warm.gd`).
  Measured in a browser: the first raid now meets 46 new shaders instead of 390. The list comes from
  `tools/gen_shader_warm.gd` (re-run it after adding materials or new kinds of things to the raid or hideout).
- Until a raid has loaded once on this Godot version, the loading screen says "FIRST-TIME SETUP: GETTING THE
  GRAPHICS READY", so a long first load doesn't look stuck (remembered in the browser, web only).
## 0.29.4 (No more reloading on a slow first load)
Found while measuring a real web build for the loading fixes: on a slow load the page reloaded itself right after
the hideout appeared, back to the title screen, and could do it again and again. The one-tab check (TabLock, 0.17.5)
gives the browser 1.5 s to grant this tab the game; loading the hideout keeps the page busy longer than that, so the
timer and the browser's answer both ran late, the timer first, and the only open tab decided another tab had the
game and reloaded. Now the timer asks the browser whether this tab's request is really still waiting before calling
it blocked. A second tab still waits behind the notice as before.

## 0.29.3 (Faster raid loading, part 1)
Owner: "everything is really slow ... loading into raid". The first of a few loading fixes (the shader side is being
done separately). Looks and gameplay are unchanged.
- The map's trees (8,089 of them) are built when a raid loads. That now takes about half as long: the meshes are
  built straight into arrays with four corners a quad, not through a SurfaceTool with six. The exact same trees
  (checked vertex by vertex with `tools/tree_probe.gd`). Measured 2.8 s -> 1.3 s natively; the web is slower, so it
  saves more there.
- The enemy navigation is baked ahead instead of at the start of every raid (~1.3 s, on the server too):
  `tools/nav_bake.gd` saves it in `assets/nav/` under a fingerprint of the map's geometry, and a raid whose geometry
  matches loads it (~0.2 s). A map changed without re-baking just bakes at the start as before; the smoke test
  says so.
- Raids running the same map at once (the server) share the map's triangle collision shape instead of each building
  its own (~0.5 s, which stalled every raid on the server while a new one started).
- Raid scene setup measured 6.2 s -> 2.4 s (xvfb, warm shaders). New measuring tools: `tools/load_probe.gd` (each load
  step), `ready_probe.gd` (slowest nodes), `spike_probe.gd` (slow frames walking the map), `shader_probe.gd`
  (distinct shaders a scene uses).

## 0.29.2 (Bombed roofs look bombed)
Owner, playing 0.29.0: from inside Old House 7 "the roof is broken, you can see through it". Not a bug: the house's south
half has had its roof blown in since the World art update, but from the rooms that still have a roof it ended in a clean
line at the ridge and read as missing roof. The owner picked "make the damage read clearer": along every torn ridge of
the old houses (1, 7 and 8) the blown-off slope's rafters now hang snapped off the ridge beam with battens dangling, and
boards, slates and plaster lie along that side of the caved rooms. Looks only, no collision or gameplay change
(`dress_old_house` / `caved_old_house` in make_building.py; models and far views rebuilt).

## 0.29.1 (Fewer AI join a fight)
Owner, after 0.28.12: "change it to like at most 4 AI from elsewhere, still seems too much". One fight now pulls in at
most 4 AI from elsewhere (was 6); the 45 s quiet reset and everything else stay. `FightBudget.BUDGET`.

## 0.29.0 (Engine update: Godot 4.7)
- The game moves from Godot 4.5.1 to Godot 4.7.2, the newest stable version (owner: being outdated would hurt later
  work). Built and checked on its own branch first: every test section passes on both versions with the same
  results, and screenshots of the map, indoors, first-person hands and the inventory match the old ones.
- Godot 4.7 now builds distance versions (LODs) of the big building meshes, which 4.5 couldn't, so far-off buildings
  draw fewer triangles. The web download is about 7 MB bigger for it.
- Fixed (was in 4.5.1 too, desktop only, never on the web): leaving the hideout within a second or two of entering it
  (START RAID straight away, or quitting) could freeze the game. The map now warms up with Godot's own background
  loader, which never makes the game wait on it.
- CI, the server image (Dockerfile) and the docs use Godot 4.7.2.

## 0.28.12 (Fights stop flooding)
Owner: a friend fighting scavs and raiders in a house near the church had AI "flooding in all across town"; fights
drawing others in is good, but there needs to be a limit. The old cap (at most 4 heading over at once) only counted AI
while they walked over, so once they arrived the next 4 set off, and each arrival called for help again, chaining
outward. Now each fight (a spot, 50 m round) pulls in at most 6 AI from elsewhere in total, whether they heard the
shots, were called over or saw a buddy drop; any more go on alert where they are, looking toward it. After 45 s with no
gunfire there the fight is forgotten and can draw 6 again (owner picked 6 and 45 s). AI that see you still fight you.
Numbers in `scripts/fight_budget.gd` (`BUDGET`, `QUIET_RESET`, `RADIUS`). Smoke test checks it.

## 0.28.11 (Station beam fixed)
Owner: in the train station's waiting room "theres a wood beam near the door from the explosion, its hitbox is really
off blocking you from going through the door properly".
- Fallen beams and roof slabs that lie tilted now block only where they're drawn. Their block used to be as long as
  the whole piece stood upright, so the beam leaning down from the waiting room's ceiling stuck out right into the
  doorway to the booking hall. Now only the low stretch of a tilted piece (lower than your head) blocks you, over the
  floor it actually covers; you walk under the high end. The doorway is clear.
- Same fix everywhere else on the map with tilted wreckage (caved rooms in other buildings, the station's fallen
  slabs and the platform's wrecked canopy): their blocks now match the drawing. Shots, eyes and the AI are unchanged
  (these blocks only ever stopped players).

## 0.28.10 (Leaves come off the trees)
Owner: the falling leaves "look really bad and show up way too often ... make them look more like leaves ... and make
sure they actually come down from trees".
- No more leaves blowing past out of nowhere wherever you are outside. Now and then (one every 4 to 10 seconds) a leaf
  comes loose from a leafy tree within 30 m of you (broadleaf and birch; pines and dead trees don't drop any) and
  flutters down: a little pointed leaf with a stalk, in autumn browns, yellows and a faded green, swinging side to side
  and rocking as it falls, then lying on the ground a few seconds. Away from the trees, none. Paper in town is as
  before. Looks only, never on the server (`scripts/drift.gd`).

## 0.28.9 (Fun room film)
- Owner: "make the projector in the fun room the same as the tv". The movie room's screen shows the TV's changing
  picture now (`scripts/hideout_life.gd`), in place of four painted boxes. The TV's picture was upside down (sky at the
  bottom): fixed too. Looks only.

## 0.28.8 (Hideout: a real stove, curtains that part, signs that hang and swing)
- The mess's stove (owner: the drum "just looks bad") is now a cast-iron pot-belly stove on legs: a door with a grate
  the fire flickers behind, a glowing ash door, a hob with the steaming pot and a kettle, a flue with a damper up into
  the rock, a bucket of ash with a poker and a pile of split logs.
- Curtains and washing (owner: "it should move out of the way when u walk into it", "still one flat color"): they part
  to both sides round you now instead of only bulging, and they're woven fabric with folds, a hem, rings at the rail and
  grime at the bottom.
- The trader signs (owner: "arent even attached properly", "they should like move if u run into them too like sway
  abit"): their cables run up to the tunnel's roof, clipped to the tin; the signs sway a little all the time, nod when
  you walk under, swing when you jump into them, and shots and blasts knock them (`scripts/hanging_signs.gd`). They
  hang 15 cm lower so a jump reaches them. Looks only.
- Fix: the moving parts added in 0.28.0 (weathervane, clock pendulums, porch swing, crane hooks) were missing their
  import settings in the repo, so the live build may have drawn them in the wrong colours. Their settings are in now.

## 0.28.7 (Walk through the crops)
- Owner: "for the farm field, make it like bushes, we can walk through it, slows down movement ... also make that
  physics moving out of the way too". The five crop strips (wheat, maize, sunflowers) are walk-through now: you move
  slower in them, the AI can't see you through them, and the stalks part round whoever walks through, like the
  bushes. Like bushes they no longer stop bullets (they were solid waist-high cover before).
- The solid-looking block under the stalks is gone and the stalks are denser, so walking in doesn't clip through it.

## 0.28.6 (Farm hitboxes: barn stalls and the silo)
- Owner: "inside the barn the little stables that are opened are closed ... lowkey check whole farm". Each stall's gate
  is drawn swung open into the aisle, but an invisible wall closed the stall's whole front and the gate itself had no
  hitbox. Now the gate stops you where it's drawn and the open part of the stall is open, so you can walk into the stalls.
- The silo's hitbox was two crossed squares, whose eight corners stuck about a metre out of the round wall as
  invisible walls. It's a true octagon just inside the drawn silo now.
- Checked the rest of the farm (fences, farmhouse, machine shed, hay, crop rows, both tractors) against what's drawn:
  nothing else was off.

## 0.28.5 (Hideout: texture and life)
Owner: "things to sit on, lights, etc are just so bland we need to give it more texture and life in the hideout too".
- The cave's furniture had flat colours. Now: crates are painted planks with nails, chips and a steel-clasped lid band;
  the mess benches are worn wooden slats; tables, worktops and the war table's door are scratched sheet steel with
  rivets; mattresses are striped ticking with buttons, pillows striped cream; the couch is canvas and worn upholstery;
  duffels and bags are stitched canvas; pipes, drums, rails and scaffold are rusty black iron. Same colours as before,
  now with a surface (no extra materials: it's all one picture).
- Lamps: every bulb sits in a black socket; the tunnels' bulbs have wire cages; the lamps over the war table have green
  enamel shades; the work lamps have a guard over the glass, a handle and a cable.
- A little life (looks only, never on the server, `scripts/hideout_life.gd`): steam off the stove's pot and its fire
  flickering through the vents, dust drifting in the light over the war table, and the TV shows a changing picture
  instead of one blue glow.
## 0.28.4 (Sign backs read the right way round)
- Owner: "need to make sure back of signs are flipped". The Last Stop Motel's road sign, its NO VACANCY board and the
  OFFICE blade sign over the motel office read backwards from behind. Their back faces mirrored the picture on top
  of a mapping that already reads right from either side; both sides now read normally.
- Checked every other sign on the map and in the hideout: the rest were already right (one-sided, or two-sided like
  the station's BLOXOV board and departures board, which were fine).

## 0.28.3 (Hideout: behind the pillars, crouch and prone)
- Owner: "the stone pillars in the corner, i wanna make sure we can get behind them ... just for fun roaming around".
  The two corner rock pillars stood wedged against the tunnel mouths and a sandbag ring. They now stand a little
  further into the cave, and the sandbags behind the far one are gone, so you can walk all the way round both.
- Owner: "allow proning and crouching in the hideout". The raid's keys, speeds and heights: crouch and prone toggle,
  crouching from prone gets you to a crouch, jump stands you up, no sprinting while low, quieter steps crouched and
  none crawling. You can't stand up under something low. Sitting down or stepping up to the darts straightens you up.
- Roadmap: visiting friends' hideouts and hideout customizing are noted as later updates (owner: "add them on to the
  roadmap and we can deal with them when its the right time").

## 0.28.2 (Main screen lettering fixed)
- The 0.27.2 main screen's lettering looked off (owner: "the text looks off and everything"): NO MAN'S LAND and the
  gold line were game text drawn at an odd scale, so their pixels came out uneven on the web, spaced too wide, and the
  gold line ran nearly edge to edge.
- The name, red bar, NO MAN'S LAND and gold line are now one picture lettered like the poster
  (`assets/textures/title_text.png`, made by `tools/make_web_branding.py`), shown at the screen's size: even pixels on
  every screen, tighter spacing, the poster's proportions, and a little more room above PLAY.

## 0.28.1 (No more jams)
Owner: jams "take away from the arcade style of bloxov"; picked "a bit less accurate" instead.
- Worn guns never jam now. Instead a worn gun spreads more, growing with wear up to 20% more when worn out. It
  always fires. The inventory shows it ("Condition 40% (+12% spread)"). Wear per shot and repairs are unchanged.
- The trader screen's note says the repair list includes what you wear.

## 0.28.0 (The world comes alive)
A new update (owner: "anything that should have some sort of animation/life we need to give it", and it should be its
own update). Everything here is looks only: hitboxes, shots, the AI and how the game plays don't change, nothing is
sent online and the game server draws none of it. It's cheap on phones: the wind is in shaders, the moving parts are
a handful of small models.
- **Weathervane:** the rooster on the farmhouse roof turns with the wind, wandering slowly and twitching in gusts.
- **Clocks:** the grandfather clock's pendulum swings again (it used to be stopped), a rod and a bob behind the glass,
  and so does the bell tower clock's. Close up you hear it tick and tock (a new sound; no sound was replaced).
- **Porch swing:** the swing on the brick house's porch sways on its chains.
- **Cranes:** the junkyard crane's magnet and the car on it, and the depot's hand crane and its crate, sway a little.
- **Wind:** power lines swing gently between the poles (most in the middle), tent canvas ripples, and the camo nets
  lift and ripple, least where they're tied to their poles.
- **Wrecks:** the four burning wrecks that smoke now glow at the bottom and throw up embers.
- **Crows:** small flocks circle high over the farm's field, the churchyard and the junkyard, flapping and gliding.
- **Blowing leaves and paper:** a few dead leaves tumble along the wind wherever you are outside, with scraps of paper
  in town; they stop while you're under a roof.
- How it's built: make_building.py takes moving parts out of a building's model into their own small models
  (`assets/models/movers/`, "movers" in `<name>_solids.json`, drawn by `scripts/movers.gd`); swaying outdoor faces are a
  second atlas material (`kit_sway`, `assets/shaders/kit_sway.gdshader`); crows `scripts/birds.gd`, leaves and paper
  `scripts/drift.gd`. New shaders are drawn once at raid start so nothing stutters the first time you see them.

## 0.27.2 (Poster look)
- The owner's favourite picture (brag.jpg, now kept as `art_source/brag.jpg`) is the game's poster: owner, "use the
  brag.jpg for like our main screens like posters title screen etc, i like that picture a lot".
- Main screen laid out like it: the dusk town darkened warm, BLOXOV big in the middle with the red bar, NO MAN'S LAND
  and the gold "A BLOCKY FIRST-PERSON EXTRACTION SHOOTER" line, then PLAY with OPTIONS / PRIVACY / CREDITS in a row under
  it. Drawn live (not the picture itself) so it fits wide phones and narrow screens; the town still drifts behind it.
  OPTIONS, PRIVACY and CREDITS open in the middle, where the name was.
- bloxov.com's loading picture (while the game downloads) and the link preview Discord/Google show are now the
  poster itself (`tools/make_web_branding.py`). The icon/favicon is unchanged.

## 0.27.1 (The officer's flag waves)
- The Exion flag on the officer's house (the big house on the hill) waved about as much as a sheet of plywood (owner:
  "that flag should have like kinda a waving animation instead of being stiff"). It now ripples in the wind: waves
  run out from the pole and grow toward the torn end, with slow gusts, and it sags a little when the wind drops.
  Done in a shader (scripts/flags.gd, assets/shaders/flag.gdshader), so it costs about nothing on phones.
- Its torn edge was on the pole side; it's now the loose end, where a flag actually frays.
- Looks only: nothing about shooting, hitboxes or the AI changes, and the game server doesn't draw it.
- For later flags: make_building.py lists a flag's cloth in the building's `_solids.json` ("flags") instead of
  drawing it in the model, and the generator places it.

## 0.27.0 (Durability)
The Durability update. Owner picked trader repairs (no repair-kit items).
- Guns wear: each shot takes 1 point (Hound 1200, Stinger 800, Wasp 1500, Mauler 300, Lancer 250). Below 60% a
  trigger pull can jam, up to 5% a shot when worn out: a click, "JAMMED" on the ammo plate, and it clears itself in
  0.9 s (no extra button, so it works the same on phones). No round is lost.
- Armor and helmets wear again (the 0.14 code, switched on): Light Armor 60, Heavy Armor 120, Old Helmet 40, Combat
  Helmet 80. Each hit wears off the part it stops; worn gear stops less. A bar on the item shows what's left.
- Keys have uses: bunker key 3, bank vault key 5; the last use uses it up. Keys can't be repaired.
- Guns, armor and helmets found in a raid (crates, bodies) turn up worn, 40-100%. Bought ones are new. Your saved
  gear from before this update counts as new.
- Worn gear is worth less (as armor already was): 30% of its value when worn out.
- Repairs: Ponta fixes guns, Big Don armor and helmets, back to new. A REPAIR list sits above the SELL list on their
  screen (equipped gear included), and right-clicking a worn item in the hideout offers "Repair for $X". It costs 60%
  of the value the wear took off, which is exactly what repairing adds to its sell price, so repairing to sell never
  pays. The money counts as spent with that trader. Repairing never lowers an item's max (owner can change that).
- AI guns don't wear or jam (AI behaviour stays as it is).
- tools/economy_sim.gd prints repair costs per raid; smoke test checks wear, jams, key uses and repair prices.

## 0.26.1 (Hideout lights hung from the roof)
Owner: the lights in the middle of the hideout are "not even attached to the roof".
- The cluster of bulbs over the war table hung from a point in mid-air, 4 m under the rock. It now hangs from a steel
  ring on a cable that runs up into the crown.
- The lamps over the trader stalls, the armory bays and the mess tables stopped short of the tunnel arch; their cables
  now run all the way up to it (the bulbs stay at the same height, and still swing when knocked).
- The strings of bulbs across the hall end on the rock as it's actually shaped (they could stop up to a metre off a
  bump), with a steel eye at each end. Same for the fairy lights over the bunks (now wall to wall) and the string
  lights in the hangout and its loft (now fixed to the ceiling, they were 10 cm under it).

## 0.26.0 (Keybinds)
The Keybinds update (owner: its own small update before Steam). Owner on Ctrl: "on web build dont allow ctrl, cuz u
literally cant crouch and walk then".
- OPTIONS has a Controls list (main screen and the hideout menu): every action with the key it's on. Click one, press
  the new key or mouse button (mouse 4/5 and the middle button work too); Escape or clicking elsewhere cancels.
  RESET KEYS puts the defaults back. Saved with your settings, and a save backup carries them.
- Taking a key another action had swaps them, so nothing is ever left without a key ("Reload moved to G").
- In the browser Ctrl can't be bound: holding it while walking on W is Ctrl+W, which closes the tab, and a web page
  can't stop that. It will work in the Steam version. Also never: Escape, the Windows/Cmd key, the mouse wheel, F3
  and F4 (the game's own), and in the browser F11/F12. Checked in a web export: the game swallows every other key
  (F5, Ctrl+R and Tab don't reach the browser).
- Everything that shows a key follows your keys: the [F] prompt, the map and extract key caps, the hotbar slot
  numbers, the hideout's MENU/LEAVE buttons, the tutorial and raid tips, the inventory hint. Key caps fit any key
  (TAB, SPC, M4).
- Phones: no change (touch controls don't use keys; the list is hidden there).

## 0.25.38 (Quieter hideout ambience that doesn't loop)
- The hideout's background sound was too loud and you could hear it loop (owner). Its room tone was one 6-second
  clip on repeat; it's now three quiet layers (the still air, the vents, a faint hum of lights and a far generator),
  each a different length so they don't line up for many minutes, and each drifting slowly up and down in loudness
  and pitch at random. Over that, every 4-14 s one of eight little sounds plays at a random pitch and loudness: water
  dripping, a pipe ticking or groaning, something metal set down far off, the vents drawing harder (never the same one
  twice running), and sometimes grit trickles from the roof after the war rumbles overhead. All of it is about 5 dB
  quieter than before, and the rumbles 4 dB quieter. New sounds only: the raid's ambience is unchanged.
## 0.25.37 (Hangout smoothing)
Owner: "a gap on the roof showing the cave" over the loft stairs, "I can sit on snack bar chairs from upstairs",
"my head is going through walls and roofs", "lower the noise of the new door... make [its texture] match a bit more".
- The loft's ceiling now runs over the stairwell too: no more cave showing above the stairs.
- Seats and E stations only work on your own floor (station markers carry their floor height now; a seat has to be
  between 0.4 m under and 1.4 m over your feet, a station within 1.5 m).
- The loft has a solid ceiling (a jump used to put your head through it), and the passage's roof box sits as low as
  the arch is near its walls, so a jump there no longer pokes your eyes through the rock.
- The hidden door is much quieter (-20 dB, was -8), and its picture is now the exact concrete of the wall behind it,
  lined up with the wall's board marks and darkened by the same baked lamp light; its edges sit in shadow.
- Smoke test: a jump in the loft stops at the ceiling; no seat or station downstairs is in reach from the loft.

## 0.25.36 (Hangout loft and hidden door)
Owner: "you get stuck on the stairs", "make the roof match the room, I hate how it's cavey... maybe even a second
floor??", "a door that kinda blends in that auto opens to make it more hidden, but I like the spot".
- Stuck on the passage stairs, fixed (two causes): the bottom treads had collision boxes of their own you caught on,
  and walking back up, the armory's floor stuck out 0.1 m over the top of the slope. You walk a smooth slope both ways.
- The rooms have a ceiling now: cream pressed-tin tiles at 3.4 m, the tin walls going all the way up to it, string
  lights and lamps hung under it. No more rock overhead.
- A second floor: steel stairs from the games room go up to a movie loft, with a big screen (the film's on), a
  projector, two couches you can sit on, beanbags, a table football game and its own lamps. The stairwell has a rail.
- The way in is hidden: the armory's end wall is a concrete door painted like the wall round it. It slides aside
  with a heavy rumble as you walk up, from either side, and shuts again behind you. Same spot as before.

## 0.25.35 (Climb through windows again)
Owner: "Vaulting through windows is not working properly now" (online: "i could not vault through the window at all,
i just jumped"); picked "open plain windows too".
- **Plain windows are open to climb through again**: 178 windows in 25 buildings (houses, the school, the town hall,
  the offices, shops, the police and bank upstairs, and so on). Jump at one while walking into it and you vault
  through; a pane still glazed breaks as you go. Since 0.23.3 every window but the motel's stopped players, so Space
  at one just jumped, offline and online alike.
- Still shut (99): anything with something across it (boarded-up windows, the cabins' cross-barred sashes, the bell
  tower's stone tracery, a sign over the glass), barred windows, shop fronts, glass fronts and the church's windows.
  A new tool, `tools/window_audit.gd`, casts rays through every window of every building model and writes what's in
  the way to `art_source/buildings/window_audit.json`; the map generator opens a window only when under 15% of it is
  covered (and keeps any window the audit hasn't measured shut). Re-run it after rebuilding a building model.
- Shots, eyes, the AI and its navigation are as before (window boxes only ever stopped players). The server's
  movement check lets these vaults through (checked in a test online raid).
- Smoke test: on the real map, a vault in and back out through one of the school's windows; a cabin's window and a
  boarded-up one stay shut.

## 0.25.34 (Hangout doors)
Owner: "add doors? custom nice doors they can open... make sure textures don't glitch".
- Both of the hangout's doorways (into the snack bar and the booth room) have a pair of sliding doors: teal tin
  leaves in a steel frame, a lit round porthole, a red stripe, a pull and a kick plate, hung on a steel track over
  the doorway. They slide apart on their own as you walk up (no button, so it works the same on phones) and close
  behind you, with the door sounds.
- The leaves hang a few centimetres in front of the wall, never in its face, so nothing flickers as they slide.
  Looks only and hideout only (`scripts/hideout_doors.gd`); nothing is sent online.

## 0.25.33 (Hangout rooms)
Owner: "having rooms as well? making it sectioned makes it feel cozy almost".
- The lounge is split into three rooms by painted tin walls with doorways (steel posts, a header overhead): the snack
  bar on its own at the far end, the booth room in the side nook, and the games room in between with the pool table,
  the jukebox and a second hanging lamp.
- The four arcade cabinets stand in a row along the booth room's wall, facing the pool table.

## 0.25.32 (Rounder hangout)
Owner: "make it less of a square... I hate when things are fully cubes, feel free to make it a bit bigger too".
- The lounge is bigger (about 8 m from the middle to the walls, was 6.6) and no longer a rounded square: an uneven,
  lobed round room with a nook bulging out on the far side, the tin walls and tiled floor following its shape.
- The snack bar curves round the wall, with five stools and curved shelves behind it.
- The couch is now a round booth in the nook, round a drum table on a round rug, with its own lamp.
- Four arcade cabinets (was two), angled in pairs either side of the stairs; the room is a little taller.

## 0.25.31 (Prone on slopes)
- Prone and downed players on a slope lie along the ground (owner: "why are the legs gone when proning"). The lying
  body used to stay level, so on a hill half of it, usually the legs, sank into the ground. It now tilts with the ground
  under it (up to about 26 degrees along the body, less sideways). The hitboxes tilt the same way on other players'
  screens and in the server's hit checks, so they still match the body you see.

## 0.25.30 (Steadier pace, free kit fix)
- You move about 8% slower (owner: "the character moves too fast"): walking 3.1 m/s (was 3.4), sprinting 5.15 m/s
  (was 5.6), in raids and the hideout. Your speeds hadn't changed since 0.13.5; it felt faster because the AI got 7%
  slower in 0.24.2. You're still a little quicker than scavs (3.35 m/s). Crouch, prone and ladders unchanged.
- The free kit no longer goes missing when something is in your secure pocket (owner: the button sometimes didn't
  show with nothing on you). The secure pocket survives death, so anyone keeping something in it never got the kit
  back. Now only what's equipped, in your pockets and in your backpack counts (once per raid as before).

## 0.25.29 (Every gun its own reload)
- Each gun now reloads its own way in first person (owner: "the sniper has the pistol reload"). Before, every
  magazine gun shared one mag swap, and in the game the gun turned so far over that the hands and mag were out of view.
  - **Hound:** the left hand rocks the curved mag forward out of the gun, hooks the new one in and rocks it home; from
    empty it reaches under to the handle on the right and racks it.
  - **Wasp:** from empty the cocking handle is pulled back and locked up first, the mag swapped, then the handle is
    slapped down; otherwise a straight mag swap.
  - **Stinger:** the gun tips up, the mag drops out of the grip, the left hand brings a new one up from below and palms
    it in; from empty it racks the slide (the slide moves).
  - **Lancer:** bolt-action: the right hand turns the bolt up and draws it back, the left pushes rounds down into the
    open action, then the bolt goes home and the hand goes back to the grip.
  - **Mauler:** shells one at a time as before, now with the gun rolled so the loading port shows.
- Sounds: the same sounds as before, timed to each reload; the Lancer's bolt clicks as it opens and closes.
- The gun models gained a "Bolt" part (Hound and Wasp handles, the Stinger's slide, the Lancer's bolt; make_gun.py),
  so it can move. They look the same. `tools/reload_view.gd` renders each reload in the real raid scene.

## 0.25.28 (Hideout sound, backstabs, range guns)
- The hideout was really quiet (owner). You now hear your footsteps as you walk round it (the raid's steps on
  concrete, as loud and as often, and a thud when you land a jump), a low bunker room tone, and the war rumbling far
  overhead now and then. The radio, when it's on, is heard all over the hideout: loudest beside it, fading gently as
  you walk away (it used to cut out 22 m off).
- Backstabs do a set 100 damage (owner: they showed ~10k, enough to kill anything). Armor takes its share as with any
  hit, so a backstab still kills a scav or an unarmored player outright, but someone in a vest lives through it
  (a Raider in light armor is left on 20). Same online.
- Shooting range: the Hound and Lancer stayed locked after you levelled Ponta up (owner). The range's gun list was made
  once, when the hideout opened; it's now checked each time you step up to the bench.

## 0.25.27 (Map pass: cover and field crates)
- The roadmap's map pass, finished (owner said yes). Most of it was already in from the World art update; a check of
  the map (`tools/sightlines.gd`) found the open hill east of the depot was now the spot that saw the most AI ground
  (111 AI spawn points), so about 70 more pieces of cover went in where they cut the most long views: ruined walls,
  berms, containers and rocks. The east hill now sees 90, and the map's score (each player spawn's worst nearby spot,
  lower is better) went from 534 to 505. Roads, buildings and the layout are unchanged. The hunting stands and the
  climbable roofs keep their views (sniper perches on purpose).
- 10 army crates out in the countryside (owner: loot out there too, but the good loot stays in town): by the hunting
  stands, the derailed train, the east hill and some wrecked trucks and tank traps. They roll a new "field" table:
  only ammo, bandages, energy drinks, food and scrap (about $640 a crate; a town crate is about $2,000). None within
  30 m of a player spawn or 25 m of an extract.
- `tools/sightlines.gd -- plan=N hot=70` also plans cover for any spot that sees a lot, not just ones near spawns.
  The economy sim counts the field crates on their own; raid hauls and kit prices are unchanged (no price change).

## 0.25.26 (Prone stays out of walls)
- Prone (owner picked it): the whole lying body now collides, head to boots, so you can't crawl or turn with your head
  or legs in a wall (others used to see a prone head poking out the far side of thin walls, and could shoot it). You
  only lie down where there's room for your body; with a wall right ahead you stay as you were.
- Prone, your eyes are now in your lying body's head (0.59 m ahead of your middle), so you see from where others see
  you. Hitboxes unchanged.

## 0.25.25 (Hangout down below)
Owner: "the hideout can be a bit closer, so it's easier to find, then make a tunnel to it that goes deeper
underground", and "I like the colour but it looks so flat".
- The hangout moved from past the 100 m range to the end of the armory (the stash's tunnel): its end wall has split
  open onto a rock passage with steel stairs going 4.5 m down to the lounge, lit by bulbs along its roof.
- The range is back as it was before 0.25.17 (full firing line and backstop, end wall closed).
- The lounge has texture now: corrugated tin walls with seams, rivets, rust runs and chipped paint (same red, teal and
  yellow), worn chequered tiles with grout and cracks, felt on the pool table, a tufted vinyl couch, a tin bar front
  and jukebox.

## 0.25.24 (Bodies that move, fix)
- 0.25.22's build stopped on an engine error: the new "feet stay above the ground" step ran on bodies that weren't in
  the world yet (the server measuring hitboxes). It now skips those. No other change.

## 0.25.23 (Icon on Google)
- Google showed a plain globe next to bloxov.com instead of the Bloxov "B" (owner: "looks really unprofessional").
  Google only uses a site icon that is square and a multiple of 48 px, and ours was 256 px. The page now links the
  "B" at 48, 96 and 192 px (`web/brand/icon-*.png`), the tab icon is the 192 px one, and `/favicon.ico` holds 16, 32
  and 48 px. The search data also names Bloxov as the publisher with the icon as its logo. Google picks the new icon
  up the next time it re-reads the page (days to a few weeks). Website only; the game is unchanged.

## 0.25.22 (Bodies that move)
Other players (and the AI) as you see them, owner's list: "super static", "stiff", prone "really weird".
- Turning round while prone no longer swings the whole body round the feet: lying bodies (prone, downed, dead face
  down) are centred on where the player is and turn about their middle. The prone and downed hitboxes moved with them
  (the head is now about 0.6 m ahead of the player's spot instead of 1.6 m).
- Going prone, the legs no longer sink into the ground and pop back up: a foot that would go under the floor bends at
  the knee and stays on top.
- Legs facing backwards (owner's screenshot): after crouching, a body's legs were drawn turned half round, boots to
  the back. Fixed (the arms had the same flip).
- Heads are 15% smaller on every character (owner: "heads are kinda too big"). Head hitboxes shrank to match: standing
  0.53 x 0.61 m at 1.66 m (was 0.62 x 0.72 at 1.71), crouched still at the old height. This makes headshots a little
  harder, on players and the AI alike.
- Prone, the gun is out ahead by the head in both hands (it lay hidden under the chin).
- Walking and running move the whole body: the hips dip and sway with each step, hips and shoulders twist, sprinting
  leans in with bigger strides and higher knees, the gun bobs, crouch-walking takes real steps, crawling wiggles the
  hips and rolls the shoulders, standing still breathes, and turning on the spot steps the feet round.
- Getting shot makes the body flinch away from the shot and spring back. The shooter sees it the moment the server
  confirms the hit; everyone else sees it from the hit player's own game (a new "just hit" bit in their state).
- Looks only otherwise: nothing about how anyone moves or shoots changed. `tools/remote_view.gd` renders another
  player in motion for checking.

## 0.25.21 (Old house roofs)
- The bombed old houses (1, 7 and 8 in the old quarter): standing in an upstairs room whose roof was blown off and
  looking up, the torn roof flaps and the chimney's bottom looked like they floated in the air (owner). Each flap now
  has a rafter under it, a ridge beam runs under the ridge where the roof broke, and the chimney is a whole brick stack
  down to the attic floor instead of a stub poking through the boards. Looks only; the houses play the same.

## 0.25.20 (Hear your squad, raid check)
- Other players' footsteps online are easier to hear (owner: "still really hard to hear"): they were 3 dB quieter
  than the AI's. Walking is now 6 dB louder and sprinting 4 dB louder, fading more slowly with distance and heard
  10 m farther (45 m walking, 55 m sprinting). Crouch-walking is unchanged, so sneaking still works.
- START RAID asks "START RAID?" first (owner: in case of a misclick), with big BACK and START RAID buttons. With
  nothing on you, the NO GEAR warning asks instead, so it's still one question.

## 0.25.19 (No poking through walls)
- Online (owner: standing at a pillar, a friend saw their arms and body stick right through it): against a wall,
  other players' guns are pulled in and raised to the chest instead of reaching through it (the arms and gun used to
  reach 0.5 m past the body's collision). Looks only: your shots still come from your eyes.
- Leaning at a wall: others now see you lean only as far as you really did. Your camera already stopped short of the
  wall, but your body (and its hitboxes) tipped all the way, so your head showed on the far side. Your own lean now
  stops with room for the whole head (0.32 m from the wall, was 0.2).

## 0.25.18 (Wider signs)
- The signs whose words touched or ran off their edges got wider boards (owner picked wider over shorter words):
  the town hall's VOTE signs over the booths and the KEEP OUT sprayed by the bunker ramp, the grocery's STAFF ONLY
  signs and its window posters (SALE / HALF OFF now sits inside the frame), the calendars in the offices and the town
  hall, and the FOOD, SODA and MEDS labels on loot boxes (MEDS is back). The grocery's staff board has ROTA on its
  own note instead of written over the others.

## 0.25.17 (The hangout)
- Hideout: a secret room (owner picked it from four). Walk down the shooting range (there's now a gap at the east end
  of the firing line) to the 100 m end: past the backstop the end wall has split, and a narrow crack in the rock leads
  to an old mine chamber the PMCs fitted out as a lounge (owner: "make it more fun... get creative"). Rock overhead,
  painted tin walls with light strips, a black and white tiled floor, a snack bar with stools you can sit on and a glowing
  SNACKS sign (snacks and soda, not drinks: store age ratings), two arcade cabinets, a pool table under a hanging lamp, a jukebox you can switch on (a new tune; the
  radio's is unchanged), a couch on a rug, string lights and a mirror ball. Just for fun: nothing in it is saved or
  changes how you play.

## 0.25.16 (Signs that spilled over)
- Sign check (owner): the bank's cash machine had the top of CASH cut off, and the calendars in the offices and the
  town hall had MAY written over the days. Both moved to fit. The medicine boxes in loot spots said MEDS, one letter
  too wide for the box (the M and S were cut off); they say MED now.

## 0.25.15 (Top bunk and sign lettering)
- Hideout: you can jump up onto a top bunk (owner asked, just for fun). The far bunk on the right has a footlocker
  and two stacked ammo crates at its foot as steps; the bunks now collide up to the top mattress so you stand on it.
- Signs: no more stray gaps inside words. To centre text exactly, the sign painter used to widen one gap in the
  middle of a word ("ST ASH", "WARD ROBE", "SUPP LIER", "CANNE D FOOD"); now it widens a space between words, or
  sits the text half a pixel off centre. Every sign was repainted: the hideout, 34 map buildings and the loot boxes
  ("SO DA", "ME DS"). Only the sign pictures changed, nothing moved.

## 0.25.14 (Website visit counts)
- Owner asked to see how many people visit. The web page on bloxov.com now loads Cloudflare Web Analytics, which
  is free and cookieless: visits, pages, browsers, countries and load times, with nothing that identifies a player.
  The owner reads it in Cloudflare under Observability, Analytics, Web analytics. It's in the web build only, never
  in phone or desktop builds. Store rules: the in-game PRIVACY page and docs/STORE_RULES.md now say so.

## 0.25.13 (Player count in the server log)
- Owner asked how to see the player count. The online server now writes a line to its log every 5 minutes while
  anyone is on: how many are online, in the hideout and in raids, plus the peak, joins and raids since the server
  last started (Heroku restarts it daily). Counts only, no names or addresses. Read it in the Heroku dashboard
  (bloxov-server, More, View logs) and look for `stats:`. Nothing changes for players.

## 0.25.12 (Loading screen fills the window)
- The web loading picture now fills the browser window instead of leaving dark bars at the sides (Godot's own page
  style was overriding ours). Only a tall phone-shaped window still shows the whole picture with bars above and below,
  so the logo never gets cut off.

## 0.25.11 (Top bar buttons)
- The hideout menu's top bar buttons (< HIDEOUT, OPTIONS, ONLINE, LOADOUTS, RAID WITH FREE KIT, START RAID) are a
  few pixels shorter and sit inside the bar, no longer poking into its light top edge (owner).

## 0.25.10 (Findable on search)
- **The loading screen says what the game is:** a short intro (name, one line about the game, five features) sits at
  the top while the game downloads and goes away when it starts. It's real text in the page, so search engines can
  read it (the game itself is just a picture to them).
- **Tab title** is now "Bloxov: No Man's Land – Free Browser Extraction Shooter" and stays that way once the game starts.
- **For search engines:** `robots.txt`, `sitemap.xml` (for Google Search Console), a canonical link to
  `https://bloxov.com/`, and schema.org VideoGame data (free, plays in the browser, solo and online). All added to
  the web build by `tools/web_seo.py`; the intro text lives in `web/seo/`.

## 0.25.9 (Tab icon fix)
- The browser tab now shows the pixel "B" right away. Browsers keep tab icons cached much longer than other files,
  so anyone who opened the game before 0.25.7 kept seeing Godot's icon until the game finished loading. The icon
  links now carry the build version (like the game files do), and the site also has a `favicon.ico`.

## 0.25.8 (Link preview on bloxov.com)
- Link previews now point at `https://bloxov.com/` (the game moved there), so Discord and others fetch the picture
  straight from the new address.

## 0.25.7 (Bloxov loading screen)
- **The web page loads as Bloxov, not Godot:** while the game downloads you see the BLOXOV / NO MAN'S LAND logo over
  the title screen's dusk view with a red pixel progress bar, instead of the Godot logo. The desktop build shows the
  same splash.
- **Bloxov icon:** the browser tab (and phone home screen) icon is a pixel "B" instead of the Godot robot.
- **Link previews:** pasting the game's link in Discord (or X, Facebook, iMessage) now shows a 1200x630 Bloxov picture
  with the name and a one-line description. The pictures come from `tools/make_web_branding.py`.

## 0.25.6 (Dearer traders)
- **Traders charge 30% more** (owner, after the economy check): buy prices are now 1.56x an item's value (was 1.2x).
  Selling pays the same as before. A good Hound kit now costs about 2.2 quick raids instead of 1.7, closer to the
  "good kit in 2-3 raids" pace.
- **New profiles start with $65,000** (was $50,000) so a first kit still fits. Existing saves keep their own money.

## 0.25.5 (Save backups, ready for bloxov.com)
- **Save backup in OPTIONS** (title screen and hideout): **SAVE TO FILE** downloads your whole save (stash, money,
  loadouts, traders, quests, character, settings) as one file. **LOAD FROM FILE** reads one, says what's in it
  (money, raids, date) and asks before it replaces your progress. Files that aren't a save, are damaged or are from
  another save version are refused, and settings in a file are type-checked.
- **Getting ready to move to bloxov.com** (owner: nobody loses progress). Saves in a browser belong to one site,
  so the old address's save can't be read from bloxov.com. On bloxov.com, a browser with no save is sent once to a
  small move page on the old site, which reads the old save and comes straight back with it. Nothing happens on
  the current site; it only starts once the domain is set up (steps in `docs/DOMAIN_MOVE.md`).
- Settings now keep a second copy in the browser's localStorage too, like the profile already did.
- PRIVACY mentions the backup file.

## 0.25.4 (Ponta and Big Don)
- **Trader names (owner):** the Gunsmith is now **Ponta** and the Supplier is now **Big Don**. The shooting range's
  locked guns say "Ponta level 2" and so on. The Medic keeps its placeholder name for now.
- `tools/economy_sim.gd` compares kits by tier (bad, mid, good, really good) and adds what a raid actually carries
  home: it keeps the best value per cell that fits in pockets, the secure pocket and the backpack.

## 0.25.3 (Bloxov Frontlines)
- **The map is now called Bloxov Frontlines** (owner; it was Bloxov Battlegrounds). "Battlegrounds" is a trademark
  Krafton (PUBG) has enforced, so the new name keeps the game clear of it before a public release. The loading
  screen, the map screen (M) and every doc say the new name; file names still say `old_bloxov` and the loading
  picture keeps its file name

## 0.25.2 (Server-side health and extracts)
- **The server keeps its own count of your health online** (stops god mode). Other players' hits come off it
  through the best armor and helmet you carry (at full strength), and every heal you finish goes back on (only
  with a heal you carry). Your game still runs your health exactly as before; the server's count is never lower
  than yours (the AI's hits and falls don't count on it, and it gives you the best armor), so it can only catch a
  game that won't go down. If its count hits 0 and your game is still up 1.5 s later, you're dead on the server:
  your shots and looting stop counting, everyone sees you dead, and your game is told. Going down (downed) counts
  as down; a revive puts you on 30 again. A strike, too.
- **Extracting is checked online.** The server has to have seen you standing in an extract for its time (with
  1.5 s and half a metre of slack for lag). A game that says it extracted anywhere else isn't believed: you're
  still in the raid, where others can see and shoot you (no more vanishing out of a fight). A strike, too.
- Dead or extracted players can't open or change crates and bodies online any more.
- Code: `Network._check_health`, `_hurt`, `_healed`/`report_heal`, `_forced_dead`, `_track_extract`/`_extract_ok`,
  `RaidWorld.extract_at` (the server's map copy keeps the extracts now). Docs: DEV_HANDOFF "Anti-cheat".
- Store rules: the server log now records anti-cheat catches and kicks with player names; the privacy policy
  needs a line about it before release (STORE_RULES.md updated).

## 0.25.1 (The server knows what you carry)
- **The server keeps count of what every player carries online.** Your game tells it your kit as the raid starts;
  from then on it adds what you take from crates and bodies and takes off what you put in, drop, fire and throw.
  - Firing a gun you don't carry, or with no rounds left for it, doesn't count (no hit, no sound for others).
  - Putting an item in a crate or body that you never had is undone, and your screen gets the real contents back.
  - Dropped items and your body only hold what you carried: anything made up is left out (so made-up items can't
    end up in other players' stashes).
  - A grenade you don't have doesn't get thrown; a key door only opens if you carry its key.
  Each of these is a strike (0.25.0). An honest player never sees any of it. What you bring into a raid is still
  taken on trust: the stash lives in your browser until the Stash update moves the online one onto the server.
- Code: `NetGuard.count_stacks` / `move_items` / `take_entries` / `use_item`, `Network._kit` and `_carried`,
  `RaidWorld.door_key`. Online test sections send a test kit (`_send_test_kit`).

## 0.25.0 (Checkpoint: rate limits, movement checks, kicks)
First step of the security update (owner: online play locked down before the web beta). Nothing changes how the
game plays; this only stops things a cheat could send.
- **Rate limits** on everything a player sends the server (moves, shots, loot, doors, grenades, revives, the
  lobby). Each kind has an allowance well above what the game ever sends; anything over it is dropped.
- **Movement checks.** The server now checks every move: no faster than a generous speed limit (sprint is 5.6 m/s,
  the check allows 8 with ~1.5 s of lag-spike slack), no flying up, no teleports, no walking through walls (solid
  map at knee, waist and head height; vaulting a low wall or crouching under something is fine). Falling is never
  too fast, and going back to your spawn after falling out of the world is allowed. A move that fails isn't taken:
  the server keeps you where you were (shots come from there, others see you there) and puts your game back.
- **Dead stays dead** online: a game that says it died or extracted can't take it back in the same raid, and a
  body doesn't move.
- **Strikes and kicks** (owner's call: undo + log, kick on repeats). Each thing caught adds strike points that
  fade over time (one point every 10 s); 20 points = kicked from the server with a message. An honest player with
  a bad connection gets put back now and then and never comes close. Every catch is in the server log. No bans
  yet: with no accounts there's nothing to ban (the Stash update brings accounts).
- **Windows build in CI.** Every update now also runs the gameplay test on Windows, exports the Windows game
  (.exe) and starts it, so the future Steam build can't quietly break (owner, 2026-10-25). The .exe is kept for a
  week under the workflow run's Artifacts. It doesn't hold up the web deploy.
- Code: `scripts/net_guard.gd` (NetGuard: rate limits, movement, strikes), `RaidWorld.blocked`, `Network.kick`;
  smoke test section `anticheat`.

## 0.24.2 (Slower AI)
- **AI move about 7% slower** (owner: they felt faster since the jointed characters). 0.23 didn't change how fast
  they move (same speeds, same colliders; the new walk swings the legs at the same rate as before), but they're
  slowed anyway as asked: scavs 3.6 -> 3.35 m/s top speed, Raiders and Bon 3.9 -> 3.6. Every walk, jog, push and
  chase is a fraction of that, so all of them drop by the same share. Nothing else about the AI changed.

## 0.24.1 (Options in the hideout)
- **OPTIONS in the hideout menu** (owner: there was no way back to the settings once in the hideout). Next to your
  money on the top bar, away from the raid buttons: the same settings as the main screen's OPTIONS (sound, mouse,
  graphics, damage numbers, lean, raid tips) in a window over the menu. REPLAY TUTORIAL there drops you straight
  back into the hideout on step 1. Esc while walking round opens the menu, so it's two presses from anywhere.
  Both screens build their settings from one place now (`scripts/options_page.gd`).

## 0.24.0 (New-player tutorial)
- **A first walk round the hideout for new players** (owner picked "hideout, then first-raid hints"). A card at the
  top of the screen takes you through it one step at a time: walk and sprint, the shooting range (shoot the targets,
  aim, reload), your gear (what the loadout and the stash are, and that you lose what you take in if you die), a
  trader, and last the war table and START RAID. A marker over the next place shows where to go and how far.
  SKIP TUTORIAL ends it at any step (Esc frees the mouse to press it). `scripts/tutorial.gd`.
- **One-time tips in your first raids** (`scripts/raid_tips.gd`): how to get out (extracts, the map, the timer),
  searching, healing the first time you're hit, ladders, the extract timer, and after a minute vaulting, crouching
  and prone. Each shows once, for a few seconds under the raid timer. "Raid tips" in the pause menu and in OPTIONS
  turns them off; REPLAY TUTORIAL in OPTIONS runs the walk and the tips again.
- **Anyone who has already played skips it** (owner): a save with a raid, money earned or spent, anything in the
  stash, a quest or a trader level counts as played. Phones (no walking in the hideout yet) and online players
  coming back from a raid get only the raid tips.
- Store rules: nothing new is sent anywhere; "tutorial done" and the tips you've seen are saved with your profile
  on your own device. The tips name keys today and are written so touch buttons can stand in once phone controls exist.

## 0.23.4 (Motel blinds swing aside)
- **You can climb through the motel's windows again, and their blinds swing out of your way** (owner picked "climb
  through, blinds swing aside"). Jump into one of the 28 blinded windows and you vault through; the blinds swing up
  and away from you as you push through, then sway back and settle. A shot through them or a blast nearby sets them
  swaying too. Looks only: nothing about them collides, nothing is sent online, and the game server never draws them
  (`scripts/blinds.gd`; the motel model now draws only their head rails). Every other window stays shut (0.23.3).

## 0.23.3 (Windows shut, washrooms open)
- **You can't climb or walk through windows any more** (owner: "u can still go through broken windows, windows with
  blinds, windows with square like fittings in the middle, church windows, etc, like this needs to be fixed"). Every
  window on Bloxov Frontlines now stops players: smashed ones, glazed ones (shooting the glass out still breaks
  it, but leaves the frame shut), the motel's blinds, the framed shop and grocery fronts, the church's tall windows.
  265 windows in all, players only: shots and anyone's eyes still go through the openings as before, and nothing
  about the AI changes. Doorways, blast holes and the barn's hay door stay open.
- **Washroom doors are wider** (owner: "You cant walk into most of the washrooms in the map ... the doors need to
  be wider"): 1.05 m instead of 0.85, in all 42 washrooms (27 building models rebuilt). A walk test now gets a
  player into every one. Fixed on the way, as they also shut a washroom: an open door leaf joined to a toilet or bath
  as one block; furniture on both sides of a wall joined into one block through it (never now: that also clears
  some invisible furniture blocks poking into the next room, like the motel's); a safe in front of the doctor's bathroom
  door (0.4 m along the wall), a toilet that left no room to stand (old house 8: now on the side wall), and the
  signal box washroom's door moved off the bench outside.

## 0.23.2 (AI stop shooting at shut doors)
- **The AI no longer fire at a door you've shut** (owner: "the AI still tries to shoot through doors"). Since 0.21.19
  their bullets stopped at a shut door, but an AI pinning you down kept firing at the spot where it last saw you,
  so going through a door and shutting it got the door hammered. Now it won't start suppressing through a shut door,
  and stops (and comes after you instead, as it would with nobody to pin down) if you shut one mid-burst. A melee bash
  that was already swinging when you shut the door in its face no longer lands through it.
- Shots through walls (playtesters): checked again; AI shots and eyes stop at walls and shut doors, and online your
  game turns a late hit from behind a wall or a shut door into a miss (0.21.18-0.21.19). No change needed.

## 0.23.1 (No snagging on furniture)
- **The furniture hitboxes from 0.22.0 can't catch or trap you** (owner: "i dont want players to just keep getting
  randomly stuck everywhere when they walk"). A new walk test (`tools/prop_snag_check.gd`) walks a player-sized body
  into every one from 8 sides, then checks it can walk away. Three fixes from it:
  - every furniture box is now a plain block from the floor up: no table top, seat or rail edge hanging at knee or
    head height to catch on;
  - anything under 0.5 m tall stays walk-through, like small rubble and things on the ground;
  - furniture standing closer together than a player is wide (chairs round a table, stools by a counter) is one block
    you walk round, so there's no gap to wedge into.
  Result: nobody gets stuck anywhere (2,248 walk-ins); the only spots that need a jump are a few where you've climbed
  onto a desk and step off between its chairs. Every container, door and key door can still be reached (checked).
  Still only players: shots, eyes and the AI pass through them as before.

## 0.23.0 (Proper crouch and prone)
- **Characters have joints** (owner: crouching "just compresses" them and prone "is like you're dead"). Scavs,
  Raiders, Bon and other players are rebuilt with hips, chest, head, arms and legs that bend, keeping the old models'
  size and every outfit option (owner: "the same as before for now").
- **Real poses:** walking with bending knees; crouched they kneel on one knee, and crouch-walk low; prone players lie
  on their elbows, head up, the gun ahead in both hands, and crawl; downed players lie flat without their gun,
  dragging themselves with one arm and holding the wound; dead players fall on their back (or stay face down if they
  were lying already). Both hands are on the gun they hold. The wardrobe and inventory show your character at ease.
- **Hitboxes fit the poses exactly** (owner: "the hitboxes need to be precise"). Crouched, prone and downed, a
  player has three boxes (head, chest, hips and legs) measured off the posed model, every outfit included: the chest
  box leans with the chest, the head box nods with the head. Standing is unchanged. The head stays at its old
  height crouched (owner): 1.15 m for players, 1.03 m for a kneeling scav (the model leans just enough to put its
  head there), and kneeling scavs get the same fitted boxes. `tools/fit_hitboxes.gd` re-measures them; the smoke
  test fails if the model and the boxes drift apart.
- Each character draws as one skinned mesh (plus its gun), fewer draw calls than before.
- Models: `art_source/scripts/make_character.py` (plain Python now), poses: `scripts/body_pose.gd`, pictures:
  `tools/body_preview.gd`.

## 0.22.9 (Back lawn, church roof, carpet hitch)
- **Cover behind the town hall** (owner: too open, the AI roaming there got sniped). Bon's crew have barricaded
  the back lawn about 10 m out from the hall's back wall: three shipping containers (one stacked two high), an army
  truck and sandbag posts, with gaps to walk through. What stood there before (a ruin, a container, a tree, some
  junk) was cleared. The map only: AI behaviour is unchanged.
- **The church roof is solid** (owner: you could walk through it). Only a flat slab at the eaves collided, so from
  the bell tower you could walk about inside the pitched roof. Its slopes and gable ends now collide (out of sight).
- **No hitch when the town hall's red carpet is tripped** (owner: the game lagged for a second). Fading the runner
  switched its material to a see-through one right then, so the renderer had to build a new shader mid-raid (worst
  in browsers). The see-through copy now goes on at raid start, looking the same; tripping only fades it.
## 0.22.8 (No buzz, hear the shooter)
- **Fixed the buzzing some players heard when a raid starts** (owner: a playtester heard it on entering a raid). The
  background loops (wind, woods, room tone, creek, waterfall) started at a random point; on the web Godot repeats a
  loop only from where it was started, so one started near its very end repeated a few milliseconds over and over.
  They start at the beginning now and repeat the whole sound.
- **You hear where you're being shot from** (owner: "hear more where u got shot from and less where the shot
  lands"): a gun shooting at you (its bullet passes within 3 m of your head or hits you) gets back half the loudness
  distance took off it (up to +10 dB), so a far sniper is clearly heard from their side. The bullet's snap is
  softer and now comes from the shooter's side of your head, and other people's bullets landing around you are
  8 dB quieter. Your own shots' impacts sound as before. No sounds were replaced.

## 0.22.7 (No more ding)
- **The lock-on ding is gone** (owner: "get rid of the ding for when scavs lock on to you, we need to really
  emphasize the footsteps and their voicelines"). Instead an AI that spots you always says its "spotted" callout
  (was 70% of the time; still at most one callout per few seconds, and one that calls for help says that instead).
  Callouts are 3 dB louder and fade more slowly with distance. Muttering is unchanged, and no other sound is
  replaced. Online, the server no longer sends the "alerted" event (it only played the ding). The sound file stays
  in `audio/` in case it's wanted back.

## 0.22.6 (Every can, swinging table lamps)
- **Shots kick every can and bottle they pass** (owner: "some are shootable but not all"): a shot only knocked a
  can when it landed within half a metre of it, so a shot through a can into the ground behind it often missed it.
  Now any can within a hand's width of the shot's path jumps.
- **More of them**: the ration tins and bottles lying about in the town hall and its vault (120) and the cans and the
  bottle on the hideout's mess tables are kickable and shootable now (366 on the map in all).
- **The lamps over the mess tables swing** too (owner: "when u walk through nothing happens"), and walking right
  under any hanging lamp gives it a little nudge, as if you'd brushed it. Jumping into one still knocks it hardest.
## 0.22.5 (Hold still)
- **The wardrobe character stands still** (owner: it shouldn't be constantly spinning). Click and drag on them to
  turn them round; on phones, drag with a finger. The hint under the character says so.

## 0.22.4 (Dresser fix)
- **The dresser in one of the old houses no longer sticks out through the wall** (owner). It's the house in the old
  quarter with its door on the west side: the dresser was slid off the door so far it ended half outside the south
  wall. It now stands at the other end of the same wall, by the room's inside wall, fully indoors (hitbox with it).
  Containers moved off a door can no longer slide past the end of their wall in any building (no other one did).

## 0.22.3 (Footsteps up, online)
- **Louder online players' footsteps** too (owner: "not just AI footsteps, online players too"). Other players'
  walking and sprinting steps are 6 dB louder, fade more slowly with distance and carry 10 m farther (35 m walking,
  45 m sprinting). Crouch-walking is unchanged, so sneaking up on someone still works. Same sounds as before.

## 0.22.2 (Footsteps up)
- **Louder AI footsteps** (owner: "the AI footsteps audio needs to be increased"; playtesters had trouble finding
  enemies). Scav, raider and Bon steps are 6 dB louder up close, fade more slowly with distance (about 10 dB louder
  at 30 m) and can be heard out to 40 m instead of 30 m. Same sounds as before; sneaking AI are still silent, and
  steps behind walls are still muffled. AI behaviour is unchanged.

## 0.22.1 (Lights out)
- **The light switch is for the whole bunker** (owner: he didn't like 0.21.17's lights, and meant the whole place).
  Off, the whole hideout goes dark and stays dark wherever you walk; the fairy lights and the TV in the bunks still
  glow. On again, everything's lit as before. 0.21.17's bunks-only darkening is gone.

## 0.22.0 (World Reacts)
- **Things that look solid are solid** (owner: "give solid-looking things real hitboxes"). A new check
  (`tools/walkthrough_audit.gd`) walks every spot you can reach on Bloxov Frontlines and in the hideout and lists
  what's drawn at body height with nothing to bump into (768 spots on the map before, 468 after; most left are
  kerbs on banks, rolled-over wrecks and rubble you step over). From it: chairs, stools, benches, cots, bunks, tables,
  toilets, racks, plants, globes, voting booths, the barn's stall gates, washroom stalls, the drill rig, porch posts
  and the like now stop players, and so does the furniture knocked about in the caved-in rooms that stands
  waist-high or more. They stop players only (a new collision layer, 10): shots, eyes and the AI pass through them
  exactly as before, so fights and the AI are unchanged. Ruined walls outside collide as drawn (their broken tops
  stuck up past their box). In the hideout: the tunnel mouths' concrete frames, crates and the washroom walls. Small
  rubble under knee height, paper, timbers and rebar stay walk-over; nothing new blocks a doorway, and every
  container, door and key door can still be reached (checked).
- **Hanging lamps swing** in the hideout (the bulbs over the bays and the washroom's lamps hang a bit lower now, so
  a jump heads them). Bumping one, a shot going past or a blast nearby sets it swinging; it slows back to still. The
  light stays where it's baked.
- **Bushes part round you** when you walk through them (and round anyone else nearby), the tops most, with a rustle
  while you're moving. The hideout's curtains (the toilet cubicles, the showers) and the washing on the line sway
  and get pushed aside the same way.
- **Cans and bottles get kicked about**: the ones in the litter along the roads. Walk into one and it skitters off
  the way you were going; a shot next to it makes it jump, a grenade throws it. They roll to a stop and lie there.
- All of the moving things are looks only: they never collide, never block shots or sight, are never sent online
  and the server doesn't run them (each player sees their own). Cheap: 2 draw calls for every can on the map, 4 in
  the hideout for the lamps and curtains.

## 0.21.21 (Faster drift)
- The main screen's town drifts a bit faster (owner): 25 seconds from side to side, was 40.

## 0.21.20 (Smoother main screen)
- The main screen's town drifts smoothly (owner: "super choppy"): it moved one whole pixel at a time; it now slides
  in a shader.
- The town picture is rendered again (owner: the trees looked weird): every tree in full detail at any distance
  (the far stand-ins are gone), thinner haze so the woods aren't washed out, and the low sun off to the left so the
  trees are lit from the side. Sharper too (rendered bigger, with anti-aliasing).

## 0.21.19 (Doors stop bullets)
- **Shut doors stop bullets** (owner: "stop bullets going through doors, i don't like that mechanic right now").
  Yours, the AI's (aimed shots and suppressing fire) and other players' online all stop at a shut door now; an
  open door lets them through as before. Grenades are unchanged.

## 0.21.18 (Fair fights: Raiders' first burst, Bon's leash, shots through walls)
- **A Raider's first burst can't kill you outright, most of the time** (owner: "a raider should not be able to kill you
  instantly without being able to react"). The first burst any AI fires at you in a fight rolls once: with no armor
  it may kill you 20% of the time; armor and a helmet lower that (light vest 13%, heavy vest 6%, light vest and old
  helmet 10%; worn gear counts for less) down to 0% with heavy armor and the combat helmet. When the roll says no,
  a shot of that burst that would kill you (or put you down) misses instead; the rest land as usual. Every burst
  after the first is unchanged. Bon and his guards are the exception: their first burst can kill (owner).
- **Bon stays near his guards** (owner: he could be lured away from them). He still charges you, but once he's 15 m
  from his nearest living guard he won't chase or go after you any farther: he stands and fires from there until
  they catch up. With his guards dead he's free again.
- **Online: no more AI hits through walls** (playtesters were shot through walls). The server sees you a moment
  late, so a burst could land just after you'd stepped behind a wall on your screen. Now your game checks: if
  there's solid wall between that AI and you (chest and head, from its chest and eyes), the hit misses.
  (A check of the map found the walls the AI see and shoot along match the drawn ones; shut doors still let
  bullets through, as before.)

## 0.21.17 (Hideout and aiming fixes)
- **Iron sights aim where the crosshair was** (owner: aiming in with the Stinger moved your aim a little lower). The
  sights sat 3 mm under the middle of the screen, so the front post pointed slightly low of where the shots go, on
  every gun. They now line up exactly on the middle.
- **The bunks' lights stay off as you walk round** (owner). Before, the whole hideout dimmed only while you stood in the
  bunks, so they lit up again when you walked out. Now the bunks themselves go dark, seen from anywhere; the fairy
  lights and the TV still glow.
- **The radio, darts and light switch are used by looking at them** (owner: their hitboxes felt off). Before, you had
  to stand on an invisible spot near them; now the USE prompt shows when you look at the thing itself from up close.
- **The < HIDEOUT button** on the menu's top bar is the same size as the other buttons (owner: it was big and
  awkward). Tab still takes you back (it's on the button's tooltip).
- **Going into a raid with nothing on you asks first** (owner): NO GEAR, with GO ANYWAY, TAKE FREE KIT (when you can)
  and BACK. Also for QUEUE and START NOW online.

## 0.21.16 (Front line fixes)
- "No Man's Land" on the main screen is cream like the BLOXOV logo (owner: the light red looked pink).
- The website build failed: the server logged an engine error when a player left a raid (their first-person hands'
  jacket and gloves, since 0.21.11). The dressed hands now share one copy of each jacket and glove look.

## 0.21.15 (Front line)
- **New main screen look** (owner picked A of four options): the town of Bloxov Frontlines at dusk, smoke rising,
  drifting slowly from side to side behind the menu, with a military red PLAY button. It's a picture, not a 3D
  scene, so the main screen is lighter on phones. Red is for the main screen only: in the game yellow still means
  "active" and red means danger.

## 0.21.14 (Deploy fix)
- 0.21.11 to 0.21.13 never reached the website: the hands' outfit pictures had names the repository leaves out, so
  the online build's test failed. Renamed, and the site gets the matching hands, darts night and the main screen.

## 0.21.13 (Main screen)
- **The game opens on a main screen** (owner): BLOXOV, No Man's Land, over a slow look round the hideout, with
  PLAY, OPTIONS, PRIVACY and CREDITS (and QUIT on a computer build). PLAY goes into the hideout, which loads in the
  background while you're on the main screen.
  - OPTIONS: volume and each sound type, mouse sensitivity, graphics, damage numbers, lean toggle (the same
    settings as the raid's menu).
  - PRIVACY: what the game keeps and sends, in plain words (both app stores want this reachable in the game).
  - CREDITS: the game, the Godot Engine and the fonts' licences.
  - Space is left under PLAY for signing in later.
- Some new hideout text (darts, the record screen, the range) now uses the pixel font's even sizes, so its letters
  are crisp.

## 0.21.12 (Darts night)
- **Darts is a real mini-game now** (owner: "just click to throw, too easy... maybe play against the traders").
  - At the line, pick PRACTICE or play one of the traders.
  - Your aim drifts in a slow loop, like breathing, so you time your throw.
  - Hold the mouse (or your finger) to wind up. The power bar swings up and down: let go in the green band. Too soft
    and the dart drops low, too hard and it flies high.
  - Against a trader: three rounds of three darts each, highest total wins. Each trader throws differently (the
    Gunsmith and Supreme are sharp, the Medic less so, Ming goes for the bull) and has something to say when the game
    ends. Practice keeps your best three darts.
  - Just for fun: nothing is bet and nothing is saved.

## 0.21.11 (Matching hands)
- **Your first-person hands match your character** (owner): the sleeves are your character's jacket (green, tan,
  multicam or black) and the gloves are theirs (green, tan or black), as picked in the wardrobe. Looks only.

## 0.21.10 (Phone tabs, mouse fix)
- **Everything in the 3D hideout works on phones** (owner). Phones open on the menu, so it gets four tabs on the top
  bar: GEAR (stash and loadout), TRADERS (the traders' own screens), WARDROBE (pick and customize your operator),
  RECORD (new: your record and every trader's open jobs, with a GO TO TRADER button for handing in). The tab you're
  on is lit. Buttons are big enough to tap. On a computer you still walk to these, so the bar stays tidy.
  "Raid with free kit" is shortened to FREE KIT RAID on phones so the bar fits.
  The shooting range and the hangout toys (darts, the couch, the radio, the light switch) are for walking round,
  so they come to phones with the touch controls.
- **The mouse is no longer grabbed on the menu** (owner): on a first load the menu could show while you were still
  free to walk, so a click on the stash grabbed (and hid) the mouse. It's only grabbed while walking round the
  hideout or shooting at the range.

## 0.21.9 (Hint line fix)
- The controls hint at the bottom of the hideout's stash screen was cut off by the bottom edge of the screen, more so
  when a gun's stat bars showed (owner). It's now shown in the details area until you point at an item, so the screen
  fits again.

## 0.21.8 (Cleaner top bar)
- **The hideout menu's top bar is tidier** (owner: "too busy"). On the left is just the way back to the hideout and
  your money. On the right are the raid buttons, in order ONLINE, LOADOUTS, RAID WITH FREE KIT, then START RAID last.
  The game title is gone. Your record (raids, extracts, deaths) shows when you point at your money, and on the stats
  board in the hideout. What your stash is worth is next to the STASH heading. The version is small in the bottom
  corner.

## 0.21.7 (Hangout)
- **Things to do in the mess and bunks** (owner asked for all four, for hanging round with friends late at night).
  Just for fun: nothing here is saved or changes how you play.
  - **The radio**: walk up to it by the couch and press F to switch it on. It plays a slow, crackly little tune
    (a new sound) that you hear across the mess until you switch it off.
  - **Sit down** on the couch or any mess bench: F when you're next to it. You can still look round. F, jump or
    walking gets you up.
  - **Darts**: a dartboard on the mess wall with a throw line on the floor. Press F at the line, then click to throw.
    Three darts a round with real scoring (doubles, trebles, bull) and your best round. Darts land a little off
    where you aim. F stops.
  - **Lights off**: a switch on the wall by the bunks. The bunks go dark, but the fairy lights and the TV stay on.
- **New washroom** (owner: "just some metal box"): a tiled shower block at the end of the bunks, with two toilet
  cubicles, a trough sink with taps and mirrors, and two showers with curtains, towels and a mat.
- The TV's screen sits in the TV now (it hung half below it). Notices no longer hide behind the tunnel's ribs.

## 0.21.6 (Wardrobe)
- **The wardrobe is a character select** (owner picked operators plus customizing): walk up to it in the hideout and
  pick one of six operators (Rook, Dune, Ghost, Viper, Bishop, Hawk; placeholder names), watch them turn on a stand,
  and change any part on the right (face, headgear, eyewear, mask, jacket, vest, trousers, gloves, boots). It's worn
  and saved at once, shows on your inventory screen, and **online the others in your raid see your character**
  (before, everyone saw a random outfit on you, different on each screen). Looks only.

## 0.21.5 (Hideout fixes)
- **The quests and stats boards stand out in the hall on their own** (owner: the quests board was "shoved in the
  corner", the stats board hard to see): freestanding, under a tin awning with their own lamp, either side of the war
  table facing where you spawn. They're written with your real quests (each trader's jobs for their next level, with
  your progress) and your record (raids, extracts, deaths, earnings, stash worth, trader levels). Using the quests
  board opens the trader whose jobs you're on.
- **The mess and bunks are lived in** (owner: "so dead and awkward"): a lamp over each table with dinner and a card
  game left out, a corner with a couch, a rug and an old TV, reading lamps and kit on the bunks, fairy lights over
  them, washing hung across the tunnel, a sink and mirror outside the washroom, notices on the walls.
- No more flickering where two surfaces sat on top of each other (crate lids, drums, signs, the war table's map).
- No more gaps round the tunnel mouths: their concrete frames are wider and the rock sits flush against them.
- The seats round the war table, the mess benches and a few drums block you now (you walked through them).
- Signs can spell Q (the quests board's said "UESTS").

## 0.21.4 (Trader screens)
- **Walking up to a trader in the hideout opens their own screen** (owner): their stock as big cards with pictures
  (hover or tap one for its stats), their level and quests on the left, and a SELL list on the right of everything
  you have that they buy. Tabs switch traders; STASH & GEAR goes to the stash screen, where the trader column stays
  as it was. Ming's boxes show their odds on the card.
- The way back to walking round is now **< HIDEOUT (Tab)**, first on the menu's top bar, instead of a button in the
  bottom corner that covered the equipment. The stats line on the bar trims itself so the buttons never get pushed off.
- The hideout's prompts show the real use key (F; E is lean).

## 0.21.3 (Buy new keeps what can't be bought)
- With "Buy everything new" ticked, items the traders don't sell you (loot-only, or above your trader level) now come
  from your stash instead of being left out.

## 0.21.2 (Saved loadouts)
- **Save your loadouts** (owner): LOADOUTS in the hideout menu's top bar. Put your gear on the way you like it, name
  it and press SAVE WHAT I CARRY (up to 8 loadouts). Each saved loadout keeps where everything sits, the gun's
  attachments and its loaded rounds.
- **EQUIP builds one in one tap:** what you carry goes into your stash, then the loadout is taken from your stash
  first and only what's missing is bought from the traders (at your trader levels, with earned money). Each row shows
  what EQUIP will cost before you press it. Items the traders don't sell you (loot-only ones, or above your trader
  level) are left out and named. Not enough money or no stash room for what you carry: nothing changes.
- **"Buy everything new, even what's in my stash"** (owner's tick box idea): buys the whole loadout new and leaves
  what you own in the stash. Free kit items and found-in-raid items keep their marks when a loadout takes them from
  the stash (it takes free kit ones first and found-in-raid ones last, so quest items stay put when it can).

## 0.21.1 (Shooting range)
- **The range is open:** walk to the bench at the mouth of the range tunnel (north of the war table) and press E.
  Pick your own loadout (a copy, attachments and all) or borrow any gun the Gunsmith sells you at your level
  (locked ones show the level they need). Targets stand at 10, 25, 50 and 100 m, each in its own lane with a
  distance sign. Ammo is free and tops itself up, hits show the hit marker and the damage, HEAD if it was a
  headshot, and the distance. E (or GUNS) changes gun; Tab (or LEAVE) puts you back on your feet. Nothing at the
  range touches your stash or loadout.

## 0.21.0 (The walkable hideout)
- **The game now starts in a 3D hideout** (roadmap, owner OK'd the plan): no title screen; press play and you're
  standing at the war table. It's a rock cave the PMCs dug concrete tunnels off (owner picked the shape from
  sketches and renders: a cave hub with a command post's tunnels). The trader market is to the west (all five
  traders in a row), the armory with the stash, wardrobe and workbench is east, the mess hall, bunks and washroom
  are south, and the shooting range tunnel is north. Lit by strung bulbs and work lamps, with sandbags, green
  duffel bags, crates, a generator and canteen tables.
- **Walk up to a station and press E** (or tap the big USE button) to open the hideout menu there: a trader's
  counter opens that trader. **Tab** (or the MENU button, top right) opens the menu from anywhere, and Tab or BACK TO
  HIDEOUT closes it. The menu is today's hideout screen, unchanged (stash, loadout, traders, START RAID, online party).
  Raids end back in the hideout.
- Not there yet: the wardrobe (characters) and the workbench (crafting) are coming in later updates, and the range
  opens next. Online (back from a raid with your party) and on phones, the game opens on the menu. Phones get
  walking with the touch controls.
- Built by `art_source/scripts/make_hideout.py` (`--shape=mix`; `cave` and `post` were the other options shown).

## 0.20.25 (Fountain fit & AI fire)
- **Town square fountain collides like its model** (owner: "has a box hitbox, make it actually fit the model"): the
  6 m square block is gone. You and bullets now meet the octagonal rim, the water inside it, the pedestal and the
  bowl, so the open corners are open and you can step down into the basin (make_outdoor `draw_fountain` -> shape).
- **Scavs a little worse at range** (owner: "nerf the scav accuracy from far ... by like 10%, close is fine"): hit
  chance 30% -> 27% at 28 m and 18% -> 16% at 70 m; 60% up close unchanged. Raiders, Bon and snipers unchanged.
- **Raiders pause less between bursts** (owner: "shorten the raiders pause ... like bon"): 0.5-1.0 s -> 0.5-0.75 s.
  Shot speed and burst length unchanged.

## 0.20.24 (First-person animations)
- **Reload animations** (owner OK'd the plan: reloads plus a per-shot kick): the gun comes up and rolls toward you,
  and the left hand pulls the magazine out, drops it out of view, brings a fresh one up and slaps it in (in time with
  the mag-in sound). On the Stinger the mag comes out of the grip. Reloading from empty ends with the hand racking
  the gun (handle, slide or bolt) with a click. The Mauler's left hand fetches each shell and pushes it into the
  loading port under the gun.
- **Kick on every shot:** the gun and hands jolt back and up, roll a little, then spring back. Heaviest on the Lancer
  and Mauler, lightest on the Wasp; about half as much when aiming. Purely visual: aim, recoil and spread are
  unchanged. Gun sway and bob are as before.
- `tools/anim_view.gd` renders the reload and kick as frames for checking.

## 0.20.23 (Fix: shoot through the gaps you can see)
- **Shots go under cars** (owner: "can you shoot under the car? ... u cant shoot through the parts u can see through.
  this type of logic should be applied to like every hitbox"): a car's body box now starts where its underside is
  drawn; the gap under it only stops people, and its wheels still stop shots. Burnt cars sit lower, so their gap is
  smaller. Added late in the generator, so nothing else on the map moved.
- **About 55 more kinds of furniture** let shots through their gaps, like tables already did: chairs, benches,
  stools, bunks, desks, sinks, toilets, urinals, stands, open shelves, headstones, the globe, the rocking horse...
  (found by an audit that fires rays through every prop's box and checks them against its drawing).
- **Outdoors:** lamp posts, oil drums, crates, the kiosk, the hut, rail signals and camo nets now stop shots only
  where they're drawn (past a thin pole, round a drum's edge).

## 0.20.22 (Low and Medium no longer slower than High)
- **Low and Medium graphics ran worse than High in the browser** (owner: "all my friends are getting more lag on
  medium/low compared to high"). Their lower 3D render scale (70% / 85%) made Godot copy the depth buffer at a
  different size every frame, which browsers on Windows (ANGLE on Direct3D 11) do through the CPU, stalling the
  graphics card. In browsers the render scale now stays at 100% on every setting; Low and Medium still save on
  shadows and switch buildings to their far models sooner. The downloadable builds keep the render scale.

## 0.20.21 (Fix: army truck hitboxes)
- **The green army trucks collide like they look** (owner: "you can walk inside the hood in the green military
  trucks, gives an unfair advantage, needs to have a proper hitbox"): their old boxes stopped short of the bonnet
  (on the wrecked ones the whole bonnet and the top of the cab had nothing) and tilted the cab in ways the model
  never showed. Each truck now has three boxes from its model: the bed (up to its canvas, and the gap behind the
  cab), the cab, the bonnet. Shots still hit the drawing, so they now stop on the bonnet too and still go through
  the windows and the gap behind the cab. The scatter round the trucks is unchanged (the swap happens after it);
  one truck by the station sidings that was only a leftover cab box (the rest cleared off the rails) is gone.
- Cars and the farm tractor were checked: their boxes already fit their models.
## 0.20.20 (Red dot replaces the iron sights)
- **An optic now replaces the iron sights** (owner: you could see both): with a red dot or a scope on, the gun's iron
  sights (rear notch/aperture, front post, the Mauler's beads) are hidden, and they come back when it's taken off.
  The gun models keep their sights in their own "Irons" part (`make_gun.py`), which `GunViewModels.dress` hides.
  Third person is unchanged: held guns there don't show attachments yet, so they keep their iron sights.

## 0.20.19 (Sound update: shots pan to their side)
- **You can hear which side a shot (or step, or callout) comes from** (owner: "easy to hear you are getting shot
  but not from where ... I just meant the audio itself"): sounds in the world now pan fully left/right instead of
  halfway, so a shot from your left is clearly in your left ear. The sounds themselves are unchanged.
- The 0.20.18 thwack is taken out again (owner didn't want an extra sound).

## 0.20.18 (Sound update: hear where you're shot from)
- **Getting shot now tells you which way** (owner: "easy to hear you are getting shot but not from where"): with
  today's hurt sound, a short thwack plays from the shooter's side, close to your head, so you can tell which way
  to turn. Falls don't play it. Sound only: no new marker on screen.

## 0.20.17 (Mauler quest moved up)
- **Field Test (kill 3 scavs with a Mauler) now unlocks Gunsmith level 3 instead of level 2** (owner). Level 2 needs
  Zeroing In and Spare Parts; level 3 needs Field Test, Overwatch, Hard Targets and Big Game. Field Test already done
  on an old save stays done.

## 0.20.16 (Sound update: quieter water)
- **The creek and the waterfall are much quieter** (owner: "way too loud"): the creek 14 dB down and heard within
  22 m (was 40), the waterfall 14 dB down and heard within 45 m (was 70); both fade out sooner as you walk away.

## 0.20.15 (Hands on the gun)
- **First-person hands** (owner: "add like a hand model holding the gun"; picked look B of three): black gloves with
  knuckle pads and black sleeves. The right hand wraps the grip (trigger finger along the frame), the left holds the
  handguard or pump with the thumb over the top, and on the pistol it cups the right hand. The forearms follow the
  gun when you aim, sprint or reload. Made by `art_source/scripts/make_hands.py` (`assets/models/hands/hands.glb`),
  checked with `tools/hands_view.gd`. Reloads still move the gun as before (hand animations come later, roadmap).
- **The Mauler points straighter at the hip** (owner: it faced too far left).
## 0.20.14 (AI start inside buildings and patrol them)
- **More AI start inside buildings, and they stay and patrol there** (owner: "AI's can spawn inside buildings and
  patrol around"; picked "indoor guards", same number of AI). Every ground-floor room the AI can walk into now has a
  spawn spot (67, was 33), found by the map generator from the walls and furniture as they stand since the world
  art (`building_rooms`); about 2 in 3 of a zone's AI start at one (was 1 in 2). An AI that starts inside walks
  room to room in its building, sometimes to a loot spot in it (upstairs too), and now and then steps just outside
  round the building before going back in (`Scav.indoor_rooms`, `indoor_patrol` 0.8). In a 3-minute run on the map
  they were in or by their building 83% of the time and most visited 2 or more rooms. AI that start outside patrol
  as before; fights, hearing and numbers are unchanged.
## 0.20.13 (Natural ladders)
- **Ladders climb the way you look** (owner: "make it so that when you are going down a ladder if u are looking down
  and pressing W u go down and if u press W and look up u go up"). On a ladder, W goes up while you look ahead or up
  and down while you look more than about 25° down; S does the opposite. At the top you can turn round, look down
  and walk over the edge to get on the ladder and climb down; at the bottom, W looking down steps you off. Hanging
  near the top with no keys held no longer pushes you back onto the floor. Same controls on a touch stick.

## 0.20.12 (Free kit after a closed tab)
- **Fixed: no free kit on a fresh visit with nothing on you** (owner: "sometimes you can't start with free kit when
  you first open the website and have nothing in your inventory"). Closing the tab mid-raid loses your gear, as
  meant, but the raid was only counted at the end screen, so a free kit taken before that raid still counted as
  "already taken this raid" and the button stayed hidden. Starting a raid now frees up the next free kit. The once
  per raid rule is unchanged (taking the kit and selling or stashing it still needs a raid before the next one).

## 0.20.11 (Brighter indoors)
- **Indoors are easier to see** (owner: "the indoors look a little too dark sometimes ... anything black is like
  unseeable"). The late afternoon look's colour curve (ACES) crushed dark colours to black in the shade; it now uses
  the softer Filmic curve the classic look used, with a little more fill light (ambient 0.9 -> 1.1). Outdoors (sun,
  sky, warm colours, haze) look the same. The classic look file is untouched.
- New tool `tools/render_indoors.gd` renders views inside buildings with any look (for checking indoor lighting).

## 0.20.10 (AI hear gunshots from less far)
- **AI hear gunshots from a quarter less far** (owner: the range AI respond to gunshots was too high). Each gun's
  noise radius reaches the AI at 3/4: Hound 35 -> 26 m, Stinger 25 -> 19 m, Wasp 28 -> 21 m, Mauler 40 -> 30 m,
  Lancer 60 -> 45 m (suppressed halves that again; Raiders still hear 1.5x as far). Solo and online. Footsteps,
  knife, grenades and searching are unchanged, and which guns make AI hurry over (alarm) is unchanged.

## 0.20.9 (Sound update: lower, softer new sounds)
- **Bullets snapping past are lower and softer** (owner: "the bullets coming towards us are kinda high pitched"):
  a dull crack and a low falling whoosh instead of a bright crack and whistle, and 4 dB quieter.
- The other bright new sounds are brought down too (owner: "change a bit of those if everything is too high pitch,
  for the new stuff only"): the metal bullet ping, the grenade pin's ring, the safe's dial ticks, the key turning,
  the coins when buying, and the extract countdown beeps.
- Only 0.20 sounds changed; every sound from before the Sound update (the Wasp's shot included) is untouched.

## 0.20.8 (Sound fix: no sound on the web)
- **Fixed: the web game had no sound at all since 0.20.1** (owner: "I can't hear anything now"). The game made its
  sound buses (World, then Voices, Ambience, UI) while running; Godot 4.5's web audio puts a bus added at the end in
  the wrong place and loses Master, so every sound went nowhere. The buses are now set up in
  `default_bus_layout.tres`, loaded when the game starts, and nothing adds buses while running (smoke test checks).
- On the web the indoor echo and the muffling through walls may be lighter or missing (the browser plays the sounds
  itself and skips bus effects); everything else is the same as on desktop.

## 0.20.7 (Sound update: the mix)
- **Volume sliders per kind of sound:** MIX next to Volume in the pause menu opens a slider each for Effects (guns,
  steps, the world), Voices (the AI's callouts and chatter), Ambience and Menus. Volume stays the master slider.
  Hidden until you press MIX, so the menu stays short on phones. Saved with your other settings.
- **The AI's voices have their own bus** (no indoor echo on them), so you can turn them down without the guns.
- **A cap for busy fights** (web and phones): with 40 sounds already playing, new ones more than 25 m away are left
  out; nothing close to you is ever dropped.
- That's the Sound update's whole list built (0.20.0-0.20.7). Next: the owner's listen-through for changes.

## 0.20.6 (Sound update: UI)
- **Menus have sounds now**, soft and low like the sell sound (owner found a bright ring annoying), on their own UI
  bus (`scripts/ui_sounds.gd`):
  - A soft tick on every button, in the hideout and in the raid.
  - Equipping gear into a slot: a cloth rustle and clack (the old move sound still plays).
  - Buying from a trader: a few coins clinking onto the counter.
  - Opening one of Ming's boxes: a cardboard rip and a soft rising twinkle (the old coin sound still plays too).
  - START RAID: a radio chirp and a low drum hit.
  - The extract countdown ticks each second, higher for the last three.
  - The end of a raid: a soft rising chord when you extract, a low falling drone when you're killed or go missing.

## 0.20.5 (Sound update: ambience)
- **The raid has a background now** (quiet, under the game, for you only; `scripts/ambience.gd`):
  - **Wind** outdoors, dropping low when you go inside.
  - **Birds and insects** in the woods: louder the more trees are around you, gone in the middle of town.
  - **The creek** babbling where it's nearest to you, and **the waterfall** rushing, heard from up to 70 m.
  - **The war far off:** a distant artillery thump rolling in every 25-70 s (fits the lore: Novarra and Exion
    are still fighting out there).
  - **Room tone** indoors: a faint hum and still air.
- Everything fades smoothly as you move between them. It all goes through its own Ambience bus, which gets its own
  volume slider at the end of the update. The loops are set to repeat in code
  (`Ambience.looped`: `.import` files aren't kept in git).

## 0.20.4 (Sound update: voices)
- **New gibberish lines** (cartoony, never real words, like today's callouts; `tools/gen_voice_placeholders.py`):
  - **Muttering:** scavs, Raiders and Bon wandering about mutter to themselves now and then (every 20-50 s), quietly
    and only within 20 m. Snipers on their perches stay silent.
  - **A smug chuckle** when one of them kills a player.
  - **"Grenade!":** the nearest AI shouts a frantic warning 1.6 s before your grenade goes off. Only a sound: they
    don't run or do anything different.
  - None of these use up the callout cooldown, so they never hold back a "spotted" or "cover" callout.
- **Bon has his own voice:** every callout again, deeper, slower and rougher (`audio/voice/bon/`), instead of
  everyone's lines pitched down. Today's lines for everyone else are unchanged.

## 0.20.3 (Sound update: items and guns)
- **Each gun reloads with its own pitch:** today's mag out/in sounds, a little higher for the Stinger (pistol) and
  Wasp, a little lower for the Lancer; the Hound as before, the Mauler's shells as before.
- **Swapping guns** clacks the new one into your hands; **aiming down sights** makes a soft cloth rustle.
- **Meds and drinks:** a bandage unrolls and tears, a medkit unzips and rustles, the energy drink cracks open,
  fizzes and gets gulped. Today's heal sound still plays with them.
- **Grenades:** a scrape and ring as the pin comes out when you get one ready (the throw sound is unchanged).
- (There are no pills or food items in the game yet, so no sounds for them; they'll come with those items.)

## 0.20.2 (Sound update: movement and the world)
- **Movement:** a push-off when you jump, a landing thud that's louder the further you fall, hands and boots
  scuffling over a vault, a knock on each ladder rung, a cloth thump going prone. Today's step sounds on landing,
  vaulting and ladders still play; these go on top.
- **Doors:** wooden doors creak open and thud shut (others hear it, up to 30 m), a locked door rattles when you try
  it without the key, the key turns with a click and a clunk, and the bank vault and bunker doors grind open.
- **Searching:** rummaging when you start searching a container; a safe ticks its dial, clunks and creaks open.
- **Bullet impacts by surface:** a dull puff in dirt, a thock in wood, a ping off metal (cars, metal pieces), a sharp
  chip off concrete and stone, within 40 m. The hit markers you hear when you hit someone are unchanged.

## 0.20.1 (Sound update: hearing where things are)
- **Far-off shots roll in:** a shot more than ~45 m away now also has a dull boom with a rolling echo on top of
  today's shot sound (full from 90 m), so you hear a fight across the map and roughly where it is.
- **Muffled through walls:** a sound with a wall between you and it (shots, steps, voices) comes through dull and a
  little quieter; in plain sight it sounds as before. One ray per sound.
- **A light echo indoors:** under a roof (buildings, the bunker and vault) every sound gets a short small-room echo;
  it's off outdoors and in the hideout.
- **Bullets snap past:** someone else's shot that passes within 3 m of your head cracks and whizzes past (not from
  someone right next to you: you hear their gun).
- Today's shot, step and voice sounds are unchanged; these play on top. All game sounds now go through a `World`
  bus (scripts/hearing.gd), ready for the volume sliders at the end of the update.

## 0.20.0 (Sound update: footsteps by surface)
- **Start of the Sound update** (owner, 2026-10-24: "let's do all this"; plan in the project files, `sound/plan.md`).
  Every sound in the game stays as it is: this update only adds new ones.
- **Footsteps sound like what you walk on:** wood floors (houses, cabins, barn, motel, lofts, the railway sleepers),
  metal (cars, the silo, metal pieces), concrete and tile (roads, pavements, car parks, shops, bank, police, school,
  town hall, station, bunker and vault), water when wading the creek, and a leafy rustle on top inside a bush.
  Grass and dirt keep today's step. The same for scavs, Raiders and other players, so you can tell where they are.
- How it knows: the map now lists each colour's name and each building's footprint with its floor
  (`tools/gen_old_bloxov.py` FLOOR_SURFACE), and `BoxMap.surface_at` looks up the box under your feet (about 7
  microseconds a step). Hearing ranges and how far the AI hears you are unchanged.
- New sounds are made by `tools/make_sounds.py` like the old ones (`audio/steps/`); the old files come out identical.

## 0.19.13 (Dirt banks blend in)
- **The dirt banks round the map blend into the ground** (owner: "they look super unnatural in some places"):
  - Shape: a rounded crest instead of a flat loaf top, a steep body that flares into a gentle grassy foot sinking
    under the ground, and a wavering outline instead of a stretched box.
  - Colour: smooth shading and the same hilltop/slope tint the ground uses, so there's no lighter patch, blocky
    facets or seam where they meet the grass; bare earth only shows on the steepest part (the ground shader).
  - Crater rims get the same smooth, ground-tinted shading.
- **Cover is unchanged:** the crest is as high as before, the body is still too steep to walk up, collision follows
  the new shape (the 0.19.7 "stuck after vaulting in" fix still holds, smoke test), sightline check 528 -> 523.
- Behind the scenes: `make_building.write_glb` takes per-corner normals and colours (`Builder.poly(vnormals=, colors=)`);
  the outdoor models and collision were rebuilt from the current map (they were a step behind 0.19.11's map).
  `tools/hump_views.gd` renders eye-level views of chosen map spots.
## 0.19.12 (Gear slot text)
- **The equipment slots' text matches the item tiles** (owner: the text there wasn't good). A filled slot shows the
  item's short name small in the top-right corner (no more big "PRIMARY / Hound" over the picture), and an empty slot
  shows its name small and dim in the top-left. The ammo, armor and backpack numbers stay big at the bottom right.
  Bodies' gear slots match.

## 0.19.11 (Car windows and under tables)
- **Shots go through car windows and under tables too** (owner picked "every visible gap works"):
  - Street cars: the window band between the body and the roof only stops people; shots go through the windows and
    hit the pillars, the roof and the body. Same for the trucks, the tractor and the minibus's windows all round.
  - 100 kinds of building props (tables, desks, office pods, benches, pews, beds and cots, shelves and racks, the
    junkyard's wrecks and fence, the forklift, the pickup, the gas station canopy, the belfry...): shots and eyes hit
    their drawing, so they pass under tables and between legs, slats and shelves. `make_building.py` writes what
    to hit per building (`<name>_shots.json`, `SHOT_KINDS`); props only a bit rounder than their box (toilets, sacks,
    tyres, sofas) stay as they were.
- **Moving is unchanged:** what shots hit is cut to the boxes that stop people (0.19.8's people-only boxes), so you
  and the AI bump into exactly what you did before, and the AI's paths (navigation bake) use those boxes.
- The 0.19.8 pieces (shelters, fences...) now work the same way: their shot triangles are cut to their boxes too.
- Vaulting sees the people-only boxes, so you vault and climb onto tables, fences and the like as before.
- Cost: about 112k more collision triangles (shots only) and a bigger map scene (2.5 MB to 6.2 MB as text).
- Smoke test: the station square's bus shelter (missing pane, glass, kick plate) and the see-through pieces' counts.

## 0.19.10 (Item names)
- **Item names on tiles are small and sit in the top-right corner** (owner: the text over the items bothered him; picked
  this from four options). They use the plain font at 10 px (smaller for long names) in soft white, instead of the big
  bold pixel font across the top that covered the pictures. Counts stay big at the bottom right.

## 0.19.9 (Backpack picture)
- **The Medium Backpack's picture is now the green camo backpack you see in the game** (owner), rendered from its real
  model (`scav_backpack.glb`) instead of a green-and-orange block model.

## 0.19.8 (Shoot through the gaps)
- **Shots go through the gaps you can see** (owner: "i cannot shoot through these cracks in the bus stop, stuff like
  this needs to be fixed"). Found with a map-wide audit: rays across every collision box that a model draws, looking
  for where nothing drawn is in the way.
  - Bus shelters, farm fences, the hunting stands' rails, market stalls, benches, road signs, the clock and the tents:
    shots (and eyes) now hit their drawing, so they pass through gaps, missing panes and glass (glass never stops a
    shot, as with windows), and hit frames, posts, boards and kick plates.
  - Open railings (galleries, the barn loft, the rails round stair holes upstairs), the graveyard railings and the
    police cells' bars: shots and eyes pass, like barred windows.
  - People still can't walk through any of them: their old boxes stay as people-only blockers (BoxMap `bar_boxes`).
    Floors and ramps (the hunting stands') keep their solid boxes.
- The AI now bumps into those people-only boxes too (including barred windows), and the navigation bake counts them,
  so scavs walk round a fence instead of trying to squeeze through its gaps.
- `make_outdoor.py`: `SEE_THROUGH` kinds; `gen_old_bloxov.py`: `PEOPLE_KINDS` and `people=True` boxes.

## 0.19.7 (Stuck in the dirt fix)
- **Fixed: vaulting into a dirt bank got you stuck inside it** (owner's playtest: his friend jumped at a bank by the
  south woods and ended up inside). Map collision is a skin of triangles that stops you from both sides, and from
  inside a bank or rock that skin looked like a top to land on, so the vault planner sent you into it. Vaults and
  the step-up now ignore surfaces seen from behind (at that bank, 160 of 181 possible vaults used to end inside it;
  now none do). Banks are slopes you walk up; you can still vault and climb rocks, walls and cover as before.
- **Safeguard: stuck inside something? You're put back out.** Twice a second the player checks whether they're
  inside the map's collision (a rock, a bank, a wall), caught in its skin or walled in by it. Two checks in a row
  and you're moved to the nearest free spot (on top of it, or beside it, within 5 m). Crouching under an overhang
  that's open to one side doesn't count. (`BoxMap.stuck_inside` / `free_spot`.)
- Needs Jolt's ray face index (`physics/jolt_physics_3d/queries/enable_ray_cast_face_index` in project.godot): it
  tells which way the triangle a ray hit faces.
- Smoke test: the `old_bloxov` section vaults at that bank from every side; a new `stuck` section buries the player
  in a lump and checks they get out.

## 0.19.6 (Inventory glow)
- **New inventory and stash look** (owner: the old one looked a bit plain; picked look B, "Glow", from three options
  drawn on the real screen; the layout stays as it was). Items are dark tiles with their rarity colour rising from
  the bottom and a thin edge, instead of a tinted block with a thick bright border. Grids are flat and dark with faint
  lines and a dot at each corner. Gear slots match.
- **Bigger cells** (44 to 48 px), easier to read and to tap on a phone. The gaps between the panels are a little
  narrower so the hideout still fits the screen with the trader open.
- **Item names in the HUD's pixel font** (on tiles and gear slots) instead of the plain default font. A name too long
  for a 1-cell tile squeezes its letters, and the few still too long ("Bandage") use the small plain font, so no name
  is cut off.
- `tools/inventory_view.gd` takes a screenshot of the hideout's inventory screen with some loot in it.

## 0.19.5 (Vault ramp gap)
- **Fixed: a gap round the town hall's vault ramp.** Going down the ramp (once the ghost cloth had tripped), your eyes
  passed a 1 m band between the hall's floor and the vault's ceiling that had no walls, so you could see out under the
  whole map. The shaft is now walled all round in that band (gen `th_vault`, vault model and far mesh rebuilt).

## 0.19.4 (Item pictures)
- **Every item has a picture** (owner, like Tarkov and Arc Raiders; picked look C: a slight angle with a thin dark
  edge so it reads on every rarity colour and on a phone). Shown in the inventory, stash and container grids, the
  gear slots (and a gun's attachment slots), the trader's stock rows and the quest hand-in window. Tiles now show the
  short name along the top and the count at the bottom, over the picture; a turned item's picture turns with it.
- Guns and attachments use their real models; the other 51 items got small block models of their own
  (`tools/item_models.gd`, no real brands). `tools/render_icons.gd` renders them all to `assets/icons/items/`
  (88 px per grid cell); re-run it after adding an item. The smoke test checks every item has a picture of its size.
  `tools/icon_sheet.gd` draws a sheet of tiles for comparing looks.

## 0.19.3 (Loading screen)
- **A real loading screen** (owner picked option B, "map vista"): START RAID shows a shot of Bloxov Frontlines in
  the late afternoon look, the map's name, a random gameplay tip and ENTERING THE RAID. It replaces 0.18.10's plain
  plate. The web build can't draw while the raid loads, so it's a still picture (no moving bar). The raid then
  keeps the same screen (same tip) up for its first second while it settles and fades it out, so you no longer drop
  into the first laggy frames. (`scripts/loading_screen.gd`; picture `assets/textures/loading_battlegrounds.jpg`.)

## 0.19.2 (Graphics settings)
- **Graphics: LOW / MEDIUM / HIGH** in the pause menu (owner, for web, phones and weak laptops; three big buttons,
  easy on a touch screen). Saved with the other settings; phones start on LOW, everything else on HIGH.
  - HIGH: as before (sun shadows to 60 m, buildings switch to their far mesh 70 m out, full render scale).
  - MEDIUM: shadows to 40 m (smaller shadow map), far meshes from 56 m, 3D drawn at 85% scale.
  - LOW: no sun shadows, far meshes from 45 m, 3D drawn at 70% scale (the HUD stays sharp).
  - Measured with `tools/perf_view.gd -- graphics=0/2` (32 views): LOW averages 596 draw calls against 869 on HIGH
    (-31%), and the busiest view 1.2M triangles instead of 2.1M.
  - Looks only, never what you can see through: bushes, grass tufts and the haze are the same on every setting.

## 0.19.1 (Late afternoon)
- **Raids get the new look: late afternoon** (owner picked option C): a lower, warmer sun with longer shadows, a pale
  warm horizon, a light distance haze and less saturated colours. Looks only; the haze is thin and the AI's sight
  doesn't use it. Today's look stays saved (`assets/looks/classic.tres`) and comes back by pointing `Look.current`
  at it. Cost measured with `tools/perf_view.gd` (32 views): about 3% more draw calls on average (longer shadows
  reach a few more things), frame time the same.

## 0.19.0 (Look update starts: the current look is saved)
- **The Look update starts** (0.19: the final lighting, graphics settings, loading screen). First step, as the owner
  asked: **today's look is saved** as `assets/looks/classic.tres` (sky, ambient light, colour grading, sun, cloud
  colour), so it can always be put back. A raid now takes its lighting from a look file (`scripts/look.gd`,
  `Look.current`), so switching looks is one line. Nothing looks different yet.
- Four new lighting options to pick from (`assets/looks/options/`: overcast, late afternoon, muted midday, smoke
  haze), rendered on the real map. `tools/render_views.gd -- look=<file>` renders any look.

## 0.18.12 (half the draw calls)
- **About half the draw calls on Bloxov Frontlines** (owner: "the whole game just feels kinda laggy"), measured
  with the new `tools/perf_view.gd` (a real raid at 1280x720, four places, eight directions each): the busiest
  view went from 3,045 draw calls to 1,464, the main street from 2,736 to 1,349. Web and phones are held back by
  draw calls most. Looks only: collision, the AI and loot are unchanged.
  - Doors cast no shadow (they sit in their wall's shadow anyway; each shadow was two more draw calls).
  - Doors and loot containers with a roof over them (inside a building) stop drawing past 40 m; outside they keep
    0.18.11's 150 m and 100 m. From farther you'd only see them through a doorway or window.
  - The AI's clothes are merged into one mesh per moving part (body, each leg): a scav was about 10 meshes, now 5.
  - Sun shadows reach 60 m instead of 100 m (sharper up close, too).

## 0.18.11 (fewer draw calls far out)
- **Doors stop drawing past 150 m and loot containers past 100 m** (owner: "give my game more fps"), shadows
  included: out there they're a few pixels tall but each cost a draw call or more. Measured on Bloxov
  Frontlines (1280x720, from a fixed spawn): the busiest view went from 3,413 draw calls to 2,426 (-29%), the
  next from 2,765 to 2,085. Web and phones are limited by draw calls, so this is where they gain most.
  Looks only: collision, the AI and loot are unchanged. (`PixelModel.hide_beyond`.)

## 0.18.10 (START RAID doesn't look frozen)
- **Pressing START RAID shows a loading plate** (owner: "lag when going into raid?"): the raid scene and the map take
  a couple of seconds to load and the game can't draw a frame while they do, so the hideout sat there looking dead.
  The plate goes up and gets two frames to draw before the load starts.
- **The map is warmed in the background** while you're in the hideout, where the machine has threads, so there's
  about a second less to wait on the press. The web build is exported without threads, so there it only gets the
  plate (loading on the main thread there would hitch the hideout instead).

## 0.18.9 (Kill feed)
- **Kill feed** (owner): a short list top left of who killed whom, fading away after a few seconds (the last 5 at
  most). Your kills are brass, a kill you were on the wrong end of is red. Online every player death goes to the
  whole raid, so you see who got who; the AI's names are plain ("Scav", "Raider", "Bon") and other players' names go
  through `NameFilter` before they're shown. Top left so it doesn't sit under the quests or the extract list.

## 0.18.8 (Breakable windows)
- **Windows break** (owner): the 71 panes still glazed round the map are the map's now, not part of the building
  models, so a shot, a vault or a shove through one breaks it, with the sound of it going (a new `audio/glass.wav`).
  Shots were never stopped by glass and still aren't: one passing through takes the pane with it. Online, a break is
  sent to everyone in the raid by pane number. Pipeline: `make_building.py` leaves whole panes out of the model and
  lists them in `art_source/buildings/<name>_panes.json`; `gen_old_bloxov.py` puts them in the map (`window_panes`).
- **What a gun is before you buy it** (owner): hovering a trader's stock row, or tapping its name on a phone, puts
  that item's details in the panel below: the gun's slot, damage, rate of fire, magazine, stat bars and description.

## 0.18.7 (The waterfall end of the map)
- **The waterfall room's roof and walls are fixed** (owner: "the model is messed up"): the knoll's skin boulders were
  poking in through the room's ceiling and walls as big grey spikes. No skin or top boulder reaches into the room
  now (it's thinned, then dropped), and the room's walls are drawn as plain slabs flush with their collision, so you
  no longer stop short of a wall that looks further away.
- **More rock at that end of the map** (owner: "that end of the map needs like some more rocks or smth to make it
  look more natural"): six outcrops along the map's west edge north and south of the knoll, and three boulders out
  from its foot, so the cliff reads as part of a rocky edge instead of one lump in the grass.

## 0.18.6 (The ghost cloth trips)
- **The ghost cloth over the bunker ramp fades once someone goes through it** (owner): the first player or AI to walk
  in trips it and it's gone for the rest of the raid, so the next one in sees the ramp (and that someone's down
  there). Every game sees who walks in, so it works online without sending anything. The runner is its own material
  in the town hall model now ("runner"); `scripts/ghost_cloth.gd` sits on the model over the hole.

## 0.18.5 (Vault ceiling)
- **Bon's vault ceiling doesn't flicker** (owner's screenshot: stripes across the ceiling under the town hall): the
  vault's model draws its ceiling at the same height as the map's ceiling boxes there, and the two fought over which
  is in front. The boxes are still solid but no longer drawn.

## 0.18.4 (Searchable props, better safes)
- **Anything that looks lootable is lootable** (owner: "dont make fake loot spots"): the filing cabinets, drawers,
  nightstands, dressers, trunks, toy chests, footlockers, lockers, tool chests, coolers, freezers, ammo crates and the
  small safes the building models draw (104 of them) are containers now. Each is the size of the drawn piece, has no
  model of its own, rolls light loot (1-2 things, a nightstand 1, the small safes 1 from the safe table, lockers 1-3)
  and takes the loot of the place it's in. `tools/gen_old_bloxov.py` PROP_LOOT (box kind -> table, name, roll);
  `LootContainer` `prop` metadata.
- **Safes are worth opening** (friend's playtest: the waterfall, the vault and Bon's safes gave armor and a couple
  of rare goods): a safe holds 2-3 things (was 1-2), less armor and helmets in the safe table (large backpacks, which
  never fit, are out), and the waterfall room's safes have their own loot (gold, rings, crystals, more epic and
  legendary). Economy sim (500 runs): safe $10.9k -> $19.6k, waterfall $22.9k -> $49.2k, bank $41.5k -> $97.5k (5
  more containers), bunker $76k -> $107k; every container on the map $328k -> $678k (twice as many containers).
- Smoke test: the leaves check stands the player on open ground first (it hit the target dummy depending on where
  earlier sections left the player).

## 0.18.3 (Hitboxes match the map)
- **Rocks, earth banks, crater rims, rubble and the derailed train collide as drawn**, not as the big boxes under
  them: no more invisible walls over a rock or the leaning engine, the tank cars are round, and the hump on the road
  by the offices is the bank itself (walk up it instead of hitting a hidden wall).
- **Mortar craters:** you walk in and out over the rim (it was 8 blocks you got stuck on).
- **Tree trunks** are as thick as they're drawn (shots between close trees go through the gap).
- **Every bush is walk-through** and slows you down inside it (players and AI). Bullets go through bushes (the AI's
  too); the AI still can't see you through one.
- **Jumping:** about 1 m high (was 0.65 m), a press just before landing or just after stepping off an edge still
  jumps, ordinary jumps don't slow you when you land, and low ledges (kerbs, rubble, up to 35 cm) are stepped onto.
- **Barred windows** (gun store, bank and police ground floor, the boarded farmhouse) can't be climbed or jumped
  through; you can still shoot through them.
- **Waterfall:** the two stones in front of the cliff on the way in are gone.

## 0.18.2 (Gun model polish)
- **Owner's picks:** Hound A (wood), Stinger C (tan frame, black slide), Wasp A, Mauler A (wood pump), Lancer C (olive).
- **Real iron sights on every gun:** a rear notch with the front post sitting in it (light dots on the post, three dots on
  the Stinger), a ring aperture on the Wasp, a hooded post and a leaf sight on the Lancer (no more square block), a
  front and middle bead on the Mauler.
- **Wasp:** slimmer barrel and handguard (the fat barrel is gone).
- **Red dot remodelled:** a low housing with a clear window, so aiming shows only the red dot through clean glass.
- **Scopes remodelled:** rounder tubes, tapered objective bells, power ring, rubber eye cup, turret caps and rings.

## 0.18.1 (Gun models)
- **Real models for all five guns**, in first person and in everyone's hands: the Hound (wood and blued steel), the
  Stinger (black polymer pistol), the Wasp (classic SMG with steel struts), the Mauler (black pump with a side saddle
  of shells) and the Lancer (wood army rifle). Three looks were made for each (option sheets in the project files);
  these are the picks for now.
- **Scavs, Raiders, Bon and other players hold the gun they actually carry** (online, the gun you have out is sent with
  your movement, so others see a Stinger when you switch to it). Before, everyone held the same drawn-in rifle.
- **Attachments are real models too:** red dot, 4x and 8x scopes, suppressor, choke and foregrip; the extended mag
  stretches the gun's own magazine. Aiming lines up with each gun's own iron sights or optic.
- Models are built by `art_source/scripts/make_gun.py` (no Blender needed); same mechanics and numbers as before.

## 0.18.0 (the World art update: the whole map remodelled)
Everything built on the World art branch since 0.17.0 goes live at once. The map's layout is the same, but every
building and almost everything outside now has a real model instead of gray boxes.
- **Every building modelled, inside and out (37 of them):** gas stations, shops (laundromat, shoe store, burned-out TV
  shop, facing the street now), school, pharmacy, gun store, the rich houses on the hill, offices (Korven
  Engineering), town hall with Bon's crew living in it and its vault under the floor, bank, police station with a
  custody block, FreshWay grocery, church with its bell tower, graveyard and crypt, the Last Stop Motel, the farm
  (farmhouse, barn with hayloft, silo, machine shed), three cabins in the woods, and the bombed old quarter (train
  station, goods depot, signal box, diner, old gas station, garage, junkyard with its crane and crusher, old houses).
  Rooms are furnished, many have washrooms, windows have glass (some smashed), and loot boxes look like what they
  are in that room (medicine cabinets, lockers, filing cabinets, wardrobes...).
- **Doors:** inner doorways have doors. Press F to open or shut one; the AI opens them too, and online everyone sees
  the same door. About half the doorways have no door or a wrecked one.
- **Outside:** textured ground (three grasses, mud, scorched earth round craters), smooth asphalt roads with lines,
  car parks, street lamps, power lines, road signs, kerbs and paths to the doors; the town square with its fountain;
  real trees and swaying bushes (small bushes you walk through still hide you from the AI, big ones are solid cover);
  cars in four types, burnt wrecks, junk and ruins as real models; the railway with its bridge, boxcars and a derailed
  train; the creek with flowing water starting at a waterfall; set pieces (checkpoint, trench, campsite, hunting
  stands, the farm's fields, hay bales); a border fence with the land carrying on outside the map; extract points
  marked with a camp and a radio mast.
- **Secret room:** behind the waterfall, on the creek's east bank, there is a hidden room with safes.
- **Cover:** about 140 new pieces of cover (ruined walls, containers, earth banks) so you can't be sniped from the
  spawn hill across the whole map; hay bales are new cover too.
- **Moved:** the school sits up by the hill houses, the shops took its old spot (with a car park), the town hall is
  4 m further back. The depot has 2 more loot spots.
- **Sky and light:** clear day with blocky pixel clouds.
- **Speed:** far-off buildings and trees switch to simple versions and shadows are cheaper, so the new map runs about
  40% lighter than it did before that pass. It is still heavier than the old gray-box map, so slow PCs and phones
  may notice it.
- No changes to guns, AI, loot tables or prices.

## 0.17.13 (owner's batch: stash fixes, loading guns, leaves, spawns, quests tab)
- **Load and unload guns in the stash:** right-click (or hold) a gun in the hideout for **Load** / **Unload**, or drag
  rounds onto a gun. Loading takes rounds from your stash first, then what you carry. In a raid you still reload.
- Putting an attachment on your gun (or equipping something) no longer scrolls the stash back to the top.
- Attachments on a gun you loot from an AI (Bon's, a Raider's, a scav's) count as **found in raid**, and stay found
  when you take them off. A bought attachment put on a found gun doesn't become found.
- Ming's boxes were already never found in raid; the smoke test now checks it.
- **Tree tops block the AI:** the AI can't see you or shoot you through the leaves any more. (You and your bullets
  still pass through them, like before.)
- **Spawns:** online, a raid with only your squad always started at the same spawn point (the slots were handed out
  1, 2, 3... per squad, so with one squad only the first point was ever used). Now every spawn point gets used
  evenly. Solo raids were already even (a random pick from all 8).
- **Duo extracts:** you and your partner always get the same extracts now (they were picked from where each of you
  stood, a step apart, so one near the limit could differ).
- The dead scav's backpack: its loot hitbox now sits on the model (it was off to one side).
- **QUESTS tab** on the inventory screen in a raid: press your inventory key and switch to QUESTS to see your quests.
- Lore and roadmap: the escape vehicle, the safe haven and prestige written in as a planned later feature.

## 0.17.12 (scav body = the backpack; owner asked)
- A dead scav (or sniper) leaves its body exactly as before (name, loadout slots, loot), only shown as its backpack
  lying on the ground; no second container any more. Raiders and Bon keep the old body bag.
- Opening it swings open the backpack's own dark green flap with the grey button (the extra lid piece is gone).

## 0.17.11 (dropped backpack lies flat, lid in the backpack's own camo; owner asked)
- A dead scav's backpack now lies on its back on the ground instead of standing up.
- The lid uses the backpack's own camo texture, and the grab handle sits on the lid, so it opens with it.

## 0.17.10 (scavs drop their backpack, backpack lid opens; owner asked)
- A scav that dies drops its small backpack on the ground beside its body (on whichever side isn't against a wall).
  Its loose loot is inside the backpack now; its gun, armor and helmet stay on the body. Snipers wear one too.
- Opening a dropped backpack swings its lid open; leaving it (closing the screen or walking off) swings it shut.
  Online, everyone in the raid sees the lid move. The lid is a simple placeholder piece on the current model until
  the final backpack art.
- Smoke test: a dead scav's backpack lies on the ground with loot in it, the lid opens and shuts, and online the
  other player gets the backpack and sees its lid move.

## 0.17.9 (AI always shoot first; owner asked: a Raider ran off the moment it saw him)
- When a fight starts, the first thing every AI (scavs, Raiders, Bon) does once it sees you is stand and open fire
  for 2-3 seconds. Before, a Raider that spotted you after a quiet spell could roll a flank and run off to a hidden
  spot without shooting, and one that spotted you from beyond its range ran for cover; both looked like running away.
  Flanks, cover runs and pushes still happen, just after that opening volley. Out of range it now moves up instead.
- A teammate that's just about to open fire on you isn't sent off to flank by another AI either.
- Unchanged: badly hurt AI still go for cover first, and one sniped from beyond its range by someone it can't see
  still hides (0.15.26).
- Smoke test: a Raider set to always flank, 20 m and 50 m off, shoots before any flank or cover run.

## 0.17.8 (no more hitch when shooting; owner reported stutters before/when shooting)
- Every muzzle flash (yours and the AI's) lit up the area with a real light for a split second. The web renderer
  has to build extra shaders for everything that light touches the first time, which froze the game for up to a
  second on the first shots of a raid and whenever a gun fired near something new; while lit, everything near it
  was also drawn twice. The flashes stay, without the light: smoother on phones and slow PCs too.
- Tracers and impact puffs are now drawn once, too small to see, at raid start, so their shaders are ready before
  the first shot instead of being built mid-fight.

## 0.17.7 (mouse no longer stutters on fast turns; owner's friend reported it)
- Turning the mouse fast could stutter and stop turning until you slowed down (Chrome and Firefox). A glitch
  filter from 0.1 threw away every mouse move over 200 pixels, and a fast flick on a high-DPI mouse (raw input
  is on) easily passes that in one frame. Now only a lone jump far bigger than the move before it is ignored
  (the Chrome glitch it was made for), never two in a row, so real fast turns always go through.
- Smoke test: a fast turn is used in full, a lone glitch jump is dropped, a flick from rest loses at most one move.

## 0.17.6 (scav backpack turned around; owner asked)
- The scav backpack faced the wrong way (its back side pointed out). Turned 180 degrees so the straps sit on the scav.

## 0.17.5 (Esc closes the pause menu, $50k start, scav backpack, one tab at a time; owner asked)
- Escape in the pause menu closes it (it did nothing before, only a click got you out). In the browser it shows
  "Click to keep playing" (a browser only gives the mouse back on a click) and the game stays paused until then.
  With LEAVE RAID's question open, Escape goes back to the menu.
- New players start with $50,000 (was $15,000). Existing saves keep their own money and everything else.
- Every scav wears the small backpack (model by the owner's friend, `assets/models/characters/scav_backpack.glb`).
  Looks only: what scavs drop is unchanged.
- The free kit adds a small backpack (sells for $0, like the rest of the kit).
- Only one browser tab plays (TabLock, a Web Lock): every tab kept its own copy of the profile and saved all of it,
  so a second tab could take the same gear into another raid and keep it if the first died, or hand a copy to
  itself online. Any other tab now shows "Bloxov is already open in another tab", never saves, and starts by
  itself (reading the fresh save) once the first tab closes.
- Smoke test: scavs wear the backpack, $50k start, an old save keeps its money/stash/loadout/stats, the free kit's
  backpack, and the tab lock off the web.

## 0.17.4 (Bon keeps shooting on his breaks, flanks again; owner asked)
- Bon opens fire as soon as a break between chases starts and keeps firing through it (standing or stepping aside),
  so he's never just standing there.
- Bon flanks again (30% of lulls, as before 0.17.3). A flank that finds no hidden spot still never sends him to cover.

## 0.17.3 (Bon the juggernaut; owner asked)
- Bon never takes cover: no ducking to reload or when shot, no hiding when sniped from far away, and he doesn't play
  safe when badly hurt. He chases from 45 m (was 30), walking at you and firing, and no longer flanks.
- He doesn't chase non-stop: after 3-5 s of chasing he stops for 1.5-2.5 s, standing and firing or (half the time)
  stepping a few meters to one side while firing, then comes on again. His guards fight as before (cover included).
- Smoke test: Bon never takes cover, doesn't play safe when hurt, and pauses between chases.

## 0.17.2 (found-in-raid only for quest items, steady trader column; owner asked)
- The found-in-raid mark now only matters for items an open quest wants (e.g. bandages for First Aid). Everything
  else stacks together again, found or bought (ammo too); stacking a found stack with a bought one makes it unfound.
  The "(found in raid)" note only shows on items a quest wants.
- The trader column keeps one width for every trader (the widest one's) instead of resizing when you switch tabs;
  its scroll bar always shows.
- Smoke test: the PvP section ignores the raid's AI hitting the target (made it flaky).

## 0.17.1 (playtest fixes: LEVEL UP, quest tracker, damage after armor, ammo names; owner asked)
- Traders get a **LEVEL UP** button: once a level's quests are done (and, for the Gunsmith and Supplier, its money
  spent with them), press it to level the trader up and unlock the new stock. Until the money is spent the button
  says how much is left. The hideout says when a trader can level up. Fixed: the "spend $X more" hint showed the
  level 2 amount even at level 2. Old saves keep the levels they had.
- **Quest tracker** in the pause menu: a panel beside it lists your open quests with progress, and what this raid
  adds once you extract (e.g. "+2 when you extract").
- Online, your damage number on another player now shows what the hit really did **after their armor** (their game
  reports it back). Numbers on AI were already after armor, solo and online.
- Ammo is named after its gun: Hound Rounds, Stinger Rounds, Wasp Rounds, Mauler Shells, Lancer Rounds.

## 0.17.0 (World art update starts: neutral lighting baseline)
- New lighting for raids, the base the World art models get built against: a calmer, less saturated sky, a
  slightly warm sun with a bit more contrast, weaker blue sky light (the map no longer looks washed-out and
  mint-green), and a small overall saturation cut. No gameplay change.
- `tools/render_views.gd` renders a few fixed views of the map for comparing art and lighting changes.

## 0.16.14 (quest hand-in window; owner asked)
- HAND IN on a quest opens a window: your found-in-raid items that count on the left, the trader's box on the right.
  Tap an item to put it in the box (tap again to take it back), then HAND IN. You can hand in part of a quest
  (e.g. 1 of 2) now and the rest later; progress is kept.

## 0.16.13 (trader quests; owner asked)
- Trader levels now come from **quests** instead of spending (owner: "quests instead of buying items to unlock items").
  Each trader's tab lists the quests for their next level, with progress, rewards and a HAND IN button.
  - Gunsmith level 2: Zeroing In (kill 5 scavs), Spare Parts (hand in 2 attachments), Field Test (3 scav kills
    with a Mauler), plus $15,000 spent with him. Level 3: Overwatch (2 snipers), Hard Targets (3 Raiders), Big
    Game (Bon), plus $40,000 spent.
  - Medic level 2: First Aid (hand in 3 bandages), House Call (extract 3 times). No money needed.
  - Supplier level 2: Packing Up (extract with $10,000+ of loot), Scrap Run (hand in 2 armor vests or helmets),
    plus $5,000 spent.
  - Kills and extracts only count once you get out alive. Each quest pays $1,500-$10,000. No player-kill quests.
- **Found in raid:** loot from containers and bodies is marked "found in raid" (shown in its info). Only found items
  can be handed in, so buying the item doesn't work. Found stacks don't stack with bought ones.
- Names and quest text are placeholders until the owner renames them. Levels reached by spending before this
  update go back to level 1 until their quests are done (what you already bought stays).

## 0.16.12 (the valuables trader is Supreme; owner named it)
- The trader who buys valuables and keys (was "Fence", a placeholder) is now called Supreme.

## 0.16.11 (spectate after extracting; owner asked)
- Online, after you extract while a teammate is still in the raid, the end screen has SPECTATE <NAME> too (before,
  only after dying). Same over-the-shoulder view; when they're out, the end screen comes back.

## 0.16.10 (drag items out to drop them; owner asked)
- In a raid, dragging one of your items (or something you're wearing) out of the inventory onto empty space drops it
  on the ground, like right-click > Drop. Letting go on or between the panels does nothing. The hideout has no
  ground, so there the item just goes back.

## 0.16.9 (scavs hit players online; owner's report)
- Online, AI shots now actually hit players. Each player is a stand-in body on the server, and that body was paused,
  which (Godot default) also took it out of physics, so every scav bullet passed straight through. It stays in
  physics now. Online AI will feel a lot more dangerous: this is the intended damage, it just never landed before.

## 0.16.8 (damage numbers online; owner's report)
- Online, damage numbers (settings toggle) now show when you hit an AI or another player, like they do solo. The
  server sends the damage with the hit confirm: an AI's real damage taken, a player's before their armor.

## 0.16.7 (free kit items sell for $0; owner asked)
- Free kit items can be sold again, for $0, so you can clear them out of your inventory (before, traders refused
  them). The item info says "free kit: sells for $0".

## 0.16.6 (nothing in the free kit sells; owner asked)
- The free kit's 30 rounds and bandage are marked as free kit items too, so nothing from the kit sells. They only
  stack with other free kit items (bought or found rounds stay separate and sellable), and they keep the mark when
  moved, split, dropped, saved, or used and cancelled.

## 0.16.5 (free kit pistol sells for nothing; owner asked)
- The free kit's Stinger is marked as free kit gear: traders won't buy it (the item info says so). A Stinger you
  find or buy still sells as normal. The kit's 30 rounds and bandage still sell (about $480; with one kit per raid
  that's not worth farming).

## 0.16.4 (free kit once per raid; owner's report)
- The free kit can only be taken once per raid: after taking it you have to go on a raid (solo or online) before
  you can take another. Before, you could take it, sell it and take it again for endless money.

## 0.16.3 (free kit online; owner's report)
- Online, the free kit button reads **TAKE FREE KIT**: it puts the pistol, 30 rounds and bandage on you and you
  stay online, so you can queue with your party. Offline it's still RAID WITH FREE KIT (starts a solo raid).
  Same rule as before: only when you carry nothing at all.

## 0.16.2 (Ming's mystery boxes; owner asked)
- New trader tab **MING**: Uncle Ming keeps the outpost entertained with mystery boxes. Pay, and one random item
  from the box goes to your stash. Every box shows its odds before you buy.
  - **Gun Box** $12,000: Stinger 30%, Wasp 25%, Mauler 20%, Hound 15%, Lancer 10%.
  - **Gear Box** $10,000: light armor 30%, old helmet 25%, medium backpack 20%, large backpack 9%, heavy armor 8%,
    combat helmet 8%.
  - **Loot Box** $3,500: a common 30%, uncommon 30%, rare 25%, epic 12% or legendary 3% valuable.
  On average a box gives back a little less than it costs (a money sink), but it can skip trader levels or land
  loot-only gear.
- Earned money only: Ming never takes the future premium currency (STORE_RULES.md section 5). Casino games
  (blackjack, slots, coin flips) are left out on purpose, since they count as simulated gambling for age ratings.
- The trader tabs are smaller so five fit.

## 0.16.1 (price pass; owner OK'd raising gear prices about 5x)
- Gear costs about **5x more**: guns, attachments, ammo, meds, armor, helmets, backpacks and drinks (Hound $12,500,
  was $2,500; Lancer $22,500; bandage $500; rifle round $15). Valuables and keys keep their values, so loot stays
  exciting and a good kit costs about 2-3 normal raids (`tools/economy_sim.gd`). Gear you find sells for more too
  (still 60%).
- New profiles start with $15,000 (was $3,000). The free kit is unchanged.
- Trader levels and stash upgrades scaled with it: Gunsmith level 2 at $40,000 spent, level 3 at $120,000; Medic
  level 2 at $5,000; Supplier level 2 at $10,000; stash upgrades $50,000, $120,000, $250,000.

## 0.16.0 (Economy update starts: traders and stash upgrades; owner's plan)
- The one trader is now four, each on its own tab: **Gunsmith** (guns, ammo, attachments, grenades), **Medic**
  (bandages, medkits), **Supplier** (armor, helmets, backpacks, energy drinks, stash space) and **Fence** (buys
  valuables and keys, sells nothing). Names are placeholders until the owner picks them.
- **Trader levels:** spending money with a trader levels them up and unlocks more stock. Gunsmith: Stinger, Wasp,
  Mauler, red dot, choke at level 1; Hound, rifle rounds, foregrip, extended mag, grenade at level 2 ($15,000
  spent); Lancer, sniper rounds, scopes, suppressor at level 3 ($40,000). Medic: medkit at level 2 ($3,000).
  Supplier: medium backpack, light armor, old helmet at level 2 ($5,000). Locked items show the level they need.
- Selling: right-click still sells anything; it goes to the trader that buys that kind (gear 60%, valuables full
  value, same as before).
- **Stash upgrades:** a new stash is 8 x 20 (was 8 x 30; saved stashes keep their size). The Supplier sells
  +10 rows for $25,000, $60,000 and $120,000, up to 8 x 50. Earned money only.
- Prices are unchanged in this version; the price pass for "a good kit costs 2-3 raids" comes next.
- New dev tool: `tools/economy_sim.gd` rolls the real map's loot thousands of times and prints what raids earn
  next to what kits cost.

## 0.15.30 (map label fix)
- Full map (M): the SHOPS name in town sits above its building now. It was hidden under the "Town Road" extract
  name. Found running the game through godot-mcp on the owner's PC.

## 0.15.29 (PMC dog tag; owner asked)
- A player killed online by another player drops their dog tag, named after them ("Tavish's Dog Tag"), in its own
  Dog Tag slot at the top of their body's loot window. No tag if the AI (or anything else) killed them. The name
  stays on the tag in your stash, and it sells for $2,500.

## 0.15.28 (online raid fixes; owner's playtest)
- Online hit registration: shots at AI are checked where the AI was on your screen (like other players already
  were). Before, the server checked where the AI was right then, so shots at a moving AI (often the first few,
  while it ran for cover) missed. Shots that arrive bunched up over the internet all count now (the fire-rate
  check dropped some of a full-auto burst).
- Online you hear other players shoot (their gun's own sound, quieter with a suppressor) and see the tracer.
- AI that lose you up close and can't get to where you were now hunt for you (30 s) instead of a 5 s look round.
- RAID WITH FREE KIT (replaces the Free kit button): starts a solo raid with a pistol, 30 rounds and a bandage.
  Only shows when you carry nothing at all (nothing equipped, nothing in your pockets, backpack or secure pocket).

## 0.15.27 (Wasp mag; owner asked)
- The Wasp holds 25 rounds (was 30), 35 with an extended mag (was 45).

## 0.15.26 (AI run from snipers; owner picked it)
- An AI shot from beyond its own shooting range (about 70 m, e.g. a Lancer) that can't see the shooter runs off to
  a hidden spot farther away, then lies low for 20 s watching that way before it goes looking. If it sees you in
  range it fights as before: shooting back comes first. Closer fights are unchanged.

## 0.15.25 (AI change from 0.15.24 reverted; owner)
- Back to how AI reacted before 0.15.24 when shot by someone they can't see (the owner meant something else). The
  softer sell sound stays.

## 0.15.24 (AI shot from out of sight, softer sell sound; owner asked)
- An AI shot by someone it can't see (too far, or hidden) gets out of the line of fire into cover first, then goes
  looking for the shooter. Before, it walked straight at them in the open. It doesn't run away (owner, 0.12.32).
- The sell sound is softer and quieter: two low notes instead of the bright coin ring.

## 0.15.23 (Bigger safes, patrols start differently; owner asked)
- Safes are 4x4 (were 3x3), so a large backpack found in a safe fits instead of being rolled again.
- AI start each raid facing a random way and wait a random 0-8 s before their first patrol stop, so they don't all
  set off together the same way every raid. Fights are unchanged.

## 0.15.22 (Richer bank vault; owner asked, numbers ours)
- Bank vault safes: the Holy Grail 3% each (was 1%; the bunker stays 1%), and the golden toilet about 6% each (an
  extra 3% on top of every safe's 3%).

## 0.15.21 (Never-empty safes, swap any item; owner reported)
- A safe could come up empty: when it rolled something too big to fit (a large backpack is 4x4, a safe 3x3), the
  item was lost. Rolls that don't fit are rolled again, so no container is ever empty.
- Dropping an item onto another works the same for every item: it goes where you drop it (or elsewhere on the item
  under the pointer), and whatever it covers moves out of the way, to where your item came from or any free space.
  A grenade dropped on a medkit now swaps; before, it only worked when each fitted the other's exact spot.

## 0.15.20 (Build fix)
- 0.15.18 and 0.15.19 didn't deploy: the SORT button's "SURE?" reset timer could fire after the stash screen was
  gone, and the web build stops on that error. The timer now goes away with the button.

## 0.15.19 (Drop option, scav backpacks, rare loot; owner asked)
- Right-click an item while looting (a crate, a body) now offers "Drop" (on the ground) as well as "Put in".
- Scavs wear a small backpack 7% of the time, so their body has one to loot (the friend's backpack model comes later).
- The golden toilet is rarer: only in safes, 3% each (it used to come from any legendary roll, about 7% of safes,
  and the antiques house).
- The Holy Grail is only in the bank vault and the town hall bunker: 1% in each safe there (was 15% in a town hall
  locker and 5% in the vault).

## 0.15.18 (Playtest batch 2; owner asked)
- Keys: the bunker key only comes off Bon now (no more in town hall or police lockers). The bank vault key: 2% on
  Raiders, 2% in lockers (was 10% Raiders, 2% crates).
- AI push you when you're under 40% health, like they do while you heal or reload (online too: your game tells the
  server you're low).
- Selling an item plays a sound (the item-move click and a coin ring).
- The stash's SORT button asks first: tap once and it turns to SURE?, tap again to sort (back to SORT after 3 s).
- The stamina bar is green when high, yellow in the middle, red near the end; running out still shows the red
  recharge stripes.
- Headshot damage numbers drop the "!": the colour tells them apart.
- Removed the tree growing inside Cabin 3.
- Scrap Metal stacks to 3.
- Roadmap: the base map stays friendly (harder maps later), and the art update fills the map with debris and clutter
  so you can't see or snipe lots of scavs from spawn.

## 0.15.17 (Attachment slots on equipped guns; owner asked)
- An equipped gun's slot (Primary/Secondary) in the hideout and raid inventory shows its attachment slots along the
  bottom, each with a small picture of what's fitted (empty ones are named: SCP, BRL, GRP, MAG, SGT). Point at one
  for its info; click or tap a fitted one to take it off. Dropping an attachment on the gun lights up the slot it
  goes in. Guns in the inventory grids look the same as before.
- Checked every gun's hits (owner asked): body and head shots land for the right damage in single player and
  online; the smoke test now checks all five guns both ways.

## 0.15.16 (Playtest fixes: place loot, patrols, stash sort, drop pile; owner asked)
- Loot by place now shows: a place's own loot counts 3x, so pharmacy crates are mostly meds, the gun store mostly
  guns and ammo, the school mostly backpacks. Anything can still turn up anywhere. Keys aren't boosted.
- AI patrols spread out: an AI won't pick a patrol stop another AI (outside its own group) is already heading for,
  so they stop walking the same path in a line. Fights are unchanged.
- The stash has a SORT button: it merges part stacks and lays everything out by kind (guns, gear, ammo, meds,
  valuables last), big items first.
- Dropping items one after another puts them on one "Dropped Items" pile at your feet (online too) instead of a
  new bag each time.
- Bolts stack to 10.

## 0.15.15 (Weaker choke; owner: the Mauler hit too hard too far with it)
- The choke tightens the Mauler's pellets by 15% instead of 30%, so a choked Mauler stops landing nearly every
  pellet past about 15 m.

## 0.15.14 (New gun shots stay close to the original; owner: "I really like the sounds we have")
- The Wasp, Mauler and Lancer shots from 0.15.12 are remade as small tweaks of the original shot instead of new
  sounds: Wasp a bit shorter and lighter, Mauler a bit deeper and fuller, Lancer a bit sharper with a short echo.
  The Hound, Stinger and every other sound are unchanged.

## 0.15.13 (PLAY in the pause menu resumes on the first click; owner: it felt unresponsive)
- Clicking PLAY (or anywhere outside the menu) right after pressing Escape often did nothing: browsers refuse to
  give the mouse back for about a second after Escape let it go, and the game only asked once. Now it keeps asking
  for up to 2 seconds after your click, so one click is enough. PLAY also reacts when you press the mouse button,
  not when you let go.
## 0.15.12 (Gun stats, gun sounds, online AI guns; owner picked these)
- Gun stat bars: pointing at a gun in the inventory shows bars for damage, fire rate, range, control, handling and
  quiet. Attachments show as a green gain or a red loss on top of the bare gun.
- New sounds for the Wasp (short, snappy), Mauler (heavy boom), Lancer (sharp crack with a long echo), the
  Mauler's pump and shells going in, and the Lancer's bolt. The Hound and Stinger keep their sound, and every
  other sound is unchanged. AI with these guns use the same sounds.
- Online, the AI now hold, sound and shoot like the gun they really carry (before, every AI looked and sounded
  like a Hound, and their shooting numbers could differ from the server's).

## 0.15.11 (AI fight to suit their gun; owner asked)
- Same fight brain, only how close they like to get changes with the gun:
  - Mauler AI rush you: they chase from as far as they can hit (22 m), walk in faster and hardly ever stop for cover.
  - Wasp AI are aggressive: they chase from 40 m (was 30), walk in a bit faster and spray to pin you down more.
  - Stinger AI are careful: they only chase within 15 m and take cover more often.
  - Hound AI and the Lancer snipers fight as before.

## 0.15.10 (The pistol is now the Stinger; owner's pick)
- The Pistol is renamed the Stinger. It's the same gun with the same stats, and saved pistols keep working.

## 0.15.9 (The AK is now the Hound; owner's pick)
- The AK Rifle is renamed the Hound, a made-up name like the Wasp, Mauler and Lancer. It's the same gun with the
  same stats, and saved guns keep working.

## 0.15.8 (Trader list scrolls; owner: "its going off the screen")
- The trader's stock is now a scrolling list under the TRADER title and hint, so every gun, ammo and attachment
  can be reached. Scroll with the mouse wheel, the scroll bar, or by dragging with a finger on a phone.

## 0.15.7 (The Mauler looks like a shotgun; owner: "i cant tell what it is")
- New placeholder shape for the Mauler: a fat barrel with the shell tube under it, a big ridged orange pump, a
  short receiver with no mag, a pistol grip and a wide stock. At the hip it's turned a little so you see the pump
  side on; aimed, it lines up straight down the barrel to the bead sight.

## 0.15.6 (Gun feel: attachments show on the gun, pump and bolt action)
- Attachments show on the gun in your hands: sights and scopes on top, a suppressor or choke on the muzzle (the
  flash moves out to its end), a foregrip under the barrel, a longer extended mag. Aiming with a red dot lines
  you up through the dot. (Placeholder blocks until the art pass.)
- The Mauler pumps and the Lancer works its bolt between shots, with a click; loading shells rolls the shotgun
  over with a push per shell.

## 0.15.5 (AI loadouts; scavs drop their gun; owner's Guns plan)
- Every scav and Raider now rolls a gun when it spawns. Scavs: AK 40%, Wasp 25%, Mauler 20%, pistol 15%.
  Raiders: AK 50%, Wasp 30%, Mauler 20%. Sniper scavs carry the Lancer, Bon an AK with a 4x scope and a grip.
- The gun changes how it shoots (only the numbers; how the AI fights is unchanged):
  - **Mauler**: one hard hit at a time (you go down in about 4 instead of 7), but only within about 22 m.
  - **Wasp**: longer, faster bursts that each hurt less, and a shorter reach.
  - **Pistol**: short bursts, slower, a bit weaker.
  - **AK**: exactly as before. Overall danger stays about where it was.
- Their shots sound like their gun (Wasp higher, Mauler deeper).
- Scavs now drop their gun 15% of the time (owner), sniper scavs their Lancer too. Raiders still 30%, and a
  Raider's gun sometimes comes with an attachment. Bon's AK drops with its scope and grip.
- For now every AI still holds the AK model whatever it carries; showing the real gun comes with the art pass.

## 0.15.4 (Three new guns: Wasp, Mauler, Lancer; owner OK'd names and numbers)
- **Wasp** (SMG): full auto, 900 rounds a minute, 30-round mag, 20 damage (5 body shots). Great from the hip,
  light kick, but its damage drops past 25 m (down to 14 by 50 m). Uses its own **SMG Rounds** (owner).
- **Mauler** (pump shotgun): 8 pellets of 14 damage per shot (one blast kills up close), 6 shells, loaded one at a
  time; you can fire whatever's loaded mid-reload. Pellets do much less past 12 m. Uses **Shotgun Shells**.
- **Lancer** (bolt-action sniper): 90 damage (2 body shots, one headshot kills), 5 rounds, slow to work the bolt,
  terrible from the hip, loud. Uses **Sniper Rounds**.
- Each has its own sound (Wasp higher, Mauler and Lancer deep and loud), kick and muzzle flash size.
- Scopes now show a scope view when you aim (round view, black around it, a cross and a red center), and the
  red dot shows a red dot. The 8x Scope (Lancer only) and the Choke (Mauler only) now turn up too.
- Where to find them: gun store (all three), police station (Mauler), bunker (Lancer), lockers now and then. The
  trader sells all three, their ammo and every attachment. Ammo turns up in crates and on bodies.
- Placeholder first-person models for now (the art pass makes real ones).
- Online: the server checks every pellet; pellets that hit the same player add up into one hit.

## 0.15.3 (asks before closing the tab mid-raid; owner's friends kept hitting Ctrl+W)
- In the browser, closing or reloading the tab (Ctrl+W, the X, F5) during a raid now asks "Leave site?" first.
  Only while the raid is on: in the hideout and on the end screen the tab closes as normal. The browser writes
  the question itself (pages can't change its words), and it only shows once you've clicked in the game.

## 0.15.2 (Escape in the loot screen goes back to the game; owner's friends hit the pause menu)
- Escape while looting a body or container (or in your backpack) now always closes it and shows "Click to keep
  playing", never the pause menu. It used to grab the mouse right away, and a browser that let go again (Escape
  still held) dropped you in the pause menu. Now the mouse is only grabbed on your click. Tab still closes the
  screen and puts you straight back in.
## 0.15.1 (Attachments; owner's Guns plan)
- Guns have attachment slots: AK scope, barrel, grip, mag; pistol barrel and sight. Each attachment's stats
  add to the gun:
  - **Red Dot** (sight/scope): aim 15% faster, a little more zoom.
  - **4x Scope** (scope): zooms right in, aiming 20% slower.
  - **Suppressor** (barrel): your shots are heard half as far (by the AI too, online as well), 10% less kick.
  - **Foregrip** (grip): 20% less kick.
  - **Extended Mag** (mag): 50% more rounds (AK 45), reload 10% slower.
- Putting one on: drag it onto the gun (in a grid or your gun slot), or right-click it and pick "Attach to
  <gun>" (no dragging needed, good for phones later). Swapping puts the old one back where the new one was.
  Right-click a gun to take its attachments off. Taking an extended mag off a full gun gives you the extra rounds.
- The gun's info line lists what's on it, and a gun is worth its attachments too when you sell it.
- Found in the gun store, police station, bunker and on Raiders; the trader sells all five.
- Already in for the new guns: an 8x Scope (sniper only) and a Choke (shotgun only); they only drop once those
  guns exist.

## 0.15.0 (Guns update starts: no more RPK; owner asked)
- Raiders and Bon now hold an AK instead of the RPK that was drawn into their model (owner: "I don't want an
  rpk"). It was only ever the look: there's no RPK item, and how they shoot hasn't changed.
- Under the hood: the gun a character holds is now its own piece, swapped onto the model (`HeldGun`), so later
  each AI can show the gun it really carries and the art pass can drop real gun models in.

## 0.14.24 (LEAVE RAID in the pause menu; owner asked)
- The pause menu (Esc) has a LEAVE RAID button under PLAY. Pressing it asks first ("Leave the raid? It counts
  as dying...") with STAY and a red LEAVE, so a misclick can't end your raid. Leaving counts as dying: you keep
  only your secure pocket, it adds a death, and the end screen says LEFT THE RAID. Online you drop where you
  stand and your body can be looted, like any death. Buttons are big enough to tap.

## 0.14.23 (no black bars on wide or narrow screens; owner asked)
- The game now fills the whole window at any shape. It used to keep a fixed 16:9 picture and put black bars
  on the sides (wider screens, e.g. phones and ultrawides) or top and bottom (4:3, 16:10). Now the view just
  shows a little more to the sides (or above and below), and the HUD and menus stay pinned to the edges.
  Checked at 16:9, 21:9, 19.5:9 (phone), 16:10 and 4:3.

## 0.14.22 (vault through a window with a crate under it; owner asked)
- A crate (or anything low) in front of a window no longer blocks it: you used to climb onto the crate or not
  vault at all. If the near thing can't be vaulted over, cover up to 1.2 m behind it is tried, and vaulting over
  wins over climbing onto. Landing on a crate on the far side already worked.

## 0.14.21 (Death screen; owner asked)
- When you die or go missing, the end screen's lost list and LOST total leave out your secure pocket, since it
  comes home with you. Extracting still lists and counts everything.

## 0.14.20 (AI vaulting scrapped; owner decided)
- The AI doesn't vault any more, not even fences or windows: it walks round. The owner asked to scrap AI vaulting
  entirely if it caused the stair-ramp bug, and it did (0.14.19). The navigation map no longer links across low
  cover. Players still vault as before.

## 0.14.19 (AI fell through stair ramps; bug fix, owner reported)
- AI walking up the stairs inside buildings no longer drop through the ramp to the floor below. Since 0.14.14 the
  vault check counted the rising ramp in front as cover and "vaulted" over it, landing downstairs. A slope you can
  walk up isn't cover any more (players too: Space on a ramp no longer vaults you through it). On the real map 25 of
  28 ramps failed before; all the stair ramps work again. The smoke test checks a ramp now.

## 0.14.18 (grenade damage, right-click to cancel; owner asked)
- Grenade damage: 80 on a direct hit, falling off evenly to nothing at 7 m (was 120 within 1.5 m).
- Cancel a heal or drink with **right-click** now (was the same key again), still only after the first second.
  Once you can, a "[mouse, right button lit] TO CANCEL" plate shows under the healing bar. Phones get a cancel
  button with the touch controls.

## 0.14.17 (grenade and heal animations, cancel heal; owner asked; placeholders)
- **Grenades:** key 4 now pulls one out (the gun drops out of the way and a gloved hand brings the grenade up),
  click throws it (a quick wind-up, then it flies), and key 4 again, or switching guns, puts it away. The fuse
  still starts when it leaves your hand. You can't shoot or aim with a grenade out.
- **Healing and drinking:** same as before, but now the gun lowers and the hand shows the bandage, medkit or can
  while you use it.
- **Cancel a heal or drink:** press the same key again (H, 3 or its hotbar key). Only after the first second (no
  heal-cancel spam); you get the item back.
- All placeholder looks (owner: the real art comes later in the roadmap). New `HandItem` (`scripts/hand_item.gd`).

## 0.14.16 (drag to swap; owner asked)
- Drop an item onto another one and they swap places (in the same grid or between your inventory and a stash,
  crate or body), as long as each fits in the other's spot. Same items still stack instead.

## 0.14.15 (playtest fixes, batch 1; owner asked)
- Right-clicking in the inventory no longer zooms in with your gun.
- No shooting and throwing at once: the gun can't fire for 0.6 s after a throw, and you can't throw within 0.3 s
  of a shot.
- Medkits are 2×1 (were 2×2) and stack to 3. (Bandages already stacked to 5.)
- Dog tags only come off bodies (one per Raider, Bon's on Bon, a PMC tag on player bodies online), never from random
  loot.
- The bank vault key: a 10% chance on each Raider and a 2% chance in each crate (for now). It's no longer in
  police and office loot.
- Energy drink: fills your stamina, then sprinting costs no stamina for 10 s (was: half cost and double regen for
  30 s).

## 0.14.14 (vault anything vaultable; owner asked)
- Fences vault now: the check for a top looked 15 cm in, exactly a fence's thickness, and missed it. It looks at
  a few depths now and takes the highest.
- Raised cover counts too (a ramp's side, a counter or crate on legs): cover is looked for at four heights from
  knee to chest, not just one.
- When there's no room on the far side (cover against a wall), you climb onto it instead of the vault failing.
- Same rules for the AI (it still only vaults over, never onto). Things that are too tall, too thick or have no
  room to stand stay unvaultable, so you can't vault into walls or out of the map.

## 0.14.13 (hideout message font; owner asked)
- The hideout's message tape ("Sold ... for $...") uses the HUD's pixel font now: the old tape font spaced its
  letters unevenly ("Ra ider", "Ta g").

## 0.14.12 (the Holy Grail; owner asked)
- **Holy Grail** ($75,000, 2×2): the most valuable item in the game. It never comes from random loot: each raid
  there's a 15% chance it's in the town hall's first locker (the town hall has no vault yet) and a 5% chance it's
  in the bank vault's first safe. New `ItemDB.SPECIAL_FINDS` holds these one-off finds by container name.

## 0.14.11 (AI fight back when you show up mid-move; owner asked)
- An AI running to cover or round a flank now stops and shoots when you come at it (you've moved a few meters
  and are within 12 m and in view), or when it set off with you out of sight or out of range and you then show up
  in range. Before, it only stopped if you shot it up close, so one kept repositioning while you walked right up to it.
  Everything else about the AI is unchanged.

## 0.14.10 (full item names on tiles; owner asked)
- Item tiles show the whole name: on one line if it fits, else one word per line ("Raider / Dog / Tag" instead of a
  cut-off "Raider"), in the biggest text that fits. The name uses the whole tile unless there's a count at the bottom.
- The Gunpowder Tin is now called **Powder Tin**, so it fits a 1×1 tile.

## 0.14.9 (Items: crafting materials to sell; owner asked)
- Four more valuables, meant as crafting materials later: **Bolts** ($120; junkyard, garage, shed, railyard, barn),
  **Wires** ($180; junkyard, offices, garage, shed, the electronics house), **Gunpowder Tin** ($1000; gun store,
  bunker, police, lockers) and **Processor** (CPU, $5000; electronics house, offices).

## 0.14.8 (Items: more to sell; owner's picks)
- Seven new valuables, picked with crafting in mind for later: **Fuel Can** ($900; gas stations, the garage,
  depot, barn, junkyard), **Medical Supplies** ($800; the pharmacy, bunker), **Novarra Badge** ($2000; police,
  checkpoint, town hall), **Hard Drive** ($3500; offices, town hall, the electronics house), **Exion Medal** ($7000;
  Bon always carries one, and the bunker), **Graphics Card** ($10000; electronics house, offices, bunker) and
  **Diamond Ring** ($15000; the bank, the jewellery house). Like every valuable, they can also turn up anywhere a
  container rolls a random valuable of their rarity.
- The item list tool reads the AI's loot settings from their new place after the 0.14.6 script split.

## 0.14.7 (inventory layout; owner asked)
- The equipment slots are rearranged: primary on top, secondary under it (next to the backpack), then armor and
  helmet together. Bodies you loot show their gear the same way.

## 0.14.6 (code cleanup: AI and player scripts split up; owner asked after the health check)
- No change in how anything plays. The AI script (about 2,400 lines) is now five smaller files: settings, senses,
  movement, fight, and the per-frame brain. The player script is now three: settings, movement, and the rest.
- Checked: every number the smoke test measures (62 sections) comes out exactly the same as before the split, the
  real-map AI check passes, and the AI cost per frame is unchanged.

## 0.14.5 (Items: grenades, energy drink, dog tags, intel documents; owner's picks)
- **Frag grenades.** Key 4 throws one (it goes on key 4 by itself when you pick it up); it bounces off the world and goes off 3 s
  later: 120 damage within 1.5 m, falling to nothing at 7 m, through armor. Walls and floors between you and the
  blast stop it. It hurts everyone, you and other players included. Online the server's copy does the damage.
  AI hear the blast from 60 m, but they don't throw grenades. Found in lockers, on Raiders and in the bunker;
  the trader sells them ($600). No touch button for it yet (comes with the next touch-controls pass).
- **Energy drink.** 1.5 s to drink: fills your stamina, then for 30 s sprinting costs half and stamina comes back
  twice as fast. Found in crates, lockers and on scavs; the trader sells it ($250).
- **Dog tags** to sell: Raiders drop a Raider Dog Tag ($900), Bon drops Bon's Dog Tag ($9000), and online a dead
  player's body has a PMC Dog Tag ($2500).
- **Intel documents** to sell: Novarra Field Report ($3000; town hall, offices, lockers) and Exion Orders ($8500;
  mostly the bunker).

## 0.14.4 (performance: AI level of detail, Jolt physics; owner asked after the health check)
- **Far, calm AI cost much less.** An AI that's patrolling and farther from every player than it can see now thinks
  and moves 10 times a second instead of 60, and glides smoothly between steps, so it looks and moves the same. Any
  noise, shot, call for help or player coming near puts it straight back to full speed. Nothing about how the AI
  plays changed (the sideways check on the real map still passes).
- **Jolt physics** (Godot's faster physics engine) replaces the old one. With every AI at full speed (big fights)
  it cut the AI's cost by about 20%; the rest of the physics got slightly slower (+0.1 ms), so it's a win in fights
  and even otherwise.
- Measured on Bloxov Frontlines with 32 AI and the player at a spawn (`tests/perf_check.gd`, whole physics frame):
  **about 4.3 ms before, about 2.2 ms now**; in a fight, where every AI runs at full speed, 4.3 → 3.6 ms.
  Phones and browsers are 2-3x slower than this desktop, so it matters most there. The game server gains the same
  per raid.

## 0.14.3 (no durability for now; owner)
- Durability is out until its own update (owner): armor, helmets and keys don't wear, keys open their door every
  time and are kept, and nothing loses value. Armor and helmets protect at full strength always, on you and on the
  AI (Raiders x0.8 body / x0.75 head, Bon x0.6 / x0.55). The code for it stays, switched off.

## 0.14.2 (helmets, AI wear their gear; owner)
- **Helmets**, in a new Helmet slot next to the backpack: the **Old Helmet** (uncommon, -25% on hits to the head,
  40 durability, $1,000) and the **Combat Helmet** (rare, -45%, 80 durability, $3,000). They wear down from hits like
  armor. Body armor now covers the body only; the helmet covers the head. The trader sells the Old Helmet; both turn
  up in lockers, safes, the police station, the school (old) and the bunker (combat).
- AI land some of their hits on your head (15%): same damage as before, but those go to your helmet, not your armor.
- **AI wear real gear** (owner): Raiders wear light armor and an Old Helmet, Bon heavy armor and a Combat Helmet. It
  protects them exactly like it protects you (body and head separately), wears down from your hits, and is on their
  body when they die, as worn as you left it. (Before, Raiders took a flat x0.8 and Bon x0.75 everywhere; Raiders are
  about the same now, Bon is tougher until his gear wears down.) Raiders no longer roll extra armor in their loot.

## 0.14.1 (AI climb through windows; owner: "if it fits in seamlessly")
- The AI climb through ground-floor windows the same way they vault fences: only when it's clearly shorter than the
  door (it costs them about 3 m of walking), ducking through the gap, no shooting while they do. Only windows with
  room to land on both sides count (not one with a crate right inside).
- (A Movement follow-up, first pushed as "v0.13.11" without a version bump.) Checked against the AI's fight movement on the real map (the sideways check, several runs): no change.

## 0.14.0 (Spoils of War, the Items update: keys, loot by place, descriptions, armor wear; owner)
- **Keys.** The bunker under the town hall and the bank vault are locked now. Hold F at the door with its key
  anywhere on you (pockets, backpack or secure pocket) to unlock it; it opens for everyone in the raid until the
  raid ends. Each opening takes a use off the key (Bunker Key 3 uses, Bank Vault Key 5) and a used-up key is gone.
  Bon always carries the Bunker Key; both keys turn up now and then in the police station, the town hall (bunker
  key) and the offices (vault key), and Raiders sometimes carry the vault key. Keys go home in your stash like
  any item. The AI stay out of locked rooms.
- **Loot by place** (the map plan's table): gun store lockers are mostly guns and ammo, the pharmacy meds, the
  grocery and diner food, the school backpacks, the police station armor and pistols, the bank cash and gold, and
  each big house its own kind of valuables (jewellery, electronics, antiques). The bunker has the best loot in the
  game. Other places roll the usual mid loot. New items: Water Bottle, Ration Pack, Cash Bundle, Gold Bar.
- **Item descriptions**: pointing at an item in the inventory shows a line about it under its stats.
- **Armor wears** (owner): every hit takes armor points off (the damage it stopped when new; falls don't count),
  and worn armor stops less (Light 60 points, Heavy 120: about 20 scav hits to wear one out). Durability shows as a
  bar on the item, in its details and on the armor slot; worn armor is worth less (30% when worn out). Armor found
  in a raid is 40-100% worn; armor bought from the trader is new. Repairs come with the Economy update.
- Fix: the AI's paths could go through a wall next to a low box against it (a safe, a bench), from one side of the
  wall to the other. They no longer do (it let them into the bank vault).

## 0.13.10 (vault through windows; owner)
- Space while walking into a window vaults you through it, in or out (on upper floors that means a drop, with fall
  damage past 3.5 m). You duck through the gap (the camera too) and slide a little sideways to fit it if you're not
  dead centre.
- Fix: since 0.13.2 the AI's navigation also linked across window sills, as if they were low cover; they couldn't
  get through and would get stuck at the window. Sills are no longer linked (the AI don't use windows).

## 0.13.9 (Escape closes the inventory, AI out of the floor; owner)
- Escape closes the inventory and you're back to playing, not in the pause menu. In the browser the mouse can't be
  grabbed back on Escape (browsers only allow it on a click or another key), so a "Click to keep playing" hint
  shows until you click; Escape again, or Escape while playing, opens the pause menu as before.
- AI in the floor (owner: a friend saw one, no screenshot): every AI spawn spot on the map checks out (on a floor,
  head room). As a safety net, an AI that ends up under the ground is put back on top, like players already are.

## 0.13.8 (leaning hitboxes online; owner)
- Online, a leaning player's body hitbox now tips with their model (before, only the head moved over and the body
  box stayed upright), so a shoulder showing round a corner can be hit, the same in what you shoot at and the
  server's hit check.

## 0.13.7 (lean while prone; owner)
- Q/E lean works while prone too: your head shifts sideways to peek past cover (online, your head hitbox moves with it).

## 0.13.6 (prone; owner)
- **Prone: Z.** Lie flat: a slow crawl (1 m/s), as quiet as crouching, eyes 0.4 m off the ground, and the steadiest
  aim (spread x0.75 and recoil x0.7 on top of the crouch bonus). Z, Space or Shift gets you up (C to a crouch);
  not under anything too low. No leaning or vaulting while prone.
- Online the others see you lying down with your gun ahead, and their hits use the lying-down hitboxes (the same
  as a downed player's). The controls line on the raid screen lists Z.

## 0.13.5 (ladders, crouch speed; owner)
- **Ladders.** Walk into one facing it to climb on; W up, S down, Space lets go (you push off it). Climbing past the
  top steps you onto the floor there; stepping off the top over a ladder (or dropping past one) catches you, so you
  can climb down without a fall. No gun while climbing. Ready for the sniper towers: `scenes/ladder.tscn` (set its
  `height`; it leans on whatever is behind it). None on the map yet, and the AI don't use them.
- Crouch-walking is a little quicker: 2.2 m/s (was 1.8). Still nearly silent.

## 0.13.4 (fall damage fix)
- 0.13.3's fall damage also counted being moved (spawning, being set back on the ground): a fast fall before the
  move could hurt or kill you on arrival. Moves now reset the fall.

## 0.13.3 (fall damage; owner)
- Drops up to 3.5 m are free (jumps, vaults, a one-storey roof). Past that, 12 damage per extra meter: a two-storey
  roof (5.5 m) costs about 24, 9 m about 66, 12 m kills. Armor doesn't stop it. A hard landing dips the view more,
  and the damage arrow doesn't show (there's no direction).

## 0.13.2 (AI vaulting; owner)
- The AI vault too: fences, sandbags and low walls (the same heights as yours) when going over is shorter than
  walking round, whether chasing you, moving to cover or patrolling. Over only: they never climb onto ledges or roofs.
- They can't shoot mid-vault. The navigation map links across every low, thin piece of cover (a link every 3 m;
  going over costs about 3 m of walking, so a short way round still wins).
- Vaulting moved into one shared `Vault` script used by players and the AI.

## 0.13.1 (far-range scav accuracy; owner)
- Scavs hit more often at range: 30% at 28 m (was 20%), sliding to 18% at the edge of their range (was 10%).
  Close range is unchanged. Raiders, Bon, guards and snipers are unchanged.

## 0.13.0 (Over the Top, the Movement update: vaulting; owner)
- **Vaulting.** Press Space while walking into cover: waist-high cover you can see over (sandbags, fences, low
  walls, up to 1.25 m) is vaulted, over and down the other side, keeping your speed. Ledges and wide tops up to chest
  high (1.7 m) are climbed onto. Anything lower than 0.5 m or taller than 1.7 m is a normal jump.
- Costs the same stamina as a jump and makes a little noise. The gun is lowered while you vault (no shooting,
  healing or looting) and comes back up like after a sprint. Needs room: no vaulting into a low roof (you climb on
  crouched if only that fits), a wall, another player or an AI.
- Online it's ordinary movement, so the others see you go over. The AI don't vault yet.

## 0.12.39 (Bon's Guard; owner)
- Bon's guards are named "Bon's Guard" (their body bags), not "Raider Body".

## 0.12.38 (scavs spawning in roofs, the real cause; owner)
- Scavs spawning with their heads in the ceiling (owner, screenshots from the first 20 s of a raid): the indoor AI
  spawn spots (0.12.23) and Bon's start spots (0.12.18) were 1.2 m above the floor, meant as "dropped from just
  above it", but a 1.9 m AI's head then started inside the floor above (ceilings are 2.75 m up) and got pushed up
  through it. All 37 spots are now on the floor, and the spawner also sets every AI down on the floor under its
  spot. (0.12.35's fix was for a different, rarer case: two AI spawned in one spot.)
- Smoke test: every AI spawn spot on the real map is on a floor with head room.

## 0.12.37 (strafe to cover in the open; owner)
- Out in the open past chase range, after its first shots an AI now strafes to cover still shooting at you (owner:
  "they shoot a few times then run to cover, which is unrealistic"). Every other cover run is unchanged: facing
  where it's going, not shooting.
- Smoke test: out in the open it strafes to cover still shooting.

## 0.12.36 (shoot first, chase all the way in, Bon's trips; owner)
- Shooting comes first (owner: in the open they still ran first). A healthy AI that sees you stands and shoots
  for 2-3 s before it moves to cover; getting hit in that first second doesn't send it running.
- Chasing (owner: "chase all the way into you", "just be walking and shooting"): within 30 m it walks straight at
  you shooting, all the way up to you (rifle-butt range), and getting hit doesn't stop it. The 0.12.34
  dash-and-stop is gone. 1 time in 10 it takes cover instead. Badly hurt (about 30%, Raiders and Bon 40%) it doesn't
  chase and fights from cover, as before.
- Running to cover is done with intent: facing where it's going, not shooting on the way.
- Vision (owner: indoors it lost you the moment you broke line of sight): within 35 m it still knows where you are
  for 5 s after losing sight, heads there, and sees you again the moment you're in view (through a window, round a
  corner). Suppressing fire still goes where it last saw you.
- Bon and his guards (owner): some patrol stops are just outside the town hall, and once or twice a raid Bon takes
  the guards to another building in town (the bank half the time), then back. A fight while they're out doesn't
  send them straight home. Bon waits for a guard that falls far behind.
- AI that get caught on an edge (a ramp's side, a corner) step to the side before trying again. Bon's guards used
  to get stuck for good on the way out of the hall.
- Smoke test: chases all the way in, shoots first in the open, keeps track of you for a few seconds, Bon's trips.

## 0.12.35 (AI stuck in ceilings, teammate footsteps; owner)
- AI stuck in a ceiling (owner's screenshot): an AI could spawn right inside another (a crowded spawn spot, a
  Raider's partner, Bon's guards: the free-spot check only looked for walls) and get pushed up onto its head, with
  its own head jammed in the ceiling. Spawn spots now keep clear of other AI and players too, and an AI standing on
  anyone's head drops through them to the floor and steps aside.
- Teammates' footsteps (owner): online you now hear other players walk (about 25 m), sprint (35 m) and, barely,
  crouch-walk (6 m).
- Nobody can get stuck under the hills: big online raids (more than 8 squads) could start squadmates on a slope
  below the ground, which is solid from underneath. Spawns are lifted onto the ground, and a player who ends up
  under it is put back on top (not in the bunker, which has its own ceiling).
- Smoke test: spawn spots avoid other AI, an AI on another's head steps off (even wedged under a ceiling), other
  players' footsteps play, no squad spawn is underground, and someone under the ground is put back on top.

## 0.12.34 (smarter chasing; owner)
- Chasing is no longer a straight walk at you (owner: "strategically"). In range an AI dashes about 5-11 m at a
  time to the next spot closer to you, picking one out of your sight when there is one and curving round to one
  side, then stops and shoots for about 1-1.5 s before the next dash. It shoots on the move only when you're
  ahead of it. AI fighting you together take turns: one dashes while the others shoot from where they are.
- Smoke test: a chaser dashes and stops to shoot, and two chasers never dash at the same time.

## 0.12.33 (AI chase you in range; owner)
- AI now push you when they're close enough to really hit you (owner: "they never push when in range to actually
  shoot"; cover is for when they see you but you're too far). Within 30 m an AI mostly walks straight at you
  shooting, stops about 7 m away, and comes after you again if you back off. About 1 in 4 times (and sometimes after
  getting hit) it takes cover instead, and from cover in that range it peeks once, then comes out after you.
  Where its path bends round something it faces where it's going and holds fire, so no sideways walking.
  Farther than 30 m nothing changes: cover to cover. Badly hurt AI, snipers and AI pushing while you reload are as before.
- Smoke test: in range a scav chases you while shooting.

## 0.12.32 (fight on, heal when it's quiet; quieter AI footsteps; owner)
- No more retreating at low health (owner: "reposition and fight", heal once they lose you). Below 30% (Raiders and
  Bon 40%) an AI plays safer: no pushing, flanking or chasing you, cover whenever it can (and it stays down a bit
  longer), but it keeps fighting. It patches up only once the fight goes quiet: about 5 s without seeing anyone and
  without being shot at. Shooting it while it heals stops the heal.
- AI footsteps carry 30 m (owner + friend: you could hear every AI on the map walking, "like 30 crunching steps").
  Callouts carry 50 m, the heal sound 20 m, the rifle-butt bash 30 m. Gunshots still carry across the map.
- Smoke test: badly hurt it repositions and keeps fighting, and patches up once it's quiet.

## 0.12.31 (up-close fight priorities, town patrols, stuck spawns, hit arrow; owner)
- Up-close priorities (owner: "the scavs priorities are not right at all"): badly hurt with you close by and in
  sight, an AI only falls back to cover a few steps away (6 m); with none that close it keeps shooting back and tries
  again shortly, instead of turning its back to run 20 m or patching up in the open in front of you. Shot up close
  while running to far cover, it turns and fights. Badly hurt up close, it only ducks into cover a step away.
- In co-op an AI turns on whoever is shooting it (it used to keep fighting the closest player).
- Town scavs no longer spawn or patrol around the town hall and bank (Bon's guards are there): they start and
  patrol out toward the edges of town (owner).
- Spawns: a Raider's partner (and Bon's guards) used a fixed offset from the leader, which could put it on a shelf
  under the ceiling or inside a wall (owner saw a Raider stuck in a roof). They now go to a clear spot beside the
  leader: same floor, headroom, nothing in the way.
- The hit-direction arrow keeps pointing at whoever shot you while you turn (owner: it felt off turning fast; it
  kept the angle from the moment of the hit).
- Smoke test: hurt up close with no cover near, it fights back; town patrols keep out of the avoid areas; a blocked
  partner spawn moves to a clear spot.

## 0.12.30 (AI hearing, retreat, shoot back first, faster reactions; owner)
- AI hear you better (owner: walking right past them, they never looked). Footsteps carry farther: walking 12 m
  (was 7), sprinting 25 m (was 15); crouch-walking is nearly silent (2 m, was silent). On hearing a step an AI stops,
  snaps round to look where it came from, then walks over: walking up behind one, it spots you in about 0.4 s.
- Retreat when badly hurt (owner: "like 30%"): scavs at 30%, Raiders and Bon at 40%, drop what they're doing and run
  back to cover farther from you (up to 20 m), patch up there if they have a heal, else lie low a while. Before,
  only an AI with a heal left fell back, to the nearest cover.
- Up close (within 12 m) an AI's first instinct is to shoot back: it only ducks into cover a step or two away
  (owner: one ran round inside a building looking for cover while he shot it).
- Faster reactions (owner): spotted -> first shot 0.35 s for scavs (was 0.65), 0.27 s for Raiders (was 0.55),
  0.22 s for Bon (was 0.45). Snipers unchanged.
- Peeking out of cover from a few meters away, it walks out facing ahead and only turns to you for the last step.
- Smoke test: retreating with no heals, shooting back up close, hearing footsteps from behind.

## 0.12.29 (AI fight brain, step 1; owner)
- AI fights are rebuilt around one decision layer, like shipped shooters (owner: the AI felt "cluttered and messy").
  Each AI picks ONE plan and sticks to it until it's done or something real changes (shot in the open, lost sight
  of you, you start reloading, out of range): take cover and peek, trade shots in the open (only when there's no cover
  near), push you while you reload or heal, flank, move up from far away, pin you down, chase where it last saw you,
  or fall back and heal. Before, every behavior grabbed control on its own each frame, so plans flip-flopped.
  All AI keep every move (owner); scavs vs Raiders still differ only by their numbers.
- Flanks are short and purposeful: a spot 50-90 degrees round you, 10-20 m from you, out of your sight, at most a 30 m
  walk that doesn't pass right by you (some were 50-60 m loops round you). A flanker that runs into you up close fights.
- Friends pick their own cover spots (2 m apart) and keep a step apart in fights instead of bunching up.
- In the open it stands and shoots; its only sideways move is a quick dodge right after getting hit. Rushing in from
  far away goes straight in instead of weaving.
- Same aggression as before: in real-map group fights the AI fired about as much as 0.12.28 (45 vs 41 shots per AI
  per minute), the longest sideways run stays under 1.3 s.
- Smoke test: sticking to a plan, separate cover spots; a point-blank check no longer depends on the dice.

## 0.12.28 (AI stop running sideways; Raider, Bon and sniper accuracy; owner)
- AI stop running sideways in fights (owner: "the AI was just moving sideways again"). On the real map the longest
  sideways run went from 6.5 s to 1.3 s, and the worst AI went from 62% of a fight spent sideways to 24%. It had three causes:
  - Flanks were a sideways run across your view while shooting. Now a flank goes to a spot off to your side that you
    can't see, facing where it's going; with no such spot it takes cover instead, and if it's shot on the way it fights back.
  - Running to cover while facing (and shooting at) you. Now it faces where it's going and only shoots on the way if
    you're roughly ahead of it.
  - Strafing in the open in 0.8-2 s runs. Now it takes short side-steps (0.3-0.6 s) between longer stops to shoot.
  Peeking out of cover still steps sideways around the corner (that's the peek).
- New real-map check `tests/ai_sideways_check.gd` (slow, run by hand) plus smoke checks for flanks and strafing.
- Raiders, Bon and snipers more accurate (owner: "everyone just misses too much"; scavs unchanged). Hit chance up
  close / 28 m / edge of range: Raiders 85/50/30% (was 80/32/16%), Bon 90/60/35% (was 85/40/20%), snipers
  85/50/50% (was 75/35/35%, out to 100 m).

## 0.12.27 (better AI callouts; owner)
- AI callouts stay cartoony gibberish (owner: no real voice lines) but sound better: consonants (b, d, g, m...)
  between bouncier vowels, a snappier, slightly lo-fi sound to match the game's other effects, and each kind has
  its own shape (spotted: sharp and rising; hurt: a yelp; help: a long call; heal: a low mumble).
- 3 takes per callout so the same line doesn't repeat. Raiders and Bon still say them deeper.
- Demo of all 27: `/mnt/project-files/scavs2/0.12.27-callouts-demo.wav`.

## 0.12.26 (Raider and Bon close-range accuracy; owner)
- Raiders and Bon hit 80% and 85% up close again (owner), as before 0.12.25. Their 28 m and long-range hit chances
  stay at 0.12.25's lower numbers (Raiders 32/16%, Bon 40/20%).

## 0.12.25 (Raider and Bon accuracy; owner)
- Raiders and Bon a bit less accurate (owner: with 0.12.21's shorter pauses they hurt about 45% more; aim for about
  15%): every hit chance x0.79. Raiders 63% up close (was 80%), 32% at 28 m (was 40%), 16% at the edge of their
  range (was 20%); Bon 67/40/20% (was 85/50/25%). Scavs and snipers unchanged.

## 0.12.24 (fewer indoor spawns, more patrolling; owner)
- Half as many indoor AI spawn spots (owner: 6 in a building -> 3, 2 -> 1): 34 spots, was 65. Each building keeps
  at least one, spread through its rooms. A zone's AI still start inside about half the time.
- Patrols go to loot spots 45% of the time (was 80%; owner: they should patrol a lot, not go for loot).

## 0.12.23 (AI inside buildings; owner)
- AI spawn inside buildings too (owner: so you have to clear buildings, and can get ambushed): every zone now has
  spawn spots in the middle of its buildings' ground-floor rooms (not the grocery, full of shelves), and about
  half of a zone's AI start in one. In a test raid 15 of 31 AI started indoors (was 6, Bon and his guards).
- Patrols go through buildings more: AI head for loot spots (inside buildings) 80% of the time (was 65%).
  AI were indoors 48% of the time on patrol (was 34%).
- Town scavs 7 -> 6 (owner). 32 AI at the start.
- Spawn map: `/mnt/project-files/scavs2/0.12.23-ai-spawns.png`.

## 0.12.22 (Raiders spread out; scav accuracy; owner)
- Raiders spread out instead of crowding round Bon: the town square is scav ground now; Raiders hold the police
  station and the bank (2), the gun store and pharmacy (2) and the south-east (2, was 3).
- One more scav in the woods (3) and a new one at the two road houses between the church and the farm.
  33 AI at the start; the cap on AI alive at once goes 34 -> 36 so later arrivals still come.
- Scavs a bit less accurate (owner: with 0.12.21's shorter pauses they hurt about 50% more; aim for about 20%):
  hit chance 60% up close (was 70%) down to 20% at 28 m (was 25%), still bottoming out at 10%. Raiders, Bon and
  snipers unchanged.
- Spawn map: `/mnt/project-files/scavs2/0.12.22-ai-spawns.png`.

## 0.12.21 (shorter pauses between AI bursts; owner)
- AI pause less between bursts: scavs 0.75-1 s (was 1-1.8), Raiders 0.5-1 s (was 0.8-1.5), Bon 0.5-0.75 s
  (was 0.8-1.4). Snipers unchanged.

## 0.12.20 (Bon's patrol fixed; AI spawn check; owner)
- Bon and his guards stood still (owner, on 0.12.17): his guards crowded round him and boxed him into a corner, so
  none of them could move. Bon and his guards now walk through each other (a Raider and its partner too), and a
  guard that gets stuck on the way to its spot just follows Bon's steps for a bit. In a 90 s test Bon stood still
  10 s (his normal stops) instead of 75 s.
- Checked every AI spawn spot on the map (on walkable ground, clear of walls and props, can walk to town): two
  were overlapping something (one under the raised road by the junkyard, one under a hunting stand's ladder) and
  moved a few meters. Map: `/mnt/project-files/scavs2/0.12.20-ai-spawns.png`.

## 0.12.19 (no station firefight; owner)
- Removed 0.12.17's contested spot: scavs and Raiders no longer trade fire at the train station. The station and
  depot are scav ground again (2 scavs); its 2 Raiders moved to the town core and the south-east (3 each).
  Scavs and Raiders still keep to their own areas and never back each other up.

## 0.12.18 (Bon starts inside the town hall; owner)
- Bon and his 3 guards start each raid inside the town hall (in one of four ground-floor rooms, picked at random),
  then head out on their usual patrol of the hall, the bunker and the area round it.

## 0.12.17 (Scav and Raider rivals; owner)
- Scavs and Raiders are rivals. Each side has its own areas: Raiders hold the town core, the town hall (Bon) and the
  south-east (junkyard, old gas station, diner, garage); scavs hold the rest of town, the farm, the church, the
  woods and the old houses. Same number of AI as before.
- The train station and depot are contested: 2 scavs and 2 Raiders trade fire there all raid. Their shots at each
  other always miss, so the spot stays held; they drop it to fight you when they spot you, and go back to it after.
- Elsewhere they ignore each other, and they never back up the other side (calls for help, "man down" warnings,
  suppress-and-flank).
- Removed 0.12.16's gear pickup (owner didn't like it): AI no longer take gear off bodies.

## 0.12.16 (AI pick up gear off bodies; owner)
- Unaware AI head for a body or dropped bag within 25 m (in their area) that has gear better than theirs, yours
  included, search it, and take it: a rifle (hits 5 harder, bursts 1 longer) and/or armor (light: 20% less damage,
  heavy: 40%). They drop what they took when killed. Everything else stays in the bag. They won't take anything
  while a player is within 6 m of the bag. Online, a bag they empty disappears for everyone.
- Not visible on their model yet (the models' guns are built in; see BACKLOG "guns as separate models").

## 0.12.15 (suppress and push; owner)
- When you duck out of sight mid-fight and two or more AI are on you, one keeps firing at where you disappeared for
  5 s (pinning you in cover; it hits you only if you peek into it) and calls the push, while the nearest other one
  goes around to flank you. Raiders always do it; scavs half the time. Only one suppresses at a time.

## 0.12.14 (smarter search; owner)
- Lost you in a fight: AI hunt for you for 30 s (owner) around where they last saw you instead of turning on the
  spot: they walk to spots within 18 m, indoor ones first (you'd hide inside), look around at each, and several
  searchers split up (each checks a different spot). Afterwards they patrol again but stay wary for 30 s (quicker
  to spot you). Bon and his guards only search inside their own area.

## 0.12.13 (wounded AI; owner)
- Badly hurt AI (below 35% health) limp: 70% speed, and the body dips with every other step (shown online too).
- The moment they get that low they shout for help (nearby AI come over, still at most 4 at a time) and fall back
  to cover; wounded AI no longer push you or flank. Healing back up ends it.

## 0.12.12 (callouts, Bon guards his area, shooting range -5 m; owner)
- Callouts (owner): AI call out what they're doing: spotted you, calling for help, lost you, taking cover,
  flanking, pushing while you reload/heal, hurt, man down, healing. At most one per AI every 4 s; Raiders sound
  deeper, Bon deepest. Placeholder gibberish barks for now (`tools/gen_voice_placeholders.py`); the owner will
  record real lines (`audio/voice/<kind>.wav`, extra takes as `<kind>_2.wav`...). Heard online too.
- Bon and his guards stick to the town hall (owner: "he should just patrol an area"): they ignore gunshots and calls
  from outside their area, spot you out to 60 m (was 85), and give up a chase 40 m past the edge of their area,
  going back to patrol (not re-spotting you for 6 s unless shot). Bon's hearing is a scav's (was 1.5x).
- Shooting range 5 m shorter (owner): scavs 70 m, Raiders 75, Bon 80.

## 0.12.11 (fewer AI pile into one fight; owner)
- Owner: a friend who spawned near town had to fight 8-9 scavs and Raiders at once; they grouped up a lot.
- At most 4 AI per raid head over to a fight they heard or were called to at a time. The rest go on alert where
  they are: they look toward the trouble, spot you faster, then go back to patrolling.
- Gunshots don't carry as far (owner: "kinda insane, not everyone should show up"): scavs hear an AK 35 m away
  (was 50) and the pistol 25 m (was 35). Raiders and Bon hear 1.5x as far (was 2x and 2.5x): an AK about 52 m
  (was 100 / 125 m). A bullet passing close or a friend dropping next to them still alerts AI farther away.

## 0.12.10 (AI actually hide: cover right away, behind trees/tents, crouching; owner)
- Owner: cover didn't seem to work; a scav looting at the camp didn't hide behind the tents, trees or a hill, it just
  kept running sideways.
- In a fight in the open, AI head for cover as soon as they can (shooting on the way) instead of strafing until
  their burst ends. They look for cover every 2.5 s (was 5; Raiders and Bon 2, was 3.5) and peek out up to 5 times
  (was 3) before re-thinking.
- Cover search first looks at the far side of whatever is right around it (tree trunks, tents, cars, wall corners,
  hillsides), which the old ring of sample points often missed.
- Low cover (tents, low walls, cars): it crouches behind it while hiding (model and hitboxes shrink, also online),
  then stands up to shoot. It prefers cover it can stand behind when there's a choice.
- In a test on the real map (8 fights at 25 m) every AI fought from cover, and spent 0-3 s in your view out of cover
  (before: 3 of 8 never took cover, and some strafed or flanked in the open for 3-6 s).

## 0.12.9 (AI hit more often at range; owner)
- Owner: the 0.12.8 accuracy was far too low, especially for Bon and Raiders; scavs should bottom out at about 10%.
- Hit chance per bullet (up close / at 28 m / at the edge of their range): scavs 70% / 25% / 10% at 75 m,
  Raiders 80% / 40% / 20% at 80 m, Bon 85% / 50% / 25% at 85 m.

## 0.12.8 (AI shoot back from far, accuracy falls off with range, no more wall hugging; owner)
- Owner: far-off scavs just looked at him, then went for cover, so they were easy to kill; their reaction should be a
  lot faster, and far shots should be even less accurate, getting better as they close in. One scav hugged a building
  for 20 seconds.
- Shooting range: scavs 75 m (was 40), Raiders 80 (was 45), Bon 85 (was 50). In range they shoot first and take cover
  after their first burst; only when you're out of range do they go for cover straight away.
- Accuracy is a gradient: a scav's hit chance per bullet is 70% up close, 20% at 28 m, and drops to 5% at 75 m
  (Raiders 8%, Bon 12% at the edge of their range).
- An AI pressing into a wall (or sliding along it) for 1.5 s gives up on that spot and picks another.

## 0.12.7 (AI notice you on hills, patrol near cover, move up cover to cover; owner)
- Owner: from a hill he shot lots of scavs that never noticed him, and scavs shot at from far away went into cover,
  then just walked at him in the open.
- Scavs see 75 m (was 50; Raiders 80, Bon 85). Spotting at 50 m stays about as quick as 0.12.6.
- Gunshots carry farther: an AK is heard 50 m away (was 25), the pistol 35 m (was 18). AI that hear a shot jog over.
- A scav shot dead alerts friends within 12 m, or within 35 m that see it go down: they turn toward roughly where the
  shots came from.
- Patrol stops out in the open are now next to a wall or other cover when there is one nearby.
- Too far away to shoot back: AI move up cover to cover toward you (a spot at least 5 m closer that you can't see),
  holding a moment at each. With no cover ahead they wait out of sight; only with no cover at all do they rush in,
  weaving. They no longer peek out from cover when you're out of their range.

## 0.12.6 (AI fight from cover, varied bursts, quicker spotting; owner)
- **Fighting from cover** (owner, from a playtest: the first scav ran sideways at him with cover right next to
  it). Scavs, Raiders and Bon now get into cover and fight from there:
  - In a fight out in the open, between bursts (or as soon as they're hit), they go to a nearby spot you can't
    see, up to 12 m away (was 7). Scavs do this every 5 s at most, Raiders and Bon every 3.5 s
  - From cover they **peek out** to where they could see you, shoot for 1.5-3 s, duck back in, and do it again
    (up to 3 peeks). Getting hit while peeking sends them back in after the burst
  - If you've moved when they peek, they come looking for you. While you reload or heal they still push in
  - With no cover nearby (open fields) they fight in the open as before
- **Bursts vary** (owner: "not always 3"): each burst is a random length. Up close they're longer (3-5 rounds for
  scavs, 4-6 for Raiders, 5-7 for Bon); in the middle 2-4 for scavs; far away scavs tap 1-2 rounds
  (Raiders 1-3)
- **They spot you faster** (owner: scavs should be pretty aware and spot you fairly easily):
  - Time to notice you: 0.15 s up close (was 0.25) to 0.7 s at the edge of their sight (was 1.2)
  - Standing still no longer hides you any better; crouching helps a bit less (1.4x, was 1.6x)
  - Reaction after spotting: 0.3 s (was 0.4)
  - Snipers keep their slower spotting at long range

## 0.12.5 (farm house floor stops flickering; owner)
- Fix: the farm house, barn and shed floors still flickered (owner). They stand on the farmyard's dirt, and since
  0.11.21 both sat at exactly the same height. Now a floor or patch on top of a bigger one sits 5 cm higher (10 cm
  on a road), so no two are ever level. Checked every building, yard and road on the map: none overlap level now
- Same fix where the Old Road crosses the railway: the road goes over the rails instead of level with them, with
  no sleepers under it, and the sleepers stand 5 cm above the rail bed (was 2 cm)

## 0.12.4 (the boss is Bon; owner)
- The town hall boss is called **Bon** (owner). Its body is labelled "Bon"
- Bon always carries **heavy armor** (owner), on top of its AK and 4-6 items. It goes straight into the body's
  Armor slot

## 0.12.3 (smarter fights; owner)
- **AI fight smarter** (owner: every AI was "too dumb"; a friend's playtest: AI standing around). This covers scavs,
  Raiders and the boss:
  - **They call for help:** an AI that starts a fight brings over every unaware AI within 35 m (mostly its
    zone-mates). They jog over toward the fight, not straight to you. The ones that answer don't call again, so
    one fight doesn't pull in the whole map
  - **Cover at range:** spotting you from more than 20 m away, an AI heads for cover first (shooting on the way if
    it can) instead of trading shots in the open
  - **They push you:** while you reload or heal, an AI in a fight walks in on you, still shooting, instead of
    strafing in place, and one holding cover comes out straight away. Hiding was already pushed: they go to where
    they last saw you. (Online, reloading isn't sent to the server yet, so there it's healing only)
  - **Scavs flank too:** in a break in the fight a scav sometimes circles round to your side (30% of the time;
    Raiders 50%)
  - **They keep moving:** shorter stops on patrol (1-3 s, was 2-6 s) and shorter container searches (2-4 s, was
    3-6 s)
- Snipers stay on their perches (they don't answer calls)

## 0.12.2 (the town hall boss; owner)
- **A boss guards the town hall** (owner: high-tier loot guarded by a better-equipped boss and guards). A Raider
  **commander** and 3 Raider guards patrol the town hall and its bunker together. They're in every raid while
  we test (owner); later it'll be a chance per raid. The name comes later (owner)
- The commander: 250 health with built-in armor (takes 75% damage), so it lasts about 3 Raiders' worth of shots.
  5-round bursts of 20 damage, sharper aim (85% close, 40% far), sees you from 60 m and hears fights from farther
  off. It patches itself up to 3 times and flanks sometimes. It's a little bigger than a Raider, so you can tell
  it apart
- The guards walk in formation round the commander (each in its own spot) and fight like Raiders. If the
  commander dies they keep guarding the town hall
- Its body ("Commander Body") always has its AK and 4-6 items from the Raider loot list
- With the boss and the snipers, a raid now starts with 31 AI (owner: about 30); up to 34 alive at once
- Works online (players' games show the server's boss)

## 0.12.1 (sniper scavs; owner)
- **Sniper scavs** (owner: a long-range threat up high that you can spot and shoot back). 2 per raid, each on a
  perch picked from 5 high spots: the police roof (over the town core), the bell tower, the school roof, the train
  station roof and the hunting stand by the creek trail. A perch that already has a player in its sights at the
  start is only used if nothing else is free
- A sniper stays on its perch (it can shift a few meters but never comes down to chase you, take cover or
  check a noise). It scans the area slowly while it hasn't seen you
- It sees you from up to 120 m and fires single heavy shots (35 damage, one every 3-4 s) out to 110 m. It's
  accurate up close and less so far out (75% to 35%), and running still makes you harder to hit. It takes a
  little longer to aim than a scav (1.2 s)
- **Scope glint** (owner): a bright yellow-white flash at its head when it's aiming at you. It gets bigger with
  distance, so it still shows up from far away. A faint flicker shows when its scan sweeps past you. Nothing shows
  when it looks the other way
- **Its own shot sound** (owner): deeper and louder than a scav's, and heard from much farther, so you know a
  sniper is shooting
- Same health as a scav; its body is a "Sniper Body". Works online (players' games show the server's snipers
  with the glint)

## 0.12.0 (Hot Zone, the Scavs 2.0 update: AI zones and hot zones; owner)
- **Scavs 2.0 starts** (owner, from playtests: "too easy but too many", AI roaming in weird places). AI now live
  in **zones** on Bloxov Frontlines and patrol only their own zone, so you learn where to expect them:
  - **Hot zones** have the most AI and most of the Raiders: the town core round the town hall, bank and square
    (hottest: 2 scavs and 3 Raiders), the rest of town (4 scavs, 1 Raider) and the bottom right round the depot,
    junkyard and old gas station (3 scavs, 2 Raiders). The train station is busy too (2 scavs)
  - **Quiet areas** get small patrols: the farm (2), the church (1), the woods by the creek (1), the old houses
    south of the railway (1)
  - **3 roamers** still cross the whole map
  - Zone AI walk between the loot spots in their zone (in and out of the buildings) and other spots in it, and
    head back into their zone after a fight pulls them out
- **Fewer AI:** 25 at the start (was 30), then 5 more scavs (one every 50-70 s) and 3 more Raiders (2:30, 5:00,
  7:00) arrive in the hot zones: about 33 over a raid (was up to 80). The town hall boss and guards, and
  sniper scavs, come in the next versions (about 30 at the start then, owner)
- No zone reaches a player spawn, so nobody starts a raid next to a patrol
- Fix: two AI could spawn on the same spot and stay stuck in each other for the whole raid (one reason for AI
  "standing around doing nothing" in a playtest). They now spawn on a free spot

## 0.11.21 (building floors stop flickering; owner)
- Fix: building floors flickered against the ground under them (owner: "a really bad visual glitch"). Since the hills
  (0.11.17), floors were only 3 cm above the ground, and in 5 buildings the ground poked up through the floor
  (a spawn's level spot next to them lifted it). Now floors, yards and car parks sit 7 cm up, nothing lifts the
  ground under a building, and the ground hidden under a floor isn't drawn at all
- The generator now checks that no ground pokes through any floor or yard

## 0.11.20 (real water in the creek; owner)
- **The creek is water now, not a blue path** (owner: "the water is not water at all its just a blue path"). It
  runs in a channel dug into the bottom of its valley, about half a metre deep in the middle, with a see-through
  water surface below the banks: you can see the bed through it, and the banks hide its edges
- **Wading slows you down** (owner's pick): in the water players and AI move at 60% speed, and you can't sprint.
  It doesn't hide you and bullets go through it
- The AI walks into and across the creek as before (its paths go through the channel)

## 0.11.19 (scavs shoot over hills, not into them; owner)
- Fix: a scav that could see you over a hill crest shot into the ground in front of it (owner). Its eyes saw
  your head, but its shots left from chest height and hit the hill. Now it shoots from its eyes at whatever part
  of you it can see, and holds fire when nothing has a clear line (since 0.11.17's hills)

## 0.11.18 (the map screen says TOWN, not OLD TOWN; owner)
- The map (M) labels the town area **TOWN** instead of "OLD TOWN", so nothing in the game says "Old" any more
  (owner: the map is Bloxov Battlegrounds, not Old Bloxov). The town's own name is still to come
- The 0.11 update is now called **Scorched Earth** (owner): the cleanup plus the map turning into a war zone
- Docs: every leftover "Old Bloxov" in the changelog, docs and comments now says Bloxov Battlegrounds (file names
  keep `old_bloxov`); the layout picture is redrawn

## 0.11.17 (hills and valleys; owner)
- **The ground isn't flat any more** (owner: "there should be hills and valleys"). Bloxov Frontlines now rolls,
  about 14 m from the lowest hollow to the highest hilltop:
  - Big hills in the open: the east woods sit on the tallest one (about 11 m), and there are hills either side of
    the creek, between the old houses, in the field south of the railway and east of Station Road
  - Hollows and dips: the creek runs down a real valley, there's a hollow by the hunting stand, and the shell
    craters are now holes dug into the ground (ring of dirt round the rim, as before)
  - The north end of town sits on a gentle rise, so the hill houses look down on Main Street
  - Hills block sight and bullets: a crest hides you from whoever is on the other side, scavs included
- Everything built stays usable: every building, yard, spawn, extract and loot spot sits on its own level ground,
  roads follow the hills without tilting sideways, the railway stays level all the way across, and the trench and
  bunker are where they were. Wrecks and rubble out on the hills get a small level spot
- Slopes are gentle enough to walk up anywhere (about 23 degrees, a few short banks up to 35 by
  buildings). Scavs and Raiders still path everywhere: every loot spot, spawn and AI spawn point is reachable
- The map screen (M) shades the hills, so you can plan routes round them
- The edge wall follows the hills. Same layout, buildings, loot and spawns as before (owner: layout unchanged)

## 0.11.16 (scavs fight back; owner)
- **Scavs and Raiders react faster** (owner, from a playtest: you could see a scav first and kill it before it
  did anything). Same accuracy and damage as before; they just notice you and get their shots off sooner:
  - Getting shot (or a bullet whizzing past) while unaware startles them: they turn and start shooting back in
    about half a second (scavs 0.15 s + 0.35 s aim, Raiders 0.1 s + 0.25 s). Before, it was over a second
  - Only the first hit of a flinch holds their fire. Before, every hit pushed their next shot back, so steady
    fire kept them from ever shooting back
  - Spotting you: quicker at range (far spot time 1.8 s to 1.2 s, standing still slows it less), then 0.4 s to
    react and 0.35 s to aim (were 0.6 s and 0.45 s; Raiders 0.3 s and 0.25 s, were 0.45 s and 0.35 s)
  - They see farther (scavs 40 m to 50 m, Raiders 45 m to 55 m) and shoot back from farther (28 m to 40 m and
    45 m), at their long-range accuracy instead of walking at you without firing

## 0.11.15 (Bloxov Battlegrounds; owner)
- The first map is now called **Bloxov Battlegrounds** (owner; it was "Old Bloxov"; renamed Bloxov Frontlines in 0.25.3). The map screen (M) shows the
  new name
- Lore (owner): the two nations are **Novarra** and **Exion**; their armies, which players fight as, are
  **NOVA** and **EXION**. Bloxov sits on the border between them (`docs/LORE.md`)

## 0.11.14 (loot no longer lost on reload)
- Fix: after extracting, reloading the page (e.g. for an update) could load the save from the start of that raid,
  as if you had died in it: the raid's loot and the kit you took in were gone. The browser's storage connection can
  drop mid-session and the game kept saving into it without noticing. The save now also goes to the browser's
  localStorage straight away, and loading takes whichever copy is newer

## 0.11.13 (loot a body's loadout; owner)
- **Bodies show their loadout** (owner): scav, Raider and dead-player bodies open with Primary, Secondary, Armor
  and Backpack slots, plus their Pockets for everything else. Loot the slots like your own: drag a body's gun onto
  your Primary (yours swaps into its slot), Shift+click a body's pistol straight into your empty Secondary, or put
  gear back. A Raider's dropped AK sits in its Primary slot. Each slot takes one item of its kind
- Works online: the server sends and checks the slots with the rest of the body (old crates and dropped-item bags
  are unchanged)

## 0.11.12 (F no longer reopens the loot screen it just closed)
- Fix: pressing F to close a body's or crate's loot screen sometimes reopened it right away (the same F press
  closed the screen and then counted as a new interact). F now has to be let go before it can open a container again

## 0.11.11 (Raiders can drop their AK; owner)
- **Raiders sometimes drop their AK** (owner): a 30% chance a Raider's body bag holds an AK Rifle on top of its
  usual loot (empty mag, like any found gun). Scavs don't drop guns this way. Works online too (the server rolls
  the body). Tunable per enemy: `weapon_drop` / `weapon_drop_chance` on the scene
- Body bags grow taller when their loot wouldn't fit (an AK next to a backpack used to lose the backpack)

## 0.11.10 (twice the enemies on Bloxov Frontlines; owner)
- **Twice the enemies** (owner: testers found it way too easy): 24 scavs at the start (was 12), up to 30 alive at
  once (15), 64 scavs over the raid (32) and up to 16 Raiders (8): 6 at the start, then one about every 45 s from
  1:00 to 8:00. Twice the AI spawn spots too (48, the new 24 on open ground away from the others and 45+ m from
  player spawns), so they don't stack. Still placeholders until Scavs 2.0
- Only Bloxov Frontlines' numbers changed (the test map keeps 3)

## 0.11.9 (dead grass patches removed; Map & Spawn follow-up, owner)
- **The dead grass patches are gone** (owner: the flat grey and green patches looked bad). Flat blocks can't sell
  dead grass; it waits for real ground textures/models. The trench, dead trees and junk stay

## 0.11.8 (dead trees, dead grass, a trench; Map & Spawn follow-up, owner)
- **Fewer trees in the open, most of them dead** (owner: tone it down, and war-torn trees): about half as many
  as 0.11.7, mostly lone trees; 6 in 10 spots are dead instead: burnt bare trunks with broken branches, snapped-off
  trunks or stumps. Only the living ones show on the M map
- **Dead grass**: brown and burnt patches round the junk, along the trench and dotted over the open ground (looks only;
  removed again in 0.11.9)
- **A trench line** (owner: terrain change, trench warfare): a zig-zag trench dug 1.1 m into the field south of the
  town hall, with a ramp in at each end and sandbags along parts of its north lip. Stand up to see over the bare
  edge, crouch to hide. Junk and trees stay 6 m clear of it
- `tools/gen_old_bloxov.py`: `TRENCHES`, `trench()`, `dead_tree()`, `dead_grass()`; new colours deadgrass, deadwood, earth

## 0.11.7 (trees in the open; Map & Spawn follow-up, owner)
- **More trees in the empty areas** (owner): about 55 lone trees and little clumps of 2-3 (some with a bush)
  scattered over the open grass, clear of the junk spots, roads, buildings, spawns and extracts. They show on the
  M map as small tree patches
- Junk and trees now also stay off flat ground patches (the farm field, car parks, the sports field), so a few
  junk spots moved
- `tools/gen_old_bloxov.py`: `scatter_trees()` (fixed seed)

## 0.11.6 (war-damaged buildings; Map & Spawn follow-up, owner)
- **Buildings are shot up** (owner: houses and the town should look war torn too, especially the bottom right):
  blown-out holes in outside walls (scorched round the edges, chunks of wall hanging into them, rubble blown out
  onto the ground with a solid heap each side for cover) and caved-in roofs (rubble on the floor below, a piece of
  roof hanging down). Bottom right: OldHouse1, 3, 7 and 8, the Diner, the old gas station and the depot.
  Town: the Offices, Pharmacy and Grocery (blown walls) and the Shops (caved roof). OldHouse6 stays whole (it's spawn
  5's cover); the bank, police, town hall and gun store are untouched
- Blast holes are new ways in and out. Rubble inside rooms is looks only, so nothing blocks a doorway or loot
- `tools/gen_old_bloxov.py`: `Building(blasts=..., caved=...)`; the generator refuses a blast on a door or behind
  stairs, and a caved roof over stairs. Real models come later (owner)

## 0.11.5 (store rules: player names filtered; owner)
- **Bloxov now follows the App Store and Google Play rules** (owner: the game will go on phones too). The rules
  that matter are written down in `docs/STORE_RULES.md`, and every change from now on gets checked against them.
  An audit of the game found it already fits (blocky violence, made-up item names, no real money, ads, accounts
  or tracking, saves on your device, encrypted online play). Before a store launch it still needs a privacy policy,
  the age rating forms and phone controls (listed in the doc)
- **Player names are cleaned by the server** (the stores require a filter on anything players type that others
  see): odd characters are dropped, and a rude or hateful name (also spelled with numbers or spaces) becomes
  "Player N". `scripts/name_filter.gd`

## 0.11.4 (war-torn clutter in the empty grass; Map & Spawn follow-up, owner)
- **The empty grass isn't empty any more** (owner: the dead areas need stuff, like a war-torn place would have):
  about 80 spots of gray-box junk spread over the open ground between places: boulders, rubble piles with a bit of
  wall still standing, burnt-out cars (some on their side), a wrecked army truck or two, rows of tank traps, shell
  craters you can crouch in and knocked-over barrels, each with planks and scrap scattered round it. Most of it is
  solid cover. Kept off roads, the railway, yards, buildings, spawns, extracts and loot. Real models come later
- `tools/gen_old_bloxov.py`: `clutter()` places it (fixed seed, so the map stays the same every build)

## 0.11.3 (spawn 5 moved; Map & Spawn follow-up, owner)
- **Spawn 5 moved** (owner: it wasn't good): it was out in the open field in the middle of the map, next to the
  railway, with no cover. It's now behind an old house south of the railway, off the roads, 124 m from the
  nearest other spawn

## 0.11.2 (spawns spread evenly; Map & Spawn follow-up, owner)
- **Player spawns moved** (owner: some pairs felt close enough to see each other): one now in the top-left corner,
  and the rest re-spread evenly, 3 across the top (top-left corner, north of the church, the farm), 3 across the
  middle (west field, north of the railway, east woods edge) and 2 across the bottom (the creek, bottom right).
  The closest two are now 139 m apart (before: 108 m). Each still has 4+ extracts far enough away to open

## 0.11.1 (spawns spread out, O extract list back; Map & Spawn follow-up, owner)
- **Player spawns spread out** (owner: not all on the edge): west field, the creek (bottom left), south of the
  railway, bottom middle, the east edge, east of the train station, the farm, and between the town and the farm.
  All still away from the hot spots, each with room for a duo
- **O shows the extracts open for you** again: a list in the top right (name and distance) that slides in when you
  press O and goes away after a few seconds (or press O again). It no longer pops up on its own at the start, and
  there are still no name tags over extracts; the map (M) shows where they are
## 0.11.0 (Scorched Earth update starts: code cleanup: the AI's navigation helpers)
No gameplay changes. 0.11 is a cleanup pass before Scavs 2.0 and the Items update (owner, 0.10.0).
- The AI's navigation queries (closest walkable point, paths, random spots, safe before the map is ready) moved out
  of `scav.gd` into `ai_nav.gd`, ready for Scavs 2.0's spawn spots and roaming areas
- A scav and its online copies share one place for their shot, alert and bash effects
- Removed unused code: the character tint (unused since Raiders got their own model in 0.7.10) and a crosshair check
- Docs: roadmap, handoff and phase list brought up to date

## 0.10.3 (spawns and extracts; 0.10 is now the "Map & Spawn update", owner)
- **Extracts near where you spawned are closed for you** (owner): anything within 120 m of your spawn stays shut, and
  2 of the far ones open. You and your duo spawn together, so you get the same ones; other squads get their own.
  The map (M) shows only yours
- **6 extracts** now (was 3): Farm Road, Highway, Creek Trail, plus **Town Road** (west end of Main Street),
  **Mill Lane** (top of town) and **South Road** (bottom middle)
- **New player spawns:** 8 spots round the edges in quiet places away from the hot spots, each with room for a duo
  (west field, the creek, the south edge twice, the east edge twice, the farm, north of town)

## 0.10.2 (the map: M, owner)
- **Press M for the map**: Bloxov Frontlines from above with the names of places (bank, police, junkyard, farm...), the
  extracts open for you this raid (green flags), your teammates (green dots) and you (a yellow arrow pointing where
  you look). It stays open while you move; M again closes it
- **Extracts are no longer on your screen** (owner): the O list and the name tags over extracts are gone; the map is
  where you find them. "EXTRACTING" still shows while you stand in one
- The map's drawing comes from the map generator (buildings, roads, the creek, woods, yards, place names)

## 0.10.1 (Bloxov Frontlines: junkyard, checkpoint, church, power lines, owner)
- **Fewer buildings, more places** (owner: replace rather than add, so players spread out and meet at hot spots):
  - a **junkyard** north of the gas station (fenced maze of stacked wrecks, a crane, a crusher, the office) replaces two old houses
  - a **roadblock checkpoint** across the highway west of the gas station (barrier chicane, sandbag nests, guard booth,
    two army trucks) replaces another
  - a **church and graveyard** top right of town (bell tower with a roof lookout, pews, headstones for low cover, a crypt)
    replaces the road house nearest town
  - a **modern gas station** on the corner of Main Street and Old Road replaces the small town house
  - **power lines** along Main Street, the county road and the highway
  - in the bottom-left woods (kept quiet on purpose): a **campsite** by the creek and two climbable **hunting stands**,
    one watching the Creek Trail extract
- **3 big houses on the hill instead of 5**, so the expensive loot isn't spread thin and the hill has sightlines over town
- Main Street runs to the map edge again (the big house at its end is gone)
- 95 loot spots (new places: Campsite, Junkyard, JunkOffice, Checkpoint, Church, BellTower, Crypt, GasStationTown)

## 0.10.0 (the first real map: Bloxov Frontlines, gray box, owner)
- **Raids now happen in Bloxov Frontlines**, a 350 x 350 m town (about 2:15 to walk across on a real route) laid out with the owner:
  the **town** in the top left (winding Main Street, town square full of cover, gun store, pharmacy, grocery, bank,
  offices, police station, school, big houses on the hillside), the **farm** top right, the **train station and
  depot** in the middle, **old houses and the gas station** bottom right, **woods** with 3 cabins, a creek and a railway
- **Buildings have rooms and stairs:** most have 2 floors, and the town hall, police station, school, grocery and train
  station have **rooftops** you can walk on. **The bunker is under the town hall** (ramp down from its west room)
- **97 loot spots**, each tagged with its place (police, bank, bunker, ...) for the Items update. Placeholders for
  the **bunker key door** and the **bank vault door** (open for now; keys come in the Items update)
- **3 extracts** (Farm Road, Highway, Creek Trail; 2 open per raid) and **8 player spawns** round the edges
- **More AI for testing** (owner: harder than seems right): 12 scavs and 3 Raiders at the start, up to 15 alive,
  32 scavs and 8 Raiders over the raid. Spawn spots are placeholders until Scavs 2.0. AI paths can now cross the
  whole map (they used to stop searching after a few thousand pieces of it)
- **Roads are smooth curves** that join up cleanly, and no building stands on a road (the map builder now refuses
  to build one that does, or buildings that overlap)
- **Town and farm layout tweaks** (owner): the county road runs down the farm's west side instead of through it (Farm Road
  extract at its north end), Main Street ends at a **big house** on the west edge, the two shops on the top-left road
  are one big building, the **bank and offices** east of the square are one building (bank and vault downstairs,
  offices upstairs), and the offices west of the square are bigger
- It's a **gray box**: plain coloured blocks for walking, fighting and timing the layout. The look comes later
  (designer), and the props/models after that (artist)

## 0.9.5 (squads spawn together, spectate your teammate, owner)
- **Squads spawn together** online: you and your duo start side by side, and every other squad gets a different spawn
- **Dead with your teammate still in the raid?** The end screen has a **SPECTATE <NAME>** button: the camera follows
  them over the shoulder (SPECTATING BRAVO at the top, with BACK TO HIDEOUT under it). When they extract or die, the
  end screen comes back. Or just go back to the hideout like before
- Everyone already extracts on their own (the raid keeps going for the others); the raid timer keeps running while
  you spectate

## 0.9.3 (pick your med: tap 3 to use, hold 3 to switch, owner)
- **Hold 3 to switch meds:** each hold steps through **Auto -> Bandage -> Medkit -> Auto** (smallest heal first,
  only meds you carry); keep holding to keep stepping. The new pick is shown on tape over the slot ("MEDKIT x1")
- **Tap 3 uses the med the slot shows.** Auto works like before (and like H): the best fit for how hurt you are, marked
  with a small **A** in the slot's corner. Run out of the picked med and it goes back to Auto. **H always heals on Auto**
- **Touch screens:** tapping / holding the meds slot does the same (first piece of touch controls)

## 0.9.2 (downed and revive, owner)
- **In a squad, 0 HP knocks you down instead of killing you** (solo still dies). You drop to the ground and can only
  look around and **crawl at 1/4 speed**: no shooting, healing, looting or extracting
- **Downed bar:** a red DOWNED plate under the crosshair with a bar that drains **100 to 0 over 30 seconds**. Getting
  shot takes from it too, and **at 0 you die** (owner)
- **Revive:** walk up to a downed teammate and **hold F for 5 seconds** ("[F] REVIVE" with a green bar). They get back
  up with **30 HP**. They see a green REVIVING bar while you do it. Their name tag turns red while they're down
- If **nobody is left who could revive you** (your teammate went down too, died, extracted or left), you die
- **Scavs and Raiders ignore downed players**; other players can still finish you off
- Kills on a player who bled out still go to whoever shot them
- (first went live as 0.9.4, renumbered to 0.9.2 by the owner; there is no 0.9.4)

## 0.9.1 (meds slot shows what it'll use, owner)
- **Hotbar key 3 shows the heal it will use right now** (the best fit for how hurt you are, same as H): a
  **bandage roll** for small damage, the **medkit cross** when you're badly hurt, with how many of that one you have.
  Crossed out when you have no heals

## 0.9.0 (start of 0.9: hotbar 1-4 + V, secure pocket at the bottom, owner)
- 0.8 (HUD & inventory) is closed; 0.9 is the rest of multiplayer (raid flow), starting with two owner tweaks:
- **Hotbar is now 1, 2, 3, 4, V:** 1-2 guns, 3 meds, **4 = one free slot** (grenades later), V = knife. Keys 5 and 6
  do nothing now (one grenade slot is enough)
- **The secure pocket is at the bottom** of the inventory column, under your backpack

## 0.8.16 (damage numbers and teammate tags in the HUD style, owner)
- **Damage numbers** (the optional setting) are drawn crisp in the pixel font with a hard dark edge, pop up and float
  away; headshots and backstabs are bigger and yellow with "!" (they used to be blurry 3D text)
- **Teammate name tags** are small bright-green names with a crisp 1-pixel black edge (no plate behind them), so
  they read over sky, grass and dark rooms; still visible through walls
- **Extract tags** keep their plate, with the name in cream (like the extract list) and the green flag, so green
  text now only means a teammate

## 0.8.15 (ONLINE panel in the "Ammo Can" look, owner)
- **ONLINE panel** (hideout): a gunmetal plate, the pixel font, sunk-in text boxes (yellow edge while you type),
  gunmetal buttons, and big hazard-yellow GO ONLINE and QUEUE buttons. Works exactly as before
- The empty status line no longer leaves a gap above CLOSE

## 0.8.14 (pause menu in the "Ammo Can" look, owner)
- **Pause menu:** a gunmetal panel with BLOXOV in the big pixel font, a hazard-yellow PLAY button, sliders with a
  brass fill and a gunmetal handle, checkboxes as small sunk-in boxes with a yellow block when ticked
- The controls list breaks lines between controls (it used to split things like "F3 / debug"), in a slightly wider
  panel

## 0.8.13 (crisp pixel text everywhere, owner)
- **All text is pixel-perfect now:** the pixel font used to be drawn at sizes where its pixels landed between screen
  pixels, so some strokes were thinner than others and some letter pairs looked off. Every size now uses the Jersey
  design made for it, at exactly one screen pixel per font pixel: small text Jersey 10, titles/timer/tags Jersey
  15, the ammo count and big tags Jersey 20, the end-of-raid stamp Jersey 25 (owner's pick from 7 font options)
- The hideout's help line ("Drag to move/equip ...") fits on screen under the columns (it was pushed off the bottom)

## 0.8.12 (a nicer A, owner)
- **The pixel font's capital A is redrawn:** a square top with clipped corners (the old one had a pointed, stepped
  top that looked odd next to the other blocky capitals), spaced like every other letter. It's everywhere the font
  is: HUD, inventory, hideout, end screen, buttons. The font is now "Bloxov Jersey 10" (`assets/fonts/BloxovJersey10-Regular.ttf`, OFL, made by
  `tools/make_bloxov_font.py` from Jersey 10; see `assets/fonts/README.md`)
- **Letters no longer run together:** text shadows drop straight down instead of diagonally (the diagonal shadow
  filled the 1-pixel gaps between letters, so words looked squished)
- The hideout's message tape no longer shows as an empty strip under the top bar when there's no message

## 0.8.11 (hideout in the "Ammo Can" look, owner)
- **Top bar:** a gunmetal strip with BLOXOV in the pixel font, your money on a brass tag, the stats in the pixel font,
  gunmetal buttons and a big hazard-yellow **START RAID**
- **Messages** ("Sold ...", "Not enough money ...") are written on a strip of masking tape under the bar
- **Trader:** a gunmetal column like the inventory's, item names in their rarity color in the pixel font, gunmetal
  price buttons
- **Button labels are centered to the pixel** (and letter-spaced) on every gunmetal button: START RAID, ONLINE, the
  trader's prices, CLOSE, BACK TO HIDEOUT
- (The ONLINE panel keeps its look for now)

## 0.8.10 (end-of-raid screen in the "Ammo Can" look, owner)
- **The result is an ink stamp:** green EXTRACTED, amber MISSING IN ACTION or red KILLED IN ACTION, with a double,
  slightly worn border
- **What your loot was worth on a tag:** brass "KEPT $..." when you made it out, red "LOST $..." when you didn't
- The loot list, how you got out and what happens to your gear in the pixel font; kills, money, raids, extracts
  and deaths as stenciled chips; a gunmetal BACK TO HIDEOUT button
- The raid HUD hides behind it (it used to show through)

## 0.8.9 (extract name tags on plates, "Unarmed", owner)
- **Extract name tags** sit on a small gunmetal plate (green flag + name with the HUD's hard drop shadow) instead
  of a black outline, which looked odd
- **"Unarmed"** (bottom right, no gun) is in the HUD's pixel font, mixed case, with 1 px between letters (the
  letters were squished together)

## 0.8.8 (inventory in the "Ammo Can" look, extract tags, owner)
- **Inventory screen (light pass, same layout):** the columns are gunmetal plates like the HUD; headings, section
  names (POCKETS, SECURE POCKET...), item names in the details and counts use the HUD's pixel font; "Carrying $..."
  is brass; grids and empty equipment slots are sunk in; item tiles keep their rarity colors with a slight bevel;
  a gunmetal CLOSE button. Also shows in the hideout's stash/loadout
- **Extract name tags** over the pads are now drawn crisp in the HUD's pixel font with a green flag (they still show
  through walls, open extracts only)
- **UNARMED** uses clean stencil caps (the pixel font's "A" looked odd there)

## 0.8.7 (HUD "Ammo Can" 3/4: timer, prompts, extracts, owner)
- **Raid timer:** on a gunmetal plate with a hazard strip; the last minute turns it red and it punches every tick
- **[F] prompts:** a cream key cap with F and the action ("SEARCH CRATE") on a plate under the crosshair, with a
  brass bar while searching. Healing shows a red cross, HEALING and a green bar
- **Extract list** (still a few seconds at the start and on O): slides in from the right, a green flag, the name and
  the distance per open extract, and an O key cap
- **Extracting:** "EXTRACTING 4.5" on a green-rimmed plate that fills up; "EXTRACT CLOSED" on a red one with red
  caution stripes
- **Hit direction:** a red pixel chevron instead of a plain bar
- **Hotbar keys** are hand-drawn pixel digits (the old small font drew its "4" with an odd flag)

## 0.8.6 (HUD "Ammo Can" 2/4: hotbar, owner)
- **New hotbar:** gunmetal lids with the key stenciled small in the corner (no more tabs on top), the icon, the
  count and the rarity stripe, with more room between slots
- **The gun in your hands pops up:** lighter lid, hazard-yellow rim, caution stripes along its top edge and a
  yellow key
- **Switching guns** slaps its name on a strip of tape above its slot for a moment (it used to be plain text)
- **Empty slots** are sunk-in wells with a faint ghost of what goes there (rifle on 1, pistol on 2, grenade on 4-5)
- **No meds left:** the cross dims and gets crossed out with a red pixel line, the count turns red

## 0.8.5 (centered hotbar, owner)
- **Everything on the hotbar is centered:** key numbers in their tabs, icons in the space under the tab, counts
  across the slot (measured to the pixel; the text used to sit a bit left and low)
- The health number is centered on its brass tag, and RELOADING on its tape
- Empty hotbar slots are sunk-in wells (instead of dashed outlines), matching the new look

## 0.8.4 (HUD "Ammo Can" 1/4: health & ammo, owner)
- **New HUD look, "Ammo Can":** chunky beveled blocks of gunmetal-painted steel, built like the voxels of the world,
  with brass, hazard stripes and masking-tape labels as the scavenged details. Two new pixel fonts (Silkscreen for
  tiny stenciled labels, Pixelify Sans for writing on tape; both OFL). The rest of the HUD already uses the new
  colors; hotbar, timer and prompts get their full makeover in the next updates
- **Health:** 10 voxel cubes (green / yellow / red) and the number stamped on a brass tag. A partly lost cube
  shrinks; getting hit **knocks cubes off** (they flash, pop up and tumble away) and jolts the plate. At 30 or less
  the tag turns red and pulses. Stamina is a thin bar under the cubes (only while it isn't full), hazard-striped
  when you're exhausted
- **Ammo:** the count big on the left; the magazine as a row of brass cartridges with the reserve under it.
  Yellow when low, red when empty. Reloading refills the cartridges and shows a strip of tape saying RELOADING
- **The knife looks like a knife** (V on the hotbar, and when unarmed): steel blade, guard and a wooden handle

## 0.8.3 (HUD redesign: "Stenciled Field Kit", owner; first released as 0.7.15)
- **New HUD look:** dark gunmetal plates with notched corners and a chunky pixel font (Jersey 10) for numbers,
  matching the inventory screen
- **Health:** a red cross and 10 blocks (10 HP each, green / yellow / red). Getting hit **chips blocks off** (they
  flash, fall and fade) and shakes the plate; at 30 or less the cross and number pulse. Stamina is a thin bar under
  the blocks (hazard stripes when you're exhausted)
- **Hotbar:** slots with stamped key tabs, pixel icons (rifle, pistol, med cross, knife), counts and a rarity stripe.
  The gun in your hands rises and glows yellow, and its name shows for a moment when you switch. Empty slots are
  dashed ghosts (a faint grenade on 4 and 5); no meds left = crossed out
- **Ammo:** the magazine as a row of bullets (spent ones hollow) above a big count and the reserve; yellow when low,
  red when empty; bullets refill during a reload; "UNARMED" with a knife when you have no gun
- **Timer** on a plate (red and punching on every tick in the last minute), **extract list** and **[F] prompts** on
  plates, a pixel crosshair and a pixel hit marker (yellow on headshots)

## 0.8.2 (inventory screen polish, owner; first released as 0.7.14)
- **New layout:** gear on the left (with **your character**, the PMC model for now), everything you carry in the
  middle (pockets, secure pocket, backpack), and the container you're looting (or your stash) on the right
- **The HUD hides while the inventory is open** (only the raid timer stays: the raid doesn't pause)
- **Item names fit their tiles** (full name, smaller font when needed)
- **Item details** when you point at something: name in its rarity color, then rarity, size, stats (guns: damage,
  fire rate, magazine, loaded; heals: HP; armor: %; backpacks: size), value, and the sell price in the hideout.
  No placeholder text when you're not pointing at anything

## 0.8.1 (HUD polish, owner; first released as 0.7.13)
- **Health is a bar** with the number on it (green, yellow as it drops, red at 30 or less)
- **"Carrying $..." is gone from the raid screen** (it's still in the inventory)
- **The extract list shows for a few seconds** at the start of the raid and when you press O (then hides)
- **Hotbar (owner's layout):** 1 and 2 = your guns, **3 = Meds** (all your heals; uses the one that fits how hurt
  you are, same as H), 4 and 5 = free for later (grenades...), 6 = **Knife (V)** (6 swings it too). Heals no longer
  bind to keys one by one. Smaller slots; empty ones are faint
- The bottom of the screen is much less crowded
- **ONLINE panel:** just your name, Go online and Close (no server address box; it always uses the game's server)

## 0.8.0 (hideout fixes, owner; first released as 0.7.12)
- Hideout messages ("Sold Antique Vase for ...") show in full under the top bar and fade out (they were cut off)
- The ONLINE button shows where you are with the panel closed: "ONLINE ●" (online), "IN QUEUE (1/2)",
  "RAID IN 21s"
- Teammates' name tags are smaller

## 0.7.11 (no gun when unarmed)
- Other players' models only show a gun while they're holding one (the character models have a rifle built in;
  separate gun models are planned, see BACKLOG)

## 0.7.10 (Raider models, owner)
- **Raiders have their own look** instead of a red-tinted PMC: dark gear with a red armband, heavy armor with
  shoulder plates and a groin flap, skull masks, gas masks, balaclavas, visored heavy helmets, hoods or red bandanas,
  and an RPK with a drum mag. Easy to tell apart from scavs (ragtag) and players (PMC gear) at a glance
- Random outfits like scavs (2,880 combinations), and the same outfit for everyone online
- The PMC model is now only used for players
- Test fix: the spawn test now accepts the first Raider arriving as a duo (the new model's random outfits changed
  the test's random rolls so a duo came up)

## 0.7.9 (multiplayer: shared loot)
- **Loot is shared online.** Crates, lockers and safes have the same contents for everyone (rolled by the
  server): take something and it's gone for the others
- **One player at a time** can have a container open; anyone else trying gets "Someone else is looting that"
  (you each still search it yourself)
- **Scav and Raider bodies** leave body bags everyone sees and can loot
- **Dead players drop a body** ("Name's Body") with everything they carried (not the secure pocket): PvP loot
- **Dropped items** become a bag everyone sees; emptied bags disappear for everyone
- Solo raids work exactly as before

## 0.7.8 (multiplayer: everyone sees the same AI)
- **Scavs and Raiders are back in online raids, and everyone sees the same ones.** They run on the server (each
  raid has its own), with the same behavior as solo: patrols, spotting, hearing, cover, healing, Raider duos, spawn
  budget. Everyone sees the same scavs in the same places, wearing the same outfits
- They **see, hear, shoot and rifle-butt every player** in the raid (footsteps, gunshots, near misses); their hits
  go through your armor as usual
- **Your shots and knife hit them on the server** (hit markers, sounds and kills like solo; backstabs still kill)
- The **knife works on other players too** now (45 damage, backstab kills)
- Scavs pop into voxels for everyone when they die. Their **body bags (loot) come in the next update** (shared
  loot)
- Fix: a scav whose target left (died/extracted/disconnected) between sight checks could crash its AI (only
  possible with more than one player)

## 0.7.7 (multiplayer: shooting each other)
- **You can shoot other players online** (friendly fire is on: teammates too). Hit markers, hit/headshot sounds and
  the kill sound work like against scavs; kills count on the end screen
- **The server decides every hit:** each online raid has its own copy of the map on the server, so walls stop
  bullets, and damage comes from the gun's stats (AK 28, x2 to the head; pistol 17, x2.5), never from the shooter
- **Lag compensation:** a shot is checked against where the target was *on your screen* when you fired, so a shot
  that looked like a hit counts
- Your armor protects you from other players like it does from scavs
- The server ignores shots that couldn't be real (impossible fire rate, fired from somewhere you aren't, not a gun)
- At most 40 players online at once, so a flood of fake connections can't swamp the server
- README shows the current version (it still said 0.5.7)

## 0.7.6 (other players' heads look around)
- Other players' **heads** now tilt up and down with where they look; their gun stays put (owner: it was the gun
  that moved)

## 0.7.5 (Heroku server address)
- ONLINE now connects to the game server on Heroku (`bloxov-server-0f9c9a343ceb.herokuapp.com`) by default

## 0.7.4 (build fix)
- Fixes the web build, which stopped deploying at 0.7.2: on a fresh copy of the project (like the build
  server's), the online code loaded the player code before the game's sounds were imported. 0.7.2 and 0.7.3
  go live with this

## 0.7.3 (multiplayer: matchmaking)
- **ONLINE** in the hideout (was JOIN ONLINE): pick a name and **Go online**. Room codes are gone
- **Party up:** everyone gets a party code; a friend types it in to join you (duos max). Your party stays
  together between raids
- **Queue:** solos and duos queue into the same raids. Once 2 players are waiting, a **30-second countdown**
  gives others time to join, then everyone waiting goes into one raid together (up to 6; a full queue starts at
  once; a duo is never split up). **No joining a raid that's already running**
- **Start now:** an online raid with just you (or your party), no queue: for testing
- **Teammates get a green name tag** (friendly fire is on); other players get none
- One server now runs **several raids at once** (up to 4)
- START RAID is still the solo raid against the AI (offline)
- The game server goes up on Heroku (student credit)

## 0.7.2 (multiplayer: see each other properly)
- Other players now **crouch, lean, sprint and aim** where you can see it, their gun follows where they look,
  their legs walk, and they **fall over when they die** (and vanish when they extract)
- **Smooth movement:** other players are drawn a tenth of a second behind, gliding between updates instead of
  jumping 20 times a second
- Their hitboxes already follow their pose (crouched = smaller, leaning = head off to the side), ready for
  shooting each other in the next update
- The server ignores malformed updates (a broken or tampered game can't crash everyone else)

## 0.7.1 (online server)
- **There's a real server now** (once the owner's Fly.io account is connected): JOIN ONLINE goes to
  `wss://bloxov-server.fly.dev` by default, so you and your friends can join the same room from the live link
- The server updates together with the game, so versions always match
- It sleeps when nobody's online and wakes up when someone joins (the first join can take a few seconds)
- Typing an address without `ws://`/`wss://` now uses a secure connection (needed from the https page)

## 0.7.0 (multiplayer step 1: connect)
- **JOIN ONLINE** in the hideout: enter a server address and a room code, and everyone with the same code lands in
  the same raid (up to 6 players). START RAID is still solo and works exactly as before
- **You can see the other players** walking around (PMC model). They can't shoot or be shot yet (0.7.2)
- The server runs the raid clock (join late and you get the time that's left) and picks the open extracts, so
  everyone in the room has the same ones
- Online raids have **no scavs or Raiders yet** (they move to the server in 0.7.3), and loot is still separate
  for each player (shared in 0.7.4)
- The Esc menu doesn't pause an online raid
- Wrong code, full raid or an outdated game: the Join box says why
- Server: the same game, started with `godot --headless -- --server` (no server online yet: that's step 7)

## 0.6.15 (Raiders)
- **The AI "PMCs" are now called Raiders** (owner's name). Same behavior. Real PMCs will be other players once
  multiplayer exists
- **Raiders look different:** a red-brown recolor of the PMC model for now (own models later). The original PMC
  look is untouched and saved for real players
- Their bodies are "Raider Body" bags; their loot table is unchanged (just renamed)

## 0.6.14 (scavs fall back later)
- Hurt scavs now fall back to heal **below 30% health** (was 40%), so they stay in the fight longer.
  PMCs still fall back at 40%

## 0.6.13 (harder PMCs; scav teamwork removed)
- **PMCs are harder to fight** (scavs behave exactly as before):
  - They **hear gunshots twice as far away** and come toward fights
  - In a lull they sometimes **flank**: circle around to hit you from the side instead of taking cover
  - Closing in on you they **sneak**: slower, and their footsteps go silent
  - They **hunt longer** (chase 15 s, search 10 s) and take cover sooner and more often
  - They can **heal twice**
  - **15% of PMCs arrive as a duo**: a partner that sticks with them (still 5 PMCs per raid in total)
- **Removed scav radio calls** (0.6.12): owner didn't like it

## 0.6.12 (scavs: teamwork)
- **Scavs call for help:** when one spots you (or gets shot) it radios enemies within 30 m, and they **jog over**
  to roughly where you are. They don't know your exact spot. One scav is a speed bump; a group is a fight

## 0.6.11 (scavs: getting hurt)
- **Badly hurt scavs fall back and heal:** below 40% health a scav retreats to nearby cover and patches itself up
  (+40 HP over 4 seconds, once per life). You'll see it lean in while healing
- **Shooting it interrupts the heal**: a wounded scav that ran for cover is worth pushing

## 0.6.10 (leaning, owner idea)
- **Lean with Q / E** to peek around corners: your head shifts sideways and tilts. You walk slower and can't sprint
  while leaning, and you can't lean through a wall
- **Interact (search/loot) moved from E to F**
- **"Lean: tap to toggle"** option in the Esc menu (tap Q/E to lean, tap again to stop; planned for touch screens)
- Scavs see your leaning head: peek out and they can spot you, and if your body is behind cover they aim for your head

## 0.6.9 (scavs: cover during breaks, owner direction)
- **Fighting comes first:** while you're shooting at a scav it fights back from where it is
- **In a break** (about 2 seconds with no shots, hits or near misses, between its own bursts) it moves to a nearby
  spot you can't see, waits about 1.5 seconds, then peeks back out to keep fighting. At most once every 10 seconds
- It only picks spots it can actually walk to quickly (not the other side of a building)

## 0.6.8 (player-like scavs, owner idea)
- **Scavs "loot" like players:** at a crate they stop, lean in and search it for 3-6 seconds before moving on.
  They don't take anything (they only carry what they spawned with), but **while searching they're distracted**
  and slower to notice you: a good moment to sneak up or take the first shot
- **About 1 in 3 trips is a jog** instead of a walk
- Fixed: a scav's hit jolt and melee wind-up leaned the wrong way (forward instead of back)

## 0.6.7 (scavs: patrols, owner feedback)
- **Unaware scavs patrol the map** instead of hanging around where they spawned (the map edge): they walk to a
  destination (usually a loot spot, sometimes anywhere they can reach), pause there for 2-6 seconds, then move on
- **They walk at a normal pace** (~2 m/s, you walk at 3.4) instead of a slow 1 m/s stroll, and stand around less

## 0.6.6 (scavs: getting around)
- **Scavs find their way around buildings and crates** instead of walking into walls. The raid builds a map of
  where they can walk when it starts, and they follow paths when investigating a noise, chasing you to where
  they last saw you, closing in, or wandering
- Idle scavs stroll to spots they can actually reach (still calm and slow-turning)
- In a fight, strafing and backing off won't push them into a wall; they switch sides instead
- If they can't reach a spot (e.g. you're on top of something), they go as close as they can and search there

## 0.6.5 (more enemies per raid, owner)
- **20 scavs** per raid (3 at the start, then one every 25-35 seconds so they're spread over the whole raid)
- **5 PMCs**, arriving around minutes 2, 3½, 5, 6½ and 8
- Still never more than 5 alive at once

## 0.6.4 (limited enemies per raid, owner idea)
- **Each raid has a limited number of enemies**, spread over the 10 minutes. Clearing an area now actually
  makes it safer (it used to refill every 5 seconds, forever)
  - **12 scavs:** 3 at the start, then about one every 40-60 seconds
  - **3 PMCs:** they arrive around minutes 3, 5 and 8 (late-raid pressure)
  - Never more than 5 alive at once; new ones spawn away from you and out of your sight
- Numbers are placeholders until the maps exist (owner will retune)

## 0.6.3 (scavs: melee bash, owner idea)
- **Get within ~1.6 m of a scav and it bashes you with its rifle butt.** It leans back to wind up (0.3 s, you can
  see it coming), then hits: **20 damage, a hard shove, your aim jolts, and you can't aim down sights for 0.6 s**.
  1.5 s cooldown. It still prefers backing off and shooting; the bash is for when you close the gap anyway
- **PMCs bash harder and faster** (25 damage, quicker wind-up, 1.1 s cooldown)

## 0.6.2 (scavs: close range)
- **Fixed: running into a scav made its shots miss you.** Its bullets started at the tip of its gun barrel, so
  with you right in its face they started *past* you. They now start from its chest (the tracer and sound still
  come from the gun)
- **Point blank (under 4 m), scav shots almost always hit** (90%)
- **Scavs keep about 3 m away:** get closer and they back off (with a little sideways movement) while shooting,
  instead of walking into you

## 0.6.1 (scavs: spotting, near misses, calmer wandering)
- **Gradual spotting:** a scav needs you in view for a moment before it notices you: about 0.25 s up close,
  up to ~1.8 s at 40 m. **Crouching or standing still** makes you slower to notice, **sprinting** faster.
  Scavs that are already investigating or searching notice faster
- **Breaking line of sight works:** a scav that loses you has to re-spot you (faster than the first time)
  instead of tracking you anywhere it has a clear view
- **Near misses:** a bullet passing within 2.5 m of a scav gets its attention even if it's too far away to hear
  the shot. It turns toward roughly where the shot came from
- **Calmer idle scavs:** they change direction every 3.5-8 s (was 1.5-4), mostly small turns, and turn slowly,
  so sneaking up for a backstab is possible

## 0.6.0 (scavs update, step 1: senses)
Start of the scav update (`docs/SCAVS_PLAN.md`).
- **Hearing = investigating.** A scav that hears you (shots, footsteps, knife, searching a crate) walks over to
  *roughly* where the sound came from and looks around. It no longer instantly knows where you are
- **No more tracking through walls.** Lose its sight and it goes to where it **last saw** you, searches for a few
  seconds, then goes back to wandering. Breaking line of sight and moving is now a real escape
- Getting shot while unaware: it knows roughly where it came from and turns that way
- **Shorter hearing for gunshots** (owner): AK 35 → 25 m, pistol 25 → 18 m
- **Unaware scavs see 180°** in front of them (was 120°); only directly behind them is blind
- Scavs pick the closest player (ready for co-op)

## 0.5.9 (version in the hideout)
- The hideout's top bar shows the game version (next to "BLOXOV · HIDEOUT"), like the corner in a raid

## 0.5.8 (code cleanup + fixes)
Whole-codebase cleanup (no gameplay changes beyond the fixes below). Owner-approved changes:
- **Damage numbers show the real damage** after armor (an AK body shot on a PMC shows 22, not 28)
- **Raids start with 3 enemies** as intended (a timing quirk added a 4th right away)
- **Searching:** looking at a different container while holding E starts the search over (no more finishing
  crate B with crate A's progress)
- **Hotbar:** moving a heal around inside your own inventory no longer re-binds one you unbound
  (heals picked up from outside still bind; right-click > Bind to hotbar to add one yourself)
- **"No room in ..."** message when moving something into a full container/inventory (it used to silently do
  nothing, or drop gear on the ground)
- One wording for "Empty your backpack first"

Fixes:
- **Infinite healing exploit:** using your last bandage while dragging it left a 0-count bandage that healed forever
- Dropping a gun on the ground (or in a bag) no longer empties its magazine
- Dropping items below the stash's scroll area no longer puts them in rows you can't see
- Shift+clicking a medkit into your inventory binds it to the hotbar like bandages
- The hideout uses your saved volume (it ignored it until your first raid)
- Free kit no longer duplicates ammo when your pockets already hold some
- Saves are safer: removed/renamed items can't wipe your loadout, a broken save is backed up
  (`profile.bad.json`) instead of silently replaced, and a gun's loaded rounds survive a stash re-sort
- Crouching only shrinks your own hitbox (co-op prep)

Under the hood: gun and knife share their hit code and kills are counted per player; the inventory screen lost
~15 duplicated blocks; dead code and stale comments removed; docs updated (README, design docs, item list).
Tests: split into 28 named sections with a reset between them, run in ~1 s instead of ~40 s, can run one section,
and no longer touch your local save. CI fails on engine errors too and uses current GitHub actions.

## 0.5.7 (fixes: impact effects, sneaking, knife)
- **Fixed (since the start): bullet impacts, sparks and death bursts appeared in the middle of the map**
  instead of where they happened
- **Scavs can't see behind them anymore.** While unaware they only spot you inside a 120° view in front of them
  (they used to see in every direction). They still hear you walking: **crouch-walk to sneak up** on them.
  Once alerted they track you as before
- Knife fixes: backstabs now actually work in a real raid (the swing used to warn the scav before the blade hit),
  backstabs kill armored PMCs too, the stab is cancelled if you die or start healing mid-swing,
  no more one-frame flicker of the knife, and the swing has its own whoosh (it was playing the reload sound)

## 0.5.6 (knife, weaker pistol)
- **Knife on V.** Everyone always has one: it isn't an item, so you can't lose or sell it. Works with any gun out
  (cancels aiming and reloading). 45 damage from the front, **one-hit kill from behind**. Quiet (only very close
  enemies hear it). For point-blank fights and sneaking up on scavs
- **Pistol: 17 body damage, 2.5x headshots** (6 body shots or 3 headshots on a scav). A weak sidearm that rewards
  aiming for the head. Headshot multiplier is now per gun (AK stays 2x)

## 0.5.5 (AK kills slower)
- Headshots back to 2x (from 3x): the AK needs **2 headshots**, no more one-taps
- AK damage 34 → 28: **4 body shots** on a scav (about 0.3 s of full auto instead of 0.2 s), 5 on an armored PMC
- Pistol unchanged (4 body / 2 head). You still die in 7 scav hits

## 0.5.4 (hit feedback, kept subtle)
- **Scavs flinch when you hit them:** they stop firing for a moment, aim worse for ~1 second, and visibly jolt.
  Whoever lands the first hit has the edge now (same as your flinch when you get shot)
- **No more kill marker.** A kill looks like any other hit on the crosshair; you find out by seeing them drop
  (the kill sound stays)
- **Damage numbers are off by default.** Turn them on with "Show damage numbers" in the Esc menu

## 0.5.3 (time to kill: lethal-leaning middle)
- **You die in 7 scav hits** (was ~13). Light armor: 9 hits, heavy armor: 12. PMCs hit harder (6 hits)
- **Scavs have 100 HP, like you.** AK: 3 body shots, **1 headshot kills**. Pistol: 4 body shots, 2 headshots
- **PMCs wear armor** (take 80% damage): 4 AK body shots
- Headshots now do 3x damage (was 2x). AK damage 22 → 34, pistol 18 → 25
- Scavs and PMCs aim a bit worse, so the danger is getting caught in the open, not random hits from far away

## 0.5.2 (AK recoil way up)
- AK kicks about 3x harder: an 8-round burst climbs ~8°, a full 30-round spray ~20° if you don't pull down.
  Long sprays ease off a bit after ~12 rounds. More of the kick stays in your view (less is just visual)

## 0.5.1 (guns update: accuracy, recoil, flinch)
- **Accuracy by stance** (AK, scav chest at 20 m): hip fire standing ~75% hits, crouched ~90%, walking ~20%.
  Aimed: 100% standing or crouched, ~90% walking. Shots now land evenly in a circle instead of a square
- **Real recoil.** Each shot pushes your view up and it stays there while you fire: pull the mouse down against it.
  Full-auto has a learnable pattern (climbs hardest over the first shots, then drifts side to side).
  When you stop firing, any recoil you didn't pull down settles back. Crouching cuts recoil by 15%
- Pistol: stronger kick per shot that settles between taps, better hip fire than the AK
- **Getting shot flinches you:** your aim gets knocked and your next shots are looser for a moment
- Spraying blooms less while aimed

## 0.5.0 (guns update, step 1: aim down sights)
- **Hold right-click to aim down sights.** The gun comes to the center of the screen, the camera zooms in
  (AK more than the pistol) and the crosshair goes away: aim with the gun's sight
- Aimed shots are very accurate; **hip fire is much looser** now (AK more than the pistol), so aim for anything past close range
- While aiming you move at 70% speed and can't sprint (aiming wins if you hold both). Mouse look slows down with the zoom
- Aiming in takes a moment: AK 0.28 s, pistol 0.16 s. Reloading drops you out of aim
- Plan for the whole guns update: `docs/GUNS_PLAN.md`
- Test fix: the gameplay test starts from a fresh profile (a save left over from an earlier local run broke it)

## 0.4.0 (M1: stash & trader, the loop is complete)
- **Hideout** between raids (the game now starts here): your **stash** (8×30, scrolls), your **loadout**
  (equipment, pockets, secure pocket, backpack) and the **trader**. Drag freely between stash and loadout, then START RAID
- **Loot carries over.** Extract and you come back with everything you carried
- **Death / MIA:** you lose your loadout, **except the secure pocket**. Closing the tab mid-raid counts as dying
- **Trader:** buy AK, pistol, rifle rounds ×60, pistol rounds ×50, bandages, medkits, light armor, small/medium backpacks
  (120% of value). **Sell** anything with right-click: valuables for full value, gear for 60%
- **Free kit** (pistol, 30 rounds, bandage) when you own no weapon and can't afford one, so you can never get stuck
- **Saving:** money, stash, loadout (incl. each gun's loaded rounds and your hotbar) and stats are saved in your browser
- New profile: $3,000 and the usual starter kit
- End-of-raid screen goes back to the hideout and shows your money and stats

## 0.3.7 (inventory redesign, step 2: equipment + hotbar)
- **Equipment slots** in the inventory screen: Primary, Secondary, Armor, Backpack. Drag items on to equip, drag off
  to unequip (dropping onto a filled slot swaps), Shift+click to quick-equip/unequip, right-click Equip/Unequip/Drop
- **Guns are items.** AK Rifle (primary, full-auto) and a new **Pistol** (secondary, semi-auto, 12 rounds, pistol ammo).
  Each gun keeps its own loaded rounds. **1/2** switch weapons (short swap time); no gun = unarmed
- **Armor:** light (−20% damage) and heavy (−40%)
- **Backpacks:** small 4×3, medium 5×4, large 6×5. Your backpack grid is whatever you wear; no backpack = no grid.
  A backpack has to be empty to take it off
- **Secure pocket** (2×2), shown in the inventory. (Keeping it through death matters once the stash exists)
- **Hotbar** at the bottom of the screen: 1/2 weapons with loaded/carried ammo, **3–6** quick-use items.
  Heals bind themselves when picked up; right-click → Bind/Unbind
- Inventory screen is now three columns: container · equipment + pockets + secure · backpack
- Loot: pistols, pistol rounds, armor and backpacks show up in lockers, crates, safes and on scavs/PMCs
- Start kit: AK (loaded), medium backpack, 60 rifle rounds, a bandage

## 0.3.6 (inventory redesign, step 1: grids)
- Tarkov-style grid inventory: **pockets (4×1)** and a **backpack (5×4)**. Items have sizes (watch 1×1, laptop 2×1,
  medkit 2×2, golden toilet 2×3) and you fit them like Tetris
- Drag & drop between grids; **R rotates** while dragging; drop onto a matching stack to merge
- **Shift+click** quick-moves between a container and your inventory; **right-click** for Use / Split / Drop
- Stacking: rifle rounds ×120, pistol rounds ×50, bandages ×5
- **Ammo is now an item.** Rounds sit in your grid; reloading pulls them from your inventory. HUD shows rounds carried
- Loot containers are grids too (crate 4×3, locker 4×4, safe 3×3, bodies 4×3) and roll stacks (e.g. 20–60 rounds)
- Placeholder item icons: blocks sized to the item, rarity-colored border, short name and count
- You start each raid with 60 rifle rounds and a bandage (until the stash/loadout exists)
- HUD shows the value you're carrying; the end screen lists stacks ("Rifle Rounds x84")

## 0.3.5 (scav redesign, PMCs)
- Scavs use a new Blender model: ragtag scavengers in tracksuits, jeans, old jackets and hoodies, with balaclavas,
  beanies, caps, ushankas or old helmets, cheap chest rigs, and an old wood-stock AK
- New enemy: **PMC**. Modern operator look (helmet with headset, plate carrier, knee pads, gloves, black rifle with
  an optic). Tougher than a scav: 90 HP, quicker to react, more accurate, longer bursts, better loot. AI for now;
  they'll become other players later. About 1 in 4 spawns is a PMC
- Every scav and PMC spawns with a random outfit (hat, head, top, vest, pants, boots, gloves...), so no two look alike
- Legs now swing from the hips when walking

## 0.3.4
- Crate redesigned as a military hard transport case (1.1 × 0.5 × 0.6 m): olive paint, lid seam, latches, stencil
- Crate collision resized to match. It's now too low to use as cover (by design)

## 0.3.3 (first real art)
- Loot crates use the hand-made Blender crate model (16 px/m texture, Bloxov palette) instead of colored boxes
- Pixel-art models get crisp "nearest" texture filtering and matte materials automatically (`scripts/pixel_model.gd`)

## 0.3.2 (movement: noise, crouch, stamina)
- Footsteps: you hear your own steps, and scavs hear them too. Sprinting carries ~15 m, walking ~7 m, crouch-walking is silent. Landing is loud (~10 m)
- Scavs have footsteps, so you can hear them coming
- Crouch (C, toggle): 1.8 m/s, lower camera, smaller target, tighter spread. Sprint or jump to stand up
- Stamina: ~8 s of sprint, jumps cost stamina. Run dry and you can't sprint until it recovers to 25%. Bar shows under your HP when not full
- Scavs aim at your actual chest/eye height, so crouching behind cover matters

## 0.3.1 (movement pass)
- Slower, heavier movement: walk 3.4 m/s (was 5), sprint 5.6 m/s (was 8.5); slower backwards and sideways
- Sprint only works moving forward, lowers the gun across your body, and adds a small FOV boost
- Gun takes 0.3 s to come up after sprinting before you can fire (no more instant stop-and-shoot)
- Jumps are lower (~0.6 m) with very little air steering, a short cooldown, and a brief slowdown on landing
- Shooting in the air is much less accurate
- Head bob, strafe lean and landing dip on the camera; bigger gun bob while sprinting
- Getting shot pushes you less
- Scavs miss more when you're sprinting (same as before, now tied to actually sprinting)

## 0.3.0 (Phase 2: the loop)
- Raids: 10-minute timer, random spawn point, 2 of 3 extracts open each raid (green beam + name)
- Stand in an open extract for 7 seconds to get out; running out of time = Missing in Action
- Loot containers: crates outside, lockers in buildings, safes in the bunker (loud to crack). Hold E to search
- 14 items across 5 rarities (yes, including the Golden Toilet), ammo boxes, bandages and medkits
- 10-slot backpack (Tab): items take 1-4 slots; take, drop, put back, use
- Dead scavs drop a bag you can loot
- H heals with the best-fitting bandage/medkit (takes time, can't shoot meanwhile)
- End-of-raid screen with your loot, its value, and session totals
- HUD: raid timer, bag value, search prompts and progress, extract list (O)
- Starting reserve ammo lowered to 90, so ammo boxes matter

## 0.2.3
- Version number shown in the menu and the top-right corner
- This changelog; releases are tagged in git

## 0.2.2
- Web builds are cache-busted and the page reloads itself when a newer version is deployed (fixes Brave/Chrome showing an old build)

## 0.2.1
- Esc pause menu with volume and mouse sensitivity sliders (saved between sessions)
- Zombie rushers replaced by armed scavs: radio callout when they spot you, 3-round bursts, range-based accuracy, strafing
- Red arrow showing which direction you're being hit from

## 0.2.0 (Phase 1: move + shoot)
- Rifle: full-auto, spread and bloom, recoil, reload, headshots, tracers, muzzle flash, impact sparks, damage numbers, hit and kill markers
- Practice dummy in front of spawn
- Rusher enemies that chase and punch, and explode into voxels
- Health, ammo, damage flash and death screen
- Generated placeholder sound effects
- Automated gameplay test in CI

## 0.1.2
- F3 debug overlay (FPS, mouse input)
- Mouse is no longer re-captured on every click

## 0.1.1
- Fix camera randomly snapping in Chrome (raw mouse input + spike filter)

## 0.1.0 (Phase 0: setup)
- Godot project with a first-person controller
- Gray-box town: roads, buildings, crates, extraction markers
- Automatic web build and deploy to GitHub Pages
