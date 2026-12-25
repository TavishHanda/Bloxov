extends SceneTree
## Draws the floor plans the in-raid map (MapHUD) shows underground, from each map's real collision, so rooms, walls and
## stairs are always where they are in the raid. Re-run after changing anything underground:
##   godot --headless -s tools/gen_floor_plans.gd [-- layer=THE_WORKS]
## Writes assets/textures/floor_plans/<layer>.png, one per entry in MapHUD.LAYERS: PER_M pixels a metre, see-through
## where there's no floor. Lighter = higher. A spot counts as floor if you could stand there (HEADROOM) and get to it
## on foot from one of the layer's "start" spots (so walls, the sea bed and the tops of ceilings stay out).

const PER_M := 4
const HEADROOM := 1.5
## The most a step from one pixel to the next can go up or down (ramps and stairs are gentler).
const STEP := 0.55
const MASK := 1 | 512

const LOW := Color("6d6047")
const HIGH := Color("d8c594")
const WALL := Color("17150f")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var only := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("layer="):
			only = a.substr(6)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(MapHUD.PLANS.get_base_dir()))
	for map: Array in RaidMap.MAPS:
		var level := (load(map[1]) as PackedScene).instantiate() as Node3D
		var layers: Array = MapHUD.LAYERS.get(level.get_meta("map_name", ""), [])
		if layers.any(func(l: Dictionary) -> bool: return only == "" or only == MapHUD.plan_id(l)):
			root.add_child(level)
			for i in 4:
				await physics_frame
			for layer: Dictionary in layers:
				if only == "" or only == MapHUD.plan_id(layer):
					_plan(level, layer)
		level.free()
	quit()


func _plan(level: Node3D, layer: Dictionary) -> void:
	var space := level.get_world_3d().direct_space_state
	var offset := float((level.get_meta("minimap", {}) as Dictionary).get("offset", 0.0))
	var r: Array = layer["rect"]
	var w := int((r[2] - r[0]) * PER_M)
	var h := int((r[3] - r[1]) * PER_M)
	# Every spot you could stand on, at every height, per pixel.
	var floors: Array[PackedFloat32Array] = []
	floors.resize(w * h)
	var ray := PhysicsRayQueryParameters3D.new()
	ray.collision_mask = MASK
	ray.hit_from_inside = false
	var up := PhysicsRayQueryParameters3D.new()
	up.collision_mask = MASK
	up.hit_from_inside = true
	for j in h:
		for i in w:
			var x: float = r[0] + offset + (i + 0.5) / PER_M
			var z: float = r[1] + offset + (j + 0.5) / PER_M
			var found := PackedFloat32Array()
			var y: float = layer["y1"]
			var bottom := float(layer.get("bottom", layer["y0"]))
			for n in 12:
				ray.from = Vector3(x, y, z)
				ray.to = Vector3(x, bottom, z)
				var hit := space.intersect_ray(ray)
				if hit.is_empty():
					break
				var at: Vector3 = hit["position"]
				if (hit["normal"] as Vector3).y > 0.6:
					up.from = at + Vector3(0, 0.12, 0)
					up.to = at + Vector3(0, HEADROOM, 0)
					if space.intersect_ray(up).is_empty():
						found.append(at.y)
				y = at.y - 0.05
			floors[j * w + i] = found
	# Walk out from the start spots. A thin wall isn't seen from above (its top is in the ceiling, and the map's
	# collision has no inside), so each spot also needs room for a body at waist height.
	var body := PhysicsShapeQueryParameters3D.new()
	var ball := SphereShape3D.new()
	ball.radius = 0.17
	body.shape = ball
	body.collision_mask = MASK
	var shown := PackedFloat32Array()
	shown.resize(w * h)
	shown.fill(-INF)
	var seen := {}
	var queue: Array[Vector3] = []
	for s: Array in layer["start"]:
		var i := int((s[0] - r[0]) * PER_M)
		var j := int((s[1] - r[1]) * PER_M)
		for f in floors[j * w + i]:
			queue.append(Vector3(i, f, j))
	if queue.is_empty():
		push_error("gen_floor_plans: no floor at the start spots of %s" % layer["name"])
	while not queue.is_empty():
		var p: Vector3 = queue.pop_back()
		if seen.has(p):
			continue
		seen[p] = true
		body.transform.origin = Vector3(r[0] + offset + (p.x + 0.5) / PER_M, p.y + 1.0, r[1] + offset + (p.z + 0.5) / PER_M)
		if not space.intersect_shape(body, 1).is_empty():
			continue
		var k := int(p.z) * w + int(p.x)
		shown[k] = maxf(shown[k], p.y)
		for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var i := int(p.x) + d.x
			var j := int(p.z) + d.y
			if i < 0 or j < 0 or i >= w or j >= h:
				continue
			for f in floors[j * w + i]:
				if absf(f - p.y) <= STEP and not seen.has(Vector3(i, f, j)):
					queue.append(Vector3(i, f, j))
	# The shade: the height most of the place is at in the middle, a deeper floor darker, stairs up lighter.
	var heights := {}
	for f in shown:
		if f > -INF:
			heights[roundf(f)] = int(heights.get(roundf(f), 0)) + 1
	var usual := 0.0
	for f: float in heights:
		if int(heights[f]) > int(heights.get(usual, 0)):
			usual = f
	var image := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	for j in h:
		for i in w:
			var f := shown[j * w + i]
			if f > -INF:
				image.set_pixel(i, j, LOW.lerp(HIGH, clampf(0.62 + (f - usual) * 0.16, 0.0, 1.0)))
				continue
			# No floor: a dark line wherever it's beside some (walls, machines, posts, drops).
			var beside := false
			for dj in range(-2, 3):
				for di in range(-2, 3):
					if i + di >= 0 and j + dj >= 0 and i + di < w and j + dj < h and shown[(j + dj) * w + i + di] > -INF:
						beside = true
			if beside:
				image.set_pixel(i, j, WALL)
	var path := MapHUD.PLANS % MapHUD.plan_id(layer)
	image.save_png(ProjectSettings.globalize_path(path))
	print("%s: %d x %d, mostly at %.0f m" % [path, w, h, usual])
