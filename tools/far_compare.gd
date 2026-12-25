extends SceneTree
## Checks that buildings look the same when drawn from their far mesh (0.39.37: from FarView.NEAR metres past their
## sides). Runs a real Frontlines raid, stands a camera round every building just past where it switches (eye height
## and up a little, 8 ways), and renders each view twice: that building from its far mesh, and from its full model (water and
## leaves move between the two, so a little difference is noise).
## Prints how many pixels differ per building and saves the worst view of each side by side (left: game, right: full)
## to the scratch folder given as out=<dir> (default user://far_compare).
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --rendering-driver opengl3 --resolution 1280x720 -s tools/far_compare.gd
## Not part of the smoke test.

const WAYS := 8
const PAST := [2.0, 12.0]   # (metres past the switch)
const HEIGHTS := [1.7, 6.0]

var main: Node
var camera: Camera3D


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var out := "user://far_compare"
	var only := []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.substr(4)
		elif not a.contains("="):
			only.append(a)
	DirAccess.make_dir_recursive_absolute(out)
	_full(true)
	RaidMap.scene_path = "res://scenes/maps/old_bloxov.tscn"
	root.size = Vector2i(1280, 720)
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	current_scene = main
	for i in 90:
		await process_frame
	var player := main.get_node("Player") as Node3D
	player.process_mode = Node.PROCESS_MODE_DISABLED
	player.visible = false
	for e: Node in get_nodes_in_group("enemies"):
		e.process_mode = Node.PROCESS_MODE_DISABLED
	main.find_child("HUD", true, false).visible = false
	camera = Camera3D.new()
	camera.fov = 75.0
	camera.far = 600.0
	main.add_child(camera)
	camera.make_current()
	var total := [0, 0]
	for n: GeometryInstance3D in get_nodes_in_group(&"far_view_full"):   # (0.41.31: drawn whatever the far mesh does)
		for part: GeometryInstance3D in [n] + n.find_children("*", "GeometryInstance3D", false, false):
			part.visibility_parent = NodePath()
			part.visibility_range_end = 0.0
	for full: GeometryInstance3D in get_nodes_in_group(&"far_view_full"):
		var model := full.get_parent() as Node3D
		while model.get_parent() != null and String(model.get_parent().name) != "Models":
			model = model.get_parent() as Node3D
		var name := model.scene_file_path.get_file().get_basename() if model.scene_file_path != "" else String(model.name)
		if not only.is_empty() and not name in only:
			continue
		var centre: Vector3 = _far_of(full).global_transform * _far_of(full).get_aabb().get_center()
		var switch := FarView.distance(_far_of(full))
		var worst := [-1, null, null]
		var sum := 0
		var views := 0
		for past: float in PAST:
			for h: float in HEIGHTS:
				for k in WAYS:
					var a := TAU * k / WAYS
					var at := centre + Vector3(sin(a), 0.0, cos(a)) * (switch + past)
					at.y = _ground(at) + h
					camera.look_at_from_position(at, centre, Vector3.UP)
					_full(false, full)
					var game := await _shot()
					_full(true)
					var whole := await _shot()
					var diff := _diff(game, whole)
					sum += diff
					views += 1
					if diff > worst[0]:
						worst = [diff, game, whole]
		total[0] += sum
		total[1] += views
		print("FAR COMPARE %-18s switch %4.1f m: %6.3f%% of pixels differ on average, worst view %6.3f%%" % [name, switch,
			100.0 * sum / views / (1280 * 720), 100.0 * worst[0] / (1280 * 720)])
		var pair := Image.create(2560, 720, false, Image.FORMAT_RGB8)
		pair.blit_rect(worst[1], Rect2i(0, 0, 1280, 720), Vector2i.ZERO)
		pair.blit_rect(worst[2], Rect2i(0, 0, 1280, 720), Vector2i(1280, 0))
		pair.save_png(out.path_join(name + ".png"))
	_full(true)
	print("FAR COMPARE all: %.3f%% of pixels differ on average" % [100.0 * total[0] / maxi(total[1], 1) / (1280 * 720)])
	quit(0)


func _ground(at: Vector3) -> float:
	var ground: Variant = main.find_child("Blocks", true, false)
	if ground != null and ground.has_method("ground_height"):
		return ground.ground_height(at)
	return 0.0


func _far_of(full: Node) -> GeometryInstance3D:
	return full.get_parent().find_children("Far*", "GeometryInstance3D", false, false)[0]


## on: every building drawn from its full model; off: `only` from its far mesh (whatever the distance), the rest full.
func _full(on: bool, only: GeometryInstance3D = null) -> void:
	for n: GeometryInstance3D in get_nodes_in_group(&"far_view_full"):
		n.visibility_range_end = 0.0
		n.visible = on or n != only
	for n: GeometryInstance3D in get_nodes_in_group(&"far_view_far"):
		n.visibility_range_begin = 0.0
		n.visible = not on and n.get_parent() == only.get_parent()


func _shot() -> Image:
	for i in 3:
		await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	image.convert(Image.FORMAT_RGB8)
	return image


## Pixels where any channel differs by more than 24 (of 255).
func _diff(a: Image, b: Image) -> int:
	var da := a.get_data()
	var db := b.get_data()
	var n := 0
	for p in range(0, da.size(), 3):
		if absi(da[p] - db[p]) > 24 or absi(da[p + 1] - db[p + 1]) > 24 or absi(da[p + 2] - db[p + 2]) > 24:
			n += 1
	return n
