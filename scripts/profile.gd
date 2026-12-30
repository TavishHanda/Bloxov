class_name Profile
extends RefCounted
## The persistent player profile: money, stash, the loadout you take into raids, and stats.
## Saved as JSON in user://profile.json (browser storage on web). On web it's also copied to localStorage, see
## save_profile.
## Static so both the hideout and the raid scene see the same data.
##
## SAVE SAFETY RULE (0.40.16): a player's save is never thrown away because the game updated. Whenever the saved
## shape changes in a way `_apply` can't absorb with defaults: raise VERSION by one and add `_migrate_N_to_N1` to
## `_migrations()` (key = the version it upgrades FROM). `migrate` runs them one step at a time, oldest first, so a
## very old save walks through every step. Only a save that is from a NEWER version than this build, or whose
## migration fails (returns {}), is copied to BAD_PATH and replaced by a fresh profile. Never
## edit a released migration. OnlineProfile (the PvP profile) follows the same rule with its own list.

const PATH := "user://profile.json"
const NEW_PATH := PATH + ".new"   # (a save being written, see _write)
const VERSION := 1
## A new stash's size (0.16.0, Economy update: it was 8 x 30; older saves keep the size they had).
const STASH_SIZE := Vector2i(8, 20)
## Stash upgrades (0.16.0, owner: a real stash size, bigger ones bought with money): rows at each level, and what
## each upgrade costs. Level 1 is the new stash.
const STASH_ROWS: Array[int] = [20, 30, 40, 50]
const STASH_UPGRADE_COST: Array[int] = [0, 50000, 120000, 250000]
## Only a brand new profile gets it: a save always keeps its own money.
## (0.16.1: x5 with the price pass; was $3,000. 0.17.5, owner: $50,000, was $15,000. 0.25.6, owner: $65,000 with
## trader prices up 30%.)
const START_MONEY := 65000
## The last three lines are the trophies' counters (0.41.47, TrophyList.STATS).
const DEFAULT_STATS := {"raids": 0, "extracts": 0, "deaths": 0, "earned": 0,
	"k_bon": 0, "k_volt": 0, "k_raijin": 0, "k_ace": 0, "k_orbit": 0, "k_bloxov": 0,
	"x_frontlines": 0, "x_riptide": 0, "x_park": 0, "dailies": 0,
	"best_guns": 0, "best_supplies": 0, "best_meds": 0, "best_jobs": 0, "best_bench": 0}
## The starter kit gift (0.41.67, owner: the players who had just started should get the new kit too). A PvE save from
## before it gets the kit once, in the stash, if it is still early: at most this many raids and no expedition. Saves
## don't record when they were started, so raids stand in for "new". Every save written since carries GIFT_KEY, so
## it can't be given twice.
const GIFT_MAX_RAIDS := 10
const GIFT_KEY := "starter_kit"
## Where an unreadable save is copied before the profile is reset, so it isn't silently lost.
const BAD_PATH := "user://profile.bad.json"
## The localStorage key of the web copy of the save.
const WEB_KEY := "bloxov_profile"

