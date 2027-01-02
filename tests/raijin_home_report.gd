extends SceneTree
## Raijin baited out of the lab (2027-01-02, owner: "i dont want players baiting him up to the deck"): a scripted player
## picks a fight with him in the lab, then runs for the main deck, stopping on the way to shoot whenever he falls behind.
## Once on the deck (or `follow=1`: as soon as he turns for home) he comes back after Raijin, shooting. How high Raijin
## came, how long he was out of the lab, and how long he could be shot at without answering. No pass or fail marks:
##   godot --headless --fixed-fps 60 -s tests/raijin_home_report.gd -- runs=6 seed=1 home=1 follow=1
## start=hold: both start out in the hold, two decks up: does he get home, and can he be shot in the back on the way?
## home=0: as he was before (`goes_home` off).

var opt := {"runs": "6", "seed": "1", "home": "1", "follow": "1", "seconds": "70", "start": "lab"}


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		var kv := arg.split("=")
		if kv.size() == 2:
			opt[kv[0]] = kv[1]
	_run.call_deferred()


func _run() -> void:
	seed(int(opt["seed"]))
	var all: Array[Dictionary] = []
	for i in int(opt["runs"]):
		var raid := await _set_up()
		if not raid.is_empty():
			all.append(raid)
	for f in int(float(opt["seconds"]) * 60.0):
		for raid in all:
			_step(raid)
		await physics_frame
	for d in all:
		print("  top %.1f m, out %.0f s (above the next deck %.0f s), out of the lab at the end: %s (%s), shots %d, hits on him %d, longest shot at unanswered %.1f s (%s), trail (his height, his walk home, your height) %s" % [
			d["top"], d["out"], d["high"], not d["boss"]._in_home(d["boss"].global_position), Scav.State.keys()[d["boss"].state],
			d["shots"], d["hits"], d["free_most"], d["free_how"], d["trail"]])
	print("RAIJIN HOME %s: highest %.1f m, out of the lab %.0f s a run, longest unanswered %.1f s" % [JSON.stringify(opt),
		all.map(func(d: Dictionary) -> float: return d["top"]).max(), all.reduce(func(a: float, d: Dictionary) -> float: return a + d["out"], 0.0) / all.size(),
		all.map(func(d: Dictionary) -> float: return d["free_most"]).max()])
	quit(0)


func _set_up() -> Dictionary:
	RaidMap.scene_path = String(RaidMap.MAPS[1][1])
	var world := RaidWorld.new()
	root.add_child(world)
	for i in 4:
		await physics_frame
	var spawner := world.raid.get_node("EnemySpawner") as EnemySpawner
	spawner.max_alive = 0
	var boss: BossAI = null
	for b in spawner.bosses_spawned:
		if b.body_name == "Raijin":
			boss = b as BossAI
	for node in RaidScope.nodes(world.raid, &"enemies"):
		if node != boss:
			node.queue_free()
	boss.goes_home = opt["home"] == "1"
	if opt["start"] == "hold":
		boss.global_position = AINav.closest(boss, Vector3(randf_range(35.0, 60.0), -3.9, randf_range(0.0, 40.0)))
	boss.health.max_health = 100000
	boss.health.current = 100000
	for i in 20:
		await physics_frame
	var at := Vector3.ZERO
	for i in 800:
		at = AINav.closest(boss, boss.global_position + Vector3(randf_range(8.0, 16.0), 0, 0).rotated(Vector3.UP, randf() * TAU))
		if at != Vector3.ZERO and absf(at.y - boss.global_position.y) < 2.0 and _clear(boss, at + Vector3(0, 1.6, 0), boss.global_position + Vector3(0, 1.65, 0)):
			break
	boss._alert(at)
	var d := {"world": world, "boss": boss, "at": at, "t": 0.0, "top": -99.0, "out": 0.0, "high": 0.0, "shots": 0, "hits": 0, "last": 0.0, "free": 0.0,
		"free_most": 0.0, "free_how": "", "next": 0.0, "way": PackedVector3Array(), "leg": 1, "back": false, "seen": 0.0, "blind": 0.0, "trail": ""}
	boss.fired.connect(func(_end: Vector3) -> void:
		d["shots"] += 1
		d["last"] = d["t"])
	world.update_proxy(1, [at, 0.0, 0.0, 0.0, 0])
	return d


