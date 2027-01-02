extends "res://scripts/player_base.gd"
## How the player moves: crouch and prone, ladders, vaulting, lean, stamina, footsteps and noise, camera motion
## and recoil.

## Emitted for every sound the player makes that enemies can hear (footsteps, landing).
signal noise_made(pos: Vector3, radius: float)
## Energy drink (0.14.5): seconds left of its boost (stamina comes back twice as fast, sprinting uses half).
## Where in a step the foot lands: where the gun is lowest (the arms trail the head by ArmBob.LAG).
const FOOTFALL := PI / 2.0 + ArmBob.LAG
## Standing still, the stride waits this far (radians) short of a footfall.
const FIRST_STEP := 0.5
var drink_boost_left := 0.0

var _spawn_position: Vector3
var _trauma := 0.0
## Recoil that went into the view (x = pitch, y = yaw, radians) and hasn't been pulled down against yet.
## It returns after a burst, so if you compensated with the mouse the view doesn't dip below the target.
var _recoil_debt := Vector2.ZERO
var _recoil_return_wait := 0.0
var _sprint_fov := 0.0
var _lean_toggled := 0
var _landing_left := 0.0
var _was_on_floor := true
var _fall_speed := 0.0
## Where we last stood on the floor (0.30.4): fall damage is measured from here, not from `_fall_speed`. Jolt
## sometimes flings a body that's wedged between two solids at a huge speed for a frame; that isn't a fall.
var _last_floor_y := 0.0
## Where you are in your steps (radians, one step per PI) and the last footfall played.
var _step_phase := 0.0
var _footfall := -1
## Your own footsteps played so far (the smoke test counts them).
var steps_heard := 0
## How much the arms swing with your steps (0 standing to 1 moving) and how far into a sprint's swing (ArmBob).
var arm_swing := 0.0
var arm_sprint := 0.0
var _landing_dip := 0.0
var _move_input := Vector2.ZERO
var _roll := 0.0
## Stepping up onto something (0.40.31): how far below where they belong the eyes still are, easing back up.
var _step_ease := 0.0
## The camera's bob and dips before the step ease (so the ease isn't smoothed twice).
var _cam_bob := Vector3.ZERO
## Vaulting (0.40.31): how far the view is tipped and dipped right now (eased).
var _vault_tilt := 0.0

var is_crouching := false
## The room kept free round the camera by _keep_eyes_inside (m): its near plane's corners are 0.06 m from it.
const EYE_ROOM := 0.1
## Lying prone (is_crouching stays true too, so everything quiet/steady about crouching applies).
var is_prone := false
## Switching stance takes a moment, longer the more you spam it (0.40.84, owner picked it). Only what you press is
## held back: going down, a ladder, a vault or the water change your stance at once.
enum { STAND, CROUCH, PRONE }
## Seconds until you can switch again: crouching or standing up from it, going prone, getting up from prone.
const STANCE_TIME_CROUCH := 0.25
const STANCE_TIME_DOWN := 0.6
const STANCE_TIME_UP := 0.8
## By how many switches in a row (the last one repeats). The row ends after STANCE_REST seconds without one.
const STANCE_SLOWING: Array[float] = [1.0, 1.0, 1.5, 2.0, 2.5]
const STANCE_REST := 1.5
## Switches in a row, seconds left of this one, seconds since it ended, and what was pressed meanwhile (-1 = nothing).
var _stance_row := 0
var _stance_left := 0.0
var _stance_idle := STANCE_REST
var _stance_next := -1
## The eyes' move to the new height: where from, how far in (seconds) and how long it takes. Going down takes the
## plain time however much you spam (eyes left high over a body already down would see over cover); rising slows.
var _eye_from := 0.0
var _eye_t := 0.0
var _eye_time := 0.0
var _vault_t := 0.0
var _vault_duration := 0.0
var _vault_crouch_after := false
## Squeezing through a window: the eyes go down to crouch height so the camera clears the top of it.
var _vault_duck := false
var _vault_exit_speed := 0.0
## Ladders we're in reach of (newest last), the one we're on (null = none), and a moment after letting go
## before one can catch us again.
var _ladders: Array[Ladder] = []
## Swimming strokes (sound polish): seconds to the next one while paddling.
var _swim_stroke := 0.0
const SWIM_STROKE_TIME := 0.95
var _ladder_grab_wait := 0.0
## Looking further down than this (radians, about 25°), W climbs down a ladder and S up (0.20.13).
const LADDER_LOOK_DOWN := -0.44
## Swimming: how far under the surface your feet float (eyes just over the water), and how fast you get going.
const SWIM_FLOAT := 1.3
const SWIM_ACCEL := 4.0
## The eyes stay at least this far above the water while swimming (0.39.24).
const SWIM_EYE_CLEAR := 0.15
const HANG_OUT := 0.16
var _climbed := 0.0
## Climbing speed now (eased toward the keys, m/s up) and how far we've climbed on this ladder (the bob's rhythm).
var _climb_vel := 0.0
var _climb_phase := 0.0
## A move onto or off a ladder (0.32.1): the path (start, corner, end), time into it (0..1), seconds, whether it
## ends on the ladder (getting on at the top), and the yaw we started at. Empty = none.
var _ladder_path := PackedVector3Array()
var _ladder_path_t := 0.0
var _ladder_path_time := 0.5
var _ladder_path_onto := false
var _ladder_yaw_from := 0.0
var stamina := 100.0
## True after running out of stamina, until it recovers to `exhausted_recover_at`.
var is_exhausted := false
var _stamina_delay_left := 0.0
var _stride_left := 0.0
## The lying body's collision (set_lying), made the first time it's needed.
var _lying_shape: CollisionShape3D
## Front of the head to the boots, lying prone (Hitbox.PRONE_PARTS, BodyPose.LIE_HIPS_Z), meters along -Z.
const LYING_FRONT := -0.87
const LYING_BACK := 0.95
const LYING_RADIUS := 0.18
## The middle of the lying capsule: its underside 0.36 m off the ground, so hills don't catch it (on the real map that
## made 4% of open spots no-lie facing uphill; at this height almost none), its top at the head's.
const LYING_HEIGHT := 0.54
## Leaning stops this far short of a wall at the side (the middle of the head to the wall: half the head hitbox).
const LEAN_HEAD_ROOM := 0.32