static var money := START_MONEY
static var stash: GridInventory = GridInventory.new("Stash", STASH_SIZE.x, STASH_SIZE.y)
## Serialized Inventory (see capture_inventory). Empty = use the starting kit.
static var loadout: Dictionary = {}
static var stats: Dictionary = DEFAULT_STATS.duplicate()
## Money spent with each trader (Traders.LIST id -> dollars); it sets their level.
static var trader_spent: Dictionary = {}
## The raid count (stats "raids") when you last took the free kit; one free kit per raid (0.16.4, owner: taking it
## and selling it over and over was infinite money). -1 = never taken.
static var free_kit_raid := -1
## Trader quests (0.16.13, see Quests): finished quest ids, and progress (quest id -> count) on the rest.
static var quests_done: Array[String] = []
static var quest_progress: Dictionary = {}
## Today's daily quests (0.41.39): Quests.daily_state.
static var daily: Dictionary = {}
## Finished quests whose reward items went in the stash (0.31.15, jobs): they wait until there's room.
static var rewards_taken: Array[String] = []
## Each trader's level (Traders.LIST id -> level; missing = 1). It goes up when you press LEVEL UP at the trader once
## the level's quests are done and its money spent (0.17.1, owner: a level-up button).
static var trader_levels: Dictionary = {}
## The workbench (0.32.0, see Crafting): its level, and recipe id -> times crafted (the server checks PvP crafts with it).
static var bench_level := 1
static var crafted: Dictionary = {}
## Expeditions (0.38.0, see Expedition): the truck's parts built so far, and how many trips this stash has made.
static var truck: Array[String] = []
## The materials locker (0.38.7, see MaterialLocker): bought once, holds crafting materials outside the stash.
static var locker := MaterialLocker.new()
static var expeditions := 0
## Saved loadouts (0.21.2, owner): [{"name", "kit"}, ...], see Loadouts.
static var loadout_presets: Array = []
## The playable characters (0.37.0, see Characters): which is picked, which are unlocked, each one's XP and points.
## Per stash (PvE and PvP keep their own).
static var characters: Dictionary = Characters.fresh()
## Your character's look (0.21.6, the wardrobe): {part: option}, see Operators.
static var look: Dictionary = Operators.clean({})
## Your corner of the hideout (lively hideout): spot -> picked option, see Decor. Account-wide like the look.
static var decor: Dictionary = {}
## The new-player tutorial (0.24.0, see Tutorial): {"step": hideout walk step (TUTORIAL_DONE = finished or skipped),
## "tips": tips on (Tips), "seen": the ones that are over, "shown": tip -> times it came up, "unsettled": _settle_tips}.
## (Checked here, not in Tutorial: the Net autoload reaches this script, and Tutorial's would pull in the player's.)
const TUTORIAL_DONE := 99
static var tutorial: Dictionary = fresh_tutorial()
static var _loaded := false
## The gift went into the stash and the player hasn't been told yet (hideout_world shows the card).
static var gift_waiting := false

## Which stash the static fields hold (Stash update, 0.31): SOLO = the PvE stash on this device (the save file, as it
## always was), ONLINE = the PvP stash (from the server once accounts are live; until then a preview built by pvp_start_data,
## never saved). Look and tutorial are account-wide (owner, 2026-11-04): they stay the device's while online.
const SOLO := "solo"
const ONLINE := "online"
static var mode := SOLO
## While ONLINE: the solo profile as saved (JSON text). Saves while online write this (with today's look and
## tutorial), never the online fields; going back to SOLO loads it.
static var _solo_text := ""
## While ONLINE and signed in: sends the PvP profile (online_data) to the server after each save. Set by the
## hideout (Profile can't lean on the network code).
static var online_save := Callable()


## Every field is type-checked and falls back to its default, so a malformed save can't throw halfway
## and leave a half-loaded profile.
static func load_profile() -> void:
	if _loaded:
		return
	_loaded = true
	TabLock.start()
	var text := newer_save(newer_save(_read_file(), _web_read()), SteamBuild.cloud_read())   # (Steam Cloud, 0.39.43)
	if text == "":
		reset()
		return
	var data = JSON.parse_string(text)
	if data is Dictionary:
		data = migrate(data)
	if not data is Dictionary or data.is_empty():
		_backup_bad_save(text)
		reset()
		return
	_apply(data)
	_give_gift(data)


