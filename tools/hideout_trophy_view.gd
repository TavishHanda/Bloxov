extends SceneTree
## Pictures of the hideout's trophy case: empty, part way, new ones waiting, and full. Changes the profile in memory only
## (never saved).   xvfb-run -a godot --rendering-driver opengl3 -s tools/hideout_trophy_view.gd -- [out=/some/dir]
var out := "/tmp/hideout_trophies/"


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.substr(4).trim_suffix("/") + "/"
	DirAccess.make_dir_recursive_absolute(out)
	_run.call_deferred()


func _run() -> void:
	root.size = Vector2i(1280, 800)
	Profile.load_profile()
	Profile.characters["picked"] = true
	Profile.tutorial = {"step": Profile.TUTORIAL_DONE, "tips": false, "seen": []}
	var world: Node3D = (load("res://scenes/hideout_world.tscn") as PackedScene).instantiate()
	root.add_child(world)
	for i in 40:
		await process_frame
	world.close_menu()
	world._hud.visible = false
	var case: HideoutTrophies = world.trophies
	var cam := Camera3D.new()
	cam.fov = 60.0
	world.add_child(cam)
	cam.make_current()
	# Each stage: the stats, trader levels, how many jobs are done, bench level, characters, expeditions, all looked at?
	var some := {"raids": 34, "extracts": 14, "earned": 130000, "k_bon": 2, "k_volt": 1, "x_frontlines": 11, "x_park": 3, "dailies": 7}
	var full := {"raids": 140, "extracts": 104, "earned": 1200000, "k_bon": 9, "k_volt": 4, "k_raijin": 2, "k_ace": 3, "k_orbit": 2,
		"k_bloxov": 1, "x_frontlines": 50, "x_riptide": 27, "x_park": 25, "dailies": 120}
	var stages := {
		"empty": [{}, {}, 0, 1, [], 0, true],
		"some": [some, {"guns": 2, "supplies": 3}, 5, 1, ["vega", "patch"], 0, true],
		"new": [some, {"guns": 2, "supplies": 3}, 5, 1, ["vega", "patch"], 0, false],
		"full": [full, {"guns": 9, "supplies": 9, "valuables": 9, "ming": 9, "meds": 9}, 27, Crafting.max_level(), Characters.ORDER, 5, true],
	}
	for stage: String in stages:
		var s: Array = stages[stage]
		Profile.stats = Profile.DEFAULT_STATS.duplicate()
		Profile.stats.merge(s[0], true)
		Profile.trader_levels = {}
		for id: String in s[1]:
			Profile.trader_levels[id] = mini(s[1][id], Traders.max_level(id))
		Profile.quests_done.assign(Quests.LIST.keys().filter(func(q: String) -> bool: return not TrophyList.PROOF.has(q)).slice(0, s[2]))
		Profile.bench_level = s[3]
		Profile.characters["unlocked"] = Array(s[4])
		Profile.characters["chars"] = {"vega": {"lvl_points": 20}} if stage == "full" else {}
		Profile.expeditions = s[5]
		var seen := {}
		for id: String in TrophyList.LIST:
			seen[id] = 99 if s[6] else 0
		case._seen = {Profile.mode: seen}
		case._shown = ""
		var before := Time.get_ticks_usec()
		case.refresh()
		print("%s: built in %.1f ms" % [stage, (Time.get_ticks_usec() - before) / 1000.0])
		await _shot(cam, case, Vector3(0.0, 1.5, 3.2), Vector3(0.0, 1.4, 0.0), stage)
	await _shot(cam, case, Vector3(-0.45, 1.75, 1.75), Vector3(-0.3, 1.2, 0.0), "near")
	await _shot(cam, case, Vector3(1.3, 1.7, 4.7), Vector3(0.0, 1.3, 0.0), "room")
	for look: Array in Decor.SPOTS["trophies"]:
		Profile.decor["trophies"] = look[0]
		case.refresh()
		await _shot(cam, case, Vector3(0.0, 1.5, 3.2), Vector3(0.0, 1.4, 0.0), "look_" + String(look[0]))
	print("saved trophy pictures to ", out)
	quit()


func _shot(cam: Camera3D, case: Node3D, from: Vector3, to: Vector3, name: String) -> void:
	cam.global_position = case.global_transform * from
	cam.look_at(case.global_transform * to)
	for i in 6:
		await process_frame
	root.get_viewport().get_texture().get_image().save_png(out + name + ".png")
