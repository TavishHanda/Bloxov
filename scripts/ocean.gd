class_name Ocean
extends MeshInstance3D
## Riptide's open sea (Tavish, 2026-12-29: "make the water in Riptide look more like an ocean ... the void on like the end
## of the map should be extended into more water"): one mesh of water with waves (assets/shaders/ocean.gdshader), fine near
## the port and coarser out to the horizon on every side, left open where the land and the ship stand, and the line of
## buoys where you can swim no further. Looks only: the water you swim in is SwimZone boxes, and what stops you at the
## buoys is the map's bar_boxes. Never made on the server.

## The map runs from -map_half to map_half; the land is all of it west of `quay`; the ship's hull is open (metres).
@export var map_half := 180.0
@export var quay := -30.0
@export var ship := Rect2(29.7, -104.3, 36.6, 214.6)

const NEAR_CELL := 12.0     # metres between the mesh's points inside the map
const GROW := 1.6          # each step out from there is this much longer
const REACH := 3600.0       # how far out the water goes (the camera sees 4000)
const FLOAT_GAP := 2.5      # metres between the line's small floats; every 6th is a buoy
const BUOYS := preload("res://assets/materials/ocean_buoys.tres")


func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		return
	mesh = water_mesh()
	_add_buoys()


## Where the mesh's lines run along one axis: every NEAR_CELL or less between `marks` (sorted; the coast and the hull lie
## on them), then further and further apart out to REACH.
static func lines(marks: Array[float]) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var step := NEAR_CELL
	var at := marks[-1]
	while at < REACH:
		step *= GROW
		at = minf(at + step, REACH)
		out.append(at)
	var far := out.duplicate()
	far.reverse()
	out = PackedFloat32Array()
	for v in far:
		out.append(-v)   # (the map is the same size both ways from its middle)
	for i in marks.size() - 1:
		var parts := ceili((marks[i + 1] - marks[i]) / NEAR_CELL - 0.01)
		for k in parts:
			out.append(lerpf(marks[i], marks[i + 1], float(k) / parts))
	out.append(marks[-1])
	far.reverse()
	out.append_array(far)
	return out


## Nothing is drawn at (x, z): the land and the ship's hull.
func is_dry(x: float, z: float) -> bool:
	return (absf(x) < map_half and absf(z) < map_half and x < quay) or ship.has_point(Vector2(x, z))


func water_mesh() -> ArrayMesh:
	var xs := lines([-map_half, quay, ship.position.x, ship.end.x, map_half])
	var zs := lines([-map_half, ship.position.y, ship.end.y, map_half])
	var points := PackedVector3Array()
	for z in zs:
		for x in xs:
			points.append(Vector3(x, 0.0, z))
	var corners := PackedInt32Array()
	for j in zs.size() - 1:
		for i in xs.size() - 1:
			if is_dry((xs[i] + xs[i + 1]) * 0.5, (zs[j] + zs[j + 1]) * 0.5):
				continue
			var a := j * xs.size() + i
			corners.append_array([a, a + 1, a + xs.size() + 1, a, a + xs.size() + 1, a + xs.size()])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_INDEX] = corners
	var water := ArrayMesh.new()
	water.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	water.custom_aabb = AABB(Vector3(-REACH, -3, -REACH), Vector3(REACH * 2, 6, REACH * 2))   # (the waves reach out of it)
	return water


## The line you can't swim past: a rope of small floats, a tall buoy every 15 m, one draw call.
func _add_buoys() -> void:
	var edge := map_half - 0.3
	var corners: Array[Vector2] = [Vector2(quay, -edge), Vector2(edge, -edge), Vector2(edge, edge), Vector2(quay, edge)]
	var orange := Color(0.86, 0.33, 0.10).srgb_to_linear()
	var white := Color(0.86, 0.87, 0.85).srgb_to_linear()
	var dark := Color(0.16, 0.17, 0.19).srgb_to_linear()
	var boxes: Array = []   # [where, size, colour]
	var n := 0
	for side in 3:
		var from := corners[side]
		var length := from.distance_to(corners[side + 1])
		var along := (corners[side + 1] - from) / length
		for k in int(length / FLOAT_GAP):
			var p := from + along * (k + 0.5) * FLOAT_GAP
			if n % 6 == 0:
				boxes.append([Vector3(p.x, 0.15, p.y), Vector3(1.3, 0.9, 1.3), orange])
				boxes.append([Vector3(p.x, 0.95, p.y), Vector3(0.8, 0.7, 0.8), white])
				boxes.append([Vector3(p.x, 1.55, p.y), Vector3(0.5, 0.5, 0.5), orange])
				boxes.append([Vector3(p.x, 2.0, p.y), Vector3(0.12, 0.4, 0.12), dark])
			else:
				boxes.append([Vector3(p.x, 0.02, p.y), Vector3(0.38, 0.38, 0.38), orange if n % 2 == 0 else white])
			n += 1
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_colors = true
	many.mesh = BoxMesh.new()
	many.instance_count = boxes.size()
	for i in boxes.size():
		many.set_instance_transform(i, Transform3D(Basis.from_scale(boxes[i][1]), boxes[i][0]))
		many.set_instance_color(i, boxes[i][2])
	var line := MultiMeshInstance3D.new()
	line.name = "Buoys"
	line.multimesh = many
	line.material_override = BUOYS
	line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	line.extra_cull_margin = 2.0
	add_child(line)
