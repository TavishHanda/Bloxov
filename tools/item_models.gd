extends RefCounted
## Small 3D models of every item, for the inventory icons (tools/render_icons.gd). The medium backpack is its own model
## from the game; everything else is made in Blender by art_source/scripts/make_items.py and make_item_guns.py (guns and
## attachments, 0.40.85). The renderer fits each model to the item's grid size, so only the proportions matter. x is
## right, y is up, the camera looks from +z.
## No real brands or logos on anything (docs/STORE_RULES.md).

## Items shown with a model from the game itself (0.19.8, owner: the medium backpack is the green one scavs wear),
## and how it's turned (degrees) to face the camera.
const MODELS := {"backpack_medium": ["res://assets/models/characters/scav_backpack.glb", Vector3(0, 180, 0)]}
## Where the Blender models are. They live outside the game's files (only their pictures ship), so they're read straight
## from disk.
const GEAR_DIR := "res://art_source/items/"



## The model for item `id`, or null if it has none.
static func build(id: String) -> Node3D:
	if MODELS.has(id):
		var model := (load(MODELS[id][0]) as PackedScene).instantiate() as Node3D
		model.rotation_degrees = MODELS[id][1]
		var base := Node3D.new()
		base.add_child(model)
		return base
	if FileAccess.file_exists(GEAR_DIR + id + ".glb"):
		var doc := GLTFDocument.new()
		var state := GLTFState.new()
		if doc.append_from_file(ProjectSettings.globalize_path(GEAR_DIR + id + ".glb"), state) != OK:
			return null
		var gear := Node3D.new()
		gear.add_child(doc.generate_scene(state))
		return gear
	return null
