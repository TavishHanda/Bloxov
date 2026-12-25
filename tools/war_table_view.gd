extends SceneTree
## Screenshots of the war table (MapSelect, 0.41.24), one per map, and of the hideout menu's top bar:
##   xvfb-run -a godot --rendering-driver opengl3 --resolution 1280x720 -s tools/war_table_view.gd -- [out=/tmp/war_]
## Writes <out>0.png, 1.png, 2.png, queue.png (in the queue, made up), bar.png and bar_pvp.png.

var _out := "/tmp/war_"


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			_out = a.substr(4)
	Profile.reset()
	var hideout = (load("res://scenes/hideout.tscn") as PackedScene).instantiate()
	root.add_child(hideout)
	hideout.warm_picked_map = false
	await _shot("bar")
	hideout.open_map_select()
	for i in RaidMap.MAPS.size():
		(hideout.map_select.get_node("Map%d" % i) as Button).pressed.emit()
		await _shot(str(i))
	hideout.map_select.open(1, false, "Leave the queue to change the map.")
	hideout.map_select.set_go("LEAVE QUEUE", "Finding a raid... 0:24", true, true)
	await _shot("queue")
	hideout.map_select.close()
	Profile.mode = Profile.ONLINE
	hideout._refresh()
	hideout._update_raid_button()
	await _shot("bar_pvp")
	print("TOP BAR needs ", hideout._top_row.get_combined_minimum_size().x + 32.0)
	quit()


func _shot(id: String) -> void:
	for i in 10:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_out + id + ".png")
