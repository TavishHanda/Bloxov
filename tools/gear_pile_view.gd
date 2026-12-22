extends SceneTree
## Pictures of the body bags where they'd really lie: a street, a slope and beside a wall on Bloxov Frontlines, shut and open.
##   xvfb-run -a godot --rendering-driver opengl3 -s tools/body_bag_view.gd -- [out=/tmp/bag] [old]
## Writes <out>-<spot>-<shut|open>.png. `old`: the plain bag they were before.


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var out := "/tmp/bag"
	var old := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.substr(4)
		old = old or a == "old"
	RaidMap.scene_path = "res://scenes/maps/old_bloxov.tscn"
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	for c in main.get_children():
		if not c.name in ["WorldEnvironment", "Sun", "Clouds", "Level", "Loot"]:
			main.remove_child(c)
			c.free()
	main.set_script(null)
	root.add_child(main)
	current_scene = main
	var cam := Camera3D.new()
	main.add_child(cam)
	cam.current = true
	root.size = Vector2i(960, 540)
	for i in 10:
		await physics_frame
	var space := cam.get_world_3d().direct_space_state
	var spots := {"street": Vector3(-100, 0, -84), "slope": Vector3.INF, "steps": Vector3.INF}
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	for i in 60000:
		if spots["slope"] != Vector3.INF and spots["steps"] != Vector3.INF:
			break
		var at := Vector3(rng.randf_range(-170, 170), 0, rng.randf_range(-170, 170))
		var h: Array[float] = []
		var normal := Vector3.UP
		for x: float in [-0.6, 0.0, 0.6]:
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3(x, 14, 0), at + Vector3(x, -10, 0), 1))
			h.append(hit.position.y if not hit.is_empty() else INF)
			normal = hit.normal if not hit.is_empty() else normal
		var rise := h[2] - h[0]
		if absf(rise) < 0.4 or absf(rise) > 0.85 or absf(h[1] - (h[0] + h[2]) / 2.0) > 0.16:
			continue
		var kind := "steps" if normal.y > 0.999 else "slope"
		if spots[kind] == Vector3.INF:
			spots[kind] = at
	var titles := ["Nova's Body", "Raider Body", "Raijin"]
	var n := 0
	for spot: String in spots:
		var at: Vector3 = spots[spot]
		if at == Vector3.INF:
			continue
		var down := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3(0, 14, 0), at + Vector3(0, -10, 0), 1))
		at = down.position
		var bag := LootContainer.spawn_bag(main, at, "Dropped Items" if old else titles[n % 3], [["bandage", 1]], 0.0, not old)
		bag.rotation.y = 0.2
		n += 1
		cam.look_at_from_position(at + Vector3(0.9, 1.7, -2.3), at + Vector3(0, 0.2, 0))
		for open in [false, true]:
			bag.set_open(open)
			for i in 45:
				await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("%s-%s-%s.png" % [out, spot, "open" if open else "shut"])
	quit()
