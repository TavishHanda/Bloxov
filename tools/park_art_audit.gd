extends SceneTree
## Graphic-mistake finder for a map's art (map 3 art pass, 2026-12): loads a map scene on its own (no raid, no AI),
## gathers every drawn triangle (the BoxMap's boxes, ground, roads and water, every model MeshInstance3D and
## MultiMesh, with its material) and every collision shape, works out where a player can stand (a grid of floors,
## flood-filled from the spawns, loot and extracts over steps, drops, ladders and swims), then runs six checks:
##   zfight     coplanar overlapping faces a few mm apart in different colours (flicker)
##   walk       drawn surfaces 0..2 m above a reachable floor with no player collision within 5 cm (walk into them)
##   see        rays from reachable eyes that hit a culled back face (missing face, or seeing out of a piece),
##              and pinholes: an indoor ray that escapes while rays a hair either side hit the same piece
##   float      drawn pieces (or clumps of touching pieces) that touch nothing reaching down to the ground/water
##   uv         textured triangles stretched (one axis) or with a texel density far off the model's own
##   invisible  player collision in the reachable band with nothing drawn within 0.3 m
## and, on its own, `only=depth` (park sweep, 2026-12): do hitboxes match the picture? Rays from reachable eyes ask what
## is drawn first and what a player or a shot would hit first; the nearer one's distance to the other's surface is the
## miss. Writes <out>/depth.f32 (rays=N, near=metres), then `python3 tools/park_art_audit.py out=<out> stage=depth`
## (called from here) groups the misses by the piece they are on: "ghost" = drawn, nothing solid; "wall" = solid, not drawn.
## The geometry checks are numpy in tools/park_art_audit.py (called from here); this file does the loading,
## physics queries and pictures. Writes <out>/report.txt and <out>/findings.json (check, severity, world pos, what).
##   godot --headless -s tools/park_art_audit.gd -- [map=park] [only=zfight,walk,see,float,uv,invisible]
##       [model=<name>] [area=x0,z0,x1,z1] [out=/tmp/park_audit] [step=1.0] [reach=spawns|all]
##   pictures of the worst N: xvfb-run -a godot --rendering-driver opengl3 -s tools/park_art_audit.gd -- shots=N ...
## area is world x/z metres (Godot, origin in the middle; gen_park.py's layout u, v = x + 180, z + 180).
## map= any scenes/maps/<name>.tscn (riptide has models: use it to check the model path). Re-run after every art step.

const PLAYER_MASK := 1 | 16 | 128 | 256 | 512   # what stops a player (player.tscn's mask, less other bodies)
const DRAWN_LAYER := 1 << 19                     # the drawn triangles as ray targets (nothing else uses it)
const COVER_RADII := [0.05, 0.15, 0.35]

var out := "/tmp/park_audit"
var map_name := "park"
var args := {}
var map: Node3D
var space: PhysicsDirectSpaceState3D
# drawn surfaces (dumped for python): per surface [src, mat, vertex count, index count]
var surf_meta := PackedInt32Array()
var f_verts: FileAccess
var f_idx: FileAccess
var f_uv: FileAccess
var f_col: FileAccess
var srcs: Array = []          # {name, model, kind, ...}
var mats: Array = []          # {name, cull, alpha, tex, tw, th, albedo, tags}
var mat_ids := {}
var tex_ids := {}
var tri_count := 0
var body_offset := {}         # drawn ray body instance id -> first triangle id
var box_maps: Array[BoxMap] = []
var _edges := {}              # BoxMap -> its invisible edge walls (only=depth)
var body_faces := {}          # drawn ray body instance id -> its triangles (only=depth: front or back face)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var t0 := Time.get_ticks_msec()
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	out = args.get("out", out)
	map_name = args.get("map", map_name)
	DirAccess.make_dir_recursive_absolute(out)
	for f in DirAccess.get_files_at(out):
		if f.begins_with("tex_") or f.begins_with("q_") or f.begins_with("r_") or f.begins_with("shot_"):
			DirAccess.remove_absolute(out + "/" + f)
	root.size = Vector2i(1280, 720)
	var scene_path: String = args.get("scene", "res://scenes/maps/%s.tscn" % map_name)
	if scene_path.ends_with(".gd"):
		map = (load(scene_path) as GDScript).new()   # (a test map that builds itself)
	else:
		map = (load(scene_path) as PackedScene).instantiate()
	root.add_child(map)
	_add_loot_looks()
	for i in 4:
		await physics_frame
	space =map.get_world_3d().direct_space_state
	for n in map.find_children("*", "BoxMap", true, false):
		box_maps.append(n as BoxMap)
	_dump_drawn()
	_dump_collision()
	await physics_frame
	await physics_frame
	var t1 := Time.get_ticks_msec()
	print("park_art_audit: %d drawn triangles, %d sources, %d materials (%.1f s)" % [tri_count, srcs.size(), mats.size(), (t1 - t0) / 1000.0])
	_floors()
	var t2 := Time.get_ticks_msec()
	print("park_art_audit: floors (%.1f s)" % ((t2 - t1) / 1000.0))
	if String(args.get("only", "")) == "depth":
		_depth()
		var told: Array = []
		OS.execute("python3", ["-I", ProjectSettings.globalize_path("res://tools/park_art_audit.py"), "stage=depth", "out=" + out,
			"map=" + map_name], told, true)
		for line in told: printraw(line)
		quit(0)
		return
	# The python stages: each writes <out>/next.json, the physics queries it wants answered.
	var stage := 1
	var shots: Array = []
	while true:
		var py := ["-I", ProjectSettings.globalize_path("res://tools/park_art_audit.py"), "stage=%d" % stage]
		for k in args:
			py.append("%s=%s" % [k, args[k]])
		if not args.has("out"):
			py.append("out=" + out)
		var said: Array = []
		var code := OS.execute("python3", py, said, true)
		for s in said:
			printraw(s)
		if code != 0:
			push_error("park_art_audit.py stage %d failed (%d)" % [stage, code])
			quit(1)
			return
		var nxt: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(out + "/next.json"))
		if nxt.get("done", false):
			shots = nxt.get("shots", [])
			break
		var tq := Time.get_ticks_msec()
		for q: Dictionary in nxt.get("queries", []):
			_query(q)
		print("park_art_audit: stage %d queries (%.1f s)" % [stage, (Time.get_ticks_msec() - tq) / 1000.0])
		stage += 1
	print("park_art_audit: done in %.1f s -> %s/report.txt" % [(Time.get_ticks_msec() - t0) / 1000.0, out])
	if not shots.is_empty():
		if DisplayServer.get_name() == "headless":
			print("park_art_audit: shots= needs a renderer: xvfb-run -a godot --rendering-driver opengl3 ...")
		else:
			await _shots(shots)
	quit(0)


