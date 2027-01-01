extends SceneTree
## Second half of baking FarSquares, after tools/far_squares.gd:
##   mkdir /tmp/seen; xvfb-run -a -s "-screen 0 1280x720x24" godot --rendering-driver opengl3 -s tools/far_squares_seen.gd -- shoot /tmp/seen
##   python3 tools/far_squares_seen.py /tmp/seen
##   xvfb-run ... -s tools/far_squares_seen.gd -- cut /tmp/seen
## `shoot` draws every square from all round, 115 m off, each triangle in a colour of its own; the script counts which ones
## ever show (a few pixels, i.e. a pixel or so in the game); `cut` keeps only those. So rooms, backs and undersides go.

const SIZE := Vector2i(1280, 512)
const AWAY := 100.0
const TURNS := 16
const HEIGHTS := [4.0, 20.0]
const IDS := 32 * 32 * 32 - 1

const SHADER := "shader_type spatial;
render_mode unshaded, cull_back, fog_disabled;
varying flat vec3 id;
void vertex() { id = COLOR.rgb; }
void fragment() { ALBEDO = id; }"


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var holder := load(FarSquares.FILE)
	var squares: Dictionary = holder.get_meta(&"squares")
	if args[0] == "cut":
		_cut(holder, squares, args[1])
		quit()
		return
	var view := SubViewport.new()
	view.size = SIZE
	view.own_world_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_COLOR
	world.environment.background_color = Color.BLACK
	view.add_child(world)
	var cam := Camera3D.new()
	cam.fov = 26.0
	cam.near = 5.0
	cam.far = 400.0
	view.add_child(cam)
	var mat := ShaderMaterial.new()
	mat.shader = Shader.new()
	mat.shader.code = SHADER
	var only := args[2].split(",") if args.size() > 2 else PackedStringArray()
	for key: Vector2i in squares:
		var name := "%d%d" % [key.x, key.y]
		if not only.is_empty() and not only.has(name):
			continue
		var mesh: ArrayMesh = squares[key]
		var verts := PackedVector3Array()
		for s in mesh.get_surface_count():
			var arrays := mesh.surface_get_arrays(s)
			var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			for i: int in arrays[Mesh.ARRAY_INDEX]:
				verts.append(v[i])
		var box := AABB(verts[0], Vector3.ZERO)
		for v in verts:
			box = box.expand(v)
		var tris := verts.size() / 3
		for part in ceili(float(tris) / IDS):
			var colours := PackedColorArray()
			colours.resize(verts.size())
			for t in tris:
				var id := t - part * IDS + 1
				var c := Color.BLACK
				if id >= 1 and id <= IDS:
					c = Color8((id & 31) * 8 + 4, ((id >> 5) & 31) * 8 + 4, ((id >> 10) & 31) * 8 + 4)
				for j in 3:
					colours[t * 3 + j] = c
			var out := ArrayMesh.new()
			var arrays := []
			arrays.resize(Mesh.ARRAY_MAX)
			arrays[Mesh.ARRAY_VERTEX] = verts
			arrays[Mesh.ARRAY_COLOR] = colours
			out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			var shown := MeshInstance3D.new()
			shown.mesh = out
			shown.material_override = mat
			view.add_child(shown)
			for h in HEIGHTS.size():
				for turn in TURNS:
					var a := TAU * (turn + h * 0.5) / TURNS
					var mid := box.get_center()
					cam.position = Vector3(mid.x + cos(a) * AWAY, box.position.y + HEIGHTS[h] + 1.0, mid.z + sin(a) * AWAY)
					cam.look_at(Vector3(mid.x, box.position.y + 5.0, mid.z))
					await process_frame
					await RenderingServer.frame_post_draw
					var image := view.get_texture().get_image()
					image.convert(Image.FORMAT_RGB8)
					var f := FileAccess.open("%s/%s_%d_%d_%d.rgb" % [args[1], name, part, h, turn], FileAccess.WRITE)
					f.store_buffer(image.get_data())
			shown.free()
		print("shot ", name, " ", tris)
	quit()


func _cut(holder: Resource, squares: Dictionary, dir: String) -> void:
	var out := {}
	var blocks := {}   # block -> its joined arrays
	var counts := [0, 0, 0]
	var kit: Material
	for key: Vector2i in squares:
		var keep := FileAccess.get_file_as_bytes("%s/keep_%d%d" % [dir, key.x, key.y])
		var mesh: ArrayMesh = squares[key]
		var made := ArrayMesh.new()
		var at := 0
		for s in mesh.get_surface_count():
			var arrays := mesh.surface_get_arrays(s)
			var size := (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
			var here := keep.slice(at, at + size)
			at += size
			counts[0] += size
			var small := _kept(arrays, here, 1)
			if (small[Mesh.ARRAY_INDEX] as PackedInt32Array).size() >= 3 * 40:   # (else not worth a draw call)
				made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, small, [], {}, Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
				made.surface_set_material(made.get_surface_count() - 1, mesh.surface_get_material(s))
				counts[1] += (small[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
			if mesh.surface_get_material(s).resource_path.ends_with("kit_atlas.tres"):
				kit = mesh.surface_get_material(s)
				var light := _kept(arrays, here, 2)
				counts[2] += (light[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
				if not blocks.has(key / 2):
					blocks[key / 2] = light
					continue
				var all: Array = blocks[key / 2]
				var base := (all[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
				for a in USED:
					all[a].append_array(light[a])
				for i: int in light[Mesh.ARRAY_INDEX]:
					all[Mesh.ARRAY_INDEX].append(base + i)
		if made.get_surface_count() > 0:
			out[key] = made
	var joined := {}
	for key: Vector2i in blocks:
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, blocks[key], [], {}, Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
		mesh.surface_set_material(0, kit)
		joined[key] = mesh
	holder.set_meta(&"squares", out)
	holder.set_meta(&"blocks", joined)
	ResourceSaver.save(holder, FarSquares.FILE, ResourceSaver.FLAG_COMPRESS)
	print("cut %dk -> %dk triangles in squares, %dk in blocks, %d KB" % [counts[0] / 1000, counts[1] / 1000, counts[2] / 1000,
		FileAccess.get_file_as_bytes(FarSquares.FILE).size() / 1024])


const USED := [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_COLOR, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2]


## `arrays` with only the triangles marked `least` or more, and only the corners they use.
func _kept(arrays: Array, marks: PackedByteArray, least: int) -> Array:
	var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var used := {}
	var order := PackedInt32Array()
	var fresh := PackedInt32Array()
	for t in marks.size():
		if marks[t] < least:
			continue
		for j in 3:
			var i := index[t * 3 + j]
			if not used.has(i):
				used[i] = order.size()
				order.append(i)
			fresh.append(used[i])
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	for a: int in USED:
		var from: Variant = arrays[a]
		var to: Variant = from.duplicate()
		to.resize(order.size())
		for k in order.size():
			to[k] = from[order[k]]
		out[a] = to
	out[Mesh.ARRAY_INDEX] = fresh
	return out