## The one-time starter kit gift (see GIFT_KEY): everything a new player starts with, added to the stash. The worn
## loadout is left alone (a raid waiting to be rejoined puts its own kit back over it).
static func _give_gift(data: Dictionary) -> void:
	if data.has(GIFT_KEY) or int(stats["raids"]) > GIFT_MAX_RAIDS or expeditions > 0:
		return
	var kit := starting_loadout()
	var entries: Array = starting_stash() + kit["equipment"].values() + kit["pockets"] + kit["backpack"]
	for entry: Dictionary in entries:
		var id := str(entry["id"])
		if entry.has("loaded"):
			var spot := stash.find_spot(id)
			if spot.is_empty():
				continue
			var gun := ItemStack.new(id, 1, spot[0], spot[1], spot[2])
			gun.loaded = int(entry["loaded"])
			stash.place(gun)
		else:
			stash.add(id, int(entry["count"]))
	gift_waiting = true
	save_profile()


## Version -> the function that upgrades a save of that version to the next one (takes and returns the save
## Dictionary; returns {} if it can't). Add new steps here, see the rule in the header.
static func _migrations() -> Dictionary:
	return {}


## `data` brought up to VERSION by running the migrations in order. {} if it has no valid version, is from a newer
## build, a step is missing, or a step fails.
static func migrate(data: Dictionary) -> Dictionary:
	return OnlineProfile.run_migrations(data, VERSION, _migrations())


## Fills the static fields from a profile in the saved shape (the solo save, or an online profile).
static func _apply(data: Dictionary) -> void:
	money = int(data["money"]) if _is_number(data.get("money")) else START_MONEY
	var size = data.get("stash_size")
	if size is Array and size.size() == 2 and _is_number(size[0]) and _is_number(size[1]):
		stash = GridInventory.new("Stash", int(size[0]), int(size[1]))
	else:
		stash = GridInventory.new("Stash", STASH_SIZE.x, STASH_SIZE.y)
	_read_grid(_array(data.get("stash")), stash)
	var saved_loadout = data.get("loadout")
	loadout = saved_loadout if saved_loadout is Dictionary else starting_loadout()
	stats = DEFAULT_STATS.duplicate()
	var saved_stats = data.get("stats")
	if saved_stats is Dictionary:
		for key in stats:
			if _is_number(saved_stats.get(key)):
				stats[key] = int(saved_stats[key])
	free_kit_raid = int(data["free_kit_raid"]) if _is_number(data.get("free_kit_raid")) else -1
	trader_spent = {}
	var saved_spent = data.get("trader_spent")
	if saved_spent is Dictionary:
		for key in saved_spent:
			if key is String and _is_number(saved_spent[key]):
				trader_spent[key] = int(saved_spent[key])
	quests_done = []
	for id in _array(data.get("quests_done")):
		if id is String and Quests.LIST.has(id) and not quests_done.has(id):
			quests_done.append(id)
	rewards_taken = []
	for id in _array(data.get("rewards_taken")):
		if id is String and quests_done.has(id) and not rewards_taken.has(id):
			rewards_taken.append(id)
	daily = Quests.daily_state(data.get("daily"), int(data["daily"]["day"]) if data.get("daily") is Dictionary and _is_number(data["daily"].get("day")) else Quests.today())
	quest_progress = {}
	var saved_progress = data.get("quest_progress")
	if saved_progress is Dictionary:
		for key in saved_progress:
			if key is String and Quests.LIST.has(key) and _is_number(saved_progress[key]):
				quest_progress[key] = clampi(int(saved_progress[key]), 0, int(Quests.LIST[key]["count"]))
	trader_levels = {}
	var saved_levels = data.get("trader_levels")
	for trader: String in Traders.LIST:
		if saved_levels is Dictionary:
			if _is_number(saved_levels.get(trader)):
				trader_levels[trader] = clampi(int(saved_levels[trader]), 1, trader_level_reached(trader))
		else:
			# A save from before the button: keep the levels it had reached.
			trader_levels[trader] = trader_level_reached(trader)
	bench_level = Crafting.bench_of(data)
	crafted = Crafting.crafted_of(data)
	truck = Expedition.truck_of(data)
	locker = MaterialLocker.from_data(data.get("locker"))
	expeditions = Expedition.trips_of(data)
	loadout_presets = []
	for entry in _array(data.get("presets")):
		var preset := Loadouts.clean(entry)
		if not preset.is_empty() and loadout_presets.size() < Loadouts.MAX:
			loadout_presets.append(preset)
	characters = Characters.clean(data.get("characters"))
	look = Operators.clean(data.get("look"))
	decor = Decor.clean(data.get("decor"))
	# (a save from before the tutorial: anyone who has played already skips it, owner)
	tutorial = clean_tutorial(data.get("tutorial"), not has_played())
	_settle_tips(UNSETTLED_BOTH, UNSETTLED_ONLINE)


