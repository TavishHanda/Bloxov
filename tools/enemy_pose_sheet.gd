extends SceneTree
## Contact sheets of AI enemies in the poses they take in a raid, to look for parts that poke through or come loose:
##   xvfb-run -a godot --rendering-driver opengl3 -s tools/enemy_pose_sheet.gd -- out=/tmp/poses- [only=boss_ace,trooper] [seeds=3]
## Writes <out><scene>.png: one column per pose, a row from the front, one from the side and one from behind.
## `seeds`: how many of each look are dealt out across the columns (Troopers and Deckhands dress at random).

const CELL := Vector2i(300, 330)
## pose: [seconds, {BodyPose variable: value}]
const POSES := {
	"stand": [0.5, {}], "aim": [0.5, {"aim": 1.0}], "aim_up": [0.5, {"aim": 1.0, "gun_pitch": 0.6}], "aim_down": [0.5, {"aim": 1.0, "gun_pitch": -0.6}],
	"walk": [0.55, {"speed": 1.6}], "walk2": [0.8, {"speed": 1.6}], "run": [0.62, {"speed": 4.5, "sprint": 1.0}], "run2": [0.75, {"speed": 4.5, "sprint": 1.0}],
	"kneel": [0.5, {"crouch": 1.0, "aim": 1.0}], "kneel_walk": [0.6, {"crouch": 1.0, "speed": 1.4}], "reload": [0.5, {"act": "reload", "act_t": 0.45}],
	"heal": [0.5, {"act": "kit", "act_t": 0.5, "crouch": 1.0}],
}


func _initialize() -> void:
	var args := {"out": "/tmp/poses-", "only": "deckhand,trooper,guard_riptide,boss_raijin,boss_ace,boss_orbit", "seeds": "1"}
	for a in OS.get_cmdline_user_args():
		args[a.get_slice("=", 0)] = a.get_slice("=", 1)
	var vp := SubViewport.new()
	vp.size = CELL
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("767d85")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color.WHITE
	env.environment.ambient_light_energy = 0.75
	vp.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45, 150, 0)
	vp.add_child(sun)
	var cam := Camera3D.new()
	cam.fov = 30
	vp.add_child(cam)
	for who: String in args.only.split(","):
		var sheet := Image.create(CELL.x * POSES.size(), CELL.y * 3, false, Image.FORMAT_RGB8)
		var column := 0
		for pose: String in POSES:
			var one := (load("res://scenes/%s.tscn" % who) as PackedScene).instantiate() as Scav
			one.puppet = true
			vp.add_child(one)
			await process_frame
			one.set_process(false)
			one.set_physics_process(false)
			one.pick_look(column % int(args.seeds) + 1)
			for key: String in POSES[pose][1]:
				one.body_pose.set(key, POSES[pose][1][key])
			for i in int(POSES[pose][0] * 60.0):
				one.body_pose.update(1.0 / 60.0)
			for row in 3:
				var way := Vector3(0, 0, -5.2).rotated(Vector3.UP, [0.45, PI / 2.0, PI + 0.45][row])
				cam.look_at_from_position(way + Vector3(0, 1.6, 0), Vector3(0, 1.12, 0))
				await process_frame
				await RenderingServer.frame_post_draw
				var shot := vp.get_texture().get_image()
				shot.convert(Image.FORMAT_RGB8)
				sheet.blit_rect(shot, Rect2i(Vector2i.ZERO, CELL), Vector2i(column * CELL.x, row * CELL.y))
			one.free()
			column += 1
		sheet.save_png(args.out + who + ".png")
		print("saved ", args.out + who + ".png")
	quit()
