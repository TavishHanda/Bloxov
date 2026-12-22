class_name FallenBody
extends Node3D
## An AI's body falling down (0.40.90, owner: "enemies fall down too"; it burst into cubes the moment it died): its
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
	if _time > LONGEST:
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
	await bag.get_tree().physics_frame   # (where it lies is set once it's in the tree)
	if not bag.is_inside_tree():
		return
	var fallen: Node = null
	for other: Node3D in RaidScope.nodes(bag, &"remote_players") + RaidScope.nodes(bag, GROUP):
		if other.has_method("clear_away") and other.is_dying() and not other.has_meta("left") \
				and other.global_position.distance_to(bag.global_position) < 1.5:
			fallen = other
	if fallen != null:
		fallen.set_meta("left", true)   # (two dying side by side: a body each)
	var waited := 0.0
	while is_instance_valid(fallen) and not fallen.has_fallen() and waited < LONGEST:
		await bag.get_tree().process_frame
		if not is_instance_valid(bag) or not bag.is_inside_tree():
			return
		waited += bag.get_process_delta_time()
	if is_instance_valid(fallen):
		fallen.clear_away()
		Effects.puff(bag.get_tree().current_scene, bag.global_position + Vector3.UP * 0.15)
	look.visible = true
