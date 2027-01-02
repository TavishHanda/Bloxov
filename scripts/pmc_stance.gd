class_name PmcStance
extends Scav
## How the AI PMCs hold themselves in a fight, like players do (0.43.6, owner 2026-12-27: "Do the AI like lean, crouch,
## prone ... that type of behavior needs to be done"). Looks and hitboxes go together: what you see is what you can hit.
## - Lean: peeking at a corner they stop at its edge and lean round it with a player's lean, if that's enough to see
##   you; and whenever they only see you past an edge, they lean that way.
## - Crouch: now and then they shoot from a knee from KNEE_FAR m on, and go low for the last steps up to where they think
##   you are. (Behind low cover and after a hit they knelt already.)
## - Prone: far off, out in the open on flat ground with room for it, they sometimes lie down to shoot.
## Eyes and gun go down and sideways with the body, so they only see and shoot what someone in that pose could. No other
## numbers change. Doors they open by walking up to them (Door.ai_near).
## PmcFight (pmc_fight.gd) builds on this; scavs, Raiders and bosses never use it (their behaviour is locked).

const KNEE_FAR := 12.0
const KNEE_TIME := Vector2(1.0, 2.2)
const PRONE_FAR := 35.0
const PRONE_TIME := Vector2(3.0, 6.0)
## Someone this close, and it's back on its feet.
const PRONE_UP_NEAR := 25.0
## Every STANCE_GAP s of standing and shooting it may change how it stands: these shares of the time.
const STANCE_GAP := Vector2(2.5, 5.0)
const KNEE_CHANCE := 0.35
const PRONE_CHANCE := 0.3
const SNEAK_LOW_CHANCE := 0.6
## Its eyes when lying down, and how far they come down for it; a lean moves them this far sideways (as a player's head).
const PRONE_EYE := 0.45
const LEAN_EYE := 0.35
## Flat enough, and clear all round, to lie down: this far out.
const LIE_ROOM := 1.3
const LIE_BUMP := 0.15
## Leaned out and nobody there: it steps out after this long.
const LEAN_WAIT := 0.8
## Net flags (two free bits of the AI's flags, scav.gd net_capture): 1 leaning right, 2 left, 3 lying down.
const NET_STANCE := 14

enum Stance { UP, KNEE, PRONE }
var stance := Stance.UP
var _stance_left := 0.0
var _stance_wait := randf_range(0.3, 1.5)
## Which way it leans (1 right, -1 left, 0 not), for how long still, and whether it's the lean it peeks with.
var _lean := 0.0
var _lean_left := 0.0
var _peek_lean := 0.0
var _lean_blind := 0.0
var _no_lean_left := 0.0
var _lean_check_left := 0.0
var _sneaks_low := false
var _was_sneaking := false
## How far into it the body is: 0 to 1, and -1 to 1.
var _prone_amount := 0.0
var _lean_amount := 0.0
var _boxes_for := Vector3.ZERO
## Its lying hitboxes, fitted to its model (as `_kneel`).
static var _prone_parts := {}
var _lying: Array = []


func _ready() -> void:
	super()
	if not _kneel.is_empty():
		var grow := model.scale.y
		var key := "%s %.3f" % [model.scene_file_path, grow]
		if not _prone_parts.has(key):
			var parts := []
			for part: Array in body_pose.measure({"prone": 1.0}):
				parts.append([model.position + part[0] * grow, part[1] * grow, part[2], part[3]])
			_prone_parts[key] = parts
		_lying = _prone_parts[key]


func _physics_process(delta: float) -> void:
	if not puppet and state != State.DEAD:
		_lean_left -= delta
		_no_lean_left -= delta
		if _cover_phase != Cover.PEEKING or state != State.ENGAGE:
			_peek_lean = 0.0
			_lean_blind = 0.0
		if _lean_left <= 0.0 and _peek_lean == 0.0:
			_lean = 0.0
		_tick_stance(delta)
	super(delta)


# --- Crouch and prone ---

