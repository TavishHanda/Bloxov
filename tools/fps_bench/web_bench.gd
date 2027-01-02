extends Node
## Throwaway: measures a raid in a browser. ?bench&map=old_bloxov&graphics=0&cases=old,new
const SPOTS := {
	"training": [],
	"old_bloxov": [Vector2(83, 172), Vector2(60, 93), Vector2(290, 290), Vector2(175, 60)],
	"riptide": [Vector3(-34, 2.5, 30), Vector3(39, 4, -80), Vector3(36, 12, -4), Vector3(-66, 2.5, 30)],
	"park": [Vector3(0, 0, 140), Vector3(0, 0, -12), Vector3(50, 0, 90), Vector3(102, 0, -113)]}
var opt := {}
var main: Node
var awake := false
var spots := []

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = -99
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=", true, 1)
		opt[kv[0]] = kv[1] if kv.size() > 1 else "1"
	if opt.has("bench"): _run()

func _process(_d: float) -> void:
	if awake:
		get_tree().paused = false
		main.get_node("HUD").resume_pending = true
		main.get_node("HUD")._resume_from_menu = false

func _frame() -> void: await get_tree().process_frame

func _run() -> void:
	for i in 30: await _frame()
	var map: String = opt.get("map", "old_bloxov")
	RaidMap.training = map == "training"
	if map != "training": RaidMap.scene_path = "res://scenes/maps/%s.tscn" % map
	seed(7)
	get_tree().current_scene.queue_free()
	await _frame()
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(main)
	get_tree().current_scene = main
	var from := Time.get_ticks_msec()
	while Time.get_ticks_msec() - from < 9000: await _frame()
	GameSettings.graphics = int(opt.get("graphics", "0"))
	GameSettings.apply_graphics()
	var player: Node3D = main.get_node("Player")
	player.set_physics_process(opt.has("walk"))
	if map == "training": spots = [player.global_position, player.global_position, player.global_position]
	else: spots = SPOTS[map]
	player.get("health").max_health = 1000000
	player.get("health").heal(1000000)
	main.get_node("HUD").process_priority = -100
	awake = true
	var root := get_tree().root
	print("GPU %s | win %s 3d %s | graphics %d | enemies %d" % [RenderingServer.get_video_adapter_name(), root.size, root.get_texture().get_size(), GameSettings.graphics, get_tree().get_nodes_in_group("enemies").size()])
	# (once round everything first: shaders build on first sight)
	for at in spots:
		for y in 4:
			_place(at, TAU * y / 4.0 + 0.3, player)
			for i in 4: await _frame()
	print("SLOW")
	await get_tree().create_timer(0.5).timeout
	for i in 20: await _frame()
	var cases: PackedStringArray = (opt.get("cases", "base") as String).split(",")
	if opt.has("gpu"):
		await _gpu(cases, map, player)
		print("BENCH DONE")
		return
	var t := {}
	for c in cases: t[c] = []
	var all := {}
	for c in cases: all[c] = []
	var draws := 0
	var tris := 0
	for at in spots:
		for y in 4:
			_place(at, TAU * y / 4.0 + 0.3, player)
			for c in cases:
				_case(c)
				for i in 5: await _frame()
				var last := Time.get_ticks_usec()
				var start := last
				var n := 0
				while last - start < 400000 or n < 8:
					await _frame()
					var now := Time.get_ticks_usec()
					all[c].append((now - last) / 1000.0)
					last = now
					n += 1
				t[c].append((last - start) / 1000.0 / n)
			_case(cases[0])
			for i in 3: await _frame()
			draws += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
			tris += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
	for c in cases:
		var sum := 0.0
		for v in t[c]: sum += v
		all[c].sort()
		print("RESULT %s %-16s avg %6.1f fps (%.2f ms)  worst view %6.1f  1%% low %6.1f  draws %d tris %dk" % [map, c, 1000.0 * t[c].size() / sum, sum / t[c].size(), 1000.0 / t[c].max(), 1000.0 / all[c][int(all[c].size() * 0.99) - 1], draws / t[c].size(), tris / t[c].size() / 1000])
	print("BENCH DONE")

