extends SceneTree
## Graphics ideas measured and pictured side by side in a real raid (TEST BRANCH ONLY). -- map= cases=a,b shots=<dir> tree
const SPOTS := {
	"old_bloxov": [Vector2(83, 172), Vector2(60, 93), Vector2(290, 290), Vector2(175, 60)],
	"riptide": [Vector3(-34, 2.5, 30), Vector3(39, 4, -80), Vector3(36, 12, -4), Vector3(-66, 2.5, 30)],
	"park": [Vector3(0, 0, 140), Vector3(0, 0, -12), Vector3(50, 0, 90), Vector3(102, 0, -113)]}
var main: Node
var player: Node3D
var env: Environment
var base := {}
var rims: Array[BaseMaterial3D] = []
var occ: Node3D
var leaves: Array[ShaderMaterial] = []
var stopped := 0
var opt := {}

## The raid pauses itself when the mouse is let go: not while measuring.
class Awake extends Node:
	var hud: Node
	func _process(_d: float) -> void:
		get_tree().paused = false
		hud.resume_pending = true   # (no pause menu: it would be measured too)
		hud._resume_from_menu = false

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=", true, 1)
		opt[kv[0]] = kv[1] if kv.size() > 1 else "1"
	var map: String = opt.get("map", "old_bloxov")
	RaidMap.scene_path = "res://scenes/maps/%s.tscn" % map
	seed(7)
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	current_scene = main
	var from := Time.get_ticks_msec()
	while Time.get_ticks_msec() - from < 11000: await process_frame
	GameSettings.graphics = int(opt.get("graphics", "2"))
	GameSettings.fullscreen = false
	GameSettings.apply_graphics()
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
	DisplayServer.window_set_position(Vector2i.ZERO)
	DisplayServer.window_set_size(Vector2i(1920, 1080))
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	player = main.get_node("Player")
	player.set_physics_process(false)
	player.get("health").max_health = 1000000
	player.get("health").heal(1000000)
	env = (main.get_node("WorldEnvironment") as WorldEnvironment).environment
	for p in env.get_property_list():
		if p.usage & PROPERTY_USAGE_STORAGE and (p.name.begins_with("ss") or p.name.begins_with("tonemap") or p.name.begins_with("glow") or p.name.begins_with("adjust") or p.name.begins_with("sdfgi") or p.name.begins_with("volumetric")):
			base[p.name] = env.get(p.name)
	for e in get_nodes_in_group("enemies"):
		for m in e.find_children("*", "MeshInstance3D", true, false):
			if m.mesh == null: continue
			for i in m.mesh.get_surface_count():
				var mat := m.get_active_material(i) as BaseMaterial3D
				if mat != null and not mat in rims: rims.append(mat)
	for m in main.find_children("*", "GeometryInstance3D", true, false):
		var lm := m.material_override as ShaderMaterial
		if lm == null and m is MeshInstance3D and m.mesh and m.mesh.get_surface_count() > 0: lm = m.get_active_material(0) as ShaderMaterial
		if lm and not lm in leaves and (lm.shader.resource_path.ends_with("trees.gdshader") or lm.shader.resource_path.ends_with("bushes.gdshader")): leaves.append(lm)
	print("leaf materials ", leaves.size())
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	print("GPU %s | %s | %s | win %s 3d %s scale %s msaa %s | enemies %d rim mats %d" % [RenderingServer.get_video_adapter_name(), RenderingServer.get_video_adapter_api_version(), RenderingServer.get_current_rendering_driver_name(), root.size, root.get_texture().get_size(), root.scaling_3d_scale, root.msaa_3d, get_nodes_in_group("enemies").size(), rims.size()])
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if not opt.has("shots"):
		var awake := Awake.new()
		awake.hud = main.get_node("HUD")
		awake.process_mode = Node.PROCESS_MODE_ALWAYS
		awake.process_priority = -99
		main.get_node("HUD").process_priority = -100
		root.add_child(awake)
	physics_frame.connect(func() -> void: stopped += int(paused))
	if opt.has("hud"):
		await _hud()
		quit(0); return
	if opt.has("tree"):
		_tree(main.get_node("Level"), 0)
		quit(0); return
	var cases: PackedStringArray = opt.get("cases", "base").split(",")
	if ",".join(cases).contains("occ"): _make_occluders()
	if opt.has("shots"): await _shots(cases, map)
	else: await _bench(cases, map)
	quit(0)

func _up(on: bool) -> void:
	for a in ["kit", "riptide", "park"]: load("res://assets/materials/%s_atlas.tres" % a).set_shader_parameter("gloss", 1.0 if on else 0.0)
	for m in leaves: m.set_shader_parameter("through", Vector3(0.50, 0.44, 0.20) if on else Vector3.ONE * (0.2 if m.shader.resource_path.contains("trees") else 0.25))

