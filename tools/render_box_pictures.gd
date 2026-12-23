extends SceneTree
## Pictures of Ming's boxes for his screen (0.41.9, owner: "add an actual gear box, like a drawing of it"): each box of
## Traders.BOXES shut, and with its lid lifted (shown while you point at the card). Made from the same models the
## opening plays, so re-run it after changing art_source/scripts/make_ming_boxes.py:
##   xvfb-run -a godot --rendering-driver opengl3 -s tools/render_box_pictures.gd
## Writes assets/icons/boxes/<box>.png and <box>_open.png, transparent background, same size and framing.

const OUT := "res://assets/icons/boxes"
const SIZE := Vector2i(440, 300)
const SUPERSAMPLE := 3
## How far into the "open" clip the lid is lifted for the second picture (seconds).
const LIFTED := 0.225


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var view := SubViewport.new()
	view.transparent_bg = true
	view.own_world_3d = true
	view.msaa_3d = Viewport.MSAA_4X
	view.size = SIZE * SUPERSAMPLE
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	env.ambient_light_energy = 0.6
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var world := WorldEnvironment.new()
	world.environment = env
	view.add_child(world)
	for light: Array in [[1.3, Color(1.0, 0.96, 0.88), Vector3(-48, 35, 0)], [0.45, Color(0.8, 0.88, 1.0), Vector3(-15, -120, 0)]]:
		var sun := DirectionalLight3D.new()
		sun.light_energy = light[0]
		sun.light_color = light[1]
		sun.rotation_degrees = light[2]
		view.add_child(sun)
	var camera := Camera3D.new()
	camera.fov = 19.0
	var eye := Vector3(0, 1.75, 3.9)
	camera.transform = Transform3D(Basis.looking_at(Vector3(0, 0.42, 0) - eye), eye)
	view.add_child(camera)
	camera.current = true
	await process_frame
	for box: String in Traders.BOXES:
		var model := (load(BoxOpening.BOX_MODELS % box) as PackedScene).instantiate() as Node3D
		model.rotation_degrees.y = -24.0
		view.add_child(model)
		var glow := OmniLight3D.new()   # (something shines in there)
		glow.position = Vector3(0, 0.35, 0)
		glow.light_color = Color(1.0, 0.8, 0.4)
		glow.omni_range = 0.9
		glow.light_energy = 0.0
		view.add_child(glow)
		var player := model.find_child("AnimationPlayer", true, false) as AnimationPlayer
		await _shoot(view, box)
		player.play("open")
		player.seek(LIFTED, true)
		player.pause()
		(model.find_child("Box", true, false) as Node3D).position = Vector3.ZERO   # (stays on the ground, unstretched)
		(model.find_child("Box", true, false) as Node3D).scale = Vector3.ONE
		glow.light_energy = 3.0
		await _shoot(view, box + "_open")
		model.queue_free()
		glow.queue_free()
		await process_frame
	quit()


func _shoot(view: SubViewport, title: String) -> void:
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	var image := view.get_texture().get_image()
	image.convert(Image.FORMAT_RGBA8)
	image.resize(SIZE.x, SIZE.y, Image.INTERPOLATE_LANCZOS)
	image.save_png(ProjectSettings.globalize_path(OUT.path_join(title + ".png")))
	print("saved ", title)
