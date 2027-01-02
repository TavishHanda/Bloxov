class_name Raid
extends Node
## Runs one raid: places the player, opens a random set of extracts, counts down the timer,
## and decides how it ends: "extracted", "killed", "mia" (out of time) or "left" (LEAVE RAID in the pause menu).

signal ended(result: String)

@export var player: Player
## Parent of Marker3D spawn points. The player starts at a random one.
@export var spawn_points: Node3D
@export var raid_time := 600.0
@export var open_extract_count := 2

## Meters between squadmates at the spawn.
const SQUAD_SPACING := 1.4
## Extracts closer than this to where you spawned are closed for you (owner, 0.10.3).
const CLOSED_NEAR_SPAWN := 120.0

var time_left: float
## "" while the raid is running.
var result := ""
var extract_used := ""
## Its node name ("Highway"), for quests.
var extract_used_id := ""
var loot_value := 0
## What we came in with was worth this much: "Extract with $X" quests count what we gained (0.40.56, as in PvP).
var _kit_worth := 0
## "Name xN" lines describing what the player had when the raid ended.
var loot_summary: PackedStringArray = []
## The same loot for the end screen's pictures (0.40.7): [[item id, count, title], ...].
var loot_items: Array = []
## A solo raid from the PvE stash: saved every few seconds, so it can be gone back to if the game closes (SoloRaid).
var _solo := false
var _save_left := 0.0


func _ready() -> void:
	# Online, the server runs the clock (you may join a raid that's already going).
	time_left = Network.main.raid_time_left if Network.main.in_online_raid() else raid_time
	if Network.main.spectating:   # (the dev spectator: we only watch, so nothing here is ours to play, count or save)
		add_sibling.call_deferred(RaidCamera.new(self))
		return
	player.health.died.connect(_on_player_died)
	Quests.raid_started(RaidMap.map_index())
	if RaidMap.training:   # (nothing in the practice raid counts or is saved: Training)
		_start_training()
		return
	_set_leave_warning(true)
	VisitSteps.reach(VisitSteps.RAID_ONLINE if Network.main.in_online_raid() else VisitSteps.RAID_OFFLINE)
	_kit_worth = OnlineProfile.worth(Profile.capture_inventory(player.inventory))
	_solo = not Network.main.in_online_raid() and Profile.mode == Profile.SOLO
	var back: Dictionary = Network.main.raid_return if Network.main.in_online_raid() else SoloRaid.returning
	Music.sting(&"raid")

	# Where your extracts are picked from: your squad's spawn marker online (0.17.13, owner: a duo got different
	# extracts, because each stood a step apart and an extract right at the near-spawn limit counted for one only).
	var extract_anchor := player.global_position
	if spawn_points != null and spawn_points.get_child_count() > 0:
		var points := spawn_points.get_children()
		if Network.main.in_online_raid() and Network.main.raid_spawn.size() == 2:
			# Online the server picks: your squad together, other squads elsewhere (0.9.5).
			# (squadmates stand off to the side of the marker, where the hill can be higher: onto the ground)
			var slot: int = Network.main.raid_spawn[0]
			player.teleport_to(BoxMap.above_ground(player, spawn_position(points, slot, Network.main.raid_spawn[1], Network.main.raid_seed), 0.0))
			extract_anchor = spawn_position(points, slot, 0, Network.main.raid_seed)
		else:
			player.teleport_to((points.pick_random() as Node3D).global_position)
			extract_anchor = player.global_position
		player.face_towards(Vector3.ZERO)

	var extracts := get_extracts()
	# (extracts that wait on a switch stay shut until it's thrown, MapSwitch: not in the random pick)
	for zone in extracts.filter(func(z: ExtractZone) -> bool: return z.needs_power != ""):
		zone.set_open(false)
		zone.extracted.connect(_on_extracted)
		extracts.erase(zone)
	if Network.main.in_online_raid():
		# Same seed on every machine: your squad (same spawn) gets the same open extracts (the server hands it out).
		shuffle_seeded(extracts, Network.main.raid_seed)
	else:
		extracts.shuffle()
	var open := pick_open(extracts, extract_anchor, open_extract_count)
	for zone in extracts:
		zone.set_open(open.has(zone) if not back.has("extracts") else back["extracts"].has(String(zone.name)))
		zone.extracted.connect(_on_extracted)
	if not back.is_empty():
		_come_back(back)
		if _solo:
			SoloRaid.restore_map.call_deferred(self, back)
	Network.main.raid_return = {}
	(func() -> void: SoloRaid.returning = {}).call_deferred()   # (the spawner reads it too)


