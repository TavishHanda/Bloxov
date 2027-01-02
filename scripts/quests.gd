class_name Quests
extends RefCounted
## Trader quests (0.16.13, owner: "quests instead of buying items to unlock items"). Each trader level past the first
## needs that level's quests done (and, for some, some money spent with the trader: Traders.LIST "spent"). Only the
## quests for a trader's next level are open. Kills and extracts only count once you get out alive (owner); hand-ins
## take items found in raid (ItemStack.found) from your stash and loadout. Every quest pays a small reward.
## No quests for killing other players (owner). Names and text approved by the owner (2026-12-11).

## kind "kill": `target` is the AI's scene name (scav, sniper, raider, boss; none = any), or "ai" for any AI but never a
## player (0.35.23, owner: the Mauler quest counts scavs, Raiders, guards and bosses), optional `weapon` = the gun's item id.
## kind "hand_in": `item` is an item id, or "kind:a,b" for any item of those kinds.
## kind "extract": get out alive, optionally worth at least `min_value` more than you came in with, or at the extract `at` (its node name, or a list).
## kind "visit": search a container in `place` (a container's place metadata, or a list of them; "BankVault" = a locked one in
## the bank, "TowerTop" = one at the top of the Drop Tower).
## `map`: only on that map (RaidMap.MAPS' index). The park has a pharmacy and bunker loot of its own, which counted (0.43.21).
## kind "streak": get out alive `count` raids in a row; dying or leaving starts it again.
## A kill quest's `tag` asks for a certain kind of kill: "quiet" (a suppressor on the gun), "far" (FAR_KILL m or more
## out) or "grenade".
##
## Jobs (0.31.15, owner OK'd the list): "level" 0. One-time side quests that pay money (and `items`: [[id, amount]])
## but unlock nothing. Each trader shows one job at a time, in list order, from the start. Their items wait at the
## trader until there's room in the stash (Profile.rewards_taken). Ming has no jobs (owner).
const LIST := {
	"zeroing_in": {"trader": "guns", "level": 2, "name": "Zeroing In", "text": "Kill 5 scavs, then extract.",
		"kind": "kill", "target": "scav", "count": 5, "reward": 2000},
	"spare_parts": {"trader": "guns", "level": 2, "name": "Spare Parts", "text": "Hand in 2 attachments found in raid.",
		"kind": "hand_in", "item": "kind:attachment", "count": 2, "reward": 3000},
	"field_test": {"trader": "guns", "level": 3, "name": "Field Test", "text": "Kill 3 AI enemies with a Mauler, then extract.",
		"kind": "kill", "target": "ai", "weapon": "shotgun", "count": 3, "reward": 3000},
	"overwatch": {"trader": "guns", "level": 3, "name": "Overwatch", "text": "Kill 2 snipers, then extract.",
		"kind": "kill", "target": "sniper", "count": 2, "reward": 5000},
	"hard_targets": {"trader": "guns", "level": 3, "name": "Hard Targets", "text": "Kill 3 Raiders, then extract.",
		"kind": "kill", "target": "raider", "count": 3, "reward": 6000},
	"big_game": {"trader": "guns", "level": 3, "name": "Big Game", "text": "Kill Bon, then extract.",
		"kind": "kill", "target": "boss", "count": 1, "reward": 10000},
	"first_aid": {"trader": "meds", "level": 2, "name": "First Aid", "text": "Hand in 3 bandages found in raid.",
		"kind": "hand_in", "item": "bandage", "count": 3, "reward": 1500},
	"house_call": {"trader": "meds", "level": 2, "name": "House Call", "text": "Extract 3 times.",
		"kind": "extract", "count": 3, "reward": 2000},
	"packing_up": {"trader": "supplies", "level": 2, "name": "Packing Up", "text": "Extract with $10,000 more than you brought in.",
		"kind": "extract", "min_value": 10000, "count": 1, "reward": 3000},
	"scrap_run": {"trader": "supplies", "level": 2, "name": "Scrap Run", "text": "Hand in 2 armor vests or helmets found in raid.",
		"kind": "hand_in", "item": "kind:armor,helmet", "count": 2, "reward": 2500},
	# --- Jobs (0.31.15) ---
	"quiet_work": {"trader": "guns", "level": 0, "name": "Quiet Work", "text": "Kill 5 scavs with a suppressor on your gun, then extract.",
		"kind": "kill", "target": "scav", "tag": "quiet", "count": 5, "reward": 6000},
	"long_shot": {"trader": "guns", "level": 0, "name": "Long Shot", "text": "Kill 3 enemies from 75 m or farther, then extract.",
		"kind": "kill", "tag": "far", "count": 3, "reward": 4000, "items": [["scope_4x", 1]]},
	"gun_show": {"trader": "guns", "level": 0, "name": "Gun Show", "text": "Hand in 3 guns found in raid.",
		"kind": "hand_in", "item": "kind:weapon", "count": 3, "reward": 8000, "items": [["suppressor", 1]]},
	"powder_keg": {"trader": "guns", "level": 0, "name": "Powder Keg", "text": "Hand in 3 Powder Tins found in raid.",
		"kind": "hand_in", "item": "gunpowder", "count": 3, "reward": 3000, "items": [["grenade", 2]]},
	"close_quarters": {"trader": "guns", "level": 0, "name": "Close Quarters", "text": "Kill 2 Raiders with a Mauler, then extract.",
		"kind": "kill", "target": "raider", "weapon": "shotgun", "count": 2, "reward": 7000},
	"storm_warning": {"trader": "guns", "level": 0, "name": "Storm Warning", "text": "Kill Volt at the park, then extract.",
		"kind": "kill", "target": "boss_volt", "count": 1, "reward": 15000},
	"thunderstruck": {"trader": "guns", "level": 0, "name": "Thunderstruck", "text": "Kill Raijin in the lab on Riptide, then extract.",
		"kind": "kill", "target": "boss_raijin", "count": 1, "reward": 25000},
	"restock": {"trader": "meds", "level": 0, "name": "Restock", "text": "Hand in 4 Med Parts found in raid.",
		"kind": "hand_in", "item": "med_supplies", "count": 4, "reward": 0, "items": [["medkit", 2]]},
	"pharmacy_run": {"trader": "meds", "level": 0, "name": "Pharmacy Run", "text": "Search something in the Pharmacy, then extract.",
		"kind": "visit", "place": "Pharmacy", "map": 0, "count": 1, "reward": 3000},
	"clean_record": {"trader": "meds", "level": 0, "name": "Clean Record", "text": "Extract 3 raids in a row without dying.",
		"kind": "streak", "count": 3, "reward": 5000, "items": [["medkit", 2]]},
	"fuel_run": {"trader": "supplies", "level": 0, "name": "Fuel Run", "text": "Hand in 3 Fuel Cans found in raid.",
		"kind": "hand_in", "item": "fuel_can", "count": 3, "reward": 4000},
	"scrap_collector": {"trader": "supplies", "level": 0, "name": "Scrap Collector", "text": "Hand in 6 Scrap Metal found in raid.",
		"kind": "hand_in", "item": "scrap", "count": 6, "reward": 2000, "items": [["energy_drink", 2]]},
	"battery_life": {"trader": "supplies", "level": 0, "name": "Battery Life", "text": "Hand in 2 Car Batteries found in raid.",
		"kind": "hand_in", "item": "battery", "count": 2, "reward": 4000},
	"heavy_lifting": {"trader": "supplies", "level": 0, "name": "Heavy Lifting", "text": "Extract with $25,000 more than you brought in.",
		"kind": "extract", "min_value": 25000, "count": 1, "reward": 6000},
	"long_haul": {"trader": "supplies", "level": 0, "name": "Long Haul", "text": "Extract at the Highway 3 times.",
		"kind": "extract", "at": "Highway", "count": 3, "reward": 5000, "items": [["backpack_medium", 1]]},
	"pocket_change": {"trader": "valuables", "level": 0, "name": "Pocket Change", "text": "Hand in 3 Cash Bundles found in raid.",
		"kind": "hand_in", "item": "cash", "count": 3, "reward": 12000},
	"paper_trail": {"trader": "valuables", "level": 0, "name": "Paper Trail", "text": "Hand in 2 Novarra Field Reports found in raid.",
		"kind": "hand_in", "item": "intel_novarra", "count": 2, "reward": 9000},
	"trophy_shelf": {"trader": "valuables", "level": 0, "name": "Trophy Shelf", "text": "Hand in 3 Raider Dog Tags found in raid.",
		"kind": "hand_in", "item": "dog_tag", "count": 3, "reward": 5000},
	"brotherhood_secrets": {"trader": "valuables", "level": 0, "name": "Brotherhood Secrets", "text": "Hand in Exion Orders found in raid.",
		"kind": "hand_in", "item": "intel_exion", "count": 1, "reward": 14000},
	# --- Inside Jobs (0.43.21 as Rook's Leads; the owner had them moved to the traders and picked the split). The ones with
	# `spots` are inside jobs. They show players the places and mechanics that are hard to know about. One per map (`map`: RaidMap.MAPS' index) is
	# open at a time, in this order, and an expedition keeps them (you only find a place once). `spots`: what the raid map
	# shows, [x, z, how wide (m), name]: a "?" ring while the job is open, the name for good once it's done.
	"case_the_bank": {"trader": "valuables", "map": 0, "level": 0, "name": "Case the Bank", "text": "Search something in the bank on Frontlines, then extract. Its vault is locked: I'll get you a key.",
		"kind": "visit", "place": "Bank", "count": 1, "reward": 2000, "items": [["bank_vault_key", 1]], "spots": [[-37.0, -52.0, 20.0, ""]]},
	"bank_job": {"trader": "valuables", "map": 0, "level": 0, "name": "Bank Job", "text": "Carry the Bank Vault Key to the bank on Frontlines, open the vault and search a safe, then extract.",
		"kind": "visit", "place": "BankVault", "count": 1, "reward": 8000, "spots": [[-37.0, -46.0, 20.0, "VAULT"]]},
	"below_the_town_hall": {"trader": "valuables", "map": 0, "level": 0, "name": "Below the Town Hall", "text": "Bon carries the Bunker Key. Take it off him, search something in the bunker under the town hall, then extract.",
		"kind": "visit", "place": "Bunker", "count": 1, "reward": 10000, "spots": [[-76.0, -20.0, 22.0, "BUNKER"]]},
	"own_exit": {"trader": "supplies", "map": 1, "level": 0, "name": "Make Your Own Exit", "text": "Throw a switch on the ship on Riptide and leave by the extract it opens. The alarm brings company.",
		"kind": "extract", "at": ["BowBoat", "Lifeboat", "SubBay"], "count": 1, "reward": 5000,
		"spots": [[64.0, -116.0, 16.0, "PILOT BOAT SWITCH"], [62.0, 98.0, 16.0, "SUB BAY + LIFEBOAT SWITCHES"]]},
	"keepers_safe": {"trader": "valuables", "map": 1, "level": 0, "name": "The Keeper's Safe", "text": "Climb the lighthouse on Riptide and search the safe at the top, then extract. There's a key in it for you.",
		"kind": "visit", "place": "Lighthouse", "count": 1, "reward": 4000, "items": [["impound_key", 1]], "spots": [[-66.0, -158.0, 16.0, "SAFE UP TOP"]]},
	"seized_goods": {"trader": "valuables", "map": 1, "level": 0, "name": "Seized Goods", "text": "Carry the Impound Key to Harbor Tower on Riptide, search the impound room off the harbourmaster's office, then extract.",
		"kind": "visit", "place": "Impound", "count": 1, "reward": 8000, "spots": [[-95.0, -27.0, 20.0, "IMPOUND ROOM"]]},
	"under_the_ship": {"trader": "meds", "map": 1, "level": 0, "name": "Under the Ship", "text": "Go down the moon pool, the well in the ship's drill floor on Riptide. Search something in Site Zero, then extract.",
		"kind": "visit", "place": ["LabWing", "LabCore", "LabDock"], "count": 1, "reward": 10000, "spots": [[48.0, 1.0, 16.0, "WAY DOWN TO SITE ZERO"]]},
	"lab_armory": {"trader": "guns", "map": 1, "level": 0, "name": "Site Security", "text": "Ace and Orbit sometimes carry the Lab Armory Key. Open the armory at the front of Site Zero, search something, then extract.",
		"kind": "visit", "place": "LabArmory", "count": 1, "reward": 10000, "spots": [[62.0, -50.0, 16.0, "LAB ARMORY"]]},
	"staff_only": {"trader": "supplies", "map": 2, "level": 0, "name": "Staff Only", "text": "Find the stairs to The Works, under the park. Search something down there at the park, then extract.",
		"kind": "visit", "place": ["Tunnel", "ControlRoom", "Costumes"], "count": 1, "reward": 4000,
		"spots": [[-17.0, -27.0, 14.0, "THE WORKS"], [-72.0, -48.0, 14.0, "THE WORKS"], [-2.0, -97.0, 14.0, "THE WORKS"]]},
	"last_ride": {"trader": "supplies", "map": 2, "level": 0, "name": "Last Ride", "text": "Turn on the power in the Backlot's control room at the park, then leave by the Monorail.",
		"kind": "extract", "at": "Monorail", "count": 1, "reward": 6000, "spots": [[82.0, -136.0, 20.0, "MONORAIL POWER"]]},
	"washed_out": {"trader": "supplies", "map": 2, "level": 0, "name": "Washed Out", "text": "Swim across the lake at the park and leave by the Flume Outflow. You can't shoot in the water.",
		"kind": "extract", "at": "FlumeOut", "count": 1, "reward": 5000, "spots": [[162.0, 114.0, 18.0, ""]]},
	"top_of_the_tower": {"trader": "guns", "map": 2, "level": 0, "name": "Top of the Tower", "text": "Climb the Drop Tower at the park and search something at the very top, then extract. Volt lives up there.",
		"kind": "visit", "place": "TowerTop", "count": 1, "reward": 10000, "items": [["count_room_key", 1]], "spots": [[0.0, -97.0, 16.0, "LOOT UP TOP"]]},
	"the_count": {"trader": "valuables", "map": 2, "level": 0, "name": "The Count", "text": "Carry the Count Room Key down to The Works, under the park. Open the round vault door, search something, then extract.",
		"kind": "visit", "place": "CountRoom", "count": 1, "reward": 8000, "spots": [[-17.0, -68.0, 18.0, "COUNT ROOM"]]},
}

