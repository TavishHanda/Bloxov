extends SceneTree
## Shapes the Frontlines waterfall (the secret room's curtain) and the foam at its foot, and saves them over
## assets/meshes/waterfall_sheet.tres and waterfall_splash.tres. The water runs over the overhang's rock, drops off its
## rim and hangs round it in a U whose ends reach the cliff, so the doorway behind can't be seen from the side either.
## It measures the drawn rock, so re-run it after the cliff's model changes (make_outdoor.py, cave_room), then import:
##   godot --headless -s tools/make_waterfall.gd
## It also writes art_source/waterfall_sight.json: thin boxes along the same curtain that only the AI's sight checks, so
## enemies can't see through the water either (shots still pass). gen_old_bloxov.py puts them on the map: run it after.
## The look and the movement are assets/shaders/waterfall.gdshader. No collision: you walk through it.
##   UV: metres along the rim, metres down the water. UV2.x: where the rim is on UV.y. UV2.y: 0 in the middle, 1 at the ends.
##   The foam's UV: metres along the rim, 0-1 outward (or up). UV2.x: 1 on dry ground. UV2.y: 0 lying on the pool, 1 standing spray.

const AT := Vector3(-167.1, 0.0, 47.2)
## The rim seen from above, from the cliff north of the door round to the cliff south of it (x, z).
const RIM: Array[Vector2] = [Vector2(-168.55, 44.35), Vector2(-167.75, 44.3), Vector2(-166.95, 44.45), Vector2(-166.4, 44.95),
	Vector2(-166.2, 45.7), Vector2(-166.13, 46.5), Vector2(-166.1, 47.3), Vector2(-166.16, 48.1), Vector2(-166.25, 48.9),
	Vector2(-166.55, 49.65), Vector2(-167.1, 50.05), Vector2(-167.8, 50.2), Vector2(-168.55, 50.2)]
const COLUMNS := 32
const OVER := 5        # rows over the rock
const DOWN := 6        # rows falling
const FOAM := 20        # columns of foam
const FOOT := -0.72    # (just under the pool)
const POOL := -0.505   # (the foam, just over the water)
const WATER := -0.55
const SIGHT_TOP := 3.3    # (the water has no gaps below this, and there's only cliff behind it above)
const SIGHT_STEP := 2     # columns to a box
const SIGHT_THICK := 0.16
const THROW := 0.16    # how far out it lands, for each root metre it falls

