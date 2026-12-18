class_name FarView
## Far versions of the building models (World art 0.17, outdoor step 10: far view and speed pass). A building is drawn
## from its far mesh (assets/models/far/<model>.res, made by tools/far_bake.gd: its outside shell and what shows
## through its windows and doors, without the rooms nobody can see from there) once you're NEAR metres past its sides
## (0.39.37; it was 70 m from its middle). Up close (and from inside) it's the full model, insides and all. Looks
## only: collision is the map's boxes.

## Metres beyond a building's sides where its insides stop being drawn (on HIGH graphics; lower settings switch closer,
## GameSettings.FAR_SCALE). The switch is measured to the model's middle, so each model adds half its width.
const NEAR := 30.0
const FROM := 70.0      # (the most any building switches at, on HIGH)
## Only the full model has a margin (so standing at the switch doesn't flicker), and the far mesh starts MARGIN
## sooner: with a margin on both, a raid that began with you within MARGIN of the switch drew neither until you'd
## walked MARGIN away (0.39.37). In between both may draw; the far mesh is the full one's own outside triangles, so
## nothing changes on screen.
const MARGIN := 5.0
const MODELS := "res://assets/models/buildings/"
## Models with no far version (Riptide art step 1, 0.35.31): the switch is by distance to a model's middle, and the
## Leviathan's hull is 214 m long with its hold and Site Zero inside it, so you can stand in it 100 m from its
## middle; its far mesh (only what's seen from outside) would drop the hull's insides around you. It has no rooms
## to trim anyway, so a far mesh would save little.
## The park's models (map 3, art step 1, make_park.py) have none either: they are cut by zone, each up to ~100 m across,
## with the open park all round, and the whole park drew under the budgets without one (perf_view map=park).
const NO_FAR := ["leviathan_hull", "bridge_tower", "below_decks", "site_zero", "quay_front", "harbor_plaza", "north_point", "south_port",
	"park_backlot", "park_coaster", "park_drop_tower", "park_east", "park_frontier", "park_gate", "park_highway",
	"park_hotel", "park_hub", "park_lake", "park_midway", "park_north", "park_north_west", "park_outside_e",
	"park_outside_n", "park_outside_s", "park_outside_w", "park_parking", "park_sky_wheel", "park_splash",
	"park_tunnel", "park_west"]
const FAR := "res://assets/models/far/"


## Gives a building model (an instanced .glb) its far version, if one was baked. Skipped headless (servers, tests).
static func attach(model: Node3D) -> void:
	if DisplayServer.get_name() == "headless" or not model.scene_file_path.begins_with(MODELS):
		return
	var path := FAR + model.scene_file_path.get_file().get_basename() + ".res"
	if not ResourceLoader.exists(path):
		return
	var full := model if model is MeshInstance3D else model.find_children("*", "MeshInstance3D", true, false).front() as MeshInstance3D
	if full == null:
		return
	var box := full.mesh.get_aabb()
	full.set_meta(&"far_half", Vector2(box.size.x, box.size.z).length() * 0.5)
	var from := distance(full)
	full.visibility_range_end = from
	full.visibility_range_end_margin = MARGIN
	full.add_to_group(&"far_view_full")
	var far := MeshInstance3D.new()
	far.name = "Far"
	far.mesh = load(path)
	far.visibility_range_begin = from - MARGIN
	far.set_meta(&"far_half", full.get_meta(&"far_half"))
	far.add_to_group(&"far_view_far")
	if full == model:
		model.add_child(far)
	else:
		full.get_parent().add_child(far)
		far.transform = full.transform


## Where buildings switch to their far mesh with the current graphics setting: the most, or, given one of a model's
## two meshes, that model's switch (NEAR past its sides, measured from its middle as the engine does).
static func distance(mesh: GeometryInstance3D = null) -> float:
	var scale: float = GameSettings.FAR_SCALE[GameSettings.graphics]
	if mesh == null:
		return FROM * scale
	return minf(NEAR * scale + float(mesh.get_meta(&"far_half", 0.0)), FROM * scale)


## Moves every building's switch to the current graphics setting's distance (after the setting changes).
static func refresh(tree: SceneTree) -> void:
	for full: GeometryInstance3D in tree.get_nodes_in_group(&"far_view_full"):
		full.visibility_range_end = distance(full)
	for far: GeometryInstance3D in tree.get_nodes_in_group(&"far_view_far"):
		far.visibility_range_begin = distance(far) - MARGIN
