extends SceneTree
## AI PMC against scavs report: one AI PMC and 1 to 4 scavs who come across each other on the real maps, run as the server runs
## them (RaidWorld, no other AI, no players), over and over. How often the AI PMC dies, beats them all, or gets away. Slow, so not
## part of the smoke test, and no pass or fail marks:
##   godot --headless --fixed-fps 60 -s tests/pmc_vs_scavs.gd -- map=0 scavs=1 runs=48 seconds=90 seed=1
## map: 0 Frontlines, 1 Riptide, 2 the Park. tier=light / kitted / geared: only AI PMCs with that kit. gun=ak...: with that gun.
## lo, hi: how far apart they start (they can see each other). foe=raider...: another enemy instead (the map's own look).
## near=1: as if a real player is close by (it never breaks off a fight then). set=scav_damage:0.6: other numbers for the AI PMC.
## log=1: a line for each time it died.

const AT_ONCE := 6
const PARTED := 20.0
const NEVER := 30.0

var opt := {"map": "0", "scavs": "1", "runs": "48", "seconds": "90", "seed": "1", "tier": "", "gun": "", "lo": "12", "hi": "40",
	"foe": "scav", "log": "0", "near": "0", "set": ""}


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		var kv := arg.split("=")
		if kv.size() == 2:
			opt[kv[0]] = kv[1]
	_run.call_deferred()


func _run() -> void:
	seed(int(opt["seed"]))
	BotNames.bloxov_one_in = 0
	RaidMap.scene_path = String(RaidMap.MAPS[int(opt["map"])][1])
	var results: Array[Dictionary] = []
	var runs := int(opt["runs"])
	var tries := 0
	while results.size() < runs and tries < runs * 4:
		var batch: Array[Dictionary] = []
		for i in mini(AT_ONCE, runs - results.size()):
			tries += 1
			var fight := await _set_up()
			if not fight.is_empty():
				batch.append(fight)
		for f in int(float(opt["seconds"]) * 60.0):
			for fight in batch:
				_step(fight)
			await physics_frame
			if batch.all(func(d: Dictionary) -> bool: return d["over"] != ""):
				break
		for fight in batch:
			(fight["world"] as Node).queue_free()
			results.append(fight)
		await physics_frame
		await physics_frame
	_report(results)
	quit(0)


