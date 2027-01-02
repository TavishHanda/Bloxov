class_name ItemDB
extends RefCounted
## Every item in the game, plus the loot tables containers roll from.
## To add an item, add an entry to ITEMS. Valuables are picked up by loot tables automatically by rarity.

## How far a player's shot reaches, offline and on the server (0.34.7: was 150 m, so long sniper shots across the
## 350 m map hit nothing; now it reaches across the whole map, corner to corner).
const SHOT_RANGE := 600.0

const RARITY_COLORS := {
	"common": Color(0.82, 0.82, 0.82),
	"uncommon": Color(0.4, 0.9, 0.4),
	"rare": Color(0.4, 0.65, 1.0),
	"epic": Color(0.8, 0.45, 1.0),
	"legendary": Color(1.0, 0.72, 0.15),
}

## Gun tiers (0.40.63, owner): a gun's rarity (its colour) is its tier, and the tier is the Ponta level that sells it.
## Boss guns are never sold. Attachments have their own "tier".
const GUN_TIERS := {"common": [1, "Starter"], "uncommon": [2, "Standard"], "rare": [3, "Advanced"], "epic": [4, "Boss"]}

## The tags that go in the TAG slot of a PMC's body: a PMC's own, and Bloxov's (0.40.60).
const PMC_TAGS: Array[String] = ["player_tag", "bloxov_tag"]
## kind: "valuable" (worth money), "heal" (press H or Use), "ammo" (loaded into guns when you reload),
##       "weapon" (Primary/Secondary slot), "armor" (Armor slot), "backpack" (Backpack slot; "grid" = its inventory size),
##       "throwable" (a grenade: bound to key 4 when picked up, thrown with it), "drink" (Use: an energy drink's
##       stamina boost for "boost_time" seconds), "helmet" (Helmet slot; "reduction" applies to hits on the head), "key" (opens the key door named by "door"; carry it anywhere on you)
## w/h: size in grid cells (before rotation). stack: how many fit in one cell stack. value: price of ONE (new).
## desc: the line the inventory shows about it.
## durability (0.27.0, the Durability update): armor points (hits wear it down, worn armor protects less), a gun's
## shots (each shot wears it 1, a worn gun spreads more: wear_spread) or a key's uses. Each item keeps its own
## (ItemStack.durability); worn items are worth less (ItemStack.value). Ponta and Big Don repair guns and armor
## (Traders.repair_price, owner: trader repairs, no kits); keys can't be repaired.
const ITEMS := {
	"rifle_ammo": {"name": "Rifle Rounds", "desc": "Rifle rounds for the Mutt, the Hound and the Reaper. Loaded when you reload.", "short": "Rifle", "kind": "ammo", "rarity": "common", "w": 1, "h": 1, "stack": 120, "value": 15},
	"pistol_ammo": {"name": "Pistol Rounds", "desc": "Pistol rounds for the Stinger, the Viper and the Jolt. Loaded when you reload.", "short": "Pistol", "kind": "ammo", "rarity": "common", "w": 1, "h": 1, "stack": 50, "value": 10},
	# One ammo per gun type (owner, 0.15.4: the SMG gets its own).
	"smg_ammo": {"name": "SMG Rounds", "desc": "Small rounds for the Wasp and the Hornet. Loaded when you reload.", "short": "SMG", "kind": "ammo", "rarity": "common", "w": 1, "h": 1, "stack": 90, "value": 10},
	"shells": {"name": "Shotgun Shells", "desc": "Buckshot for the Mauler and the Brawler. Loaded one at a time.", "short": "Shells", "kind": "ammo", "rarity": "common", "w": 1, "h": 1, "stack": 30, "value": 30},
	"sniper_ammo": {"name": "Sniper Rounds", "desc": "Long rounds for the Lancer, the Talon and the Arclight. Loaded when you reload.", "short": "Sniper", "kind": "ammo", "rarity": "uncommon", "w": 1, "h": 1, "stack": 30, "value": 75},
	"ak": {"name": "Hound", "desc": "Old army rifle, full auto. Hits hard, kicks harder.", "short": "Hound", "kind": "weapon", "slot": "primary", "rarity": "uncommon", "w": 4, "h": 2, "stack": 1, "value": 12500, "durability": 1200,
		"model": "rifle", "ammo": "rifle_ammo", "auto": true, "damage": 25, "head": 1.6, "rpm": 550, "mag": 30, "reload": 1.6,
		"spread": 0.17, "hip_spread": 0.68, "move_spread": 1.5, "ads_time": 0.28, "ads_fov": 55.0,
		"bloom": 0.12, "max_bloom": 1.2, "recoil": 1.35, "recoil_yaw": 0.45, "noise": 35.0, "falloff": [30.0, 80.0, 0.65],
		"slots": ["scope", "barrel", "grip", "mag"]},
	# The starter rifle (0.40.78, owner named it and OK'd the numbers): one shot per click, hits harder per round than the
	# Hound but far slower. Loses to the Wasp in a room, better than it from about 30 m.
	"mutt": {"name": "Mutt", "desc": "Scruffy rifle put together from spare parts. One shot per click. Slow, but every round counts.", "short": "Mutt", "kind": "weapon", "slot": "primary", "rarity": "common", "w": 4, "h": 2, "stack": 1, "value": 8000, "durability": 900,
		"model": "mutt", "ammo": "rifle_ammo", "auto": false, "damage": 30, "head": 1.2, "rpm": 260, "mag": 15, "mag_ext": 22, "reload": 1.7,
		"spread": 0.18, "hip_spread": 0.7, "move_spread": 1.5, "ads_time": 0.26, "ads_fov": 55.0,
		"bloom": 0.2, "max_bloom": 1.2, "recoil": 1.8, "recoil_yaw": 0.5, "noise": 35.0, "falloff": [30.0, 80.0, 0.65], "shot_pitch": 1.08,
		"slots": ["scope", "barrel", "grip", "mag"]},
	"reaper": {"name": "Reaper", "desc": "Site Zero's own rifle. Takes Hound rounds, shoots straighter and faster. Only Raijin carries one.", "short": "Reaper", "kind": "weapon", "slot": "primary", "rarity": "epic", "w": 4, "h": 2, "stack": 1, "value": 30000, "durability": 1500,
		"model": "reaper", "ammo": "rifle_ammo", "auto": true, "damage": 28, "head": 1.6, "rpm": 650, "mag": 30, "reload": 1.6,
		"spread": 0.12, "hip_spread": 0.68, "move_spread": 1.5, "ads_time": 0.28, "ads_fov": 55.0,
		"bloom": 0.12, "max_bloom": 1.2, "recoil": 1.15, "recoil_yaw": 0.42, "noise": 35.0, "falloff": [30.0, 80.0, 0.65],
		"slots": ["scope", "barrel", "grip", "mag"]},
	"pistol": {"name": "Stinger", "desc": "Small sidearm. Quick to aim, one shot per click.", "kind": "weapon", "slot": "secondary", "rarity": "common", "w": 2, "h": 1, "stack": 1, "value": 3000, "durability": 800,
		"model": "pistol", "ammo": "pistol_ammo", "auto": false, "damage": 14, "head": 1.8, "rpm": 360, "mag": 12, "reload": 1.2,
		"spread": 0.3, "hip_spread": 0.5, "move_spread": 1.0, "ads_time": 0.16, "ads_fov": 66.0,
		"bloom": 0.3, "max_bloom": 1.5, "recoil": 1.2, "recoil_yaw": 0.3, "noise": 25.0, "falloff": [15.0, 40.0, 0.6],
		"slots": ["barrel", "sight"]},
	# The Guns update's new guns (0.15.4, owner OK'd names and numbers; tune after playing). Made-up names, no real
	# brands (STORE_RULES.md). Optional stats: "pellets" + "pellet_spread" (degrees: a shotgun fires that many at
	# once, each doing "damage"), "falloff" [from m, to m, damage multiplier at the far end and beyond],
	# "load_one" (reload is per round: "reload" seconds each, and firing stops it), "flash" (muzzle flash size),
	# "shot_pitch"/"shot_db" (its shot sound), "cycle" ("pump"/"bolt": worked between shots, 0.15.6).
	"smg": {"name": "Wasp", "desc": "Small and fast. Sprays at close range, weak far away.", "short": "Wasp", "kind": "weapon", "slot": "primary", "rarity": "common", "w": 3, "h": 2, "stack": 1, "value": 10000, "durability": 1500,
		"model": "smg", "ammo": "smg_ammo", "auto": true, "damage": 20, "head": 1.6, "rpm": 750, "mag": 25, "mag_ext": 35, "reload": 1.4,
		"spread": 0.25, "hip_spread": 0.45, "move_spread": 0.9, "ads_time": 0.2, "ads_fov": 62.0,
		"bloom": 0.1, "max_bloom": 1.3, "recoil": 1.3, "recoil_yaw": 0.55, "noise": 28.0, "falloff": [10.0, 30.0, 0.5], "flash": 0.8, "shot_db": -6.0,
		"slots": ["scope", "barrel", "grip", "mag"]},
	"shotgun": {"name": "Mauler", "desc": "Pump shotgun. Deadly up close, useless far away. Loads one shell at a time.", "short": "Mauler", "kind": "weapon", "slot": "primary", "rarity": "common", "w": 4, "h": 1, "stack": 1, "value": 11000, "durability": 300,
		"model": "shotgun", "ammo": "shells", "auto": false, "damage": 15, "head": 1.5, "rpm": 70, "mag": 6, "reload": 0.45, "load_one": true, "cycle": "pump",
		"pellets": 8, "pellet_spread": 3.0, "spread": 0.3, "hip_spread": 0.6, "move_spread": 1.2, "ads_time": 0.3, "ads_fov": 62.0,
		"bloom": 0.0, "max_bloom": 0.0, "recoil": 4.0, "recoil_yaw": 0.6, "noise": 40.0, "falloff": [12.0, 30.0, 0.4], "flash": 1.6, "shot_db": -1.0,
		"slots": ["barrel", "grip", "sight"]},
	"sniper": {"name": "Lancer", "desc": "Bolt-action sniper rifle. Two body shots, or one to a bare head. Terrible from the hip.", "short": "Lancer", "kind": "weapon", "slot": "primary", "rarity": "uncommon", "w": 5, "h": 1, "stack": 1, "value": 18000, "durability": 250,
		"model": "sniper", "ammo": "sniper_ammo", "auto": false, "cycle": "bolt", "damage": 70, "head": 1.56, "rpm": 40, "mag": 5, "reload": 2.4,
		"spread": 0.03, "hip_spread": 3.0, "move_spread": 3.0, "ads_time": 0.4, "ads_fov": 45.0,
		"bloom": 0.0, "max_bloom": 0.0, "recoil": 5.0, "recoil_yaw": 0.5, "noise": 60.0, "falloff": [80.0, 200.0, 0.92], "flash": 1.4, "shot_db": -1.0,
		"slots": ["scope", "barrel", "grip", "mag"]},
	# The second gun of each type (0.36.42, owner 2026-11-20: "2 of each weapon type", names OK'd; numbers are a start,
	# tuned after playing). They use the ammo of the gun of their type, and that gun's shot sound at their own pitch.
	"viper": {"name": "Viper", "desc": "Heavy sidearm. Hits almost twice as hard as the Stinger, holds 7 and kicks.", "short": "Viper", "kind": "weapon", "slot": "secondary", "rarity": "uncommon", "w": 2, "h": 1, "stack": 1, "value": 6500, "durability": 700,
		"model": "viper", "ammo": "pistol_ammo", "auto": false, "damage": 24, "head": 1.8, "rpm": 240, "mag": 7, "reload": 1.4,
		"spread": 0.3, "hip_spread": 0.55, "move_spread": 1.1, "ads_time": 0.18, "ads_fov": 66.0,
		"bloom": 0.5, "max_bloom": 1.8, "recoil": 2.4, "recoil_yaw": 0.45, "noise": 30.0, "falloff": [15.0, 40.0, 0.6], "flash": 1.2, "shot_pitch": 0.8,
		"slots": ["barrel", "sight"]},
	# The Advanced pistol (0.40.81, owner picked the revolver look and OK'd the numbers 2026-12-22): Volt's sidearm.
	"jolt": {"name": "Jolt", "desc": "Heavy revolver. Six slow, hard shots, the best pistol there is. Volt keeps one for anyone who gets close.", "short": "Jolt", "kind": "weapon", "slot": "secondary", "rarity": "rare", "w": 2, "h": 1, "stack": 1, "value": 12000, "durability": 600,
		"model": "jolt", "ammo": "pistol_ammo", "auto": false, "damage": 34, "head": 1.8, "rpm": 240, "mag": 6, "reload": 2.0,
		"spread": 0.22, "hip_spread": 0.6, "move_spread": 1.2, "ads_time": 0.2, "ads_fov": 64.0,
		"bloom": 0.5, "max_bloom": 1.8, "recoil": 3.2, "recoil_yaw": 0.5, "noise": 34.0, "falloff": [20.0, 50.0, 0.65], "flash": 1.4, "shot_db": 1.0, "shot_pitch": 0.66,
		"slots": ["barrel", "sight"]},
	"hornet": {"name": "Hornet", "desc": "Heavier SMG. Fires slower than the Wasp but hits harder.", "short": "Hornet", "kind": "weapon", "slot": "primary", "rarity": "uncommon", "w": 3, "h": 2, "stack": 1, "value": 14000, "durability": 1400,
		"model": "hornet", "ammo": "smg_ammo", "auto": true, "damage": 22, "head": 1.6, "rpm": 700, "mag": 30, "mag_ext": 40, "reload": 1.5,
		"spread": 0.22, "hip_spread": 0.48, "move_spread": 1.0, "ads_time": 0.22, "ads_fov": 60.0,
		"bloom": 0.11, "max_bloom": 1.3, "recoil": 1.4, "recoil_yaw": 0.6, "noise": 30.0, "falloff": [10.0, 30.0, 0.55], "flash": 0.9, "shot_db": -5.0, "shot_pitch": 0.88,
		"slots": ["scope", "barrel", "grip", "mag"]},
	"brawler": {"name": "Brawler", "desc": "Semi-auto shotgun. No pump, so it fires faster than the Mauler and holds more. Wider spread, weaker pellets.", "short": "Brawler", "kind": "weapon", "slot": "primary", "rarity": "uncommon", "w": 4, "h": 1, "stack": 1, "value": 15000, "durability": 350,
		"model": "brawler", "ammo": "shells", "auto": false, "damage": 12, "head": 1.5, "rpm": 120, "mag": 8, "reload": 0.45, "load_one": true,
		"pellets": 8, "pellet_spread": 4.0, "spread": 0.3, "hip_spread": 0.6, "move_spread": 1.2, "ads_time": 0.3, "ads_fov": 62.0,
		"bloom": 0.0, "max_bloom": 0.0, "recoil": 3.5, "recoil_yaw": 0.7, "noise": 40.0, "falloff": [12.0, 30.0, 0.4], "flash": 1.5, "shot_db": -1.5, "shot_pitch": 1.08,
		"slots": ["barrel", "grip", "sight"]},
	# Volt's rifle (0.40.21, owner OK'd 2026-12-12: better than the Lancer, loot-only, never sold by a trader).
	# A DMR, like the Talon, since 0.43.1 (owner 2026-12-30: "a DMR type sniper"; "it to be the best weapon in the game but
	# this is kinda insane"; damage no more than 10% down). No bolt, so what a shot is worth had to come from elsewhere:
	# one helmet less with a headshot, five rounds, a longer reload. Any faster and it kills several people quicker than the bolt did.
	# Full damage to 40 m, down to 70% at 100 m (owner 2026-12-30: "some more damage falloff"). It was 85% at 200 m, hardly ever
	# felt: three in four sightlines on Riptide and the Park are under 80 m, and Frontlines shows nobody past 100 m. At 70% it
	# still takes two to the body, bare or in Light Armor, and one to a bare head, at any range.
	"arclight": {"name": "Arclight", "desc": "Volt's own marksman rifle, one shot per click. Two to the body. One to the head, through an Old Helmet up to 70 m. Only Volt carries one.", "short": "Arclight", "kind": "weapon", "slot": "primary", "rarity": "epic", "w": 5, "h": 1, "stack": 1, "value": 30000, "durability": 400,
		"model": "arclight", "ammo": "sniper_ammo", "auto": false, "damage": 88, "head": 1.8, "rpm": 55, "mag": 5, "mag_ext": 7, "reload": 3.2,
		"spread": 0.03, "hip_spread": 2.6, "move_spread": 2.8, "ads_time": 0.34, "ads_fov": 45.0,
		"bloom": 0.0, "max_bloom": 0.0, "recoil": 5.0, "recoil_yaw": 0.5, "noise": 60.0, "falloff": [40.0, 100.0, 0.7], "flash": 1.5, "shot_db": -0.5, "shot_pitch": 0.92,
		"slots": ["scope", "barrel", "grip", "mag"], "special": true},
	"talon": {"name": "Talon", "desc": "Semi-auto marksman rifle, one shot per click. Fires faster and hits harder than the Lancer. Two to the body, or one to a bare head.", "short": "Talon", "kind": "weapon", "slot": "primary", "rarity": "rare", "w": 5, "h": 1, "stack": 1, "value": 26000, "durability": 400,
		"model": "talon", "ammo": "sniper_ammo", "auto": false, "damage": 83, "head": 1.55, "rpm": 50, "mag": 5, "mag_ext": 7, "reload": 3.0,
		"spread": 0.03, "hip_spread": 2.8, "move_spread": 2.9, "ads_time": 0.37, "ads_fov": 45.0,
		"bloom": 0.0, "max_bloom": 0.0, "recoil": 5.0, "recoil_yaw": 0.4, "noise": 60.0, "falloff": [80.0, 200.0, 0.85], "flash": 1.2, "shot_db": -2.0, "shot_pitch": 1.1,
		"slots": ["scope", "barrel", "grip", "mag"]},
	# Attachments (0.15.1, owner's plan): each goes in one slot type of a gun ("slots" on the gun) and its "mult"
	# stats multiply the gun's (ItemDB.weapon_stats). "fits" (optional) limits it to those guns. "reticle": what you
	# see through it when aimed ("dot": a red dot; "scope": the view through a scope, the gun out of sight).
	"red_dot": {"name": "Red Dot", "desc": "Small sight with a red dot. Quicker to aim, a little more zoom.", "kind": "attachment", "rarity": "uncommon",
		"w": 1, "h": 1, "stack": 1, "value": 500, "slots": ["sight", "scope"], "mult": {"ads_time": 0.9, "ads_fov": 0.92}, "reticle": "dot", "tier": 1},
	"scope_4x": {"name": "4x Scope", "short": "4x", "desc": "Brings far targets close. Slower to aim.", "kind": "attachment", "rarity": "rare",
		"w": 2, "h": 1, "stack": 1, "value": 1500, "slots": ["scope"], "mult": {"ads_time": 1.2}, "set": {"ads_fov": 30.0}, "reticle": "scope"},
	"scope_8x": {"name": "8x Scope", "short": "8x", "desc": "A sniper's scope. Huge zoom, slow to aim.", "kind": "attachment", "rarity": "epic",
		"w": 2, "h": 1, "stack": 1, "value": 3000, "slots": ["scope"], "fits": ["sniper", "talon", "arclight"], "mult": {"ads_time": 1.3}, "set": {"ads_fov": 14.0}, "reticle": "scope"},
	"suppressor": {"name": "Suppressor", "short": "Supp", "desc": "Your shots are heard half as far. A little less kick.", "kind": "attachment", "rarity": "rare",
		"w": 2, "h": 1, "stack": 1, "value": 1800, "slots": ["barrel"], "fits": ["pistol", "viper", "jolt", "mutt", "ak", "reaper", "smg", "hornet", "sniper", "talon", "arclight"], "mult": {"noise": 0.5, "recoil": 0.95, "recoil_yaw": 0.95}, "quiet": true, "tier": 2},
	"choke": {"name": "Choke", "desc": "Shotgun muzzle. Keeps the pellets tighter.", "kind": "attachment", "rarity": "uncommon",
		"w": 1, "h": 1, "stack": 1, "value": 700, "slots": ["barrel"], "fits": ["shotgun", "brawler"], "mult": {"pellet_spread": 0.85}, "tier": 2},
	"foregrip": {"name": "Foregrip", "short": "Grip", "desc": "Something to hold on to. Less kick.", "kind": "attachment", "rarity": "uncommon",
		"w": 1, "h": 1, "stack": 1, "value": 800, "slots": ["grip"], "mult": {"recoil": 0.82, "recoil_yaw": 0.82}, "tier": 2},
	"ext_mag": {"name": "Extended Mag", "short": "Ext Mag", "desc": "Holds more rounds. Slower to reload.", "kind": "attachment", "rarity": "rare",
		"w": 1, "h": 1, "stack": 1, "value": 1200, "slots": ["mag"], "mult": {"mag": 1.5, "reload": 1.1}, "tier": 2},
	# Attachment tiers (0.40.0, owner 2026-11-22: bare guns are mid, attachments make them better, tiers for choice).
	# "tier": 1 basic (Ponta level 1, easy to find), 2 good (the first attachments), 3 best (never sold, 0.39.28: found on
	# Raiders, bosses, the bunker, Site Zero). Attachments change handling only, never damage or fire rate.
	# "look": the attachment whose model it uses, "finish": its colour on that model (GunViewModels.dress).
	"taped_grip": {"name": "Taped Grip", "short": "Tape Grp", "desc": "A block of wood taped under the barrel. A little less kick.", "kind": "attachment", "rarity": "common",
		"w": 1, "h": 1, "stack": 1, "value": 400, "slots": ["grip"], "mult": {"recoil": 0.9, "recoil_yaw": 0.9}, "tier": 1, "look": "foregrip", "finish": "basic"},
	"tactical_grip": {"name": "Tactical Grip", "short": "Tac Grip", "desc": "The best grip there is. Much less kick, a little quicker to aim.", "kind": "attachment", "rarity": "epic",
		"w": 1, "h": 1, "stack": 1, "value": 2500, "slots": ["grip"], "mult": {"recoil": 0.75, "recoil_yaw": 0.75, "ads_time": 0.95}, "tier": 3, "look": "foregrip", "finish": "best"},
	"muzzle_brake": {"name": "Muzzle Brake", "short": "Brake", "desc": "Vents the blast sideways. Less kick, but your shots are louder.", "kind": "attachment", "rarity": "common",
		"w": 1, "h": 1, "stack": 1, "value": 600, "slots": ["barrel"], "fits": ["pistol", "viper", "jolt", "mutt", "ak", "reaper", "smg", "hornet", "sniper", "talon", "arclight"], "mult": {"recoil": 0.92, "recoil_yaw": 0.92, "noise": 1.15}, "tier": 1, "look": "choke", "finish": "basic"},
	"heavy_suppressor": {"name": "Heavy Suppressor", "short": "Hv Supp", "desc": "Long, fat and quiet. Heard less than half as far, less kick, a little slower to aim.", "kind": "attachment", "rarity": "epic",
		"w": 2, "h": 1, "stack": 1, "value": 4000, "slots": ["barrel"], "fits": ["pistol", "viper", "jolt", "mutt", "ak", "reaper", "smg", "hornet", "sniper", "talon", "arclight"], "mult": {"noise": 0.4, "recoil": 0.88, "recoil_yaw": 0.88, "ads_time": 1.05}, "quiet": true, "tier": 3, "look": "suppressor", "finish": "best"},
	"full_choke": {"name": "Full Choke", "short": "Full Chk", "desc": "The tightest shotgun muzzle. Pellets stay together much farther.", "kind": "attachment", "rarity": "epic",
		"w": 1, "h": 1, "stack": 1, "value": 2000, "slots": ["barrel"], "fits": ["shotgun", "brawler"], "mult": {"pellet_spread": 0.75}, "tier": 3, "look": "choke", "finish": "best"},
	"holo_sight": {"name": "Holo Sight", "short": "Holo", "desc": "A better sight. Quicker to aim than a red dot, and steadier aimed.", "kind": "attachment", "rarity": "uncommon",
		"w": 1, "h": 1, "stack": 1, "value": 1200, "slots": ["sight", "scope"], "mult": {"ads_time": 0.85, "ads_fov": 0.92, "spread": 0.95}, "reticle": "dot", "tier": 2, "look": "red_dot", "finish": "good"},
	"fast_mag": {"name": "Fast Mag", "short": "Fast Mag", "desc": "A mag with a pull tab. Same size, 15% quicker to reload.", "kind": "attachment", "rarity": "common",
		"w": 1, "h": 1, "stack": 1, "value": 500, "slots": ["mag"], "mult": {"reload": 0.85}, "tier": 1},
	"drum_mag": {"name": "Drum Mag", "short": "Drum", "desc": "Twice the rounds. Heavy: slower to reload and to aim.", "kind": "attachment", "rarity": "epic",
		"w": 2, "h": 2, "stack": 1, "value": 3000, "slots": ["mag"], "mult": {"mag": 2.0, "reload": 1.25, "ads_time": 1.1}, "tier": 3},
	"armor_light": {"name": "Light Armor", "desc": "Soft vest. Takes the edge off a hit.", "short": "Lt Armor", "kind": "armor", "rarity": "uncommon", "w": 3, "h": 3, "stack": 1, "value": 7500, "durability": 60, "reduction": 0.2},
	"armor_heavy": {"name": "Heavy Armor", "desc": "Plated vest. Stops a lot.", "short": "Hv Armor", "kind": "armor", "rarity": "rare", "w": 3, "h": 3, "stack": 1, "value": 20000, "durability": 120, "reduction": 0.4},
	"armor_assault": {"name": "Assault Armor", "desc": "Site Zero plate carrier. The best armor there is. Only off Raijin.", "short": "As Armor", "kind": "armor", "rarity": "epic", "w": 3, "h": 3, "stack": 1, "value": 35000, "durability": 150, "reduction": 0.5, "special": true},
	"helmet_basic": {"name": "Old Helmet", "short": "Old Helm", "desc": "Dented steel pot. Better than nothing on your head.",
		"kind": "helmet", "rarity": "uncommon", "w": 2, "h": 2, "stack": 1, "value": 5000, "durability": 40, "reduction": 0.25},
	"helmet_good": {"name": "Combat Helmet", "short": "Combat", "desc": "Army helmet. Takes a hit to the head well.",
		"kind": "helmet", "rarity": "rare", "w": 2, "h": 2, "stack": 1, "value": 15000, "durability": 80, "reduction": 0.45},
	"helmet_assault": {"name": "Assault Helmet", "short": "Assault", "desc": "Site Zero helmet with a face plate. Only off Raijin.",
		"kind": "helmet", "rarity": "epic", "w": 2, "h": 2, "stack": 1, "value": 25000, "durability": 100, "reduction": 0.55, "special": true},
	"backpack_small": {"name": "Small Backpack", "desc": "A school bag. Better than pockets.", "short": "Sm Pack", "kind": "backpack", "rarity": "common", "w": 3, "h": 3, "stack": 1, "value": 2000, "grid": [4, 3]},
	"backpack_medium": {"name": "Medium Backpack", "desc": "Hiking pack with room for a good haul.", "short": "Md Pack", "kind": "backpack", "rarity": "uncommon", "w": 3, "h": 3, "stack": 1, "value": 4500, "grid": [5, 4]},
	"backpack_large": {"name": "Large Backpack", "desc": "Big army rucksack. Carry everything home.", "short": "Lg Pack", "kind": "backpack", "rarity": "rare", "w": 4, "h": 4, "stack": 1, "value": 10000, "grid": [6, 5]},
	"backpack_raid": {"name": "Raid Pack", "desc": "Raijin's own pack. Nothing carries more.", "short": "Raid Pack", "kind": "backpack", "rarity": "epic", "w": 4, "h": 4, "stack": 1, "value": 18000, "grid": [7, 6], "special": true},
	"grenade": {"name": "Frag Grenade", "short": "Frag", "desc": "Pull, throw, take cover. Goes off 3 seconds after it leaves your hand.",
		"kind": "throwable", "rarity": "uncommon", "w": 1, "h": 1, "stack": 3, "value": 3000},
	"energy_drink": {"name": "Energy Drink", "short": "Energy", "desc": "Fills your stamina, then sprinting costs none for 10 s.",
		"kind": "drink", "rarity": "common", "w": 1, "h": 1, "stack": 1, "value": 1200, "use_time": 1.5, "boost_time": 10.0},
	"bandage": {"name": "Bandage", "desc": "Patches up a little health. Quick to use.", "kind": "heal", "rarity": "common", "w": 1, "h": 1, "stack": 5, "value": 500, "heal": 25, "use_time": 2.0},
	"medkit": {"name": "Medkit", "desc": "Field kit. Heals a lot, takes a while.", "kind": "heal", "rarity": "uncommon", "w": 2, "h": 1, "stack": 3, "value": 2000, "heal": 70, "use_time": 4.0},
	# (0.38.7, owner: painkillers yes, a trauma kit yes; no real drug names, docs/STORE_RULES.md) found in the
	# Port Clinic and the ship's sick bay
	"painkillers": {"name": "Painkillers", "short": "Pills", "desc": "A few pills. Takes the edge off, fast.", "kind": "heal", "rarity": "uncommon", "w": 1, "h": 1, "stack": 6, "value": 900, "heal": 15, "use_time": 1.0},
	"trauma_kit": {"name": "Trauma Kit", "short": "Trauma", "desc": "Everything a field medic carries. Patches you right up, but it takes time.", "kind": "heal", "rarity": "rare", "w": 2, "h": 2, "stack": 1, "value": 5500, "heal": 100, "use_time": 7.0},
	"bunker_key": {"name": "Bunker Key", "short": "Bunker", "desc": "Opens the bunker under the town hall. Bon keeps one on him.",
		"kind": "key", "door": "BunkerDoor", "rarity": "epic", "w": 1, "h": 1, "stack": 1, "value": 6000, "durability": 3},
	"bank_vault_key": {"name": "Bank Vault Key", "short": "Vault", "desc": "Opens the vault in the bank.",
		"kind": "key", "door": "BankVaultDoor", "rarity": "rare", "w": 1, "h": 1, "stack": 1, "value": 3500, "durability": 5},
	# (0.38.7, owner: Harbor Tower's key room) rare loot on Riptide, and now and then on its scavs
	"impound_key": {"name": "Impound Key", "short": "Impound", "desc": "Opens the impound room in Harbor Tower, off the harbourmaster's office.",
		"kind": "key", "door": "ImpoundDoor", "rarity": "rare", "w": 1, "h": 1, "stack": 1, "value": 3500, "durability": 5},
	# (0.43.17, owner picked both 2027-01-02) the park's and Site Zero's key rooms
	"count_room_key": {"name": "Count Room Key", "short": "Count", "desc": "Opens the Count Room in The Works, under the park, where the day's takings were counted.",
		"kind": "key", "door": "CountRoomDoor", "rarity": "rare", "w": 1, "h": 1, "stack": 1, "value": 3500, "durability": 5},
	"armory_key": {"name": "Lab Armory Key", "short": "Armory", "desc": "Opens the armory in Site Zero, past the airlock by the bow stairs. Ace and Orbit sometimes carry one.",
		"kind": "key", "door": "ArmoryDoor", "rarity": "epic", "w": 1, "h": 1, "stack": 1, "value": 6000, "durability": 3},
	"beans": {"name": "Canned Beans", "desc": "Somebody's lunch. Traders pay for food out here.", "short": "Beans", "kind": "valuable", "rarity": "common", "w": 1, "h": 1, "stack": 1, "value": 150},
	"water": {"name": "Water Bottle", "short": "Water", "desc": "Clean water is rare out here. Traders pay for it.", "kind": "valuable", "rarity": "common", "w": 1, "h": 1, "stack": 1, "value": 200},
	"ration": {"name": "Ration Pack", "short": "Ration", "desc": "Novarran army meal. Tastes like cardboard, sells like gold.", "kind": "valuable", "rarity": "uncommon", "w": 1, "h": 1, "stack": 1, "value": 700},
	"duct_tape": {"name": "Duct Tape", "desc": "Fixes everything. Sells well.", "short": "Tape", "kind": "valuable", "rarity": "common", "w": 1, "h": 1, "stack": 1, "value": 300},
	"scrap": {"name": "Scrap Metal", "desc": "Bent metal. Worth a little to the right buyer.", "short": "Scrap", "kind": "valuable", "rarity": "common", "w": 2, "h": 1, "stack": 3, "value": 250},
	"phone": {"name": "Old Phone", "desc": "Cracked screen, still works. Someone wants the parts.", "short": "Phone", "kind": "valuable", "rarity": "uncommon", "w": 1, "h": 1, "stack": 1, "value": 800},
	"battery": {"name": "Car Battery", "desc": "Heavy and worth it.", "kind": "valuable", "rarity": "uncommon", "w": 2, "h": 2, "stack": 1, "value": 1200},
	"gold_watch": {"name": "Gold Watch", "desc": "Somebody's pride. Now yours.", "short": "Watch", "kind": "valuable", "rarity": "rare", "w": 1, "h": 1, "stack": 1, "value": 2500},
	"laptop": {"name": "Laptop", "desc": "Novarran office laptop. The data is worth more than the machine.", "kind": "valuable", "rarity": "rare", "w": 2, "h": 1, "stack": 1, "value": 4000},
	"cash": {"name": "Cash Bundle", "short": "Cash", "desc": "Old Novarran notes. Still good with the traders.", "kind": "valuable", "rarity": "rare", "w": 1, "h": 1, "stack": 1, "value": 3000},
	"gold_bar": {"name": "Gold Bar", "short": "Gold", "desc": "Straight from the vault.", "kind": "valuable", "rarity": "epic", "w": 1, "h": 1, "stack": 1, "value": 8000},
	"dog_tag": {"name": "Raider Dog Tag", "short": "Tag", "desc": "Taken off a Raider. Proof of a kill, and traders pay for it.", "kind": "valuable", "rarity": "uncommon", "w": 1, "h": 1, "stack": 1, "value": 900, "special": true},
	"player_tag": {"name": "PMC Dog Tag", "short": "PMC Tag", "desc": "Taken off a PMC you killed online. Traders pay well for these.", "kind": "valuable", "rarity": "rare", "w": 1, "h": 1, "stack": 1, "value": 2500, "special": true},
	"bon_tag": {"name": "Bon's Dog Tag", "short": "Bon Tag", "desc": "Bon's own tag. Everyone in Bloxov will want to see this.", "kind": "valuable", "rarity": "epic", "w": 1, "h": 1, "stack": 1, "value": 9000, "special": true},
	"bloxov_tag": {"name": "Bloxov's Dog Tag", "short": "Bloxov Tag", "desc": "Black and gold. He wasn't supposed to lose it.", "kind": "valuable", "rarity": "epic", "w": 1, "h": 1, "stack": 1, "value": 12000, "special": true},
	"intel_novarra": {"name": "Novarra Field Report", "short": "Report", "desc": "Novarran army papers: patrols, supply runs, names. Someone will pay to read them.", "kind": "valuable", "rarity": "rare", "w": 1, "h": 1, "stack": 1, "value": 3000},
	"intel_exion": {"name": "Exion Orders", "short": "Orders", "desc": "Sealed orders with the Brotherhood's X1 mark. Dangerous to carry, worth a fortune.", "kind": "valuable", "rarity": "epic", "w": 1, "h": 1, "stack": 1, "value": 8500},
	"mil_chip": {"name": "Military Chip", "desc": "Exion military hardware. Very wanted.", "short": "Chip", "kind": "valuable", "rarity": "epic", "w": 1, "h": 1, "stack": 1, "value": 7500},
	"bolts": {"name": "Bolts", "desc": "A handful of nuts and bolts. Small, but always needed.", "kind": "valuable", "rarity": "common", "w": 1, "h": 1, "stack": 10, "value": 120},
	"wires": {"name": "Wires", "desc": "Copper wire stripped from a wall. Useful for fixing things.", "kind": "valuable", "rarity": "common", "w": 1, "h": 1, "stack": 1, "value": 180},
	"gunpowder": {"name": "Powder Tin", "short": "Powder", "desc": "A tin of gunpowder. Keep it away from fire.", "kind": "valuable", "rarity": "uncommon", "w": 1, "h": 1, "stack": 1, "value": 1000},
	"cpu": {"name": "Processor", "short": "CPU", "desc": "A computer processor. Small, light and worth a lot.", "kind": "valuable", "rarity": "rare", "w": 1, "h": 1, "stack": 1, "value": 5000},
	"fuel_can": {"name": "Fuel Can", "short": "Fuel", "desc": "Half full. Every generator in Bloxov wants it.", "kind": "valuable", "rarity": "uncommon", "w": 2, "h": 2, "stack": 1, "value": 900},
	"med_supplies": {"name": "Med Parts", "short": "Med Parts", "desc": "Crafting part: gauze, syringes, pills. Make bandages and medkits at the workbench, or sell them to Supreme.", "kind": "valuable", "rarity": "uncommon", "w": 1, "h": 1, "stack": 1, "value": 800},
	"novarra_badge": {"name": "Novarra Badge", "short": "Badge", "desc": "A Novarran soldier's unit badge. Collectors and traders want them.", "kind": "valuable", "rarity": "rare", "w": 1, "h": 1, "stack": 1, "value": 2000},
	"hard_drive": {"name": "Hard Drive", "short": "HDD", "desc": "Pulled from an office computer. Nobody wiped it.", "kind": "valuable", "rarity": "rare", "w": 1, "h": 1, "stack": 1, "value": 3500},
	"exion_medal": {"name": "Exion Medal", "short": "Medal", "desc": "Brotherhood medal with the X1 mark. Only their best get one.", "kind": "valuable", "rarity": "epic", "w": 1, "h": 1, "stack": 1, "value": 7000},
	"gpu": {"name": "Graphics Card", "short": "GPU", "desc": "A high-end graphics card. Worth as much as a good gun.", "kind": "valuable", "rarity": "epic", "w": 2, "h": 1, "stack": 1, "value": 10000},
	"diamond_ring": {"name": "Diamond Ring", "short": "Ring", "desc": "A real diamond. Someone kept it in the vault for a reason.", "kind": "valuable", "rarity": "legendary", "w": 1, "h": 1, "stack": 1, "value": 15000},
	"vase": {"name": "Antique Vase", "desc": "Old and fragile. Don't drop it.", "kind": "valuable", "rarity": "epic", "w": 2, "h": 2, "stack": 1, "value": 9000},
	"crystal": {"name": "Rare Crystal", "desc": "Nobody knows where these come from. Everyone wants one.", "short": "Crystal", "kind": "valuable", "rarity": "legendary", "w": 1, "h": 1, "stack": 1, "value": 18000},
	"golden_toilet": {"name": "Golden Toilet", "desc": "Yes, really.", "kind": "valuable", "rarity": "legendary", "w": 2, "h": 3, "stack": 1, "value": 50000, "special": true},
	"holy_grail": {"name": "Holy Grail", "short": "Grail", "desc": "One of the most valuable things in Bloxov. Only ever seen in the town hall and the bank vault.", "kind": "valuable", "rarity": "legendary", "w": 2, "h": 2, "stack": 1, "value": 75000, "special": true},
	# NINE's files (owner 2026-11-21): one each in its spot in Site Zero every raid (SPECIAL_FINDS). Bring all three out
	# and NINE unlocks for free (Characters.FILES; the unlock uses them up). Traders won't take them ("quest").
	"nine_file_1": {"name": "Subject 09 File: Intake", "short": "File 1", "desc": "Site Zero intake record, page one of three. Subject 09: Brotherhood conscript, volunteered for the program, memory wiped on arrival. 'Strong, quiet, asks nothing.' Bring all three files out to unlock NINE.", "kind": "valuable", "rarity": "legendary", "w": 1, "h": 1, "stack": 1, "value": 0, "special": true, "quest": true},
	"nine_file_2": {"name": "Subject 09 File: Trials", "short": "File 2", "desc": "Trial log, page two of three. Subject 09 ran the ring for six hours without stopping and lifted the gate the guards couldn't. In the margin: 'It has started asking questions.' Bring all three files out to unlock NINE.", "kind": "valuable", "rarity": "legendary", "w": 1, "h": 1, "stack": 1, "value": 0, "special": true, "quest": true},
	"nine_file_3": {"name": "Subject 09 File: Escape", "short": "File 3", "desc": "Server log, page three of three. The night of the strike the power failed, cell 09 opened, and the cameras show the subject walking out through the sub bay. Last line: 'Do not pursue. It knows the way.' Bring all three files out to unlock NINE.", "kind": "valuable", "rarity": "legendary", "w": 1, "h": 1, "stack": 1, "value": 0, "special": true, "quest": true},
	"storm_cell": {"name": "Storm Cell", "short": "Storm Cell", "desc": "The power cell that once ran the whole park. Still humming. Volt never lets it out of his reach.", "kind": "valuable", "rarity": "legendary", "w": 1, "h": 2, "stack": 1, "value": 60000, "special": true},   # (0.40.21, owner picked it 2026-12-12: Volt's legendary)
	"formula": {"name": "The Formula", "short": "Formula", "desc": "What Site Zero was built to make. Raijin never lets it out of his sight.", "kind": "valuable", "rarity": "legendary", "w": 1, "h": 2, "stack": 1, "value": 100000, "special": true},
}