# --- Drawn triangles ----------------------------------------------------------------------------------------------

func _open_dump() -> void:
	f_verts = FileAccess.open(out + "/d_verts.f32", FileAccess.WRITE)
	f_idx = FileAccess.open(out + "/d_idx.i32", FileAccess.WRITE)
	f_uv = FileAccess.open(out + "/d_uv.f32", FileAccess.WRITE)
	f_col = FileAccess.open(out + "/d_col.f32", FileAccess.WRITE)


## One drawn surface: world vertices, indices (empty = in order), uvs and colours (resized to match).
func _surface(src: int, mat: int, v: PackedVector3Array, idx: PackedInt32Array, uv: PackedVector2Array,
		col: PackedColorArray) -> int:
	var n := (idx.size() if not idx.is_empty() else v.size()) / 3
	if n == 0:
		return 0
	if uv.size() != v.size():
		uv = PackedVector2Array()
		uv.resize(v.size())
	if col.size() != v.size():
		col = PackedColorArray()
		col.resize(v.size())
		col.fill(Color(1, 1, 1, 1))
	f_verts.store_buffer(v.to_byte_array())
	f_idx.store_buffer(idx.to_byte_array())
	f_uv.store_buffer(uv.to_byte_array())
	f_col.store_buffer(col.to_byte_array())
	surf_meta.append_array([src, mat, v.size(), idx.size()])
	tri_count += n
	return n


func _src(info: Dictionary) -> int:
	srcs.append(info)
	return srcs.size() - 1


func _mat(m: Material, fallback := "", tags: Array = []) -> int:
	var key := str(m.get_instance_id()) if m else "none:" + fallback
	if mat_ids.has(key):
		return mat_ids[key]
	var info := {"name": fallback, "cull": 1, "alpha": false, "tex": "", "tw": 0, "th": 0,
		"albedo": [1.0, 1.0, 1.0], "tags": tags, "vcol": true}
	if m:
		info["name"] = (m.resource_path.get_file() + ":" + m.resource_name).trim_prefix(":") if m.resource_path or m.resource_name else fallback
		if info["name"] == "":
			info["name"] = fallback if fallback else m.get_class()
	var tex: Texture2D = null
	if m is BaseMaterial3D:
		var b := m as BaseMaterial3D
		info["cull"] = 1 if b.cull_mode == BaseMaterial3D.CULL_BACK else (2 if b.cull_mode == BaseMaterial3D.CULL_FRONT else 0)
		info["alpha"] = b.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED
		info["albedo"] = [b.albedo_color.r, b.albedo_color.g, b.albedo_color.b]
		info["vcol"] = b.vertex_color_use_as_albedo
		tex = b.albedo_texture
	elif m is ShaderMaterial and (m as ShaderMaterial).shader:
		var code := (m as ShaderMaterial).shader.code
		info["cull"] = 0 if code.contains("cull_disabled") else (2 if code.contains("cull_front") else 1)
		info["alpha"] = code.contains("ALPHA") or code.contains("blend_")
		info["name"] = str(info["name"]) + " [" + (m as ShaderMaterial).shader.resource_path.get_file() + "]"
		info["vcol"] = code.contains("COLOR")
		for p in (m as ShaderMaterial).shader.get_shader_uniform_list():
			var val: Variant = (m as ShaderMaterial).get_shader_parameter(p["name"])
			if val is Texture2D and tex == null:
				tex = val
		info["shader"] = true
	if tex:
		var tk := str(tex.get_rid().get_id())
		if not tex_ids.has(tk):
			var img := tex.get_image()
			var fn := ""
			if img:
				if img.is_compressed():
					img.decompress()
				fn = "%s/tex_%d.png" % [out, tex_ids.size()]
				img.save_png(fn)
			tex_ids[tk] = [fn, tex.get_width(), tex.get_height()]
		info["tex"] = tex_ids[tk][0]
		info["tw"] = tex_ids[tk][1]
		info["th"] = tex_ids[tk][2]
	var low := str(info["name"]).to_lower()
	for w in ["glass", "water", "sea", "lake", "pool", "decal", "fence", "leaf", "leaves", "foliage", "grass", "flag", "smoke"]:
		if low.contains(w) and not (info["tags"] as Array).has(w):
			(info["tags"] as Array).append(w)
	mats.append(info)
	mat_ids[key] = mats.size() - 1
	return mats.size() - 1


