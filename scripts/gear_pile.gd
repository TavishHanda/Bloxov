class_name GearPile
extends Node3D
## The gear pile a dead PMC, raider, guard or boss leaves on the ground (LootContainer.GEAR_PILES): its model, and how it
## lies: along the slope or the stairs under it, turned so neither end is in a wall. Looks only, every screen for itself;
## the box you search moves with it. Models: art_source/scripts/make_gear_pile.py.

const LAYER_WORLD := 1
const LAYER_PROPS := 512
## Half the pile's length, and how far from its middle its weight rests.
const HALF := 0.85
const REST := 0.62
const MAX_DROP := 3.0
const MAX_TILT := 42.0
## Longest wait for the dead player's body it stands in for to finish falling (s).
const FALL_WAIT := 1.2

## The models, kept once loaded (a raid loads them as it starts, so the first death doesn't stop the game to).
static var _scenes := {}

var _model: Node3D


## A pile's model, its colours on.
static func build(look: String) -> Node3D:
	if not _scenes.has(look):
		_scenes[look] = load("res://assets/models/loot/%s.glb" % look)
	var built: Node3D = (_scenes[look] as PackedScene).instantiate()
	for mesh: MeshInstance3D in built.find_children("*", "MeshInstance3D", true, false):
		for i in mesh.mesh.get_surface_count():
			(mesh.mesh.surface_get_material(i) as BaseMaterial3D).vertex_color_use_as_albedo = true   # (each part's colour; the texture is only its speckle)
	PixelModel.make_crisp(built)
	return built


func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		return
	_model = build(String(get_parent().get_meta("gear_pile", "gear_pile")))
	_model.name = "Model"
	add_child(_model)
	_settle()


func _settle() -> void:
	_model.visible = false
	await get_tree().physics_frame   # (where it lies and its turn are set once it's in the tree)
	if not is_inside_tree():
		return
	lie_down()
	# A dead player (0.23) lies there themselves: they fall first, then the bag takes their place.
	var fallen: Node = null
	for other in RaidScope.nodes(self, &"remote_players"):
		if other.has_method("clear_away") and other.is_dying() and other.global_position.distance_to(get_parent().global_position) < 1.5:
			fallen = other
	var waited := 0.0
	while is_instance_valid(fallen) and not fallen.has_fallen() and waited < FALL_WAIT:
		await get_tree().process_frame
		if not is_inside_tree():
			return
		waited += get_process_delta_time()
	if is_instance_valid(fallen):
		fallen.clear_away()
	_model.visible = true


## Turns the bag to where it lies best near its own turn, and tips it to the ground there.
func lie_down() -> void:
	var bag := get_parent() as Node3D
	var best := Transform3D.IDENTITY
	var best_score := INF
	for k in 8:
		var turn := deg_to_rad(22.5) * float((k + 1) / 2) * (1.0 if k % 2 == 1 else -1.0)
		var tried := _lie(bag.global_transform, turn)
		var score: float = tried[1] + 0.02 * k
		if score < best_score:
			best_score = score
			best = tried[0]
		if tried[1] < 0.1:
			break
	transform = best
	var shape := bag.get_node_or_null("CollisionShape3D") as CollisionShape3D
	if shape != null:
		shape.transform = best * Transform3D(Basis.IDENTITY, Vector3(0, 0.16, 0))


## The bag turned `turn` more: [its place in the container's space, how badly it lies there (0 = flat and free)].
func _lie(at: Transform3D, turn: float) -> Array:
	var space := get_world_3d().direct_space_state
	var basis := at.basis * Basis(Vector3.UP, turn)
	var bad := 0.0
	var mid := at.origin + Vector3.UP * 0.35
	for side: float in [-1.0, 1.0]:
		if _hit(space, mid, mid + basis.x * HALF * side, LAYER_WORLD | LAYER_PROPS) != Vector3.INF:
			bad += 2.0
	var ground: Array[Vector3] = []
	for spot: Vector3 in [Vector3(-REST, 0, 0), Vector3(REST, 0, 0), Vector3(0, 0, -0.25), Vector3(0, 0, 0.25), Vector3.ZERO]:
		var from := at.origin + basis * spot + Vector3.UP * 0.7
		var hit := _hit(space, from, from + Vector3.DOWN * (0.7 + MAX_DROP), LAYER_WORLD)
		ground.append(hit)
	var middle := ground[4] if ground[4] != Vector3.INF else at.origin
	for i in 4:
		if ground[i] == Vector3.INF or absf(ground[i].y - middle.y) > 0.9:   # (over an edge: it lies on what's under its middle)
			ground[i] = Vector3(0, middle.y, 0)
			bad += 1.0
	var pitch := clampf(atan2(ground[1].y - ground[0].y, REST * 2.0), -deg_to_rad(MAX_TILT), deg_to_rad(MAX_TILT))
	var roll := clampf(atan2(ground[2].y - ground[3].y, 0.5), -deg_to_rad(MAX_TILT), deg_to_rad(MAX_TILT))
	var y := maxf((ground[0].y + ground[1].y) / 2.0, middle.y - 0.02)
	bad += absf(pitch) * 0.3 + absf(roll) * 0.5 + absf(y - (ground[0].y + ground[1].y) / 2.0) * 3.0
	var place := Transform3D(basis * Basis(Vector3.BACK, pitch) * Basis(Vector3.RIGHT, roll), Vector3(at.origin.x, y, at.origin.z))
	return [at.affine_inverse() * place, bad]


func _hit(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3, mask: int) -> Vector3:
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, mask))
	return hit.position if not hit.is_empty() else Vector3.INF
