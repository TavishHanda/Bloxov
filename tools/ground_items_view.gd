extends SceneTree
## Pictures of dropped items as they lie in a raid (GroundItem): every one in rows, then a few dropped in a street.
##   xvfb-run -a godot --rendering-driver opengl3 -s tools/ground_items_view.gd -- [out=/tmp/ground] [ids=ak,medkit]
## Writes <out>-<n>.png (a table of them, 20 a picture) and <out>-street.png (with the inventory's ground list open: <out>-list.png; under a body: <out>-body.png).


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var out := "/tmp/ground"
	var ids: Array = ItemDB.ITEMS.keys()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.substr(4)
		if a.begins_with("ids="):
			ids = Array(a.substr(4).split(","))
	RaidMap.scene_path = "res://scenes/maps/old_bloxov.tscn"
	root.size = Vector2i(1280, 720)
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	main.get_node("EnemySpawner").free()
	root.add_child(main)
	current_scene = main
	for i in 30:
		await process_frame
	paused = false
	var player: Player = main.get_node("Player")
	player.set_physics_process(false)
	var space := player.get_world_3d().direct_space_state
	var down := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(-100, 14, -84), Vector3(-100, -10, -84), 1))
	var at: Vector3 = down.position
	player.global_position = at + Vector3(0, 0, 40)
	var hud: CanvasLayer = main.get_node("HUD")
	hud.visible = false
	var cam := Camera3D.new()
	main.add_child(cam)
	cam.fov = 40
	cam.current = true
	cam.look_at_from_position(at + Vector3(0, 3.1, 3.1), at + Vector3(0, 0, 0.05))
	for page in ceili(ids.size() / 20.0):
		var shown: Array[GroundItem] = []
		for i in mini(20, ids.size() - page * 20):
			var id: String = ids[page * 20 + i]
			var stack := ItemStack.new(id)
			var spot := at + Vector3((i % 5 - 2) * 0.85, 0.0, (i / 5 - 1.5) * 0.72)
			var floor_here := space.intersect_ray(PhysicsRayQueryParameters3D.create(spot + Vector3.UP, spot + Vector3.DOWN, 1))
			shown.append(GroundItem.lay(main, floor_here.position, stack, 0.4))
		for i in 12:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s-%d.png" % [out, page])
		for item in shown:
			item.queue_free()
	cam.current = false
	player.global_position = at
	player.camera.current = true
	player.head.rotation.x = -0.75
	for id: String in ["ak", "medkit", "armor_heavy", "rifle_ammo", "helmet_good", "beans", "gold_watch", "backpack_medium"]:
		var stack := ItemStack.new(id, mini(30, ItemDB.max_stack(id)))
		if id == "ak":
			stack.attachments = {"scope": "scope_4x", "barrel": "suppressor"}
		player.drop_on_ground(stack)
	for i in 20:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out + "-street.png")
	hud.visible = true
	hud.loot_ui.open_for(null)
	for i in 20:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out + "-list.png")
	var body := LootContainer.spawn_bag(main, at, "Raider Body", [["smg", 1], ["armor_light", 1], ["bandage", 2]], 0.0, true)
	hud.loot_ui.open_for(body)
	for i in 20:
		await process_frame
	hud.loot_ui._stash_scroll.scroll_vertical = 9999
	for i in 5:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out + "-body.png")
	quit()