## A body of the drawn triangles on DRAWN_LAYER, so rays can ask which drawn triangle they hit first.
func _ray_body(faces: PackedVector3Array, first_tri: int, name: String) -> void:
	if faces.is_empty():
		return
	var body := StaticBody3D.new()
	body.name = "AuditDrawn_" + name.validate_node_name()
	body.collision_layer = DRAWN_LAYER
	body.collision_mask = 0
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(faces)
	var cs := CollisionShape3D.new()
	cs.shape = shape
	body.add_child(cs)
	map.add_child(body)
	body_offset[body.get_instance_id()] = first_tri
	if String(args.get("only", "")) == "depth": body_faces[body.get_instance_id()] = faces


func _model_of(n: Node) -> String:
	var p := n
	while p != null and p != map:
		if p.get_parent() != null and String(p.get_parent().name) == "Models":
			return String(p.name)
		p = p.get_parent()
	return String(n.name)



## Headless runs skip a loot container's look model (LootContainer._apply_look draws it only with a display): add it
## here the same way, so the audit sees what a player sees at the loot spots (sweep, 2026-12-19).
func _add_loot_looks() -> void:
	for n in map.find_children("*", "", true, false):
		if not (n is LootContainer) or n.has_meta("prop") or n.has_node("Model"):
			continue
		var look := String(n.get_meta("look", ""))
		if not LootContainer.LOOKS.has(look):
			continue
		var size: Vector3 = LootContainer.LOOKS[look][1]
		var model: Node3D = (load("res://assets/models/loot/%s.glb" % look) as PackedScene).instantiate()
		model.name = "Model"
		model.position.z = maxf(0.0, (0.6 - size.z) / 2.0)
		n.add_child(model)

