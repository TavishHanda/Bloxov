extends SceneTree
## Pictures of the traders and the ordinary enemies for the quests screen (0.41.42): one transparent PNG each, head and
## chest from the front. Re-run after changing a trader's look or an enemy's model:
##   xvfb-run -a godot --rendering-driver opengl3 -s tools/gen_face_portraits.gd
## Writes assets/textures/faces/<id>.png (then run `godot --headless --import`).
const OUT := "res://assets/textures/faces/"
const SIZE := Vector2i(200, 160)
## Enemy id -> [model, what it wears] (a slot left out: whatever seed 1 gives).
const ENEMIES := {
	"scav": ["scav", {"Head": "balaclava_olive", "Hat": "ushanka", "Top": "tracksuit_blue", "Vest": "rig_sand"}],
	"raider": ["raider", {}],
	"sniper": ["scav", {"Head": "balaclava_black", "Hat": "cap_sand", "Top": "woodland", "Vest": "rig_olive"}],
}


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
	camera.position = Vector3(0.2, 1.65, -2.6)
	camera.look_at(Vector3(0, 1.45, 0))
	for trader: String in Traders.LIST:
		await _shoot(stage, "trader", trader, TraderLooks.look(trader))
	for enemy: String in ENEMIES:
		await _shoot(stage, ENEMIES[enemy][0], enemy, ENEMIES[enemy][1])
	quit()


func _shoot(stage: Node3D, file: String, id: String, look: Dictionary) -> void:
	var model := (load("res://assets/models/characters/%s.glb" % file) as PackedScene).instantiate() as Node3D
	model.set_script(load("res://scripts/pixel_model.gd"))
	(model as PixelModel).randomize_outfit = false
	stage.add_child(model)
	(model as PixelModel).pick_outfit_seeded(1, look)
	var gun := model.get_node_or_null("Gun") as Node3D
	if gun != null:
		gun.visible = false
	var pose := BodyPose.new(model)
	pose.armed = false
	pose.update(0.0)
	model.rotation.y = deg_to_rad(-14.0)
	for f in 6:
		await process_frame
	var path := "%s%s.png" % [OUT, id]
	root.get_viewport().get_texture().get_image().save_png(path)
	print("saved ", path)
	model.free()