## The practice raid: at its one spawn, with its one extract open.
func _start_training() -> void:
	player.teleport_to((spawn_points.get_child(0) as Node3D).global_position)
	player.face_towards(Vector3.ZERO)
	for zone in get_extracts():
		zone.set_open(true)
		zone.extracted.connect(_on_extracted)


## Back in a raid the game closed in the middle of (0.40.63): where we were, as we were. `back`: SoloRaid.capture, or
## what the server kept (Network.raid_return; its loadout came as the raid's kit).
func _come_back(back: Dictionary) -> void:
	_kit_worth = int(back.get("worth", _kit_worth))
	Quests.raid_kills = back.get("kills", [])
	Quests.raid_marks = back.get("marks", [])
	Quests.raid_day = int(back.get("day", Quests.raid_day))
	player.health.current = clampi(int(back.get("health", player.health.max_health)), 1, player.health.max_health)
	if back.has("time_left"):
		time_left = back["time_left"]
	if back.get("pos") is Vector3:
		player.teleport_to(back["pos"])
		player.rotation.y = float(back["yaw"])
		player.head.rotation.x = float(back["pitch"])
		if back.get("crouch") == true:
			player.set_crouching(true)


## What the kit we came in with was worth.
func kit_worth() -> int:
	return _kit_worth


## The extracts open for us (not those waiting on a switch).
func open_names() -> Array:
	return get_extracts().filter(func(z: ExtractZone) -> bool: return z.needs_power == "" and z.is_open) \
		.map(func(z: ExtractZone) -> String: return String(z.name))


## The extracts open for someone who spawned at `spawn` (owner, 0.10.3): the first `count` of `shuffled` that
## aren't near the spawn. If too few are far enough (a small map), the farthest of the rest fill in.
static func pick_open(shuffled: Array[ExtractZone], spawn: Vector3, count: int) -> Array[ExtractZone]:
	var flat := func(zone: ExtractZone) -> float: return Vector2(zone.global_position.x - spawn.x, zone.global_position.z - spawn.z).length()
	var open: Array[ExtractZone] = []
	for zone in shuffled:
		if open.size() < count and flat.call(zone) >= CLOSED_NEAR_SPAWN:
			open.append(zone)
	if open.size() < count:
		var rest := shuffled.filter(func(zone: ExtractZone) -> bool: return not open.has(zone))
		rest.sort_custom(func(a: ExtractZone, b: ExtractZone) -> bool: return flat.call(a) > flat.call(b))
		for zone in rest.slice(0, count - open.size()):
			open.append(zone)
	return open


