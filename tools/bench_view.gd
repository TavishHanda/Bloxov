extends SceneTree
## Screenshots of the workbench, truck and materials locker screens and of a Ming box opening (0.40.87), with some made-up
## materials, to check the look and that each screen fits:
##   xvfb-run -a godot --rendering-driver opengl3 --resolution 1280x720 -s tools/bench_view.gd -- [out=/tmp/bench_]
## Writes <out>craft.png, truck.png, truck_leave.png, locker.png and ming.png and box_<box>_<item>_<1-6>.png.

var _out := "/tmp/bench_"


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			_out = a.substr(4)
	Profile.reset()
	var hideout = (load("res://scenes/hideout.tscn") as PackedScene).instantiate()
	root.add_child(hideout)
	for i in 5:
		await process_frame
	Profile.money = 84000
	Profile.stash.height = 40
	for a in [["scrap", 9], ["bolts", 14], ["gunpowder", 3], ["duct_tape", 4], ["wires", 7], ["med_supplies", 2],
			["bandage", 2], ["battery", 4], ["fuel_can", 3], ["ration", 8], ["cpu", 1]]:
		Profile.stash.add(a[0], a[1])
	Profile.truck.assign(["frame"])
	hideout.open_craft()
	await _shot("craft")
	hideout.open_expedition()
	await _shot("truck")
	Profile.truck.assign(Expedition.PARTS.keys())
	Profile.money = 640000
	hideout.open_expedition()
	hideout.expedition_screen._ask_leave()
	await _shot("truck_leave")
	Profile.locker.owned = true
	Profile.locker.store(Profile.stash)
	hideout.open_locker()
	await _shot("locker")
	hideout.open_trader_screen("ming")
	var opening: BoxOpening = hideout.box_opening
	await _shot("ming")
	for pair in [["gun_box", "pistol"], ["gun_box", "ak"], ["gear_box", "armor_heavy"], ["loot_box", "gold_bar"], ["loot_box", "diamond_ring"]]:
		opening.start(pair[0], pair[1])
		opening.set_process(false)
		var n := 0
		# Rattling, the light at the top of its climb, the lid just gone, the item out, and a while after.
		for step: float in [0.6, 0.55, opening.charge_length() - 0.1, 0.15, 0.4, 1.2]:
			n += 1
			opening._process(step)
			opening._player.advance(0.0 if n == 1 else step)
			if n != 2:
				await _shot("box_%s_%s_%d" % [pair[0], pair[1], n], 3)
		opening.set_process(true)
	quit()


func _shot(title: String, frames := 10) -> void:
	for i in frames:
		await process_frame
	root.get_viewport().get_texture().get_image().save_png(_out + title + ".png")
	print("saved ", _out, title, ".png")
