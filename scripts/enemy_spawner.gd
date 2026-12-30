class_name EnemySpawner
extends Node3D
## Spawns a limited number of enemies per raid, spread over the raid, at child Marker3D points
## away from (and out of sight of) every player. At the raid start it is stricter: nothing comes in near or in
## sight of a player's start (see START_GUARD), so a player still loading in can't be shot before they can move.
## Scavs: a few at the start, then one every scav_interval seconds until the budget runs out.
## Raiders (the tougher AI faction): arrive at set times (later in the raid = late-raid pressure). Dead enemies don't come back.

@export var enemy_scene: PackedScene
@export var raider_scene: PackedScene
@export var sniper_scene: PackedScene = preload("res://scenes/sniper.tscn")
@export var boss_scene: PackedScene = preload("res://scenes/boss.tscn")
## Total enemies for the whole raid (owner, 0.6.5: 20 + 5; maps set their own through their `spawner` metadata).
@export var scav_budget := 20
@export var raider_budget := 5
## Scavs at the start of the raid (part of scav_budget).
@export var initial_count := 3
## Never more than this many alive at once (a spawn that's due waits for a slot).
@export var max_alive := 5
## Seconds between scav spawns after the start (random in this range).
@export var scav_interval_min := 25.0
@export var scav_interval_max := 35.0
## When each Raider arrives (seconds into the raid). A 10-minute raid: minutes 2, 3.5, 5, 6.5 and 8.
@export var raider_times: PackedFloat32Array = [120.0, 210.0, 300.0, 390.0, 480.0]
@export var min_distance_from_player := 18.0
## Chance a Raider arrives with a partner that sticks with it (both count toward raider_budget).
@export_range(0.0, 1.0) var raider_duo_chance := 0.15
## AI zones (Scavs 2.0; a map sets these, the test map has none). Each is a Dictionary: "name", "center"
## (Vector3), "radius" (m), optional "avoid" (Vector3(x, radius, z) circles its AI keep out of) and "edge" (patrol
## stops sit at least this fraction of the radius out), "scavs" and "raiders" (how many start there), "trickle" (how likely later arrivals
## come here; hot zones get the most), "later_scavs" (later scavs come here though none starts here). Markers with metadata `zone` = that name are its spawn spots. AI that
## spawns in a zone patrols only that zone. With zones, initial_count is ignored and raider_times are only the
## later Raiders (the zones' own start at 0:00).
@export var zones: Array = []
## With zones: this many scavs roam the whole map instead of one zone (they start at any marker).
@export var roamers := 0
## With zones: chance a zone's AI starts at one of its spots inside a building (markers with metadata `indoor`)
## rather than outside (0.12.23, owner: some AI inside, so you have to clear buildings; 0.20.14: 2 in 3, and they
## patrol that building's rooms, see Scav.indoor_rooms).
@export_range(0.0, 1.0) var indoor_chance := 0.67
## This map's AI keep under a roof (0.40.66, owner: the park is a sniper haven): see ScavBase.shelter. Each gets the
## insides (markers with metadata `building`) of its zone's buildings; one with no zone gets every building.
@export var shelter := false
## Sniper scavs at the start (Scavs 2.0, owner): each on its own perch, picked from the markers with metadata
## `perch` (high spots: roofs, the bell tower), preferring perches no player is in sight of. They don't count
## toward the scav budget. A map whose perches are a boss's (the park's Volt) marks its snipers' own with `sniper_spot`.
@export var snipers := 0
## How far a sniper can move around on its perch.
@export var perch_radius := 3.0
## The boss (Scavs 2.0, owner): a Raider commander and its Raider guards in one zone (the town hall and bunker),
## guarding the best loot. "zone" = the zone's name in `zones`, "guards" = how many, "chance" = how often a raid
## has it (0..1). Empty = no boss. Not part of the budgets.
@export var boss := {}
## More bosses (0.35.34, owner: Riptide has three, Raijin in the lab and Ace and Orbit in the lower hull), each a
## Dictionary like `boss`, in its own zone. A boss start marker with metadata `boss_zone` is only for that zone's boss.
@export var bosses: Array = []
## The map's own look for its AI (0.35.34, owner: Riptide's scavs are Deckhands and its Raiders Exion Troopers):
## {"scav": scene path, "raider": scene path}. Same AI, other clothes and names.
@export var looks := {}
## A boss's soldiers (0.40.66, the park's troops round Volt's tower, owner approved): [{"scene", "zone", "posts":
## [[when (seconds into the raid), building], ...]}]. One comes in per post, in that building or, with no hidden spot
## there, anywhere in the zone. Not part of the budgets.
@export var troops: Array = []
var troops_spawned := 0
## The posts still to come: [when, scene, zone name, building].
var _posts: Array[Array] = []
## Later arrivals come in near the players instead of in a random zone (0.43.1, owner, Riptide): ArrivalPicker.
## Zone name -> its places for them (PackedVector3Array).
@export var arrivals := {}
var _picker: ArrivalPicker = null
## Keys this map's scavs sometimes carry (0.38.7, Riptide's Impound Key): {item id: chance per scav}.
@export var scav_keys := {}