func _dump_drawn() -> void:
	_open_dump()
	for bm in box_maps:
		_dump_box_map(bm)
	var stack: Array[Node] = [map]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is BoxMap and n.has_node("Trees"):
			stack.append(n.get_node("Trees"))
		if n is BoxMap or String(n.name) == "Far" or String(n.name).begins_with("AuditDrawn_"):
			continue   # (BoxMaps are drawn above, box by box; far meshes are the same model again)
		for c in n.get_children():
			stack.append(c)
		if not (n is GeometryInstance3D) or not (n as GeometryInstance3D).is_visible_in_tree():
			continue
		if n is GPUParticles3D or n is CPUParticles3D or n is Decal or n is Label3D or n is Sprite3D:
			continue
		var gi := n as GeometryInstance3D
		var mesh: Mesh = null
		var xs: Array[Transform3D] = []
		if n is MeshInstance3D:
			mesh = (n as MeshInstance3D).mesh
			xs = [gi.global_transform]
		elif n is MultiMeshInstance3D and (n as MultiMeshInstance3D).multimesh:
			var mm := (n as MultiMeshInstance3D).multimesh
			mesh = mm.mesh
			var cnt := mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count
			for k in cnt:
				xs.append(gi.global_transform * mm.get_instance_transform(k))
		if mesh == null:
			continue
		var path := str(map.get_path_to(n))
		var kind := "model" if path.contains("Models/") else "mesh"
		for x in xs:
			var src := _src({"name": path, "model": _model_of(n), "kind": kind})
			var first := tri_count
			for s in mesh.get_surface_count():
				if mesh is ArrayMesh and (mesh as ArrayMesh).surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES:
					continue
				var mat: Material = (n as MeshInstance3D).get_active_material(s) if n is MeshInstance3D else \
					(gi.material_override if gi.material_override else mesh.surface_get_material(s))
				var arr := mesh.surface_get_arrays(s)
				var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
				var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
				var uv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV] if arr[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
				var col: PackedColorArray = arr[Mesh.ARRAY_COLOR] if arr[Mesh.ARRAY_COLOR] != null else PackedColorArray()
				var mi := _mat(mat, "%s#%d" % [mesh.resource_path.get_file(), s])
				if path.contains("/Trees/"): mats[mi]["tags"] = ["tree"]
				if uv.is_empty():
					mats[mi]["no_uv"] = true
				_surface(src, mi, x * v, idx, uv, col)
			var faces := mesh.get_faces()
			_ray_body(x * faces, first, path)
	f_verts.close(); f_idx.close(); f_uv.close(); f_col.close()
	var f := FileAccess.open(out + "/d_meta.i32", FileAccess.WRITE)
	f.store_buffer(surf_meta.to_byte_array())
	f.close()
	_save_json("d_srcs.json", srcs)
	_save_json("d_mats.json", mats)


## The BoxMap's drawing, as box_map.gd _ready builds it (headless runs have no mesh, so it's rebuilt here box by box,
## each its own source with its colour's name): boxes, ground, road ribbons, water, window panes.
func _dump_box_map(bm: BoxMap) -> void:
	var b := bm.boxes
	var xf0 := bm.global_transform
	var cube := BoxMesh.new().get_faces()
	var ribbons := bm.road_material != null and not bm.road_sections.is_empty()
	var plain := StandardMaterial3D.new()
	plain.resource_name = "box"
	var faces_all := PackedVector3Array()
	var first := tri_count
	for i in range(0, b.size(), BoxMap.STRIDE):
		var flag := int(b[i + 9])
		var ci := int(b[i + 8])
		if flag >= 2 or (ribbons and ci == bm.road_colour):
			continue
		var xf := xf0 * Transform3D(Basis(Vector3.UP, deg_to_rad(b[i + 6])) * Basis(Vector3.RIGHT, deg_to_rad(b[i + 7]))
			* Basis.from_scale(Vector3(b[i + 3], b[i + 4], b[i + 5])), Vector3(b[i], b[i + 1], b[i + 2]))
		var colour := bm.colors[ci] if ci < bm.colors.size() else Color.MAGENTA
		var cname := bm.colour_names[ci] if ci < bm.colour_names.size() else str(ci)
		var tags: Array = []
		if colour.is_equal_approx(BoxMap.BUSH_COLOUR) or (flag == 0 and colour.is_equal_approx(BoxMap.CROP_COLOUR)):
			tags.append("bush")
		if flag == 0 and colour.is_equal_approx(BoxMap.LEAVES_COLOUR):
			tags.append("leaves")
		var lot := bm.lot_material != null and ci == bm.lot_colour
		var mi := _mat(bm.lot_material if lot else plain, "box:" + cname if not lot else "lot", tags)
		if not lot:
			mats[mi]["name"] = "box:" + cname
			mats[mi]["albedo"] = [colour.r, colour.g, colour.b]
		var v := xf * cube
		var col := PackedColorArray()
		col.resize(v.size())
		for k in range(0, v.size(), 3):
			var nrm := (v[k + 2] - v[k]).cross(v[k + 1] - v[k]).normalized()
			var shade := colour.darkened(0.0 if absf(nrm.y) > 0.5 else 0.12)
			col[k] = shade; col[k + 1] = shade; col[k + 2] = shade
		var src := _src({"name": "%s/box%d" % [bm.name, i / BoxMap.STRIDE], "model": String(bm.name), "kind": "box",
			"box": i / BoxMap.STRIDE, "colour": cname, "flag": flag, "size": [b[i + 3], b[i + 4], b[i + 5]],
			"yaw": b[i + 6], "pitch": b[i + 7]})
		_surface(src, mi, v, PackedInt32Array(), PackedVector2Array(), col)
		faces_all.append_array(v)
	_ray_body(faces_all, first, String(bm.name) + "_boxes")
	var ground := bm._terrain_arrays()
	if not ground.is_empty():
		var idx := bm._terrain_indices(bm.terrain_hidden)
		var v: PackedVector3Array = xf0 * (ground[Mesh.ARRAY_VERTEX] as PackedVector3Array)
		var uv := PackedVector2Array()
		var src := _src({"name": "%s/ground" % bm.name, "model": String(bm.name), "kind": "ground"})
		var f2 := tri_count
		var mi := _mat(bm.ground_material, "ground", ["ground"])
		mats[mi]["tags"] = ["ground"]
		mats[mi]["no_uv"] = true
		_surface(src, mi, v, idx, uv, ground[Mesh.ARRAY_COLOR])
		var faces := PackedVector3Array()
		for k in idx:
			faces.append(v[k])
		_ray_body(faces, f2, String(bm.name) + "_ground")
	if ribbons:
		var arr := bm._road_tool().commit_to_arrays()
		var v: PackedVector3Array = xf0 * (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array)
		var src := _src({"name": "%s/roads" % bm.name, "model": String(bm.name), "kind": "road"})
		var f3 := tri_count
		var mi := _mat(bm.road_material, "road", ["road"])
		mats[mi]["no_uv"] = true   # (uv in metres for the shader's lines: no texture density)
		_surface(src, mi, v, PackedInt32Array(), PackedVector2Array(), PackedColorArray())
		_ray_body(v, f3, String(bm.name) + "_roads")
	for line in [[bm.water_points, bm.water_width], [bm.stream_points, bm.stream_width]]:
		if (line[0] as PackedVector3Array).size() < 2:
			continue
		var arr := bm._water_arrays(line[0], line[1])
		var v: PackedVector3Array = xf0 * (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array)
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		var src := _src({"name": "%s/water" % bm.name, "model": String(bm.name), "kind": "water"})
		var mi := _mat(null, "water", ["water"])
		mats[mi]["alpha"] = true
		mats[mi]["no_uv"] = true
		_surface(src, mi, v, idx, PackedVector2Array(), PackedColorArray())
	# Glass panes (drawn by the map, see-through, two-sided)
	for list in [bm.window_panes, bm.hole_glass]:
		var pl: PackedFloat32Array = list
		for i in range(0, pl.size(), 6):
			var xf := xf0 * Transform3D(Basis(Vector3.UP, deg_to_rad(pl[i + 5])), Vector3(pl[i], pl[i + 1], pl[i + 2]))
			var w := pl[i + 3] * 0.5
			var h := pl[i + 4] * 0.5
			var q := PackedVector3Array([Vector3(-w, -h, 0), Vector3(-w, h, 0), Vector3(w, h, 0), Vector3(-w, -h, 0), Vector3(w, h, 0), Vector3(w, -h, 0)])
			var src := _src({"name": "%s/pane%d" % [bm.name, i / 6], "model": String(bm.name), "kind": "glass"})
			var mi := _mat(null, "glass", ["glass"])
			mats[mi]["alpha"] = true
			mats[mi]["cull"] = 0
			mats[mi]["no_uv"] = true
			_surface(src, mi, xf * q, PackedInt32Array(), PackedVector2Array(), PackedColorArray())


# --- Collision --------------------------------------------------------------------------------------------------

func _dump_collision() -> void:
	var tris := PackedVector3Array()
	var layers := PackedInt32Array()
	var bodies := PackedInt32Array()
	var names: Array = []
	var cube := BoxMesh.new().get_faces()
	for n in map.find_children("*", "CollisionShape3D", true, false):
		var cs := n as CollisionShape3D
		var body := cs.get_parent() as CollisionObject3D
		if body == null or body is Area3D or cs.disabled or cs.shape == null or String(body.name).begins_with("AuditDrawn_"):
			continue
		var xf := cs.global_transform
		var faces := PackedVector3Array()
		if cs.shape is ConcavePolygonShape3D:
			faces = xf * (cs.shape as ConcavePolygonShape3D).get_faces()
		elif cs.shape is BoxShape3D:
			faces = xf * (Transform3D(Basis.from_scale((cs.shape as BoxShape3D).size), Vector3.ZERO) * cube)
		else:
			var dm := cs.shape.get_debug_mesh()
			var bb := dm.get_aabb() if dm else AABB(Vector3(-0.5, -0.5, -0.5), Vector3.ONE)
			faces = xf * (Transform3D(Basis.from_scale(bb.size), bb.get_center()) * cube)
		var bi := names.size()
		names.append({"name": str(map.get_path_to(body)), "layer": body.collision_layer})
		tris.append_array(faces)
		for k in faces.size() / 3:
			layers.append(body.collision_layer)
			bodies.append(bi)
	var f := FileAccess.open(out + "/c_tris.f32", FileAccess.WRITE)
	f.store_buffer(tris.to_byte_array())
	f.close()
	f = FileAccess.open(out + "/c_layer.i32", FileAccess.WRITE)
	f.store_buffer(layers.to_byte_array())
	f.close()
	f = FileAccess.open(out + "/c_body.i32", FileAccess.WRITE)
	f.store_buffer(bodies.to_byte_array())
	f.close()
	_save_json("c_bodies.json", names)


# --- Where a player can be --------------------------------------------------------------------------------------

## Every floor a standing player fits on, on a `step` grid (all floors in a column: ground, upper floors, roofs, ride
## decks), then the ones reachable from the spawns, loot and extracts: to a neighbour cell if it's at most CLIMB
## higher and nothing stops you at waist height between, any drop down, ladders both ways, swimming between water
## cells. Writes <out>/floors.f32: x, y, z, reachable (1/0), swim (1/0) per floor.
const CLIMB := 1.25

func _floors() -> void:
	var step := float(args.get("step", "1.0"))
	var area := _area()
	var top := 120.0
	var bottom := float(map.get_meta("kill_height", -20.0)) - 1.0
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.3
	capsule.height = 1.7
	var fit := PhysicsShapeQueryParameters3D.new()
	fit.shape = capsule
	fit.collision_mask = PLAYER_MASK
	var ray := PhysicsRayQueryParameters3D.new()
	ray.collision_mask = PLAYER_MASK
	ray.hit_back_faces = true
	var cells := {}    # Vector2i -> PackedFloat32Array of floor heights
	var swim := {}     # Vector2i -> water surface (a swimmer's feet ~1.2 m under it)
	var swims: Array = []
	for z in map.find_children("*", "Area3D", true, false):
		if z.is_in_group(&"swim_zones") or z.has_method(&"surface_y"):
			swims.append(z)
	var x0 := floori(area.position.x / step)
	var x1 := ceili(area.end.x / step)
	var z0 := floori(area.position.y / step)
	var z1 := ceili(area.end.y / step)
	for ix in range(x0, x1 + 1):
		for iz in range(z0, z1 + 1):
			var x := (ix + 0.5) * step
			var z := (iz + 0.5) * step
			var ys := PackedFloat32Array()
			var y := top
			for k in 16:
				ray.from = Vector3(x, y, z)
				ray.to = Vector3(x, bottom, z)
				var hit := space.intersect_ray(ray)
				if hit.is_empty():
					break
				var p: Vector3 = hit.position
				if (hit.normal as Vector3).y > 0.7 and not BoxMap.hit_from_behind(hit, Vector3.DOWN):
					fit.transform = Transform3D(Basis(), p + Vector3(0, 0.96, 0))
					if space.intersect_shape(fit, 1).is_empty() and not _inside(p + Vector3(0, 0.3, 0)):
						ys.append(p.y)
				y = p.y - 0.03
			for w in swims:
				var s: Node3D = w
				if s.covers(Vector3(x, 0, z)):
					var sy: float = s.surface_y()
					swim[Vector2i(ix, iz)] = sy
					ys.append(sy - 1.2)
			if not ys.is_empty():
				cells[Vector2i(ix, iz)] = ys
	# Seeds: spawns, loot, extracts, switches (and in an area run, everything on the open ground).
	var seeds: Array[Vector3] = []
	for g in ["PlayerSpawns", "Loot", "Extracts"]:
		var holder := map.get_node_or_null(g)
		if holder:
			for c in holder.get_children():
				if c is Node3D: seeds.append((c as Node3D).global_position)
	var reach := {}   # Vector3i(ix, iz, floor index) -> true
	var todo: Array[Vector3i] = []
	var all: bool = args.get("reach", "spawns") == "all"
	for key: Vector2i in cells:
		var ys: PackedFloat32Array = cells[key]
		for k in ys.size():
			var take := all
			if args.has("area") and not take:
				for bm in box_maps:
					var gh := bm.ground_height(Vector3((key.x + 0.5) * step, 0, (key.y + 0.5) * step))
					if not is_nan(gh) and absf(gh - ys[k]) < 0.3:
						take = true
			if take:
				reach[Vector3i(key.x, key.y, k)] = true
				todo.append(Vector3i(key.x, key.y, k))
	for s in seeds:
		var best := Vector3i(0, 0, -1)
		var bd := 3.0
		for dx in range(-2, 3):
			for dz in range(-2, 3):
				var key := Vector2i(floori(s.x / step) + dx, floori(s.z / step) + dz)
				if not cells.has(key): continue
				var ys: PackedFloat32Array = cells[key]
				for k in ys.size():
					var d := Vector3((key.x + 0.5) * step - s.x, (ys[k] - s.y) * 1.5, (key.y + 0.5) * step - s.z).length()
					if d < bd:
						bd = d; best = Vector3i(key.x, key.y, k)
		if best.z >= 0 and not reach.has(best):
			reach[best] = true
			todo.append(best)
	# Ladders: foot cell <-> top cell.
	var links := {}   # Vector3i -> Array[Vector3i]
	for l in map.find_children("*", "Area3D", true, false):
		if not l.is_in_group(&"ladders") and not l.has_method(&"top_y"):
			continue
		var lad := l as Node3D
		var foot := lad.global_position + lad.global_basis.z * 0.5
		var tip := lad.global_position + Vector3(0, float(l.get("height")), 0) - lad.global_basis.z * 0.6
		var a := _near_floor(cells, foot, step, 1.6)
		var b := _near_floor(cells, tip, step, 1.6)
		if a.z >= 0 and b.z >= 0:
			if not links.has(a): links[a] = []
			if not links.has(b): links[b] = []
			links[a].append(b)
			links[b].append(a)
	var wall := PhysicsRayQueryParameters3D.new()
	wall.collision_mask = PLAYER_MASK
	while not todo.is_empty():
		var c: Vector3i = todo.pop_back()
		var key := Vector2i(c.x, c.y)
		var ya: float = (cells[key] as PackedFloat32Array)[c.z]
		var in_water := swim.has(key) and absf(ya - (float(swim[key]) - 1.2)) < 0.01
		var nexts: Array[Vector3i] = []
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]:
			var nk: Vector2i = key + d
			if not cells.has(nk): continue
			var ys: PackedFloat32Array = cells[nk]
			for k in ys.size():
				if reach.has(Vector3i(nk.x, nk.y, k)): continue
				var yb := ys[k]
				var nb_water := swim.has(nk) and absf(yb - (float(swim[nk]) - 1.2)) < 0.01
				if in_water and nb_water:
					nexts.append(Vector3i(nk.x, nk.y, k)); continue
				if in_water and not nb_water:
					continue   # (out of the water only by a ladder)
				if yb - ya > CLIMB: continue
				var h := maxf(ya, yb) + 0.6
				wall.from = Vector3((key.x + 0.5) * step, h, (key.y + 0.5) * step)
				wall.to = Vector3((nk.x + 0.5) * step, h, (nk.y + 0.5) * step)
				if not space.intersect_ray(wall).is_empty(): continue
				nexts.append(Vector3i(nk.x, nk.y, k))
		for l2 in links.get(c, []):
			nexts.append(l2)
		for nx in nexts:
			if not reach.has(nx):
				reach[nx] = true
				todo.append(nx)
	var buf := PackedFloat32Array()
	var nr := 0
	var nall := 0
	for key: Vector2i in cells:
		var ys: PackedFloat32Array = cells[key]
		for k in ys.size():
			var r := reach.has(Vector3i(key.x, key.y, k))
			var sw := swim.has(key) and absf(ys[k] - (float(swim[key]) - 1.2)) < 0.01
			buf.append_array([(key.x + 0.5) * step, ys[k], (key.y + 0.5) * step, 1.0 if r else 0.0, 1.0 if sw else 0.0])
			nall += 1
			if r: nr += 1
	var f := FileAccess.open(out + "/floors.f32", FileAccess.WRITE)
	f.store_buffer(buf.to_byte_array())
	f.close()
	print("park_art_audit: %d floors, %d reachable (%d seeds, %d ladders linked)" % [nall, nr, seeds.size(), links.size() / 2])


