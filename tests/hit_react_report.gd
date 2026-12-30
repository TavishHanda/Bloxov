extends SceneTree
## Hit reaction report: what every kind of enemy does when a player's shot hits it, from close up to very far, whatever
## it was doing. Run as the server runs a raid (RaidWorld), one enemy and one scripted player per world. No pass or fail
## marks, not part of the smoke test:
##   godot --headless --fixed-fps 60 -s tests/hit_react_report.gd -- map=2 kinds=scav,raider dists=10,60 states=idle,run runs=4 seed=1
## map: RaidMap.MAPS (0 Frontlines, with its fog; 1 Riptide; 2 the Park). hits: body (one), head (one it survives), burst, none (no hit at all, to compare).
## A hit counts as answered once the enemy does something a player far off would make out: it starts, stops or turns its
## walk, turns round, drops low or gets up, or shoots back. (The white flash, the jolt and the shove of the hit itself
## don't count.) Per row: answered within 0.6 s and within 2 s, the median time, and `carried on`: a second later it's
## still walking the same way with its back to the shooter, not having fired.
## out=FILE also writes one JSON line per trial.

const AT_ONCE := 6
const WATCH := 2.0
const STATES := ["idle", "patrol", "loot", "heal", "look", "search", "fight", "cover", "run", "bent", "lost", "rival", "homebound"]
const HITS := ["body", "head", "burst"]
const FAR_HOME := 2000.0

var opt := {"map": "2", "kinds": "scav,raider,pmc_ai,boss", "dists": "10,30,60,100", "states": "", "hits": "", "runs": "4", "seed": "1", "out": "", "view": "clear"}
var _worlds: Array[RaidWorld] = []
var _results: Array[Dictionary] = []


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		var kv := arg.split("=")
		if kv.size() == 2:
			opt[kv[0]] = kv[1]
	_run.call_deferred()


func _run() -> void:
	seed(int(opt["seed"]))
	RaidMap.scene_path = String(RaidMap.MAPS[int(opt["map"])][1])
	for i in AT_ONCE:
		var world := RaidWorld.new()
		root.add_child(world)
		_worlds.append(world)
	for i in 8:
		await physics_frame
	for world in _worlds:
		(world.raid.get_node("EnemySpawner") as EnemySpawner).process_mode = Node.PROCESS_MODE_DISABLED
		for node in RaidScope.nodes(world.raid, &"enemies"):
			node.queue_free()
	await physics_frame
	var jobs: Array[Dictionary] = []
	for kind: String in opt["kinds"].split(","):
		for state: String in (STATES if opt["states"] == "" else Array(opt["states"].split(","))):
			for dist: String in opt["dists"].split(","):
				for hit: String in (HITS if opt["hits"] == "" else Array(opt["hits"].split(","))):
					for i in int(opt["runs"]):
						jobs.append({"kind": kind, "state": state, "dist": float(dist), "hit": hit})
	var busy: Array = []
	busy.resize(AT_ONCE)
	while not jobs.is_empty() or busy.any(func(b: Variant) -> bool: return b != null):
		for i in AT_ONCE:
			if busy[i] == null and not jobs.is_empty():
				var job: Dictionary = jobs.pop_back()
				busy[i] = job if _set_up(_worlds[i], job) else null
			if busy[i] != null and _step(_worlds[i], busy[i]):
				_results.append(busy[i]["result"])
				busy[i] = null
		await physics_frame
	_report()
	quit(0)


func _clear(node: Node3D, a: Vector3, b: Vector3, mask := 1 | Door.LAYER) -> bool:
	return node.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, mask)).is_empty()


