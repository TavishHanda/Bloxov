extends CharacterBody3D
## The AI's settings (everything set per scene: scav, Raider, sniper, Bon) and shared state, plus small helpers.
## The AI is one object built from a chain of scripts, each adding one part (split up in 0.14.6, no behaviour change):
## scav_base.gd -> scav_senses.gd (seeing, hearing, alerting others, voice) -> scav_movement.gd (paths, patrols,
## level of detail) -> scav_fight.gd (tactics, cover, shooting, melee, healing) -> scav_hits.gd (what a hit makes it do) ->
## scav.gd (class Scav: the per-frame brain, damage and death, online). Each part can use everything from the parts before it.

enum State { IDLE, ALERT, ENGAGE, DEAD, INVESTIGATE, SEARCH }

@export_group("Movement")
## (0.24.2, owner: about 7% slower, was 3.6; Raiders and Bon 3.9 -> 3.6 in their scenes.)
@export var move_speed := 3.35
## (0.12.7, owner: players on hills shot scavs that never noticed them: 50 m before.)
@export var sight_range := 75.0
## While unaware, a scav only spots you inside this field of view (degrees); it can still hear you.
## Once alerted it tracks you in any direction.
@export var view_angle_deg := 180.0
## Chasing a player it can't see: gives up on the last-seen spot after this long and starts searching.
@export var give_up_time := 6.0

@export_group("Patrol")
## Unaware scavs walk between destinations at this fraction of move_speed (0.55 x 3.35 = about 1.8 m/s),
## pausing this long (seconds) at each one.
@export var patrol_speed := 0.55
@export var patrol_pause_min := 1.0
@export var patrol_pause_max := 3.0
## Like a player: at a loot spot it stops and "searches" the container for a while (it doesn't take anything;
## owner, 0.6.8). While searching it's distracted: slower to notice you.
@export var loot_time_min := 2.0
@export var loot_time_max := 4.0
@export var spot_looting_mult := 1.6
## Chance a patrol leg is a jog instead of a walk, and the jog speed (fraction of move_speed, ~3 m/s).
@export var jog_chance := 0.33
@export var jog_speed := 0.85

@export_group("Spotting")
## Seconds a scav needs you in view before it notices you: quick up close, slow far away.
## (0.12.6, owner: scavs should be pretty aware and spot you fairly easily: 0.25 / 1.2 s before.
## 0.12.7: far is now at 75 m instead of 50, so 1.0 s there keeps 50 m at about 0.7 s.)
@export var spot_time_near := 0.15
@export var spot_time_far := 1.0
## Crouching or standing still makes you slower to notice; sprinting faster (multipliers on spot time).
@export var spot_crouch_mult := 1.4
@export var spot_still_mult := 1.0
@export var spot_sprint_mult := 0.6
## Already suspicious (investigating/searching) or re-finding someone it was fighting: notices faster.
@export var spot_suspicious_mult := 0.6
@export var spot_reacquire_mult := 0.4
## Trees between it and you (trunks within woods_near m of the line) make you slower to spot (0.34.6, owner: "hard"
## for them to see through trees): each one multiplies the spot time by woods_spot_mult, and woods_hide_trees or more
## past woods_hide_range m hide you from spotting altogether. Not in a fight (it already knows where you are).
@export var woods_near := 1.5
@export var woods_spot_mult := 1.5
@export var woods_hide_trees := 3
@export var woods_hide_range := 25.0
## After losing sight this briefly, it still keeps tracking you (it was just looking at you).
@export var reacquire_grace := 0.3
## After losing sight of you in a fight it still knows where you are for this long (seconds; heard you, saw you
## move): it heads for where you really are and spots you again the moment you're in view, e.g. through a window
## (0.12.36, owner: indoors it lost you as soon as you broke line of sight).
@export var track_time := 5.0
@export var track_range := 35.0
## A bullet passing this close (meters) gets its attention, even if it's too far to hear the shot.
@export var near_miss_radius := 2.5
## A friend dying this close (meters) gets its attention too: it turns toward roughly where the shots came from
## (0.12.7). Up to `buddy_hear_radius` it notices anyway; farther, only if it can see the body.
@export var buddy_see_radius := 35.0
@export var buddy_hear_radius := 12.0

