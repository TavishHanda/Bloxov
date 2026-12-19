extends SceneTree
## Pictures of every skin (0.40.27 shop skins, 0.40.31 all of them): one transparent PNG per skin in Characters.SKINS,
## the character from the front, unarmed, for the SHOP's cards and the character screen. Re-run after adding a skin
## or changing a character model:
##   xvfb-run -a godot --rendering-driver opengl3 -s tools/gen_skin_portraits.gd
## Writes assets/textures/skins/<character>_<skin>.png (then run `godot --headless --import`).
const OUT := "res://assets/textures/skins/"
const SIZE := Vector2i(240, 330)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.size = SIZE
	root.transparent_bg = true
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var stage := Node3D.new()
	root.add_child(stage)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.85, 0.83, 0.8)
	env.ambient_light_energy = 0.6
	var we := WorldEnvironment.new()
	we.environment = env
	stage.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, 150, 0)
	sun.light_energy = 1.1
	stage.add_child(sun)
	var camera := Camera3D.new()
	camera.fov = 30.0
	stage.add_child(camera)
	camera.current = true
	camera.position = Vector3(0.3, 1.5, -5.1)
	camera.look_at(Vector3(0, 1.05, 0))
	var all := []
	for who: String in Characters.SKINS:
		for skin: String in Characters.SKINS[who]:
			all.append({"char": who, "skin": skin})
	for item: Dictionary in all:
		var model := (load("res://assets/models/characters/%s.glb" % item["char"]) as PackedScene).instantiate() as Node3D
		model.set_script(load("res://scripts/pixel_model.gd"))
		(model as PixelModel).randomize_outfit = false
		stage.add_child(model)
		var choices := {}
		for slot: String in (model as PixelModel).outfit_slots():
			choices[slot] = item["skin"]
		(model as PixelModel).pick_outfit(choices)
		var gun := model.get_node_or_null("Gun") as Node3D
		if gun != null:
			gun.visible = false
		var pose := BodyPose.new(model)
		pose.armed = false
		pose.update(0.0)
		model.rotation.y = deg_to_rad(-14.0)
		for f in 6:
			await process_frame
		var path := "%s%s_%s.png" % [OUT, item["char"], item["skin"]]
		root.get_viewport().get_texture().get_image().save_png(path)
		print("saved ", path)
		model.free()
	quit()
