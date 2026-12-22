extends SceneTree
## Park AI report (0.40.66): runs park raids as the server does, with nobody in them, and prints how much of their time
## the AI spend out in the open (no roof over them), how fast they move there and how long their longest stay out is.
## With `sniper=N` instead: N times one scav or Raider out in the open is shot (1 damage) every 1.5 s by a player 45-80 m
## away while they can see it; prints how soon it is out of their sight and stays there 2 s, and if it ended under a roof.
## No pass or fail marks, not part of the smoke test:
##   godot --headless --fixed-fps 60 -s tests/park_shelter_report.gd -- seconds=300 seed=1

var opt := {"seconds": "300", "seed": "1", "sniper": "0"}


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		var kv := arg.split("=")
		if kv.size() == 2:
			opt[kv[0]] = kv[1]
	_run.call_deferred()


func _run() -> void:
	seed(int(opt["seed"]))
	RaidMap.scene_path = String(RaidMap.MAPS[2][1])
	var world := RaidWorld.new()
	root.add_child(world)
	for i in 10:
		await physics_frame
	var raid := world.raid as Node3D
	if int(opt["sniper"]) > 0:
		await _sniped(world, int(opt["sniper"]))
		quit(0)
		return
	var out_time := {}
	var all_time := {}
	var speed_out := 0.0
	var n_out := 0
	var stay := {}
	var longest := {}
	var steps := int(float(opt["seconds"]) * 2.0)
	var from := {}
	for s in steps:
		for i in 30:
			await physics_frame
		var number := 0
		for node in RaidScope.nodes(raid, &"enemies"):
			var ai := node as Scav
			if ai == null or ai is Volt or ai.state == Scav.State.DEAD:
				continue
			number += 1
			var kind := ai.body_name
			all_time[kind] = all_time.get(kind, 0) + 1
			var id := ai.get_instance_id()
			var moved := ai.global_position.distance_to(from.get(id, ai.global_position)) * 2.0
			from[id] = ai.global_position
			if _open(raid, ai.global_position):
				out_time[kind] = out_time.get(kind, 0) + 1
				speed_out += moved
				n_out += 1
				stay[id] = stay.get(id, 0.0) + 0.5
				longest[id] = maxf(longest.get(id, 0.0), stay[id])
			else:
				stay[id] = 0.0
	print("PARK SHELTER REPORT seed ", opt["seed"], ", ", opt["seconds"], " s")
	for kind in all_time:
		print("  %s: %.0f%% of the time outside" % [kind, 100.0 * out_time.get(kind, 0) / all_time[kind]])
	print("  speed outside %.1f m/s; longest stays outside (s): %s" % [speed_out / maxi(n_out, 1), str(longest.values())])
	quit(0)


func _sniped(world: RaidWorld, runs: int) -> void:
	var raid := world.raid as Node3D
	var spawner := raid.get_node("EnemySpawner") as EnemySpawner
	spawner.max_alive = 0
	for node in RaidScope.nodes(raid, &"enemies"):
		node.queue_free()
	for i in 40:
		await physics_frame
	var took: Array[float] = []
	var roofed := 0
	var shots := [0]
	for run in runs:
		var at := Vector3.ZERO
		var from := Vector3.ZERO
		for i in 3000:
			at = AINav.closest(raid, Vector3(randf_range(-110, 110), 0, randf_range(-110, 110)))
			from = AINav.closest(raid, at + Vector3(randf_range(45.0, 80.0), 0, 0).rotated(Vector3.UP, randf() * TAU))
			if at.y < 1.0 and from.y < 1.0 and _open(raid, at) and at.distance_to(from) > 45.0 and _sees(raid, from, at):
				break
		var ai := (spawner.raider_scene if run % 2 == 1 else spawner.enemy_scene).instantiate() as Scav
		raid.add_child(ai)
		ai.global_position = at
		if spawner.get("shelter"):
			ai.set("shelter", true)
			ai.set("shelter_buildings", spawner.call("zone_buildings", ""))
		ai.fired.connect(func(_end: Vector3) -> void: shots[0] += 1)
		var next := 0.5
		var hidden := 0.0
		var t := 0.0
		while t < 30.0 and hidden < 2.0:
			world.update_proxy(1, [from, 0.0, 0.0, 0.0, 0])
			await physics_frame
			t += 1.0 / 60.0
			var seen := _sees(raid, from, ai.global_position, 1.0 if ai.is_crouching else 1.7)
			hidden = 0.0 if seen else hidden + 1.0 / 60.0
			next -= 1.0 / 60.0
			if seen and next <= 0.0:
				next = 1.5
				ai.health.take_damage(1, from)
		took.append(snappedf(t - hidden, 0.1))
		roofed += 0 if _open(raid, ai.global_position) else 1
		ai.queue_free()
		await physics_frame
	took.sort()
	print("PARK SNIPED REPORT: %d runs; out of the shooter's sight after (s): median %.1f, worst %.1f %s" % [runs, took[took.size() / 2], took[-1], str(took)])
	print("  %d ended under a roof; %.1f shots back per run" % [roofed, float(shots[0]) / runs])


func _sees(raid: Node3D, from: Vector3, at: Vector3, tall := 1.7) -> bool:
	for up: float in [0.9, tall]:
		if raid.get_world_3d().direct_space_state.intersect_ray(
				PhysicsRayQueryParameters3D.create(from + Vector3(0, 1.6, 0), at + Vector3(0, up, 0), 1)).is_empty():
			return true
	return false


static func _open(raid: Node3D, at: Vector3) -> bool:
	var space := raid.get_world_3d().direct_space_state
	for off: Vector3 in [Vector3.ZERO, Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]:
		var p := at + Vector3(0, 1.2, 0) + off
		if space.intersect_ray(PhysicsRayQueryParameters3D.create(p, p + Vector3(0, 12, 0), 1)).is_empty():
			return true
	return false
