extends SceneTree
# Screenshots of the teammate pings (PingHUD) in the raid scene's test map: a spot, loot and an enemy, two of them out
# of view at the edges (one ping a player, so several made-up teammates), then with the touch controls on, then on the map.
# xvfb-run -a godot --rendering-driver opengl3 --resolution 1280x720 -s tools/ping_view.gd -- out=/tmp/ping [map=res://scenes/maps/x.tscn]
# Writes <out>-raid.png, <out>-touch.png, <out>-map.png.

func _initialize() -> void:
	_run.call_deferred()


func _shot(path: String) -> void:
	for i in 12: await process_frame
	root.get_viewport().get_texture().get_image().save_png(path)


func _run() -> void:
	var out := "/tmp/ping"
	RaidMap.scene_path = ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="): out = a.substr(4)
		if a.begins_with("map="): RaidMap.scene_path = a.substr(4)
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	current_scene = main
	for i in 60: await process_frame
	var player := main.get_node("Player") as Player
	var hud := main.get_node("HUD")
	var pings: PingHUD = hud.pings
	TouchInput.set_active(true)
	TouchInput.paused = false
	TouchInput.active = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	Network.main.names[78] = "Bravo"
	Network.main.teammates = [78] as Array[int]
	var at := player.camera.global_transform
	var put := func() -> void:
		pings.marks.clear()
		pings.add(0, PingHUD.Kind.SPOT, at * Vector3(-7, -1, -30))
		pings.add(78, PingHUD.Kind.ENEMY, at * Vector3(9, 0.5, -42))
		pings.add(79, PingHUD.Kind.LOOT, at * Vector3(2.2, -1.2, -9))
		pings.add(80, PingHUD.Kind.ENEMY, at * Vector3(60, 0, -5))
		pings.add(81, PingHUD.Kind.ENEMY, at * Vector3(-12, 0, 40))
	put.call()
	await _shot(out + "-raid.png")
	TouchInput.active = true
	Network.main.mode = Network.Mode.CLIENT
	Network.main.in_raid = true
	put.call()
	await _shot(out + "-touch.png")
	Network.main.mode = Network.Mode.OFFLINE
	Network.main.in_raid = false
	TouchInput.active = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	hud.map_hud.toggle()
	put.call()
	await _shot(out + "-map.png")
	quit()
