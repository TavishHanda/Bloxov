@tool
extends RefCounted
## Cuts a big building model into chunks as it is imported (owner, 2026-12-24: 160 FPS looking off the park, 30 looking
## across it; tools/building_import.gd calls it). The park's and Riptide's models are zones up to 200 m long, and a
## mesh is drawn whole when any corner of it is in view, then again whole for each sun shadow: every wall behind you
## and every room under the ground. In chunks only what's in view is drawn, and only near chunks cast shadows.
## Nothing changes on screen up close; pieces SMALL_SIZE and smaller stop drawing SMALL_FAR metres out.

## A chunk is split again while it has more triangles than this and is longer than MIN_SIDE metres.
const MAX_TRIS := 5000
const MIN_SIDE := 14.0
## Separate pieces at most this long (m) are drawn as chunks of their own, only within SMALL_FAR of the camera (the
## outdoor kit's clutter uses 80 too).
const SMALL_SIZE := 0.5
const SMALL_FAR := 80.0
const SMALL_FAR_MARGIN := 8.0
## Everything wholly below this height (m) goes in chunks of its own: rooms under the ground.
const GROUND := -0.2


## Cuts `node`'s first surface into child MeshInstance3Ds and leaves its other (small) surfaces on it. Does nothing to
## a mesh that's small already.
static func cut(node: MeshInstance3D) -> void:
	var mesh := node.mesh as ArrayMesh
	if mesh == null or mesh.surface_get_array_index_len(0) / 3 <= MAX_TRIS:
		return
	var arrays := mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var middles := PackedVector3Array()
	middles.resize(index.size() / 3)
	for t in middles.size():
		middles[t] = (points[index[t * 3]] + points[index[t * 3 + 1]] + points[index[t * 3 + 2]]) / 3.0
	var small := _small(points, index)
	var groups := [PackedInt32Array(), PackedInt32Array(), PackedInt32Array(), PackedInt32Array()]
	for t in middles.size():
		var under := maxf(points[index[t * 3]].y, maxf(points[index[t * 3 + 1]].y, points[index[t * 3 + 2]].y)) < GROUND
		groups[int(small[t] != 0) + 2 * int(under)].append(t)
	var flags := mesh.surface_get_format(0) & Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES
	for g in 4:
		var chunks: Array[PackedInt32Array] = []
		_split(groups[g], middles, chunks)
		for tris in chunks:
			var part := MeshInstance3D.new()
			part.name = "%s_%d" % ["Bits" if g & 1 else "Chunk", node.get_child_count()]
			part.mesh = _chunk(arrays, tris, mesh.surface_get_material(0), flags)
			part.cast_shadow = node.cast_shadow
			if g & 1:
				part.visibility_range_end = SMALL_FAR
				part.visibility_range_end_margin = SMALL_FAR_MARGIN
			node.add_child(part)
			part.owner = node.owner if node.owner != null else node
	node.mesh = _without_first(mesh)


## The land outside Frontlines and the fence round it are one model 1.5 km wide with the camera always inside it, so it was
## drawn whole and in full detail in every view, and again for the sun's shadows (0.43.0). Cut into the land (no shadow), the
## fence's posts, its wire in FENCE_CELL squares and the roads and rails running on outside: those only near you.
const FENCE_CELL := 88.0
const FENCE_OUT := 182.0
## The fence's barbed wire and its arms (THIN metres wide at most) stop WIRE_FAR metres from a square's middle (60 m or more from
## you): under half a pixel there.
const THIN := 0.06
const WIRE_FAR := 105.0
const ROAD_FAR := 240.0   # (from its middle, 300 m from the map's: you see it from its own end of the map)


## (Changing how this cuts? Change a setting in outdoor_border.glb.import too, as ensure_tangents was for this: the web build names
## its packs by the models and their settings (split_pck.py), so browsers would keep the model they have.)
static func cut_border(node: MeshInstance3D) -> void:
	var mesh := node.mesh as ArrayMesh
	var rest := ArrayMesh.new()
	for s in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(s)
		var flags := mesh.surface_get_format(s) & Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES
		var material := mesh.surface_get_material(s)
		var land := material is ShaderMaterial and material.resource_path.ends_with("ground.tres")
		if not land and mesh.surface_get_array_index_len(s) < 3 * 5000:   # (signs and the like: small already)
			rest.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, flags)
			rest.surface_set_material(rest.get_surface_count() - 1, material)
			continue
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var thin := PackedByteArray() if land else _thin(points, index)
		var cells := {}
		for t in index.size() / 3:
			var mid := (points[index[t * 3]] + points[index[t * 3 + 1]] + points[index[t * 3 + 2]]) / 3.0
			var key := Vector3i.ZERO
			if not land and maxf(absf(mid.x), absf(mid.z)) > FENCE_OUT:   # (the roads and rails running on outside: a piece a side)
				key = Vector3i(int(signf(mid.x)), 2, 0) if absf(mid.x) > absf(mid.z) else Vector3i(0, 2, int(signf(mid.z)))
			elif not land and thin[t] != 0:
				key = Vector3i(roundi(mid.x / FENCE_CELL), 1, roundi(mid.z / FENCE_CELL))
			(cells.get_or_add(key, []) as Array).append(t)
		for key: Vector3i in cells:
			if land:
				index = _lighten_far(arrays, FENCE_OUT + 55.0)
				arrays[Mesh.ARRAY_INDEX] = index
				cells[key] = range(index.size() / 3)
			var part := MeshInstance3D.new()
			part.name = "%s_%d_%d" % ["Land" if land else ["Fence", "Wire", "Road"][key.y], key.x, key.z]
			part.mesh = _chunk(arrays, PackedInt32Array(cells[key]), material, flags)
			if land or key.y > 0:
				part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if key.y > 0:
				part.visibility_range_end = WIRE_FAR if key.y == 1 else ROAD_FAR
				part.visibility_range_end_margin = SMALL_FAR_MARGIN
			node.add_child(part)
			part.owner = node.owner if node.owner != null else node
	node.mesh = rest