## Daily quests (0.41.39, owner: "daily quests ... from a big pool"): three a day, one of each tier (0 easy, 1 medium,
## 2 hard), the same for everyone, new at midnight UTC. A tier's whole pool comes round before one repeats. They only move
## when you extract, on the server for PvP, so there are no hand-ins here. Extra keys: `ammo` = any gun that fires it,
## target "any_boss".
const DAILY := {
	"d_scavs": {"trader": "daily", "tier": 0, "name": "Morning Patrol", "text": "Kill 6 scavs, then extract.", "kind": "kill", "target": "scav", "count": 6, "reward": 3000},
	"d_out_twice": {"trader": "daily", "tier": 0, "name": "There and Back", "text": "Extract 2 times.", "kind": "extract", "count": 2, "reward": 3000},
	"d_pistol": {"trader": "daily", "tier": 0, "name": "Sidearm Day", "text": "Kill 3 AI enemies with a pistol, then extract.", "kind": "kill", "target": "ai", "ammo": "pistol_ammo", "count": 3, "reward": 3000},
	"d_smg": {"trader": "daily", "tier": 0, "name": "Spray and Pray", "text": "Kill 5 AI enemies with an SMG, then extract.", "kind": "kill", "target": "ai", "ammo": "smg_ammo", "count": 5, "reward": 3000},
	"d_rifle": {"trader": "daily", "tier": 0, "name": "Rifle Drill", "text": "Kill 5 AI enemies with a rifle, then extract.", "kind": "kill", "target": "ai", "ammo": "rifle_ammo", "count": 5, "reward": 3000},
	"d_loot_small": {"trader": "daily", "tier": 0, "name": "Worth the Trip", "text": "Extract with $15,000 more than you brought in.", "kind": "extract", "min_value": 15000, "count": 1, "reward": 3000},
	"d_motel": {"trader": "daily", "tier": 0, "name": "Checking In", "text": "Search something in the motel on Frontlines, then extract.", "kind": "visit", "place": "Motel", "count": 1, "reward": 3000},
	"d_school": {"trader": "daily", "tier": 0, "name": "Back to School", "text": "Search something in the school on Frontlines, then extract.", "kind": "visit", "place": "School", "count": 1, "reward": 3000},
	"d_farm": {"trader": "daily", "tier": 0, "name": "Farm Work", "text": "Search something in the farmhouse on Frontlines, then extract.", "kind": "visit", "place": "Farmhouse", "count": 1, "reward": 3000},
	"d_train": {"trader": "daily", "tier": 0, "name": "Last Train Out", "text": "Search something in the train station on Frontlines, then extract.", "kind": "visit", "place": "TrainStation", "count": 1, "reward": 3000},
	"d_hold": {"trader": "daily", "tier": 0, "name": "Below Decks", "text": "Search something in the ship's hold on Riptide, then extract.", "kind": "visit", "place": "Hold", "count": 1, "reward": 3000},
	"d_arcade": {"trader": "daily", "tier": 0, "name": "Game Over", "text": "Search something in the arcade at the park, then extract.", "kind": "visit", "place": "Arcade", "count": 1, "reward": 3000},
	"d_wheel": {"trader": "daily", "tier": 0, "name": "Good View", "text": "Search something in the ferris wheel at the park, then extract.", "kind": "visit", "place": "SkyWheel", "count": 1, "reward": 3000},
	"d_haunted": {"trader": "daily", "tier": 0, "name": "Not Scared", "text": "Search something in the haunted house at the park, then extract.", "kind": "visit", "place": "Haunted", "count": 1, "reward": 3000},
	"d_raiders": {"trader": "daily", "tier": 1, "name": "Bad Company", "text": "Kill 3 Raiders, then extract.", "kind": "kill", "target": "raider", "count": 3, "reward": 6000},
	"d_quiet": {"trader": "daily", "tier": 1, "name": "Keep It Down", "text": "Kill 4 AI enemies with a suppressor on your gun, then extract.", "kind": "kill", "target": "ai", "tag": "quiet", "count": 4, "reward": 6000},
	"d_far": {"trader": "daily", "tier": 1, "name": "Long Range", "text": "Kill 2 AI enemies from 75 m or farther, then extract.", "kind": "kill", "target": "ai", "tag": "far", "count": 2, "reward": 6000},
	"d_shotgun": {"trader": "daily", "tier": 1, "name": "Up Close", "text": "Kill 4 AI enemies with a shotgun, then extract.", "kind": "kill", "target": "ai", "ammo": "shells", "count": 4, "reward": 6000},
	"d_sniper_gun": {"trader": "daily", "tier": 1, "name": "One Shot", "text": "Kill 3 AI enemies with a sniper rifle, then extract.", "kind": "kill", "target": "ai", "ammo": "sniper_ammo", "count": 3, "reward": 6000},
	"d_nade": {"trader": "daily", "tier": 1, "name": "Loud and Clear", "text": "Kill 2 AI enemies with grenades, then extract.", "kind": "kill", "target": "ai", "tag": "grenade", "count": 2, "reward": 6000},
	"d_snipers": {"trader": "daily", "tier": 1, "name": "Look Up", "text": "Kill 2 snipers, then extract.", "kind": "kill", "target": "sniper", "count": 2, "reward": 6000},
	"d_crowd": {"trader": "daily", "tier": 1, "name": "Busy Day", "text": "Kill 12 AI enemies, then extract.", "kind": "kill", "target": "ai", "count": 12, "reward": 6000},
	"d_out_four": {"trader": "daily", "tier": 1, "name": "Four for Four", "text": "Extract 4 times.", "kind": "extract", "count": 4, "reward": 6000},
	"d_loot_mid": {"trader": "daily", "tier": 1, "name": "Heavy Bag", "text": "Extract with $35,000 more than you brought in.", "kind": "extract", "min_value": 35000, "count": 1, "reward": 6000},
	"d_town_hall": {"trader": "daily", "tier": 1, "name": "City Business", "text": "Search something in the town hall on Frontlines, then extract.", "kind": "visit", "place": "TownHall", "count": 1, "reward": 6000},
	"d_customs": {"trader": "daily", "tier": 1, "name": "Nothing to Declare", "text": "Search something in the ship's bridge on Riptide, then extract.", "kind": "visit", "place": "ShipBridge", "count": 1, "reward": 6000},
	"d_sick_bay": {"trader": "daily", "tier": 1, "name": "House Doctor", "text": "Search something in the sick bay on Riptide, then extract.", "kind": "visit", "place": "SickBay", "count": 1, "reward": 6000},
	"d_lift_hill": {"trader": "daily", "tier": 1, "name": "Top of the Hill", "text": "Search something in the lift hill at the park, then extract.", "kind": "visit", "place": "LiftHill", "count": 1, "reward": 6000},
	"d_boss": {"trader": "daily", "tier": 2, "name": "Head Hunter", "text": "Kill any boss, then extract.", "kind": "kill", "target": "any_boss", "count": 1, "reward": 12000},
	"d_many_raiders": {"trader": "daily", "tier": 2, "name": "Raid the Raiders", "text": "Kill 8 Raiders, then extract.", "kind": "kill", "target": "raider", "count": 8, "reward": 12000},
	"d_slaughter": {"trader": "daily", "tier": 2, "name": "Clear the Map", "text": "Kill 25 AI enemies, then extract.", "kind": "kill", "target": "ai", "count": 25, "reward": 12000},
	"d_loot_big": {"trader": "daily", "tier": 2, "name": "Jackpot", "text": "Extract with $60,000 more than you brought in.", "kind": "extract", "min_value": 60000, "count": 1, "reward": 12000},
	"d_far_many": {"trader": "daily", "tier": 2, "name": "Patience", "text": "Kill 5 AI enemies from 75 m or farther, then extract.", "kind": "kill", "target": "ai", "tag": "far", "count": 5, "reward": 12000},
	"d_quiet_many": {"trader": "daily", "tier": 2, "name": "Ghost", "text": "Kill 10 AI enemies with a suppressor on your gun, then extract.", "kind": "kill", "target": "ai", "tag": "quiet", "count": 10, "reward": 12000},
	"d_snipers_many": {"trader": "daily", "tier": 2, "name": "Counter Sniper", "text": "Kill 4 snipers, then extract.", "kind": "kill", "target": "sniper", "count": 4, "reward": 12000},
	"d_lab": {"trader": "daily", "tier": 2, "name": "Into the Lab", "text": "Search something in the lab on Riptide, then extract.", "kind": "visit", "place": "LabWing", "count": 1, "reward": 12000},
}
const BOSSES: Array[String] = ["boss", "boss_raijin", "boss_ace", "boss_orbit", "boss_volt"]

