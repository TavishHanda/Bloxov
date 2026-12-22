extends SceneTree
## Finds the spots inside the park's buildings where its AI starts and patrols (0.40.66): walkable, under a roof on all
## sides, reachable from the hub on foot, spread out. Prints them as Python lines for INDOOR_SPOTS in tools/gen_park.py.
## Run it again when a building in BUILDINGS moves or changes inside:
##   godot --headless --fixed-fps 60 -s tools/park_indoor_spots.gd

const HALF := 180.0
## name: [AI zone ("" = only the roamers go there), layout u0, v0, u1, v1, most spots, floors (y)...]
const BUILDINGS := {
	"Food Court West": ["Hub", 156, 196, 172, 206, 3, 0.0],
	"Food Court East": ["Hub", 188, 196, 204, 206, 3, 0.0],
	"Theater": ["Hub", 166, 226, 194, 248, 5, 0.0],
	"Saloon": ["Frontier", 134, 252, 152, 266, 4, 0.0],
	"Sheriff": ["Frontier", 98, 248, 112, 260, 3, 0.0],
	"Arcade": ["Frontier", 82, 238, 96, 248, 3, 0.0],
	"Photo Studio": ["Frontier", 140, 218, 158, 230, 4, 0.0],
	"Candy Shop": ["Frontier", 151, 240, 165, 250, 3, 0.0],
	"Prize Shop": ["Midway", 256, 194, 274, 205, 4, 0.0],
	"Gift Shop": ["Gate", 156, 300, 174, 311, 4, 0.0],
	"Ticket Office": ["Gate", 194, 300, 204, 311, 3, 0.0],
	"Coaster Station": ["Volt", 98, 127, 122, 143, 5, 0.0],
	"Haunted House": ["Haunted", 36, 206, 76, 246, 8, 0.0, 4.0],
	"First Aid": ["Splash", 266, 292, 288, 301, 4, 0.0],
	"Changing Rooms": ["Splash", 296, 286, 312, 300, 4, 0.0],
	"Hotel": ["Hotel", 4, 90, 26, 260, 14, 0.0, 4.0],
	"Workshop": ["Backlot", 250, 72, 278, 104, 5, 0.0],
	"Control Room": ["Backlot", 252, 38, 284, 62, 6, 0.0],
	"Warehouse": ["Backlot", 290, 36, 324, 62, 5, 0.0],
	"Staff Offices": ["Backlot", 294, 74, 324, 100, 6, 0.0, 4.0],
	"Wheel Hut": ["", 284, 184, 306, 192, 3, 0.0],
	"Shooting Gallery": ["", 296, 132, 314, 146, 4, 0.0],
}


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	seed(7)
	RaidMap.scene_path = String(RaidMap.MAPS[2][1])
	var world := RaidWorld.new()
	root.add_child(world)
	for i in 60:
		await physics_frame
	var raid := world.raid as Node3D
	var hub := AINav.closest(raid, Vector3(180 - HALF, 0, 160 - HALF))
	for title: String in BUILDINGS:
		var b: Array = BUILDINGS[title]
		var found: Array[Vector3] = []
		for y: float in b.slice(6):
			var u := float(b[1]) + 0.8
			while u < float(b[3]):
				var v := float(b[2]) + 0.8
				while v < float(b[4]):
					var want := Vector3(u - HALF, y + 0.1, v - HALF)
					var at := AINav.closest(raid, want)
					if at.distance_to(want) < 0.6 and _roofed(raid, at) and _room_round(raid, at) and _reach(raid, hub, at):
						found.append(at)
					v += 1.3
				u += 1.3
		# (the most spread-out ones: each next one is the farthest from those already picked)
		var picked: Array[Vector3] = []
		while picked.size() < int(b[5]) and not found.is_empty():
			var best := found[0]
			var best_d := -1.0
			for p in found:
				var d := INF
				if picked.is_empty():   # (the first: nearest the middle)
					d = 1e6 - p.distance_to(Vector3((b[1] + b[3]) / 2.0 - HALF, 0, (b[2] + b[4]) / 2.0 - HALF))
				for q in picked:
					d = minf(d, p.distance_to(q))
				if d > best_d:
					best_d = d
					best = p
			if best_d < 3.0:
				break
			picked.append(best)
		var spots := picked.map(func(p: Vector3) -> String:
			return "(%.1f, %.1f, %.1f)" % [p.x + HALF, p.z + HALF, 4.0 if p.y > 2.5 else 0.0])
		print('    "%s": ("%s", [%s]),   # %d walkable' % [title, b[0], ", ".join(spots), found.size()])
	quit(0)


func _roofed(raid: Node3D, at: Vector3) -> bool:
	var space := raid.get_world_3d().direct_space_state
	for off: Vector3 in [Vector3.ZERO, Vector3(1.2, 0, 0), Vector3(-1.2, 0, 0), Vector3(0, 0, 1.2), Vector3(0, 0, -1.2)]:
		var up := at + Vector3(0, 1.2, 0) + off
		if space.intersect_ray(PhysicsRayQueryParameters3D.create(up, up + Vector3(0, 12, 0), 1)).is_empty():
			return false
	return true


## Not squeezed into a corner or against a wall.
func _room_round(raid: Node3D, at: Vector3) -> bool:
	var space := raid.get_world_3d().direct_space_state
	var from := at + Vector3(0, 0.5, 0)
	for i in 8:
		var to := from + Vector3(1.0, 0, 0).rotated(Vector3.UP, i * TAU / 8.0)
		if not space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 1)).is_empty():
			return false
	return true


func _reach(raid: Node3D, from: Vector3, to: Vector3) -> bool:
	var way := AINav.path(raid, from, to)
	return not way.is_empty() and way[-1].distance_to(to) < 0.6