## An enemy somewhere on the map and a player `dist` m off with a clear shot at it (view=clear: it can see them from there,
## leaves: only leaves in between, which hide the player but don't stop bullets).
func _set_up(world: RaidWorld, job: Dictionary) -> bool:
	var raid := world.raid as Node3D
	var at := Vector3.ZERO
	var from := Vector3.ZERO
	var found := false
	for i in 1200:
		at = AINav.random_point(raid)
		if at == Vector3.ZERO or at.y < -1.0:
			continue
		from = AINav.closest(raid, at + Vector3(job["dist"] * randf_range(0.9, 1.1), 0, 0).rotated(Vector3.UP, randf() * TAU))
		if absf(from.distance_to(at) - job["dist"]) > job["dist"] * 0.2 or absf(from.y - at.y) > 12.0:
			continue
		if not _clear(raid, from + Vector3(0, 1.6, 0), at + Vector3(0, 1.0, 0)) or not _clear(raid, from + Vector3(0, 1.6, 0), at + Vector3(0, 1.65, 0)):
			continue
		var leaves := not _clear(raid, from + Vector3(0, 1.6, 0), at + Vector3(0, 1.65, 0), BoxMap.LEAVES_LAYER | BoxMap.BUSH_LAYER)
		if leaves != (opt["view"] == "leaves"):
			continue
		if job["state"] == "bent":
			# (its way to the player starts off away from them: round a building, up a ramp)
			var way := AINav.path(raid, at, from)
			if way.size() < 3 or way[-1].distance_to(from) > 1.5:
				continue
			var leg := way[1] - at
			var turn := Vector2(leg.x, leg.z).normalized().dot(Vector2(from.x - at.x, from.z - at.z).normalized())
			if leg.length() < 6.0 or turn > 0.35:
				continue
		found = true
		break
	if not found:
		job["result"] = {}
		return false
	var foe := (load("res://scenes/%s.tscn" % job["kind"]) as PackedScene).instantiate() as Scav
	foe.position = raid.to_local(at + Vector3(0, 0.05, 0))
	raid.add_child(foe)
	foe.rotation.y = randf() * TAU
	if foe.holds_position:
		foe.home_center = at
		foe.home_radius = 3.5
	world.update_proxy(1, [from, 0.0, 0.0, 0.0, 0])
	job.merge({"foe": foe, "at": at, "from": from, "t": -0.7, "hits": 0, "fired": -1.0, "seen": -1.0, "walk": Vector3.ZERO, "still": 0.0,
		"low": 0.0, "yaw": 0.0, "same": 0, "after": 0, "shots": 0, "last": at, "what": ""})
	foe.fired.connect(func(end: Vector3) -> void:
		var to: Vector3 = _flat(job["from"] - foe.global_position).normalized()
		if job["t"] > 0.0 and _flat(end - foe.global_position).normalized().dot(to) > 0.9:
			job["shots"] += 1
			if job["fired"] < 0.0:
				job["fired"] = job["t"])
	return true


func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)


