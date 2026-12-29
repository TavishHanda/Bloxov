extends SceneTree
## Checks every ladder on the maps faces the right way (0.35.27): the floor it leads up to must be on its
## into() side (the side it leans on), not behind the climber. A hooked one (0.42.6) needs its two feet on that floor
## and nothing in the way of its rails. Run: godot --headless -s tools/ladder_audit.gd

const MAPS := ["res://scenes/maps/old_bloxov.tscn", "res://scenes/maps/riptide.tscn", "res://scenes/maps/park.tscn"]

var _bad := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for path in MAPS:
		var map: Node = (load(path) as PackedScene).instantiate()
		root.add_child(map)
		for i in 4:
			await physics_frame
		var space := root.get_world_3d().direct_space_state
		for ladder in map.find_children("*", "Ladder", true, false):
			var hits := []
			for side in [1.0, -1.0]:
				var p: Vector3 = ladder.global_position + ladder.into() * side * 0.9
				var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * (ladder.height + 0.6), p + Vector3.UP * (ladder.height - 0.4))
				q.collision_mask = 1
				hits.append(not space.intersect_ray(q).is_empty())
			# (Floor both sides is a hatch in a ceiling; floor only behind the climber is a ladder put on backwards.)
			var ok: bool = hits[0] and (not ladder.hooked or _hook_fits(space, ladder))
			if not ok:
				_bad += 1
			print("%s %s/%s (%s): floor on the lean side %s, behind the climber %s" % ["OK " if ok else "BAD", path.get_file(), ladder.name, ladder.get_meta(&"place", ""), hits[0], hits[1]])
		map.free()
	print("LADDER AUDIT: %s" % ("PASSED" if _bad == 0 else "%d BAD" % _bad))
	quit(1 if _bad else 0)


## Both of its hook's feet stand on the floor up there (to 3 cm), and the rails go up and over through open air.
func _hook_fits(space: PhysicsDirectSpaceState3D, ladder: Ladder) -> bool:
	for side: float in [-0.5, 0.5]:
		var x := side * Ladder.HOOK_SPREAD
		var foot := ladder.global_transform * Vector3(x, ladder.height - ladder.hook_drop, -Ladder.HOOK_IN)
		var down := PhysicsRayQueryParameters3D.create(foot + Vector3.UP * 0.3, foot + Vector3.DOWN * 0.3)
		down.collision_mask = 1
		var floor_hit := space.intersect_ray(down)
		if floor_hit.is_empty() or absf(floor_hit.position.y - foot.y) > 0.03:
			print("    no floor under the hook at %s" % foot)
			return false
		var arch := BoxShape3D.new()
		arch.size = Vector3(Ladder.RAIL, Ladder.HOOK_UP - 0.05, Ladder.HOOK_IN + Ladder.RUNG_OUT)
		var query := PhysicsShapeQueryParameters3D.new()
		query.shape = arch
		query.collision_mask = 0xFFF & ~6   # (everything but players and the AI)
		query.transform = ladder.global_transform * Transform3D(Basis.IDENTITY,
			Vector3(x, ladder.height + 0.06 + arch.size.y * 0.5, (Ladder.RUNG_OUT - Ladder.HOOK_IN) * 0.5))
		if not space.intersect_shape(query, 1).is_empty():
			print("    something is in the way of the hook at %s" % foot)
			return false
	return true