## Weights. A key is either an item id or a rarity (= a random valuable of that rarity).
## (0.41.70, owner: about 20% less ammo from looting) The plain crate, locker and field tables roll less ammo, the
## weight moved to junk and food. Gun places (PLACE_LOOT) and bodies kept theirs.
const LOOT_TABLES := {
	"crate": {"smg_ammo": 2, "shells": 2, "sniper_ammo": 1, "energy_drink": 5, "pistol_ammo": 6, "backpack_small": 2, "rifle_ammo": 24, "bandage": 18, "medkit": 4, "common": 40, "uncommon": 12, "rare": 3},
	"locker": {"mutt": 2, "smg": 2, "shotgun": 2, "smg_ammo": 4, "shells": 4, "sniper_ammo": 2, "gunpowder": 2, "grenade": 3, "energy_drink": 4, "intel_novarra": 1, "pistol": 5, "armor_light": 4, "helmet_basic": 4, "backpack_small": 3, "backpack_medium": 2, "pistol_ammo": 5, "rifle_ammo": 12, "bandage": 10, "medkit": 12, "common": 24, "uncommon": 25, "rare": 15, "epic": 4},
	# Field caches (0.25.17 map pass, owner: loot out in the countryside, but only cheap stuff; the good loot stays in
	# the town): ammo, meds, food and scrap, never guns, gear or anything past common.
	"field": {"rifle_ammo": 24, "pistol_ammo": 9, "smg_ammo": 5, "shells": 5, "bandage": 20, "energy_drink": 6, "beans": 12, "water": 12, "scrap": 9, "bolts": 5},
	"safe": {"armor_heavy": 3, "helmet_good": 3, "uncommon": 12, "rare": 40, "epic": 32, "legendary": 16},
	"scav": {"smg_ammo": 10, "shells": 8, "energy_drink": 4, "pistol": 4, "pistol_ammo": 10, "rifle_ammo": 40, "bandage": 20, "medkit": 6, "common": 20, "uncommon": 10, "rare": 4},
	# AI PMC bodies (0.36.4): their 1-3 rolled items (the gun, backpack, rounds and meds come from their kit). 0.36.7
	# (owner approved: bodies can hold good loot): the Raider table's weights without the medium backpack (that
	# comes from the kit's own roll), so it has the rare and epic entries, grenades and attachments.
	# 0.39.29 (owner approved, richer bodies): rare 10 -> 14, epic 2 -> 4.
	"pmc": {"smg_ammo": 10, "shells": 8, "sniper_ammo": 3, "red_dot": 3, "foregrip": 3, "scope_4x": 1, "suppressor": 1, "ext_mag": 1, "taped_grip": 2, "muzzle_brake": 2, "fast_mag": 2, "holo_sight": 1, "tactical_grip": 1, "heavy_suppressor": 1, "drum_mag": 1, "full_choke": 1, "grenade": 6, "energy_drink": 4, "pistol": 5, "pistol_ammo": 6, "rifle_ammo": 30, "bandage": 12, "medkit": 12, "common": 12, "uncommon": 20, "rare": 14, "epic": 4},
	"raider": {"smg_ammo": 10, "shells": 8, "sniper_ammo": 3, "red_dot": 3, "foregrip": 3, "scope_4x": 1, "suppressor": 1, "ext_mag": 1, "taped_grip": 2, "muzzle_brake": 2, "fast_mag": 2, "holo_sight": 1, "tactical_grip": 1, "heavy_suppressor": 1, "drum_mag": 1, "full_choke": 1, "grenade": 6, "energy_drink": 4, "pistol": 5, "backpack_medium": 3, "pistol_ammo": 6, "rifle_ammo": 30, "bandage": 12, "medkit": 12, "common": 12, "uncommon": 20, "rare": 10, "epic": 2},
	# Orbit and Ace (0.39.29, owner approved: their loot was underwhelming): the Raider table with rare and epic
	# doubled and legendary added.
	"boss": {"smg_ammo": 10, "shells": 8, "sniper_ammo": 3, "red_dot": 3, "foregrip": 3, "scope_4x": 1, "suppressor": 1, "ext_mag": 1, "taped_grip": 2, "muzzle_brake": 2, "fast_mag": 2, "holo_sight": 1, "tactical_grip": 1, "heavy_suppressor": 1, "drum_mag": 1, "full_choke": 1, "grenade": 6, "energy_drink": 4, "pistol": 5, "backpack_medium": 3, "pistol_ammo": 6, "rifle_ammo": 30, "bandage": 12, "medkit": 12, "common": 12, "uncommon": 20, "rare": 20, "epic": 4, "legendary": 2},
}

