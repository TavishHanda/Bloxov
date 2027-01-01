extends SceneTree
## Boss duel report: one scripted player against one boss on the boss's own map, run as the server runs it (RaidWorld,
## no other AI unless `guards`). For checking how a boss reacts to being shot, and which boss is the hardest. No pass or
## fail marks, not part of the smoke test:
##   godot --headless --fixed-fps 60 -s tests/boss_duel.gd -- boss=volt runs=24 seconds=45 mode=react seed=1
## boss: volt, bon, raijin, ace, orbit. mode=react: hits do 1 damage and nobody dies (what does he do when shot?);
## mode=duel: real damage both ways until one drops. player=open (stands in the open), peek (2.5 s out, 2.5 s hidden).
## foe=scav / raider / trooper...: that enemy in the boss's place instead (run_fire= overrides its chance to shoot on
## cover runs), to compare ordinary fights. foe=pmc_ai: tier=light / kitted / geared for that kit only (0.43.0). alert=1: he
## knows where the player is from the start, so every run is a fight.
## Player: `acc` = share of shots that hit (0.5), `dmg` and `gap` = damage and seconds between shots (30 and 0.12;
## against Volt a Lancer, 90 and 1.5), body armor `armor` = share of damage it stops (0.3), 100 health.

const AT_ONCE := 6
const BOSSES := {"volt": [2, "Volt"], "bon": [0, "Bon"], "raijin": [1, "Raijin"], "ace": [1, "Ace"], "orbit": [1, "Orbit"]}

var opt := {"boss": "volt", "runs": "24", "seconds": "45", "mode": "react", "seed": "1", "player": "open", "acc": "0.5",
	"foe": "", "run_fire": "", "dmg": "", "gap": "", "armor": "0.3", "guards": "0", "tier": "", "alert": "0"}


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		var kv := arg.split("=")
		if kv.size() == 2:
			opt[kv[0]] = kv[1]
	_run.call_deferred()


func _run() -> void:
	seed(int(opt["seed"]))
	var far: bool = opt["boss"] == "volt"
	if opt["dmg"] == "":
		opt["dmg"] = "90" if far else "30"
	if opt["gap"] == "":
		opt["gap"] = "1.5" if far else "0.12"
	var results: Array[Dictionary] = []
	var runs := int(opt["runs"])
	var tries := 0
	while results.size() < runs and tries < runs * 3:
		var batch: Array[Dictionary] = []
		for i in mini(AT_ONCE, runs - results.size()):
			tries += 1
			var duel := await _set_up()
			if not duel.is_empty():
				batch.append(duel)
		for f in int(float(opt["seconds"]) * 60.0):
			for duel in batch:
				_step(duel)
			await physics_frame
			if batch.all(func(d: Dictionary) -> bool: return d["over"] != ""):
				break
		for duel in batch:
			(duel["world"] as Node).queue_free()
			results.append(duel)
		await physics_frame
		await physics_frame
	_report(results)
	quit(0)


