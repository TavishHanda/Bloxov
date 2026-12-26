class_name TrainingYard
extends BoxMap
## The practice raid's yard (0.41.68, the tutorial for people new to games: see Training): one long lane fenced in with
## shipping containers, cut into places by walls with gates in them. A list of textured blocks: each is a solid box
## (BoxMap does the collision and the navigation) and is drawn with the buildings' own textures (assets/materials/
## kit_atlas.tres). It uses nothing the web build downloads later (split_pck.LATE), so a new player never waits for it.
## You start at START_Z and walk toward -z. Training drives the gates.

const KIT := preload("res://assets/materials/kit_atlas.tres")
## Metres one kit texture covers.
const TILE := 4.0
## Which cell of the kit atlas each texture is (art_source/textures/kit_atlas.json, new ones only go on the end; counted from the top left, row by row, 16 a row).
const T := {
	"conc": 159, "dirt": 145, "cont_r": 150, "cont_g": 151, "cont_b": 152, "hazard": 161, "redwhite": 160,
	"steel": 236, "steel_dk": 196, "planks": 141, "planks_lt": 142, "sandbag": 156, "hesco": 154, "canvas": 167, "crate": 229,
	"crate_dk": 230, "yellow": 207, "drum_o": 163, "drum_b": 162, "cinder": 155,
}
const HALF := 6.0          # the lane is this wide either side of the middle
const START_Z := 56.0
const END_Z := -58.0
const GATE_WIDTH := 3.0
const GATE_HEIGHT := 2.7
## The walls across the lane, each with a gate in the middle (their z), in order.
const GATES := {"start": 47.0, "loot": 14.0, "range": -14.0, "fight": -40.0}
const LOW_WALL_Z := 29.0
const CRAWL_Z := 22.5
const CRATE_AT := Vector3(0, 0, 17.6)
const COUNTER_Z := 9.0
const TARGETS: Array[Vector3] = [Vector3(-3.4, 0, -3.0), Vector3(0, 0, -6.0), Vector3(3.4, 0, -9.5)]
const ENEMY_AT := Vector3(1.2, 0.1, -35.0)
const EXTRACT_AT := Vector3(0, 0, -51.0)
## The two boards you look at first.
const LOOK_AT: Array[Vector3] = [Vector3(-5.2, 1.7, 52.5), Vector3(5.2, 1.7, 52.5)]

## The blocks to draw: [centre, size, texture, yaw in degrees].
var _drawn: Array = []


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	_lay_out()
	super._ready()
	if DisplayServer.get_name() == "headless":
		return
	var look := MeshInstance3D.new()
	look.name = "Look"
	look.mesh = mesh_of(_drawn)
	add_child(look)
	_signs()


## A block. `solid`: it stops people and bullets (else it's only drawn).
func _block(at: Vector3, size: Vector3, texture: String, yaw := 0.0, solid := true) -> void:
	_drawn.append([at, size, texture, yaw])
	if solid:
		boxes.append_array(PackedFloat32Array([at.x, at.y, at.z, size.x, size.y, size.z, yaw, 0, 0, 2]))


