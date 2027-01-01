extends SceneTree
## Bakes FarSquares' joined meshes for Frontlines:
##   xvfb-run -a godot --rendering-driver opengl3 -s tools/far_squares.gd
## Every member's lighter level of detail (off by EDGE metres at most), joined by material, small leftovers left out. Run it after
## changing a building's far mesh, an outdoor piece or a car.

const EDGE := 0.8
const SMALLEST := 60
const SMALLEST_OTHER := 500   # (triangles a square must have in a material for it to be worth a draw call)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	RaidMap.scene_path = RaidMap.FRONTLINES
	var main := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	current_scene = main
	await process_frame
	var out := {}
	var by := FarSquares.members(main)
	for key: Vector2i in by:
		var tools := {}   # material -> [verts, normals, colours, uv, uv2, index]
		for piece: MeshInstance3D in by[key]:
			for s in piece.mesh.get_surface_count():
				var mat := piece.get_active_material(s)
				var bucket: Array = tools.get_or_add(mat, [PackedVector3Array(), PackedVector3Array(), PackedColorArray(), PackedVector2Array(), PackedVector2Array(), PackedInt32Array()])
				_add(bucket, piece, s)
		var mesh := ImporterMesh.new()
		var line := "%s: %d pieces" % [key, (by[key] as Array).size()]
		for mat: Material in tools:
			var b: Array = tools[mat]
			var tris := (b[5] as PackedInt32Array).size() / 3
			if tris < (SMALLEST if mat.resource_path.ends_with("kit_atlas.tres") else SMALLEST_OTHER):
				continue
			var arrays := []
			arrays.resize(Mesh.ARRAY_MAX)
			arrays[Mesh.ARRAY_VERTEX] = b[0]
			arrays[Mesh.ARRAY_NORMAL] = b[1]
			arrays[Mesh.ARRAY_COLOR] = b[2]
			arrays[Mesh.ARRAY_TEX_UV] = b[3]
			arrays[Mesh.ARRAY_TEX_UV2] = b[4]
			arrays[Mesh.ARRAY_INDEX] = b[5]
			mesh.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, mat, "", Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
			line += ", %dk tris %s" % [tris / 1000, mat.resource_path.get_file().left(20)]
		if mesh.get_surface_count() == 0:
			continue
		# (no levels of detail: on shapes this boxy the lighter ones only come in past 500 m)
		out[key] = mesh.get_mesh()
		print(line)
	var holder := Resource.new()
	holder.set_meta(&"squares", out)
	DirAccess.make_dir_recursive_absolute(FarSquares.FILE.get_base_dir())
	ResourceSaver.save(holder, FarSquares.FILE, ResourceSaver.FLAG_COMPRESS)
	print("saved %s, %d KB" % [FarSquares.FILE, FileAccess.get_file_as_bytes(FarSquares.FILE).size() / 1024])
	quit()


## `index` without the loose parts too small to see from 70 m on: whole parts (faces that touch), so no holes are left.
const PART_SIZE := 0.9    # (metres corner to corner)
const PART_WIDTH := 0.32  # (metres across: bars, frames, wires)


func _big_parts(verts: PackedVector3Array, index: PackedInt32Array, scale: float) -> PackedInt32Array:
	var spot := {}                  # snapped place -> part
	var parent := PackedInt32Array()
	var of := PackedInt32Array()    # corner -> node
	of.resize(index.size())
	for k in index.size():
		var key := Vector3i((verts[index[k]] * 250.0).round())
		var n: int = spot.get(key, -1)
		if n < 0:
			n = parent.size()
			spot[key] = n
			parent.append(n)
		of[k] = n
	var find := func(x: int) -> int:
		while parent[x] != x:
			parent[x] = parent[parent[x]]
			x = parent[x]
		return x
	for k in range(0, index.size(), 3):
		var a: int = find.call(of[k])
		for j in [1, 2]:
			var c: int = find.call(of[k + j])
			if c != a:
				parent[c] = a
	var boxes := {}
	for k in index.size():
		var r: int = find.call(of[k])
		var v := verts[index[k]]
		boxes[r] = (boxes[r] as AABB).expand(v) if boxes.has(r) else AABB(v, Vector3.ZERO)
	var out := PackedInt32Array()
	for k in range(0, index.size(), 3):
		var size: Vector3 = (boxes[find.call(of[k])] as AABB).size * scale
		var mid := size.x + size.y + size.z - maxf(size.x, maxf(size.y, size.z)) - minf(size.x, minf(size.y, size.z))
		if size.length() >= PART_SIZE and mid >= PART_WIDTH:
			for j in 3:
				out.append(index[k + j])
	return out


func _add(b: Array, piece: MeshInstance3D, s: int) -> void:
	var arrays := piece.mesh.surface_get_arrays(s)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(verts.size()))
	var data := RenderingServer.mesh_get_surface(piece.mesh.get_rid(), s)
	for lod: Dictionary in data.get("lods", []):
		if float(lod["edge_length"]) <= EDGE:
			var raw: PackedByteArray = lod["index_data"]
			var short := verts.size() <= 65536
			var better := PackedInt32Array()
			better.resize(raw.size() / (2 if short else 4))
			for i in better.size():
				better[i] = raw.decode_u16(i * 2) if short else raw.decode_u32(i * 4)
			if better.size() < index.size():
				index = better
	var xf := piece.global_transform
	index = _big_parts(verts, index, xf.basis.get_scale().x)
	var turn := xf.basis.orthonormalized()
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var colours: Variant = arrays[Mesh.ARRAY_COLOR]
	var uv: Variant = arrays[Mesh.ARRAY_TEX_UV]
	var uv2: Variant = arrays[Mesh.ARRAY_TEX_UV2]
	var at := {}
	for i in index:
		if not at.has(i):
			at[i] = b[0].size()
			b[0].append(xf * verts[i])
			b[1].append(turn * normals[i])
			b[2].append(colours[i] if colours != null and not colours.is_empty() else Color.WHITE)
			b[3].append(uv[i] if uv != null and not uv.is_empty() else Vector2.ZERO)
			b[4].append(uv2[i] if uv2 != null and not uv2.is_empty() else Vector2.ZERO)
		b[5].append(at[i])