## The day this raid started: its kills count for that day's quests, even if it ends after midnight.
static var raid_day := 0
## Tests switch the dailies off: which three are up depends on the date.
static var daily_on := true

## How far out a "far" kill is, in metres.
const FAR_KILL := 75.0
## How high (m) the top of the Drop Tower starts.
const TOWER_TOP := 35.0

## This raid's kills, [[target, weapon, tags], ...]: they only count if you extract.
static var raid_kills: Array = []
## This raid's places ("place:Pharmacy") you searched something in: they count if you extract.
static var raid_marks: Array = []
## The map this raid is on (RaidMap.MAPS' index, -1 = not one of them).
static var raid_map := -1
## Quests finished by the last raid, for the hideout to announce.
static var just_finished: Array[String] = []


## Quest ids for a trader's level, in list order (level 0: the trader's jobs, without the inside jobs).
static func for_level(trader: String, level: int) -> Array[String]:
	var out: Array[String] = []
	for id: String in LIST:
		if LIST[id]["trader"] == trader and int(LIST[id]["level"]) == level and not is_inside_job(id):
			out.append(id)
	return out


static func is_inside_job(id: String) -> bool:
	return LIST.has(id) and LIST[id].has("spots")


## A map's inside jobs, in order.
static func inside_jobs_of(map: int) -> Array[String]:
	var out: Array[String] = []
	for id: String in LIST:
		if is_inside_job(id) and int(LIST[id]["map"]) == map:
			out.append(id)
	return out


