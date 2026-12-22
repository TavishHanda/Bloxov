extends RefCounted
## Small 3D models of every item, for the inventory icons (tools/render_icons.gd). Guns and attachments use their real
## models (assets/models/guns), the medium backpack its own; everything else is made in Blender by
## art_source/scripts/make_items.py. The renderer fits each model to the item's grid size, so only the
## proportions matter. x is right, y is up, the camera looks from +z.
## No real brands or logos on anything (docs/STORE_RULES.md).

const GUNS := {"ak": "hound", "reaper": "reaper", "pistol": "stinger", "smg": "wasp", "shotgun": "mauler", "sniper": "lancer",
	"viper": "viper", "hornet": "hornet", "brawler": "brawler", "talon": "talon", "arclight": "arclight", "mutt": "mutt", "jolt": "jolt",
	"red_dot": "att_red_dot", "scope_4x": "att_scope_4x", "scope_8x": "att_scope_8x", "suppressor": "att_suppressor",
	"choke": "att_choke", "foregrip": "att_foregrip"}
## Items shown with a model from the game itself (0.19.8, owner: the medium backpack is the green one scavs wear),
## and how it's turned (degrees) to face the camera.
const MODELS := {"backpack_medium": ["res://assets/models/characters/scav_backpack.glb", Vector3(0, 180, 0)]}
## Where the Blender models are. They live outside the game's files (only their pictures ship), so they're read straight
## from disk.
const GEAR_DIR := "res://art_source/items/"



## The model for item `id`, or null if it has none.
static func build(id: String) -> Node3D:
	var data: Dictionary = ItemDB.ITEMS.get(id, {})
	if data.has("look") and GUNS.has(data["look"]):   # (0.40.0) a tiered attachment: another's model in its finish
		var tiered := build(data["look"])
		GunViewModels.apply_finish(tiered, data.get("finish", ""))
		return tiered
	if GUNS.has(id):
		var scene := load("res://assets/models/guns/%s.glb" % GUNS[id]) as PackedScene
		var gun := scene.instantiate() as Node3D
		var holder := Node3D.new()
		gun.rotation_degrees.y = -90.0          # muzzle to the right
		holder.add_child(gun)
		return holder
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