## A raid with only the scavs and the AI PMC in it, at one of the map's scav spots; {} if no good spot turned up.
func _set_up() -> Dictionary:
	var world := RaidWorld.new()
	root.add_child(world)
	for i in 4:
		await physics_frame
	var spawner := world.raid.get_node("EnemySpawner") as EnemySpawner
	spawner.max_alive = 0
	for node in RaidScope.nodes(world.raid, &"enemies"):
		node.queue_free()
	await physics_frame
	var marks: Array = spawner.get_children().filter(_scav_spot)
	var pmc_at := Vector3.INF
	var foe_at: Array[Vector3] = []
	var mark: Marker3D = null
	for i in 400:
		mark = marks.pick_random()
		var at := spawner.on_floor(mark.global_position)
		var from := AINav.closest(mark, at + Vector3(randf_range(float(opt["lo"]), float(opt["hi"])), 0, 0).rotated(Vector3.UP, randf() * TAU))
		if from == Vector3.ZERO or absf(from.y - at.y) > 6.0 or not _clear(world.raid, from + Vector3(0, 1.65, 0), at + Vector3(0, 1.65, 0)):
			continue
		var gap := Vector2(from.x - at.x, from.z - at.z).length()
		if gap < float(opt["lo"]) * 0.9 or gap > float(opt["hi"]) * 1.1:
			continue
		foe_at = [at]
		for j in int(opt["scavs"]) - 1:
			for k in 20:
				var spot := AINav.closest(mark, at + Vector3(randf_range(4.0, 14.0), 0, 0).rotated(Vector3.UP, randf() * TAU))
				if spot != Vector3.ZERO and absf(spot.y - at.y) < 1.5 and foe_at.all(func(p: Vector3) -> bool: return p.distance_to(spot) > 3.0) \
						and spot.distance_to(from) > float(opt["lo"]) * 0.8:
					foe_at.append(spot)
					break
		if foe_at.size() == int(opt["scavs"]):
			pmc_at = from
			break
	if pmc_at == Vector3.INF:
		world.queue_free()
		return {}
	var zone := {}
	for z: Dictionary in spawner.zones:
		if z.get("name", "") == mark.get_meta("zone", ""):
			zone = z
	var foes: Array[Scav] = []
	for at in foe_at:
		var foe := (spawner.enemy_scene if opt["foe"] == "scav" else spawner.raider_scene if opt["foe"] == "raider"
			else load("res://scenes/%s.tscn" % opt["foe"])).instantiate() as Scav
		world.raid.add_child(foe)
		foe.global_position = at + Vector3(0, 0.05, 0)
		foe.rotation.y = randf() * TAU
		foe._wander_time = randf_range(0.0, 8.0)
		# (as EnemySpawner._spawn sets them)
		if not zone.is_empty():
			foe.home_center = zone.get("center", at)
			foe.home_radius = float(zone.get("radius", 0.0))
			foe.home_height = float(zone.get("height", 0.0))
			foe.home_avoid = zone.get("avoid", [])
			foe.home_edge = float(zone.get("edge", 0.0))
		if mark.has_meta("building"):
			foe.indoor_rooms = spawner.building_rooms(String(mark.get_meta("building")))
		if spawner.shelter:
			foe.shelter = true
			foe.shelter_buildings = spawner.zone_buildings(String(zone.get("name", "")))
		foes.append(foe)
	var scene: PackedScene = load("res://scenes/pmc_ai.tscn")
	var pmc := scene.instantiate() as PmcAI
	while opt["tier"] != "" and AILoadouts.pmc_tier(pmc.get_instance_id()) != opt["tier"]:
		pmc.free()
		pmc = scene.instantiate() as PmcAI
	if opt["gun"] != "":
		pmc.loadout = opt["gun"]
	pmc.raid_length = 900.0
	pmc.bot_name = "PMC"
	for kv: String in String(opt["set"]).split(",", false):
		pmc.set(kv.get_slice(":", 0), float(kv.get_slice(":", 1)))
	world.raid.add_child(pmc)
	pmc.global_position = pmc_at + Vector3(0, 0.05, 0)
	pmc.rotation.y = randf() * TAU
	var fight := {"world": world, "pmc": pmc, "foes": foes, "over": "", "t": 0.0, "quiet": 0.0, "gap": pmc_at.distance_to(foe_at[0]), "tier": pmc.pmc_tier,
		"gun": pmc.carried_gun, "guns": ",".join(foes.map(func(f: Scav) -> String: return f.carried_gun)), "shots": 0, "hits": 0, "taken": 0,
		"shot_at": 0, "doing": {}, "hurt_doing": {}, "contact": -1.0, "hp": 100, "end_gap": 0.0, "near": INF, "heals": pmc._heals_left, "seen_by": 0.0,
		"seen_by_n": 0.0, "sees": 0.0, "killer_gap": -1.0, "last": "", "mult": pmc.ai_damage, "from": pmc_at, "blind_hurt": 0, "hist": []}
	pmc.fired.connect(func(_end: Vector3) -> void: fight["shots"] += 1)
	for foe in foes:
		foe.fired.connect(func(_end: Vector3) -> void: fight["shot_at"] += 1)
	pmc.health.damaged.connect(func(amount: int, from: Vector3) -> void:
		var key := _doing(pmc)
		fight["taken"] += 1
		fight["hurt_doing"][key] = fight["hurt_doing"].get(key, 0) + amount
		if not pmc._can_see:
			fight["blind_hurt"] += amount
		fight["killer_gap"] = pmc.global_position.distance_to(from)
		fight["last"] = key)
	return fight


func _scav_spot(m: Node) -> bool:
	return (m is Marker3D and not m.get_meta("perch", false) and not m.get_meta("boss_start", false) and not m.has_meta("volt_guard")
		and not m.has_meta("volt_spot"))


func _clear(node: Node3D, a: Vector3, b: Vector3) -> bool:
	return node.get_world_3d().direct_space_state.intersect_ray(
		PhysicsRayQueryParameters3D.create(a, b, 1 | Door.LAYER | BoxMap.LEAVES_LAYER)).is_empty()


func _doing(pmc: PmcAI) -> String:
	if pmc.state != Scav.State.ENGAGE:
		return "%s/%s%s" % [Scav.State.keys()[pmc.state], PmcAI.Plan.keys()[pmc.plan], "+heal" if pmc.is_healing() else ""]
	if pmc._cover_phase != Scav.Cover.NONE:
		return "cover " + String(Scav.Cover.keys()[pmc._cover_phase]).to_lower()
	return "%s%s" % [Scav.Tactic.keys()[pmc.tactic], " reload" if pmc.is_reloading() else ""]