## A chance (0.14.14, owner) that a container or body rolled from this loot table also holds this item, once.
## The bank vault key (0.15.18, owner): 2% on Raiders, 2% in lockers. The bunker key only ever comes off Bon.
## 0.15.19 (owner): a scav wears a small backpack 7% of the time; the golden toilet is in 3% of safes.
const TABLE_CHANCES := {
	"raider": {"bank_vault_key": 0.02},
	"locker": {"bank_vault_key": 0.02},
	"scav": {"backpack_small": 0.07},
	"safe": {"golden_toilet": 0.03},
}

## One-off finds (0.14.12, owner): a chance, each raid, that this item is in that container (by its map name).
## "special" items never come from random rolls: only from here, or off bodies (dog tags).
## The Holy Grail (0.15.19, owner): only in the safes of the bank vault and the town hall bunker. The vault is
## better (0.15.22, owner left the numbers to us): Grail 3% per vault safe (1% in the bunker), and a golden toilet
## extra 3% on top of every safe's 3%, so about 6% per vault safe.
const SPECIAL_FINDS := {
	"Bank_Safe1": {"holy_grail": 0.03, "golden_toilet": 0.03},
	"Bank_Safe2": {"holy_grail": 0.03, "golden_toilet": 0.03},
	"Bunker_Safe1": {"holy_grail": 0.01},
	"Bunker_Safe2": {"holy_grail": 0.01},
	"Bunker_Safe3": {"holy_grail": 0.01},
	"Bunker_Safe4": {"holy_grail": 0.01},
	# The Count Room's key (0.43.17, owner): the park's Ticket Office and Staff Offices safes (and 2% of its scavs).
	"Tickets_Safe1": {"count_room_key": 0.05},
	"Offices_Safe5": {"count_room_key": 0.05},
	# NINE's files (owner 2026-11-21: "every raid"): the director's safe, the holding block's crate, the server room's.
	"LabWing_Safe6": {"nine_file_1": 1.0},
	"LabWing_Crate7": {"nine_file_2": 1.0},
	"LabWing_Crate9": {"nine_file_3": 1.0},
}

