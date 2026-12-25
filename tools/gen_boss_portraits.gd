extends SceneTree
## The bosses' pictures on the war table (scripts/map_select.gd, PORTRAIT): one transparent 200x260 PNG each, aiming, as
## they look in a raid. Re-run after changing a boss's model:
##   xvfb-run -a godot --rendering-driver opengl3 -s tools/gen_boss_portraits.gd [-- only=raijin,ace]
## Writes assets/textures/war_table/<name>.png (then run `godot --headless --import`).
const OUT := "res://assets/textures/war_table/"
const SCENES := {"bon": "boss", "volt": "boss_volt", "raijin": "boss_raijin", "ace": "boss_ace", "orbit": "boss_orbit"}


func _initialize() -> void:
	var only: Array = SCENES.keys()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("only="):
			only = Array(a.substr(5).split(","))
	var vp := SubViewport.new()
	vp.size = Vector2i(200, 260)
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_CLEAR_COLOR
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.85, 0.83, 0.8)
	env.environment.ambient_light_energy = 0.6
	vp.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, 150, 0)
	sun.light_energy = 1.1
	vp.add_child(sun)
	var cam := Camera3D.new()
	cam.fov = 30.0
	vp.add_child(cam)
	for who: String in only:
		var one := (load("res://scenes/%s.tscn" % SCENES[who]) as PackedScene).instantiate() as Scav
		one.puppet = true
		vp.add_child(one)
		await process_frame
		one.set_process(false)
		one.set_physics_process(false)
		one.pick_look(1)
		for i in 30:
			one.body_pose.update(1.0 / 60.0)
		cam.look_at_from_position(Vector3(1.0, 1.6, -4.6), Vector3(0.04, 1.02, 0))
		for i in 4:
			await process_frame
		await RenderingServer.frame_post_draw
		vp.get_texture().get_image().save_png(ProjectSettings.globalize_path(OUT) + who + ".png")
		print("saved ", who)
		one.free()
	quit()
