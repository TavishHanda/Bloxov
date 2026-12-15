extends SceneTree
## Pictures of map 3, the park (gray box, 2026-12-08): a top-down view of the whole map and views from the sky and
## from head height, for showing Tavish the layout. No player view, no AI.
##   xvfb-run -a godot --rendering-driver opengl3 -s tools/park_view.gd -- out=/tmp/park [only=top,gate,...]
## Views: top (whole map, north up), then the named ones in VIEWS.

## name -> [camera position (layout metres u, height, v), look-at point (u, height, v), field of view]
const VIEWS := {
	# (art step 2, agent D): shops, kiosks, carts, booths and D's set-pieces
	"d_shop_a": [Vector3(222.3, 1.7, 277.7), Vector3(219.0, 2.6, 272.7), 70.0],
	"d_shop_b": [Vector3(229.7, 1.7, 152.9), Vector3(226.6, 2.6, 147.7), 70.0],
	"d_shop_c": [Vector3(49.0, 1.7, 132.9), Vector3(53.6, 2.6, 136.7), 70.0],
	"d_shop_west": [Vector3(125.7, 1.7, 265.7), Vector3(122.1, 2.6, 270.5), 70.0],
	"d_kiosk_a": [Vector3(217.3, 1.7, 190.0), Vector3(214.5, 2.2, 195.3), 70.0],
	"d_kiosk_b": [Vector3(240.9, 1.7, 251.8), Vector3(246.7, 2.2, 253.2), 70.0],
	"d_kiosk_gate": [Vector3(155.0, 1.7, 318.5), Vector3(150.0, 1.8, 323.5), 70.0],
	"d_gate_arch": [Vector3(180.0, 1.7, 336.0), Vector3(180.0, 6.0, 310.0), 70.0],
	"d_gate_clock": [Vector3(178.0, 1.7, 322.0), Vector3(190.0, 15.0, 304.0), 70.0],
	"d_gate_booth": [Vector3(157.0, 1.7, 329.0), Vector3(149.0, 2.4, 315.5), 70.0],
	"d_gate_top": [Vector3(184.0, 17.6, 314.0), Vector3(190.0, 22.0, 305.0), 70.0],
	"d_gate_in": [Vector3(180.0, 1.7, 296.0), Vector3(180.0, 4.0, 312.0), 70.0],
	"d_hotel_front": [Vector3(30.0, 1.7, 298.0), Vector3(15.0, 8.0, 260.0), 70.0],
	"d_hotel_east": [Vector3(33.0, 1.7, 160.0), Vector3(26.0, 6.0, 180.0), 70.0],
	"d_hotel_pool": [Vector3(26.0, 1.7, 292.0), Vector3(14.0, 1.0, 276.0), 70.0],
	"d_hotel_far": [Vector3(70.0, 12.0, 300.0), Vector3(15.0, 8.0, 200.0), 60.0],
	"d_hotel_sign": [Vector3(60.0, 14.0, 175.0), Vector3(26.0, 18.0, 175.0), 60.0],
	"d_hotel_balc": [Vector3(29.0, 6.5, 205.0), Vector3(26.0, 8.0, 215.0), 70.0],
	"d_pool_rim": [Vector3(14.0, 1.4, 279.0), Vector3(17.0, 0.2, 285.0), 70.0],
	"d_mid_booth": [Vector3(204.0, 1.7, 283.0), Vector3(200.0, 2.0, 271.0), 70.0],
	"d_mid_booth_in": [Vector3(194.0, 1.7, 274.0), Vector3(204.0, 2.0, 271.5), 75.0],
	"d_mid_bumper": [Vector3(219.0, 1.7, 206.0), Vector3(217.0, 2.0, 222.0), 75.0],
	"d_mid_bumper_in": [Vector3(225.0, 1.8, 224.0), Vector3(214.0, 1.5, 218.0), 75.0],
	"d_mid_food": [Vector3(196.0, 1.7, 186.0), Vector3(196.0, 3.0, 196.0), 70.0],
	"d_mid_theater": [Vector3(181.0, 1.7, 214.0), Vector3(181.0, 4.0, 226.0), 70.0],
	"d_fr_saloon": [Vector3(122.0, 1.7, 262.0), Vector3(134.0, 4.0, 259.0), 70.0],
	"d_fr_sheriff": [Vector3(121.0, 1.7, 251.0), Vector3(112.0, 2.6, 252.0), 70.0],
	"d_fr_jail": [Vector3(117.0, 2.4, 244.0), Vector3(113.5, 2.9, 249.5), 60.0],
	"d_fr_candy": [Vector3(142.0, 1.7, 240.0), Vector3(151.0, 2.5, 245.0), 70.0],
	"d_fr_wagon": [Vector3(132.5, 1.9, 284.5), Vector3(136.0, 0.8, 288.0), 70.0],
	"d_fr_chuck": [Vector3(164.0, 1.7, 187.0), Vector3(164.0, 3.0, 196.0), 70.0],
	"d_w_haunted": [Vector3(92.0, 1.7, 238.0), Vector3(76.0, 5.0, 230.0), 70.0],
	"d_w_graves": [Vector3(57.0, 1.7, 243.0), Vector3(50.0, 0.6, 239.0), 70.0],
	"d_w_pirate": [Vector3(66.0, 2.5, 206.0), Vector3(63.0, 4.5, 194.5), 70.0],
	"d_w_karts": [Vector3(57.0, 1.7, 173.0), Vector3(61.0, 0.3, 168.0), 70.0],
	"d_w_pit": [Vector3(66.0, 1.7, 191.0), Vector3(66.0, 3.0, 183.0), 70.0],
	"d_w_windmill": [Vector3(53.0, 1.7, 259.0), Vector3(50.0, 6.0, 272.0), 70.0],
	"d_w_castle": [Vector3(68.0, 1.7, 277.0), Vector3(71.0, 2.0, 285.0), 70.0],
	"d_w_arcade": [Vector3(88.0, 1.7, 244.0), Vector3(83.6, 1.2, 242.0), 70.0],
	"d_tunnel": [Vector3(148.0, -2.3, 125.0), Vector3(148.0, -2.6, 145.0), 70.0],
	"d_tunnel_exit": [Vector3(148.0, -2.3, 45.0), Vector3(145.0, -2.3, 32.0), 75.0],
	"d_sign_golf": [Vector3(52.0, 2.2, 289.0), Vector3(45.0, 3.7, 287.5), 60.0],
	"d_sign_arcade": [Vector3(89.0, 1.7, 231.0), Vector3(89.0, 2.9, 238.0), 60.0],
	"d_sign_snacks": [Vector3(45.0, 1.7, 254.0), Vector3(39.0, 2.7, 253.0), 60.0],
	"d_sign_staff": [Vector3(147.0, -2.3, 150.0), Vector3(150.0, -2.4, 154.0), 60.0],
	"d_sign_candy": [Vector3(147.0, 1.7, 246.0), Vector3(151.0, 3.0, 245.0), 60.0],
	"d_sign_photo": [Vector3(134.0, 1.7, 226.0), Vector3(140.0, 3.0, 224.0), 60.0],
	"d_monorail": [Vector3(38.0, 7.7, 82.0), Vector3(28.0, 6.0, 100.0), 70.0],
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