## The land's triangles with those more than `from` metres out in a lighter level of detail (the hills, deep in the haze).
static func _lighten_far(arrays: Array, from: float) -> PackedInt32Array:
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var near := PackedInt32Array()
	var far := PackedInt32Array()
	for t in range(0, index.size(), 3):
		var mid := (points[index[t]] + points[index[t + 1]] + points[index[t + 2]]) / 3.0
		var to := far if maxf(absf(mid.x), absf(mid.z)) > from else near
		for k in 3:
			to.append(index[t + k])
	var maker := ImporterMesh.new()
	var its := arrays.duplicate()
	its[Mesh.ARRAY_INDEX] = far
	maker.add_surface(Mesh.PRIMITIVE_TRIANGLES, its)
	maker.generate_lods(60.0, 25.0, [])
	for i in maker.get_surface_lod_count(0):
		if maker.get_surface_lod_size(0, i) <= 40.0:
			far = maker.get_surface_lod_indices(0, i)
	near.append_array(far)
	return near


## `node`'s mesh as it was before `cut` (tools that work on a whole building: far_bake.gd).
static func whole(node: MeshInstance3D) -> ArrayMesh:
	var chunks := node.find_children("*", "MeshInstance3D", false, false).filter(func(n: Node) -> bool:
		return String(n.name).begins_with("Chunk_") or String(n.name).begins_with("Bits_"))
	if chunks.is_empty():
		return node.mesh
	var joined := []
	for chunk: MeshInstance3D in chunks:
		var arrays := chunk.mesh.surface_get_arrays(0)
		if joined.is_empty():
			joined = arrays
			continue
		var base: int = joined[Mesh.ARRAY_VERTEX].size()
		for a in Mesh.ARRAY_INDEX:
			if joined[a] != null:
				joined[a].append_array(arrays[a])
		for v: int in arrays[Mesh.ARRAY_INDEX]:
			joined[Mesh.ARRAY_INDEX].append(base + v)
	var made := ArrayMesh.new()
	made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, joined)
	made.surface_set_material(0, (chunks[0] as MeshInstance3D).mesh.surface_get_material(0))
	for i in node.mesh.get_surface_count():
		made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, node.mesh.surface_get_arrays(i))
		made.surface_set_material(i + 1, node.mesh.surface_get_material(i))
	return made


## 1 for each triangle of a separate piece (triangles that share corners) at most SMALL_SIZE long.
static func _small(points: PackedVector3Array, index: PackedInt32Array) -> PackedByteArray:
	var at := {}   # corner position (mm) -> its number
	var corner := PackedInt32Array()
	corner.resize(points.size())
	for i in points.size():
		corner[i] = at.get_or_add(Vector3i((points[i] * 1000.0).round()), at.size())
	var root := PackedInt32Array(range(at.size()))
	for t in range(0, index.size(), 3):
		var a := _find(root, corner[index[t]])
		for k in [1, 2]:
			root[_find(root, corner[index[t + k]])] = a
	var boxes := {}
	for i in points.size():
		var r := _find(root, corner[i])
		boxes[r] = (boxes[r] as AABB).expand(points[i]) if boxes.has(r) else AABB(points[i], Vector3.ZERO)
	var out := PackedByteArray()
	out.resize(index.size() / 3)
	for t in out.size():
		out[t] = int((boxes[_find(root, corner[index[t * 3]])] as AABB).get_longest_axis_size() <= SMALL_SIZE)
	return out


