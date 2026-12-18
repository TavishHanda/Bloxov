extends SceneTree
## Pictures of map 3, the park (gray box, 2026-12-08): a top-down view of the whole map and views from the sky and
## from head height, for showing Tavish the layout. No player view, no AI.
##   xvfb-run -a godot --rendering-driver opengl3 -s tools/park_view.gd -- out=/tmp/park [only=top,gate,...]
## Views: top (whole map, north up), then the named ones in VIEWS.

## name -> [camera position (layout metres u, height, v), look-at point (u, height, v), field of view]
const VIEWS := {
	# art step 2, agent C (rides): head-height and close views of the set-pieces
	"c_wheel": [Vector3(220, 1.7, 200), Vector3(268, 18, 168), 60.0],
	"c_wheel_gondola": [Vector3(262, 2.3, 178), Vector3(266, 3, 168), 70.0],
	"c_wheel_hub": [Vector3(292, 25.7, 157), Vector3(268, 20, 168), 50.0],
	"c_wheel_hut": [Vector3(290, 1.7, 174), Vector3(290, 2.5, 184), 70.0],
	"c_coaster": [Vector3(176, 1.7, 112), Vector3(120, 9, 92), 70.0],
	"c_coaster_lift": [Vector3(70, 1.7, 100), Vector3(56, 14, 70), 70.0],
	"c_coaster_track": [Vector3(110, 6.3, 140), Vector3(90, 4, 128), 70.0],
	"c_coaster_far": [Vector3(150, 1.7, 30), Vector3(110, 8, 60), 70.0],
	"c_carousel": [Vector3(180, 1.7, 197), Vector3(180, 4, 180), 70.0],
	"c_carousel_in": [Vector3(184.5, 2.05, 185.5), Vector3(178, 1.8, 176), 70.0],
	"c_horse": [Vector3(182.2, 1.9, 186.6), Vector3(180, 1.3, 184.6), 60.0],
	"c_swings": [Vector3(206, 1.7, 164), Vector3(214, 6, 150), 70.0],
	"c_teacups": [Vector3(126, 1.7, 172), Vector3(132, 0.8, 162), 70.0],
	"c_kiddie": [Vector3(148, 1.7, 178), Vector3(144, 1, 168.8), 70.0],
	"c_drop": [Vector3(180, 1.7, 128), Vector3(180, 22, 82), 70.0],
	"c_drop_base": [Vector3(165, 1.7, 94), Vector3(176, 3, 77), 70.0],
	"c_drop_deck": [Vector3(186, 43.7, 91), Vector3(176, 45, 73), 70.0],
	"c_para": [Vector3(150, 1.7, 113), Vector3(140, 4.5, 104), 70.0],
	"c_para_close": [Vector3(136, 1.7, 108.5), Vector3(141, 4.2, 104), 70.0],
	"c_spinner": [Vector3(100, 1.7, 80), Vector3(110, 2.5, 72), 70.0],
	"c_spinner_close": [Vector3(105, 1.7, 76), Vector3(110, 1.8, 72), 70.0],
	"c_arena": [Vector3(224.5, 1.7, 120.5), Vector3(250, 1.5, 120.5), 70.0],
	"c_arena_stands": [Vector3(240, 1.7, 120.5), Vector3(240, 2.5, 110), 70.0],
	"c_arena_ramp": [Vector3(226, 1.7, 125), Vector3(229.5, 0.6, 120.5), 70.0],
	"c_arena_wreck": [Vector3(249.5, 1.7, 119.5), Vector3(244, 0.6, 116.5), 70.0],
	"c_wheel2": [Vector3(262, 2.3, 180), Vector3(268, 18, 168), 75.0],
	"c_drop_carriage": [Vector3(188, 22.7, 79), Vector3(183, 29.5, 88), 70.0],
	"sky_south": [Vector3(180, 110, 350), Vector3(180, 0, 170), 55.0],
	"sky_west": [Vector3(5, 90, 180), Vector3(170, 0, 180), 55.0],
	"sky_east": [Vector3(355, 90, 160), Vector3(180, 0, 160), 55.0],
	"sky_north": [Vector3(180, 90, 5), Vector3(180, 0, 190), 55.0],
	"gate": [Vector3(180, 1.7, 345), Vector3(180, 6, 300), 70.0],
	"hub": [Vector3(166, 1.7, 214), Vector3(180, 6, 170), 70.0],
	"frontier": [Vector3(165, 1.7, 296), Vector3(118, 3, 250), 70.0],
	"midway": [Vector3(196, 1.7, 296), Vector3(248, 3, 240), 70.0],
	"drop_tower": [Vector3(180, 1.7, 160), Vector3(180, 20, 80), 70.0],
	"coaster": [Vector3(140, 1.7, 160), Vector3(80, 10, 80), 70.0],
	"sky_wheel": [Vector3(220, 1.7, 200), Vector3(268, 18, 168), 70.0],
	"backlot": [Vector3(244, 1.7, 67), Vector3(320, 3, 67), 70.0],
	"hotel": [Vector3(60, 1.7, 175), Vector3(15, 8, 175), 70.0],
	"haunted": [Vector3(90, 1.7, 242), Vector3(56, 4, 228), 70.0],
	"splash": [Vector3(250, 1.7, 290), Vector3(310, 6, 250), 70.0],
	"perch_tower": [Vector3(180, 43.7, 94), Vector3(180, 0, 220), 70.0],
	"perch_wheel": [Vector3(292, 25.7, 156), Vector3(160, 0, 160), 70.0],
	# close head-height views (art step 1): the textures up close
	"close_booth": [Vector3(196, 1.7, 262), Vector3(202, 1.5, 271), 70.0],
	"close_carousel": [Vector3(180, 1.7, 190), Vector3(180, 2, 175), 70.0],
	"close_shop": [Vector3(141, 1.7, 201), Vector3(131, 2.5, 193.7), 70.0],
	"close_offices": [Vector3(283, 1.7, 86), Vector3(295, 3, 74), 70.0],
	"close_saloon": [Vector3(149, 1.7, 259), Vector3(137.8, 2.5, 252), 70.0],
	"close_cars": [Vector3(126, 1.7, 329), Vector3(119, 0.8, 337.5), 70.0],
	"close_haunted": [Vector3(62, 1.7, 214), Vector3(39, 3, 206), 70.0],
	# (art step 1, round 2): a door, paving and a kerb, an eave from under it, the hotel front, the lake edge, rides
	"close_door": [Vector3(267, 1.7, 211), Vector3(265, 1.8, 205), 70.0],
	"close_kerb": [Vector3(165, 1.7, 182), Vector3(161.5, 0, 176.4), 70.0],
	"close_eave": [Vector3(57, 1.7, 153), Vector3(54.4, 4.4, 151), 70.0],
	"close_hotel": [Vector3(38, 1.7, 182), Vector3(22, 3.5, 176), 70.0],
	"close_lake": [Vector3(326, 1.7, 210), Vector3(340, 0, 216), 70.0],
	# (art step 2, agent E): props everywhere, the backlot, east, splash, lake, parking, highway
	"e_rocks": [Vector3(262, 1.7, 168), Vector3(250, 2, 180), 70.0],
	"e_rocks_air": [Vector3(262, 22, 200), Vector3(255, 0, 175), 60.0],
	"e_junk": [Vector3(22, 1.7, 40), Vector3(12, 2, 34), 70.0],
	"e_parking": [Vector3(126, 1.7, 329), Vector3(119, 0.8, 340), 70.0],
	"e_parking_air": [Vector3(110, 18, 322), Vector3(125, 0, 345), 60.0],
	"e_splash_pool": [Vector3(265, 1.7, 270), Vector3(278, 0.3, 282), 70.0],
	"e_slides": [Vector3(294, 1.7, 280), Vector3(300, 6, 255), 70.0],
	"e_slides_air": [Vector3(270, 20, 300), Vector3(298, 4, 262), 60.0],
	"e_changing": [Vector3(300, 1.7, 280), Vector3(300, 2.6, 286), 70.0],
	"e_first_aid": [Vector3(272, 1.7, 287), Vector3(272, 2.6, 292), 70.0],
	"e_lake": [Vector3(326, 2.5, 160), Vector3(342, -0.5, 170), 70.0],
	"e_boatshed": [Vector3(314, 1.7, 230), Vector3(323, 2.5, 226), 70.0],
	"e_control": [Vector3(276, 1.7, 44), Vector3(266, 1.0, 39), 70.0],
	"e_switch": [Vector3(259, 1.6, 43), Vector3(259, 1.1, 39.5), 70.0],
	"e_floats": [Vector3(321, 2.5, 59), Vector3(302, 3, 45), 70.0],
	"e_workshop": [Vector3(270, 1.7, 75), Vector3(260, 1.0, 90), 70.0],
	"e_backlot_gate": [Vector3(286, 1.7, 115), Vector3(286, 2, 108), 70.0],
	"e_highway": [Vector3(200, 1.7, 32), Vector3(175, 6, 14), 70.0],
	"e_highway_deck": [Vector3(150, 9.7, 13), Vector3(200, 8, 13), 70.0],
	"e_shelter": [Vector3(300, 1.7, 182), Vector3(305, 2.5, 165), 70.0],
	"e_kiddie_fence": [Vector3(135, 1.7, 180), Vector3(135, 0.5, 174), 70.0],
	"e_bench": [Vector3(168, 1.7, 170), Vector3(168, 0.3, 165), 70.0],
	"e_topiary": [Vector3(158, 1.7, 323), Vector3(156, 1.5, 316), 70.0],
	"e_picnic": [Vector3(130, 1.7, 86), Vector3(130, 0.6, 78), 70.0],
	"e_sky_park": [Vector3(180, 70, 330), Vector3(180, 0, 220), 60.0],
	"close_swings": [Vector3(204, 1.7, 162), Vector3(214, 5, 150), 70.0],
}


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var out := "/tmp/park"
	var only: Array = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="): out = a.substr(4)
		if a.begins_with("only="): only = a.substr(5).split(",")
	DirAccess.make_dir_recursive_absolute(out)
	RaidMap.scene_path = "res://scenes/maps/park.tscn"
	root.size = Vector2i(1600, 900)
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	current_scene = main
	for i in 60:
		await process_frame
	for n in get_nodes_in_group("enemies"):
		n.queue_free()
	var spawner := main.get_node_or_null("EnemySpawner")
	if spawner != null:
		spawner.process_mode = Node.PROCESS_MODE_DISABLED
	var player := main.get_node("Player") as Node3D
	player.process_mode = Node.PROCESS_MODE_DISABLED
	player.global_position = Vector3(0, -300, 0)
	for c in main.get_children():
		if c is CanvasLayer: c.visible = false
	var hud := main.find_child("HUD", true, false)
	if hud: hud.visible = false
	var env := main.find_child("WorldEnvironment", true, false) as WorldEnvironment
	if env and env.environment:
		env.environment.fog_enabled = false
	var cam := Camera3D.new()
	cam.far = 1500.0
	main.add_child(cam)
	cam.make_current()
	if only.is_empty() or only.has("top"):
		root.size = Vector2i(1500, 1500)
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		cam.size = 362.0
		cam.global_position = Vector3(0, 300, 0)
		cam.rotation_degrees = Vector3(-90, 0, 0)
		await _shot(out + "/top.png")
	root.size = Vector2i(1600, 900)
	cam.projection = Camera3D.PROJECTION_PERSPECTIVE
	for name: String in VIEWS:
		if not only.is_empty() and not only.has(name):
			continue
		var v: Array = VIEWS[name]
		var from: Vector3 = v[0]
		var at: Vector3 = v[1]
		cam.fov = v[2]
		cam.global_position = Vector3(from.x - 180, from.y, from.z - 180)
		cam.look_at(Vector3(at.x - 180, at.y, at.z - 180))
		await _shot("%s/%s.png" % [out, name])
	quit(0)


func _shot(path: String) -> void:
	for i in 12:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(path)
	print("park_view: ", path)