func set_crouching(crouch: bool) -> void:
	if crouch and _swimming:
		return   # (0.39.24: no crouching while afloat; it dropped the eyes under the water)
	if is_prone:
		# Getting up from prone, to a crouch or all the way (if there's room).
		if _ceiling_blocked(crouch_height if crouch else stand_height):
			return
		is_prone = false
		is_crouching = not crouch
	if crouch == is_crouching:
		_set_capsule()
		return
	if not crouch and _ceiling_blocked():
		return
	is_crouching = crouch
	_set_capsule()


func stance() -> int:
	return PRONE if is_prone else (CROUCH if is_crouching else STAND)


## The crouch key: down to a crouch, or up from it (from prone, up to a crouch).
func press_crouch() -> void:
	var now := _stance_next if _stance_next >= 0 else stance()
	request_stance(STAND if now == CROUCH else CROUCH)


## The prone key: lie down, or get up.
func press_prone() -> void:
	var now := _stance_next if _stance_next >= 0 else stance()
	request_stance(STAND if now == PRONE else PRONE)


## Changes stance if the last switch is over, else as soon as it is (the last press counts). False while waiting.
func request_stance(want: int) -> bool:
	if _stance_left > 0.0:
		_stance_next = -1 if want == stance() else want
		return false
	_stance_next = -1
	var was := stance()
	var eye := head.position.y
	match want:
		PRONE:
			set_prone(true)
		CROUCH:
			set_crouching(true)
		STAND:
			if is_prone:
				set_prone(false)
			else:
				set_crouching(false)
	if stance() == was:
		return true   # (no room, or not here: nothing happened, so nothing to wait for)
	_stance_row = _stance_row + 1 if _stance_idle < STANCE_REST else 1
	var slowing := STANCE_SLOWING[mini(_stance_row, STANCE_SLOWING.size()) - 1]
	var plain := STANCE_TIME_DOWN if stance() == PRONE else (STANCE_TIME_UP if was == PRONE else STANCE_TIME_CROUCH)
	_stance_left = plain * slowing
	_stance_idle = 0.0
	_eye_from = eye
	_eye_t = 0.0
	_eye_time = plain if stance() > was else _stance_left
	return true


func _update_stance(delta: float) -> void:
	_eye_t += delta
	if downed or out_of_fight():
		_stance_next = -1
		_eye_time = 0.0
	if _stance_left > 0.0:
		_stance_left -= delta
	else:
		_stance_idle += delta
	if _stance_left <= 0.0 and _stance_next >= 0:
		request_stance(_stance_next)


## Z: lie down, or get up (standing if there's room, else crouched).
func set_prone(on: bool) -> void:
	if on == is_prone or downed or (on and (_swimming or _climbing != null)):
		return   # (0.39.24: no lying down while afloat, nor on a ladder)
	if not on:
		set_crouching(false)
		if is_prone:
			set_crouching(true)
		return
	if not lying_room():
		return   # (0.25.26: no room ahead and behind for the lying body; stays as it was)
	is_prone = true
	is_crouching = true
	_sprinting = false
	_set_capsule()
	WorldSounds.own(self, WorldSounds.PRONE, -8.0)


func _set_capsule() -> void:
	var capsule := body_shape.shape as CapsuleShape3D
	capsule.height = prone_height if is_prone else (crouch_height if is_crouching else stand_height)
	body_shape.position.y = capsule.height * 0.5
	set_lying(is_prone)


## Prone (0.25.26, owner picked it): the lying body collides too, a capsule from the head to the boots
## (LYING_FRONT..LYING_BACK, where Hitbox.PRONE_PARTS are), held off the ground so crawling over bumps and
## up gentle slopes isn't caught on them. Before, only the upright capsule at the player's middle collided, and the
## head and legs others see lay inside or through walls.
func set_lying(on: bool) -> void:
	if _lying_shape == null:
		var capsule := CapsuleShape3D.new()
		capsule.radius = LYING_RADIUS
		capsule.height = LYING_BACK - LYING_FRONT
		_lying_shape = CollisionShape3D.new()
		_lying_shape.name = "LyingShape"
		_lying_shape.shape = capsule
		# The capsule's length (its Y) along the body (Z).
		_lying_shape.transform = Transform3D(Basis(Vector3.RIGHT, PI * 0.5),
			Vector3(0, LYING_HEIGHT, (LYING_FRONT + LYING_BACK) * 0.5))
		add_child(_lying_shape)
	_lying_shape.disabled = not on


