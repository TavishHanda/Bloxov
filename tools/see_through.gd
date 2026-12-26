extends SceneTree
## Looks for half-finished models (0.41.80): writes every triangle Frontlines draws, and every spot you can stand on, to
## a folder. tools/see_through.py then looks round from those spots and lists the faces seen from their undrawn side.
##     xvfb-run -a godot --rendering-driver opengl3 -s tools/see_through.gd -- /tmp/seen
##     python3 tools/see_through.py /tmp/seen

const HALF := 170.0       # metres: how far from the middle the map is searched
const STEP := 1.5
const DRAWN := ["Level", "Loot", "Ladders"]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var folder: String = args[0] if args.size() > 0 else "/tmp/seen"
	DirAccess.make_dir_recursive_absolute(folder)
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	for c in main.get_children():
		if not String(c.name) in DRAWN:
			main.remove_child(c)
			c.free()
	main.set_script(null)
	root.add_child(main)
	for i in 6:
		await physics_frame
	_write_triangles(main, folder)
	_write_spots((main as Node3D).get_world_3d().direct_space_state, folder)
	quit()


## triangles.f32: three corners each, in the map's space; surfaces.txt: one line per surface, "triangles|sides|node".
func _write_triangles(main: Node, folder: String) -> void:
	var out := FileAccess.open(folder + "/triangles.f32", FileAccess.WRITE)
	var lines := PackedStringArray()
	for n: MeshInstance3D in main.find_children("*", "MeshInstance3D", true, false):
		var path := str(main.get_path_to(n))
		if n.mesh == null or not n.is_visible_in_tree() or path.contains("/Far"):
			continue
		for s in n.mesh.get_surface_count():
			var sides := _sides(n.get_active_material(s))
			if sides == 0:
				continue
			var arrays := n.mesh.surface_get_arrays(s)
			var points: PackedVector3Array = n.global_transform * (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array)
			if arrays[Mesh.ARRAY_INDEX]:
				var flat := PackedVector3Array()
				for i: int in arrays[Mesh.ARRAY_INDEX]:
					flat.append(points[i])
				points = flat
			points.resize(points.size() - points.size() % 3)
			out.store_buffer(points.to_byte_array())
			lines.append("%d|%d|%s" % [points.size() / 3, sides, path])
	FileAccess.open(folder + "/surfaces.txt", FileAccess.WRITE).store_string("\n".join(lines))


## 1: drawn from its front only, 2: from both sides, 0: see-through (glass, cut-out pictures, water).
func _sides(mat: Material) -> int:
	if mat is BaseMaterial3D:
		if mat.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
			return 0
		return 1 if mat.cull_mode == BaseMaterial3D.CULL_BACK else 2
	if mat is ShaderMaterial and mat.shader:
		if mat.shader.resource_path.contains("water"):
			return 0
		return 2 if mat.shader.code.contains("cull_disabled") else 1
	return 1


## spots.f32: the feet of everybody who could stand on the map, on every floor.
func _write_spots(space: PhysicsDirectSpaceState3D, folder: String) -> void:
	var body := CapsuleShape3D.new()
	body.radius = 0.35
	body.height = 1.6
	var fit := PhysicsShapeQueryParameters3D.new()
	fit.shape = body
	fit.collision_mask = 1 | 8 | 512
	var spots := PackedVector3Array()
	for ix in int(HALF * 2 / STEP):
		for iz in int(HALF * 2 / STEP):
			var from := Vector3(ix * STEP - HALF, 40.0, iz * STEP - HALF)
			for floor_ in 14:
				var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, Vector3(from.x, -12.0, from.z), 1))
				if hit.is_empty():
					break
				fit.transform.origin = hit.position + Vector3.UP
				if hit.normal.y > 0.6 and space.intersect_shape(fit, 1).is_empty():
					spots.append(hit.position)
				from.y = hit.position.y - 0.25
	FileAccess.open(folder + "/spots.f32", FileAccess.WRITE).store_buffer(spots.to_byte_array())
	print("%d spots written to %s" % [spots.size(), folder])