## Loot by place (0.14.0, MAP_PLAN.md "Loot by place"): a container tagged with one of these places (its
## `place` metadata) rolls from its own table plus these weights, so a gun store's lockers are mostly guns.
## Places not listed (shops, offices, houses, the station...) roll the plain tables: mid loot.
## The place's weights count PLACE_BOOST times (0.15.16, owner: "pharmacy doesn't have more meds"; anything can
## still turn up anywhere, but what fits the place is most of it). Keys aren't boosted.
const PLACE_BOOST := 3
const PLACE_LOOT := {
	"Waterfall": {"gold_bar": 8, "diamond_ring": 5, "crystal": 3, "epic": 10, "legendary": 10},   # the hidden room's safes
	"Bunker": {"sniper": 6, "sniper_ammo": 10, "scope_4x": 6, "scope_8x": 3, "suppressor": 5, "ext_mag": 5, "tactical_grip": 3, "heavy_suppressor": 3, "drum_mag": 3, "full_choke": 2, "gunpowder": 8, "exion_medal": 6, "gpu": 3, "med_supplies": 6, "intel_exion": 12, "grenade": 8, "legendary": 25, "epic": 35, "mil_chip": 10, "armor_heavy": 10, "helmet_good": 8, "ak": 8, "rifle_ammo": 15},
	"TownHall": {"novarra_badge": 6, "hard_drive": 6, "intel_novarra": 8, "intel_exion": 2, "uncommon": 10},
	"Bank": {"diamond_ring": 5, "cash": 30, "gold_bar": 12, "gold_watch": 15, "rare": 10},
	"Offices": {"wires": 10, "cpu": 5, "hard_drive": 8, "gpu": 3, "intel_novarra": 5},
	"BigHouse1": {"diamond_ring": 3, "gold_watch": 20, "cash": 15, "crystal": 3},        # jewellery
	"BigHouse2": {"cpu": 8, "wires": 8, "gpu": 6, "hard_drive": 10, "laptop": 15, "phone": 25, "battery": 10},          # electronics
	"BigHouse3": {"vase": 15, "epic": 8},        # antiques
	"Police": {"shotgun": 10, "shells": 15, "red_dot": 6, "foregrip": 5, "ext_mag": 3, "gunpowder": 4, "novarra_badge": 8, "grenade": 8, "intel_novarra": 4, "armor_light": 15, "armor_heavy": 4, "helmet_basic": 10, "helmet_good": 3, "pistol": 15, "pistol_ammo": 20},
	"GunStore": {"mutt": 10, "smg": 10, "shotgun": 10, "sniper": 4, "smg_ammo": 20, "shells": 20, "sniper_ammo": 10, "red_dot": 10, "scope_4x": 6, "scope_8x": 2, "suppressor": 5, "choke": 6, "foregrip": 8, "ext_mag": 6, "taped_grip": 8, "muzzle_brake": 6, "fast_mag": 6, "holo_sight": 4, "gunpowder": 15, "ak": 12, "pistol": 15, "rifle_ammo": 30, "pistol_ammo": 25},
	"Pharmacy": {"med_supplies": 25, "bandage": 45, "medkit": 25},
	"Grocery": {"energy_drink": 15, "beans": 30, "water": 30, "ration": 10},
	"Diner": {"energy_drink": 15, "beans": 30, "water": 30, "ration": 10},
	"Checkpoint": {"novarra_badge": 8, "grenade": 10, "intel_novarra": 6, "intel_exion": 2},
	"GasStation": {"fuel_can": 25},
	"GasStationTown": {"fuel_can": 25},
	"Garage": {"bolts": 15, "wires": 8, "fuel_can": 20},
	"Depot": {"fuel_can": 10},
	"Barn": {"fuel_can": 8, "bolts": 10},
	"Shed": {"bolts": 15, "wires": 10},
	"Railyard": {"bolts": 15},
	"Junkyard": {"bolts": 20, "wires": 15, "fuel_can": 6},
	"School": {"med_supplies": 5, "backpack_small": 15, "backpack_medium": 10, "backpack_large": 3, "armor_light": 5, "helmet_basic": 5},
	# Riptide (map 2): the Leviathan and Site Zero
	"ShipBridge": {"gold_watch": 15, "cash": 15, "intel_exion": 10, "diamond_ring": 3, "rare": 8, "impound_key": 2},
	"ShipArmory": {"ak": 12, "rifle_ammo": 25, "smg": 8, "shotgun": 8, "shells": 15, "smg_ammo": 15, "armor_light": 10, "armor_heavy": 5, "helmet_basic": 8, "helmet_good": 4, "grenade": 10, "foregrip": 5, "red_dot": 5,
		"viper": 1, "hornet": 1, "brawler": 1,
		"tactical_grip": 1, "heavy_suppressor": 1, "drum_mag": 1, "full_choke": 1},   # (0.38.1, owner: new guns found only on Riptide, about 1 raid in 10 here; 0.39.28, owner: a Best attachment about 1 roll in 40)
	"SickBay": {"med_supplies": 25, "bandage": 45, "medkit": 25, "painkillers": 25, "trauma_kit": 6},
	"Clinic": {"med_supplies": 20, "bandage": 40, "medkit": 25, "painkillers": 30, "trauma_kit": 6},   # (0.38.7, the Port Clinic)
	# (0.38.7) Harbor Tower's impound room: seized guns and ammo in the crate, seized valuables in the safe
	"Impound": {"ak": 10, "smg": 8, "shotgun": 8, "sniper": 3, "rifle_ammo": 20, "smg_ammo": 10, "shells": 10, "suppressor": 3,
		"ext_mag": 4, "cash": 15, "gold_watch": 8, "rare": 10, "epic": 6, "viper": 1, "hornet": 1, "brawler": 1},
	# (0.43.17, owner: about $42k a visit) the park's Count Room: cash, gold and jewellery, in two safes and a case
	"CountRoom": {"cash": 25, "gold_bar": 14, "gold_watch": 12, "diamond_ring": 8, "rare": 8, "epic": 10, "legendary": 4},
	# (0.43.17, owner: about $32k a visit) Site Zero's locked armory: guns, heavy armor and parts, bulky on purpose
	"LabArmory": {"armor_heavy": 8, "helmet_good": 8, "viper": 2, "hornet": 2, "brawler": 2, "ak": 8, "grenade": 8, "suppressor": 4,
		"ext_mag": 4, "intel_exion": 6, "trauma_kit": 6, "rifle_ammo": 12, "mil_chip": 4, "epic": 6},
	"Galley": {"energy_drink": 15, "beans": 30, "water": 30, "ration": 10},
	"EngineRoom": {"bolts": 15, "wires": 10, "fuel_can": 12},
	"Workshop": {"bolts": 15, "wires": 10, "gunpowder": 6, "impound_key": 1},
	"LabWing": {"med_supplies": 15, "medkit": 10, "intel_exion": 6, "mil_chip": 4, "hard_drive": 8, "gpu": 4, "cpu": 6, "epic": 4},
	"LabCore": {"intel_exion": 12, "mil_chip": 10, "exion_medal": 6, "gpu": 4, "legendary": 10, "epic": 25, "armor_heavy": 8, "helmet_good": 8, "backpack_large": 6, "sniper": 4, "scope_8x": 3, "suppressor": 5, "tactical_grip": 3, "heavy_suppressor": 3, "drum_mag": 3,
		"full_choke": 2, "talon": 1},   # (0.38.1, owner: the only place a Talon turns up in a raid, about 1 raid in 20)
}


