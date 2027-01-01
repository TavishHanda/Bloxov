@tool
extends EditorScenePostImport
## Import script for the building models (assets/models/buildings/*.glb, set in their .import files by
## art_source/scripts/make_building.py): their "kit_atlas" material becomes the shared atlas shader material
## (assets/materials/kit_atlas.tres), so every raid building draws all its kit textures with one material.

const ATLAS_MATERIAL := "res://assets/materials/kit_atlas.tres"
## The hideout's (0.43.14): the same sheet, without the raids' indoor light.
const HIDEOUT_MATERIAL := "res://assets/materials/hideout_atlas.tres"
## The outdoor kit's earth banks and crater rims (World art 0.17, outdoor step 2) are drawn like the ground.
const GROUND_MATERIAL := "res://assets/materials/ground.tres"
## What sways in the wind (0.28.0: wires, tent canvas, camo nets; make_outdoor.py): the atlas with a wind shader.
const SWAY_MATERIAL := "res://assets/materials/kit_sway.tres"
## Riptide's models (art_source/scripts/make_riptide.py): the same shader on Riptide's own sheet, so Frontlines' atlas
## never changes for them.
const RIPTIDE_MATERIAL := "res://assets/materials/riptide_atlas.tres"
## The park's models (map 3, art_source/scripts/make_park.py): the same shader on the park's own sheet.
const PARK_MATERIAL := "res://assets/materials/park_atlas.tres"
## The outdoor kit's small clutter ("Small_x_z" pieces, make_outdoor.py SMALL_KINDS): not drawn beyond this many metres
## from the camera (measured to each 30 m square's middle, each piece is up to ~20 m off that; the margin keeps it from flickering).
const SMALL_FAR := 80.0
const SMALL_FAR_MARGIN := 8.0
## The park's interiors (park round 2: furniture, "Interior_x_z" pieces, one per 20 m square, make_park.py): no sun
## shadow (they stand indoors), and not drawn past this many metres from the camera (to each square's middle).
const INTERIOR_FAR := 45.0
const INTERIOR_FAR_MARGIN := 5.0
## Models kept whole. The rest with a big mesh are cut into chunks (tools/mesh_cutter.gd), so only what's in view is drawn.
const WHOLE := ["hideout"]


func _post_import(scene: Node) -> Object:
	var material: Material = load(HIDEOUT_MATERIAL if get_source_file().get_file() == "hideout.glb" else ATLAS_MATERIAL)
	var ground: Material = load(GROUND_MATERIAL) if ResourceLoader.exists(GROUND_MATERIAL) else null
	var sway: Material = load(SWAY_MATERIAL) if ResourceLoader.exists(SWAY_MATERIAL) else null
	var riptide: Material = load(RIPTIDE_MATERIAL) if ResourceLoader.exists(RIPTIDE_MATERIAL) else null
	var park: Material = load(PARK_MATERIAL) if ResourceLoader.exists(PARK_MATERIAL) else null
	for node in [scene] + scene.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := node as MeshInstance3D
		if mesh_instance == null or mesh_instance.mesh == null:
			continue
		if String(mesh_instance.name).begins_with("Small_"):   # (0.39.39: the outdoor kit's small clutter: no sun shadow)
			mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			# (0.39.40: and not drawn at all past 80 m, the margin keeps a piece from flickering at the edge)
			mesh_instance.visibility_range_end = SMALL_FAR
			mesh_instance.visibility_range_end_margin = SMALL_FAR_MARGIN
		if String(mesh_instance.name).begins_with("Interior_"):
			mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mesh_instance.visibility_range_end = INTERIOR_FAR
			mesh_instance.visibility_range_end_margin = INTERIOR_FAR_MARGIN
		for i in mesh_instance.mesh.get_surface_count():
			var surface := mesh_instance.mesh.surface_get_material(i)
			if surface != null and surface.resource_name == "kit_atlas":
				mesh_instance.mesh.surface_set_material(i, material)
			elif surface != null and surface.resource_name == "ground" and ground != null:
				mesh_instance.mesh.surface_set_material(i, ground)
			elif surface != null and surface.resource_name == "kit_sway" and sway != null:
				mesh_instance.mesh.surface_set_material(i, sway)
			elif surface != null and surface.resource_name == "riptide_atlas" and riptide != null:
				mesh_instance.mesh.surface_set_material(i, riptide)
			elif surface != null and surface.resource_name == "park_atlas" and park != null:
				mesh_instance.mesh.surface_set_material(i, park)
		if not String(mesh_instance.name).begins_with("Interior_") \
				and not get_source_file().get_file().get_basename() in WHOLE and get_source_file().contains("/buildings/"):
			(load("res://tools/mesh_cutter.gd") as GDScript).call(&"cut", mesh_instance)
		if mesh_instance.mesh.get_surface_count() > 1 and get_source_file().get_file() == "outdoor_border.glb":
			(load("res://tools/mesh_cutter.gd") as GDScript).call(&"cut_border", mesh_instance)
	return scene