func _lay_out() -> void:
	boxes = PackedFloat32Array()
	colors = PackedColorArray([Color(0.6, 0.6, 0.58)])
	colour_names = PackedStringArray(["concrete"])
	var middle := (START_Z + END_Z) / 2.0
	var length := START_Z - END_Z + 12.0
	_block(Vector3(0, -0.5, middle), Vector3(70, 1.0, length + 50.0), "dirt")
	_block(Vector3(0, 0.0, middle), Vector3(4.0, 0.04, length - 8.0), "conc", 0.0, false)
	# Nobody climbs out: over the sides and the walls across, people are stopped (shots aren't).
	for side: float in [-1.0, 1.0]:
		_keep_in(Vector3(side * (HALF + 0.3), 7.0, middle), Vector3(0.4, 14.0, length + 4.0))
	for z_end: float in [START_Z + 3.2, END_Z + 0.1]:
		_keep_in(Vector3(0, 7.0, z_end), Vector3(HALF * 2.0, 14.0, 0.4))
	# The sides: containers end to end, here and there two high.
	var colours := ["cont_b", "cont_g", "cont_r", "cont_g", "cont_b", "cont_r", "cont_g"]
	var k := 0
	var z := START_Z + 5.0
	while z > END_Z - 6.0:
		for side: float in [-1.0, 1.0]:
			var i := k + (3 if side > 0.0 else 0)
			_container(Vector3(side * (HALF + 1.25), 0, z - 3.0), colours[i % 7], false)
			if i % 3 != 1:
				_container(Vector3(side * (HALF + 1.45), 2.6, z - 3.0), colours[(i + 2) % 7], false)
		k += 1
		z -= 6.1
	# The ends.
	for x: float in [-3.0, 3.0]:
		_container(Vector3(x, 0, START_Z + 4.2), "cont_g" if x < 0.0 else "cont_r", true)
		_container(Vector3(x, 2.6, START_Z + 4.4), "cont_b", true)
		_container(Vector3(x, 0, END_Z - 1.0), "cont_b" if x < 0.0 else "cont_g", true)
	_container(Vector3(0, 2.6, END_Z - 1.2), "cont_r", true)
	for gate: String in GATES:
		_cross_wall(GATES[gate])
	# Low wall to jump: sandbags right across.
	_block(Vector3(0, 0.45, LOW_WALL_Z), Vector3(HALF * 2.0, 0.9, 0.5), "sandbag")
	# The low gap to crouch through: a wall with a 1.4 m hole under a striped beam.
	for side: float in [-1.0, 1.0]:
		_block(Vector3(side * (HALF + 1.2) / 2.0, 1.3, CRAWL_Z), Vector3(HALF - 1.2, 2.6, 0.8), "cinder")
	_block(Vector3(0, 2.0, CRAWL_Z), Vector3(2.4, 1.2, 0.8), "hazard")
	# The loot corner: a canvas roof on posts over the crate, and boxes about.
	for x: float in [-2.6, 2.6]:
		for dz: float in [-1.7, 1.7]:
			_block(Vector3(x, 1.4, CRATE_AT.z + dz), Vector3(0.14, 2.8, 0.14), "planks")
	_block(Vector3(0, 2.86, CRATE_AT.z), Vector3(5.8, 0.12, 4.0), "canvas", 0.0, false)
	_stack(Vector3(-4.6, 0, 18.6), 20.0)
	_stack(Vector3(4.7, 0, 16.8), -12.0)
	# The range: a counter to stand at (walk round it on the right), a bank of dirt behind the targets.
	_block(Vector3(-1.6, 0.5, COUNTER_Z), Vector3(HALF * 2.0 - 3.2, 1.0, 0.7), "planks")
	_block(Vector3(-1.6, 1.03, COUNTER_Z), Vector3(HALF * 2.0 - 3.0, 0.07, 0.9), "planks_lt")
	for spot in TARGETS:
		_block(spot + Vector3(0, 0.06, 0), Vector3(1.6, 0.12, 1.0), "planks")
	for x: float in [-4.0, 4.0]:
		_block(Vector3(x, 0.7, GATES["range"] + 1.4), Vector3(4.0, 1.4, 1.2), "hesco")
	# The fight: cover to hide behind on both sides.
	_block(Vector3(-2.4, 0.65, -20.5), Vector3(3.4, 1.3, 0.7), "sandbag")
	_block(Vector3(3.0, 1.1, -22.5), Vector3(2.0, 2.2, 1.2), "hesco")
	_block(Vector3(-3.4, 1.1, -27.0), Vector3(2.4, 2.2, 1.2), "crate_dk")
	_block(Vector3(1.4, 0.55, -30.5), Vector3(2.8, 1.1, 0.7), "sandbag")
	_stack(Vector3(4.6, 0, -34.5), 8.0)
	_block(Vector3(-4.4, 0.45, -35.5), Vector3(0.6, 0.9, 0.6), "drum_o", 10.0)
	_block(Vector3(-3.7, 0.45, -36.0), Vector3(0.6, 0.9, 0.6), "drum_b", 30.0)
	# Round the start and the way out.
	_stack(Vector3(-4.5, 0, 57.4), 0.0)
	_block(Vector3(4.7, 0.45, 57.0), Vector3(0.6, 0.9, 0.6), "drum_b", 20.0)
	_block(Vector3(4.0, 0.45, 57.6), Vector3(0.6, 0.9, 0.6), "drum_o", 0.0)
	_stack(Vector3(4.6, 0, 40.0), 15.0)
	_stack(Vector3(-4.7, 0, 34.4), -8.0)
	_block(Vector3(-4.6, 0.5, -46.5), Vector3(1.8, 1.0, 1.4), "sandbag")
	_block(Vector3(4.6, 0.5, -46.5), Vector3(1.8, 1.0, 1.4), "sandbag")
	# Lamps on posts every so often, so the lane has something above it.
	for post: float in [44.0, 12.0, -16.5, -42.5]:
		for side: float in [-1.0, 1.0]:
			_block(Vector3(side * 5.7, 2.2, post), Vector3(0.16, 4.4, 0.16), "steel_dk")
			_block(Vector3(side * 5.35, 4.4, post), Vector3(0.9, 0.14, 0.3), "steel_dk", 0.0, false)
			_block(Vector3(side * 5.05, 4.28, post), Vector3(0.36, 0.1, 0.24), "yellow", 0.0, false)