## A trader's inside jobs, in order.
static func inside_jobs_from(trader: String) -> Array[String]:
	var out: Array[String] = []
	for id: String in LIST:
		if is_inside_job(id) and LIST[id]["trader"] == trader:
			out.append(id)
	return out


## The inside job you can do on `map` now ("" when they're all done).
static func current_inside_job(map: int, done: Array = Profile.quests_done) -> String:
	for id in inside_jobs_of(map):
		if not done.has(id):
			return id
	return ""


## Every map's open inside job. (No RaidMap here: net.gd loads this script, and that one pulls in the enemies'. ONLINE.md)
static func open_inside_jobs() -> Array[String]:
	var out: Array[String] = []
	for id: String in LIST:
		if is_inside_job(id) and current_inside_job(int(LIST[id]["map"])) == id:
			out.append(id)
	return out


## The quests that can move in this raid: the open ones, without the inside jobs on other maps.
static func open_here() -> Array[String]:
	return open_quests().filter(func(id: String) -> bool: return not is_inside_job(id) or int(LIST[id]["map"]) == raid_map)


## Of finished quests, the inside jobs: an expedition keeps these.
static func inside_jobs_in(done: Variant) -> Array:
	return done.filter(func(id: Variant) -> bool: return id is String and is_inside_job(id)) if done is Array else []