## 1 for each triangle of a separate piece at most THIN across (its area against its length).
static func _thin(points: PackedVector3Array, index: PackedInt32Array) -> PackedByteArray:
	var at := {}
	var corner := PackedInt32Array()
	corner.resize(points.size())
	for i in points.size():
		corner[i] = at.get_or_add(Vector3i((points[i] * 1000.0).round()), at.size())
	var root := PackedInt32Array(range(at.size()))
	for t in range(0, index.size(), 3):
		var a := _find(root, corner[index[t]])
		for k in [1, 2]:
			root[_find(root, corner[index[t + k]])] = a
	var boxes := {}
	var areas := {}
	for t in range(0, index.size(), 3):
		var r := _find(root, corner[index[t]])
		var a := points[index[t]]
		var b := points[index[t + 1]]
		var c := points[index[t + 2]]
		areas[r] = float(areas.get(r, 0.0)) + (b - a).cross(c - a).length() * 0.5
		boxes[r] = ((boxes[r] if boxes.has(r) else AABB(a, Vector3.ZERO)) as AABB).expand(a).expand(b).expand(c)
	var out := PackedByteArray()
	out.resize(index.size() / 3)
	for t in out.size():
		var r := _find(root, corner[index[t * 3]])
		out[t] = int(float(areas[r]) <= 4.0 * THIN * (boxes[r] as AABB).size.length())
	return out


static func _find(root: PackedInt32Array, i: int) -> int:
	while root[i] != i:
		root[i] = root[root[i]]
		i = root[i]
	return i


## Halves `tris` across their longest side until every part is small enough.
static func _split(tris: PackedInt32Array, middles: PackedVector3Array, into: Array[PackedInt32Array]) -> void:
	if tris.is_empty():
		return
	var box := AABB(middles[tris[0]], Vector3.ZERO)
	for t in tris:
		box = box.expand(middles[t])
	if tris.size() <= MAX_TRIS or box.get_longest_axis_size() <= MIN_SIDE:
		into.append(tris)
		return
	var axis := box.get_longest_axis_index()
	var along := PackedFloat32Array()
	along.resize(tris.size())
	for i in tris.size():
		along[i] = middles[tris[i]][axis]
	along.sort()
	# (the middle triangle, but never so far off centre that a chunk stays nearly as long as it was)
	var line := clampf(along[along.size() / 2], box.position[axis] + box.size[axis] * 0.3, box.position[axis] + box.size[axis] * 0.7)
	var low := PackedInt32Array()
	var high := PackedInt32Array()
	for t in tris:
		if middles[t][axis] < line:
			low.append(t)
		else:
			high.append(t)
	_split(low, middles, into)
	_split(high, middles, into)


## A mesh of triangles `tris` of `arrays`, with what the importer gives one: levels of detail and a lighter mesh for
## its shadow. Tangents are left out (the atlas shaders have no normal map).
static func _chunk(arrays: Array, tris: PackedInt32Array, material: Material, flags: int) -> ArrayMesh:
	var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var moved := {}
	var from := PackedInt32Array()
	var new_index := PackedInt32Array()
	for t in tris:
		for k in 3:
			var v := index[t * 3 + k]
			if not moved.has(v):
				moved[v] = from.size()
				from.append(v)
			new_index.append(moved[v])
	var count: int = (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	for a in Mesh.ARRAY_INDEX:
		if arrays[a] == null or a == Mesh.ARRAY_TANGENT:
			continue
		var stride: int = arrays[a].size() / count
		var list: Variant = arrays[a].duplicate()
		list.resize(from.size() * stride)
		for i in from.size():
			for s in stride:
				list[i * stride + s] = arrays[a][from[i] * stride + s]
		out[a] = list
	out[Mesh.ARRAY_INDEX] = new_index
	var maker := ImporterMesh.new()
	maker.add_surface(Mesh.PRIMITIVE_TRIANGLES, out, [], {}, material, "", flags)
	maker.generate_lods(60.0, 25.0, [])
	var made := maker.get_mesh()
	made.shadow_mesh = _shadow(maker, out, flags)
	return made


## Corners only, shared between faces: fewer to work out for the shadow. It has to be compressed when the mesh itself
## is (`flags`): the shadow pass reads both the same way, and Riptide's shadows went wrong without.
static func _shadow(maker: ImporterMesh, arrays: Array, flags: int) -> ArrayMesh:
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var at := {}
	var corner := PackedInt32Array()
	corner.resize(points.size())
	for i in points.size():
		corner[i] = at.get_or_add(points[i], at.size())
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = PackedVector3Array(at.keys())
	out[Mesh.ARRAY_INDEX] = _through(arrays[Mesh.ARRAY_INDEX], corner)
	var lods := {}
	for i in maker.get_surface_lod_count(0):
		lods[maker.get_surface_lod_size(0, i)] = _through(maker.get_surface_lod_indices(0, i), corner)
	var made := ArrayMesh.new()
	made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out, [], lods, flags)
	return made


static func _through(index: PackedInt32Array, corner: PackedInt32Array) -> PackedInt32Array:
	var out := PackedInt32Array()
	out.resize(index.size())
	for i in index.size():
		out[i] = corner[index[i]]
	return out


## `mesh`'s surfaces after the first (an empty mesh when there are none).
static func _without_first(mesh: ArrayMesh) -> ArrayMesh:
	var rest := ArrayMesh.new()
	for i in range(1, mesh.get_surface_count()):
		rest.add_surface_from_arrays(mesh.surface_get_primitive_type(i), mesh.surface_get_arrays(i), [], {},
			mesh.surface_get_format(i) & Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
		rest.surface_set_material(i - 1, mesh.surface_get_material(i))
	return rest
