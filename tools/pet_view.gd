extends SceneTree
## Pictures of the hideout's pets (PetLooks), each one stood, sat and lying down by the stove, and some of them together.
##   xvfb-run -a godot --rendering-driver opengl3 --fixed-fps 30 -s tools/pet_view.gd -- [out=/some/dir]
##     [looks=smoke,fox] [group=ginger,fox,rat] [spot=x,z] [turn=radians]
var out := "/tmp/pets/"
var looks: Array = PetLooks.LOOKS.keys()
var group: Array = []
var turn := -0.1
var spot := Vector3.ZERO   # where they pose, from where you walk in


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.substr(4).trim_suffix("/") + "/"
		elif a.begins_with("looks="):
			looks = Array(a.substr(6).split(",", false))
		elif a.begins_with("group="):
			group = Array(a.substr(6).split(",", false))
		elif a.begins_with("turn="):
			turn = float(a.substr(5))
		elif a.begins_with("spot="):
			var xz := a.substr(5).split_floats(",")
			spot = Vector3(xz[0], 0.0, xz[1])
	DirAccess.make_dir_recursive_absolute(out)
	_run.call_deferred()


func _run() -> void:
	root.size = Vector2i(1280, 720)
	Profile.characters["picked"] = true   # (no first-pick screen in the way)
	var world: Node3D = (load("res://scenes/hideout_world.tscn") as PackedScene).instantiate()
	root.add_child(world)
	for i in 20:
		await process_frame
	world.close_menu()
	if world.tutorial != null:
		world.tutorial.queue_free()
		world.tutorial = null
	world._click_hint.visible = false
	world._hud.visible = false
	var cat: HideoutCat = world.cat
	cat.visible = false
	cat.set_physics_process(false)
	world.walker.locked = true
	world.walker.global_position = cat.global_position + Vector3(-1.5, 0.0, 0.5)   # (the room round you is drawn)
	var cam := Camera3D.new()
	cam.fov = 40.0
	world.add_child(cam)
	cam.make_current()
	var at: Vector3 = (world.find_child("Spawn", true, false) as Node3D).global_position + spot
	at.y = cat.global_position.y
	if group.is_empty():
		for look: String in looks:
			var pet := _pet(world, look, at)
			for pose: String in ["walk", "sit", "loaf"]:
				_set_pose(pet, pose)
				pet.rotation.y = turn
				var shape := PetLooks.build_of(look)
				var tall: float = (shape["leg"] + shape["half"] * 2.0 + 0.2) * shape["size"]
				cam.global_position = at + Vector3(-0.95, 0.62, -1.15) * (0.22 + tall * 1.35)
				cam.look_at(at + Vector3.UP * tall * 0.46)
				await _save("%s_%s" % [look, pose])
			pet.free()
	else:
		var poses := ["sit", "walk"]
		for i in group.size():
			var row := i % 2
			var pet := _pet(world, group[i], at + Vector3((i - (group.size() - 1) * 0.5) * 0.52, 0.0, 0.55 * row))
			_set_pose(pet, poses[row])
			pet.rotation.y = (i - (group.size() - 1) * 0.5) * 0.13   # (the ends turned in a little)
		cam.fov = 50.0
		cam.global_position = at + Vector3(0.0, 0.95, -3.1)
		cam.look_at(at + Vector3.UP * 0.42)
		await _save("group")
	print("saved pet pictures to ", out)
	quit()


func _pet(world: Node3D, look: String, at: Vector3) -> HideoutCat:
	var pet := HideoutCat.new()
	pet.look = look
	world.add_child(pet)
	pet.setup(world, world.walker)
	pet.set_physics_process(false)
	pet.global_position = at
	return pet


func _set_pose(pet: HideoutCat, pose: String) -> void:
	pet.state = pose
	pet._phase = 1.2
	pet._time = 1.0
	for i in 40:
		pet._pose(0.1 if i < 39 else 0.0)
	pet.eyes_open.visible = true
	pet.eyes_shut.visible = false


func _save(name_: String) -> void:
	for i in 3:
		_hide_screens()
		await process_frame
	root.get_texture().get_image().save_png(out + name_ + ".png")


## No loading curtain, menu or HUD in the way.
func _hide_screens() -> void:
	for layer in root.find_children("*", "CanvasLayer", true, false):
		(layer as CanvasLayer).visible = false