@export_group("Hearing")
## Sounds this loud (noise radius, meters; gunshots) alarm it: it jogs over instead of walking (0.12.7).
@export var alarm_noise := 30.0
## How far off a heard sound's spot can be (meters): it investigates *roughly* where the sound came from.
@export var noise_uncertainty := 3.0
## Walks at this fraction of move_speed while investigating.
@export var investigate_speed := 0.6
## Seconds spent looking around at a spot (a sound it investigated, or where it lost you) before giving up.
@export var search_time := 5.0
## Lost you in a fight: it hunts for you this long (seconds) around where it last saw you, walking to spots within
## hunt_radius (indoor ones first, each searcher picking a different one), then patrols again, wary for wary_time
## (quicker to spot you). (0.12.14, owner: smarter search, about 30 s.)
@export var hunt_time := 30.0
@export var hunt_radius := 18.0
@export var wary_time := 30.0

@export_group("Shooting")
## Fires at you from this far; beyond it, it closes in first.
## (0.12.8, owner: far-off scavs just looked at you, then went for cover: 40 m before. Far shots rarely hit.)
## (0.12.12: 75 m in 0.12.8-0.12.11, owner: "lower by 5".)
@export var shoot_range := 70.0
## Delay between spotting the player and starting to aim. Gives you a moment to react. It scales with distance
## (reaction_time up close, reaction_time_far at reaction_range and beyond): a quick pass behind a far window
## shouldn't get you shot the instant you appear.
## (0.12.30, owner: "reaction time is still really slow": spotted -> first shot was 0.65 s, now 0.35 s.)
@export var reaction_time := 0.2
## The prep at reaction_range and beyond (seconds). Far AI take longer to line a shot up.
@export var reaction_time_far := 0.8
## Distance (meters) where the far reaction time is reached; nearer interpolates.
@export var reaction_range := 45.0
## The first shot after a fresh sighting is a snap shot: it lands this share as often (1 = no penalty).
@export var first_shot_accuracy_mult := 0.7
## Jiggle peeking (0.43.10, owner 2026-12-31: "the AI's have trouble when the player jiggle peaks them, i think its because
## they lose LOS"; picked "AI PMCs, Raiders and bosses" 2027-01-01): losing sight of a player started its aim over, so quick
## peeks were free. With this on it keeps its aim on where you went out of sight for HOLD_AIM s, and if you come back out
## there it fires HELD_REACTION s later. Your first peek and a new spot are as before; so are scavs, snipers and Volt (his
## full second of aim is his warning). See scav_fight.gd, "Holding a corner".
@export var holds_aim := false
## Getting shot (or a bullet whizzing past) while unaware startles it: it turns and starts aiming after only this
## long, so whoever sees first gets the first shots, not a free kill (0.11.16: before, it died before it reacted).
@export var startle_reaction_time := 0.15
@export var aim_time := 0.2
## The longest burst. Each burst is a random length: longer up close, short taps far away (0.12.6, owner: not
## always 3). 1 = single shots (snipers).
@export var burst_size := 3
@export var burst_interval := 0.13
@export var burst_cooldown_min := 0.75
@export var burst_cooldown_max := 1.0
## Time to kill: 15 = an unarmored player (100 HP) dies in 7 hits (9 with light armor, 12 with heavy).
@export var shot_damage := 15
## Damage a hit with a shotgun (Mauler, Brawler) in its hands, for AI whose own number replaces the shotgun style's
## (AILoadouts.STYLES). Raiders, Troopers and AI PMCs (0.40.45, owner). 0 = the style's.
@export var shotgun_damage := 0
## Chance each bullet hits: accuracy_near up close, accuracy_far at accuracy_range, then down to accuracy_long at
## shoot_range (0.12.8, owner: "at far their accuracy should be even worse ... a gradient, as they get closer it's better").
@export var accuracy_near := 0.6
@export var accuracy_far := 0.27
@export var accuracy_range := 28.0
## (0.12.9, owner: too low; scavs bottom out at about 10%. 0.13.1, owner: far range buffed to 30% / 18%. 0.20.25, owner:
## "nerf the scav accuracy from far ... by like 10%, close is fine": 27% / 16%.)
@export var accuracy_long := 0.16
## Accuracy lost when the player is moving fast (sprinting).
@export var moving_target_penalty := 0.25
## Point blank (closer than this, meters): shots almost always hit.
@export var point_blank_range := 4.0
@export var point_blank_accuracy := 0.9
## Settling in (0.34.14, owner, scavs only: a playtester was "hit by a scav's first shot every time"): each time it
## starts shooting at someone (no shot for opening_reset seconds), its first shots' hit chance is multiplied by these,
## in order (scav.tscn: 0.4, then 0.7; then normal). Empty = no settling in (Raiders, Bon, guards, snipers).
@export var opening_shot_accuracy := PackedFloat32Array()
@export var opening_reset := 5.0
## Keeps at least this far from its target: closer and it backs off while shooting.
@export var min_distance := 1.5
## Each one's hit chances (near, far, long) times a random 1 +/- this, rolled once when it spawns (AI PMCs, 0.36.1:
## so they don't all shoot alike). 0 = everyone exactly the scene's numbers (every other AI).
@export var skill_spread := 0.0