## A new profile's tutorial: not started, tips on.
static func fresh_tutorial() -> Dictionary:
	return {"step": 0, "tips": true, "seen": [], "shown": {}}


## Who gets the tips (Tips): until they grew from 11 to a whole set, every save had them on unless they were switched
## off, and once those 11 had shown that meant nothing. So the first time such a save is loaded, and the first time its
## PvP stash is, someone with more than TIPS_MAX_RAIDS raids has them switched off. Anyone newer keeps them, off stays
## off, and from then on only the switch decides.
const TIPS_MAX_RAIDS := 10
const UNSETTLED_BOTH := 2
const UNSETTLED_ONLINE := 1


## If the save is still waiting to be settled at `stage` (its raids are the ones in `stats` now), does that, and leaves
## `next` still to do (0 = nothing).
static func _settle_tips(stage: int, next: int) -> void:
	var waiting := int(tutorial.get("unsettled", 0))
	if waiting != stage:
		return
	if int(stats["raids"]) > TIPS_MAX_RAIDS:
		tutorial["tips"] = false
		next = 0
	if next == 0:
		tutorial.erase("unsettled")
	else:
		tutorial["unsettled"] = next


## A saved tutorial, checked. Missing (a save from before 0.24.0): `new_player` says whether to give it.
static func clean_tutorial(saved, new_player: bool) -> Dictionary:
	if not saved is Dictionary:
		return fresh_tutorial() if new_player else {"step": TUTORIAL_DONE, "tips": false, "seen": [], "shown": {}}
	var step = saved.get("step")
	var seen: Array = []
	for id in _array(saved.get("seen")):
		if id is String and not seen.has(id):
			seen.append(id)
	var out := {"step": clampi(int(step), 0, TUTORIAL_DONE) if _is_number(step) else TUTORIAL_DONE,
		"tips": saved.get("tips") == true, "seen": seen, "shown": {}}
	if saved.get("shown") is Dictionary:
		for id in saved["shown"]:
			if id is String and _is_number(saved["shown"][id]):
				out["shown"][id] = maxi(int(saved["shown"][id]), 0)
		if _is_number(saved.get("unsettled")):
			out["unsettled"] = int(saved["unsettled"])
	else:
		out["unsettled"] = UNSETTLED_BOTH   # (saved before there was a count: _settle_tips)
	return out


## Any sign of having played: a raid, money earned or spent, something in the stash, a quest or a trader level.
static func has_played() -> bool:
	return int(stats["raids"]) > 0 or money != START_MONEY or not stash.stacks.is_empty() or not trader_spent.is_empty() \
		or not quests_done.is_empty() or not quest_progress.is_empty()


## A trader's level: what you've levelled them up to.
static func trader_level(trader: String) -> int:
	return clampi(int(trader_levels.get(trader, 1)), 1, Traders.max_level(trader))


## The highest level a trader's quests done and money spent allow (Traders.level).
static func trader_level_reached(trader: String) -> int:
	return Traders.level(trader, int(trader_spent.get(trader, 0)), quests_done)


## The next level's quests are done and its money spent: LEVEL UP can be pressed.
static func can_level_up(trader: String) -> bool:
	return trader_level_reached(trader) > trader_level(trader)


