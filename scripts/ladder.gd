@tool
class_name Ladder
extends Area3D
## A ladder (0.13.5, reworked 0.32.1): walk straight into it or press interact to climb on (at the top: interact, or
## walk off the edge over it), W climbs the way you look (down when looking down, else up; S the other way), sprint
## slides down, Space lets go. Players only for now (the AI don't use ladders); the climbing itself is in
## player_movement.gd, the hands in climb_hands.gd.
## The origin is the foot of the ladder; it leans on whatever is behind it (-Z), climbers are on its +Z side.

## How high it goes (to the floor it leads up to).
@export var height := 4.0:
	set(value):
		height = value
		if is_inside_tree():
			_build()
@export var width := 0.6
## What it's made of (0.43.0, owner: "make some ladders metal where it makes sense"): the wooden ones lean in barns,
## cabins and on the lake's jetties; steel goes up walls, roofs, the ship and the quay; pool steel is bright and clean.
enum Stuff { WOOD, STEEL, POOL }
@export var made_of := Stuff.WOOD:
	set(value):
		made_of = value
		if is_inside_tree():
			_build()
## Its rails go on up past the top, curve over and come down on the floor there, like a real roof ladder's (0.43.0,
## owner: "the J hook at the top where it makes sense, like to roofs"). Not where it comes up through a hatch. Metal
## only. Looks only: nothing to bump into and nothing that stops a shot, the same as the rest of the ladder.
@export var hooked := false:
	set(value):
		hooked = value
		if is_inside_tree():
			_build()
## How far under the ladder's top the floor is where the hook comes down (a lower edge, a gutter).
@export var hook_drop := 0.0

const GROUP := &"ladders"
## The rungs: the first this high off the foot, then one every RUNG_GAP m.
const FIRST_RUNG := 0.3
const RUNG_GAP := 0.35
## How far out from the ladder's foot line the rungs are (toward the climber).
const RUNG_OUT := 0.06

## The hook (m): how high it goes over the top (a real one goes 1.07), how far in over the floor it comes down, how far
## the corners are cut, and how far apart the rails spread up there, so you walk out between them.
const HOOK_UP := 1.05
const HOOK_IN := 0.6
const HOOK_BEND := 0.2
const HOOK_SPREAD := 0.84
const RAIL := 0.07
const RUNG := 0.05
## Strips of ladder_metal.png (art_source/scripts/make_ladder.py): 16 px wide, 64 px = 4 m long.
const STRIP_STEEL := 0
const STRIP_YELLOW := 1
const STRIP_POOL := 2
const STRIP_TREAD := 3

## [width, height, made_of, hooked, hook_drop] -> the ladder's mesh, and the materials they share (wood, metal).
static var _looks := {}
static var _material: StandardMaterial3D
static var _metal: StandardMaterial3D


func _ready() -> void:
	add_to_group(GROUP)
	collision_layer = 0
	collision_mask = 2   # players
	monitorable = false
	_build()
	if Engine.is_editor_hint():
		return
	body_entered.connect(func(body: Node) -> void:
		if body.has_method(&"ladder_entered"):
			body.ladder_entered(self))
	body_exited.connect(func(body: Node) -> void:
		if body.has_method(&"ladder_exited"):
			body.ladder_exited(self))


## Into the ladder (toward what it leans on), flat.
func into() -> Vector3:
	var dir := -global_basis.z
	dir.y = 0.0
	return dir.normalized()


func top_y() -> float:
	return global_position.y + height


func rung_count() -> int:
	return int(floor((height + 0.2 - FIRST_RUNG) / RUNG_GAP)) + 1


## How high rung `i` is (world).
func rung_y(i: int) -> float:
	return global_position.y + FIRST_RUNG + i * RUNG_GAP


## A point on rung `i`, `x` m to the side of the middle (world).
func rung_point(i: int, x: float) -> Vector3:
	return global_transform * Vector3(x, FIRST_RUNG + i * RUNG_GAP, RUNG_OUT)