## Inside the map's solid boxes (their collision is a shell of triangles, so a body inside touches nothing).
func _inside(p: Vector3) -> bool:
	var up := PhysicsRayQueryParameters3D.create(p, p + Vector3.UP * 40.0, 1)
	up.hit_back_faces = true
	var hit := space.intersect_ray(up)
	return not hit.is_empty() and BoxMap.hit_from_behind(hit, Vector3.UP)


func _near_floor(cells: Dictionary, at: Vector3, step: float, reach: float) -> Vector3i:
	var best := Vector3i(0, 0, -1)
	var bd := reach
	for dx in range(-2, 3):
		for dz in range(-2, 3):
			var key := Vector2i(floori(at.x / step) + dx, floori(at.z / step) + dz)
			if not cells.has(key): continue
			var ys: PackedFloat32Array = cells[key]
			for k in ys.size():
				var d := Vector3((key.x + 0.5) * step - at.x, ys[k] - at.y, (key.y + 0.5) * step - at.z).length()
				if d < bd:
					bd = d; best = Vector3i(key.x, key.y, k)
	return best


## The area to check (world x/z rectangle as Rect2: x, z), from area= or the map's ground grid.
func _area() -> Rect2:
	if args.has("area"):
		var f := (args["area"] as String).split_floats(",")
		return Rect2(minf(f[0], f[2]), minf(f[1], f[3]), absf(f[2] - f[0]), absf(f[3] - f[1]))
	for bm in box_maps:
		if bm.terrain_xs.size() >= 2:
			return Rect2(bm.terrain_xs[0], bm.terrain_zs[0], bm.terrain_xs[-1] - bm.terrain_xs[0], bm.terrain_zs[-1] - bm.terrain_zs[0])
	return Rect2(-180, -180, 360, 360)


