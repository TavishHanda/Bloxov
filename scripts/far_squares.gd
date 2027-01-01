class_name FarSquares
## Frontlines seen from far off (0.43.0): everything standing in one SIDE square of the map (buildings' far meshes, walls,
## rubble, cars) is drawn as one joined mesh once the square's middle is BEGIN metres away, instead of a few hundred pieces.
## Baked by tools/far_squares.gd into assets/models/far/squares/; looks only, skipped on servers. The pieces themselves are
## hidden exactly while their square's mesh shows (visibility_parent).

const DIR := "res://assets/models/far/squares/"   # (only raids load it: the web gets it with the late packs)
const FILE := DIR + "frontlines.res"
const SIDE := 43.75
const HALF := 175.0
const LAST := 7
const BEGIN := 100.0
## Four squares as one, lighter still, once the nearest of it is as deep in the haze as anything gets.
const BLOCK_BEGIN := 165.0
## Closer on lower graphics (LOW, MEDIUM, HIGH), as buildings switch.
const LOWER := [0.8, 0.9, 1.0]
const GROUP := &"far_squares"
## Pieces bigger than this stay as they are (the hills round the map).
const TOO_BIG := 130.0


## The pieces that go into the squares, by square: {Vector2i: [MeshInstance3D, ...]}.
static func members(raid: Node) -> Dictionary:
	var out := {}
	var models := raid.get_node_or_null("Level/Models")
	if models == null:
		return out
	for node in models.find_children("*", "MeshInstance3D", true, false):
		var piece := node as MeshInstance3D
		if piece.mesh == null or not piece.visible:
			continue
		var building := not (models.get_node("Cars").is_ancestor_of(piece) or models.get_node("Outdoor").is_ancestor_of(piece))
		if building and piece.name != &"Far":
			continue
		if String(piece.name).begins_with("Small_"):   # (gone by 80 m anyway)
			continue
		var box := piece.global_transform * piece.get_aabb()
		if maxf(box.size.x, box.size.z) > TOO_BIG:
			continue
		var c := box.get_center()
		var key := Vector2i(clampi(floori((c.x + HALF) / SIDE), 0, LAST), clampi(floori((c.z + HALF) / SIDE), 0, LAST))
		out.get_or_add(key, []).append(piece)
	return out


static func attach(raid: Node) -> void:
	if DisplayServer.get_name() == "headless" or not ResourceLoader.exists(FILE):
		return
	var file := load(FILE)
	var level := raid.get_node("Level")
	var blocks := {}
	var made: Dictionary = file.get_meta(&"blocks")
	for key: Vector2i in made:
		blocks[key] = _show(level, "Block_%d_%d" % [key.x, key.y], made[key], BLOCK_BEGIN)
	var by := members(raid)
	made = file.get_meta(&"squares")
	for key: Vector2i in by:
		if not made.has(key):
			continue
		var square := _show(level, "Square_%d_%d" % [key.x, key.y], made[key], BEGIN)
		if blocks.has(key / 2):
			square.visibility_parent = square.get_path_to(blocks[key / 2])
		for piece: MeshInstance3D in by[key]:
			piece.visibility_parent = piece.get_path_to(square)


static func _show(level: Node, title: String, mesh: Mesh, begin: float) -> MeshInstance3D:
	var out := MeshInstance3D.new()
	out.name = title
	out.mesh = mesh
	out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	out.set_meta(&"begin", begin)
	out.visibility_range_begin = begin * LOWER[GameSettings.graphics]
	out.add_to_group(GROUP)
	level.add_child(out)
	return out


## After the graphics setting changes (FarView.refresh).
static func refresh(tree: SceneTree) -> void:
	for piece: GeometryInstance3D in tree.get_nodes_in_group(GROUP):
		piece.visibility_range_begin = float(piece.get_meta(&"begin")) * LOWER[GameSettings.graphics]
