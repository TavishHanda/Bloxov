class_name Layered
## Fewer draw calls for the small models a raid is full of (0.41.35, owner: "he gets up to 160 FPS... it goes all the way
## down to 30"): loot boxes, doors, guns in others' hands and backpacks were built from up to 11 materials a mesh, each a
## draw call of its own and more for its shadow, even behind walls. tools/gen_layered.gd joins each mesh into one surface
## (assets/models/layered.res; same triangles, same textures) and `apply` puts those in. Looks only: never on a server.
## Your own gun in first person keeps its separate materials.

const MESHES := "res://assets/models/layered.res"

## "<model .glb>#<node name>" -> its joined mesh. Loaded on first use.
static var _meshes := {}


## Swaps every mesh under `root` that has a joined version for it. A mesh with a material of its own put on (a gun
## part's finish) stays as it is.
static func apply(root: Node) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if _meshes.is_empty():
		_meshes = load(MESHES).get_meta(&"meshes")
	for node in [root] + root.find_children("*", "MeshInstance3D", true, false):
		var piece := node as MeshInstance3D
		if piece == null or piece.mesh == null or piece.material_override != null:
			continue
		var joined: Mesh = _meshes.get(key(piece))
		if joined == null or range(piece.get_surface_override_material_count()).any(
				func(i: int) -> bool: return piece.get_surface_override_material(i) != null):
			continue
		piece.mesh = joined


## From JOIN_FROM metres a loot container or a door nobody has touched is drawn as one piece (0.43.0): a bank of school
## lockers was 15 of them, and everything in a building within 40 m is drawn, walls or not. `unjoin` before any of it moves.
const JOIN_FROM := 14.0
const JOINED := &"Joined"
static var _joined := {}   # what's in it -> its mesh


static func join(root: Node3D) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var pieces: Array[MeshInstance3D] = []
	var id := ""
	for node in root.find_children("*", "MeshInstance3D", true, false):
		var piece := node as MeshInstance3D
		if piece.mesh == null or not piece.visible or piece.material_override != null:
			continue
		pieces.append(piece)
		id += "%d%s|" % [piece.mesh.get_instance_id(), _place(root, piece)]
	if pieces.size() < 2:
		return
	if not _joined.has(id):
		var tools := {}   # material -> what's drawn with it
		for piece in pieces:
			for i in piece.mesh.get_surface_count():
				var tool: SurfaceTool = tools.get_or_add(piece.get_active_material(i), SurfaceTool.new())
				tool.append_from(piece.mesh, i, _place(root, piece))
		var mesh := ArrayMesh.new()
		for material: Material in tools:
			(tools[material] as SurfaceTool).commit(mesh)
			mesh.surface_set_material(mesh.get_surface_count() - 1, material)
		_joined[id] = mesh
	var whole := MeshInstance3D.new()
	whole.name = JOINED
	whole.mesh = _joined[id]
	whole.visibility_range_begin = JOIN_FROM
	whole.visibility_range_end = pieces[0].visibility_range_end
	whole.cast_shadow = pieces[0].cast_shadow
	root.add_child(whole)
	for piece in pieces:
		piece.visibility_parent = piece.get_path_to(whole)


static func unjoin(root: Node3D) -> void:
	var whole := root.get_node_or_null(NodePath(JOINED)) as MeshInstance3D
	if whole == null:
		return
	for node in root.find_children("*", "MeshInstance3D", true, false):
		if node != whole:
			(node as MeshInstance3D).visibility_parent = NodePath()
	root.remove_child(whole)
	whole.queue_free()


static func _place(root: Node3D, piece: Node3D) -> Transform3D:
	var at := piece.transform
	var over := piece.get_parent() as Node3D
	while over != null and over != root:
		at = over.transform * at
		over = over.get_parent() as Node3D
	return at


## What `piece`'s joined mesh is filed under: the model file its mesh came from, and its node name.
static func key(piece: MeshInstance3D) -> String:
	return "%s#%s" % [piece.mesh.resource_path.get_slice("::", 0), piece.name]
