class_name Volt
extends Scav
## Volt (0.40.8): the park's sniper boss (map 3; owner OK'd the plan 2026-12-07 and the build 2026-12-12). He owns
## the four perches (EnemySpawner._spawn_perch_boss hands them over, highest first: the Drop Tower is his home) and
## never stays put: 2 to 3 minutes on one, or off straight after he's hit, down the stairs and up to another (the trip
## is the best moment to rush him). Fair warning: his scope glints the whole time he aims and he holds aim a second
## before firing (aim_time); losing sight of you starts that second again. His two spotters keep watch on the ground
## below his perch: whoever they see, he turns to. Someone close (sidearm_range): he draws his pistol and falls back
## down the stairs toward another perch, firing, instead of standing and dying. Head hits do head_mult (75 x 2).
## Online the server runs him; puppets are this scene too (net_kind 7) and get his pistol from NET_SIDEARM.

## How long he stays on a perch before moving on (seconds).
@export var perch_time_min := 120.0
@export var perch_time_max := 180.0
## After a hit he leaves his perch this soon.
@export var move_after_hit := 1.0
## Anyone he sees this close: out comes the pistol and he falls back.
@export var sidearm_range := 15.0
## His sidearm and its numbers (a Stinger, as a pistol scav's).
@export var sidearm := "pistol"
@export var sidearm_damage := 16
@export var sidearm_burst := 2
@export var sidearm_cooldown := 0.6
## His rifle's head hits (the Lancer's 2x; the AI's other hits on heads only lose the helmet's share).
@export var head_mult := 2.0
## How far his spotters walk around the ground spot under his perch.
@export var spotter_radius := 12.0
## A trip that takes longer than this (stuck somewhere) ends where he stands.
@export var trip_limit := 180.0

const NET_SIDEARM := 1 << 10
## The perches he moves between, the one he's on (or last left) and the one he's heading for (null: settled).
var perches: Array[Marker3D] = []
var perch: Marker3D = null
var going_to: Marker3D = null
var spotters: Array[Scav] = []
var _perch_left := 0.0
var _move_in := -1.0
var _trip_time := 0.0
var _spot_check_left := 0.0
var _trip_sight_left := 0.0
var _calm_left := 0.0
var _rifle := {}
var sidearm_out := false


## The spawner's hand-over: his perches, the one he starts on, and his spotters (they go to the ground below it).
func take_perches(all: Array[Marker3D], start: Marker3D, guards: Array[Scav]) -> void:
	perches = all
	spotters = guards
	for i in spotters.size():
		var s := spotters[i]
		s.stays_home = true
		s.leash = spotter_radius + 20.0
		s.global_position = _ground_of(start) + Vector3(3.0 if i % 2 == 0 else -3.0, 0.1, 2.0 * i)
	_settle_on(start)


## Where his spotters stand guard for perch `marker` (its "ground" spot; under the perch if it has none).
func _ground_of(marker: Marker3D) -> Vector3:
	var p := marker.global_position
	return marker.get_meta("ground", Vector3(p.x, 0.0, p.z))


## On perch `marker`: holds there, faces its way, and calls his spotters over.
func _settle_on(marker: Marker3D) -> void:
	perch = marker
	going_to = null
	holds_position = true
	home_center = marker.global_position
	home_radius = 3.0
	home_height = 0.0
	_perch_left = randf_range(perch_time_min, perch_time_max)
	_move_in = -1.0
	var face: Vector3 = marker.get_meta("face", Vector3.FORWARD)
	if state == State.IDLE:
		rotation.y = atan2(-face.x, -face.z)
	_send_spotters(marker)


## His spotters head for the ground under perch `marker` (as soon as he sets off for it, so they get there with him).
func _send_spotters(marker: Marker3D) -> void:
	for s in spotters:
		if is_instance_valid(s) and s.state != State.DEAD:
			s.home_center = _ground_of(marker)
			s.home_radius = spotter_radius
			s.home_height = 4.0   # (on the ground, not up the stairs after him)


