extends SceneTree
## Finds the places Riptide's later enemies can come in at (ArrivalPicker, 0.43.1): beside loot, and in corners between.
##   godot --headless -s tools/arrival_spots.gd   -> prints ARRIVAL_SPOTS for tools/gen_riptide.py
## A place is walkable from the landing, has room to stand, isn't behind a key door or in a boss's own room, and is seen from
## little of the ground round it. Places are APART m from each other (a floor up counts as further).

const APART := 13.0
const SAMPLES := 9000


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	seed(1)
	RaidMap.scene_path = "res://scenes/maps/riptide.tscn"
	var world := RaidWorld.new()
	root.add_child(world)
	for i in 6:
		await physics_frame
	var spawner: EnemySpawner = world.raid.get_node("EnemySpawner")
	spawner.set_physics_process(false)
	var space: PhysicsDirectSpaceState3D = spawner.get_world_3d().direct_space_state
	var no_go: Array[Vector3] = []
	for marker in spawner.get_children():
		if marker.get_meta("boss_start", false):
			no_go.append(marker.global_position)
	var loot: Array[Vector3] = []
	for box: Node3D in RaidScope.nodes(world.raid, &"loot_containers"):
		if box.has_meta("locked"):
			no_go.append(box.global_position)
		else:
			loot.append(AINav.closest(spawner, box.global_position))
	var ground: Array[Vector3] = []
	for i in SAMPLES:
		ground.append(AINav.random_point(spawner))
	# (the spots the raid starts from come first, then beside loot, then the best hidden ground)
	var picked := {}
	var all: Array[Vector3] = []
	var keep := func(at: Vector3, zone: String) -> void:
		picked.get_or_add(zone, []).append(at)
		all.append(at)
	for marker in spawner.get_children():
		if marker is Marker3D and marker.get_meta("zone", "") in ["Landing North", "Landing", "Landing South", "Deck Fore", "Deck", "Tower", "Hold", "Lab"] \
				and not marker.get_meta("boss_start", false) and _in_zone(spawner, marker.global_position, marker.get_meta("zone")):
			keep.call(marker.global_position, marker.get_meta("zone"))
	var ranked: Array[Array] = []
	for i in loot.size() + ground.size():
		var at: Vector3 = loot[i] if i < loot.size() else ground[i - loot.size()]
		if not _stands(space, at) or Stairs.covers(Stairs.of(spawner), at) or no_go.any(func(n: Vector3) -> bool: return n.distance_to(at) < 9.0):
			continue
		ranked.append([_open(space, at) - (0.15 if i < loot.size() else 0.0), at])
	ranked.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var from := AINav.closest(spawner, Vector3(-95, 2.5, -8))
	var lost := 0
	for r in ranked:
		var at: Vector3 = r[1]
		if float(r[0]) > 0.45 or all.any(func(o: Vector3) -> bool: return Vector3(o.x - at.x, (o.y - at.y) * 3.0, o.z - at.z).length() < APART):
			continue
		var zone := _zone_at(spawner, at)
		if zone == "":
			continue
		var path := AINav.path(spawner, at, from)
		if path.size() < 2 or path[-1].distance_to(from) > 2.0:
			lost += 1
			continue
		keep.call(Vector3(snappedf(at.x, 0.1), snappedf(spawner.on_floor(at).y + 0.05, 0.05), snappedf(at.z, 0.1)), zone)
	print("ARRIVAL_SPOTS = {")
	for zone: String in picked:
		var line := '    "%s": [' % zone
		for p: Vector3 in picked[zone]:
			var spot := "(%s, %s, %s), " % [snappedf(p.x, 0.1), snappedf(p.y, 0.05), snappedf(p.z, 0.1)]
			if line.length() + spot.length() > 125:
				print(line.strip_edges(false, true))
				line = "        "
			line += spot
		print(line.trim_suffix(", ") + "],")
	print("}\n# %d places (%s), %d with no way there" % [all.size(), ", ".join(picked.keys().map(func(z: String) -> String: return "%s %d" % [z, picked[z].size()])), lost])
	quit()


## Room for a body, a floor under it, no water or ledge.
func _stands(space: PhysicsDirectSpaceState3D, at: Vector3) -> bool:
	var body := CapsuleShape3D.new()
	body.radius = 0.5
	body.height = 1.9
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = body
	q.collision_mask = 1
	var floor_hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3(0, 0.5, 0), at + Vector3(0, -0.8, 0), 1))
	if floor_hit.is_empty():
		return false
	q.transform = Transform3D(Basis(), (floor_hit.position as Vector3) + Vector3(0, 0.1 + body.height / 2.0, 0))
	return space.intersect_shape(q, 1).is_empty()


## How much of the ground round it sees it: the share of 24 lines, 25 m out at eye height, with nothing in the way.
func _open(space: PhysicsDirectSpaceState3D, at: Vector3) -> float:
	var clear := 0
	for i in 24:
		var out := Vector3(25, 0, 0).rotated(Vector3.UP, i * TAU / 24.0)
		if space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3(0, 1.4, 0), at + out + Vector3(0, 1.6, 0), 1)).is_empty():
			clear += 1
	return clear / 24.0


## The AI zone a place belongs to ("" for none): the shore by the nearest landing, the ship by deck.
func _zone_at(spawner: EnemySpawner, at: Vector3) -> String:
	var name := ""
	if at.x < 25.0:
		var best := INF
		for zone: Dictionary in spawner.zones:
			var gap := Vector2(at.x - zone.center.x, at.z - zone.center.z).length() - float(zone.radius)
			if String(zone.name).begins_with("Landing") and gap < minf(best, 0.0) and absf(at.y - zone.center.y) < 4.0:
				best = gap
				name = zone.name
		return name
	if at.y < -10.0:
		name = "Lab"
	elif at.y < 0.0:
		name = "Hold"
	elif at.z > 68.0:
		name = "Tower"
	else:
		name = "Deck Fore" if at.z < -28.0 else "Deck"
	return name if _in_zone(spawner, at, name) else ""


func _in_zone(spawner: EnemySpawner, at: Vector3, name: String) -> bool:
	return spawner.zones.any(func(z: Dictionary) -> bool:
		return z.name == name and Vector2(at.x - z.center.x, at.z - z.center.z).length() < float(z.radius))
