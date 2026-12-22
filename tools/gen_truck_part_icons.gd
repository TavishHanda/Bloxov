extends SceneTree
## Draws the picture of each expedition truck part for the truck screen (0.40.87), from the truck's own models.
## Re-run after changing the truck (art_source/scripts/make_truck.py):
##   xvfb-run -a godot --rendering-driver opengl3 -s tools/gen_truck_part_icons.gd
## Writes assets/textures/truck_parts/<part>.png.

const SIZE := Vector2i(256, 200)


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute("res://assets/textures/truck_parts")
	for part: String in Expedition.PARTS:
		var preview := TruckPreview.new()
		root.add_child(preview)
		preview.size = SIZE
		preview.view.size = SIZE
		preview.view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		preview.show_parts([])
		var pieces := preview.model.get_children()
		var keep := pieces[Expedition.PARTS.keys().find(part)] as Node3D
		for piece in pieces:
			if piece != keep:
				piece.free()
		for m: GeometryInstance3D in keep.find_children("*", "GeometryInstance3D", true, false):
			m.material_override = null
		# No floor or shadow, and the part fills the picture.
		for m in preview.view.get_children():
			if m is MeshInstance3D:
				m.visible = false
		await process_frame
		var bounds := AABB()
		for m: MeshInstance3D in keep.find_children("*", "MeshInstance3D", true, false):
			var b := m.global_transform * m.get_aabb()
			bounds = b if bounds.size == Vector3.ZERO else bounds.merge(b)
		var middle := bounds.get_center()
		var eye := middle + Vector3(0, 0.35, 1.0).normalized() * 6.0
		preview.camera.projection = Camera3D.PROJECTION_ORTHOGONAL
		preview.camera.size = maxf(bounds.size.y * 1.1 + bounds.size.z * 0.35, bounds.size.x * float(SIZE.y) / SIZE.x) * 1.05
		preview.camera.transform = Transform3D(Basis.looking_at(middle - eye), eye)
		for i in 4:
			await process_frame
		var image := preview.view.get_texture().get_image()
		image.save_png("res://assets/textures/truck_parts/%s.png" % part)
		print(part, " ", bounds)
		preview.free()
	quit()