## Off to another perch: the one farthest from whoever he's fighting (any other, if he isn't).
func _start_trip() -> void:
	var others := perches.filter(func(m: Marker3D) -> bool: return m != perch and is_instance_valid(m))
	if others.is_empty():
		_perch_left = randf_range(perch_time_min, perch_time_max)
		return
	var threat := _target.global_position if _target != null and is_instance_valid(_target) else Vector3.INF
	if threat != Vector3.INF:
		others.sort_custom(func(a: Marker3D, b: Marker3D) -> bool:
			return a.global_position.distance_to(threat) > b.global_position.distance_to(threat))
	else:
		others.shuffle()
	going_to = others[0]
	_send_spotters(going_to)
	holds_position = false
	_trip_time = 0.0
	_move_in = -1.0
	_path = PackedVector3Array()


func _physics_process(delta: float) -> void:
	if state == State.DEAD or puppet:
		return
	_watch_with_spotters(delta)
	if going_to == null:
		if _move_in >= 0.0:
			_move_in -= delta
			if _move_in < 0.0:
				_start_trip()
		_perch_left -= delta
		if _perch_left <= 0.0 and going_to == null:
			_start_trip()
		if going_to == null and _sees_close():
			_draw_sidearm()
			_start_trip()   # (someone made it up here: back down the stairs, firing)
	if going_to != null:
		_trip(delta)
		return
	if sidearm_out:
		_calm_left -= delta
		if _calm_left <= 0.0:
			_holster()
	elif state == State.ENGAGE and not _can_see:
		_fire_timer = maxf(_fire_timer, aim_time)   # (out of sight: the full aim again before the next shot)
	super(delta)


## Whether he can see someone inside sidearm_range right now.
func _sees_close() -> bool:
	return _target != null and is_instance_valid(_target) and not _target.out_of_fight() and _can_see \
		and global_position.distance_to(_target.global_position) < sidearm_range


## What a spotter sees, he turns to (when he isn't already on someone he can see).
func _watch_with_spotters(delta: float) -> void:
	_spot_check_left -= delta
	if _spot_check_left > 0.0:
		return
	_spot_check_left = 0.25
	if state == State.ENGAGE and _can_see:
		return
	for s in spotters:
		if not is_instance_valid(s) or s.state == State.DEAD or s.state not in [State.ALERT, State.ENGAGE]:
			continue
		var seen := s._target
		if seen == null or not is_instance_valid(seen) or seen.out_of_fight():
			continue
		_target = seen
		if state in [State.IDLE, State.INVESTIGATE, State.SEARCH]:
			_alert(seen.global_position, reaction_time_far)
		else:
			_last_seen = seen.global_position
		return


## On his way to `going_to`: runs the stairs, and shoots his pistol at anyone close he can see on the way.
func _trip(delta: float) -> void:
	_tick_delta = delta
	_lod_scale = 1.0
	_trip_time += delta
	_state_time += delta
	_since_threat += delta
	if not is_on_floor():
		velocity += get_gravity() * delta
	if _target == null or not is_instance_valid(_target) or _target.out_of_fight():
		_target = _pick_target()
	var to_target := Vector3.ZERO
	var dist := INF
	if _target != null:
		to_target = _flat(_target.global_position - global_position)
		dist = to_target.length()
	_trip_sight_left -= delta
	if _trip_sight_left <= 0.0:
		_trip_sight_left = 0.1
		_can_see = dist < sight_range and _has_line_of_sight()
	var goal := going_to.global_position
	var desired := _path_velocity(goal, move_speed)
	if _can_see and dist < sidearm_range * 1.5:
		if not sidearm_out:
			_draw_sidearm()
		if state != State.ENGAGE:
			_set_state(State.ENGAGE)
		_last_seen = _target.global_position
		_face(to_target, delta, 12.0)
		_update_shooting(delta, dist)
		desired *= 0.7   # (backing off while firing)
	else:
		_face(desired, delta)
	_unstick_left -= delta
	if _unstick_left > 0.0 and desired.length() > 0.5:
		desired = _unstick_dir * desired.length()   # (caught on a corner: a step to the side, as the others do)
	_knockback = _knockback.lerp(Vector3.ZERO, minf(delta * 8.0, 1.0))
	velocity.x = desired.x + _knockback.x
	velocity.z = desired.z + _knockback.z
	move_and_slide()
	_slide_off_heads()
	_check_stuck(delta, desired)
	_update_footsteps(delta)
	if _flat(goal - global_position).length() < 1.5 and absf(goal.y - global_position.y) < 2.5:
		_settle_on(going_to)
		_calm_left = 4.0
	elif _trip_time > trip_limit:
		# (stuck on the way: he holds where he is, and tries again when his time there is up)
		going_to = null
		holds_position = true
		home_center = global_position
		_perch_left = randf_range(20.0, 40.0)