## A shipping container (6 m long, along the lane or `across` it), with its corner posts and rails.
func _container(at: Vector3, texture: String, across: bool) -> void:
	var size := Vector3(6.0, 2.6, 2.5) if across else Vector3(2.5, 2.6, 6.0)
	_block(at + Vector3(0, 1.3, 0), size, texture)
	var half := size / 2.0 + Vector3(0.03, 0, 0.03)
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			_block(at + Vector3(x * (half.x - 0.08), 1.3, z * (half.z - 0.08)), Vector3(0.18, 2.62, 0.18), "steel_dk", 0.0, false)
	for y: float in [0.08, 2.52]:
		_block(at + Vector3(0, y, 0), size * Vector3(1, 0, 1) + Vector3(0.06, 0.18, 0.06), "steel_dk", 0.0, false)


## A wall across the lane with a gate's opening in the middle, framed in hazard stripes.
func _cross_wall(z: float) -> void:
	var open := GATE_WIDTH / 2.0
	for side: float in [-1.0, 1.0]:
		var width := HALF - open
		_block(Vector3(side * (open + width / 2.0), 1.5, z), Vector3(width, 3.0, 0.5), "cinder")
		_block(Vector3(side * (open + width / 2.0), 3.06, z), Vector3(width, 0.14, 0.62), "conc", 0.0, false)
		_block(Vector3(side * (open + 0.12), 1.6, z), Vector3(0.26, 3.2, 0.7), "yellow", 0.0, false)
	_keep_in(Vector3(0, 8.5, z), Vector3(HALF * 2.0, 11.0, 0.4))
	_block(Vector3(0, 3.15, z), Vector3(GATE_WIDTH + 0.5, 0.5, 0.7), "hazard")


func _keep_in(at: Vector3, size: Vector3) -> void:
	bar_boxes.append_array(PackedFloat32Array([at.x, at.y, at.z, size.x, size.y, size.z, 0]))


## Two wooden boxes, one on the other.
func _stack(at: Vector3, yaw: float) -> void:
	_block(at + Vector3(0, 0.5, 0), Vector3(1.1, 1.0, 1.1), "crate", yaw)
	_block(at + Vector3(0.05, 1.35, 0), Vector3(0.8, 0.7, 0.8), "crate_dk", yaw + 17.0)


## The boards on the walls that say what each place is for.
func _signs() -> void:
	for entry: Array in [["MOVE", 45.0, GATES["start"] + 0.27], ["LOOT", CRAWL_Z + 0.0, CRAWL_Z + 0.42], ["SHOOT", 12.0, GATES["loot"] + 0.27],
			["FIGHT", -14.0, GATES["range"] + 0.27], ["GET OUT", -40.0, GATES["fight"] + 0.27]]:
		var text := Label3D.new()
		text.text = entry[0]
		text.font = HudStyle.font(50)
		text.font_size = 50
		text.pixel_size = 0.018
		text.modulate = HudStyle.INK
		text.outline_modulate = HudStyle.DEEP
		text.outline_size = 14
		text.shaded = false
		text.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		text.position = Vector3(-3.75, 2.0, entry[2])
		add_child(text)


