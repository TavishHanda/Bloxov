class_name TruckPreview
extends CharacterPreview
## The expedition truck in the CHARACTERS screen's little showroom (0.40.87, owner: the truck screen looked outdated).
## Parts you've built are solid; the rest are a faint outline of what's still to come. Drag to turn it.

## The truck is 7 m long: shrunk to stand where a character does, under the same lights.
const SCALE := 0.36
const START_TURN := 0.7

var _shown := []


func _build_scene() -> void:
	super()
	var eye := Vector3(0, 1.35, 5.2)
	camera.fov = 27.0
	camera.transform = Transform3D(Basis.looking_at(Vector3(0, 0.5, 0) - eye), eye)
	turn = START_TURN


## Shows the truck with `built` parts on it.
func show_parts(built: Array) -> void:
	if model != null and _shown == built:
		return
	_shown = built.duplicate()
	if model != null:
		view.remove_child(model)
		model.queue_free()
	model = Node3D.new()
	model.name = "Truck"
	model.scale = Vector3.ONE * SCALE
	var outline := StandardMaterial3D.new()
	outline.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	outline.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	outline.albedo_color = Color(HudStyle.BRASS, 0.13)
	for part: String in Expedition.PARTS:
		var piece := (load(ExpeditionCutscene.TRUCK_MODELS % part) as PackedScene).instantiate() as Node3D
		piece.rotation.y = PI
		model.add_child(piece)
		for m: GeometryInstance3D in piece.find_children("*", "GeometryInstance3D", true, false):
			if built.has(part):
				m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			else:
				m.material_override = outline
				m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	model.rotation.y = turn
	view.add_child(model)
	draw_hidden()


func _process(_delta: float) -> void:
	_count_hidden()
	if model != null and is_visible_in_tree():
		model.rotation.y = turn
