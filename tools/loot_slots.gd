extends SceneTree
## Slots beside the loot containers that a body doesn't fit (hitbox sweep, 2026-12-23): for every container's four sides,
## is there a wall 0.45 to 0.8 m off? Jump into one and you're wedged, or put out somewhere odd (BoxMap.free_spot).
## Prints one line per slot and "SLOTS: OK" or "SLOTS: n". Move what it lists with LOOT_NUDGE in the map's generator.
##   godot --headless --fixed-fps 60 -s tools/loot_slots.gd -- map=park      (or riptide; one map per run)
const NARROW := 0.45
const BODY := 0.795
const MASK := 1 | 8 | 128 | 512     # what stops a player: the world, containers, bars, furniture


func _initialize() -> void:
	_run()


func _run() -> void:
	var which := "riptide"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("map="):
			which = arg.trim_prefix("map=")
	var map: Node3D = (load("res://scenes/maps/%s.tscn" % which) as PackedScene).instantiate()
	root.add_child(map)
	for i in 3:
		await physics_frame
	var space := map.get_world_3d().direct_space_state
	var found := 0
	var seen := 0
	for body: StaticBody3D in map.find_children("*", "LootContainer", true, false):
		var shape: CollisionShape3D = null
		for child in body.get_children():
			if child is CollisionShape3D and (child as CollisionShape3D).shape is BoxShape3D:
				shape = child
		if shape == null:
			continue
		seen += 1
		var size := (shape.shape as BoxShape3D).size
		var at := shape.global_transform
		var x := at.basis.x.normalized()
		var z := at.basis.z.normalized()
		for side: Array in [["right", x, size.x, z, size.z], ["left", -x, size.x, z, size.z],
				["back", z, size.z, x, size.x], ["front", -z, size.z, x, size.x]]:
			var gaps := PackedFloat32Array()
			for along: float in [-0.3, 0.0, 0.3]:
				var from: Vector3 = at.origin + side[1] * float(side[2]) * 0.5 + side[3] * float(side[4]) * along + Vector3.UP * 0.1
				var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from + side[1] * 0.01, from + side[1], MASK, [body.get_rid()]))
				if not hit.is_empty():
					gaps.append(from.distance_to(hit.position))
			gaps.sort()
			if gaps.size() == 3 and gaps[0] > NARROW - 0.005 and gaps[2] < BODY:
				found += 1
				print("%s at %s: %.2f m free on its %s, towards %s" % [body.name, body.global_position.snappedf(0.01), gaps[0],
					side[0], (side[1] as Vector3).snappedf(0.01)])
	print("SLOTS: %s (%d containers on %s)" % ["OK" if found == 0 else str(found), seen, which])
	quit(0 if found == 0 else 1)