@export_group("Cover")
## Fights from cover (0.12.6, owner: a scav ran at him sideways with cover right beside it). In a fight it gets to
## a nearby spot you can't see, holds briefly, peeks out to where it can see you for a burst or two, ducks back,
## and repeats. It also ducks in a lull (this many seconds with no threat).
@export var lull_time := 2.0
@export var cover_search_radius := 12.0
## Closer than this (meters) it fights back first and only takes cover within close_cover_radius (0.12.30, owner).
@export var close_fight_range := 12.0
@export var close_cover_radius := 3.0
@export var cover_hold_time := 1.2
## At most one new cover spot per this many seconds. (0.12.10: 5 s before; owner: they kept running sideways in
## the open instead of hiding.)
@export var cover_cooldown := 2.5
## Chance that it shoots on a run to cover (0.40.50, owner: "they can shoot when running away"): quick bursts at half
## accuracy, turning back to run in between. Raiders, Troopers and guards on most runs, scavs on about a third.
## 0 = only on long runs, as before (bosses, snipers); AI PMCs always shoot on theirs.
@export_range(0.0, 1.0) var run_fire := 0.0
## Hit chance times this while it moves from spot to spot shooting, with no cover near (0.41.34, owner: scavs "miss a lot
## while moving so that its fair").
@export_range(0.0, 1.0) var move_accuracy := 0.65
## Each peek lasts this long (seconds, random), then it ducks back in; after this many peeks it re-thinks
## (a new spot, or chasing you if you've gone).
@export var peek_time_min := 1.5
@export var peek_time_max := 3.0
@export var peeks := 5
## Never takes cover (Bon, 0.17.3, owner: "more aggro, never runs to cover"): no ducking to reload or when shot,
## no hiding when sniped, no playing safe when hurt; it walks at you shooting. It doesn't chase non-stop though
## (owner: "there needs to be some break"): after chase_burst_min-max seconds of chasing it stops for
## chase_pause_min-max seconds, standing and firing or (reposition_chance of the time) stepping a few meters to one
## side while firing (never just standing there: it keeps shooting), then comes on again.
@export var never_cover := false
## Bon (0.21.18, owner: he mustn't stray too far from his guards, or he can be lured off alone): while any of his
## guards are alive he won't chase, push or go after you more than this many metres from the nearest one; he stands
## and fires from there until they catch up. 0 = no such leash.
@export var guard_leash := 0.0
## Its first burst in a fight may kill you outright (Bon, 0.21.18; his guards too, through their leader). Everyone
## else's opening burst can't, bar a small chance (Player.opening_kill_chance).
@export var opening_can_kill := false
@export var chase_burst_min := 3.0
@export var chase_burst_max := 5.0
@export var chase_pause_min := 1.5
@export var chase_pause_max := 2.5
@export var reposition_chance := 0.5

@export_group("Boss tactics")
## Bosses fight smarter than their men (0.40.47, owner: "the bosses are kind of stupid"). All off (0) for everyone else.
## Weaving: this share of its speed goes sideways while it comes at you or stands firing, swapping sides every
## WEAVE_MIN-MAX seconds, so it's never a still target. It keeps facing you and shooting.
@export_range(0.0, 1.0) var weave := 0.0
## You duck out of its sight: it fires at that corner for about this many seconds before it comes after you.
@export var corner_fire := 0.0
## Chance it then comes round another way instead of straight at the corner you're watching.
@export_range(0.0, 1.0) var corner_flank := 0.0
## While it can see you it sends its men round your sides, one each way, every this many seconds.
@export var orders_every := 0.0

## (0.41.4, owner) The hunter, Ace: the chance that he comes round your side at the end of a rush instead of taking a break.
@export_range(0.0, 1.0) var circles := 0.0
## (0.41.4, owner) The commander, Orbit: stays between these distances from you (meters), backing off or coming on as he
## fires, and leaves going in after you to his guards while he has any. 0 = off.
@export var stand_off := Vector2.ZERO