func _tree(n: Node, d: int) -> void:
	if d > 4: return
	var extra := ""
	if n is MeshInstance3D and n.mesh: extra = " tris=%d surf=%d" % [n.mesh.get_faces().size() / 3, n.mesh.get_surface_count()]
	print("  ".repeat(d), n.name, " ", n.get_class(), extra, " kids=", n.get_child_count())
	for c in n.get_children().slice(0, 14): _tree(c, d + 1)

func set_case(c: String) -> void:
	for k in base: env.set(k, base[k])
	for m in rims: m.rim_enabled = false
	main.process_mode = Node.PROCESS_MODE_INHERIT
	main.get_node("HUD").process_mode = Node.PROCESS_MODE_INHERIT
	main.get_node("HUD").visible = not opt.has("shots")
	var sun := main.get_node("Sun") as DirectionalLight3D
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	for e in get_nodes_in_group("enemies"): 
		e.process_mode = Node.PROCESS_MODE_INHERIT
		e.set_process(true)
		e.set_physics_process(true)
	Scav.pose_rests = false
	load("res://scripts/hud.gd").panels_rest = false
	_up(false)
	root.use_occlusion_culling = false
	if occ: occ.visible = false
	root.msaa_3d = Viewport.MSAA_4X if GameSettings.has_extras() else Viewport.MSAA_DISABLED
	for part in c.split("+"):
		match part:
			"agx":   # the pasted prompt's numbers, as written
				env.tonemap_mode = Environment.TONE_MAPPER_AGX
				env.tonemap_exposure = 1.0
				env.tonemap_white = 7.0
			"agxw":
				env.tonemap_mode = Environment.TONE_MAPPER_AGX
				env.tonemap_exposure = 1.0
				env.tonemap_agx_white = 7.0
			"ssao":
				env.ssao_enabled = true
			"ssaos":   # small and soft
				env.ssao_enabled = true
				env.ssao_radius = 0.5
				env.ssao_intensity = 1.0
			"rim":
				for m in rims:
					m.rim_enabled = true
					m.rim = 0.6
					m.rim_tint = 0.3
			"occ":
				occ.visible = true
				root.use_occlusion_culling = true
			"noai":
				for e in get_nodes_in_group("enemies"): e.process_mode = Node.PROCESS_MODE_DISABLED
			"noaiproc":
				for e in get_nodes_in_group("enemies"): e.set_process(false)
			"noaiphys":
				for e in get_nodes_in_group("enemies"): e.set_physics_process(false)
			"up": _up(true)
			"rest": Scav.pose_rests = true
			"panels": load("res://scripts/hud.gd").panels_rest = true
			"ortho": (main.get_node("Sun") as DirectionalLight3D).directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
			"hudkids":
				pass
			"nohud": main.get_node("HUD").process_mode = Node.PROCESS_MODE_DISABLED
			"hidehud": main.get_node("HUD").visible = false
			"noraid": main.process_mode = Node.PROCESS_MODE_DISABLED
			"noshadow": sun.shadow_enabled = false
			"nomsaa": root.msaa_3d = Viewport.MSAA_DISABLED
			"msaa2": root.msaa_3d = Viewport.MSAA_2X
			"noglow": env.glow_enabled = false
			"sdfgi": env.sdfgi_enabled = true
			"ssil": env.ssil_enabled = true
			"vol":
				env.volumetric_fog_enabled = true
				env.volumetric_fog_density = 0.01

func place(at: Variant, yaw: float) -> void:
	if at is Vector3:
		player.global_position = at + Vector3(0, 0.1, 0)
	else:
		var g: Node = main.find_child("Blocks", true, false)
		player.global_position = Vector3(at.x - 175, g.ground_height(Vector3(at.x - 175, 0, at.y - 175)) + 0.1, at.y - 175)
	player.rotation.y = yaw