func _clear(node: Node3D, a: Vector3, b: Vector3) -> bool:
	return node.get_world_3d().direct_space_state.intersect_ray(
		PhysicsRayQueryParameters3D.create(a, b, 1 | Door.LAYER | BoxMap.LEAVES_LAYER)).is_empty()


func _step(d: Dictionary) -> void:
	var boss: BossAI = d["boss"]
	d["t"] += 1.0 / 60.0
	var t: float = d["t"]
	var eye: Vector3 = d["at"] + Vector3(0, 1.6, 0)
	var seen := _clear(boss, eye, boss.global_position + Vector3(0, 1.1, 0)) or _clear(boss, eye, boss.global_position + Vector3(0, 1.65, 0))
	seen = seen and eye.distance_to(boss.global_position) < 60.0
	var stop_shooting := false
	d["blind"] = 0.0 if seen else d["blind"] + 1.0 / 60.0
	# Runs 5 m/s up to the deck, waiting where he can still be seen now and then; then back after him.
	if opt["start"] == "hold" and t > 3.0 and not d["back"] and boss.plan != BossAI.Plan.HOME:
		stop_shooting = true
	if not d["back"] and ((opt["follow"] == "1" and boss.plan == BossAI.Plan.HOME) or t > 45.0):
		d["back"] = true
		d["way"] = PackedVector3Array()
	if d["way"].is_empty() or d["leg"] >= d["way"].size() or (d["back"] and Engine.get_physics_frames() % 60 == 0):
		d["way"] = AINav.path(boss, d["at"], boss.global_position if d["back"] else Vector3(40, 4, 30))
		d["leg"] = 1
	var far := (d["at"] as Vector3).distance_to(boss.global_position)
	var stops: bool = (seen and far > 9.0) or (d["back"] and far < 6.0)
	if t > 2.0 and not stops and d["leg"] < d["way"].size():
		d["at"] = (d["at"] as Vector3).move_toward(d["way"][d["leg"]], (3.0 if d["blind"] > 0.0 and not d["back"] else 5.0) / 60.0)
		if (d["at"] as Vector3).distance_to(d["way"][d["leg"]]) < 0.1:
			d["leg"] += 1
	(d["world"] as RaidWorld).update_proxy(1, [d["at"], 0.0, 0.0, 0.0, 0])
	d["next"] -= 1.0 / 60.0
	if seen and not stop_shooting and d["next"] <= 0.0:
		d["next"] = 0.15
		if randf() < 0.5:
			d["hits"] += 1
			boss.health.take_damage(1, d["at"])
	d["free"] = d["free"] + 1.0 / 60.0 if seen and t - d["last"] > 0.5 and not boss.is_reloading() else 0.0
	if d["free"] > d["free_most"]:
		d["free_most"] = d["free"]
		d["free_how"] = "%s/%s/%s %s sees %s at %.0f s, %.0f m" % [Scav.State.keys()[boss.state], Scav.Tactic.keys()[boss.tactic], Scav.Cover.keys()[boss._cover_phase],
			BossAI.Plan.keys()[boss.plan], boss._can_see, t, far]
	d["top"] = maxf(d["top"], boss.global_position.y)
	if not boss._in_home(boss.global_position):
		d["out"] += 1.0 / 60.0
		if boss.global_position.y > -6.0:
			d["high"] += 1.0 / 60.0
	if Engine.get_physics_frames() % 300 == 0:
		d["trail"] += "%d(%dm)/%d%s " % [boss.global_position.y, AINav.path_length(AINav.path(boss, boss.global_position, AINav.closest(boss, boss.home_center))), d["at"].y, "H" if boss.plan == BossAI.Plan.HOME else Scav.State.keys()[boss.state][0]]