## Where the raid's players start (0.38.10, owner: online a sniper scav and a zone's scavs shot players before they could
## move). The server makes its AI before any player is in the raid world, so it never knew where they'd stand:
## RaidWorld sets this before the AI comes in (offline the player is already there). These spots count as players
## for the first START_GUARD seconds: no AI starts near one (min_distance_from_player) or where one can see it, and
## snipers take perches that don't look down on one. (0.39.34) The guard stays on past that while someone in the
## raid is still loading in (no body yet), so a slow first load isn't the one raid the old 60 s didn't cover.
var player_starts: Array[Vector3] = []
const START_GUARD := 60.0
## The start guard never runs longer than this, even if a player never reports in (a crashed or closed game).
const START_GUARD_MAX := 120.0
## Spawned so far this raid.
var scavs_spawned := 0
var raiders_spawned := 0
var _elapsed := 0.0
## A solo raid gone back to after the game closed.
var _came_back := false
var _next_scav := 0.0
## Bosses held back because their room could be seen from a start (spawned once the guard is over).
var _pending_bosses: Array[Dictionary] = []
## When to try the snipers held back at the start again.
var _next_sniper_try := 0.0
## Perches a sniper is already on (a held-back sniper never takes a used one).
var _used_perches: Array[Marker3D] = []
## With zones: how many of raider_times have come up.
var _raider_wave := 0
var snipers_spawned := 0
## The park's snipers that still keep off some lookouts because of the start guard.
var _scouts: Array[Scav] = []
## The boss of this raid (null if none).
var boss_spawned: Scav = null
## Every boss of this raid (boss_spawned is the first).
var bosses_spawned: Array[Scav] = []
## Which of the map's bosses (their place in [boss] + bosses) this raid no longer has: killed, or never came. A solo raid
## you go back to after the game closed keeps them away (SoloRaid, 0.40.63).
var bosses_gone: Array = []
## Where the guards walk around the boss (right/back in its facing), the first three; more get random spots.
const GUARD_OFFSETS: Array[Vector3] = [Vector3(2.5, 0, 1.5), Vector3(-2.5, 0, 1.5), Vector3(0, 0, 3.5)]


func _ready() -> void:
	_next_scav = randf_range(scav_interval_min, scav_interval_max)
	if looks.has("scav"):
		enemy_scene = load(String(looks["scav"])) as PackedScene
	if looks.has("raider"):
		raider_scene = load(String(looks["raider"])) as PackedScene
	if looks.has("sniper"):   # (0.43.1, the park's move about: SniperScout)
		sniper_scene = load(String(looks["sniper"])) as PackedScene
	if snipers > 0:
		_spawn_snipers.call_deferred()
	for crew: Dictionary in troops:
		for post: Array in crew["posts"]:
			_posts.append([float(post[0]), load(String(crew["scene"])), String(crew["zone"]), String(post[1])])
	var all_bosses := ([boss] if not boss.is_empty() else []) + bosses
	var back := SoloRaid.returning
	if not back.is_empty():   # (0.40.63: a raid that's already under way)
		_came_back = true
		_elapsed = float(back["elapsed"])
		_next_scav += _elapsed
		var waves := 0
		for time in raider_times:
			waves += 1 if time <= _elapsed else 0
		_raider_wave = waves
		if zones.is_empty():
			raiders_spawned = mini(waves, raider_budget)
	for i in all_bosses.size():
		var b: Dictionary = all_bosses[i]
		if (randf() < float(b.get("chance", 1.0))) if back.is_empty() else not back["bosses_gone"].has(i):
			_spawn_boss.call_deferred(b)
		else:
			bosses_gone.append(i)
	if not zones.is_empty():
		_spawn_zones.call_deferred()
		return
	for i in mini(initial_count, scav_budget):
		_spawn.call_deferred(enemy_scene)


## Puts the snipers on their perches: random ones, but not where a player is already in its sights. During the start
## guard a perch that looks down on a player's start waits (a player still loading in can't move out of its sights).
func _spawn_snipers() -> void:
	var players := RaidScope.nodes(self, &"player")
	var guard := _start_guard_on()
	var perches: Array[Marker3D] = []
	var watched: Array[Marker3D] = []
	for child in _sniper_spots():
		if not _used_perches.has(child):
			if _perch_sees_player(child as Marker3D, players):
				watched.append(child as Marker3D)
			else:
				perches.append(child as Marker3D)
	perches.shuffle()
	if not guard:
		watched.shuffle()
		perches.append_array(watched)
	for perch in perches.slice(0, snipers - snipers_spawned):
		var sniper := sniper_scene.instantiate() as Scav
		get_parent().add_child(sniper)
		sniper.global_position = perch.global_position
		var face: Vector3 = perch.get_meta("face", Vector3.FORWARD)
		sniper.rotation.y = atan2(-face.x, -face.z)
		sniper.home_center = perch.global_position
		sniper.home_radius = perch_radius
		if sniper is SniperScout:
			(sniper as SniperScout).take_nest(perch.get_meta("lookouts"), perch.get_meta("ways"), perch.get_meta("rests"))
			(sniper as SniperScout).barred = _barred(perch, players)
			_scouts.append(sniper)
		snipers_spawned += 1
		_used_perches.append(perch)
	if snipers_spawned < snipers:
		# (0.39.34: try again once the guard is over; no perch left at all means never)
		_next_sniper_try = maxf(_next_sniper_try, START_GUARD) if guard else INF


