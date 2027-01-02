extends SceneTree
## Pictures of every gun skin (0.40.65) for the SHOP's cards: one transparent PNG per skin in GunSkins.SKINS, the gun from
## the side. Re-run after adding a skin or changing a model:
##   xvfb-run -a godot --rendering-driver opengl3 -s tools/gen_gun_skin_pictures.gd
## Writes assets/textures/skins/<weapon>_<skin>.png (then run `godot --headless --import`).
const OUT := "res://assets/textures/skins/"
const SIZE := Vector2i(560, 240)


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
	for weapon: String in GunSkins.SKINS:
		for skin: String in GunSkins.SKINS[weapon]:
			var model := HeldGun.instance(weapon, skin)
			stage.add_child(model)
			var box := AABB()
			for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
				var own := part.transform * part.mesh.get_aabb()
				box = own if box.size == Vector3.ZERO else box.merge(own)
			var middle := box.get_center()
			# From its left and a little above, the muzzle to the left.
			camera.look_at_from_position(middle + Vector3(-1.0, 0.32, -0.42).normalized() * maxf(box.size.z * 1.45, box.size.y * 3.6), middle)
			for i in 6:
				await process_frame
			root.get_texture().get_image().save_png("%s%s_%s.png" % [OUT, weapon, skin])
			print("saved %s_%s" % [weapon, skin])
			model.free()
	quit()