func _on_damaged(amount: int, source_position: Vector3) -> void:
	super(amount, source_position)
	if puppet or health.is_dead:
		return
	if going_to == null and _move_in < 0.0:
		_move_in = move_after_hit


## Out with the pistol (the rifle's numbers kept to put back).
func _draw_sidearm() -> void:
	_calm_left = 4.0
	if sidearm_out:
		return
	sidearm_out = true
	_rifle = {"carried_gun": carried_gun, "shot_damage": shot_damage, "burst_size": burst_size,
		"burst_cooldown_min": burst_cooldown_min, "burst_cooldown_max": burst_cooldown_max, "aim_time": aim_time,
		"shot_sound": shot_sound, "shot_pitch": shot_pitch}
	shot_damage = sidearm_damage
	burst_size = sidearm_burst
	burst_cooldown_min = sidearm_cooldown
	burst_cooldown_max = sidearm_cooldown * 1.4
	aim_time = 0.2
	_fire_timer = minf(_fire_timer, 0.3)
	_show_gun(sidearm)


## The rifle back (nobody close for a few seconds, settled on a perch).
func _holster() -> void:
	if not sidearm_out:
		return
	sidearm_out = false
	for stat: String in _rifle:
		set(stat, _rifle[stat])
	_show_gun(carried_gun)


func _show_gun(gun: String) -> void:
	if gun != carried_gun and gun == sidearm:
		carried_gun = sidearm
	shot_sound = GunSounds.shot(carried_gun)
	if HeldGun.MODELS.has(gun):
		muzzle_flash.reparent(self, false)
		muzzle = HeldGun.show(model, gun).get_node("Muzzle")
		muzzle_flash.reparent(muzzle, false)
		muzzle_flash.visible = false


## No glint with the pistol out (it's the rifle's scope).
func glint_strength(eye: Vector3) -> float:
	return 0.0 if sidearm_out else super(eye)


## His rifle's head hits do head_mult (the pistol's are a scav's).
func _hit_target() -> void:
	if sidearm_out:
		super()
		return
	var head := randf() < HEAD_HIT_CHANCE
	var amount := roundi(shot_damage * head_mult) if head else shot_damage
	var rival := _target as Scav
	if rival != null:
		rival.take_hit_from(self, amount, head)
	elif _target.has_method("take_ai_hit"):
		_target.take_ai_hit(amount, global_position, head, _opening_burst)
	else:
		_target.health.take_damage(amount, global_position, false, head)
	if _target.health.is_dead:
		_chatter("taunt")


func net_capture() -> Array:
	var state_now := super()
	if sidearm_out:
		state_now[2] = int(state_now[2]) | NET_SIDEARM
	return state_now


## Puppet: the server's Volt drew or put away his pistol.
func net_push(net_state: Array, at := -1.0) -> void:
	super(net_state, at)
	var out := (int(net_state[2]) & NET_SIDEARM) != 0
	if out != sidearm_out:
		sidearm_out = out
		if out:
			_rifle = {"carried_gun": carried_gun}
			_show_gun(sidearm)
		else:
			carried_gun = String(_rifle.get("carried_gun", carried_gun))
			_show_gun(carried_gun)