## A raid with only the boss in it and a player's spot he can be shot from; {} if no good spot turned up.
func _set_up() -> Dictionary:
	var entry: Array = BOSSES[opt["boss"]]
	RaidMap.scene_path = String(RaidMap.MAPS[entry[0]][1])
	var world := RaidWorld.new()
	root.add_child(world)
	for i in 4:
		await physics_frame
	var spawner := world.raid.get_node("EnemySpawner") as EnemySpawner
	spawner.max_alive = 0
	var boss: Scav = null
	for b in spawner.bosses_spawned:
		if b.body_name == entry[1]:
			boss = b
	if boss == null:
		world.queue_free()
		return {}
	for node in RaidScope.nodes(world.raid, &"enemies"):
		if node != boss and not (opt["guards"] == "1" and (node as Scav).leader == boss):
			node.queue_free()
	if opt["foe"] != "":
		# (another kind of enemy, in the boss's place)
		var foe := (load("res://scenes/%s.tscn" % opt["foe"]) as PackedScene).instantiate() as Scav
		while opt["tier"] != "" and AILoadouts.pmc_tier(foe.get_instance_id()) != opt["tier"]:
			foe.free()
			foe = (load("res://scenes/%s.tscn" % opt["foe"]) as PackedScene).instantiate() as Scav
		foe.position = (world.raid as Node3D).to_local(boss.global_position)
		boss.queue_free()
		boss = foe
		if opt["run_fire"] != "":
			foe.run_fire = float(opt["run_fire"])
		world.raid.add_child(foe)
	for i in 30:
		await physics_frame
	var far: bool = opt["boss"] == "volt"
	var spot := Vector3.INF
	var hide := Vector3.INF
	# (Volt stands back from the rail, out of sight from below, 0.40.66: a spot one of his lookouts sees from the rail)
	var looks: Array = (boss as Volt).tower_spots.filter(func(m: Marker3D) -> bool: return Volt.kind_of(m) == "look") if far else []
	for i in 1500:
		var r := randf_range(60.0, 125.0) if far else randf_range(12.0, 25.0)
		var from := boss.global_position
		if far:
			from.y = 0.0
		var at := AINav.closest(boss, from + Vector3(r, 0, 0).rotated(Vector3.UP, randf() * TAU))
		var stands := boss.global_position if not far else (boss as Volt)._rail_spot(looks.pick_random())
		if at == Vector3.ZERO or absf(at.y - from.y) > 3.0 or not _clear(boss, at + Vector3(0, 1.6, 0), stands + Vector3(0, 1.65, 0)):
			continue
		if opt["player"] == "peek":
			hide = Vector3.INF
			for j in 24:
				var h := AINav.closest(boss, at + Vector3(randf_range(1.5, 4.0), 0, 0).rotated(Vector3.UP, randf() * TAU))
				if h != Vector3.ZERO and h.distance_to(at) < 5.0 and not _clear(boss, h + Vector3(0, 1.6, 0), stands + Vector3(0, 1.65, 0)):
					hide = h
					break
			if hide == Vector3.INF:
				continue
		spot = at
		break
	if spot == Vector3.INF:
		world.queue_free()
		return {}
	var duel := {"world": world, "boss": boss, "spot": spot, "hide": hide, "at": spot, "t": 0.0, "next": 0.5, "first_hit": -1.0,
		"shots": 0, "first_shot": -1.0, "hits": 0, "hurt": 0.0, "seen": 0.0, "away": 0.0, "longest_quiet": 0.0, "last_shot": 0.0,
		"over": "", "hp": 100.0, "states": {}, "landed": 0, "run_shots": 0, "run_time": 0.0,
		"still": 0.0, "still_most": 0.0, "still_at": Vector3.INF, "view": 0.0, "view_most": 0.0}
	if far or opt["alert"] == "1":
		boss._alert(spot)   # (he's onto the player from the start)
	boss.fired.connect(func(_end: Vector3) -> void:
		duel["shots"] += 1
		if duel["first_hit"] >= 0.0:
			if duel["first_shot"] < 0.0:
				duel["first_shot"] = duel["t"]
			duel["longest_quiet"] = maxf(duel["longest_quiet"], duel["t"] - duel["last_shot"])
			duel["last_shot"] = duel["t"])
	boss.fired.connect(func(_end: Vector3) -> void:
		if boss._cover_phase == Scav.Cover.MOVING:
			duel["run_shots"] += 1)
	world.player_hit.connect(func(_peer: int, amount: int, _from: Vector3, _head: bool, _burst: int) -> void:
		duel["landed"] += 1
		duel["hurt"] += amount
		duel["hp"] -= amount * (1.0 - float(opt["armor"])))
	world.player_bashed.connect(func(_peer: int, amount: int, _from: Vector3, _shove: float, _block: float) -> void:
		duel["hp"] -= amount)
	world.update_proxy(1, [spot, 0.0, 0.0, 0.0, 0])
	return duel


func _clear(node: Node3D, a: Vector3, b: Vector3) -> bool:
	return node.get_world_3d().direct_space_state.intersect_ray(
		PhysicsRayQueryParameters3D.create(a, b, 1 | Door.LAYER | BoxMap.LEAVES_LAYER)).is_empty()


