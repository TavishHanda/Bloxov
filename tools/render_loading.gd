extends SceneTree
## Renders loading screen pictures (0.40.26): one map, a few camera spots, with the map's own look (its `look` meta).
##   xvfb-run -a godot --rendering-driver opengl3 -s tools/render_loading.gd -- map=res://scenes/maps/riptide.tscn out=/tmp/ld shots="a,ex,ey,ez,ax,ay,az,fov;b,..."
## Writes <out>-<name>.png at 1920x1080 (world metres; the park's layout metres are world + 180).

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var out := "/tmp/ld"
	var map := "res://scenes/maps/old_bloxov.tscn"
	var shots: Array = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="): out = a.substr(4)
		if a.begins_with("map="): map = a.substr(4)
		if a.begins_with("shots="): shots = a.substr(6).split(";")
	RaidMap.scene_path = map
	root.size = Vector2i(1920, 1080)
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	current_scene = main
	var scene := load(map) as PackedScene
	var holder := scene.instantiate()
	if holder.has_meta("look"):
		Look.apply(main, String(holder.get_meta("look")))
	holder.free()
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
	var cam := Camera3D.new()
	cam.far = 2000.0
	main.add_child(cam)
	cam.make_current()
	for sh: String in shots:
		var q := sh.split(",")
		cam.fov = float(q[7]) if q.size() > 7 else 70.0
		cam.global_position = Vector3(float(q[1]), float(q[2]), float(q[3]))
		cam.look_at(Vector3(float(q[4]), float(q[5]), float(q[6])))
		for i in 14:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s-%s.png" % [out, q[0]])
		print("render_loading: ", q[0])
	quit(0)