var _rock: TriangleMesh
var _ground: BoxMap


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var map := (load("res://scenes/maps/old_bloxov.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(map)
	await process_frame
	_rock = _rock_near(map)
	_ground = map.get_node("Level/Blocks") as BoxMap
	var sheet_at := (map.get_node("Level/WaterfallSheet") as Node3D).global_transform.affine_inverse()
	var splash_at := (map.get_node("Level/WaterfallSplash") as Node3D).global_transform.affine_inverse()
	_save(_sheet(sheet_at), "waterfall_sheet", "waterfall")
	_save(_splash(splash_at), "waterfall_splash", "waterfall_splash")
	quit()


func _rock_near(map: Node3D) -> TriangleMesh:
	var box := AABB(Vector3(-171, -2, 41), Vector3(7, 12, 13))
	var faces := PackedVector3Array()
	for m: MeshInstance3D in map.find_children("*", "MeshInstance3D", true, false):
		if m.mesh == null or String(m.name).begins_with("Waterfall") or not (m.global_transform * m.get_aabb()).intersects(box):
			continue
		var f := m.mesh.get_faces()
		for i in range(0, f.size(), 3):
			var a := m.global_transform * f[i]
			var b := m.global_transform * f[i + 1]
			var c := m.global_transform * f[i + 2]
			if AABB(a, Vector3.ZERO).expand(b).expand(c).intersects(box):
				faces.append_array([a, b, c])
	var mesh := TriangleMesh.new()
	mesh.create_from_faces(faces)
	return mesh


## The rim as evenly spaced points with a few folds in it: [position, outward, metres along].
func _rim(count: int, folds: float) -> Array:
	var curve := Curve2D.new()
	for i in RIM.size():
		var t := (RIM[mini(i + 1, RIM.size() - 1)] - RIM[maxi(i - 1, 0)]) / 6.0
		curve.add_point(RIM[i], -t, t)
	var out := []
	var length := curve.get_baked_length()
	for i in count + 1:
		var d := length * i / count
		var p := curve.sample_baked(d, true)
		var along := (curve.sample_baked(minf(d + 0.1, length), true) - curve.sample_baked(maxf(d - 0.1, 0.0), true)).normalized()
		var n := Vector2(along.y, -along.x)
		var fold := sin(d * 5.3 + 0.6) * 0.5 + sin(d * 9.1 + 2.0) * 0.35 + sin(d * 2.3) * 0.4
		out.append([p + n * fold * folds, n, d])
	return out


func _top(p: Vector2) -> float:
	var best := -9.0
	for o: Vector2 in [Vector2.ZERO, Vector2(0.2, 0), Vector2(-0.2, 0), Vector2(0, 0.2), Vector2(0, -0.2),
			Vector2(0.15, 0.15), Vector2(-0.15, 0.15), Vector2(0.15, -0.15), Vector2(-0.15, -0.15)]:
		var hit := _rock.intersect_ray(Vector3(p.x + o.x, 12.0, p.y + o.y), Vector3.DOWN)
		if not hit.is_empty():
			best = maxf(best, (hit["position"] as Vector3).y)
	return best


func _sheet(to_local: Transform3D) -> ArrayMesh:
	var rim := _rim(COLUMNS, 0.07)
	var length: float = rim[-1][2]
	# over the rock: from the middle of its top out to the rim, never uphill, a little above the stone
	var tops := []
	for i in COLUMNS + 1:
		var p: Vector2 = rim[i][0]
		var from := Vector2(-168.75, lerpf(p.y, AT.z, 0.28))
		var heights := PackedFloat32Array()
		var low := 4.9
		var side: float = absf(float(rim[i][2]) / length * 2.0 - 1.0)
		var cap := lerpf(6.72, 5.5, smoothstep(0.35, 0.95, side))   # (lower toward its ends: there the cliff's rocks cover it)
		for k in range(OVER, -1, -1):
			low = maxf(low, minf(_top(from.lerp(p, float(k) / OVER)) + 0.07, cap))
			heights.append(low)
		heights.reverse()
		tops.append([from, heights, side])
	var grid := []
	for i in COLUMNS + 1:
		var p: Vector2 = rim[i][0]
		var n: Vector2 = rim[i][1]
		var from: Vector2 = tops[i][0]
		var row := []
		for k in OVER + 1:
			var y := 0.0
			var w := 0.0
			for j in range(maxi(i - 1, 0), mini(i + 2, COLUMNS + 1)):   # (smoothed across, but never under the rock)
				y += float(tops[j][1][k])
				w += 1.0
			y = maxf(y / w, float(tops[i][1][k]))
			var q := from.lerp(p, float(k) / OVER)
			row.append(Vector3(q.x, y, q.y))
		var lip: Vector3 = row[-1]
		for k in range(1, DOWN + 1):
			var y := lerpf(lip.y, FOOT, pow(float(k) / DOWN, 1.35))
			var out := p + n * THROW * sqrt(lip.y - y) * smoothstep(0.0, 1.6, minf(float(rim[i][2]), length - float(rim[i][2])))
			var hit := _rock.intersect_ray(Vector3(out.x + n.x * 2.0, y, out.y + n.y * 2.0), Vector3(-n.x, 0.0, -n.y))
			if not hit.is_empty() and y > 3.5 and tops[i][2] < 0.62:   # (never behind a corner of the overhang)
				var clear := 2.0 - (hit["position"] as Vector3).distance_to(Vector3(out.x + n.x * 2.0, y, out.y + n.y * 2.0))
				if clear > -0.08:
					out += n * minf(clear + 0.08, 0.5)
			row.append(Vector3(out.x, y, out.y))
		grid.append(row)
	_save_sight(grid)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in COLUMNS + 1:
		var s := 0.0
		var lip_s := 0.0
		for k in OVER:
			lip_s += (grid[i][k] as Vector3).distance_to(grid[i][k + 1])
		for k in OVER + DOWN + 1:
			if k > 0:
				s += (grid[i][k] as Vector3).distance_to(grid[i][k - 1])
			st.set_uv(Vector2(rim[i][2], s))
			st.set_uv2(Vector2(lip_s, absf(float(rim[i][2]) / length * 2.0 - 1.0)))
			st.add_vertex(to_local * (grid[i][k] as Vector3))
	_quads(st, COLUMNS, OVER + DOWN, 0)
	st.generate_normals()
	print("rim %.1f m, highest %.2f" % [length, grid.map(func(r: Array) -> float: return r[0].y).max()])
	return st.commit()


## The boxes the AI can't see through, two high, each along a stretch of the curtain: [x, y, z, size x, y, z, yaw].
func _save_sight(grid: Array) -> void:
	var boxes := []
	var middle := (FOOT + SIGHT_TOP) / 2.0
	for tier: Vector2 in [Vector2(FOOT, middle), Vector2(middle, SIGHT_TOP)]:
		var y := (tier.x + tier.y) / 2.0
		for i in range(0, COLUMNS, SIGHT_STEP):
			var a := _at_height(grid[i], y)
			var b := _at_height(grid[i + SIGHT_STEP], y)
			var along := b - a
			boxes.append([(a.x + b.x) / 2.0, y, (a.z + b.z) / 2.0, along.length() + SIGHT_THICK, tier.y - tier.x + 0.2, SIGHT_THICK,   # (the two rows overlap: no slit between them)
				rad_to_deg(atan2(-along.z, along.x))].map(func(v: float) -> float: return snappedf(v, 0.001)))
	var file := FileAccess.open("res://art_source/waterfall_sight.json", FileAccess.WRITE)
	file.store_string("[\n" + ",\n".join(boxes.map(func(b: Array) -> String: return JSON.stringify(b))) + "\n]\n")
	print("waterfall_sight ", boxes.size(), " boxes")


## Where a column of the falling water is at this height.
func _at_height(column: Array, y: float) -> Vector3:
	for k in range(OVER, column.size() - 1):
		var up: Vector3 = column[k]
		var down: Vector3 = column[k + 1]
		if y <= up.y and y >= down.y:
			return up.lerp(down, (up.y - y) / (up.y - down.y))
	return column[-1]


## The foam: a skirt lying on the pool round the foot, and two rings of spray standing in it.
func _splash(to_local: Transform3D) -> ArrayMesh:
	var rim := _rim(FOAM, 0.03)
	var length: float = rim[-1][2]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var base := 0
	# (inner edge out from the rim, outer edge, its height)
	for ring: Vector3 in [Vector3(-0.15, 1.9, 0.0), Vector3(0.52, 0.85, 0.75), Vector3(0.8, 1.2, 0.42)]:
		var rows := 1 if ring.z > 0.0 else 4
		for i in FOAM + 1:
			var d: float = rim[i][2]
			var ends := smoothstep(0.0, 1.6, minf(d, length - d))   # (narrower at the cliff)
			var p: Vector2 = rim[i][0]
			var n: Vector2 = rim[i][1]
			for k in rows + 1:
				var t := float(k) / rows
				var q := p + n * lerpf(ring.x, ring.y, t) * lerpf(0.45, 1.0, ends)
				st.set_uv(Vector2(d, t))
				st.set_uv2(Vector2(maxf(_dry(q), 1.0 - smoothstep(0.1, 0.4, ends)), 1.0 if ring.z > 0.0 else 0.0))
				st.set_normal(to_local.basis * Vector3.UP)
				st.add_vertex(to_local * Vector3(q.x, POOL + (ring.z * t * lerpf(0.6, 1.0, ends) - 0.05 if ring.z > 0.0 else 0.0), q.y))
		_quads(st, FOAM, rows, base)
		base += (FOAM + 1) * (rows + 1)
	return st.commit()


## 1 where the ground comes up to the water (no foam on the bank), 0 in the pool.
func _dry(p: Vector2) -> float:
	return smoothstep(WATER - 0.2, WATER - 0.04, _ground.ground_height(Vector3(p.x, 0.0, p.y)))


func _quads(st: SurfaceTool, across: int, down: int, base: int) -> void:
	for i in across:
		for k in down:
			var a := base + i * (down + 1) + k
			var b := a + down + 1
			for v in [a, a + 1, b, b, a + 1, b + 1]:
				st.add_index(v)


func _save(mesh: ArrayMesh, file: String, material: String) -> void:
	mesh.surface_set_material(0, load("res://assets/materials/%s.tres" % material))
	mesh.resource_name = file
	var err := ResourceSaver.save(mesh, "res://assets/meshes/%s.tres" % file)
	print(file, " ", mesh.surface_get_array_index_len(0) / 3, " triangles", "" if err == OK else " NOT SAVED")