func _tick_stance(delta: float) -> void:
	_stance_left -= delta
	var dist := _flat(_target.global_position - global_position).length() if is_instance_valid(_target) else INF
	if stance != Stance.UP:
		if (_stance_left <= 0.0 or not _stands_shooting() or _unseen_time > 0.6 or _dodge_left > 0.0
				or (stance == Stance.PRONE and dist < PRONE_UP_NEAR)):
			_stand_up()
	elif _stands_shooting() and _can_see:
		_stance_wait -= delta
		if _stance_wait <= 0.0:
			_stance_wait = randf_range(STANCE_GAP.x, STANCE_GAP.y)
			_pick_stance(dist)
	var sneaking := _sneaking() and not on_stairs()
	if sneaking and not _was_sneaking:
		_sneaks_low = randf() < SNEAK_LOW_CHANCE
	_was_sneaking = sneaking


## Trading shots where it is: nothing to run to or from.
func _stands_shooting() -> bool:
	return (state == State.ENGAGE and _cover_phase == Cover.NONE and tactic == Tactic.STAND and _reposition_to == Vector3.INF
		and is_on_floor() and not on_stairs() and _windup_left <= 0.0)


func _pick_stance(dist: float) -> void:
	if dist >= PRONE_FAR and randf() < PRONE_CHANCE and _room_to_lie() and _clear_to_target(Vector3(0, PRONE_EYE, 0), true):
		stance = Stance.PRONE
		_stance_left = randf_range(PRONE_TIME.x, PRONE_TIME.y)
	elif dist >= KNEE_FAR and randf() < KNEE_CHANCE and _knee_is_fair():
		stance = Stance.KNEE
		_stance_left = randf_range(KNEE_TIME.x, KNEE_TIME.y)


func _stand_up() -> void:
	stance = Stance.UP
	_stance_wait = randf_range(STANCE_GAP.x, STANCE_GAP.y)


## Flat ground with nothing in the way all round (it turns on the spot while it lies there).
func _room_to_lie() -> bool:
	var space := get_world_3d().direct_space_state
	var mid := global_position + Vector3(0, 0.35, 0)
	for i in 8:
		var at := mid + Vector3(LIE_ROOM, 0, 0).rotated(Vector3.UP, i * TAU / 8.0)
		if not space.intersect_ray(PhysicsRayQueryParameters3D.create(mid, at, collision_mask, [get_rid()])).is_empty():
			return false
		var ground := space.intersect_ray(PhysicsRayQueryParameters3D.create(at, at - Vector3(0, 0.7, 0), 1, [get_rid()]))
		if ground.is_empty() or absf((ground.position as Vector3).y - global_position.y) > LIE_BUMP:
			return false
	return not BoxMap.is_wading(self)


func _wants_low() -> bool:
	return stance == Stance.KNEE or (_sneaks_low and _was_sneaking)


func _answering(delta: float, desired: Vector3) -> Vector3:
	desired = super(delta, desired)
	return Vector3.ZERO if stance != Stance.UP or _prone_amount > 0.3 else desired


## How far its eyes and gun have come down.
func _stance_drop() -> Vector3:
	return super().lerp(Vector3(0, 1.65 - PRONE_EYE, 0), _prone_amount)


# --- Seeing and leaning ---

## (`low`: exactly from there, whatever it's doing now.)
func _clear_to_target(from: Vector3, low := false) -> bool:
	if not low and (stance != Stance.UP or _wants_low()):
		from -= _stance_drop()
	return super(from)


func _has_line_of_sight() -> bool:
	if _peek_lean != 0.0 and _target != null and absf(_lean_amount) > 0.7:
		_eye_from = _leaned_eye(_peek_lean, _target.global_position)
		if _clear_to_target(_eye_from):
			return true
	if not super():
		return false
	if state == State.ENGAGE and _peek_lean == 0.0 and stance != Stance.PRONE:
		var right := _flat(_target.global_position - global_position).normalized().cross(Vector3.UP)
		var side := _eye_from.dot(right)
		if absf(side) > 0.1:   # (it only sees them past an edge)
			_lean = signf(side)
			_lean_left = 0.4
	return true


func _leaned_eye(side: float, at: Vector3) -> Vector3:
	return _flat(at - global_position).normalized().cross(Vector3.UP) * side * LEAN_EYE + Vector3(0, 1.62, 0)