func _build() -> void:
	for child in get_children():
		child.free()
	# Where you can grab it: the ladder's front, up to a meter past the top (to climb off onto the floor above).
	var shape := BoxShape3D.new()
	shape.size = Vector3(width + 0.3, height + 1.0, 0.8)
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.position = Vector3(0, (height + 1.0) * 0.5, 0.3)
	add_child(collider)
	# At the top (0.32.1): a meter in over the floor up there, so you needn't stand right on the edge to get on.
	var top := BoxShape3D.new()
	top.size = Vector3(width + 0.6, 1.4, 1.0)
	var top_collider := CollisionShape3D.new()
	top_collider.shape = top
	top_collider.position = Vector3(0, height + 0.5, -0.5)
	add_child(top_collider)
	if DisplayServer.get_name() == "headless" and not Engine.is_editor_hint():
		return
	var drawn := MeshInstance3D.new()
	drawn.name = "Look"
	drawn.mesh = _look()
	add_child(drawn)


## The whole ladder as one mesh, shared by every ladder of its size (0.41.14: every rung and side was drawn on its own,
## and Riptide's 53 ladders came to 4 in 10 of all its draw calls).
func _look() -> Mesh:
	var key := [width, height, made_of, hooked, hook_drop]
	if _looks.has(key):
		return _looks[key]
	if made_of != Stuff.WOOD:
		_looks[key] = _metal_look()
		return _looks[key]
	if _material == null:
		_material = StandardMaterial3D.new()
		_material.albedo_color = Color(0.42, 0.3, 0.2)
		_material.roughness = 1.0
	var tool := SurfaceTool.new()
	for side: float in [-1.0, 1.0]:
		_bar(tool, Vector3(side * width * 0.5, (height + 0.6) * 0.5, RUNG_OUT), Vector3(0.07, height + 0.6, 0.07))
	for i in rung_count():
		_bar(tool, Vector3(0, FIRST_RUNG + i * RUNG_GAP, RUNG_OUT), Vector3(width, 0.05, 0.05))
	tool.set_material(_material)
	_looks[key] = tool.commit()
	return _looks[key]


func _bar(tool: SurfaceTool, pos: Vector3, size: Vector3) -> void:
	var box := BoxMesh.new()
	box.size = size
	tool.append_from(box, 0, Transform3D(Basis.IDENTITY, pos))


## A metal ladder (0.43.0), one mesh with one material like the wooden one, whatever it's painted.
func _metal_look() -> Mesh:
	if _metal == null:
		_metal = StandardMaterial3D.new()
		_metal.albedo_texture = load("res://assets/textures/ladder_metal.png")
		_metal.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
		_metal.roughness = 1.0
	var pool := made_of == Stuff.POOL
	var strip := STRIP_POOL if pool else STRIP_STEEL
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side: float in [-1.0, 1.0]:
		var x := side * width * 0.5
		if not hooked:
			_rail(tool, [Vector3(x, 0, RUNG_OUT), Vector3(x, height + 0.6, RUNG_OUT)], strip)
			continue
		# Up to just over the floor as steel, then the hand rail: out a little, up, over and down onto the floor.
		var out := side * HOOK_SPREAD * 0.5
		var top := height + HOOK_UP
		_rail(tool, [Vector3(x, 0, RUNG_OUT), Vector3(x, height + 0.22, RUNG_OUT)], strip)
		var foot := Vector3(out, height - hook_drop, -HOOK_IN)
		_rail(tool, [Vector3(x, height + 0.22, RUNG_OUT), Vector3(out, height + 0.6, RUNG_OUT),
			Vector3(out, top - HOOK_BEND, RUNG_OUT), Vector3(out, top, RUNG_OUT - HOOK_BEND),
			Vector3(out, top, -HOOK_IN + HOOK_BEND), Vector3(out, top - HOOK_BEND, -HOOK_IN), foot],
			strip if pool else STRIP_YELLOW)
		# the plate it's bolted down with
		_beam(tool, foot, foot + Vector3(0, 0.025, 0), Vector3(0.08, 0, 0), Vector3(0, 0, 0.08), strip, 0.0)
	for i in rung_count():
		var at := Vector3(0, FIRST_RUNG + i * RUNG_GAP, RUNG_OUT)
		_rung(tool, at, STRIP_POOL if pool else STRIP_TREAD, i)
	tool.set_material(_metal)
	return tool.commit()