static func item(id: String) -> Dictionary:
	return ITEMS[id]


static func display_name(id: String) -> String:
	return ITEMS[id]["name"]


## Display name with a count suffix when there's more than one: "Bandage x3".
static func label(id: String, count: int) -> String:
	return display_name(id) + (" x%d" % count if count > 1 else "")


## Short label for small inventory tiles.
static func short_name(id: String) -> String:
	return ITEMS[id].get("short", ITEMS[id]["name"])


## Size in grid cells, unrotated.
static func size(id: String) -> Vector2i:
	return Vector2i(ITEMS[id]["w"], ITEMS[id]["h"])


## Size in grid cells, with width and height swapped if rotated.
static func rotated_size(id: String, rotated: bool) -> Vector2i:
	var base := size(id)
	return Vector2i(base.y, base.x) if rotated else base


static func max_stack(id: String) -> int:
	return ITEMS[id]["stack"]


## How many of an item a container/body rolls when it rolls that item.
static func roll_count(id: String) -> int:
	match id:
		"rifle_ammo":
			return randi_range(20, 60)
		"pistol_ammo", "smg_ammo":
			return randi_range(15, 40)
		"shells":
			return randi_range(5, 12)
		"sniper_ammo":
			return randi_range(3, 10)
		"bandage":
			return randi_range(1, 2)
	return 1