## On its way out to peek: leaning is enough from here, so it stops at the corner and does that.
func _update_peek(delta: float, sees: bool, to_target: Vector3, dist: float) -> Vector3:
	if sees:
		_lean_blind = 0.0
		return super(delta, sees, to_target, dist)
	if _peek_lean != 0.0:
		_lean_blind += delta
		if _lean_blind < LEAN_WAIT:
			_face(_flat(_last_seen - global_position), delta)
			_hold_fire()
			return Vector3.ZERO
		_peek_lean = 0.0
		_no_lean_left = 2.0
	_lean_check_left -= delta
	if _lean_check_left <= 0.0 and _no_lean_left <= 0.0:
		_lean_check_left = 0.1
		var side := _lean_side()
		if side != 0.0:
			_peek_lean = side
			_lean = side
			_lean_blind = 0.0
			_face(_flat(_last_seen - global_position), delta)
			_hold_fire()
			return Vector3.ZERO
	return super(delta, sees, to_target, dist)


## The side it would see where you were from by leaning out, when it can't standing straight; 0 if neither.
func _lean_side() -> float:
	var space := get_world_3d().direct_space_state
	var there := _last_seen + Vector3(0, 1.5, 0)
	var eye := global_position + Vector3(0, 1.62, 0)
	var clear := func(a: Vector3, b: Vector3) -> bool:
		return space.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, 1 | Door.LAYER, [get_rid()])).is_empty()
	if clear.call(eye, there):
		return 0.0
	for side: float in [1.0, -1.0]:
		var out := global_position + _leaned_eye(side, _last_seen)
		# (A head's width more, so the lean never puts its head into the wall.)
		if clear.call(eye, out + (out - eye).normalized() * 0.3) and clear.call(out, there):
			return side
	return 0.0


# --- The body (everyone's copy) ---

func _stance_flags() -> int:
	if stance == Stance.PRONE:
		return 3 << NET_STANCE
	return (1 if _lean > 0.0 else (2 if _lean < 0.0 else 0)) << NET_STANCE


func _process(delta: float) -> void:
	if state != State.DEAD and body_pose != null:
		body_pose.prone = _prone_amount
	super(delta)
	if state != State.DEAD and not _unseen and not _pose_waiting:
		model.rotation.z -= _lean_amount * Hitbox.LEAN_ANGLE   # (set afresh each frame by the line above)


func _update_crouch(delta: float) -> void:
	super(delta)
	var shown := _net_flags >> NET_STANCE & 3 if puppet else _stance_flags() >> NET_STANCE
	_prone_amount = move_toward(_prone_amount, 1.0 if shown == 3 else 0.0, delta * 3.0)
	_lean_amount = move_toward(_lean_amount, 1.0 if shown == 1 else (-1.0 if shown == 2 else 0.0), delta * 6.0)
	_fit_boxes()


## The hitboxes follow: lying ones from halfway down, and tipped with the lean like a player's (Hitbox.parts).
func _fit_boxes() -> void:
	if _kneel.is_empty() or _lying.is_empty():
		return
	var now := Vector3(1.0 if _prone_amount >= 0.5 else 0.0, snappedf(_lean_amount, 0.1), 1.0 if _crouch_amount >= 0.5 else 0.0)
	if now == _boxes_for:
		return
	_boxes_for = now
	var tip := Transform3D(Hitbox.lean_basis(now.y), Vector3.ZERO)
	var shapes: Array[CollisionShape3D] = [$HeadShape, $BodyShape, _legs_shape]
	var fitted: Array = _lying if now.x > 0.0 else (_kneel if now.z > 0.0 else [])
	for i in shapes.size():
		var shape := shapes[i]
		if fitted.is_empty():
			shape.transform = tip * (_shape_rest[i][0] as Transform3D)
			(shape.shape as BoxShape3D).size = _shape_rest[i][1]
			shape.disabled = shape == _legs_shape
		else:
			var part: Array = fitted[i]
			shape.transform = tip * Transform3D(Basis(Vector3.RIGHT, part[3]), part[0])
			(shape.shape as BoxShape3D).size = part[1]
			shape.disabled = false