## Where this map's snipers go: its `sniper_spot` markers, or with none its perches.
func _sniper_spots() -> Array[Node]:
	var own := get_children().filter(func(c: Node) -> bool: return c is Marker3D and c.has_meta("sniper_spot"))
	return own if not own.is_empty() else get_children().filter(
		func(c: Node) -> bool: return c is Marker3D and c.get_meta("perch", false))


## The lookouts of a park sniper's place (SniperScout) that see a player, or a start while the start guard is on.
func _barred(place: Marker3D, players: Array[Node]) -> PackedVector3Array:
	var out := PackedVector3Array()
	for spot: Vector3 in place.get_meta("lookouts"):
		if _spot_sees_player(spot, players):
			out.append(spot)
	return out


## (A place with lookouts of its own only waits when hardly any of them are out of sight of the starts.)
func _perch_sees_player(perch: Marker3D, players: Array[Node]) -> bool:
	if perch.has_meta("lookouts"):
		return (perch.get_meta("lookouts") as PackedVector3Array).size() - _barred(perch, players).size() < 2
	return _spot_sees_player(perch.global_position, players)


func _spot_sees_player(from: Vector3, players: Array[Node]) -> bool:
	var space := get_world_3d().direct_space_state
	var spots := _starts()
	for player in players:
		if player is Node3D:
			spots.append((player as Node3D).global_position)
	for spot in spots:
		if from.distance_to(spot) < 120.0:
			var query := PhysicsRayQueryParameters3D.create(from + Vector3(0, 1.6, 0),
				spot + Vector3(0, 1.4, 0), 1)
			if space.intersect_ray(query).is_empty():
				return true
	return false


## The players' start spots while they still count: START_GUARD, or longer while someone is still loading in.
func _starts() -> Array[Vector3]:
	var out: Array[Vector3] = []
	if _start_guard_on():
		out.assign(player_starts)
	return out


## Is the start guard still on? For START_GUARD seconds, and past that until every player has a body in the raid
## (online a player still loading in has none), never longer than START_GUARD_MAX.
func _start_guard_on() -> bool:
	if player_starts.is_empty():
		return false
	if _elapsed < START_GUARD:
		return true
	if _elapsed >= START_GUARD_MAX:
		return false
	return _loading_players()


## True while someone in this raid has a start spot but no body yet (their game is still loading in). Offline the
## real player is here from the start, so no one is loading.
func _loading_players() -> bool:
	var bodies := RaidScope.nodes(self, &"player")
	if not bodies.is_empty() and bodies.all(func(p: Node) -> bool: return not bool(p.get("proxy"))):
		return false
	return bodies.size() < player_starts.size()


## The boss and its guards, at a spot in its zone: inside its building if the map has start spots for it (markers
## with metadata `boss_start`; owner, 0.12.18). They patrol the zone together; guards follow the boss and carry on
## patrolling the zone on their own if it dies.
func _spawn_boss(b: Dictionary = {}) -> void:
	if b.is_empty():
		b = boss
	if b.get("perches", false):
		_spawn_perch_boss(b)
		return
	var zone := {}
	for z in zones:
		if z.get("name", "") == b.get("zone", ""):
			zone = z
	var spots: Array[Marker3D] = []
	for child in get_children():
		if child is Marker3D and child.get_meta("boss_start", false) \
				and String(child.get_meta("boss_zone", zone.get("name", ""))) == String(zone.get("name", "")):
			spots.append(child as Marker3D)
	if spots.is_empty():
		for child in get_children():
			if child is Marker3D and String(child.get_meta("zone", "")) == String(zone.get("name", "")):
				spots.append(child as Marker3D)
	if zone.is_empty() or spots.is_empty() or boss_scene == null:
		return
	var players := RaidScope.nodes(self, &"player")
	if _start_guard_on():
		var safe: Array[Marker3D] = []
		for marker in spots:
			# (hidden from every start: a boss can be close by in its own room, but not in a loading player's sight)
			if not _seen_from_any(marker.global_position, players):
				safe.append(marker)
		if safe.is_empty():
			# (0.39.34: its room can be seen from where someone starts; it comes in once the guard is over)
			if not _pending_bosses.has(b):
				_pending_bosses.append(b)
			return
		spots = safe
	var spot := spots.pick_random().global_position as Vector3
	if _came_back:   # (0.40.63: you may be standing in his room: as far off as it has a spot)
		for marker in spots:
			for p: Node3D in players:
				if marker.global_position.distance_to(p.global_position) > spot.distance_to(p.global_position):
					spot = marker.global_position
	# (0.33.4: a map's boss can be its own scene, "scene": Riptide's Raijin)
	var scene := load(String(b["scene"])) as PackedScene if b.has("scene") else boss_scene
	var the_boss := scene.instantiate() as Scav
	if boss_spawned == null:
		boss_spawned = the_boss
	bosses_spawned.append(the_boss)
	get_parent().add_child(the_boss)
	_note_death(the_boss, b)
	the_boss.global_position = on_floor(spot)
	the_boss.home_center = zone.get("center", spot)
	the_boss.home_radius = float(zone.get("radius", 0.0))
	the_boss.home_height = float(zone.get("height", 0.0))
	for i in int(b.get("guards", 0)):
		# (0.35.6: a map's boss can bring its own guards, "guard_scene", and name them, "guard_names")
		var guard_scene := load(String(b["guard_scene"])) as PackedScene if b.has("guard_scene") else raider_scene
		var guard := guard_scene.instantiate() as Scav
		get_parent().add_child(guard)
		var offset := GUARD_OFFSETS[i] if i < GUARD_OFFSETS.size() else Vector3(randf_range(-4, 4), 0, randf_range(2, 5))
		guard.follow_offset = offset
		var guard_pos := clear_spot_near(spot, offset)
		if _start_guard_on() and _seen_from_any(guard_pos, players):
			guard_pos = the_boss.global_position
		guard.global_position = guard_pos
		guard.follow(the_boss)
		guard.home_center = the_boss.home_center
		guard.home_radius = the_boss.home_radius
		guard.home_height = the_boss.home_height
		var names: Array = b.get("guard_names", [])
		guard.body_name = String(names[i]) if i < names.size() else the_boss.body_name + "'s Guard"   # (owner, 0.12.39)
		guard.stays_home = true   # (owner: Bon and his guards patrol their area, they don't run to every gunshot)
		guard.leash = the_boss.leash


