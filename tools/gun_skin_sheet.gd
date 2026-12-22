extends SceneTree
## A picture of the sample gun skins (art_source/scripts/make_gun_skins.py), read straight from a folder of .glb files:
##   xvfb-run -a godot --rendering-driver opengl3 --resolution 1500x500 -s tools/gun_skin_sheet.gd -- <folder>
## Writes <folder>/shot_<gun>_<skin>.png (the plain gun is <gun>_plain) and fp_<gun>_<skin>.png, the same gun in first person.

const GUNS := {"hound": ["winter", "tiger", "commander", "wildwood"], "wasp": ["dust", "toxic", "hazmat", "starfall"],
	"lancer": ["night", "autumn", "polar", "dragon"]}


func _initialize() -> void:
	var folder := OS.get_cmdline_user_args()[0]
	var stage := Node3D.new()
	root.add_child(stage)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("2b2d31")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.85, 0.9, 1.0)
	env.environment.ambient_light_energy = 0.75
	stage.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, 35, 0)
	sun.light_energy = 1.25
	stage.add_child(sun)
	var camera := Camera3D.new()
	camera.fov = 20.0
	stage.add_child(camera)
	for gun: String in GUNS:
		for skin: String in ["plain"] + GUNS[gun]:
			var model: Node3D
			if skin == "plain":
				model = (load("res://assets/models/guns/%s.glb" % gun) as PackedScene).instantiate()
			else:
				var state := GLTFState.new()
				var doc := GLTFDocument.new()
				if doc.append_from_file("%s/%s_%s.glb" % [folder, gun, skin], state) != OK:
					push_error("no model for %s %s" % [gun, skin])
					continue
				model = doc.generate_scene(state)
			stage.add_child(model)
			PixelModel.make_crisp(model)
			for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
				for i in part.mesh.get_surface_count():
					var material := part.mesh.surface_get_material(i) as BaseMaterial3D
					if material != null and material.resource_name.begins_with("gun_glow"):
						material.emission_enabled = true
						material.emission_texture = material.albedo_texture
						material.emission_energy_multiplier = 1.0
			# From the left and a little above, the muzzle to the left.
			var box := AABB()
			for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
				var own := part.transform * part.mesh.get_aabb()
				box = own if box.size == Vector3.ZERO else box.merge(own)
			var middle := box.get_center()
			camera.look_at_from_position(middle + Vector3(-1.0, 0.32, -0.42).normalized() * maxf(box.size.z * 1.38, box.size.y * 3.9), middle)
			for i in 4:
				await process_frame
			root.get_texture().get_image().save_png("%s/shot_%s_%s.png" % [folder, gun, skin])
			# First person, from the hip: the same place and hands as in a raid.
			var key: String = {"hound": "ak", "wasp": "smg", "lancer": "sniper"}[gun]
			var holder := Node3D.new()
			stage.add_child(holder)
			model.reparent(holder, false)
			holder.position = {"hound": Vector3(0.22, -0.2, -0.42)}.get(gun, GunViewModels.REST.get(key, Vector3.ZERO))
			GunViewModels.add_hands(holder, HeldGun.MODELS[key])
			camera.transform = Transform3D.IDENTITY
			camera.fov = 60.0
			await process_frame
			GunViewModels.pose_arms(holder, stage)
			for i in 4:
				await process_frame
			root.get_texture().get_image().save_png("%s/fp_%s_%s.png" % [folder, gun, skin])
			camera.fov = 20.0
			holder.queue_free()
			await process_frame
	quit()