## Whether the lying body fits here, facing this way.
func lying_room() -> bool:
	set_lying(false)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = _lying_shape.shape
	query.transform = global_transform * _lying_shape.transform
	query.collision_mask = collision_mask & ~4   # (other bodies don't count: they get out of the way)
	query.exclude = [get_rid()]
	return get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


func teleport_to(pos: Vector3) -> void:
	_vault_path.clear()
	_ladder_path.clear()
	_climbing = null
	_fall_speed = 0.0
	_last_floor_y = pos.y
	global_position = pos
	_spawn_position = pos
	velocity = Vector3.ZERO


func face_towards(point: Vector3) -> void:
	var dir := point - global_position
	dir.y = 0.0
	if dir.length_squared() > 0.01:
		rotation.y = atan2(-dir.x, -dir.z)


## Gun recoil: moves where you're looking (you pull the mouse down against it). Returns after the burst.
func add_recoil(pitch_deg: float, yaw_deg: float) -> void:
	var pitch := deg_to_rad(pitch_deg)
	var yaw := deg_to_rad(yaw_deg)
	_look(pitch, yaw)
	_recoil_debt += Vector2(pitch, yaw)
	_recoil_return_wait = recoil_return_delay


## A quick visual kick of the camera that settles by itself (doesn't move where you're looking for long).
## Shots go where the camera points, so this throws off shots while it lasts.
func add_kick(pitch_deg: float, yaw_deg: float) -> void:
	recoil.rotation.x += deg_to_rad(pitch_deg)
	recoil.rotation.y += deg_to_rad(yaw_deg)


func _look(pitch: float, yaw: float) -> void:
	rotate_y(yaw)
	head.rotation.x = clampf(head.rotation.x + pitch, deg_to_rad(-89.0), deg_to_rad(89.0))


## Lying down the eyes are ahead of your middle, and turning can swing them into a wall (you saw and shot out of its far
## side); going over a ledge, a beam can hang lower than them. So they go no further from the body than a ball round the
## camera gets (hitbox sweep, 2026-12-23).
func _keep_eyes_inside() -> void:
	var ball := SphereShape3D.new()
	ball.radius = EYE_ROOM
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = ball
	query.collision_mask = 1
	query.exclude = [get_rid()]
	var from := Vector3(0.0, minf(head.position.y, prone_eye_height if is_prone else 0.6), 0.0)
	query.transform = Transform3D(Basis(), global_transform * from)
	query.motion = global_basis * (head.position - from)
	var free := get_world_3d().direct_space_state.cast_motion(query)[0]
	if free < 1.0 and (is_prone or free > 0.0):   # (0 mid-vault: the ledge itself is beside your knees)
		head.position = from.lerp(head.position, free)


## Screen shake. Amounts stack up to 1.0 and fade out.
func add_shake(amount: float) -> void:
	_trauma = minf(_trauma + amount, 1.0)


func ladder_entered(ladder: Ladder) -> void:
	_ladders.append(ladder)


## Next to a ladder you could climb (for the new-player tips).
func near_ladder() -> bool:
	return not _ladders.is_empty()


func swim_entered(zone: SwimZone) -> void:
	_swim_zones.append(zone)


func swim_exited(zone: SwimZone) -> void:
	_swim_zones.erase(zone)


## Swimming (0.33.6, Riptide; owner: "swim slowly to a ladder"). In deep water you float with your head out and
## paddle at swim_speed: no sprint, jump, crouch or hands, and no fall damage from the drop in. Ladders that reach
## the water are the way out (they grab as usual). True = it moved us this frame.
func _update_swim(delta: float) -> bool:
	var surface := -INF
	for zone in _swim_zones:
		if is_instance_valid(zone):
			surface = maxf(surface, zone.surface_y())
	# Afloat once the water is over our chest; standing in the shallows or on something in it isn't swimming.
	_swim_surface = surface
	var afloat := surface > -INF and global_position.y < surface - (SWIM_FLOAT - 0.25) and not (is_on_floor() and not _swimming)
	if not afloat:
		if _swimming and surface > -INF:
			WorldSounds.own_soft(self, WorldSounds.WATER_OUT, -10.0)   # (sound polish: climbing out, dripping)
		_swimming = false
		return false
	if not _swimming:
		_swimming = true
		_swim_stroke = 0.4
		# Always upright in the water (0.39.24): straight up, no ceiling check (under a pier that kept you crouched).
		is_prone = false
		is_crouching = false
		_set_capsule()
		_sprinting = false
		# (sound polish: a splash, not the landing thud; bigger for a jump in)
		WorldSounds.splash(self, Vector3(global_position.x, surface, global_position.z), _fall_speed)
	_fall_speed = 0.0
	_last_floor_y = global_position.y
	# Bob up (or sink, after a plunge) to floating height, eased.
	var rise := clampf((surface - SWIM_FLOAT - global_position.y) * 5.0, -2.0, 3.0)
	velocity.y = lerpf(velocity.y, rise, clampf(delta * 6.0, 0.0, 1.0))
	var input_dir := Vector2.ZERO
	if takes_input():
		input_dir = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	_move_input = input_dir
	var target := (global_basis * Vector3(input_dir.x, 0.0, input_dir.y)).normalized() * swim_speed if input_dir != Vector2.ZERO else Vector3.ZERO
	var horizontal := Vector3(velocity.x, 0.0, velocity.z).move_toward(target, SWIM_ACCEL * delta)
	velocity.x = horizontal.x
	velocity.z = horizontal.z
	move_and_slide()
	_was_on_floor = false
	# Strokes (sound polish): one every so often while paddling, with a few drops off the surface.
	if input_dir != Vector2.ZERO:
		_swim_stroke -= delta
		if _swim_stroke <= 0.0:
			_swim_stroke = SWIM_STROKE_TIME * WorldSounds.rng.randf_range(0.85, 1.15)
			WorldSounds.own_soft(self, WorldSounds.SWIM[WorldSounds.rng.randi() % WorldSounds.SWIM.size()], WorldSounds.SWIM_DB)
			Effects.water_splash(get_tree().current_scene, Vector3(global_position.x, surface, global_position.z) - global_basis.z * 0.4)
	else:
		_swim_stroke = minf(_swim_stroke, 0.3)
	return true


