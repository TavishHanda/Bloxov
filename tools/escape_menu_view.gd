extends SceneTree
# Screenshots of the raid's Escape menu (every page, LEAVE RAID's question, the touch page) and the hideout's.
# xvfb-run -a godot --rendering-driver opengl3 --resolution 1280x720 -s tools/escape_menu_view.gd -- [out=/tmp/esc] [map=park|riptide|frontlines] [wide]
# Add --fixed-fps 60: frames are only drawn for the pictures (render_loop_enabled), the rest of the wait is quick.
# Writes <out>-quests.png, -settings.png, -controls.png, -leave.png, -touch.png, -hideout.png, -hideout-options.png,
# -stash-options.png, -inventory-quests.png. No map = the small
# test map (fast). wide: a phone's shape.

var out := "/tmp/esc"


func _initialize() -> void:
	_run.call_deferred()


func _shot(id: String, frames := 4) -> void:
	RenderingServer.render_loop_enabled = true
	for i in frames:
		await process_frame
	root.get_viewport().get_texture().get_image().save_png("%s-%s.png" % [out, id])
	RenderingServer.render_loop_enabled = false


func _run() -> void:
	RaidMap.scene_path = ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.substr(4)
		elif a.begins_with("map="):
			RaidMap.scene_path = {"park": RaidMap.MAPS[2][1], "riptide": RaidMap.MAPS[1][1], "frontlines": RaidMap.FRONTLINES}[a.substr(4)]
		elif a == "wide":
			root.size = Vector2i(1560, 720)
	RenderingServer.render_loop_enabled = false
	Profile.reset()
	var world: Node = (load("res://scenes/hideout_world.tscn") as PackedScene).instantiate()
	root.add_child(world)
	current_scene = world
	for i in 40:
		await process_frame
	world.open_game_menu()
	await _shot("hideout")
	world.game_menu.open_options()
	await _shot("hideout-options")
	world.queue_free()
	await process_frame
	var screen: Node = (load("res://scenes/hideout.tscn") as PackedScene).instantiate()
	root.add_child(screen)
	for i in 5:
		await process_frame
	(screen.find_child("OptionsButton", true, false) as Button).pressed.emit()
	await _shot("stash-options")
	screen.queue_free()
	await process_frame
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	current_scene = main
	for i in 30:
		await process_frame
	Quests.raid_started(RaidMap.map_index())
	Quests.record_kill("scav", "pistol")
	Quests.record_kill("scav", "pistol")
	var cover := main.get_node_or_null("LoadingCover")
	if cover != null:
		cover.free()
	var menu: PauseMenu = main.get_node("HUD").menu
	main.get_node("HUD").resume_pending = false
	await _shot("first")
	var before := Time.get_ticks_usec()
	menu.visible = false
	menu.visible = true
	print("opening it takes %d us" % (Time.get_ticks_usec() - before))
	for id: String in ["quests", "settings", "controls"]:
		menu.show_page(id)
		await _shot(id)
	menu.ask_leave()
	await _shot("leave")
	menu.cancel_leave()
	TouchInput.active = true
	TouchInput.paused = true
	menu.show_page("controls")
	await _shot("touch")
	TouchInput.active = false
	TouchInput.paused = false
	menu.visible = false
	main.get_node("HUD").loot_ui.open_for(null)
	main.get_node("HUD").loot_ui.show_quests(true)
	await _shot("inventory-quests")
	main.get_node("HUD").loot_ui.close()
	quit()