func _bench(cases: PackedStringArray, map: String) -> void:
	var t := {}
	for c in cases: t[c] = {"ms": [], "gpu": [], "cpu": [], "proc": [], "phys": [], "draws": 0, "tris": 0, "p99": []}
	var views := 0
	for at in SPOTS[map]:
		for y in 4:
			place(at, TAU * y / 4.0 + 0.3)
			views += 1
			for c in cases:
				set_case(c)
				for i in 12: await process_frame
				var times: Array[float] = []
				var gpu := 0.0
				var cpu := 0.0
				var last := Time.get_ticks_usec()
				var until := last + 300000
				while last < until or times.size() < 20:
					await process_frame
					var now := Time.get_ticks_usec()
					times.append((now - last) / 1000.0)
					last = now
					gpu += RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid())
					cpu += RenderingServer.viewport_get_measured_render_time_cpu(root.get_viewport_rid())
				var n := times.size()
				t[c].proc.append(Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0)
				t[c].phys.append(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0)
				var sum := 0.0
				for v in times: sum += v
				times.sort()
				t[c].ms.append(sum / n)
				t[c].p99.append(times[int(n * 0.99) - 1])
				t[c].gpu.append(gpu / n)
				t[c].cpu.append(cpu / n)
				t[c].draws += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
				t[c].tris += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
	print("RESULT paused frames: ", stopped)
	for c in cases:
		var d: Dictionary = t[c]
		print("RESULT %s | %-14s | avg %6.1f fps (%.2f ms) | worst view %6.1f fps | 1%% low %6.1f | gpu %.2f ms | draw cpu %.2f ms | process %.2f physics %.2f | %d draws | %dk tris" % [map, c, 1000.0 / _avg(d.ms), _avg(d.ms), 1000.0 / d.ms.max(), 1000.0 / _avg(d.p99), _avg(d.gpu), _avg(d.cpu), _avg(d.proc), _avg(d.phys), d.draws / views, d.tris / views / 1000])

func _avg(a: Array) -> float:
	var s := 0.0
	for v in a: s += v
	return s / a.size()

func _shots(cases: PackedStringArray, map: String) -> void:
	(main.get_node("HUD") as CanvasLayer).visible = false
	var n := 0
	for at in SPOTS[map]:
		for y in 4:
			if opt.has("views") and not str(n) in (opt["views"] as String).split(","):
				n += 1; continue
			place(at, TAU * y / 4.0 + 0.3)
			for i in 20: await process_frame
			paused = true
			for c in cases:
				set_case(c)
				for i in int(opt.get("settle", "6")): await process_frame
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png("%s/%s-%02d-%s.png" % [opt["shots"], map, n, c])
			paused = false
			n += 1
	print("shots done ", n)

func _make_occluders() -> void:
	occ = Node3D.new()
	main.add_child(occ)
	var start := Time.get_ticks_msec()
	var tris := 0
	for m: MeshInstance3D in main.get_node("Level").find_children("*", "MeshInstance3D", true, false):
		if m.mesh == null or not String(m.get_path()).contains("/Models/"): continue
		var verts := PackedVector3Array()
		for i in m.mesh.get_surface_count():
			var mat := m.get_active_material(i)
			if not (mat is ShaderMaterial and (mat as ShaderMaterial).shader.resource_path.ends_with("kit_atlas.gdshader")): continue
			var arr := m.mesh.surface_get_arrays(i)
			var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var ix: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(v.size()))
			for k in range(0, ix.size(), 3):
				# only big faces hide anything
				if (v[ix[k + 1]] - v[ix[k]]).cross(v[ix[k + 2]] - v[ix[k]]).length() > 1.5:
					verts.append_array([v[ix[k]], v[ix[k + 1]], v[ix[k + 2]]])
		if verts.is_empty() or m.visibility_range_begin > 0.0: continue
		var o := ArrayOccluder3D.new()
		o.set_arrays(verts, PackedInt32Array(range(verts.size())))
		var node := OccluderInstance3D.new()
		node.occluder = o
		occ.add_child(node)
		node.global_transform = m.global_transform
		tris += verts.size() / 3
	print("occluders %d, %d tris, %d ms" % [occ.get_child_count(), tris, Time.get_ticks_msec() - start])

## What each scripted thing under the HUD costs: switched off one at a time, against all on.
func _hud() -> void:
	set_case("rest+noai")
	place(SPOTS[opt.get("map", "old_bloxov")][1], 0.3)
	var nodes: Array = [main.get_node("HUD")]
	for n in main.find_children("*", "", true, false):
		if n.get_script() != null and n.has_method("_process") and n.is_processing() and not n.is_in_group("enemies"): nodes.append(n)
	var by := {}
	for n in nodes: by.get_or_add((n.get_script() as Script).resource_path.get_file(), []).append(n)
	var rows := []
	for k in by:
		var on := await _ms()
		for n in by[k]: if is_instance_valid(n): n.set_process(false)
		var off := await _ms()
		for n in by[k]: if is_instance_valid(n): n.set_process(true)
		rows.append([(on + await _ms()) / 2.0 - off, k, by[k].size()])
	rows.sort_custom(func(a, b): return a[0] > b[0])
	for w in rows.slice(0, 16): print("RESULT %.3f ms %s x%d" % w)

func _ms() -> float:
	for i in 4: await process_frame
	var s := Time.get_ticks_usec()
	for i in 120: await process_frame
	return (Time.get_ticks_usec() - s) / 120000.0