func ladder_exited(ladder: Ladder) -> void:
	_ladders.erase(ladder)
	if ladder == _climbing and _ladder_path.is_empty():
		_climbing = null


## The ladder we're on (or stepping on or off), else null (for the climbing hands).
func climbing_ladder() -> Ladder:
	return _climbing


## A ladder interact would grab now (null = none): for the USE button and the CLIMB prompt.
func ladder_to_grab() -> Ladder:
	if _climbing != null or _ladders.is_empty() or downed or controls_locked() or _ladder_grab_wait > 0.0 \
		or is_vaulting() or is_prone:
		return null
	var it := interactor
	if it != null and (it.target != null or it.door != null or it.swing_door != null or it.map_switch != null
			or it.revive_target != null):
		return null
	return _ladders.back() as Ladder


## Where a climber hangs on `ladder` at height `y`: in the middle, an arm's length off the rungs (HANG_OUT past
## touching them, so both hands show while climbing).
func _hang_at(ladder: Ladder, y: float) -> Vector3:
	var radius := (body_shape.shape as CapsuleShape3D).radius
	var foot := ladder.global_position
	var at := foot - ladder.into() * (radius + HANG_OUT)
	return Vector3(at.x, y, at.z)


## Facing straight at `ladder` (our yaw).
func _ladder_yaw(ladder: Ladder) -> float:
	var into := ladder.into()
	return atan2(-into.x, -into.z)


## Ladders (0.13.5; reworked 0.32.1, owner: "ladder mechanics are ass", the top was weird, it grabbed you when you
## didn't want it, a bit slow, felt dead). Getting on: walk straight into it, or press interact near it; at the top,
## interact or walk off the edge over it, and you're swung round onto it in one smooth move. W climbs the way you look
## (0.20.13: looking down goes down, otherwise up; S always goes down, 0.35.9), so a touch stick works the same as the keys;
## sprint slides down. At the top you climb up and over onto the floor in one move (like a vault); at the bottom you
## step off. Space lets go (pushed back off it, or sideways with A/D). True while on one.
func _update_climb(delta: float) -> bool:
	_ladder_grab_wait -= delta
	if not _ladder_path.is_empty():
		return _update_ladder_path(delta)
	var input_dir := Vector2.ZERO
	if takes_input():
		input_dir = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	if _climbing == null:
		if not _try_grab(input_dir):
			return false
		if not _ladder_path.is_empty():
			return true
	var ladder := _climbing
	if downed or controls_locked():
		_let_go(ladder, false)
		return false
	if Input.is_action_just_pressed("jump") and takes_input():
		_let_go(ladder, true, input_dir.x)
		return false
	var up := -input_dir.y
	if input_dir.y < 0.0 and head.rotation.x < LADDER_LOOK_DOWN:
		up = -up   # (only W follows the look; S always climbs down, 0.35.9)
	var feet := global_position.y
	var target := up * (climb_speed if up > 0.0 else climb_down_speed)
	var sliding := up < 0.0 and takes_input() and Input.is_action_pressed("sprint")
	if sliding:
		target = -slide_speed
	# Eased in and out (it used to start and stop dead), quicker to stop than to get going.
	# (0.40.31: 7 and 11, was 14 and 20: full speed in 3 frames read as a jerk)
	var rate := 7.0 if absf(target) > absf(_climb_vel) else 11.0
	if sliding:
		rate = 14.0   # (a slide still kicks in at once)
	_climb_vel = move_toward(_climb_vel, target, delta * climb_speed * rate)
	# Held on the ladder's line (in the middle, just off the rungs), so it never drifts or shoves.
	var hang := _hang_at(ladder, feet)
	# (0.40.31: pulled in harder but capped, so walking in doesn't glide sideways for half a second after the grab)
	var pull := (Vector3(hang.x - global_position.x, 0.0, hang.z - global_position.z) * 18.0).limit_length(2.5)
	velocity = Vector3(pull.x, _climb_vel, pull.z)
	# Up near the top: climb up and over onto the floor in one move.
	if _climb_vel > 0.0 and up > 0.0 and feet > ladder.top_y() - 1.05 and _step_off_top(ladder):
		return true
	if feet > ladder.top_y() + 0.1 and velocity.y > 0.0:
		velocity.y = 0.0   # (no floor to step onto up there: stay at the top)
	move_and_slide()
	_fall_speed = 0.0
	_last_floor_y = global_position.y
	_was_on_floor = is_on_floor()
	var moved := absf(global_position.y - feet)
	_climbed += moved
	_climb_phase += moved
	if _climbed > Ladder.RUNG_GAP * 2.0:
		_climbed = 0.0
		_play_step(-4.0 if sliding else -2.0)
		WorldSounds.own(self, _rung_sound(), -11.0 if sliding else -8.0)
		_make_noise(walk_noise * (0.8 if sliding else 0.5))
	# Off at the bottom: feet on the ground while going down (or not climbing).
	if is_on_floor() and _climb_vel <= 0.05 and up < 0.0 and global_position.y < ladder.top_y() - 0.5:
		WorldSounds.own_soft(self, WorldSounds.LADDER_OFF, -13.0)   # (sound polish)
		_climbing = null
		_ladder_grab_wait = 0.3
		_climb_vel = 0.0
		velocity = Vector3.ZERO
		_landing_dip = 0.03 if not sliding else 0.08
	return true