## Puts it in the middle of what it was doing, half a second before the shot.
func _put_in_state(world: RaidWorld, job: Dictionary) -> void:
	var foe: Scav = job["foe"]
	var player := world.proxies[1] as Player
	var aside := func(r: float) -> Vector3:
		var best := Vector3.INF
		for i in 24:
			var spot := AINav.closest(foe, foe.global_position + Vector3(r, 0, 0).rotated(Vector3.UP, randf() * TAU))
			if _flat(spot - foe.global_position).length() < r * 0.7:
				continue
			var turn := _flat(spot - foe.global_position).normalized().dot(_flat(job["from"] - foe.global_position).normalized())
			if turn < 0.3:
				return spot
			best = spot
		return best
	var fighting := func() -> void:
		foe._target = player
		foe._last_seen = job["from"]
		foe._set_state(Scav.State.ENGAGE)
		foe._opening = false
		foe.rotation.y = atan2(-(job["from"].x - foe.global_position.x), -(job["from"].z - foe.global_position.z))
	foe._wander_time = 60.0
	match job["state"]:
		"patrol":
			foe._wander_point = aside.call(30.0)
			foe._wander_dir = _flat(foe._wander_point - foe.global_position).normalized()
			foe._patrol_time = 0.0
			if foe is PmcAI:
				foe.plan = PmcAI.Plan.TRAVEL if "TRAVEL" in PmcAI.Plan else foe.plan
		"loot":
			foe._looting_left = 30.0
		"heal":
			foe.health.current = roundi(foe.health.max_health * 0.6)
			foe._heals_left = 1
			foe._start_heal()
		"look":
			foe._goal = aside.call(25.0)
			foe._set_state(Scav.State.INVESTIGATE)
			foe._look_at_sound_left = 0.0
			foe._investigate_limit = 60.0
		"search":
			foe._last_seen = foe.global_position
			foe._set_state(Scav.State.SEARCH)
			foe._start_hunt()
			foe._hunt_point = aside.call(20.0)
		"fight":
			fighting.call()
		"cover":
			fighting.call()
			foe._cover_point = foe.global_position
			foe._cover_phase = Scav.Cover.HOLDING
			foe._cover_hold_left = 6.0
			foe._peeks_left = 0
		"run":
			fighting.call()
			foe._cover_point = aside.call(18.0)
			foe._cover_phase = Scav.Cover.MOVING
			foe._note_move_start()
			foe._peek_point = Vector3.INF
			foe._run_check_left = 99.0
		"bent":
			fighting.call()
			foe.tactic = Scav.Tactic.CHASE
			foe._chase_burst = 99.0
		"lost":
			fighting.call()
			foe._last_seen = aside.call(25.0)
			foe.tactic = Scav.Tactic.PURSUE
			foe._lost_sight_time = 5.1
		"homebound":
			# (chased someone too far and on its way back)
			foe.stays_home = true
			foe.home_center = foe.global_position + _flat(aside.call(30.0) - foe.global_position) * 4.0
			foe.home_radius = 20.0
			foe.leash = 20.0
			foe._home_return_left = 6.0
			foe._wander_point = AINav.closest(foe, foe.home_center)
			foe._wander_dir = _flat(foe._wander_point - foe.global_position).normalized()
			foe._patrol_time = 0.0
		"rival":
			var rival := (load("res://scenes/%s.tscn" % ("scav" if foe.counts_as_pmc() else "pmc_ai")) as PackedScene).instantiate() as Scav
			rival.position = foe.position + (aside.call(15.0) as Vector3) - foe.global_position
			world.raid.add_child(rival)
			rival.shot_damage = 0
			rival.health.max_health = 100000
			rival.health.current = 100000
			job["rival"] = rival
			foe._target = rival
			foe._last_seen = rival.global_position
			foe._set_state(Scav.State.ENGAGE)