## Levels a trader up by one (LEVEL UP). False if they can't yet.
static func level_up(trader: String) -> bool:
	if not can_level_up(trader):
		return false
	trader_levels[trader] = trader_level(trader) + 1
	return true


## The stash's upgrade level (1-based): the biggest STASH_ROWS size it has reached.
static func stash_level() -> int:
	var reached := 1
	for i in STASH_ROWS.size():
		if stash.height >= STASH_ROWS[i]:
			reached = i + 1
	return reached


## What the next stash upgrade costs, or 0 when it's as big as it gets.
static func next_stash_cost() -> int:
	var lv := stash_level()
	return STASH_UPGRADE_COST[lv] if lv < STASH_ROWS.size() else 0


static func _read_file() -> String:
	# (Windows takes the old save away just before the new one gets its name: a crash right then leaves only NEW_PATH)
	var file := FileAccess.open(PATH if FileAccess.file_exists(PATH) else NEW_PATH, FileAccess.READ)
	if file == null:
		return ""
	var text := file.get_as_text()
	file.close()
	return text


## Of two saves (JSON text, "" = none), the one written last (by its saved_at stamp; the file wins a tie and
## when neither has a stamp).
static func newer_save(file_text: String, web_text: String) -> String:
	if web_text == "":
		return file_text
	if file_text == "":
		return web_text
	var stamp := func(text: String) -> float:
		var data = JSON.parse_string(text)
		return float(data["saved_at"]) if data is Dictionary and _is_number(data.get("saved_at")) else -1.0
	return web_text if stamp.call(web_text) > stamp.call(file_text) else file_text


static func _backup_bad_save(text: String) -> void:
	var file := FileAccess.open(BAD_PATH, FileAccess.WRITE)
	if file != null:
		file.store_string(text)


## JSON numbers come back as floats; ints are accepted too for data built in code.
static func _is_number(value) -> bool:
	return value is float or value is int


static func _array(value) -> Array:
	return value if value is Array else []


## A brand new profile: starting money, the starting stash and loadout.
static func reset() -> void:
	_loaded = true
	mode = SOLO
	_solo_text = ""
	money = START_MONEY
	stash = GridInventory.new("Stash", STASH_SIZE.x, STASH_SIZE.y)
	_read_grid(starting_stash(), stash)
	loadout = starting_loadout()
	stats = DEFAULT_STATS.duplicate()
	trader_spent = {}
	free_kit_raid = -1
	quests_done = []
	quest_progress = {}
	daily = {}
	rewards_taken = []
	trader_levels = {}
	bench_level = 1
	crafted = {}
	truck = []
	locker = MaterialLocker.new()
	expeditions = 0
	loadout_presets = []
	characters = Characters.fresh()
	look = Operators.clean({})
	decor = {}
	tutorial = fresh_tutorial()


static func save_profile() -> void:
	# A second browser tab never saves (TabLock): its copy of the profile is out of date.
	if not TabLock.owns():
		return
	if mode == ONLINE:
		# The online stash is never written here (the server owns it); only the solo save's shared parts change.
		_solo_text = solo_save_text()
		_write(_solo_text)
		if online_save.is_valid():
			online_save.call(online_data())
		return
	_write(save_text())


## The solo profile's save (JSON text), whichever stash is showing: a backup file is always the PvE stash (Stash
## update plan §9.4). While online it is the solo save with today's look and tutorial.
static func solo_save_text() -> String:
	if mode == SOLO:
		return save_text()
	var data = JSON.parse_string(_solo_text)
	if not data is Dictionary:
		return _solo_text
	data["look"] = look
	data["decor"] = decor
	data["tutorial"] = tutorial
	data["saved_at"] = Time.get_unix_time_from_system()
	return JSON.stringify(data)