## Gets on a ladder in reach if we mean to: walking straight into it, pressing interact, or at the top, walking off the
## edge over it. Not just for passing by or falling past one (owner: it grabbed you when you didn't want it).
func _try_grab(input_dir: Vector2) -> bool:
	var ladder := ladder_to_grab()
	if ladder == null:
		return false
	var into := ladder.into()
	var facing := -global_basis.z
	facing = Vector3(facing.x, 0.0, facing.z).normalized()
	var pressed := Input.is_action_just_pressed("interact") and takes_input()
	var feet := global_position.y
	var past := (global_position - ladder.global_position).dot(into)
	if is_on_floor() and feet > ladder.top_y() - 0.3:
		# At the top. Walking off the edge over the ladder (any way you face) catches you too, so you never fall.
		var wish := global_basis * Vector3(input_dir.x, 0.0, input_dir.y)
		var wish_flat := Vector3(wish.x, 0.0, wish.z)
		var off_edge := wish_flat.dot(-into) > 0.5 and (past < 0.25 or (past < 0.95 and not _floor_ahead(wish_flat.normalized())))
		if not pressed and not off_edge:
			return false
		_climbing = ladder
		# (0.40.31: 0.7 s, was 0.5 s: it spun you round and dropped you fast)
		_start_ladder_path(ladder, PackedVector3Array([global_position,
			_hang_at(ladder, ladder.top_y() + 0.02), _hang_at(ladder, ladder.top_y() - 1.2)]), 0.7, true)
		return true
	var walking_in := input_dir.y < -0.3 and facing.dot(into) > 0.75 and past > -0.8 \
		and head.rotation.x > LADDER_LOOK_DOWN
	if not pressed and not walking_in:
		return false
	if feet > ladder.top_y() - 0.3:
		return false
	_climbing = ladder
	_ladder_grab_sound()
	_climb_vel = 0.0
	_climb_phase = 0.0
	_sprinting = false
	if is_crouching:
		set_crouching(false)
	if not is_on_floor():
		velocity = Vector3.ZERO
	return true


## True if there's floor just ahead of us along `dir` (flat), so we're not about to step off an edge (0.39.38: a ladder
## set a little out from the edge of the deck used to miss you, since you were on the floor right up to the drop).
func _floor_ahead(dir: Vector3) -> bool:
	var from := global_position + dir * 0.45 + Vector3.UP * 0.1
	var query := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 0.7, 1, [get_rid()])
	return not get_world_3d().direct_space_state.intersect_ray(query).is_empty()


## Climbing past the top: up and over onto the floor there, if there's room for us (else false: keep climbing).
func _step_off_top(ladder: Ladder) -> bool:
	var top := ladder.top_y()
	for forward: float in [0.5, 0.15]:
		var end := _hang_at(ladder, top + 0.02) + ladder.into() * ((body_shape.shape as CapsuleShape3D).radius + HANG_OUT + forward)
		if _room_at(end):
			# (0.40.31: a lower corner and one smooth glide, handing you off at walking pace; it used to race, stop dead
			# on the floor and bob 15 cm over it)
			_start_ladder_path(ladder, PackedVector3Array([global_position, _hang_at(ladder, top + 0.08), end]),
				clampf((top + 0.08 - global_position.y) * 0.3, 0.28, 0.4), false)
			return true
	return false


func _room_at(feet: Vector3) -> bool:
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = body_shape.shape
	query.transform = Transform3D(Basis.IDENTITY, feet + body_shape.position)
	query.collision_mask = collision_mask & ~4
	query.exclude = [get_rid()]
	return get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