static func value(id: String) -> int:
	return ITEMS[id]["value"]


static func kind(id: String) -> String:
	return ITEMS[id]["kind"]


## "Tier 2 · Standard" for a gun (GUN_TIERS).
static func gun_tier(id: String) -> String:
	var tier: Array = GUN_TIERS[ITEMS[id]["rarity"]]
	return "Tier %d · %s" % tier


static func color(id: String) -> Color:
	return RARITY_COLORS[ITEMS[id]["rarity"]]


## Damage multiplier at `distance` for a gun's "falloff" [from m, to m, multiplier at the far end] (1 = none).
static func falloff_mult(falloff: Array, distance: float) -> float:
	if falloff.size() != 3:
		return 1.0
	return lerpf(1.0, float(falloff[2]), clampf(inverse_lerp(float(falloff[0]), float(falloff[1]), distance), 0.0, 1.0))


## A weapon's stats with its attachments' on top (0.15.1): "mult" stats multiply, "set" stats replace
## (a scope's zoom). The mag size rounds to whole rounds.
static func weapon_stats(stack: ItemStack) -> Dictionary:
	var stats: Dictionary = ITEMS[stack.id].duplicate()
	for slot: String in stack.attachments:
		var part: Dictionary = ITEMS[stack.attachments[slot]]
		for stat: String in part.get("mult", {}):
			if stats.has(stat):
				stats[stat] = float(stats[stat]) * float(part["mult"][stat])
		for stat: String in part.get("set", {}):
			stats[stat] = part["set"][stat]
	# (a gun's own "mag_ext" is its extended mag size, instead of half as many again: the Wasp's 35, owner 0.15.27)
	if stats.has("mag_ext") and stack.attachments.values().has("ext_mag"):
		stats["mag"] = stats["mag_ext"]
	stats["mag"] = roundi(float(stats["mag"]))
	return stats


