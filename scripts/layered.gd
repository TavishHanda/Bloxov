class_name Layered
## Fewer draw calls for the small models a raid is full of (0.41.27, owner: "he gets up to 160 FPS... it goes all the way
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


## What `piece`'s joined mesh is filed under: the model file its mesh came from, and its node name.
static func key(piece: MeshInstance3D) -> String:
	return "%s#%s" % [piece.mesh.resource_path.get_slice("::", 0), piece.name]
