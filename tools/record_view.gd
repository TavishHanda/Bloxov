extends SceneTree
## Screenshots of the record and quests screen with a made-up save (0.41.42):
##   xvfb-run -a godot --rendering-driver opengl3 --resolution 1280x720 -s tools/record_view.gd -- [out=/tmp/record_] [touch]
## Writes <out>a.png (a day's quests, one done), <out>b.png (another day, the list scrolled) and <out>new.png (a new player).
## `touch`: with the phone tabs on the top bar.


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var out := "/tmp/record_"
	for a in args:
		if a.begins_with("out="):
			out = a.substr(4)
	Profile.reset()
	var hideout = (load("res://scenes/hideout.tscn") as PackedScene).instantiate()
	root.add_child(hideout)
	for i in 5:
		await process_frame
	if args.has("touch"):
		hideout._show_phone_nav(true)
	hideout.show_screen("record")
	await _shot(out + "new")
	Profile.stats = {"raids": 48, "extracts": 31, "deaths": 17, "earned": 1284000}
	Profile.trader_levels = {"guns": 2, "meds": 2, "supplies": 1}
	Profile.quests_done = ["zeroing_in", "spare_parts"]
	var today := Quests.daily_of(Quests.today())
	Profile.daily = {"day": Quests.today(), "progress": {today[0]: int(Quests.DAILY[today[0]]["count"]), today[1]: 1}, "done": [today[0]]}
	Profile.quest_progress = {"field_test": 2, "quiet_work": 3}
	hideout.record.refresh()
	await _shot(out + "a")
	for id: String in ["d_boss", "d_wheel", "d_raiders"]:
		hideout.record._today.add_child(hideout.record._daily_card(id))
	for i in 3:
		hideout.record._today.get_child(i).visible = false
	(hideout.record.find_children("*", "ScrollContainer", true, false)[0] as ScrollContainer).scroll_vertical = 420
	await _shot(out + "b")
	quit()


func _shot(path: String) -> void:
	for i in 10:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(path + ".png")
	print("saved ", path, ".png")