@export_group("Teamwork")
## Smarter fights (Scavs 2.0, owner: AI were "too dumb"). When it starts a fight it calls for help: unaware AI
## within this many meters jog over to where the fight is. 0 = never.
@export var help_radius := 35.0
## At most this many AI in a raid head over to a fight they heard or were called to at once; the rest go on alert
## where they are (0.12.11, owner: a friend in town had to fight 8-9 at once, they grouped up a LOT).
@export var max_responders := 4
## Sticks to its patrol area (Bon and his guards, 0.12.12, owner): ignores calls and sounds from outside it, and
## gives up a chase once it's more than `leash` meters past the edge of its area, heading back to patrol.
@export var stays_home := false
## Suppress and push (0.12.15, owner): you duck out of sight mid-fight and another AI is fighting you too: it keeps
## shooting at where you were for suppress_time seconds (pinning you in cover) while the nearest other one flanks.
## Chance it happens each time it loses you (Raiders always).
@export var suppress_chance := 0.5
@export var suppress_time := 5.0
@export var leash := 40.0
## Trips out of its area (Bon and his guards, 0.12.36, owner: "maybe go into the bank or other buildings in town
## from time to time, once or twice per raid"): this many at most per raid, each to a loot spot in another building
## within excursion_range meters (the bank more often than not), then back home. The second one only happens
## second_excursion_chance of the time.
@export var excursions := 0
@export var excursion_range := 75.0
@export var second_excursion_chance := 0.5
## Share of its open-ground patrol stops just outside its area (0.12.36, owner: guards should patrol outside too).
@export var outside_patrol := 0.0
## Started inside a building (0.20.14, owner: AI spawn inside buildings and patrol around): this share of its patrol
## stops are that building's rooms (or a loot spot in it, on any floor); the rest are just outside round the
## building, so now and then it steps out and comes back.
@export var indoor_patrol := 0.8
## Scavs and Raiders are rivals (0.12.17, owner): they ignore each other, but never answer the other side's calls
## for help, warn it or team up with it. raider.tscn and boss.tscn are "raider".
@export var faction := &"scav"
## Fights alone (AI PMCs, 0.36.1, owner: bots are always alone): its faction becomes its own when it spawns, so it never
## calls for help, answers a call, warns anyone or teams up to suppress and flank, and nobody does that with it.
@export var loner := false
## Leaves FightBudget out (AI PMCs, 0.36.1): it doesn't take the fight tickets scavs and Raiders share, or count
## toward their max_responders, so a bot never uses up the room another AI would have had to join a fight.
@export var uses_fight_budget := true

## Keeps under a roof (0.40.66, owner, for the park: "that map is a sniper haven so make sure most ai stay inside", and
## outside "always running to go indoors or at least go to cover"). The spawner turns it on for a map's AI (its
## `shelter`) and gives each one the insides of its area's buildings (shelter_buildings: a list of room spots each): it
## patrols those, runs whenever it has no roof over it, doesn't walk out to trouble farther than SHELTER_RANGE, and in
## the open with someone farther than that shooting or in sight it makes for cover or the nearest building.
@export var shelter := false
## (0.41.17, owner: "Stairways should be something that they go to just like move around the map ... make sure they
## don't chill near the stairway") The AI PMCs and all of Riptide's enemies that walk about (Raiders since 0.41.19,
## deckhands since 0.41.57) walk the map's stairs (Stairs) but never pick a spot to stop at on or right by them, and step
## off if they end up standing there; trading shots there, they walk off them shooting.
@export var keeps_off_stairs := false
var shelter_buildings: Array = []
const SHELTER_RANGE := 30.0
## Quicker to spot anyone for this much longer; how long it's been in the raid.
var _wary_left := 0.0
var _alive_time := 0.0

@export_group("Voice")
## Callouts: how deep its voice is (Raiders and Bon lower) and at most one callout per this many seconds.
@export var voice_pitch := 1.0
@export var bark_cooldown := 4.0
## Its own set of callouts (0.20.4): audio/voice/<voice_set>/ ("bon"); "" = everyone's.
@export var voice_set := ""
## Never says anything: no callouts, no chatter (AI PMCs, 0.36.1, players don't shout).
@export var silent := false
## While you reload or heal it pushes toward you (this fraction of move_speed) instead of strafing in place.
@export var push_speed := 0.8
## Chasing (0.12.33, owner: "they never push when in range to actually shoot"; cover is for when it sees you but
## you're too far to hit). Within chase_range it walks at you shooting (push_speed), all the way in (0.12.36,
## owner: "chase all the way into you"; the 0.12.34 dash-and-stop is gone: "they can just be walking and
## shooting"). Only chase_cover_chance of the time it runs to cover instead, and from cover in this range it peeks
## once, then comes out to chase. Badly hurt AI don't chase: they fight from cover.
@export var chase_range := 30.0
@export var chase_stop := 2.0
@export var chase_cover_chance := 0.1