func _case(c: String) -> void:
	var on := c.split("+")
	var root := get_tree().root
	var scav: GDScript = load("res://scripts/scav.gd")
	if "pose_rests" in scav: scav.set("pose_rests", not on.has("old"))
	var hud: GDScript = load("res://scripts/hud.gd")
	if "panels_rest" in hud: hud.set("panels_rest", not on.has("old"))
	var sun := main.get_node("Sun") as DirectionalLight3D
	sun.shadow_enabled = GameSettings.graphics > 0 and not on.has("noshadow")
	root.scaling_3d_scale = 0.7 if on.has("scale") else 1.0
	main.get_node("HUD").visible = not on.has("hidehud")
	main.get_node("HUD").process_mode = Node.PROCESS_MODE_DISABLED if on.has("nohud") else Node.PROCESS_MODE_INHERIT
	for e in get_tree().get_nodes_in_group("enemies"):
		e.process_mode = Node.PROCESS_MODE_DISABLED if on.has("noai") else Node.PROCESS_MODE_INHERIT
	main.get_node("Level").visible = not on.has("nolevel")

func _place(at: Variant, yaw: float, player: Node3D) -> void:
	if at is Vector3:
		player.global_position = at + Vector3(0, 0.02, 0)
	else:
		var g: Node = main.find_child("Blocks", true, false)
		player.global_position = Vector3(at.x - 175, g.ground_height(Vector3(at.x - 175, 0, at.y - 175)) + 0.1, at.y - 175)
	player.rotation.y = yaw


var _codes := {}   # shader -> its own code

## One case at a time round the same views (for what the graphics chip spends).
func _gpu(cases: PackedStringArray, map: String, player: Node3D) -> void:
	_case("new+noai+nohud+hidehud")
	var env: Environment = (main.get_node("WorldEnvironment") as WorldEnvironment).environment
	var level := main.get_node("Level")
	for n in level.get_children(): print("level: ", n.name, " ", n.get_child_count())
	for n in level.find_children("*", "GeometryInstance3D", true, false):
		for m in [n.material_override, (n.mesh.surface_get_material(0) if n is MeshInstance3D and n.mesh and n.mesh.get_surface_count() > 0 else null), (n.multimesh.mesh.surface_get_material(0) if n is MultiMeshInstance3D and n.multimesh and n.multimesh.mesh else null)]:
			if m is ShaderMaterial and m.shader and not m.shader in _codes: _codes[m.shader] = m.shader.code
	for s in _codes: print("shader: ", s.resource_path)
	var fog := env.fog_enabled
	var amb := env.ambient_light_source
	var first := {}
	for c in cases:
		var on := c.split("+")
		env.fog_enabled = fog and not on.has("nofog")
		env.fog_sun_scatter = 0.0 if on.has("noscatter") else env.fog_sun_scatter
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR if on.has("flatamb") else amb
		env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED if on.has("norefl") else Environment.REFLECTION_SOURCE_BG
		get_viewport().debug_draw = Viewport.DEBUG_DRAW_UNSHADED if on.has("unshaded") else Viewport.DEBUG_DRAW_DISABLED
		for s: Shader in _codes:
			var code: String = _codes[s]
			if on.has("nospec"): code = code.replace("shader_type spatial;", "shader_type spatial;\nrender_mode specular_disabled;") if not code.contains("render_mode") else code.replace("render_mode ", "render_mode specular_disabled, ")
			if on.has("vertexlit"): code = code.replace("shader_type spatial;", "shader_type spatial;\nrender_mode vertex_lighting;") if not code.contains("render_mode") else code.replace("render_mode ", "render_mode vertex_lighting, ")
			if on.has("flatground") and s.resource_path.contains("ground"): code = code.left(code.find("void fragment()")) + "void fragment() { ALBEDO = vec3(0.3, 0.35, 0.2); ROUGHNESS = 1.0; }"
			if on.has("flatkit") and s.resource_path.contains("kit_atlas"): code = code.left(code.find("void fragment()")) + "void fragment() { ALBEDO = vec3(0.4); ROUGHNESS = 1.0; }"
			if s.code != code: s.code = code
		for n in level.find_children("*", "GeometryInstance3D", true, false):
			for h in on:
				if h.begins_with("hide:"): n.visible = not String(level.get_path_to(n)).contains(h.substr(5))
			if c == "all" : n.visible = true
		for i in 50: await _frame()
		var ms := []
		for at in spots:
			for y in 2:
				_place(at, TAU * y / 2.0 + 0.3, player)
				for i in 4: await _frame()
				var from := Time.get_ticks_usec()
				var n := 0
				while Time.get_ticks_usec() - from < 250000:
					await _frame()
					n += 1
				ms.append((Time.get_ticks_usec() - from) / 1000.0 / n)
		var sum := 0.0
		for v in ms: sum += v
		print("RESULT %s %-18s %6.2f ms avg, worst %6.2f" % [map, c, sum / ms.size(), ms.max()])
