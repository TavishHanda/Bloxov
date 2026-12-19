extends SceneTree
## Screenshots of the end-of-raid screen (extracted and killed) and the skill tree, for checking their look:
##   xvfb-run -a godot --rendering-driver opengl3 --resolution 1920x1080 -s tools/end_view.gd -- out=/tmp/ui/e_


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var out := "/tmp/"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.substr(4)
	Profile.reset()
	var back := ColorRect.new()
	back.color = Color("4a5a3a")
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(back)
	for result in ["extracted", "killed"]:
		var raid := Raid.new()
		raid.result = result
		raid.extract_used = "the Rail Yard"
		if result == "extracted":
			for i in 14:
				raid.loot_items.append([["ammo_rifle", "bandage", "ak", "pistol"][i % 4], 1 + i, "Thing"])
			raid.loot_value = 48200
		Characters.last_raid = {"id": "vega", "xp": 140, "level": 2, "levels_gained": 1 if result == "extracted" else 0,
			"bounty": 2500 if result == "extracted" else 0}
		var screen := RaidEndScreen.new(raid)
		root.add_child(screen)
		screen.show_result(3)
		screen._spectate.visible = true   # (the tallest it gets: online, with a teammate to watch)
		screen._squad.text = "BRAVO: STILL IN"
		screen._squad.visible = true
		for i in 150:
			await process_frame
		root.get_viewport().get_texture().get_image().save_png(out + "end_" + result + ".png")
		print(result, " panel needs ", screen._panel.get_combined_minimum_size(), " of ", screen.size)
		screen.queue_free()
		raid.queue_free()
		await process_frame
	var hideout = (load("res://scenes/hideout.tscn") as PackedScene).instantiate()
	root.add_child(hideout)
	for i in 5:
		await process_frame
	hideout.show_screen("characters")
	await process_frame
	hideout.character_screen.tree.open()
	for i in 10:
		await process_frame
	root.get_viewport().get_texture().get_image().save_png(out + "skill_tree.png")
	quit()