@export_group("Raider behavior")
## Off for scavs except flanking (0.12.3, less often than Raiders); raider.tscn turns these on (owner, 0.6.13: harder to fight).
## Hears gunshots from this many times farther away, so it comes toward fights.
@export var hearing_mult := 1.0
## Chance (per lull in a fight) to flank: circle around to hit you from the side instead of trading shots.
@export var flank_chance := 0.0
## Moves quietly (slower, silent footsteps) within this distance of where it thinks you are. 0 = never.
@export var sneak_range := 0.0

@export_group("Sniper")
## Snipers (Scavs 2.0, scenes/sniper.tscn, owner): stays on its perch (within home_radius): never chases, takes
## cover or walks over to a noise; scans the area instead of patrolling.
@export var holds_position := false
## A scope glint you can see from far away when it's looking your way (bright while it aims at you), so you can
## spot it and shoot back (owner: visible, not hidden).
@export var glint := false
## Its shot sound (snipers: deeper, louder and heard farther than a scav's, owner: "different for sure").
@export var shot_pitch := 0.8
## The shot sound (its gun's: GunSounds, set from the loadout).
var shot_sound: AudioStream = GunSounds.DEFAULT_SHOT
@export var shot_volume_db := -3.0
@export var shot_unit_size := 6.0
## What the server tells players' games this is: which puppet scene they show (NetRaid.ENEMY_SCENES: 0 scav, 1 Raider,
## 2 sniper, 3 Bon, ...; each boss with a scene of its own has its own kind).
@export var net_kind := 0

@export_group("Bullets and grenades")
## (0.41.3, owner) Stops to reload once its gun's magazine is empty (scav_fight.gd, RELOAD_TIME). Not snipers. Bosses too since
## 0.44.0, for an opening (boss_ai.gd); Volt his own way.
@export var reloads := true
## How many magazines it gets through before it has to reload (Raijin has a drum: he keeps the pressure on longer).
@export var mag_times := 1.0
## (0.41.3, owner) A sniper that ducks out of sight on its perch after a hit or two shots, and comes up somewhere else.
@export var perch_ducks := false
## (0.41.3, owner) How long it takes to react to a grenade landing by it (seconds), and the chance it freezes instead of
## running. Scavs; Raiders, AI PMCs and bosses are quicker and never freeze.
@export var grenade_reaction := 1.0
@export_range(0.0, 1.0) var grenade_freeze := 0.33

## (0.41.5, owner) On patrol it notices the body of one of its own (scav_senses.gd, _find_body). Not bosses, snipers or AI PMCs.
@export var notices_bodies := true

@export_group("Healing")
## Badly hurt (below this fraction of max health; scavs 30%, Raiders and Bon 40%) it plays safer: no pushing or
## flanking, cover whenever it can. It doesn't run away (0.12.32, owner: "reposition and fight"); it patches up once
## the fight goes quiet (quiet_heal_time). Getting hit while healing interrupts it (it can try again later).
@export var hurt_fraction := 0.3
## Patches up only after this long with no sight of anyone and nothing shot at it (and only if it's lost a fair bit).
@export var quiet_heal_time := 5.0
## Wounded (below this fraction of max health, 0.12.13, owner): it limps (this fraction of its speed), stops pushing
## and flanking, and when it first gets this low it calls for help and falls back to cover.
@export var wounded_fraction := 0.35
@export var wounded_speed := 0.7
@export var heal_amount := 40
@export var heal_time := 4.0
## How many times per life it can heal.
@export var heals := 1

@export_group("Melee")
## Get this close (meters) and it bashes you with its rifle butt instead of shooting.
@export var melee_range := 1.6
@export var melee_damage := 20
## Visible wind-up before the bash lands (you can react), then a cooldown before the next one.
@export var melee_windup := 0.3
@export var melee_cooldown := 1.5
## How hard the bash shoves you (m/s), and how long you can't aim down sights after it.
@export var melee_shove := 6.0
@export var melee_aim_block := 0.6

