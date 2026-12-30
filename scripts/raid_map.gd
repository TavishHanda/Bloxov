class_name RaidMap
extends Node3D
## The raid scene (main.tscn) holds everything a raid needs (player, HUD, raid rules, spawner) plus a small built-in
## test map. Real maps (0.10.0: Bloxov Frontlines) are their own scenes in `scenes/maps/`: when a raid scene is made, the
## chosen map's pieces replace the test map's (the contents of Level, Loot, Extracts, PlayerSpawns and the
## spawner's markers move in; the nodes themselves stay, so everything that points at them keeps working).
## This runs as soon as the raid scene is instantiated (before anything is ready), on players' games and on the
## server's raid copies alike, so both always use the same map.

## The map every raid uses. "" = the built-in test map (the smoke test uses that, its checks are built around it).
static var scene_path := FRONTLINES
## (0.41.68) The next raid is the tutorial's practice raid (Training), on its own little yard. Off again when it's over.
## The yard isn't in scenes/maps/: the web build downloads those late, and a new player shouldn't wait for them.
static var training := false
const TRAINING := "res://scenes/training.tscn"

const FRONTLINES := "res://scenes/maps/old_bloxov.tscn"
## The maps a raid can be on (map 2, Riptide). Solo: the hideout's MAP button. Online (0.33.8):
## the party leader picks, the server runs each raid on its map. The order is the map's number on the network:
## only add to the end. (Map 3, 0.40.2: the amusement park; "THE PARK" is a working name.)
const MAPS := [["FRONTLINES", FRONTLINES], ["RIPTIDE", "res://scenes/maps/riptide.tscn"],
		["THE PARK", "res://scenes/maps/park.tscn"]]


## The map this raid is on.
static func path() -> String:
	return TRAINING if training else scene_path


## Which of MAPS this raid is on (-1: none of them, the tests' small map).
static func map_index() -> int:
	for i in MAPS.size():
		if MAPS[i][1] == scene_path:
			return i
	return -1


## Maps with fog, and how far off anyone can see people on them (metres): players, and the AI with them (Look.add_fog).
const FOG_END := {FRONTLINES: 100.0}

## Nodes of the raid scene whose contents come from the map.
const SLOTS := ["Level", "Loot", "Extracts", "PlayerSpawns"]
## The map's enemy spawn markers (they become the EnemySpawner's children).
const ENEMY_SPAWNS := "EnemySpawns"


func _notification(what: int) -> void:
	if what == NOTIFICATION_SCENE_INSTANTIATED:
		ShaderWarm.stop()   # (the raid builds whatever is left itself)
		Look.apply(self)
		load_map(self, path())
		LoadingScreen.cover(self)
	elif what == NOTIFICATION_READY:
		if has_meta(&"sight_fog"):
			Look.trim_far(self)
		if path() == FRONTLINES:
			FarSquares.attach(self)
		RaidPrep.release()   # (0.36.35: the raid has what was got ready for it now)
	elif what == NOTIFICATION_EXIT_TREE:
		if training:
			training = false
			return
		RaidPrep.prepare_now(scene_path)   # (0.36.35: keep what this raid loaded for the next one)