# --- Physics queries for the python stages ------------------------------------------------------------------------

func _query(q: Dictionary) -> void:
	var data := FileAccess.get_file_as_bytes(out + "/" + str(q["in"])).to_float32_array()
	var kind := str(q["kind"])
	if kind == "rays":
		var drawn := str(q.get("mask", "drawn")) == "drawn"
		var ray := PhysicsRayQueryParameters3D.new()
		ray.collision_mask = DRAWN_LAYER if drawn else PLAYER_MASK
		ray.hit_back_faces = true
		var n := data.size() / 6
		var ids := PackedInt32Array()
		ids.resize(n)
		var dist := PackedFloat32Array()
		dist.resize(n)
		for i in n:
			ray.from = Vector3(data[i * 6], data[i * 6 + 1], data[i * 6 + 2])
			ray.to = Vector3(data[i * 6 + 3], data[i * 6 + 4], data[i * 6 + 5])
			var hit := space.intersect_ray(ray)
			if hit.is_empty():
				ids[i] = -1
				dist[i] = -1.0
			else:
				dist[i] = ray.from.distance_to(hit.position)
				ids[i] = int(body_offset.get(hit.collider_id, -100000000)) + int(hit.get("face_index", 0)) if drawn else -2
		_write(str(q["out"]) + ".i32", ids.to_byte_array())
		_write(str(q["out"]) + ".f32", dist.to_byte_array())
	elif kind == "cover":
		# per point: 0 inside player collision, 1..3 the smallest COVER_RADII within reach of it, 4 none
		var radii: Array = q.get("radii", COVER_RADII)
		var spheres: Array[PhysicsShapeQueryParameters3D] = []
		for r: float in radii:
			var sp := SphereShape3D.new()
			sp.radius = r
			var sq := PhysicsShapeQueryParameters3D.new()
			sq.shape = sp
			sq.collision_mask = PLAYER_MASK
			spheres.append(sq)
		var pq := PhysicsPointQueryParameters3D.new()
		pq.collision_mask = PLAYER_MASK
		var up := PhysicsRayQueryParameters3D.new()
		up.collision_mask = 1   # (the BoxMap: inside one of its solid boxes or under the ground)
		up.hit_back_faces = true
		var n := data.size() / 3
		var res := PackedByteArray()
		res.resize(n)
		for i in n:
			var p := Vector3(data[i * 3], data[i * 3 + 1], data[i * 3 + 2])
			var lvl := radii.size() + 1
			pq.position = p
			if not space.intersect_point(pq, 1).is_empty():
				lvl = 0
			else:
				up.from = p
				up.to = p + Vector3.UP * 40.0
				var hit := space.intersect_ray(up)
				if not hit.is_empty() and BoxMap.hit_from_behind(hit, Vector3.UP):
					lvl = 0
			if lvl != 0:
				for k in spheres.size():
					spheres[k].transform = Transform3D(Basis(), p)
					if not space.intersect_shape(spheres[k], 1).is_empty():
						lvl = k + 1
						break
			res[i] = lvl
		_write(str(q["out"]) + ".u8", res)