@export_group("Flinch")
## Getting shot throws a scav off: it stops firing for a moment and aims worse for a while.
## Mirrors the player's flinch, so whoever lands the first hit has the edge. Only the first hit of a flinch holds
## its fire (0.11.16): a steady stream of hits used to keep it from ever shooting back.
@export var flinch_fire_delay := 0.35
@export var flinch_time := 0.8
@export var flinch_accuracy_penalty := 0.4

@export_group("Loot")
@export var min_drops := 1
@export var max_drops := 3
## Loot table in ItemDB.LOOT_TABLES, and the name on the body bag.
@export var loot_table := "scav"
@export var body_name := "Scav Body"
## Chance its gun ends up on its body too (in the Primary slot) (owner, 0.11.11: Raiders sometimes drop their AK).
@export_range(0.0, 1.0) var weapon_drop_chance := 0.0
## Always on its body, on top of the rolled loot (Bon, the boss: the bunker key).
@export var extra_drops := PackedStringArray()
## Sometimes on its body too: {ItemDB id: chance} (0.43.20, owner: Ace and Orbit, the Lab Armory Key).
@export var chance_drops := {}
## Gear it wears (ItemDB ids, "" = none; 0.14.2, owner): the armor protects its body and the helmet its head the same
## way they protect a player, wear down from hits the same way, and end up on its body as they are.
@export var armor := ""
@export var helmet := ""
## Its armor and helmet hold up while it's alive (0.39.31, Raijin, owner: rushers broke his armor in ~1.5 s): hits wear
## a tally instead, and the gear ends up on its body as worn as it would have been.
@export var gear_holds := false
## An AI PMC's own kit (0.36.4): "pmc" rolls its armor, helmet and backpack each spawn (AILoadouts.roll_pmc_kit) and
## puts them, its gun's rounds and some meds on its body. "" = the scene's own armor and helmet, as for every other AI.
@export var kit := ""
## The dog tag a named AI PMC (`bot_name`) leaves: a PMC's, with its name on it, or Bloxov's own (0.40.60).
@export var tag_item := "player_tag"
## The backpack that kit gave it (it only ends up on its body).
var pack := ""
## Its kit level (0.39.29, AILoadouts.PMC_KITS: "light", "kitted", "geared"; "" for every other AI).
var pmc_tier := ""
## A backpack worn by a non-PMC AI (0.39.29, Orbit and Ace): it ends up on its body with the rolled loot inside.
@export var body_pack := ""
## One more valuable on its body, its rarity rolled from these weights (0.39.29, Orbit and Ace). Empty = none.
@export var bonus_valuable := {}
## Item id of that gun.
@export var weapon_drop := ""
## What it carries (0.15.5, AILoadouts): a loadout table ("scav", "raider": a random gun each spawn) or a gun id.
## The gun changes how it shoots (AILoadouts.STYLES) and becomes its weapon_drop. "" = keep the scene's numbers.
@export var loadout := ""
## Attachments its gun always has when dropped (Bon: a scope and a grip), and the chance of one random extra.
@export var drop_parts := PackedStringArray()
@export_range(0.0, 1.0) var drop_part_chance := 0.0

@export_group("Look")
## Which gun model it holds (HeldGun.MODELS key; "" = the one drawn into its model).
@export var held_model := ""
## Wears one of the ready-made player outfits (Operators) instead of a random mix of its model's parts (AI PMCs,
## 0.36.1: they look like players). Online each screen picks it from the server's id, so everyone sees the same one.
@export var operator_look := false
## Its own character model instead of the scene's (the Riptide bosses: their scenes inherit Bon's, raider.glb): swapped
## in as the scene is made, in the same place and size (`_notification`). Null = the scene's own. Looks only.
@export var body_model: PackedScene
## The model its kneeling hitboxes are measured from, when that isn't the one it wears: a new look (Riptide's bosses and
## guards, 2026-12-25) keeps the hitboxes it had. Empty = its own model.
@export var kneel_model: PackedScene
## Its own outfit (slot -> option of its model's "Slot__option" parts, PixelModel), the same every raid and on every
## screen; slots left out are picked from the seed like any AI's. Empty = a random mix. Looks only.
@export var fixed_outfit := {}
## An AI PMC's player-style name (0.36.2, set by the server when the raid spawns it, BotNames; "" for every other AI):
## its body is "Name's Body" with "Name's Dog Tag" in the tag slot, like a player killed by another player.
var bot_name := ""
## Items an AI PMC took from containers (0.36.7, PmcAI): they end up on its body. Empty for every other AI.
var carried_loot: Array[ItemStack] = []
## The gun it carries (from its loadout; "" = the scene's own numbers). Sent to puppets online.
var carried_gun := ""
@export var burst_color := Color(0.33, 0.38, 0.24)