func _note_death(the_boss: Scav, b: Dictionary) -> void:
	var index := (([boss] if not boss.is_empty() else []) + bosses).find(b)
	the_boss.health.died.connect(func() -> void: bosses_gone.append(index))


## A boss who lives on the map's perches (0.40.21, the park's Volt, owner OK'd): he starts on the highest one no
## loading player is in sight of (his home), his guards go to the ground below it, and he takes it from there
## (Volt.take_perches, with the map's "volt_spot" markers: his patrol on the Drop Tower, 0.40.21). The park's
## sniper scavs have spots of their own (`sniper_spot`), never one of his.
func _spawn_perch_boss(b: Dictionary) -> void:
	var perches: Array[Marker3D] = []
	for child in get_children():
		if child is Marker3D and child.get_meta("perch", false):
			perches.append(child as Marker3D)
	if perches.is_empty():
		return
	var spots := perches.duplicate()
	if _start_guard_on():
		var players := RaidScope.nodes(self, &"player")
		spots.assign(spots.filter(func(m: Marker3D) -> bool: return not _seen_from_any(m.global_position, players)))
		if spots.is_empty():
			if not _pending_bosses.has(b):
				_pending_bosses.append(b)
			return
	spots.sort_custom(func(a: Marker3D, c: Marker3D) -> bool: return a.global_position.y > c.global_position.y)
	var start: Marker3D = spots[0]
	var the_boss := (load(String(b["scene"])) as PackedScene).instantiate() as Scav
	if boss_spawned == null:
		boss_spawned = the_boss
	bosses_spawned.append(the_boss)
	get_parent().add_child(the_boss)
	_note_death(the_boss, b)
	the_boss.global_position = start.global_position
	var guards: Array[Scav] = []
	var names: Array = b.get("guard_names", [])
	for i in int(b.get("guards", 0)):
		var guard := (load(String(b["guard_scene"])) as PackedScene).instantiate() as Scav
		get_parent().add_child(guard)
		guard.body_name = String(names[i]) if i < names.size() else the_boss.body_name + "'s Guard"
		guard.shelter = shelter
		guards.append(guard)
	# (0.40.66: his guards up on the tower with him, each keeping to the "volt_guard" markers with its number)
	var posted: Array[Scav] = []
	var guns: Array = b.get("tower_guards", [])
	for i in guns.size():
		var rooms: Array[Vector3] = []
		for child in get_children():
			if child is Marker3D and int(child.get_meta("volt_guard", -1)) == i:
				rooms.append((child as Marker3D).global_position)
		if rooms.is_empty():
			continue
		var guard := (load(String(b["tower_guard_scene"])) as PackedScene).instantiate() as Scav
		guard.loadout = String(guns[i])
		get_parent().add_child(guard)
		guard.global_position = on_floor(rooms[0])
		guard.home_center = rooms[0]
		guard.home_radius = 9.0
		guard.home_height = 4.0
		guard.stays_home = true
		guard.leash = 8.0
		guard.shelter = true
		guard.shelter_buildings = [rooms]
		guard.indoor_rooms = rooms
		posted.append(guard)
	var patrol: Array[Marker3D] = []   # (0.40.21: his patrol on his home tower)
	for child in get_children():
		if child is Marker3D and child.has_meta("volt_spot"):
			patrol.append(child as Marker3D)
	the_boss.call("take_perches", perches, start, guards, patrol)
	the_boss.call("take_tower_guards", posted)