## A smooth move onto or off a ladder (0.32.1): along `path` (start, corner, end, like a vault) in `time` seconds,
## turning to face the ladder if we're getting on (`onto`).
func _start_ladder_path(ladder: Ladder, path: PackedVector3Array, time: float, onto: bool) -> void:
	_ladder_path = path
	_ladder_path_t = 0.0
	_ladder_path_time = time
	_ladder_path_onto = onto
	_ladder_yaw_from = rotation.y
	_climb_vel = 0.0
	_climb_phase = 0.0
	_sprinting = false
	if is_crouching:
		set_crouching(false)
	velocity = Vector3.ZERO
	_play_step(-2.0)
	if onto:
		_ladder_grab_sound()
	else:
		WorldSounds.own(self, _rung_sound(), -8.0)


## A rung, one of a few (sound polish).
func _rung_sound() -> AudioStream:
	return WorldSounds.RUNGS[WorldSounds.rng.randi() % WorldSounds.RUNGS.size()]


## Hands onto a ladder (sound polish); out of the water, the splash of climbing out too.
func _ladder_grab_sound() -> void:
	WorldSounds.own_soft(self, WorldSounds.LADDER_GRAB, -9.0)
	if _swimming:
		_swimming = false
		WorldSounds.own_soft(self, WorldSounds.WATER_OUT, -10.0)


func _update_ladder_path(delta: float) -> bool:
	var ladder := _climbing
	if ladder == null or not is_instance_valid(ladder) or out_of_fight():
		_ladder_path.clear()
		_climbing = null
		return false
	_ladder_path_t = minf(_ladder_path_t + delta / _ladder_path_time, 1.0)
	var before := global_position
	global_position = Vault.glide_at(_ladder_path, _ladder_path_t)
	_climb_phase += absf(global_position.y - before.y)
	if _ladder_path_onto:
		rotation.y = lerp_angle(_ladder_yaw_from, _ladder_yaw(ladder), smoothstep(0.0, 1.0, minf(_ladder_path_t * 1.4, 1.0)))
	_fall_speed = 0.0
	_last_floor_y = global_position.y
	velocity = Vector3.ZERO
	if _ladder_path_t < 1.0:
		return true
	_ladder_path.clear()
	if not _ladder_path_onto:
		_climbing = null
		WorldSounds.own_soft(self, WorldSounds.LADDER_OFF, -11.0)   # (sound polish)
		_ladder_grab_wait = 0.4
		_landing_dip = 0.04
		_play_step(0.0)
		# (0.40.31: still holding W, you walk on off the ladder instead of stopping dead at the top)
		var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back") if takes_input() else Vector2.ZERO
		if input.y < -0.3:
			velocity = ladder.into() * walk_speed
		return false
	return true


## Lets go of `ladder`: with Space (`jumped`), pushed back off it, or off to the side with A/D (`side`).
func _let_go(ladder: Ladder, jumped: bool, side := 0.0) -> void:
	_climbing = null
	WorldSounds.own_soft(self, WorldSounds.LADDER_OFF, -9.0 if jumped else -12.0)   # (sound polish)
	_climb_vel = 0.0
	_ladder_grab_wait = 0.6
	if not jumped:
		velocity = Vector3.ZERO
		return
	var right := ladder.into().cross(Vector3.UP).normalized()
	velocity = -ladder.into() * (1.2 if absf(side) > 0.3 else 2.5) + right * signf(side) * (2.5 if absf(side) > 0.3 else 0.0) \
		+ Vector3.UP * 2.6   # (0.40.31: a hop back, was 1.5, which read as just dropping)


## Space while moving into cover: vaults over it (thin cover) or climbs onto it (ledges, wide tops) if there's
## room. False = nothing to vault. Plain movement, so online it shows up for the others like any other move.
## `in_air`: catching a ledge mid-jump (0.40.31), so a top just above the feet counts too.
func try_vault(in_air := false) -> bool:
	var reach := vault_reach + (vault_sprint_reach if _sprinting or horizontal_speed() > walk_speed + 0.3 else 0.0)
	var move := Vault.plan(self, -global_basis.z, (body_shape.shape as CapsuleShape3D).radius, stand_height,
		crouch_height, reach, mantle_max_height, Vault.AIR_MIN_HEIGHT if in_air else Vault.MIN_HEIGHT)
	if move.is_empty():
		return false
	if move["crouch_after"] and not is_crouching:
		set_crouching(true)
	_vault_crouch_after = move["crouch_after"]
	_vault_duck = move["duck"]
	_vault_path = move["path"]
	_vault_t = 0.0
	# (0.40.31: your speed carries through: a sprint vault is quicker, and you come out at the speed you went in, or
	# walking pace onto a ledge, instead of stopping dead on it. Longer moves take a little longer.)
	var path_len := (move["path"] as PackedVector3Array)[0].distance_to(move["path"][1]) \
		+ (move["path"] as PackedVector3Array)[1].distance_to(move["path"][2])
	var pace := clampf(inverse_lerp(walk_speed, sprint_speed, horizontal_speed()), 0.0, 1.0)
	_vault_duration = lerpf(vault_time, sprint_vault_time, pace) if move["over"] else mantle_time
	_vault_duration *= clampf(path_len / 1.6, 0.85, 1.25)
	_vault_exit_speed = maxf(horizontal_speed(), walk_speed) if move["over"] else walk_speed
	velocity = Vector3.ZERO
	_sprinting = false
	_play_step(2.0)
	WorldSounds.own(self, WorldSounds.VAULT, -6.0)
	_make_noise(vault_noise)
	# 0.18.8: going through a window takes the glass with you. (0.34.7, playtester: one line 1 m up from start to end
	# passed under most panes (their sills are ~1 m up), so you went through the glass and it stayed whole: now
	# every leg of the path, from knee to head height.)
	var path: PackedVector3Array = move["path"]
	for k in path.size() - 1:
		for h: float in [0.5, 1.0, 1.5]:
			BoxMap.break_window_along(self, path[k] + Vector3.UP * h, path[k + 1] + Vector3.UP * h)
	return true