## Swaps in `body_model` before anything looks the model up (the scene is made, not yet in the tree or ready).
func _notification(what: int) -> void:
	if what == NOTIFICATION_SCENE_INSTANTIATED and body_model != null:
		var old := get_node_or_null("Model") as Node3D
		if old == null or old.scene_file_path == body_model.resource_path:
			return
		var fresh := body_model.instantiate() as Node3D
		fresh.set_script(old.get_script())
		fresh.transform = old.transform
		var at := old.get_index()
		remove_child(old)
		old.free()
		fresh.name = "Model"
		add_child(fresh)
		move_child(fresh, at)
		fresh.owner = self


@onready var health: Health = $Health
@onready var model: Node3D = $Model
@onready var muzzle: Node3D = $Model/Gun/Muzzle
@onready var muzzle_flash: Node3D = $MuzzleFlash
## Poses the jointed model (0.23): walking, kneeling behind low cover, both hands on the gun.
var body_pose: BodyPose
## Up or down to where its last shot went (radians): the gun points there for a while after (0.40.81). Looks only.
const GUN_SLOPE_TIME := 2.5
var _gun_slope := 0.0
var _gun_slope_left := 0.0

var state := State.IDLE
var _state_time := 0.0
var _lost_sight_time := 0.0
## Seconds since it last had eyes on the player (drains to 0 while it can see them).
var _blind_time := 0.0
## Seconds left before it may fire after a fresh sighting: a quick pass behind a far window shouldn't get you shot
## the instant you appear (set in scav.gd's sight check, spent in scav_fight.gd's _update_shooting).
var _prep_left := 0.0
## True when its next shot is the snap shot after a fresh sighting (first_shot_accuracy_mult applies).
var _snap_shot := false
## Its patrol area (Scavs 2.0, owner: AI stays where players learn to expect it). Set by the spawner from the
## map's AI zones: while unaware it only patrols within `home_radius` meters of `home_center`. 0 = roams the
## whole map (the few random roamers, and every AI on the test map). Fights can still pull it out.
var home_center := Vector3.ZERO
var home_radius := 0.0
## How far up or down from home_center its area reaches (0 = any height). A zone's "height" (0.35.34, Riptide:
## the ship's decks are stacked, so Ace patrols the lower hull, not the deck above him).
var home_height := 0.0
## Parts of its area it keeps out of: Vector3(x, radius, z) circles (0.12.31, owner: the town's scavs stay away
## from the town hall and the bank, where Bon's guards and the Raiders are), and how far out (fraction of
## home_radius) its open-ground patrol stops sit (the town's scavs patrol round the edges of town).
var home_avoid: Array = []
## The room spots of the building it started in (the spawner's indoor markers with its `building`); empty = none.
var indoor_rooms: Array[Vector3] = []
## Duo partner or boss guard: who it follows around while patrolling (null = it leads itself), and where it
## walks relative to them (right/back in their facing).
var leader: Scav = null
const NET_WOUNDED := 64
var puppet := false
var _net_flags := 0


## Within `leash` meters of its patrol area (always true without one): past its edge, or above or below its height
## band (0.39.26: the band had no slack, so Raijin gave up the moment he stepped onto the stairs after you, and his
## crew never heard shots from just above the lab).
func _near_home(point: Vector3) -> bool:
	var boss := leader if leader != null and is_instance_valid(leader) else self
	if boss._trip_point != Vector3.INF and _flat(point - boss._trip_point).length() <= leash:
		return true   # out on a trip (a fight there doesn't send it straight home)
	return home_radius <= 0.0 or (_flat(point - home_center).length() <= home_radius + leash and _in_height(point, leash))


## Below hurt_fraction (or wounded): plays safer, no pushing, flanking or chasing (0.12.32).
func is_hurt() -> bool:
	if never_cover:
		return false   # (never plays safe)
	return is_wounded() or (not health.is_dead and health.current <= health.max_health * hurt_fraction)


## Badly hurt: limps (puppets: the server's scav is).
func is_wounded() -> bool:
	if puppet:
		return (_net_flags & NET_WOUNDED) != 0
	return not health.is_dead and health.current <= health.max_health * wounded_fraction