## Raid start with zones: each zone's own scavs and Raiders, then the roamers.
func _spawn_zones() -> void:
	for zone in zones:
		for i in int(zone.get("raiders", 0)):
			if raiders_spawned < raider_budget:
				_spawn(raider_scene, zone, false)
		for i in int(zone.get("scavs", 0)):
			if scavs_spawned < scav_budget:
				_spawn(enemy_scene, zone)
	_send_troops()
	for i in roamers:
		if scavs_spawned < scav_budget:
			_spawn(enemy_scene, {})


func _physics_process(delta: float) -> void:
	tick(delta)


## Troops whose time has come go to their posts; one with no hidden spot waits a few seconds and tries again.
func _send_troops() -> void:
	for post in _posts.duplicate():
		if _elapsed < float(post[0]):
			continue
		var zone := {"name": post[2]}
		for z in zones:
			if z.get("name", "") == post[2]:
				zone = z
		if _spawn(post[1], zone, false, post[3]) or _spawn(post[1], zone, false):
			_posts.erase(post)
		else:
			post[0] = _elapsed + RETRY_WAIT


## Advances the raid clock by `delta` seconds and spawns whatever is due (the smoke test calls this directly).
func tick(delta: float) -> void:
	_elapsed += delta
	# (0.39.34: snipers and bosses held back at the start come in once the guard is over)
	if not _start_guard_on():
		if _elapsed >= START_GUARD:   # (offline too: nobody's shot in their first minute from a place they start in view of)
			for scout in _scouts:
				if is_instance_valid(scout):
					(scout as SniperScout).barred.clear()
			_scouts.clear()
		if snipers_spawned < snipers and _elapsed >= _next_sniper_try:
			_spawn_snipers()
			_next_sniper_try = _elapsed + 10.0
		if not _pending_bosses.is_empty():
			var waiting := _pending_bosses.duplicate()
			_pending_bosses.clear()
			for b: Dictionary in waiting:
				_spawn_boss(b)
	# (AI PMCs, 0.36.2, aren't the spawner's: they never take a scav's or Raider's place)
	if RaidScope.nodes(self, &"enemies").filter(func(e: Node) -> bool: return not e.get("loner")).size() >= max_alive:
		return
	if not _posts.is_empty():
		_send_troops()
	if not arrivals.is_empty():
		_send_arrivals()
		return
	# (0.40.28: a spawn with no safe spot looks again in a few seconds, not every frame, and a Raider still waiting
	# for a spot no longer holds up the scavs' arrivals.)
	if zones.is_empty():
		var raider_due := raiders_spawned < mini(raider_budget, raider_times.size()) and _elapsed >= raider_times[raiders_spawned]
		if raider_due and _elapsed >= _next_raider_try:
			if not _spawn(raider_scene):
				_next_raider_try = _elapsed + RETRY_WAIT
		elif scavs_spawned < scav_budget and _elapsed >= _next_scav:
			if _spawn(enemy_scene):
				_next_scav = _elapsed + randf_range(scav_interval_min, scav_interval_max)
			else:
				_next_scav = _elapsed + RETRY_WAIT   # (no safe spot yet: look again shortly, not every frame)
		return
	# With zones, later arrivals go to a zone picked by its "trickle" weight (mostly the hot zones).
	var wave_due := _raider_wave < raider_times.size() and raiders_spawned < raider_budget and _elapsed >= raider_times[_raider_wave]
	if wave_due and _elapsed >= _next_raider_try:
		if _spawn(raider_scene, _trickle_zone("raiders")):
			_raider_wave += 1
		else:
			_next_raider_try = _elapsed + RETRY_WAIT
	elif scavs_spawned < scav_budget and _elapsed >= _next_scav:
		if _spawn(enemy_scene, _trickle_zone("scavs")):
			_next_scav = _elapsed + randf_range(scav_interval_min, scav_interval_max)
		else:
			_next_scav = _elapsed + RETRY_WAIT


## Later arrivals near the players (`arrivals`): one at a time, each once ArrivalPicker has a
## place for it. None while the start guard is on.
func _send_arrivals() -> void:
	if _picker == null:
		_picker = ArrivalPicker.new(self)
	_picker.note(_elapsed)
	var wave_due := _raider_wave < raider_times.size() and raiders_spawned < raider_budget and _elapsed >= raider_times[_raider_wave]
	var scav_due := scavs_spawned < scav_budget and _elapsed >= _next_scav
	if not (wave_due or scav_due) or _start_guard_on() or _elapsed < _next_look:
		return
	if not _picker.looking():   # (both due: turn about, so a Raider waiting for a place doesn't hold up the scavs)
		_raider_turn = wave_due and (not scav_due or not _raider_turn)
	var place := _picker.step("raiders" if _raider_turn else "scavs", _elapsed)
	if place.is_empty():
		if not _picker.looking():
			_next_look = _elapsed + LOOK_WAIT
		return
	_place(raider_scene if _raider_turn else enemy_scene, place[1], place[0])
	if _raider_turn:
		_raider_wave += 1
	else:
		_next_scav = _elapsed + randf_range(scav_interval_min, scav_interval_max)


## With `arrivals`: seconds between two searches when the last found nothing.
const LOOK_WAIT := 2.0
var _raider_turn := false
var _next_look := 0.0


## A spawn that found no safe spot tries again this many seconds later (0.40.28).
const RETRY_WAIT := 5.0
var _next_raider_try := 0.0


