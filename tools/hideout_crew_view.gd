extends SceneTree
## Pictures of the hideout crew at each thing they do (HideoutCrew.acts) and one walking. Writes PNGs to the folder
## given (default /tmp/hideout_crew/).
##   xvfb-run -a godot --rendering-driver opengl3 -s tools/hideout_crew_view.gd -- [out=/some/dir]
var out := "/tmp/hideout_crew/"


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.substr(4).trim_suffix("/") + "/"
	DirAccess.make_dir_recursive_absolute(out)
	_run.call_deferred()


func _shot(world: Node3D, name: String, eye: Vector3, at: Vector3, wait := 20) -> void:
	var walker: HideoutWalker = world.walker
	walker.locked = true
	walker.global_position = eye - Vector3.UP * walker.camera.position.y
	walker.camera.look_at(at)
	for i in wait:
		await process_frame
	root.get_viewport().get_texture().get_image().save_png(out + name + ".png")
	print("saved ", out + name + ".png")


func _run() -> void:
	root.size = Vector2i(1280, 720)
	var world: Node3D = (load("res://scenes/hideout_world.tscn") as PackedScene).instantiate()
	root.add_child(world)
	for i in 120:
		await process_frame
	Profile.characters["picked"] = true   # (else the first-character picker covers the view)
	world.close_menu()
	if world.tutorial != null:
		world.tutorial.queue_free()
		world.tutorial = null
	world._click_hint.visible = false
	var crew: HideoutCrew = world.crew
	var them := crew.members.filter(func(m: Dictionary) -> bool: return m.has("act"))
	var k := 0
	for act: Dictionary in crew.acts:
		var m: Dictionary
		if not act["by"].is_empty():
			m = act["by"]
		else:
			m = them[k % them.size()]
			k += 1
			crew._leave(m)
			m["path"] = PackedVector3Array()
			(m["model"] as Node3D).position = act["at"]
			crew._arrive(m, act)
		m["settle"] = 1.0
		m["wait"] = 9999.0
		var model: Node3D = m["model"]
		model.position = act["at"]
		model.rotation.y = act["turn"]
		var at := model.global_position + Vector3.UP * 0.8
		var eye := at + model.global_basis * Vector3(0.9, 0.7, -2.3)
		if act["kind"] == "sleep":
			eye = at + model.global_basis * Vector3(-1.6, 0.2, 0.4)
		await _shot(world, "act_" + String(act["name"]), eye, at, 25)
		if act["kind"] != "sleep":   # (close up, from in front: hands and what's in them)
			await _shot(world, "close_" + String(act["name"]), at + model.global_basis * Vector3(0.3, 0.35, -1.45), at, 4)
	var w: Dictionary = them[0]
	for a: Dictionary in crew.acts:
		if a["by"].is_empty():
			crew._leave(w)
			w["path"] = crew.route((w["model"] as Node3D).position, a["at"])
			w["act"] = a
			a["by"] = w
			w["best"] = INF
			w["stuck"] = 0.0
			break
	for i in 40:
		await process_frame
	var wm: Node3D = w["model"]
	var wat := wm.global_position + Vector3.UP * 0.9
	await _shot(world, "walking", wat + wm.global_basis * Vector3(1.2, 0.5, -2.6), wat, 3)
	for k2 in 4:   # (walking side on, a few steps apart, close: arms against the body)
		wat = wm.global_position + Vector3.UP * 1.0
		await _shot(world, "walking_side_%d" % k2, wat + wm.global_basis * Vector3(2.2, 0.2, 0.0), wat, 7)
	wat = wm.global_position + Vector3.UP * 1.0
	await _shot(world, "walking_front", wat + wm.global_basis * Vector3(0.3, 0.3, -2.4), wat, 3)
	# You stood in someone's way: they step round you (0.40.17) rather than walk through you.
	var walker: HideoutWalker = world.walker
	var route: PackedVector3Array = w["path"]
	if route.size() > 0:
		var goal := route[route.size() - 1]
		var me := wm.global_position
		var ahead := Vector3(goal.x - me.x, 0, goal.z - me.z).normalized()
		var stand := me + ahead * 3.0
		walker.locked = true
		walker.global_position = Vector3(stand.x, walker.global_position.y, stand.z)
		walker.camera.look_at(me + Vector3.UP * 1.2)
		for k3 in 3:
			for i in 9:
				await process_frame
			root.get_viewport().get_texture().get_image().save_png(out + "dodge_%d.png" % k3)
			print("saved ", out + "dodge_%d.png" % k3)
	quit()