## A square rail through `points`, its corners cut flush.
func _rail(tool: SurfaceTool, points: Array, strip: int) -> void:
	var along := 0.0
	for i in points.size() - 1:
		var from: Vector3 = points[i]
		var to: Vector3 = points[i + 1]
		var dir := (to - from).normalized()
		# (its sides: across the ladder, and square to both)
		var across := (Vector3.RIGHT - dir * dir.x).normalized()
		var deep := dir.cross(across)
		var reach := dir * RAIL * 0.2   # (over the corner, so no gap shows on its outside)
		_beam(tool, from - (reach if i > 0 else Vector3.ZERO), to + (reach if i < points.size() - 2 else Vector3.ZERO),
			across * RAIL * 0.5, deep * RAIL * 0.5, strip, along)
		along += from.distance_to(to)


## A box from `a` to `b`, `x` and `z` its half sides, its long faces each a column of `strip` starting `along` m down it.
func _beam(tool: SurfaceTool, a: Vector3, b: Vector3, x: Vector3, z: Vector3, strip: int, along: float) -> void:
	var v0 := along / 4.0
	var v1 := v0 + a.distance_to(b) / 4.0
	var face := 0
	for n: Array in [[z, x], [-z, -x], [x, -z], [-x, z]]:
		var u := (strip * 16 + 2 + face * 4 + (1 if a.x > 0.0 else 0)) / 64.0
		_face(tool, a + n[0] - n[1], a + n[0] + n[1], b + n[0] + n[1], b + n[0] - n[1], n[0],
			Rect2(u, v0, 1.0 / 64.0, v1 - v0))
		face += 1
	var end := Rect2((strip * 16 + 2) / 64.0, v0, 1.0 / 64.0, 1.0 / 64.0)
	var up := (b - a).normalized()
	_face(tool, b - x + z, b + x + z, b + x - z, b - x - z, up, end)
	_face(tool, a - x - z, a + x - z, a + x + z, a - x + z, -up, end)


## A rung between the rails (its ends are inside them, so they aren't drawn).
func _rung(tool: SurfaceTool, at: Vector3, strip: int, i: int) -> void:
	var half := Vector3(width * 0.5, 0, 0)
	var y := Vector3(0, RUNG * 0.5, 0)
	var z := Vector3(0, 0, RUNG * 0.5)
	var face := 0
	for n: Array in [[z, y], [-z, -y], [y, -z], [-y, z]]:
		var v := ((i * 4 + face) % 64) / 64.0
		_face(tool, at - half + n[0] - n[1], at + half + n[0] - n[1], at + half + n[0] + n[1], at - half + n[0] + n[1], n[0],
			Rect2((strip * 16 + 0.5) / 64.0, v, 15.0 / 64.0, 1.0 / 64.0))
		face += 1


## One flat face, its corners in turn (a, b = across, d, c = the far side) seen from `normal`'s side.
func _face(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, normal: Vector3, uv: Rect2) -> void:
	var points := [a, b, c, d]
	var uvs := [uv.position, uv.position + Vector2(uv.size.x, 0), uv.end, uv.position + Vector2(0, uv.size.y)]
	var order := [0, 2, 1, 0, 3, 2] if (b - a).cross(c - a).dot(normal) > 0.0 else [0, 1, 2, 0, 2, 3]
	tool.set_normal(normal.normalized())
	for k: int in order:
		tool.set_uv(uvs[k])
		tool.add_vertex(points[k])