## Swaps the test map in `raid` for the map scene at `path`. A map's `spawner` metadata (a Dictionary of
## EnemySpawner settings) tunes the AI for its size.
static func load_map(raid: Node, path: String) -> void:
	if path == "":
		return
	var map := (load(path) as PackedScene).instantiate()
	for slot in SLOTS:
		_move_contents(map.get_node_or_null(slot), raid.get_node_or_null(slot))
	# What the in-raid map (M, MapHUD) draws.
	# (0.35.16: and how far down the map goes, `kill_height`: Riptide's lab is under the default)
	# (0.35.26: `no_breath`, no out-of-breath sound on this map; owner, Riptide)
	# (0.41.17: `stairs`, where the AI PMCs and bosses don't stop: Stairs)
	for key in ["minimap", "map_name", "kill_height", "no_breath", "stairs"]:
		if map.has_meta(key):
			raid.set_meta(key, map.get_meta(key))
	if path == TRAINING:
		raid.set_meta("minimap", TrainingYard.minimap())
	var spawner := raid.get_node_or_null("EnemySpawner")
	_move_contents(map.get_node_or_null(ENEMY_SPAWNS), spawner)
	if spawner != null:
		var settings: Dictionary = map.get_meta("spawner", {})
		for key in settings:
			spawner.set(key, settings[key])
		if Network.playtest_ai_scale < 1.0 and path == MAPS[1][1]:   # Riptide only
			_scale_ai(spawner, Network.playtest_ai_scale)
	# A map's `raid` metadata tunes the raid itself (Riptide: a 15-minute clock, owner 2026-11-09).
	var raid_node := raid.get_node_or_null("Raid")
	if raid_node != null:
		var raid_settings: Dictionary = map.get_meta("raid", {})
		for key in raid_settings:
			raid_node.set(key, raid_settings[key])
		if Network.PLAYTEST_RAID_TIME > 0.0 and path == MAPS[1][1]:   # playtest clock (net.gd, 0.0 = off), Riptide only
			raid_node.set("raid_time", Network.PLAYTEST_RAID_TIME)
	# A map can have its own look and weather (Riptide: the storm, owner 2026-11-09). Looks only.
	if map.has_meta("look"):
		Look.apply(raid, String(map.get_meta("look")))
	if FOG_END.has(path):   # (after the look: the fog goes on top of whichever one the map has)
		Look.add_fog(raid, FOG_END[path])
	if map.get_meta("rain", false) and DisplayServer.get_name() != "headless":
		var rain := Rain.new()
		rain.name = "Rain"
		raid.add_child(rain)
	# Anything else the map has (e.g. its key-door markers) goes straight under the raid.
	for child in map.get_children():
		if not SLOTS.has(String(child.name)) and child.name != ENEMY_SPAWNS:
			_set_owner(child, null)
			map.remove_child(child)
			raid.add_child(child)
			_set_owner(child, raid)
	# The test map's practice target isn't part of a real map.
	var dummy := raid.get_node_or_null("TargetDummy")
	if dummy != null:
		raid.remove_child(dummy)
		dummy.free()
	map.free()


## Frees what's in `into` and moves everything from `from` into it (same names, same places).
static func _move_contents(from: Node, into: Node) -> void:
	if from == null or into == null:
		return
	for old in into.get_children():
		into.remove_child(old)
		old.free()
	for child in from.get_children():
		_set_owner(child, null)
		from.remove_child(child)
		into.add_child(child)
		_set_owner(child, into.owner if into.owner != null else into)


## Map nodes keep belonging to a scene (the raid's), except the insides of instanced scenes (loot containers),
## which stay their own.
static func _set_owner(node: Node, new_owner: Node) -> void:
	node.owner = new_owner
	if node.scene_file_path != "":
		return
	for child in node.get_children():
		_set_owner(child, new_owner)


## Playtest switch (0.35.21, net.gd playtest_ai_scale, 1.0 = off): fewer AI on Riptide. Each count is scaled and rounded
## (a zone with 5 scavs gets 3); the bosses and their guards are left alone.
static func _scale_ai(spawner: Node, scale: float) -> void:
	for key in ["scav_budget", "raider_budget", "roamers", "snipers"]:
		spawner.set(key, roundi(int(spawner.get(key)) * scale))
	# (0.35.34: the bosses and their guards aren't cut, so their room under max_alive isn't either)
	var crews := 0
	var all_bosses: Array = spawner.get("bosses").duplicate()
	if not (spawner.get("boss") as Dictionary).is_empty():
		all_bosses.append(spawner.get("boss"))
	for b: Dictionary in all_bosses:
		crews += 1 + int(b.get("guards", 0))
	spawner.set("max_alive", roundi((int(spawner.get("max_alive")) - crews) * scale) + crews)
	var zones: Array = []
	for zone in spawner.get("zones"):
		var z: Dictionary = zone.duplicate()
		for key in ["scavs", "raiders"]:
			if z.has(key):
				z[key] = roundi(int(z[key]) * scale)
		zones.append(z)
	spawner.set("zones", zones)