func _step(duel: Dictionary) -> void:
	if duel["over"] != "":
		return
	var t: float = duel["t"] + 1.0 / 60.0
	duel["t"] = t
	var world: RaidWorld = duel["world"]
	if not is_instance_valid(duel["boss"]) or (duel["boss"] as Scav).state == Scav.State.DEAD:
		duel["over"] = "won"
		return
	var boss: Scav = duel["boss"]
	if opt["mode"] == "duel" and duel["hp"] <= 0.0:
		duel["over"] = "lost"
		return
	var want: Vector3 = duel["spot"]
	if opt["player"] == "peek" and fmod(t, 5.0) > 2.5:
		want = duel["hide"]
	duel["at"] = (duel["at"] as Vector3).move_toward(want, 4.5 / 60.0)
	world.update_proxy(1, [duel["at"], 0.0, 0.0, 0.0, 0])
	var eye: Vector3 = duel["at"] + Vector3(0, 1.6, 0)
	var visible := _clear(boss, eye, boss.global_position + Vector3(0, 1.1, 0)) or _clear(boss, eye, boss.global_position + Vector3(0, 1.65, 0))
	# (how long he stays in the player's sight at one go, and standing on one spot, half a meter round)
	duel["view"] = duel["view"] + 1.0 / 60.0 if visible else 0.0
	duel["view_most"] = maxf(duel["view_most"], duel["view"])
	if not visible or boss.global_position.distance_to(duel["still_at"]) > 0.5:
		duel["still_at"] = boss.global_position
		duel["still"] = 0.0
	duel["still"] += 1.0 / 60.0
	duel["still_most"] = maxf(duel["still_most"], duel["still"])
	if duel["first_hit"] >= 0.0:
		if visible:
			duel["seen"] += 1.0 / 60.0
		else:
			duel["away"] += 1.0 / 60.0
		var key := "%s/%s" % [Scav.State.keys()[boss.state], Scav.Tactic.keys()[boss.tactic]]
		if boss.get("going_to") != null:
			key = "MOVING"
		if boss._cover_phase == Scav.Cover.MOVING:
			duel["run_time"] += 1.0 / 60.0
		duel["states"][key] = duel["states"].get(key, 0.0) + 1.0 / 60.0
	duel["next"] -= 1.0 / 60.0
	if visible and duel["next"] <= 0.0:
		duel["next"] = float(opt["gap"])
		if randf() < float(opt["acc"]):
			if duel["first_hit"] < 0.0:
				duel["first_hit"] = t
				duel["last_shot"] = t
			duel["hits"] += 1
			boss.health.take_damage(int(opt["dmg"]) if opt["mode"] == "duel" else 1, duel["at"], false, randf() < 0.15)


func _report(results: Array[Dictionary]) -> void:
	var n := maxf(results.size(), 1.0)
	var sum := func(key: String) -> float:
		var s := 0.0
		for d in results:
			s += float(d[key])
		return s
	var firsts: Array[float] = []
	var never := 0
	var states := {}
	for d in results:
		if d["first_shot"] >= 0.0:
			firsts.append(d["first_shot"] - d["first_hit"])
		else:
			never += 1
		if d["over"] == "":
			d["longest_quiet"] = maxf(d["longest_quiet"], d["t"] - d["last_shot"])
		for k: String in d["states"]:
			states[k] = states.get(k, 0.0) + d["states"][k]
	firsts.sort()
	print("DUEL %s: %d runs" % [JSON.stringify(opt), results.size()])
	print("  first shot back after the first hit: median %.1f s, worst %.1f s; never shot back: %d" % [
		firsts[firsts.size() / 2] if not firsts.is_empty() else -1.0, firsts[-1] if not firsts.is_empty() else -1.0, never])
	print("  per run: %.1f s long, %.1f shots, %.1f hits on you, longest quiet %.1f s, in your view %.1f s, out of it %.1f s" % [
		sum.call("t") / n, sum.call("shots") / n, sum.call("landed") / n, sum.call("longest_quiet") / n, sum.call("seen") / n, sum.call("away") / n])
	print("  you won %d, lost %d, neither %d; your hits on him %.1f" % [results.filter(func(d: Dictionary) -> bool: return d["over"] == "won").size(),
		results.filter(func(d: Dictionary) -> bool: return d["over"] == "lost").size(),
		results.filter(func(d: Dictionary) -> bool: return d["over"] == "").size(), sum.call("hits") / n])
	print("  longest in your view at one go %.1f s, of it on one spot %.1f s" % [sum.call("view_most") / n, sum.call("still_most") / n])
	print("  running to cover: %.1f s per run, %.1f shots on the way" % [sum.call("run_time") / n, sum.call("run_shots") / n])
	var keys := states.keys()
	keys.sort_custom(func(a: String, b: String) -> bool: return states[a] > states[b])
	print("  what he was doing: " + ", ".join(keys.slice(0, 6).map(func(k: String) -> String: return "%s %.1f s" % [k, states[k] / n])))
