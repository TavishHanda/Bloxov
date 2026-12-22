class_name FallenBody
extends Node3D
## An AI's body falling down (0.40.94, owner: "enemies fall down too"; it burst into cubes the moment it died): its
## model, going limp where it stood (BodyPose's falls), until what it leaves behind (GearPile, or a scav's backpack) takes
## its place. Looks only: what it leaves is there to loot from the moment it dies, and the game server has none.

const FALL_TIME := 0.85
## It lies there this long before it's swapped, and goes by itself when nothing took its place by then (s).
const LIES := 0.35
const LONGEST := 3.0
const GROUP := &"fallen_bodies"

var _pose: BodyPose
var _tilt := Quaternion.IDENTITY
var _time := 0.0


## Takes `scav`'s model as it dies. Null where nobody sees it.
static func take(scav: Scav) -> FallenBody:
	if scav.get_tree().current_scene == null or not scav.body_pose.ok():
		return null
	var body := FallenBody.new()
	body.add_to_group(GROUP)
	scav.get_parent().add_child(body)
	body.global_transform = Transform3D(Basis(Vector3.UP, scav.global_rotation.y), scav.global_position)
	for mesh: GeometryInstance3D in scav.model.find_children("*", "GeometryInstance3D", true, false):
		mesh.material_overlay = null   # (white from the last hit)
	scav.model.reparent(body)
	scav.model.rotation = Vector3.ZERO
	body._pose = scav.body_pose
	var tilt := Hitbox.ground_tilt(body.get_world_3d().direct_space_state,
		[body.global_position, body.global_rotation.y, 0.0, 0.0, Hitbox.FLAG_PRONE])
	body._tilt = tilt.get_rotation_quaternion()
	body._pose.speed = 0.0
	body._pose.turn = 0.0
	body._pose.act = ""
	return body


func _process(delta: float) -> void:
	_time += delta
	if _time > LONGEST:   # (it left nothing)
		Effects.puff(get_tree().current_scene, global_position + Vector3.UP * 0.15)
		clear_away()
		return
	if _pose.dead < 1.0:
		_pose.dead = minf(_pose.dead + delta / FALL_TIME, 1.0)
		_pose.update(delta)
		_pose.model.basis = Basis(Quaternion.IDENTITY.slerp(_tilt, smoothstep(0.4, 0.9, _pose.dead)))


func is_dying() -> bool:
	return true


func has_fallen() -> bool:
	return _time >= FALL_TIME + LIES


func clear_away() -> void:
	queue_free()


## Hides `look` (what somebody left on the ground, part of `bag`) until the body it's from has fallen, then swaps them.
static func swap(bag: Node3D, look: Node3D) -> void:
	look.visible = false
	var waiting := Swap.new()
	waiting.bag = bag
	waiting.look = look
	look.add_child(waiting)   # (not to the bag: it takes no children while it's getting ready itself)


## Waits in the bag for the body to have fallen. (A node, not an `await`: it goes when the bag does.)
class Swap extends Node:
	var bag: Node3D
	var look: Node3D
	var _fallen: Node
	var _looked := false
	var _waited := 0.0

	## (the first physics frame: where the bag lies is set once it's in the tree)
	func _physics_process(delta: float) -> void:
		if not _looked:
			_looked = true
			var nearest := 1.5
			for other: Node3D in RaidScope.nodes(bag, &"remote_players") + RaidScope.nodes(bag, GROUP):
				if other.has_method("clear_away") and other.is_dying() and not other.has_meta("left") \
						and other.global_position.distance_to(bag.global_position) < nearest:
					nearest = other.global_position.distance_to(bag.global_position)
					_fallen = other
			if _fallen != null:
				_fallen.set_meta("left", true)   # (two dying side by side: a body each)
		_waited += delta
		if is_instance_valid(_fallen):
			if not _fallen.has_fallen() and _waited < LONGEST:
				return
			_fallen.clear_away()
			Effects.puff(get_tree().current_scene, bag.global_position + Vector3.UP * 0.15)
		look.visible = true
		queue_free()