## Shows the PvP stash: `data` is an online profile in the saved shape. The solo profile is saved first and kept
## aside; look and tutorial stay the device's.
static func use_online(data: Dictionary) -> void:
	load_profile()
	if mode == SOLO:
		_solo_text = save_text()
		save_profile()
	var keep_look := look
	var keep_decor := decor
	var keep_tutorial := tutorial
	mode = ONLINE
	_apply(data)
	look = keep_look
	decor = keep_decor
	tutorial = keep_tutorial
	_settle_tips(UNSETTLED_ONLINE, 0)


## Back to the PvE stash: the solo profile as it was saved, with today's look and tutorial.
static func use_solo() -> void:
	if mode == SOLO:
		return
	var text := solo_save_text()
	mode = SOLO
	_solo_text = ""
	var data = JSON.parse_string(text)
	if data is Dictionary:
		_apply(data)
	else:
		reset()


## The profile as saved (JSON text): what save_profile writes, and what a backup file carries (SaveBackup).
static func save_text() -> String:
	var data := online_data()
	data["look"] = look
	data["decor"] = decor
	data["tutorial"] = tutorial
	data["saved_at"] = Time.get_unix_time_from_system()
	data[GIFT_KEY] = true
	return JSON.stringify(data)


## The profile without the account-wide parts (look, tutorial): what the server keeps as the PvP stash.
static func online_data() -> Dictionary:
	return {
		"version": VERSION,
		"money": money,
		"stash_size": [stash.width, stash.height],
		"stash": _write_grid(stash),
		"loadout": loadout,
		"stats": stats,
		"trader_spent": trader_spent,
		"free_kit_raid": free_kit_raid,
		"quests_done": quests_done,
		"quest_progress": quest_progress, "daily": daily,
		"rewards_taken": rewards_taken,
		"trader_levels": trader_levels,
		"presets": loadout_presets,
		"bench_level": bench_level,
		"crafted": crafted,
		"truck": truck,
		"locker": locker.to_data(),
		"expeditions": expeditions,
		"characters": characters,
	}


## Builds a truck part from the stash and money (Expedition). Returns the error ("" = built, and saved).
static func build_truck_part(part: String) -> String:
	var why := Expedition.build(stash, money, truck, part, locker)
	if why != "":
		return why
	money -= int(Expedition.PARTS[part]["money"])
	save_profile()
	return ""


## Solo: leave on an expedition. The PvE stash starts over (Expedition.wiped) with the stats record, look, decor and
## tutorial kept. False if the truck isn't ready. (PvP goes through the server: Network.main.leave_expedition.)
static func leave_solo() -> bool:
	if mode != SOLO:
		return false
	var fresh := JSON.parse_string(JSON.stringify(_fresh_data())) as Dictionary
	var data := Expedition.wiped(online_data(), fresh)
	if data.is_empty():
		return false
	var keep_look := look
	var keep_decor := decor
	var keep_tutorial := tutorial
	_apply(data)
	look = keep_look
	decor = keep_decor
	tutorial = keep_tutorial
	save_profile()
	return true


## A brand new solo stash in the saved shape (what reset() makes).
static func _fresh_data() -> Dictionary:
	return {"version": VERSION, "money": START_MONEY, "stash_size": [STASH_SIZE.x, STASH_SIZE.y], "stash": starting_stash(),
		"loadout": starting_loadout(), "stats": DEFAULT_STATS.duplicate(), "trader_levels": {}}


## Swaps the whole profile for a saved one (JSON text, checked by SaveBackup.read first): written to both copies
## and loaded.
static func replace_with(text: String) -> void:
	_write(text)
	if mode == ONLINE:
		# A backup is the PvE stash: it replaces the solo save, never what the PvP stash shows. Look and tutorial
		# are shared, so they come from the backup straight away.
		_solo_text = text
		var data = JSON.parse_string(text)
		if data is Dictionary:
			look = Operators.clean(data.get("look"))
			decor = Decor.clean(data.get("decor"))
			tutorial = clean_tutorial(data.get("tutorial"), false)
		return
	_loaded = false
	load_profile()