## The fight brain (0.12.29, owner: the AI felt "cluttered and messy"; built like shipped shooters' AI). It picks
## ONE plan (a Tactic) and sticks to it until the plan is done or something real changes (it gets shot in the open,
## loses sight of you, you start reloading, you get out of range); every move it makes serves that plan.
## Before, each behavior grabbed control on its own every frame, so plans flip-flopped.
## Reflexes still come first: a bash up close, backing off when you're in its face.
enum Tactic { NONE, COVER, STAND, PUSH, FLANK, ADVANCE, PURSUE, SUPPRESS, CHASE }
var tactic := Tactic.NONE


func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)


## A fight just started and it hasn't fired its first volley yet: whatever it sees first, it shoots at
## (0.17.9, owner: a Raider ran off the moment it saw him; "first instinct should always be shoot").
var _opening := false
## Who it has fired its opening burst at in this fight (scav_fight.gd _start_burst).
var _opened_on: Node = null
## AI against AI (0.36.10, owner): AI PMCs fight everyone, every other AI fights AI PMCs (never each other).
## The AI whose shot or bash is landing on it right now (null otherwise: a player's hit, a fall), and the one whose
## hit killed it (its instance id, 0 = not an AI: the server's kill feed reads it, RaidWorld).
var _hit_by: Node3D = null
## Grenades of its kit it has thrown (AI PMCs, PmcFight): not on its body any more.
var _nades_thrown := 0
## A scav, Raider, sniper or Bon that has not seen the AI PMC it is fighting for this long lets it go and goes back
## to what it was doing (0.36.13, owner: "scavs only fight a bot they see"; they used to hunt it down unseen).
const BOT_GIVE_UP := 4.0
var killer_ai_id := 0


## Looking around a spot (0.40.35, owner: no more constant-speed 360 spins): it sweeps up to `_look_span` either side
## of the way it faced when it started (`_look_center`, NAN = not started), with a short pause at each end.
const LOOK_SPAN := 1.22   # (about 70 degrees)
const LOOK_TURN := 1.6
var _look_center := NAN
var _look_span := LOOK_SPAN
var _look_to := 0.0
var _look_hold := 0.0
var _look_side := 1.0


## Looks around facing `pos` (0.40.35): starts a fresh sweep centred on it, `span` either side.
func _look_toward(pos: Vector3, span: float) -> void:
	var d := _flat(pos - global_position)
	if d.length() < 0.1:
		return
	_look_center = atan2(-d.x, -d.z)
	_look_to = _look_center
	_look_hold = 0.0
	_look_span = span


## Counts as a PMC (AI PMCs, PmcAI): every other AI may fight it, and it may fight every other AI.
func counts_as_pmc() -> bool:
	return false


func _set_state(new_state: State) -> void:
	_hunting = false
	_look_center = NAN   # (a fresh look-around starts from where it faces then)
	_look_span = LOOK_SPAN
	tactic = Tactic.NONE
	if new_state != State.INVESTIGATE:
		_answering_call = false
		_alarmed = false
	state = new_state
	_state_time = 0.0
	_opening = new_state == State.ENGAGE
	if new_state != State.ENGAGE:
		_prep_left = 0.0
		_snap_shot = false
	if _opening:
		_opened_on = null   # (a new fight: its next burst is an opening one again, scav_fight.gd)
	_lost_sight_time = 0.0


## Inside its patrol area (a little slack at the edge); always true for a roamer.
func _in_home(point: Vector3) -> bool:
	if home_radius <= 0.0:
		return true
	for circle: Vector3 in home_avoid:
		if Vector2(point.x - circle.x, point.z - circle.z).length() <= circle.y:
			return false
	return _flat(point - home_center).length() <= home_radius + (0.0 if holds_position else 4.0) and _in_height(point)


## Within its area's height band, give or take `slack` meters (always true without one).
func _in_height(point: Vector3, slack := 0.0) -> bool:
	return home_height <= 0.0 or absf(point.y - home_center.y) <= home_height + slack
var _hunting := false
## Heading over because another AI called for help (jogs instead of walking).
var _answering_call := false
## Investigating a gunshot: hurries.
var _alarmed := false


func _face(dir: Vector3, delta: float, turn_speed := 10.0) -> void:
	if dir.length_squared() < 0.0001:
		return
	var yaw := atan2(-dir.x, -dir.z)
	rotation.y = lerp_angle(rotation.y, yaw, minf(delta * turn_speed, 1.0))


func _in_view(to_target: Vector3) -> bool:
	if to_target.length_squared() < 0.0001:
		return true
	var facing := -global_basis.z
	facing.y = 0.0
	return facing.normalized().dot(to_target.normalized()) >= cos(deg_to_rad(view_angle_deg * 0.5))