## One mesh of [centre, size, texture, yaw] blocks, in the kit's material. A block's texture is TILE metres wide,
## carries on across its faces, and gets darker toward its foot, like the buildings' baked light.
static func mesh_of(blocks: Array) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for block: Array in blocks:
		var size: Vector3 = block[1]
		var turn := Transform3D(Basis(Vector3.UP, deg_to_rad(block[3])), block[0])
		var cell: int = T[block[2]]
		tool.set_uv2(Vector2(cell % 16, cell / 16) / 8.0)
		for axis in 3:
			for way: float in [-1.0, 1.0]:
				var normal := Vector3.ZERO
				normal[axis] = way
				var u := Vector3.RIGHT if axis != 0 else Vector3.BACK
				var v := Vector3.UP if axis != 1 else Vector3.BACK
				var half := size / 2.0
				var corners: Array[Vector3] = []
				for uv: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
					corners.append(normal * half + u * half * uv.x + v * half * uv.y)
				var order := [0, 1, 2, 0, 2, 3]
				if u.cross(v).dot(normal) > 0.0:
					order = [0, 2, 1, 0, 3, 2]   # (Godot's fronts go clockwise)
				for i: int in order:
					var corner := corners[i]
					var foot := size.y > 0.5 and corner.y < 0.0
					var shade := 1.0 if axis == 1 else (0.62 if foot else 0.94)
					tool.set_color(Color(shade, shade, shade))
					tool.set_normal(turn.basis * normal)
					tool.set_uv(Vector2(corner.dot(u) + half.dot(u), half.dot(v) - corner.dot(v)) / TILE)
					tool.add_vertex(turn * corner)
	tool.set_material(KIT)
	return tool.commit()


## A gate for the wall at `z`: a steel shutter that sinks into the ground when `open_gate` is called.
static func make_gate(z: float) -> StaticBody3D:
	var gate := StaticBody3D.new()
	gate.position = Vector3(0, 0, z)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(GATE_WIDTH, GATE_HEIGHT + 0.3, 0.3)
	shape.shape = box
	shape.position.y = GATE_HEIGHT / 2.0
	gate.add_child(shape)
	if DisplayServer.get_name() != "headless":
		var parts := [[Vector3(0, GATE_HEIGHT / 2.0, 0), Vector3(GATE_WIDTH, GATE_HEIGHT + 0.3, 0.16), "steel", 0.0]]
		for y: float in [0.5, 1.1, 1.7, 2.3]:
			parts.append([Vector3(0, y, 0), Vector3(GATE_WIDTH, 0.1, 0.26), "steel_dk", 0.0])
		parts.append([Vector3(0, 1.4, 0), Vector3(GATE_WIDTH, 0.34, 0.22), "redwhite", 0.0])
		var look := MeshInstance3D.new()
		look.mesh = mesh_of(parts)
		gate.add_child(look)
	return gate


static func open_gate(gate: StaticBody3D) -> void:
	if gate.has_meta("open"):
		return
	gate.set_meta("open", true)
	var tween := gate.create_tween()
	tween.tween_property(gate, "position:y", -(GATE_HEIGHT + 0.4), 0.9).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)


## What the raid map (M) draws of it: the containers and walls.
static func minimap() -> Dictionary:
	var off := 62.0
	var walls := PackedFloat32Array([off - 8.5, 0, off - 6.0, 124, off + 6.0, 0, off + 8.5, 124, off - 6.0, 120, off + 6.0, 124,
		off - 6.0, 0, off + 6.0, 3])
	for z: float in GATES.values():
		walls.append_array([off - 6.0, z + off - 0.5, off - 1.5, z + off + 0.5, off + 1.5, z + off - 0.5, off + 6.0, z + off + 0.5])
	return {"size": 124.0, "offset": -off, "buildings": walls,
		"yards": PackedFloat32Array([off - 6.0, 2.0, off + 6.0, 122.0]),
		"labels": [["START", off + 20.0, START_Z + off, 0], ["SHOOTING", off + 24.0, off, 0], ["ENEMY", off + 20.0, -28.0 + off, 0]]}