func _write(name: String, bytes: PackedByteArray) -> void:
	var f := FileAccess.open(out + "/" + name, FileAccess.WRITE)
	f.store_buffer(bytes)
	f.close()


func _save_json(name: String, v: Variant) -> void:
	var f := FileAccess.open(out + "/" + name, FileAccess.WRITE)
	f.store_string(JSON.stringify(v))
	f.close()


# --- Pictures -----------------------------------------------------------------------------------------------------

## Close-ups of the worst findings: [{"eye": [x,y,z], "at": [x,y,z], "name": "..."}] from the python report. The
## finding is ringed in red (a small unshaded marker at the spot, drawn on top).
func _shots(shots: Array) -> void:
	if map.find_children("*", "WorldEnvironment", true, false).is_empty():
		var env := WorldEnvironment.new()
		env.environment = Environment.new()
		env.environment.background_mode = Environment.BG_COLOR
		env.environment.background_color = Color(0.55, 0.7, 0.9)
		env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.environment.ambient_light_color = Color(0.6, 0.6, 0.65)
		env.environment.ambient_light_energy = 0.8
		map.add_child(env)
	if map.find_children("*", "DirectionalLight3D", true, false).is_empty():
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = Vector3(-50, 30, 0)
		sun.shadow_enabled = true
		map.add_child(sun)
	for n in map.find_children("*", "GPUParticles3D", true, false):
		(n as Node3D).visible = false
	var cam := Camera3D.new()
	cam.near = 0.03
	cam.far = 1500.0
	cam.fov = 60.0
	map.add_child(cam)
	cam.make_current()
	var mark := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.06
	sm.height = 0.12
	mark.mesh = sm
	var mm := StandardMaterial3D.new()
	mm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mm.albedo_color = Color(1, 0, 0)
	mm.no_depth_test = true
	mark.material_override = mm
	map.add_child(mark)
	for i in 30:
		await process_frame
	for s: Dictionary in shots:
		var eye := Vector3(s["eye"][0], s["eye"][1], s["eye"][2])
		var at := Vector3(s["at"][0], s["at"][1], s["at"][2])
		var up := Vector3.UP if absf((at - eye).normalized().y) < 0.95 else Vector3.FORWARD
		cam.look_at_from_position(eye, at, up)
		mark.global_position = at
		for i in 8:
			await process_frame
		await RenderingServer.frame_post_draw
		var fn := "%s/%s.png" % [out, s["name"]]
		root.get_texture().get_image().save_png(fn)
		print("park_art_audit: ", fn)