## How many have come in at each zone so far (name -> count), the start included.
var _sent := {}


## How likely a later arrival goes to `zone`: its "trickle", shared by everyone sent there already (0.41.105: so they fill
## the map evenly, not one zone four times over by luck). Sent, not alive: a zone you cleared doesn't fill up behind you.
func _pull(zone: Dictionary) -> float:
	return float(zone.get("trickle", 0.0)) / (1.0 + float(_sent.get(String(zone.get("name", "")), 0)))


## Do later arrivals of `kind` come in at `zone`?
func _gets(zone: Dictionary, kind: String) -> bool:
	return int(zone.get(kind, 0)) > 0 or bool(zone.get("later_" + kind, false))


## A zone for a later arrival, picked by "trickle" weight (_pull) among zones that start with that kind of AI (or have "later_" +
## kind: the park's Hub, whose scav at the start went to The Works).
func _trickle_zone(kind: String) -> Dictionary:
	var total := 0.0
	for zone: Dictionary in zones:
		if _gets(zone, kind):
			total += _pull(zone)
	var roll := randf() * total
	for zone in zones:
		if _gets(zone, kind) and float(zone.get("trickle", 0.0)) > 0.0:
			roll -= _pull(zone)
			if roll <= 0.0:
				return zone
	return {}


## Spawns one enemy (plus maybe a Raider partner). `zone` = {} for no zone: it roams the whole map (with zones
## set, a roamer). `building`: only that building's spots. `duo` false = never brings a Raider partner (a zone's start count is exact).
func _spawn(scene: PackedScene, zone: Dictionary = {}, duo := true, building := "") -> bool:
	if scene == null:
		return false
	var players := RaidScope.nodes(self, &"player")
	var zone_name := String(zone.get("name", ""))
	var candidates: Array[Marker3D] = []
	for child in get_children():
		if not child is Marker3D or child.get_meta("perch", false) or child.get_meta("boss_start", false) or child.has_meta("volt_guard") \
				or child.has_meta("sniper_spot"):
			continue
		if building != "" and String(child.get_meta("building", "")) != building:
			continue
		if zone_name != "" and String(child.get_meta("zone", "")) != zone_name:
			continue
		candidates.append(child as Marker3D)
	# Inside or outside, when the zone has both (the other kind if none of the picked kind is usable).
	var inside := candidates.filter(func(m: Marker3D) -> bool: return m.get_meta("indoor", false))
	var outside := candidates.filter(func(m: Marker3D) -> bool: return not m.get_meta("indoor", false))
	var points: Array[Marker3D] = []
	var bots := _living_bots()
	if zone_name != "" and not inside.is_empty() and not outside.is_empty():
		var first := inside if randf() < indoor_chance else outside
		points = _usable_points(first, players, bots)
		# (0.41.105: also when somebody is already by every one of them, except where the AI keep inside)
		if points.is_empty() or (not shelter and _room_at(points) < SPREAD):
			var others := _usable_points(outside if first == inside else inside, players, bots)
			if points.is_empty() or _room_at(others) > _room_at(points):
				points = others
	else:
		points = _usable_points(candidates, players, bots)
	if points.is_empty() and not bots.is_empty() and _elapsed <= 0.0:
		# (the raid's own start: a zone still gets its AI, the bots turn away from them, PmcAI)
		points = _usable_points(candidates, players)
	if points.is_empty():
		return false
	# ...and a point nobody is standing on: two spawned on one spot got stuck in each other for good.
	var enemies := RaidScope.nodes(self, &"enemies")
	var free := points.filter(func(m: Marker3D) -> bool:
		return enemies.all(func(e: Node) -> bool: return (e as Node3D).global_position.distance_to(m.global_position) > 2.5))
	var picked: Marker3D = _spread_out(free if not free.is_empty() else points).pick_random()
	var spot := picked.global_position
	if free.is_empty():
		spot = clear_spot_near(spot, Vector3(randf_range(-2.0, 2.0), 0, randf_range(-2.0, 2.0)))
	_place(scene, zone, spot, duo, String(picked.get_meta("building", "")))
	return true