static func _write(text: String) -> void:
	# Written beside the save and swapped in, so a crash or a full disk halfway never leaves half a save (0.41.85).
	var file := FileAccess.open(NEW_PATH, FileAccess.WRITE)
	if file != null:
		var whole := file.store_string(text)
		file.close()
		if whole and DirAccess.rename_absolute(ProjectSettings.globalize_path(NEW_PATH), ProjectSettings.globalize_path(PATH)) != OK:
			push_warning("Profile: couldn't swap the new save in, writing over the old one")
			file = FileAccess.open(PATH, FileAccess.WRITE)
			if file != null:
				file.store_string(text)
				file.close()
	_web_write(text)
	SteamBuild.cloud_write(text)   # (the Steam version: the PvE save follows the player to other computers)


## On web, user:// only reaches the browser's storage when the engine copies it there a frame later, and if the
## browser drops that storage connection (seen after an update mid-raid: the extract save was lost on reload) every
## later copy fails quietly. localStorage is written right away, so the save keeps a second copy there.
static func _web_write(text: String) -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("try { localStorage.setItem('%s', %s) } catch (e) {}" % [WEB_KEY, JSON.stringify(text)], true)


static func _web_read() -> String:
	if not OS.has_feature("web"):
		return ""
	var text = JavaScriptBridge.eval("(function () { try { return localStorage.getItem('%s') || '' } catch (e) { return '' } })()" % WEB_KEY, true)
	return text if text is String else ""


## The PvE start (0.41.67, owner: new players looked bare): the same kit PvP starts with (OnlineProfile.fresh: a Hound
## and a Stinger, light armor, old helmet, medium backpack), plus a medkit and spare Stinger rounds in the backpack.
static func starting_loadout() -> Dictionary:
	var kit: Dictionary = OnlineProfile.fresh()["loadout"]
	kit["backpack"] = [{"id": "medkit", "count": 1, "x": 0, "y": 0}, {"id": "pistol_ammo", "count": 30, "x": 2, "y": 0}]
	return kit


## What a new PvE stash holds: the same spares as a new PvP stash (two more of each gun, attachments, ammo, meds).
static func starting_stash() -> Array:
	return OnlineProfile.fresh()["stash"]


## The PvP stash's start (plan §4.6): OnlineProfile.fresh, in the saved shape.
static func pvp_start_data() -> Dictionary:
	return OnlineProfile.fresh()


## A raid starts with your loadout on you. Until you extract, the saved profile counts you as dead (so closing the
## tab mid-raid loses your gear). Going on the raid also frees up the next free kit (0.20.12: closing the tab mid-raid
## never reaches the raid count, so after taking the kit and losing it that way you were left with nothing and no kit).
static func raid_begun() -> void:
	loadout = death_loadout(loadout)
	free_kit_raid = -1
	save_profile()


## What's left of a loadout after dying: only the secure pocket (and hotbar bindings).
static func death_loadout(data: Dictionary) -> Dictionary:
	return {"equipment": {}, "pockets": [], "backpack": [], "secure": data.get("secure", []), "hotbar": data.get("hotbar", ["", "", ""])}


# --- Inventory <-> data ------------------------------------------------------------

static func capture_inventory(inventory: Inventory) -> Dictionary:
	var equipment := {}
	for slot in Inventory.SLOTS:
		var stack := inventory.equipped(slot)
		if stack != null:
			equipment[slot] = _write_stack(stack)
	return {
		"equipment": equipment,
		"pockets": _write_grid(inventory.pockets),
		"backpack": _write_grid(inventory.backpack) if inventory.backpack != null else [],
		"secure": _write_grid(inventory.secure),
		"hotbar": inventory.hotbar.duplicate(),
	}