## A suppressor of any tier (0.40.0): a quiet shot (AI hear it less far, "quiet" kill quests).
static func is_suppressor(id: String) -> bool:
	return bool(ITEMS.get(id, {}).get("quiet", false))


## Whether weapon `stack` has a suppressor of any tier on it.
static func has_suppressor(stack: ItemStack) -> bool:
	return stack != null and stack.attachments.values().any(is_suppressor)


## Attachment slots on a weapon ("scope", "sight", "barrel", "grip", "mag"); none for anything else.
static func attachment_slots(id: String) -> Array:
	return ITEMS[id].get("slots", [])


## The slot of weapon `gun_id` attachment `part_id` goes in, or "" if it doesn't fit that gun.
static func attachment_slot_for(gun_id: String, part_id: String) -> String:
	var part: Dictionary = ITEMS[part_id]
	if part["kind"] != "attachment" or (part.has("fits") and not gun_id in part["fits"]):
		return ""
	for slot: String in attachment_slots(gun_id):
		if slot in part["slots"]:
			return slot
	return ""


## Which equipment slot an item goes in ("primary", "secondary", "armor", "backpack"), or "" if none.
static func equip_slot(id: String) -> String:
	match kind(id):
		"weapon":
			return ITEMS[id]["slot"]
		"armor":
			return "armor"
		"helmet":
			return "helmet"
		"backpack":
			return "backpack"
	return ""