## Puts one enemy at `spot` in `zone` (in `building`, if it's in one), and maybe a Raider's partner (see _spawn).
func _place(scene: PackedScene, zone: Dictionary, spot: Vector3, duo := true, building := "") -> void:
	var zone_name := String(zone.get("name", ""))
	var enemy := scene.instantiate() as Scav
	get_parent().add_child(enemy)
	enemy.global_position = on_floor(spot)
	# Facing any way, and a short random wait before its first patrol stop (0.15.23, owner: the town's AI looked like
	# they ran the same patrol every raid; they all set off at the same moment).
	enemy.rotation.y = randf() * TAU
	enemy._wander_time = randf_range(0.0, 8.0)
	if zone_name != "":
		_sent[zone_name] = int(_sent.get(zone_name, 0)) + 1
		enemy.home_center = zone.get("center", spot)
		enemy.home_radius = float(zone.get("radius", 0.0))
		enemy.home_height = float(zone.get("height", 0.0))
		enemy.home_avoid = zone.get("avoid", [])
		enemy.home_edge = float(zone.get("edge", 0.0))
	if building != "":
		enemy.indoor_rooms = building_rooms(building)
	if shelter:
		enemy.shelter = true
		enemy.shelter_buildings = zone_buildings(zone_name)
	if scene == raider_scene:
		raiders_spawned += 1
		# Sometimes a duo: a partner right next to it that follows it around.
		if duo and raiders_spawned < raider_budget and randf() < raider_duo_chance:
			var partner := raider_scene.instantiate() as Scav
			get_parent().add_child(partner)
			partner.global_position = clear_spot_near(enemy.global_position, Vector3(1.5, 0, 1.0))
			partner.follow(enemy)
			partner.home_center = enemy.home_center
			partner.home_radius = enemy.home_radius
			partner.home_height = enemy.home_height
			partner.home_avoid = enemy.home_avoid
			partner.home_edge = enemy.home_edge
			partner.shelter = enemy.shelter
			partner.shelter_buildings = enemy.shelter_buildings
			partner.indoor_rooms = enemy.indoor_rooms
			raiders_spawned += 1
	elif scene != enemy_scene:
		troops_spawned += 1
	else:
		scavs_spawned += 1
		for id in scav_keys:
			if randf() < float(scav_keys[id]):
				enemy.extra_drops = enemy.extra_drops + PackedStringArray([id])


## Enemies come in at least this far (m) from every other one when a spot allows it (0.41.105, owner: they were "always
## grouped up together": each used to take any spot nobody was standing on, often the next room's).
const SPREAD := 35.0


## The spots of `points` that are SPREAD from every living enemy; if none is, the one with the most room.
func _spread_out(points: Array) -> Array:
	var apart := points.filter(func(m: Marker3D) -> bool: return _room_round(m.global_position) >= SPREAD)
	if not apart.is_empty():
		return apart
	var best: Marker3D = points[0]
	for m: Marker3D in points:
		if _room_round(m.global_position) > _room_round(best.global_position):
			best = m
	return [best]


## The most room any of these spots has (0 with no spots).
func _room_at(points: Array) -> float:
	var most := 0.0
	for m: Marker3D in points:
		most = maxf(most, _room_round(m.global_position))
	return most


## How far the nearest living enemy is from `at`. Height counts three times: a floor up is another place to clear.
func _room_round(at: Vector3) -> float:
	var nearest := 1000.0
	for node in RaidScope.nodes(self, &"enemies"):
		var other := node as Scav
		if other != null and other.state != Scav.State.DEAD:
			var gap := other.global_position - at
			nearest = minf(nearest, Vector3(gap.x, gap.y * 3.0, gap.z).length())
	return nearest


## The room spots (indoor markers) of the building called `building`.
func building_rooms(building: String) -> Array[Vector3]:
	var rooms: Array[Vector3] = []
	for child in get_children():
		if child is Marker3D and String(child.get_meta("building", "")) == building:
			rooms.append((child as Marker3D).global_position)
	return rooms


## The room spots of every building in zone `zone_name` ("": every building on the map), a list for each.
func zone_buildings(zone_name: String) -> Array:
	var names := {}
	for child in get_children():
		if child is Marker3D and child.has_meta("building") and (zone_name == "" or String(child.get_meta("zone", "")) == zone_name):
			names[String(child.get_meta("building"))] = true
	return names.keys().map(func(title: String) -> Array[Vector3]: return building_rooms(title))


## A spot `offset` from `origin` (a spawn point) with room to stand: same floor, nothing in the way, a clear line
## back to `origin`, headroom. Tries the offset, then the same distance in other directions, then closer in;
## `origin` itself if nothing fits. (0.12.31, owner: a Raider's partner spawned inside a building stuck in the
## roof: its fixed offset had put it on a shelf right under the ceiling.)
## `spot` set down on the floor under it (0.12.38, owner: scavs spawned with their heads in the ceiling: indoor
## markers were 1.2 m up, so a 1.9 m AI's head started inside the floor above and got pushed up through it).
func on_floor(spot: Vector3) -> Vector3:
	var hit := get_world_3d().direct_space_state.intersect_ray(
		PhysicsRayQueryParameters3D.create(spot + Vector3(0, 0.3, 0), spot + Vector3(0, -3.0, 0), 1))
	return Vector3(spot.x, (hit.position as Vector3).y + 0.05, spot.z) if not hit.is_empty() else spot