func _update_vault(delta: float) -> void:
	if out_of_fight():
		_vault_path.clear()
		return
	_vault_t += delta / _vault_duration
	global_position = Vault.glide_at(_vault_path, _vault_t)
	if _vault_t < 1.0:
		return
	var dir := Vector3(_vault_path[2].x - _vault_path[0].x, 0.0, _vault_path[2].z - _vault_path[0].z).normalized()
	_vault_path.clear()
	# (only carry on if still pushing forward: let go of W and you stop on the far side)
	var pushing := takes_input() and Input.get_vector("move_left", "move_right", "move_forward", "move_back").y < -0.3
	velocity = dir * (_vault_exit_speed if pushing else minf(_vault_exit_speed, walk_speed * 0.5))
	_landing_dip = 0.05
	_play_step(0.0)
	if not _vault_crouch_after:
		set_crouching(false)


func _target_velocity(input_dir: Vector2) -> Vector3:
	if input_dir == Vector2.ZERO:
		return Vector3.ZERO
	var speed := sprint_speed if _sprinting else walk_speed
	if is_crouching:
		speed = prone_speed if is_prone else crouch_speed
	if is_healing():
		speed = (sprint_speed if _sprinting else walk_speed) if _heal_walk() else walk_speed * 0.5
	if downed:
		speed = walk_speed * crawl_multiplier
	if _landing_left > 0.0:
		speed *= landing_slowdown
	speed *= lerpf(1.0, ads_move_multiplier, gun.aim)
	speed *= lerpf(1.0, lean_move_multiplier, absf(lean))
	if BoxMap.is_wading(self):
		speed *= wade_multiplier
	if BoxMap.in_bush(self):
		speed *= bush_multiplier
	# Slower backwards and sideways.
	var scaled := Vector2(input_dir.x * strafe_multiplier, input_dir.y * (backward_multiplier if input_dir.y > 0.0 else 1.0))
	var local := Vector3(scaled.x, 0.0, scaled.y) * speed
	if local.length() > speed:
		local = local.normalized() * speed
	return transform.basis * local


## Where you are in your stride: one step per PI (the camera dips and the arms swing to it).
func step_phase() -> float:
	return _step_phase


## Meters per step for how you're moving now.
func _step_length() -> float:
	if is_prone:   # (prone sets is_crouching too: check it first)
		return prone_step
	if is_crouching:
		return crouch_step
	return sprint_step if _sprinting else walk_step


## Head bob, strafe lean, landing dip and sprint FOV.
func _update_camera_motion(delta: float, shake: float) -> void:
	var speed := horizontal_speed() if is_on_floor() else 0.0
	_step_phase += delta * speed / _step_length() * PI
	var bob_amount := (sprint_bob if _sprinting else walk_bob) * minf(speed / walk_speed, 1.0) * (1.0 - 0.7 * gun.aim)
	arm_swing = lerpf(arm_swing, minf(speed / walk_speed, 1.0), minf(delta * 8.0, 1.0))
	arm_sprint = move_toward(arm_sprint, 1.0 if _sprinting else 0.0, delta * 5.0)
	# Stood still with the arms at rest: wait just short of a footfall, so the first step comes soon after setting off.
	if is_on_floor() and speed < 0.5 and arm_swing < 0.05:
		_step_phase = FOOTFALL - FIRST_STEP
		_footfall = -1
	_landing_dip = lerpf(_landing_dip, 0.0, minf(delta * 8.0, 1.0))
	var bob := Vector3(cos(_step_phase) * bob_amount * 0.6, -absf(sin(_step_phase)) * bob_amount - _landing_dip, 0.0)
	if _climbing != null:
		# On a ladder (0.32.1): the body rocks side to side and dips with each pull, two rungs a pull.
		var pull := _climb_phase / (Ladder.RUNG_GAP * 2.0) * PI
		bob = Vector3(sin(pull) * 0.018, -absf(sin(pull)) * 0.03 - _landing_dip, 0.0)
	# Vaulting and climbing on (0.40.31): the eyes dip and tip a little, as if the body went over on its hands.
	var vault_target := 0.0
	if is_vaulting():
		vault_target = sin(clampf(_vault_t, 0.0, 1.0) * PI)
	_vault_tilt = lerpf(_vault_tilt, vault_target, minf(delta * 14.0, 1.0))
	bob.y -= _vault_tilt * 0.08
	if not GameSettings.camera_motion:   # (0.41.28, OPTIONS: "Camera shake and head bob")
		bob = Vector3.ZERO
	_cam_bob = _cam_bob.lerp(bob, minf(delta * 12.0, 1.0))
	_step_ease = clampf(_step_ease, -0.7, 0.7)
	_step_ease = move_toward(_step_ease, 0.0, delta * maxf(absf(_step_ease) * 9.0, 0.6))
	camera.position = _cam_bob - Vector3(0.0, _step_ease, 0.0)

	var tilt := deg_to_rad(-_move_input.x * strafe_tilt) + deg_to_rad(4.0) * _vault_tilt
	if not GameSettings.camera_motion:
		tilt = 0.0
	_roll = lerpf(_roll, tilt, minf(delta * 8.0, 1.0))
	camera.rotation.z = _roll - deg_to_rad(lean_angle_deg) * lean + randf_range(-1.0, 1.0) * 0.05 * shake

	# Sprint FOV eases in and out; aim zoom follows the gun's aim amount (already smoothed).
	var sprint_target := sprint_fov_boost if _sprinting and speed > walk_speed and GameSettings.camera_motion else 0.0
	_sprint_fov = lerpf(_sprint_fov, sprint_target, minf(delta * 6.0, 1.0))
	var view := GameSettings.camera_fov(base_fov)
	camera.fov = lerpf(view + _sprint_fov, minf(gun.ads_fov, view), gun.aim)   # (aimed in, everyone's zoom is the same)