static func is_job(id: String) -> bool:
	return int(LIST[id]["level"]) == 0


## A trader's job you can do now: the first one in the list not done yet ("" when they're all done).
static func current_job(trader: String, done: Array = Profile.quests_done) -> String:
	for id in for_level(trader, 0):
		if not done.has(id):
			return id
	return ""


## Whether a quest is open, for a trader at level `level` with `done` finished (also used on the server's profiles).
static func is_open(id: String, level: int, done: Array) -> bool:
	if done.has(id):
		return false
	if is_inside_job(id):
		return current_inside_job(int(LIST[id]["map"]), done) == id
	if is_job(id):
		return current_job(LIST[id]["trader"], done) == id
	return int(LIST[id]["level"]) == level + 1


## A trader's open quests: those for their next level, their current job, then their open inside jobs.
static func open_for(trader: String) -> Array[String]:
	var out: Array[String] = []
	for id in for_level(trader, Profile.trader_level(trader) + 1):
		if not Profile.quests_done.has(id):
			out.append(id)
	var job := current_job(trader)
	if job != "":
		out.append(job)
	out.append_array(open_inside_jobs().filter(func(id: String) -> bool: return LIST[id]["trader"] == trader))
	return out


## The quests you can work on now: each trader's for their next level, their current job and their open inside jobs.
static func open_quests() -> Array[String]:
	var out: Array[String] = []
	for trader: String in Traders.LIST:
		out.append_array(open_for(trader))
	return out