func clear_spot_near(origin: Vector3, offset: Vector3) -> Vector3:
	var space := get_world_3d().direct_space_state
	var body := CapsuleShape3D.new()
	body.radius = 0.45
	body.height = 1.9
	var floor_hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(origin + Vector3(0, 0.5, 0), origin + Vector3(0, -3, 0), 1))
	var floor_y: float = floor_hit.position.y if not floor_hit.is_empty() else origin.y - 0.1
	var reach := maxf(Vector2(offset.x, offset.z).length(), 1.0)
	for r: float in [reach, reach * 0.6, 1.0]:
		for turn in 8:
			var flat := Vector3(offset.x, 0, offset.z).normalized() if Vector2(offset.x, offset.z).length() > 0.01 else Vector3.RIGHT
			var p := origin + flat.rotated(Vector3.UP, turn * PI / 4.0 * (1 if turn % 2 == 0 else -1)) * r
			var down := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(p.x, floor_y + 0.6, p.z), Vector3(p.x, floor_y - 1.0, p.z), 1))
			if down.is_empty():
				continue
			var y: float = down.position.y
			if absf(y - floor_y) > 0.4:
				continue   # a step up onto furniture or down a drop
			var q := PhysicsShapeQueryParameters3D.new()
			q.shape = body
			q.collision_mask = 1 | 2 | 4   # (not inside a wall, a player or another AI: 0.12.35, they stacked up)
			q.transform = Transform3D(Basis(), Vector3(p.x, y + 0.05 + body.height / 2.0, p.z))
			if not space.intersect_shape(q, 1).is_empty():
				continue
			var line := PhysicsRayQueryParameters3D.create(origin + Vector3(0, 1.0, 0), Vector3(p.x, y + 1.0, p.z), 1)
			if not space.intersect_ray(line).is_empty():
				continue   # through a wall
			return Vector3(p.x, maxf(origin.y, y + 0.1), p.z)
	return origin


## The spawn points far enough from every player that no player can see (0.40.35: only those). With AI PMCs in the raid
## (`bots`, 0.36.5): only points at least BOT_CLEAR from every living bot and out of its sight. During the start
## guard only points no player's start can see, and none near one: a visible point is never a fallback then.
func _usable_points(markers: Array, players: Array[Node], bots: Array[Node] = []) -> Array[Marker3D]:
	var far: Array[Marker3D] = []
	var hidden: Array[Marker3D] = []
	var guard := _start_guard_on()
	for marker: Marker3D in markers:
		if not bots.is_empty() and not _clear_of_bots(marker, bots):
			continue
		if guard:
			if _start_safe(marker.global_position, players):
				far.append(marker)
				hidden.append(marker)
			continue
		if not _far_from_players(marker, players):
			continue
		far.append(marker)
		if not _seen_by_players(marker, players):
			hidden.append(marker)
	# (0.40.35, owner: never one popping in where a player can see it; with no hidden point free it waits and tries
	# again in a few seconds, RETRY_WAIT. `far` stays the list during the start guard, where every point is hidden.)
	return hidden


## During the start guard: no AI starts near a player's start (min_distance_from_player) and none where one can see it.
func _start_safe(pos: Vector3, players: Array[Node]) -> bool:
	for spot in _starts():
		if pos.distance_to(spot) < min_distance_from_player:
			return false
	return _far_from(pos, players) and not _seen_from_any(pos, players)


func _far_from_players(marker: Marker3D, players: Array[Node]) -> bool:
	return _far_from(marker.global_position, players)


func _far_from(pos: Vector3, players: Array[Node]) -> bool:
	for player in players:
		if player is Node3D and pos.distance_to((player as Node3D).global_position) < min_distance_from_player:
			return false
	for spot in _starts():
		if pos.distance_to(spot) < min_distance_from_player:
			return false
	return true


func _seen_by_players(marker: Marker3D, players: Array[Node]) -> bool:
	return _seen_from_any(marker.global_position, players)


func _seen_from_any(pos: Vector3, players: Array[Node]) -> bool:
	var space := get_world_3d().direct_space_state
	for player in players:
		if not player is Player:
			continue
		var eyes := (player as Player).camera.global_position
		var query := PhysicsRayQueryParameters3D.create(eyes, pos + Vector3(0, 1.4, 0), 1)
		if space.intersect_ray(query).is_empty():
			return true
	for spot in _starts():
		var query := PhysicsRayQueryParameters3D.create(spot + Vector3(0, 1.6, 0), pos + Vector3(0, 1.4, 0), 1)
		if space.intersect_ray(query).is_empty():
			return true
	return false


## Later arrivals keep away from AI PMCs the way they keep away from players (0.36.5, owner approved): not within
## BOT_CLEAR m of a living bot, not where one can see. (No bots in the raid: nothing changes.)
const BOT_CLEAR := 40.0


## The living AI PMCs in this raid (each one is a loner: always alone).
func _living_bots() -> Array[Node]:
	var out: Array[Node] = []
	for node in RaidScope.nodes(self, &"enemies"):
		var bot := node as Scav
		if bot != null and bot.loner and bot.state != Scav.State.DEAD and not bot.health.is_dead:
			out.append(bot)
	return out


func _clear_of_bots(marker: Marker3D, bots: Array[Node]) -> bool:
	for node in bots:
		if marker.global_position.distance_to((node as Scav).global_position) < BOT_CLEAR:
			return false
	return _out_of_bots_sight(marker.global_position, bots)


func _out_of_bots_sight(at: Vector3, bots: Array[Node]) -> bool:
	var space := get_world_3d().direct_space_state
	for node in bots:
		var bot := node as Scav
		var d := at.distance_to(bot.global_position)
		if d < bot.sight_range + 20.0:
			var eyes := bot.global_position + Vector3(0, 1.65, 0)
			if space.intersect_ray(PhysicsRayQueryParameters3D.create(eyes, at + Vector3(0, 1.4, 0), 1)).is_empty():
				return false
	return true
