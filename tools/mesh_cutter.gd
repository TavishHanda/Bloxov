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