## An open hand-in quest takes this item, so whether it was found in raid matters (0.17.2, owner: otherwise the mark
## is ignored and it stacks with everything).
static func wants(item_id: String) -> bool:
	for id in open_quests():
		if LIST[id]["kind"] == "hand_in" and _matches(LIST[id]["item"], item_id):
			return true
	return false


static func progress(id: String) -> int:
	if DAILY.has(id):
		return int(daily_state(Profile.daily, today())["progress"].get(id, 0))
	return int(Profile.quest_progress.get(id, 0))


## Today, as a count of days (UTC, the same everywhere).
static func today() -> int:
	return int(Time.get_unix_time_from_system() / 86400.0)


## Hours until the next daily quests, rounded up.
static func hours_left() -> int:
	return ceili(24.0 - fmod(Time.get_unix_time_from_system(), 86400.0) / 3600.0)


## The quests of `day`: [easy, medium, hard].
static func daily_of(day: int) -> Array[String]:
	var out: Array[String] = []
	if not daily_on:
		return out
	for tier in 3:
		var pool: Array[String] = []
		for id: String in DAILY:
			if int(DAILY[id]["tier"]) == tier:
				pool.append(id)
		# Shuffled anew each time the pool has been through; its first never repeats the last one's last.
		@warning_ignore("integer_division")
		var cycle := day / pool.size()
		var order := _shuffled(pool, tier, cycle)
		if order[0] == _shuffled(pool, tier, cycle - 1)[-1]:
			order[0] = order[1]
			order[1] = _shuffled(pool, tier, cycle - 1)[-1]
		out.append(order[day % pool.size()])
	return out