## Spawn point `slot` (Matchmaker.spawn_slots), and `place` steps to the side of it (squadmates stand next to each
## other). More squads than points share one, further apart. The points are shuffled by the raid's `seed_value`
## (the same on every machine: sorted by name first), so every point gets used (0.17.13: the slots were just
## 0, 1, ... per squad, so a raid with one squad always started at the first point).
static func spawn_position(points: Array, slot: int, place: int, seed_value := 0) -> Vector3:
	var sorted := points.duplicate()
	sorted.sort_custom(func(a: Node, b: Node) -> bool: return String(a.name) < String(b.name))
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	for i in range(sorted.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var swap: Variant = sorted[i]
		sorted[i] = sorted[j]
		sorted[j] = swap
	var point := sorted[slot % sorted.size()] as Node3D
	var step := place + (slot / sorted.size()) * 3
	# (toward the middle of the map, away from its edge walls)
	var side := -1.0 if point.global_position.x > 0.0 else 1.0
	return point.global_position + Vector3(SQUAD_SPACING * step * side, 0, 0)


## Shuffles the extracts the same way on every machine that uses the same seed.
static func shuffle_seeded(extracts: Array[ExtractZone], seed_value: int) -> void:
	extracts.sort_custom(func(a: ExtractZone, b: ExtractZone) -> bool: return String(a.name) < String(b.name))   # (0.40.63: names themselves sort by where they sit in memory, different on every machine)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	for i in range(extracts.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var swap := extracts[i]
		extracts[i] = extracts[j]
		extracts[j] = swap


func get_extracts() -> Array[ExtractZone]:
	var list: Array[ExtractZone] = []
	for node in RaidScope.nodes(self, &"extracts"):
		list.append(node as ExtractZone)
	return list


func _process(delta: float) -> void:
	# (the clock keeps running after you're out: a spectator still sees the raid's time)
	time_left = maxf(time_left - delta, 0.0)
	if result != "" or Network.main.spectating:
		return
	if _solo:
		_save_left -= delta
		if _save_left <= 0.0:
			_save_left = SoloRaid.EVERY
			save_solo()
	if time_left <= 0.0:
		time_left = 0.0
		result = "mia"
		player.health.kill()
		_finish()


## Writes the raid down as it is (SoloRaid). Not once it's over, nor with no health left.
func save_solo() -> void:
	if _solo and result == "" and not player.health.is_dead and time_left > 0.0:
		SoloRaid.save(SoloRaid.capture(self))


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and _solo and is_node_ready() and SoloRaid.returning.is_empty():
		save_solo()


## LEAVE RAID (pause menu, 0.14.24, owner): counts as dying. You drop dead where you stand (online, others see the
## body) and keep only the secure pocket.
func leave() -> void:
	if result != "":
		return
	if RaidMap.training:
		result = "left"
		Training.go_home(get_tree())
		return
	result = "left"
	player.health.kill()
	_finish()


func _on_player_died() -> void:
	if result == "":
		result = "killed"
		_finish()


func _on_extracted(zone: ExtractZone) -> void:
	if result != "":
		return
	result = "extracted"
	extract_used = zone.extract_name
	extract_used_id = String(zone.name)
	player.extract()
	_finish()


func _exit_tree() -> void:
	_set_leave_warning(false)


## Web (0.15.3, owner: friends kept hitting Ctrl+W mid-raid): while the raid is on, closing or reloading the tab
## asks "Leave site?" first. The browser writes the question itself; a page can't change its words.
func _set_leave_warning(on: bool) -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.onbeforeunload = %s;" % ("function(e){e.preventDefault(); e.returnValue=''; return '';}" if on else "null"), true)


## How much more what you carry is worth than what you came in with.
func gained() -> int:
	return maxi(OnlineProfile.worth(Profile.capture_inventory(player.inventory)) - _kit_worth, 0)


func _finish() -> void:
	if RaidMap.training:   # (Training puts its own last card up)
		return
	VisitSteps.reach(VisitSteps.RAID_FINISHED)
	if _solo:
		SoloRaid.clear()   # (before the profile is saved: what we carry must never be in both)
	_set_leave_warning(false)
	_tally_loot()
	_character_ended()
	Quests.raid_ended(result == "extracted", gained(), extract_used_id, RaidMap.map_index())
	_save_to_profile()
	ended.emit(result)


## The picked character's XP and SABLE's Bounty (0.37.0, Characters.raid_ended). Online the server works it out the
## same way and sends the profile back, so here it's only worked out on a copy for the end screen.
func _character_ended() -> void:
	var online := Profile.mode == Profile.ONLINE
	var state: Dictionary = Profile.characters.duplicate(true) if online else Profile.characters
	Characters.last_raid = Characters.raid_ended(state, result == "extracted", Quests.raid_kills)
	if not online and int(Characters.last_raid["bounty"]) > 0:
		Profile.money += int(Characters.last_raid["bounty"])
		Profile.stats["earned"] += int(Characters.last_raid["bounty"])


## The end screen's loot list and value. Killed or MIA: the secure pocket comes home, so it isn't part of what you
## lost (owner, 0.14.19).
func _tally_loot() -> void:
	loot_summary.clear()
	loot_items.clear()
	loot_value = 0
	var kept: Array = player.inventory.secure.stacks if result != "extracted" else []
	for stack in player.inventory.all_stacks():
		if stack in kept:
			continue
		loot_summary.append(stack.title() + (" x%d" % stack.count if stack.count > 1 else ""))
		loot_items.append([stack.id, stack.count, stack.title(), stack.found])
		loot_value += stack.value()


## Extracted: you keep everything you're carrying. Killed / MIA: only the secure pocket survives.
func _save_to_profile() -> void:
	var carried := Profile.capture_inventory(player.inventory)
	Profile.stats["raids"] += 1
	if result == "extracted":
		Profile.loadout = carried
		Profile.stats["extracts"] += 1
		# PvP (0.31): the server saves what we came out with (it checks it against what it counted us carrying).
		Network.main.send_final_kit(carried)
	else:
		Profile.loadout = Profile.death_loadout(carried)
		Profile.stats["deaths"] += 1
		# PvP (0.39.33): the secure pocket comes home as it was at the end, not as it came in. The server checks
		# it against what it counted us carrying.
		Network.main.send_final_kit(Profile.loadout)
	Profile.save_profile()
