extends SceneTree
## Finds where the park's sniper scavs move about (0.43.1, scripts/sniper_scout.gd): for each place in NESTS, its lookouts (walkable,
## floor all round, the most open ground in view, apart from each other) and the spots out of sight close by where they rest and
## fall back to. Prints them as Python lines for SNIPER_SPOTS in tools/gen_park.py. Run it again when one of these places changes:
##   godot --headless --fixed-fps 60 -s tools/park_sniper_spots.gd

const HALF := 180.0
const REACH := 108.0
## name: [layout u0, v0, u1, v1, floor y, least distance between two lookouts, grid step]
const NESTS := {
	"Lift Hill": [55.9, 44, 64, 61, 21.0, 2.8, 0.6], "Sky Wheel": [286, 155, 298, 176, 24.0, 2.8, 0.6],
	"Clock Tower": [186, 297, 194, 314, 16.0, 2.2, 0.5], "Slide Tower": [300, 242, 316, 262, 12.0, 2.8, 0.6],
	"Hotel North": [4, 100, 26, 165, 11.0, 6.0, 0.8], "Hotel South": [4, 166, 26, 246, 7.5, 6.0, 0.8],
	"Haunted House": [36, 206, 76, 246, 5.25, 6.0, 1.0], "Coaster Station": [98, 133, 122, 157, 4.5, 4.0, 0.8],
}


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	RaidMap.scene_path = String(RaidMap.MAPS[2][1])
	var world := RaidWorld.new()
	root.add_child(world)
	for i in 60:
		await physics_frame
	var raid := world.raid as Node3D
	for n in RaidScope.nodes(raid, &"enemies"):
		n.queue_free()
	await physics_frame
	var space := raid.get_world_3d().direct_space_state
	var ground: Array[Vector3] = []
	for x in range(-176, 150, 6):
		for z in range(-160, 178, 6):
			var h := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x, 60, z), Vector3(x, -3, z), 1))
			if not h.is_empty() and h.position.y < 0.7 and AINav.closest(raid, h.position).distance_to(h.position) < 0.8:
				ground.append(h.position)
	for title: String in NESTS:
		var b: Array = NESTS[title]
		var spots := []   # [ground it sees, position, mean direction of what it sees, ground it sees kneeling]
		var u := float(b[0]) + 0.5
		while u < float(b[2]):
			var v := float(b[1]) + 0.5
			while v < float(b[3]):
				var at := _stand(raid, space, Vector3(u - HALF, float(b[4]), v - HALF))
				if at != Vector3.INF:
					var n := 0
					var low := 0   # (kneeling there)
					var way := Vector3.ZERO
					for g in ground:
						if g.distance_to(at) < REACH and space.intersect_ray(PhysicsRayQueryParameters3D.create(
								at + Vector3(0, 1.65, 0), g + Vector3(0, 1.2, 0), 1 | Door.LAYER)).is_empty():
							n += 1
							way += Vector3(g.x - at.x, 0, g.z - at.z).normalized()
							low += int(space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3(0, 1.1, 0), g + Vector3(0, 1.2, 0),
								1 | Door.LAYER)).is_empty())
					spots.append([n, at, way.normalized(), low])
				v += float(b[6])
			u += float(b[6])
		spots.sort_custom(func(x: Array, y: Array) -> bool: return x[0] > y[0])
		if spots.is_empty():
			print("# ", title, ": nothing to stand on")
			continue
		var best: int = spots[0][0]
		var looks := []
		for s: Array in spots:
			if s[0] >= best * 0.3 and looks.size() < 6 and looks.all(func(o: Array) -> bool: return o[1].distance_to(s[1]) >= float(b[5])) \
					and (looks.is_empty() or _walk(raid, looks[0][1], s[1]) < 60.0):
				looks.append(s)
		var rests := []
		spots.sort_custom(func(x: Array, y: Array) -> bool: return x[3] < y[3])   # (the best hidden first)
		for s: Array in spots:
			if s[3] <= best * 0.15 and rests.size() < 6 and rests.all(func(o: Array) -> bool: return o[1].distance_to(s[1]) >= float(b[5])) \
					and looks.any(func(o: Array) -> bool: return _walk(raid, o[1], s[1]) < 14.0):
				rests.append(s)
		var show := func(list: Array, faces: bool) -> String:
			return ", ".join(list.map(func(s: Array) -> String:
				return ("(%.1f, %.1f, %.2f, %.2f)" % [s[1].x + HALF, s[1].z + HALF, s[2].x, s[2].z]) if faces else "(%.1f, %.1f)" % [s[1].x + HALF, s[1].z + HALF]))
		print('    ("%s", %s,\n     [%s],\n     [%s]),   # sees %s, rests %s of %d' % [title, String.num(b[4]), show.call(looks, true), show.call(rests, false),
			looks.map(func(s: Array) -> int: return s[0]), rests.map(func(s: Array) -> int: return s[3]), ground.size()])
	quit(0)


## The floor at `at` if someone can stand there with floor (or a wall or rail) all round, else INF.
func _stand(raid: Node3D, space: PhysicsDirectSpaceState3D, at: Vector3) -> Vector3:
	var down := func(p: Vector3) -> Dictionary: return space.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3(0, 1.0, 0), p - Vector3(0, 0.6, 0), 1))
	var h: Dictionary = down.call(at)
	if h.is_empty() or h.normal.y < 0.95 or absf(h.position.y - at.y) > 0.3:
		return Vector3.INF
	var c := AINav.closest(raid, h.position)
	if Vector2(c.x - at.x, c.z - at.z).length() > 0.25 or absf(c.y - at.y) > 0.8:
		return Vector3.INF
	for i in 8:
		if (down.call(at + Vector3(0.9, 0, 0).rotated(Vector3.UP, i * TAU / 8.0)) as Dictionary).is_empty():
			var out := Vector3(0.9, 0, 0).rotated(Vector3.UP, i * TAU / 8.0)
			if space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3(0, 0.6, 0), at + Vector3(0, 0.6, 0) + out, 1)).is_empty():
				return Vector3.INF
	return h.position


func _walk(raid: Node3D, a: Vector3, b: Vector3) -> float:
	var way := AINav.path(raid, a, b)
	return AINav.path_length(way) if way.size() > 1 and way[-1].distance_to(b) < 1.0 else INF