## The invisible walls round a map's edge (BoxMap colour "boundary").
func _on_edge(hit: Dictionary) -> bool:
	var bm := hit.collider as BoxMap
	if bm == null: return false
	if not _edges.has(bm):
		var at: Array[AABB] = []
		var ci := bm.colour_names.find("boundary")
		for i in range(0, bm.boxes.size(), BoxMap.STRIDE):
			if int(bm.boxes[i + 8]) == ci:
				var half := Vector3(bm.boxes[i + 3], bm.boxes[i + 4], bm.boxes[i + 5]) / 2.0
				at.append(AABB(Vector3(bm.boxes[i], bm.boxes[i + 1], bm.boxes[i + 2]) - half, half * 2.0).grow(0.02))
		_edges[bm] = at
	for box: AABB in _edges[bm]:
		if box.has_point(hit.position): return true
	return false


## only=depth: rays from every reachable eye (standing, crouched), what's drawn first against what's solid first.
## One row per miss: kind (0 ghost, 1 wall, 2 a culled back face seen), point x, y, z, eye x, y, z, miss (m, 9 = over
## 0.4), triangle (-1 for walls), collision layer.
func _depth() -> void:
	var reach := FileAccess.get_file_as_bytes(out + "/floors.f32").to_float32_array()
	var eyes := PackedVector3Array()
	for i in range(0, reach.size(), 5):
		if reach[i + 3] > 0.5: eyes.append(Vector3(reach[i], reach[i + 1], reach[i + 2]))
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var rays := int(args.get("rays", "600000"))
	var far := float(args.get("far", "20"))
	var skip := {}   # materials you see through or push through
	for m in mats.size():
		var low := str(mats[m]["name"]).to_lower() + " " + " ".join(PackedStringArray(mats[m]["tags"]))
		for w in ["glass", "water", "bush", "leaves", "decal", "pool", "smoke", "lake", "sea_mat", "beammat", "paintmat", "tree"]:
			if low.contains(w): skip[m] = true
	var tri_mat := PackedInt32Array()
	for k in range(0, surf_meta.size(), 4):
		var n := (surf_meta[k + 3] if surf_meta[k + 3] > 0 else surf_meta[k + 2]) / 3
		var from := tri_mat.size()
		tri_mat.resize(from + n)
		for t in range(from, from + n): tri_mat[t] = surf_meta[k + 1]
	var drawn := PhysicsRayQueryParameters3D.new()
	drawn.collision_mask = DRAWN_LAYER
	drawn.hit_back_faces = true
	var solid := PhysicsRayQueryParameters3D.new()
	solid.collision_mask = PLAYER_MASK & ~128   # (see-through things: shots meet the drawing, the box only stops people)
	var ball := SphereShape3D.new()
	var near := PhysicsShapeQueryParameters3D.new()
	near.shape = ball
	var rows := PackedFloat32Array()
	for i in rays:
		var eye := eyes[rng.randi() % eyes.size()] + Vector3(rng.randf_range(-0.3, 0.3), 1.6 if i % 2 else 0.9, rng.randf_range(-0.3, 0.3))
		var yaw := rng.randf() * TAU
		var pitch := deg_to_rad(clampf(rng.randfn(-8.0, 25.0), -85, 85))
		var dir := Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch))
		solid.from = eye
		solid.to = eye + dir * far
		var hc := space.intersect_ray(solid)
		if hc and BoxMap.hit_from_behind(hc, dir): continue   # (an eye inside something solid: nobody stands there)
		var dc: float = eye.distance_to(hc.position) if hc else 999.0
		var at := eye
		var dd := 999.0
		var tri := -1
		var back := false
		for k in 6:
			drawn.from = at
			drawn.to = eye + dir * far
			var hd := space.intersect_ray(drawn)
			if hd.is_empty(): break
			var id := (hd.collider as Object).get_instance_id()
			var t: int = int(body_offset[id]) + int(hd.face_index)
			at = hd.position + dir * 0.002
			if t < tri_mat.size() and skip.has(tri_mat[t]): continue
			dd = eye.distance_to(hd.position)
			tri = t
			var fs: PackedVector3Array = body_faces[id]
			var q := int(hd.face_index) * 3
			var nrm := (fs[q + 2] - fs[q]).cross(fs[q + 1] - fs[q])
			back = t < tri_mat.size() and int(mats[tri_mat[t]]["cull"]) == 1 and nrm.dot(dir) > 0.0
			break
		if back:
			var pb := eye + dir * dd
			rows.append_array([2.0, pb.x, pb.y, pb.z, eye.x, eye.y, eye.z, 9.0, tri, 0.0])
			continue
		if absf(dc - dd) < 0.05: continue
		if dc < dd and ((hc.collider as CollisionObject3D).collision_layer == BoxMap.WINDOW_LAYER or _on_edge(hc)):
			continue   # (a pane of glass, seen through; the map's edge)
		var ghost := dd < dc
		var p := eye + dir * minf(dc, dd)
		near.transform = Transform3D(Basis(), p)
		near.collision_mask = PLAYER_MASK if ghost else DRAWN_LAYER
		var miss := 9.0
		for r in [0.05, 0.1, 0.2, 0.4]:
			ball.radius = r
			if not space.intersect_shape(near, 1).is_empty():
				miss = r
				break
		if miss <= 0.05: continue
		var layer := 0.0
		if not ghost and hc.collider is CollisionObject3D: layer = float((hc.collider as CollisionObject3D).collision_layer)
		rows.append_array([0.0 if ghost else 1.0, p.x, p.y, p.z, eye.x, eye.y, eye.z, miss, float(tri) if ghost else -1.0, layer])
	var f := FileAccess.open(out + "/depth.f32", FileAccess.WRITE)
	f.store_buffer(rows.to_byte_array())
	f.close()
	print("park_art_audit: depth: %d rays, %d misses" % [rays, rows.size() / 10])
