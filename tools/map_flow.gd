extends SceneTree
## Map design numbers (0.42 map review): writes a map's walkable polygons, ladders, spawns, extracts, loot and enemy
## spots to <out>_<map>.json for tools/map_flow.py (dead ends, chokepoints, walking routes), and checks the landing at
## the top of every ladder: how far you can walk straight on before something your own size is in the way, and
## whether there's a way on wide enough to turn round in.
##   godot --headless -s tools/map_flow.gd -- map=riptide out=/tmp/flow

const SOLID := 1 | 128 | 512     # the world, bars, props: what stops a player
const CELL := 0.2
const REACH := 6.0               # metres round the landing looked at
const TIGHT := 0.4               # a player's radius
const EASY := 0.6                # room to walk without rubbing the walls (a 1.2 m gap)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var map := "riptide"
	var out := "/tmp/flow"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("map="): map = a.substr(4)
		if a.begins_with("out="): out = a.substr(4)
	RaidMap.scene_path = "res://scenes/maps/%s.tscn" % map
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	var baker: NavBaker = null
	for n in main.find_children("*", "NavigationRegion3D", true, false):
		if n is NavBaker: baker = n
	if not baker.is_baked: await baker.baked
	for i in 4: await physics_frame
	var data := {"map": map, "verts": [], "polys": [], "ladders": [], "spawns": [], "extracts": [], "loot": [], "enemies": []}
	var mesh := baker.navigation_mesh
	for v in mesh.get_vertices(): data.verts.append([v.x, v.y, v.z])
	for i in mesh.get_polygon_count(): data.polys.append(Array(mesh.get_polygon(i)))
	for l in main.find_children("*", "Ladder", true, false):
		var landing := _landing(l)
		var foot: Vector3 = l.global_position + l.into() * -0.6
		var top: Vector3 = l.global_position + l.into() * 0.9 + Vector3.UP * l.height
		data.ladders.append({"name": String(l.name), "place": String(l.get_meta(&"place", "")), "foot": _v(foot),
				"top": _v(top), "height": l.height, "landing": landing})
	for m in main.get_node("PlayerSpawns").get_children(): data.spawns.append([String(m.name)] + _v(m.global_position))
	for z in main.find_children("*", "ExtractZone", true, false):
		data.extracts.append([String(z.name)] + _v(z.global_position) + [z.needs_power])
	for c in main.get_node("Loot").get_children():
		if c is Node3D: data.loot.append([String(c.name)] + _v(c.global_position))
	for m in main.find_children("*", "Marker3D", true, false):
		if m.get_parent().name == "EnemySpawner": data.enemies.append([String(m.name)] + _v(m.global_position))
	# which spawns have a clear line to each other
	var space := root.get_world_3d().direct_space_state
	var seen := []
	var spawns := main.get_node("PlayerSpawns").get_children()
	for i in spawns.size():
		for j in range(i + 1, spawns.size()):
			var q := PhysicsRayQueryParameters3D.create(spawns[i].global_position + Vector3.UP * 1.6, spawns[j].global_position + Vector3.UP * 1.3, 1 | 16)
			if space.intersect_ray(q).is_empty(): seen.append([String(spawns[i].name), String(spawns[j].name)])
	data["spawns_see"] = seen
	var f := FileAccess.open("%s_%s.json" % [out, map], FileAccess.WRITE)
	f.store_string(JSON.stringify(data))
	f.close()
	print("FLOW %s: %d polygons, %d ladders" % [map, data.polys.size(), data.ladders.size()])
	quit(0)


func _v(p: Vector3) -> Array:
	return [snappedf(p.x, 0.01), snappedf(p.y, 0.01), snappedf(p.z, 0.01)]


## {ahead: metres clear straight on, tight: m² a player reaches within REACH, easy: m² with room to spare}
func _landing(l: Node3D) -> Dictionary:
	var fwd: Vector3 = l.into()
	var start: Vector3 = l.global_position + fwd * 0.9 + Vector3.UP * l.height
	var ahead := 0.0
	while ahead < REACH and _stands(start + fwd * ahead, TIGHT): ahead += CELL
	return {"ahead": snappedf(ahead, 0.1), "tight": _flood(start, TIGHT), "easy": _flood(start, EASY)}


func _flood(start: Vector3, radius: float) -> float:
	var n := int(REACH / CELL)
	# (a landing right on an edge: the nearest spot with room within half a metre)
	var first := Vector2i(999, 999)
	for r in 4:
		for x in range(-r, r + 1):
			for z in range(-r, r + 1):
				if first.x == 999 and _stands(start + Vector3(x, 0, z) * CELL, radius): first = Vector2i(x, z)
	if first.x == 999: return 0.0
	var seen := {first: true}
	var todo := [first]
	while not todo.is_empty():
		var c: Vector2i = todo.pop_back()
		for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var k: Vector2i = c + d
			if seen.has(k) or k.length() > n: continue
			if _stands(start + Vector3(k.x, 0, k.y) * CELL, radius):
				seen[k] = true
				todo.append(k)
	return snappedf(seen.size() * CELL * CELL, 0.1)


func _stands(p: Vector3, radius: float) -> bool:
	var space := root.get_world_3d().direct_space_state
	var down := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.6, p + Vector3.DOWN * 0.6, SOLID)
	var hit := space.intersect_ray(down)
	if hit.is_empty(): return false
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = 1.3
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.transform = Transform3D(Basis(), hit.position + Vector3.UP * (0.45 + 0.65))
	q.collision_mask = SOLID
	return space.intersect_shape(q, 1).is_empty()