func _step(fight: Dictionary) -> void:
	if fight["over"] != "":
		return
	fight["t"] += 1.0 / 60.0
	var pmc: PmcAI = fight["pmc"] if is_instance_valid(fight["pmc"]) else null
	var live: Array = (fight["foes"] as Array).filter(func(f: Variant) -> bool: return is_instance_valid(f) and f.state != Scav.State.DEAD)
	if pmc == null or pmc.state == Scav.State.DEAD:
		fight["over"] = "died"
		fight["left"] = live.size()
		return
	fight["hp"] = pmc.health.current
	if opt["near"] == "1":
		pmc._since_player_hit = 0.0
	if live.is_empty():
		fight["over"] = "won"
		fight["left"] = 0
		return
	fight["left"] = live.size()
	# (the fight's over when nobody has been in one for PARTED s; and they never meet if they haven't in NEVER s)
	var busy: bool = pmc.state in [Scav.State.ALERT, Scav.State.ENGAGE] or live.any(func(f: Scav) -> bool:
		return f._target == pmc and f.state in [Scav.State.ALERT, Scav.State.ENGAGE])
	fight["quiet"] = 0.0 if busy else fight["quiet"] + 1.0 / 60.0
	if fight["quiet"] > (PARTED if fight["contact"] >= 0.0 else NEVER):
		fight["over"] = "parted"
		return
	var after := 0
	var close := INF
	for foe: Scav in live:
		close = minf(close, foe.global_position.distance_to(pmc.global_position))
		if foe._target == pmc and foe.state in [Scav.State.ALERT, Scav.State.ENGAGE]:
			if fight["contact"] < 0.0:
				fight["contact"] = fight["t"]
			if foe._can_see:
				after += 1
	if pmc.state in [Scav.State.ALERT, Scav.State.ENGAGE] and fight["contact"] < 0.0:
		fight["contact"] = fight["t"]
	fight["near"] = minf(fight["near"], close)
	if fight["contact"] >= 0.0:
		var key := _doing(pmc)
		fight["doing"][key] = fight["doing"].get(key, 0.0) + 1.0 / 60.0
		if after > 0:
			fight["seen_by"] += 1.0 / 60.0
			fight["seen_by_n"] += after / 60.0
		if pmc._can_see and pmc.state == Scav.State.ENGAGE:
			fight["sees"] += 1.0 / 60.0
	if opt["log"] == "1" and Engine.get_physics_frames() % 30 == 0:
		(fight["hist"] as Array).append("%.1f %s hp%d %s near%.0f by%d%s" % [fight["t"], _doing(pmc), pmc.health.current, "sees" if pmc._can_see else "-",
			close, after, " t%.0f" % pmc.global_position.distance_to(pmc._target.global_position) if is_instance_valid(pmc._target) else ""])


func _report(results: Array[Dictionary]) -> void:
	var met := results.filter(func(d: Dictionary) -> bool: return d["contact"] >= 0.0)
	var n := maxf(met.size(), 1.0)
	var count := func(list: Array, how: String) -> int: return list.filter(func(d: Dictionary) -> bool: return d["over"] == how).size()
	var sum := func(list: Array, key: String) -> float: return list.reduce(func(a: float, d: Dictionary) -> float: return a + float(d[key]), 0.0)
	print("PMCSCAV %s" % JSON.stringify(opt))
	var died: int = count.call(met, "died")
	print("  fights %d (never met %d): AI PMC died %d (%.0f%%), beat them all %d (%.0f%%), parted %d; scavs killed %.2f a fight" % [met.size(),
		results.size() - met.size(), died, 100.0 * died / n, count.call(met, "won"), 100.0 * count.call(met, "won") / n, met.size() - died - count.call(met, "won"),
		float(opt["scavs"]) - sum.call(met, "left") / n])
	for by: String in ["tier", "gun"]:
		var parts: PackedStringArray = []
		var values := {}
		for d in met:
			values[d[by]] = true
		for v: String in values:
			var some := met.filter(func(d: Dictionary) -> bool: return d[by] == v)
			parts.append("%s %d/%d" % [v, count.call(some, "died"), some.size()])
		print("  died by %s: %s" % [by, ", ".join(parts)])
	print("  a fight: %.0f s from contact, %.1f shots and %.1f taken from %.1f fired, sees one %.1f s, seen by at least one %.1f s (%.1f scav-seconds), nearest %.0f m" % [
		sum.call(met, "t") / n - sum.call(met, "contact") / n, sum.call(met, "shots") / n, sum.call(met, "taken") / n, sum.call(met, "shot_at") / n,
		sum.call(met, "sees") / n, sum.call(met, "seen_by") / n, sum.call(met, "seen_by_n") / n, sum.call(met, "near") / n])
	print("  health lost while it couldn't see who shot it: %.0f a fight; killed from (m): %s" % [sum.call(met, "blind_hurt") / n,
		met.filter(func(d: Dictionary) -> bool: return d["over"] == "died").map(func(d: Dictionary) -> int: return int(d["killer_gap"]))])
	for what: String in ["doing", "hurt_doing"]:
		var totals := {}
		for d in met:
			for k: String in d[what]:
				totals[k] = totals.get(k, 0.0) + d[what][k]
		var keys := totals.keys()
		keys.sort_custom(func(a: String, b: String) -> bool: return totals[a] > totals[b])
		print("  %s: %s" % ["seconds spent" if what == "doing" else "health lost while", ", ".join(keys.slice(0, 9).map(func(k: String) -> String:
			return "%s %.1f" % [k, totals[k] / n]))])
	if opt["log"] == "1":
		for d in met:
			if d["over"] == "died":
				print("  DIED %s %s vs %s, start %.0f m, %.0f s, shots %d, left %d, last %s from %.0f m, heals left %s | %s" % [d["tier"], d["gun"], d["guns"],
					d["gap"], d["t"], d["shots"], d["left"], d["last"], d["killer_gap"], d["heals"], " | ".join(PackedStringArray((d["hist"] as Array).slice(-24)))])
