class_name SoloRaid
extends RefCounted
## Going back to a solo raid after the game closed or crashed (0.40.63, owner). While a solo raid runs, Raid writes it
## here every few seconds: where you are, your health, what you carry, the clock, and what you've changed on the map
## (searched containers and bags with what's left in them, unlocked doors, thrown switches, bosses killed). It's deleted
## the moment the raid ends (out, dead or left). The hideout finds it on the next launch and asks: REJOIN RAID, or give
## up what you carried. No time limit: the raid's clock only runs while you're in it. Ordinary enemies come in fresh.
## Desktop: user://solo_raid.dat. Web: localStorage only (written at once; user:// reaches the browser's storage late).
## The PvP version of this is the server's (Network._absent, Net.rejoin).

const PATH := "user://solo_raid.dat"
const WEB_KEY := "bloxov_solo_raid"
const VERSION := 1
## Seconds between saves.
const EVERY := 3.0

## Off in the smoke test but for its own section (its raids would leave saves behind).
static var on := true
## The raid being gone back to, from REJOIN RAID until the raid scene has put it all back. {} = an ordinary raid.
static var returning := {}


static func save(data: Dictionary) -> void:
	if not on or TabLock.state() != "owner":
		return
	data["v"] = VERSION
	var text := Marshalls.variant_to_base64(data)
	if OS.has_feature("web"):
		JavaScriptBridge.eval("try { localStorage.setItem('%s', '%s') } catch (e) {}" % [WEB_KEY, text], true)
		return
	# (written beside it and swapped in, so a crash halfway never leaves half a save)
	var file := FileAccess.open(PATH + ".new", FileAccess.WRITE)
	if file == null:
		return
	file.store_string(text)
	file.close()
	DirAccess.rename_absolute(ProjectSettings.globalize_path(PATH + ".new"), ProjectSettings.globalize_path(PATH))


## The raid waiting to be gone back to, or {} (none, or one this version can't read).
static func read() -> Dictionary:
	if not on:
		return {}
	var text := ""
	if OS.has_feature("web"):
		var web = JavaScriptBridge.eval("(function () { try { return localStorage.getItem('%s') || '' } catch (e) { return '' } })()" % WEB_KEY, true)
		text = web if web is String else ""
	elif FileAccess.file_exists(PATH):
		text = FileAccess.get_file_as_string(PATH)
	if text == "":
		return {}
	var data = Marshalls.base64_to_variant(text)
	if not data is Dictionary or not data.get("v") is int or data["v"] != VERSION or not data.get("pos") is Vector3 \
			or not (data["pos"] as Vector3).is_finite() or not OnlineProfile.loadout_ok(data.get("loadout")) \
			or not data.get("map") is String or not (data["map"] == RaidMap.scene_path or RaidMap.MAPS.any(func(m: Array) -> bool: return m[1] == data["map"])) \
			or not data.get("time_left") is float or data["time_left"] <= 0.0:
		return {}
	return data


static func clear() -> void:
	if not on:
		return
	if OS.has_feature("web"):
		JavaScriptBridge.eval("try { localStorage.removeItem('%s') } catch (e) {}" % WEB_KEY, true)
	elif FileAccess.file_exists(PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))


## Everything about `raid` as it is now.
static func capture(raid: Raid) -> Dictionary:
	var player := raid.player
	var world := raid.get_parent()
	var data := {
		"map": RaidMap.scene_path, "time_left": raid.time_left, "elapsed": maxf(raid.raid_time - raid.time_left, 0.0),
		"pos": player.global_position, "yaw": player.rotation.y, "pitch": player.head.rotation.x,
		"crouch": player.is_crouching, "health": player.health.current,
		"loadout": Profile.capture_inventory(player.inventory), "worth": raid.kit_worth(),
		"kills": Quests.raid_kills.duplicate(true), "marks": Quests.raid_marks.duplicate(), "day": Quests.raid_day,
		"extracts": raid.open_names(), "boxes": {}, "bags": [], "ground": [], "doors": [], "switches": [], "bosses_gone": [],
	}
	for node in RaidScope.nodes(raid, &"loot_containers"):
		var box := node as LootContainer
		if box == null or box.is_queued_for_deletion():
			continue
		if box.remove_when_empty:   # (a body, or something dropped)
			data["bags"].append([box.global_position, box.rotation.y, box.display_name, box.search_time, box.searched, box.net_data()])
		elif box.searched:
			data["boxes"][String(world.get_path_to(box))] = box.net_data()
	for node in RaidScope.nodes(raid, GroundItem.GROUP):
		var item := node as GroundItem
		if not item.is_queued_for_deletion():
			data["ground"].append([item.global_position, item.rotation.y, GroundItem.data_of(item.stack)])
	for node in RaidScope.nodes(raid, KeyDoor.GROUP):
		if (node as KeyDoor).is_open:
			data["doors"].append(String(world.get_path_to(node)))
	for node in world.find_children("*", "MapSwitch", true, false):
		if (node as MapSwitch).used:
			data["switches"].append((node as MapSwitch).switch_id)
	var spawner := world.get_node_or_null("EnemySpawner") as EnemySpawner
	if spawner != null:
		data["bosses_gone"] = spawner.bosses_gone.duplicate()
	return data


## Puts the map back as `data` has it (once the raid's own loot has been rolled).
static func restore_map(raid: Raid, data: Dictionary) -> void:
	var world := raid.get_parent()
	for path: String in data["boxes"]:
		var box := world.get_node_or_null(path) as LootContainer
		if box != null:
			box.load_net_data(data["boxes"][path])
			box.searched = true
	for bag: Array in data["bags"]:
		var box := LootContainer.spawn_bag(world, bag[0], bag[2], [], bag[3])
		box.rotation.y = bag[1]
		box.load_net_data(bag[5])
		box.searched = bag[4]
	for item: Array in data.get("ground", []):
		var stack := GridInventory.data_stack(item[2])
		if stack != null:
			GroundItem.lay(world, item[0], stack, item[1])
	for path: String in data["doors"]:
		var door := world.get_node_or_null(path) as KeyDoor
		if door != null:
			door.open()
	for node in world.find_children("*", "MapSwitch", true, false):
		if data["switches"].has((node as MapSwitch).switch_id):
			(node as MapSwitch).restore()