## Which way the player wants to lean right now (-1, 0, 1).
func lean_input() -> int:
	if out_of_fight() or _sprinting:
		return 0
	if GameSettings.lean_toggle or TouchInput.active:   # (touch lean buttons tap on / off, 0.29.9)
		return _lean_toggled
	if camera_away:
		return 0
	return int(Input.is_action_pressed("lean_right")) - int(Input.is_action_pressed("lean_left"))


func _update_lean(delta: float) -> void:
	lean = move_toward(lean, float(lean_input()), delta * lean_speed * 0.5)
	# Don't push the camera into a wall: lean only as far as there's room. 0.25.19: room for the whole head (half the
	# head hitbox, 0.31 m, was 0.2), since other players see the head where the camera is and the lean goes online as
	# far as it really went (RemotePlayer.capture): a head poking out the far side of a wall gave you away.
	var reach := lean_distance
	if absf(lean) > 0.01:
		var from := global_transform * Vector3(0, head.position.y, head.position.z)
		var side := global_basis.x * signf(lean)
		var query := PhysicsRayQueryParameters3D.create(from, from + side * (lean_distance + LEAN_HEAD_ROOM), 1, [get_rid()])
		var hit := get_world_3d().direct_space_state.intersect_ray(query)
		if not hit.is_empty():
			reach = maxf(from.distance_to(hit.position) - LEAN_HEAD_ROOM, 0.0)
	head.position.x = lerpf(head.position.x, lean * reach, minf(delta * 20.0, 1.0))


func _use_stamina(amount: float) -> void:
	if drink_boost_left > 0.0:
		return   # energy drink (0.14.14, owner): no stamina drain while it lasts
	stamina = maxf(stamina - amount, 0.0)
	_stamina_delay_left = stamina_regen_delay
	if stamina <= 0.0:
		is_exhausted = true


func _update_stamina(delta: float) -> void:
	if _sprinting and horizontal_speed() > walk_speed:
		_use_stamina(sprint_drain * delta)
		return
	_stamina_delay_left -= delta
	if _stamina_delay_left <= 0.0:
		var still := still_regen if is_on_floor() and horizontal_speed() < 0.1 else 1.0
		stamina = minf(stamina + stamina_regen * still * delta, max_stamina)
	if is_exhausted and stamina >= exhausted_recover_at:
		is_exhausted = false


func _update_footsteps(delta: float) -> void:
	var speed := horizontal_speed()
	# Your own step sounds when the gun is at the bottom of its swing (0.41.104: on the same beat as what you see).
	var footfall := floori((_step_phase - FOOTFALL) / PI)
	var landed := footfall > _footfall
	_footfall = footfall
	if not is_on_floor() or speed < 0.5:
		_stride_left = minf(_stride_left, 0.3)
		return
	if landed:
		steps_heard += 1
		_play_step(-18.0 if is_prone else (-16.0 if is_crouching else (-4.0 if _sprinting else -9.0)))
	# What others pick up keeps its own spacing: how often and how far the AI hears you is unchanged.
	_stride_left -= speed * delta
	if _stride_left > 0.0:
		return
	if is_prone:   # (prone sets is_crouching too: check it first)
		_stride_left = prone_stride
		_make_noise(prone_noise)
	elif is_crouching:
		_stride_left = crouch_stride
		_make_noise(crouch_noise)
	elif _sprinting:
		_stride_left = sprint_stride
		_make_noise(sprint_noise)
	else:
		_stride_left = walk_stride
		_make_noise(walk_noise)


func _play_step(volume_db: float) -> void:
	Surfaces.step(self, volume_db)


## PATCH's Steady Hands: rank 1 walks at full speed while using meds, rank 2 sprints too.
func _heal_walk() -> bool:
	return Characters.active_passive == "steady_hands" and Characters.active_rank >= 1


func _heal_sprint() -> bool:
	return Characters.active_passive == "steady_hands" and Characters.active_rank >= 2


func _make_noise(radius: float) -> void:
	if radius <= 0.0:
		return
	noise_made.emit(global_position, radius)
	RaidScope.call_all(self, &"enemies", &"hear_noise", [global_position, radius])