## The line the inventory shows about it.
static func description(id: String) -> String:
	return ITEMS[id].get("desc", "")


## Armor points or key uses when new (0 = it doesn't wear).
static func max_durability(id: String) -> int:
	return int(ITEMS[id].get("durability", 0))


## How much of a hit an armor or helmet stack stops (0 to 1, 0 for none): its reduction times how much is left.
static func reduction(stack: ItemStack) -> float:
	if stack == null or not ITEMS[stack.id].has("reduction"):
		return 0.0
	return float(ITEMS[stack.id]["reduction"]) * stack.condition()


## A hit of `damage` (before armor) wore `stack` down: it loses the part it stops when new (at least 1 point).
static func wear(stack: ItemStack, damage: int) -> void:
	var lost := maxi(roundi(mini(damage, 100) * float(ITEMS[stack.id]["reduction"])), 1)
	stack.durability = maxi(stack.durability - lost, 0)


## A worn gun is a bit less accurate (0.28.1, owner: replaces 0.27.0's jams, which didn't fit the arcade style):
## its spread grows with wear, up to WORN_SPREAD more when worn out. It always fires.
const WORN_SPREAD := 0.2


## What a gun's spread is multiplied by for its wear (1 = new, 1 + WORN_SPREAD = worn out; 1 for anything that doesn't wear).
static func wear_spread(stack: ItemStack) -> float:
	return 1.0 + WORN_SPREAD * (1.0 - stack.condition())


## Durability of one found in a raid: armor and guns turn up worn (40-100%), keys with all their uses.
static func found_durability(id: String) -> int:
	var most := max_durability(id)
	if kind(id) in ["armor", "helmet", "weapon"]:
		return randi_range(ceili(most * 0.4), most)
	return most


## Rolls one item from `table`, with the place's weights on top (PLACE_LOOT) when `place` has any.
static func roll(table: String, place := "") -> String:
	var weights: Dictionary = LOOT_TABLES[table]
	if PLACE_LOOT.has(place):
		weights = weights.duplicate()
		for key in PLACE_LOOT[place]:
			var extra: int = PLACE_LOOT[place][key] * (1 if ITEMS.has(key) and kind(key) == "key" else PLACE_BOOST)
			weights[key] = weights.get(key, 0) + extra
	var total := 0
	for weight in weights.values():
		total += weight
	var pick := randi() % total
	for key in weights:
		pick -= weights[key]
		if pick < 0:
			return key if ITEMS.has(key) else _random_valuable(key)
	return "beans"


static func _random_valuable(rarity: String) -> String:
	return of_rarity(["valuable"], rarity).pick_random()


## Every item of these kinds and this rarity a random roll can give (no "special" ones).
static func of_rarity(kinds: Array, rarity: String) -> Array[String]:
	var options: Array[String] = []
	for id in ITEMS:
		if ITEMS[id]["kind"] in kinds and ITEMS[id]["rarity"] == rarity and not ITEMS[id].get("special", false):
			options.append(id)
	return options


## 12345 -> "$12,345"
static func money(amount: int) -> String:
	var digits := str(absi(amount))
	var grouped := ""
	while digits.length() > 3:
		grouped = "," + digits.substr(digits.length() - 3) + grouped
		digits = digits.substr(0, digits.length() - 3)
	return ("-" if amount < 0 else "") + "$" + digits + grouped