static func _shuffled(pool: Array[String], tier: int, cycle: int) -> Array[String]:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("daily%d-%d" % [tier, cycle])
	var out := pool.duplicate()
	for i in range(out.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var swap: String = out[i]
		out[i] = out[j]
		out[j] = swap
	return out


## A saved daily state, safe to use: {day, progress: {id: count}, done: [ids]}. Another day's starts over.
static func daily_state(data: Variant, day: int) -> Dictionary:
	var out := {"day": day, "progress": {}, "done": []}
	if not data is Dictionary or not (data.get("day") is int or data.get("day") is float) or int(data["day"]) != day:
		return out
	for id in daily_of(day):
		var had: Variant = data["progress"].get(id, 0) if data.get("progress") is Dictionary else 0
		if had is int or had is float:
			out["progress"][id] = clampi(int(had), 0, int(DAILY[id]["count"]))
		if data.get("done") is Array and data["done"].has(id):
			out["done"].append(id)
	return out


## An extract moves the day's quests in `state` (daily_state). Returns [money earned, ids just finished].
static func daily_extracted(state: Dictionary, kills: Array, marks: Array, loot_value: int, at: String) -> Array:
	var money := 0
	var finished: Array[String] = []
	for id in daily_of(int(state["day"])):
		if state["done"].has(id):
			continue
		var count := int(DAILY[id]["count"])
		state["progress"][id] = mini(int(state["progress"].get(id, 0)) + gain(DAILY[id], kills, marks, loot_value, at), count)
		if state["progress"][id] >= count:
			state["done"].append(id)
			finished.append(id)
			money += int(DAILY[id]["reward"])
	return [money, finished]


static func daily_done(id: String) -> bool:
	return daily_state(Profile.daily, today())["done"].has(id)


## A quest by its id, a trader's or a daily one.
static func entry(id: String) -> Dictionary:
	return DAILY[id] if DAILY.has(id) else LIST[id]


## A new raid: forget the last one's kills and places.
static func raid_started(map := -1) -> void:
	raid_map = map
	raid_day = today()
	raid_kills = []
	raid_marks = []


## You killed an AI (`target` = its scene name) with `weapon` (item id, "" if unknown). `tags`: "quiet", "far",
## "grenade".
static func record_kill(target: String, weapon: String, tags: Array = []) -> void:
	raid_kills.append([target, weapon, tags])


## The tags for a kill: from `shooter` at `from` to the victim at `to`, `quiet` when a suppressor was on.
static func kill_tags(from: Vector3, to: Vector3, quiet: bool) -> Array:
	var tags := []
	if quiet:
		tags.append("quiet")
	if from.distance_to(to) >= FAR_KILL:
		tags.append("far")
	return tags


## What searching this container counts as: ["place:Pharmacy"], and "place:BankVault" for a locked one in the bank.
static func marks_of(box: Node) -> Array:
	var place := String(box.get_meta("place", "")) if box != null else ""
	if place == "":
		return []
	var out := ["place:" + place]
	if place == "Bank" and box.get_meta("locked", false):
		out.append("place:BankVault")
	if place == "Bunker" and box is Node3D and (box as Node3D).position.y > TOWER_TOP:   # (the park's)
		out.append("place:TowerTop")
	return out


## You searched (or opened) a container this raid.
static func searched(box: Node) -> void:
	for mark: String in marks_of(box):
		if not raid_marks.has(mark):
			raid_marks.append(mark)


## Riptide's own AI (0.35.34) counts as what it stands in for: a Deckhand is a scav, an Exion Trooper a Raider.
## So do the bosses' own guards and troopers on Riptide and at the park (0.41.39: they counted as nothing).
const KILL_AS := {"deckhand": "scav", "trooper": "raider", "guard_riptide": "raider", "troop_volt": "raider", "guard_volt": "raider",
	"spotter_volt": "sniper"}


## Whether a kill [target, weapon, tags] counts for a kill quest.
static func kill_counts(quest: Dictionary, kill: Array) -> bool:
	var tags: Array = kill[2] if kill.size() > 2 and kill[2] is Array else []
	var target_ok: bool = not quest.has("target") or kill[0] == quest["target"] or KILL_AS.get(kill[0], "") == quest["target"] \
		or (quest["target"] == "any_boss" and BOSSES.has(kill[0])) or (quest["target"] == "ai" and str(kill[0]) != "player" and str(kill[0]) != "")
	if quest.has("ammo") and (str(kill[1]) == "" or tags.has("grenade") or ItemDB.item(str(kill[1])).get("ammo", "") != quest["ammo"]):
		return false
	return target_ok and (not quest.has("weapon") or kill[1] == quest["weapon"]) \
		and (not quest.has("tag") or tags.has(quest["tag"]))


## Whether extract `at` is the one a quest asks for, and whether `marks` has its place.
static func _is_at(quest: Dictionary, at: String) -> bool:
	return not quest.has("at") or (quest["at"].has(at) if quest["at"] is Array else quest["at"] == at)


static func _was_in(quest: Dictionary, marks: Array) -> bool:
	var places: Array = quest["place"] if quest["place"] is Array else [quest["place"]]
	return places.any(func(place: String) -> bool: return marks.has("place:" + place))


## What an extract adds to a quest: `kills` and `marks` from the raid, `loot_value` gained (what came out less what went in), at extract `at`
## on `map` (-1: not known, any counts).
static func gain(quest: Dictionary, kills: Array, marks: Array, loot_value: int, at: String, map := -1) -> int:
	if quest.has("map") and map >= 0 and int(quest["map"]) != map:
		return 0
	match quest["kind"]:
		"kill":
			return kills.filter(func(kill: Variant) -> bool: return kill is Array and kill.size() >= 2 and kill_counts(quest, kill)).size()
		"extract":
			return 1 if loot_value >= int(quest.get("min_value", 0)) and _is_at(quest, at) else 0
		"visit":
			return 1 if _was_in(quest, marks) else 0
		"streak":
			return 1
	return 0


## What this raid adds to a quest once you get out (for the quest tracker, 0.17.1): its kills and places that count,
## or 1 for an extract quest without a loot target or extract, or a streak.
static func this_raid(id: String) -> int:
	var quest := entry(id)
	if quest["kind"] == "extract" and (quest.has("min_value") or quest.has("at")):
		return 0
	return gain(quest, raid_kills, raid_marks, 0, "", raid_map)


## The raid is over. Extracted (at `at`, the extract's node name): its kills, places and the extract count toward
## open quests, and the trophies (`map`, RaidMap.MAPS' index). Not: streaks start again.
static func raid_ended(extracted: bool, loot_value: int, at := "", map := -1) -> void:
	just_finished = []
	if not extracted:
		for id in open_quests():
			if LIST[id]["kind"] == "streak":
				Profile.quest_progress.erase(id)
		raid_kills = []
		raid_marks = []
		return
	var open := open_quests()
	for id: String in LIST:
		# (an inside job done in this raid opens the next one, which counts too if you've been there)
		if not (is_open(id, 0, Profile.quests_done) if is_inside_job(id) else open.has(id)):
			continue
		var gained := gain(LIST[id], raid_kills, raid_marks, loot_value, at, map)
		if gained > 0:
			_advance(id, gained)
	Profile.daily = daily_state(Profile.daily, raid_day)
	var daily := daily_extracted(Profile.daily, raid_kills, raid_marks, loot_value, at)
	Profile.money += daily[0]
	just_finished.append_array(daily[1])
	TrophyList.count_raid(Profile.stats, raid_kills, map, (daily[1] as Array).size())
	raid_kills = []
	raid_marks = []


## What a quest pays: "$6,000", "$4,000 + 4x Scope", "2 Medkits".
static func reward_text(id: String) -> String:
	var parts: Array[String] = []
	var quest := entry(id)
	if int(quest["reward"]) > 0:
		parts.append(ItemDB.money(int(quest["reward"])))
	for item: Array in quest.get("items", []):
		parts.append(ItemDB.display_name(item[0]) if int(item[1]) == 1 else "%d x %s" % [int(item[1]), ItemDB.display_name(item[0])])
	return " + ".join(parts)


## Finished quests whose items haven't gone in the stash yet.
static func rewards_waiting() -> Array[String]:
	var out: Array[String] = []
	for id in Profile.quests_done:
		if LIST.has(id) and not LIST[id].get("items", []).is_empty() and not Profile.rewards_taken.has(id):
			out.append(id)
	return out


## Puts waiting reward items in `stash` (all of a quest's or none). Returns [quests given, quests still waiting].
static func give_rewards(stash: GridInventory) -> Array:
	var given: Array[String] = []
	var waiting: Array[String] = []
	for id in rewards_waiting():
		# (checked on a copy first, each item in a spot of its own, so a quest's items go in all together)
		var trial := GridInventory.new("Trial", stash.width, stash.height)
		trial.stacks = stash.stacks.duplicate()
		var fits := true
		for item: Array in LIST[id]["items"]:
			for i in int(item[1]):
				var spot := trial.find_spot(item[0])
				if spot.is_empty():
					fits = false
					break
				trial.stacks.append(ItemStack.new(item[0], 1, spot[0], spot[1], spot[2]))
		if not fits:
			waiting.append(id)
			continue
		for item: Array in LIST[id]["items"]:
			stash.add(item[0], int(item[1]))
		Profile.rewards_taken.append(id)
		given.append(id)
	return [given, waiting]


## Items that count for a hand-in quest: found in raid and matching, from these grids.
static func hand_in_stacks(id: String, grids: Array) -> Array[ItemStack]:
	var out: Array[ItemStack] = []
	var item: String = LIST[id].get("item", "")
	for grid: GridInventory in grids:
		for stack in grid.stacks:
			if stack.found and _matches(item, stack.id):
				out.append(stack)
	return out


static func hand_in_count(id: String, grids: Array) -> int:
	var total := 0
	for stack in hand_in_stacks(id, grids):
		total += stack.count
	return total


## Hands in what's still needed (or what you have of it) from `grids`. Returns how many were handed in.
static func hand_in(id: String, grids: Array) -> int:
	var picks := []
	for grid: GridInventory in grids:
		for stack: ItemStack in hand_in_stacks(id, [grid]):
			picks.append([grid, stack, stack.count])
	return hand_in_picked(id, picks)


## What's still needed for a hand-in quest.
static func needed(id: String) -> int:
	return int(LIST[id]["count"]) - progress(id)


## Hands in the picked items ([[grid, stack, how many], ...]; 0.16.14, the hand-in window), up to what's still
## needed. Part of a quest can be handed in and the rest later. Returns how many were handed in.
static func hand_in_picked(id: String, picks: Array) -> int:
	if not open_quests().has(id) or LIST[id]["kind"] != "hand_in":
		return 0
	var need := needed(id)
	var given := 0
	for pick: Array in picks:
		var grid: GridInventory = pick[0]
		var stack: ItemStack = pick[1]
		if given >= need or not stack.found or not _matches(LIST[id]["item"], stack.id) or not grid.stacks.has(stack):
			continue
		var take := mini(mini(int(pick[2]), stack.count), need - given)
		if take <= 0:
			continue
		stack.count -= take
		given += take
		if stack.count <= 0:
			grid.remove(stack)
		else:
			grid.changed.emit()
	if given > 0:
		_advance(id, given)
	return given


static func _matches(item: String, id: String) -> bool:
	if item.begins_with("kind:"):
		return ItemDB.kind(id) in item.trim_prefix("kind:").split(",")
	return item == id


static func _advance(id: String, amount: int) -> void:
	var count := int(LIST[id]["count"])
	var now := mini(progress(id) + amount, count)
	Profile.quest_progress[id] = now
	if now >= count and not Profile.quests_done.has(id):
		Profile.quests_done.append(id)
		Profile.money += int(LIST[id]["reward"])
		just_finished.append(id)
