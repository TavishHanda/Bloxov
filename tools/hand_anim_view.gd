extends SceneTree
# Renders the first-person item and knife animations (0.40.15, HandItem.pose_at, Knife.pose_swing) as contact sheets.
# xvfb-run -a godot --rendering-driver opengl3 -s tools/hand_anim_view.gd -- out=/tmp/hands [anims=grenade,drink] [steps=6]
# Writes <out>-<anim>.png: one row of frames (t from 0 to 1) per animation, each frame 640x360.
const ANIMS := ["grenade", "throw", "drink", "pills", "bandage", "medkit", "trauma_kit", "knife", "knife_back"]


func _initialize() -> void:
	var out := "/tmp/hands"
	var anims := ANIMS
	var steps := 6
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="): out = a.substr(4)
		if a.begins_with("anims="): anims = Array(a.substr(6).split(","))
		if a.begins_with("steps="): steps = int(a.substr(6))
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	for c in main.get_children():
		if not c.name in ["WorldEnvironment", "Sun", "Level"]:
			main.remove_child(c); c.free()
	main.set_script(null)
	root.add_child(main)
	var cam := Camera3D.new(); cam.fov = 75.0; main.add_child(cam); cam.current = true
	cam.look_at_from_position(Vector3(0, 1.6, 6), Vector3(0, 1.4, -10))
	var hand := HandItem.new(); cam.add_child(hand)
	var knife := HandItem.load_hands(["small_R", "ArmR", "item_knife"]); cam.add_child(knife)
	await process_frame
	hand.set_process(false)
	for anim: String in anims:
		var sheet := Image.create(640 * steps, 360, false, Image.FORMAT_RGBA8)
		for i in steps:
			var t := i / float(steps - 1)
			hand.visible = not anim.begins_with("knife")
			knife.visible = anim.begins_with("knife")
			if knife.visible:
				Knife.pose_swing(knife, t, anim == "knife_back")
			else:
				hand._up = 1.0
				var id: String = {"throw": "grenade", "drink": "energy_drink", "pills": "painkillers"}.get(anim, anim)
				hand.show_item(id, 1.0)
				hand.pose = HandItem.Pose.HELD
				if anim == "throw":
					# The hold, the wind-up (3 frames), then the throw.
					hand.pose = [HandItem.Pose.HELD, HandItem.Pose.WIND_UP, HandItem.Pose.WIND_UP, HandItem.Pose.THROWN, HandItem.Pose.THROWN, HandItem.Pose.THROWN][mini(i, 5)]
					var secs: float = [1.0, 0.06, 0.18, 0.02, 0.1, 0.25][mini(i, 5)]
					hand.pose_at("grenade", 1.0, secs)
				else:
					hand.pose_at(hand._anim, t, t * 2.0)
			for j in 2: await process_frame
			await RenderingServer.frame_post_draw
			var img := root.get_texture().get_image()
			img.resize(640, 360)
			img.convert(Image.FORMAT_RGBA8)
			sheet.blit_rect(img, Rect2i(0, 0, 640, 360), Vector2i(640 * i, 0))
		sheet.save_png("%s-%s.png" % [out, anim])
		print("wrote ", out, "-", anim)
	quit()