## Replaces everything in `inventory` with the saved loadout.
static func apply_inventory(inventory: Inventory, data: Dictionary) -> void:
	for slot in Inventory.SLOTS:
		if inventory.equipped(slot) != null:
			if slot == "backpack" and inventory.backpack != null:
				inventory.backpack.clear()
			inventory.unequip(slot)
	inventory.clear()
	var equipment = data.get("equipment")
	if not equipment is Dictionary:
		equipment = {}
	# Backpack first, so its grid exists before its contents are read. Items that no longer exist are dropped.
	for slot in ["backpack", "primary", "secondary", "armor", "helmet"]:
		var entry = equipment.get(slot)
		if entry is Dictionary and ItemDB.ITEMS.has(str(entry.get("id", ""))):
			inventory.equip(slot, _read_stack(entry))
	inventory.set_pocket_width(Characters.pocket_width(characters))   # (KORR's Pack Rat, 0.37.0)
	_read_grid(_array(data.get("pockets")), inventory.pockets)
	if inventory.backpack != null:
		_read_grid(_array(data.get("backpack")), inventory.backpack)
	_read_grid(_array(data.get("secure")), inventory.secure)
	var hotbar := _array(data.get("hotbar"))
	for i in mini(hotbar.size(), Inventory.HOTBAR_SIZE):
		var id := str(hotbar[i])
		# Only keys 4 and 5 hold bindings (older saves had heals on 3-6: those are on key 3 now).
		inventory.hotbar[i] = id if ItemDB.ITEMS.has(id) and Inventory.BINDABLE_KEYS.has(i) and ItemDB.kind(id) != "heal" else ""
	inventory.changed.emit()


static func _write_stack(stack: ItemStack) -> Dictionary:
	var entry := {"id": stack.id, "count": stack.count, "x": stack.x, "y": stack.y}
	if stack.rotated:
		entry["r"] = true
	if stack.loaded > 0:
		entry["loaded"] = stack.loaded
	if stack.durability < ItemDB.max_durability(stack.id):
		entry["d"] = stack.durability
	if not stack.attachments.is_empty():
		entry["att"] = stack.attachments.duplicate()
	if stack.label != "":
		entry["n"] = stack.label
	if stack.free:
		entry["free"] = true
	if stack.found:
		entry["found"] = true
	if not stack.found_parts.is_empty():
		entry["fatt"] = stack.found_parts.duplicate()
	return entry


static func _read_stack(entry: Dictionary) -> ItemStack:
	var stack := ItemStack.new(str(entry["id"]), int(entry.get("count", 1)), int(entry.get("x", 0)), int(entry.get("y", 0)), bool(entry.get("r", false)))
	stack.loaded = int(entry.get("loaded", 0))
	if _is_number(entry.get("d")):
		stack.durability = clampi(int(entry["d"]), 0, ItemDB.max_durability(stack.id))
	stack.clean_attachments(entry.get("att"))
	if entry.get("n") is String and stack.id == "player_tag":
		stack.label = (entry["n"] as String).left(ItemStack.LABEL_MAX)
	stack.free = entry.get("free") == true
	stack.found = entry.get("found") == true
	stack.clean_found_parts(entry.get("fatt"))
	return stack


static func _write_grid(grid: GridInventory) -> Array:
	var list := []
	for stack in grid.stacks:
		list.append(_write_stack(stack))
	return list


## Puts saved stacks back at their saved spots. Anything that no longer exists is skipped; anything that no
## longer fits its spot moves to the first free one (keeping its loaded rounds), so a changed item size can't
## corrupt a save.
static func _read_grid(entries: Array, grid: GridInventory) -> void:
	for entry in entries:
		if not entry is Dictionary or not ItemDB.ITEMS.has(str(entry.get("id", ""))):
			continue
		var stack := _read_stack(entry)
		if grid.fits(stack.id, stack.x, stack.y, stack.rotated):
			grid.place(stack)
			continue
		var spot := grid.find_spot(stack.id)
		if spot.is_empty():
			grid.add(stack.id, stack.count, stack.marks())
		else:
			stack.x = spot[0]
			stack.y = spot[1]
			stack.rotated = spot[2]
			grid.place(stack)
