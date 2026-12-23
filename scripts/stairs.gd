class_name Stairs
extends RefCounted
## Where a map's ways up and down are (0.41.17, owner: "Stairways should be something that they go to just like move
## around the map ... make sure they don't chill near the stairway"): AI PMCs and the bosses' crews never pick a spot to
## stop at there (Scav._keeps_off_stairs). The map's `stairs` meta, written by its generator (Riptide so far; a map
## without it has none): "boxes" = stairwells and the step outside their doors (x0, y0, z0, x1, y1, z1 each), "ramps" =
## single flights (top x, y, z, foot x, y, z, width each).

## How far past either end of a flight, and to its sides, still counts as the stairs (m).
const END := 2.5
const SIDE := 0.8


## The stairs of the raid `node` is in ({} = the map has none noted).
static func of(node: Node) -> Dictionary:
	var raid := node.get_parent()
	while raid != null:
		if raid.has_meta("stairs"):
			return raid.get_meta("stairs")
		raid = raid.get_parent()
	return {}


## Whether `at` (someone's feet) is on or right by one of `stairs`.
static func covers(stairs: Dictionary, at: Vector3) -> bool:
	if stairs.is_empty():
		return false
	var boxes: PackedFloat32Array = stairs["boxes"]
	for i in range(0, boxes.size(), 6):
		if (at.x >= boxes[i] and at.x <= boxes[i + 3] and at.z >= boxes[i + 2] and at.z <= boxes[i + 5]
				and at.y >= boxes[i + 1] and at.y <= boxes[i + 4]):
			return true
	var ramps: PackedFloat32Array = stairs["ramps"]
	for i in range(0, ramps.size(), 7):
		var top := Vector2(ramps[i], ramps[i + 2])
		var run := Vector2(ramps[i + 3], ramps[i + 5]) - top
		var length := run.length()
		var off := Vector2(at.x, at.z) - top
		var along := off.dot(run) / length
		if along < -END or along > length + END or absf(off.cross(run)) / length > ramps[i + 6] * 0.5 + SIDE:
			continue
		if absf(at.y - lerpf(ramps[i + 1], ramps[i + 4], clampf(along / length, 0.0, 1.0))) < 1.5:
			return true
	return false