func _step(world: RaidWorld, job: Dictionary) -> bool:
	var foe: Scav = job["foe"]
	var before: float = job["t"]
	var t: float = before + 1.0 / 60.0
	job["t"] = t
	if not is_instance_valid(foe) or foe.state == Scav.State.DEAD:
		return _done(job)
	world.update_proxy(1, [job["from"], 0.0, 0.0, 0.0, 0])
	var calm: bool = job["state"] in ["idle", "patrol", "loot", "heal", "look", "search", "homebound"]
	if t < 0.0 and calm:
		foe._spot = 0.0   # (it hasn't noticed the player before the shot)
	if before <= -0.6 and t > -0.6:
		_put_in_state(world, job)
	var pos := foe.global_position
	var walk: Vector3 = _flat(pos - job["last"]) * 60.0
	job["last"] = pos
	var smooth: Vector3 = (job["walk"] as Vector3).lerp(walk, 0.25)
	job["walk"] = smooth
	if before < 0.0 and t >= 0.0:
		job["walk0"] = smooth
		job["low"] = foe._crouch_amount
		job["yaw"] = foe.rotation.y
		job["aimed"] = _facing(foe, job)
	var due: int = 1 if job["hit"] != "burst" else mini(5, 1 + int(maxf(t, 0.0) / 0.12))
	if t >= 0.0 and job["hits"] < due:
		job["hits"] += 1
		var amount: int = {"body": 15, "head": 25, "burst": 9, "none": 0}[job["hit"]]
		if amount > 0:
			foe.health.take_damage(amount, job["from"], false, job["hit"] == "head")
		return false
	if t <= 0.0:
		return false
	if job["seen"] < 0.0:
		var what := ""
		if job["fired"] >= 0.0:
			what = "shot back"
		elif absf(foe._crouch_amount - job["low"]) > 0.5:
			what = "dropped low" if foe._crouch_amount > job["low"] else "got up"
		elif absf(angle_difference(foe.rotation.y, job["yaw"])) > deg_to_rad(35.0):
			what = "turned"
		elif (smooth - (job["walk0"] as Vector3)).length() > 1.3:
			job["still"] += 1.0 / 60.0
			if job["still"] > 0.2:
				what = "moved" if smooth.length() > 1.0 else "stopped"
		else:
			job["still"] = 0.0
		if what != "":
			job["seen"] = t
			job["what"] = what
	if t >= 1.0 and t <= 1.5:
		job["after"] += 1
		var was: Vector3 = job["walk0"]
		var same_walk := was.length() > 0.8 and smooth.length() > was.length() * 0.6 and smooth.normalized().dot(was.normalized()) > 0.75
		var same_stand: bool = was.length() <= 0.8 and smooth.length() <= 0.8 and absf(foe._crouch_amount - job["low"]) < 0.5
		if (same_walk or same_stand) and job["fired"] < 0.0 and _facing(foe, job) < 0.5:
			job["same"] += 1
	return _done(job) if t >= WATCH else false


func _facing(foe: Scav, job: Dictionary) -> float:
	return _flat(-foe.global_basis.z).normalized().dot(_flat(job["from"] - foe.global_position).normalized())


func _done(job: Dictionary) -> bool:
	var foe: Variant = job["foe"]
	job["result"] = {"kind": job["kind"], "state": job["state"], "dist": job["dist"], "hit": job["hit"], "seen": job["seen"], "what": job["what"],
		"fired": job["fired"], "shots": job["shots"], "carried_on": job["after"] > 0 and job["same"] > job["after"] * 0.8,
		"aimed": job.get("aimed", 0.0) > 0.8, "dead": not is_instance_valid(foe) or foe.state == Scav.State.DEAD}
	if is_instance_valid(foe):
		foe.free()
	if job.has("rival") and is_instance_valid(job["rival"]):
		job["rival"].free()
	return true


func _report() -> void:
	if opt["out"] != "":
		var file := FileAccess.open(opt["out"], FileAccess.WRITE)
		for r in _results:
			file.store_line(JSON.stringify(r))
	print("HIT REACTIONS %s: %d trials" % [JSON.stringify(opt), _results.size()])
	for by: String in ["kind", "state", "dist", "hit"]:
		var rows := {}
		for r in _results:
			if not rows.has(r[by]):
				rows[r[by]] = []
			rows[r[by]].append(r)
		for key: Variant in rows:
			var list: Array = rows[key]
			var times: Array = list.filter(func(r: Dictionary) -> bool: return r["seen"] >= 0.0).map(func(r: Dictionary) -> float: return r["seen"])
			times.sort()
			print("  %-6s %-14s n=%4d  0.6 s: %3d%%  2 s: %3d%%  median %.2f s  carried on: %3d%%  shot back: %3d%%" % [by, key, list.size(),
				100 * times.filter(func(x: float) -> bool: return x <= 0.6).size() / list.size(), 100 * times.size() / list.size(),
				times[times.size() / 2] if not times.is_empty() else -1.0,
				100 * list.filter(func(r: Dictionary) -> bool: return r["carried_on"]).size() / list.size(),
				100 * list.filter(func(r: Dictionary) -> bool: return r["fired"] >= 0.0).size() / list.size()])
