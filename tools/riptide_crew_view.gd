extends SceneTree
## Riptide's enemies side by side, as the game dresses them (their scenes' model, outfit and gun), to check that you
## can tell them apart:
##   xvfb-run -a godot --rendering-driver opengl3 -s tools/riptide_crew_view.gd -- out=/tmp/crew [only=boss_raijin,trooper] [turn=180] [gray]
## Writes <out>.png. turn = degrees to turn them all; gray = flat silhouettes, the outline test.
const CREW := ["deckhand", "deckhand", "trooper", "trooper", "guard_riptide", "boss_raijin", "boss_ace", "boss_orbit"]


func _initialize() -> void:
	var out := "/tmp/crew"
	var crew: Array = CREW
	var turn := 0.0
	var gray := false
	var seeds := 3
	var size := Vector2i(1600, 620)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.substr(4)
		elif a.begins_with("only="):
			crew = Array(a.substr(5).split(","))
		elif a.begins_with("turn="):
			turn = float(a.substr(5))
		elif a.begins_with("seed="):
			seeds = int(a.substr(5))
		elif a.begins_with("size="):
			size = Vector2i(int(a.get_slice("=", 1).get_slice("x", 0)), int(a.get_slice("x", 1)))
		elif a == "gray":
			gray = true
	var vp := SubViewport.new()
	vp.size = size
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.own_world_3d = true
	root.add_child(vp)
	var world := Node3D.new()
	vp.add_child(world)
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("8d949a") if gray else Color("3a4046")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.8, 0.82, 0.86)
	e.ambient_light_energy = 0.45
	var env := WorldEnvironment.new()
	env.environment = e
	world.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38, 150, 0)
	sun.light_energy = 0.75
	sun.shadow_enabled = not gray
	world.add_child(sun)
	if not gray:
		var ground := MeshInstance3D.new()
		var plane := PlaneMesh.new()
		plane.size = Vector2(60, 60)
		var paint := StandardMaterial3D.new()
		paint.albedo_color = Color("4a4e50")
		plane.material = paint
		ground.mesh = plane
		world.add_child(ground)
	var bodies: Array[Scav] = []
	await process_frame   # (so each one is ready before it's dressed)
	for i in crew.size():
		var one := (load("res://scenes/%s.tscn" % crew[i]) as PackedScene).instantiate() as Scav
		one.puppet = true
		world.add_child(one)
		one.set_process(false)
		one.set_physics_process(false)
		one.pick_look(seeds + i)
		for k in 30:   # (into their stance: arms on the gun)
			one.body_pose.update(1.0 / 60.0)
		one.position = Vector3(((crew.size() - 1) / 2.0 - i) * 1.45, 0, 0)
		one.rotation.y = deg_to_rad(turn - 12.0)
		bodies.append(one)
	var cam := Camera3D.new()
	cam.fov = 24
	world.add_child(cam)
	var back := maxf(crew.size() * 1.45 / (2.0 * tan(deg_to_rad(12.0)) * size.x / size.y), 5.6) + 0.6
	cam.look_at_from_position(Vector3(0, 1.5, -back), Vector3(0, 1.12, 0))
	cam.current = true
	for i in 8:
		await process_frame
	if gray:
		var ink := StandardMaterial3D.new()
		ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		ink.albedo_color = Color.BLACK
		for one in bodies:
			for m in one.find_children("*", "GeometryInstance3D", true, false):
				(m as GeometryInstance3D).material_override = ink
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	vp.get_texture().get_image().save_png(out + ".png")
	print("saved %s.png" % out)
	quit()
