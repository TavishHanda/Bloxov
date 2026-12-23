extends SceneTree
## Pictures of the hideout's pets (0.41.18) for the SHOP's cards: one transparent PNG per look in PetLooks.LOOKS but the
## free one. Re-run after adding a pet or changing a model:
##   xvfb-run -a godot --rendering-driver opengl3 -s tools/gen_pet_pictures.gd
## Writes assets/textures/skins/pet_<look>.png (then run `godot --headless --import`).
const OUT := "res://assets/textures/skins/"
const SIZE := Vector2i(640, 400)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.size = SIZE
	root.transparent_bg = true
	var stage := Node3D.new()
	root.add_child(stage)
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_CLEAR_COLOR
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color(0.9, 0.92, 1.0)
	world.environment.ambient_light_energy = 0.75
	stage.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, -50, 0)
	sun.light_energy = 1.25
	stage.add_child(sun)
	var camera := Camera3D.new()
	camera.fov = 20.0
	stage.add_child(camera)
	camera.current = true
	for look: String in PetLooks.LOOKS:
		if look == PetLooks.FREE:
			continue
		# The pet itself does the posing: stood mid-step, its tail up.
		var pet := HideoutCat.new()
		stage.add_child(pet)
		pet._on = true
		pet.wear(look)
		pet.set_physics_process(false)
		pet.state = "walk"
		pet._phase = 1.2
		pet._time = 1.0
		for i in 40:
			pet._pose(0.1)
		var box := AABB()
		for part: MeshInstance3D in pet.find_children("*", "MeshInstance3D", true, false):
			if part.is_visible_in_tree():
				var own := part.global_transform * part.mesh.get_aabb()
				box = own if box.size == Vector3.ZERO else box.merge(own)
		# From its front left and a little above, looking to the left.
		var middle := box.get_center()
		camera.look_at_from_position(middle + Vector3(-1.0, 0.5, -1.0).normalized() * maxf(box.size.y * 3.7, box.size.z * 2.6), middle)
		for i in 6:
			await process_frame
		var picture := root.get_texture().get_image()
		picture.get_region(picture.get_used_rect().grow(4)).save_png("%spet_%s.png" % [OUT, look])
		print("saved pet_%s" % look)
		pet.free()
	quit()
