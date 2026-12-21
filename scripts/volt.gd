class_name Volt
extends Scav
## Volt (0.40.21): the park's sniper boss (map 3; owner OK'd the plan 2026-12-07 and the build 2026-12-12; 2026-12-13:
## not a 2-minute walk between perches, he patrols his tower, looks out to different parts, hides inside a bit). He lives on the Drop Tower (EnemySpawner._spawn_perch_boss gives him the
## map's "volt_spot" markers: lookouts round the top deck's edge, the stair core at the top to hide in, the mid
## balcony). Calm, he walks the deck from lookout to lookout (15-30 s at each, looking out over that side), now and then
## ducks into the stair core for a bit or goes down to the balcony. Hit, he gets the core between him and the shooter
## (another side, or inside for a few seconds) within seconds. What his spotters see, he goes to the side facing it.
## Fair warning: his scope glints the whole time he aims and he holds aim a second before firing (aim_time); losing
## sight of you starts that second again. Someone close (sidearm_range): he draws his pistol and backs off to the far
## side, firing. Head hits do head_mult (75 x 2). Online the server runs him; puppets are this scene too (net_kind 7)
## and get his pistol from NET_SIDEARM. Without spots (no tower on the map) he just holds the perch he starts on.

## How long he looks out from one lookout (seconds), hides inside, or stays on the balcony.
@export var look_time_min := 15.0
@export var look_time_max := 30.0
@export var hide_time_min := 8.0
@export var hide_time_max := 15.0
## Chances, when he moves on from a lookout, to hide inside or go down to the balcony instead of another lookout.
@export var hide_chance := 0.2
@export var low_chance := 0.15
## After a hit he moves this soon (to the far side, or inside for hit_hide_time).
@export var move_after_hit := 0.5
@export var hit_hide_chance := 0.4
@export var hit_hide_time := 5.0
## Anyone he sees this close: out comes the pistol and he backs off.
@export var sidearm_range := 15.0
## His sidearm and its numbers (a Stinger, as a pistol scav's).
@export var sidearm := "pistol"
@export var sidearm_damage := 16
@export var sidearm_burst := 2
@export var sidearm_cooldown := 0.6
## His rifle's head hits (the Lancer's 2x; the AI's other hits on heads only lose the helmet's share).
@export var head_mult := 2.0
## How far his spotters walk around the ground spot under his tower.
@export var spotter_radius := 12.0
## A move that takes longer than this (stuck somewhere) ends where he stands.
@export var trip_limit := 40.0

const NET_SIDEARM := 1 << 10
## His perches (the one he starts on is his tower), his spots on it, the spot he's at and the one he's heading for.
var perches: Array[Marker3D] = []
var perch: Marker3D = null
var tower_spots: Array[Marker3D] = []
var at_spot: Marker3D = null
var going_to: Marker3D = null
var spotters: Array[Scav] = []
var _spot_left := 0.0
var _move_in := -1.0
var _move_hide := false
var _trip_time := 0.0
var _spot_check_left := 0.0
var _trip_sight_left := 0.0
var _calm_left := 0.0
var _rifle := {}
var sidearm_out := false


## The spawner's hand-over: his perches, the one he starts on (his tower), his spotters (they go to the ground below
## it) and his spots on the tower.
func take_perches(all: Array[Marker3D], start: Marker3D, guards: Array[Scav], tower: Array[Marker3D] = []) -> void:
	perches = all
	perch = start
	spotters = guards
	tower_spots = tower
	for i in spotters.size():
		var s := spotters[i]
		s.stays_home = true
		s.leash = spotter_radius + 20.0
		s.global_position = _ground_of(start) + Vector3(3.0 if i % 2 == 0 else -3.0, 0.1, 2.0 * i)
		s.home_center = _ground_of(start)
		s.home_radius = spotter_radius
		s.home_height = 4.0   # (on the ground, not up the stairs after him)
	_settle_on(start)
	if not tower_spots.is_empty():
		# (his first lookout: the one nearest where he starts)
		var near := tower_spots.filter(func(m: Marker3D) -> bool: return kind_of(m) == "look")
		near.sort_custom(func(a: Marker3D, b: Marker3D) -> bool:
			return a.global_position.distance_to(start.global_position) < b.global_position.distance_to(start.global_position))
		if not near.is_empty():
			global_position = near[0].global_position
			_settle_on(near[0])


## Where his spotters stand guard for perch `marker` (its "ground" spot; under the perch if it has none).
func _ground_of(marker: Marker3D) -> Vector3:
	var p := marker.global_position
	return marker.get_meta("ground", Vector3(p.x, 0.0, p.z))


## "look", "hide" or "low" (a perch with no kind counts as a lookout).
static func kind_of(marker: Marker3D) -> String:
	return String(marker.get_meta("volt_spot", "look"))


## At `marker`: holds there, looking its way, for a while (by its kind).
func _settle_on(marker: Marker3D) -> void:
	at_spot = marker
	going_to = null
	holds_position = true
	home_center = marker.global_position
	home_radius = 1.5
	home_height = 0.0
	_move_in = -1.0
	match kind_of(marker):
		"hide":
			_spot_left = hit_hide_time if _move_hide else randf_range(hide_time_min, hide_time_max)
		_:
			_spot_left = randf_range(look_time_min, look_time_max)
	_move_hide = false
	var face: Vector3 = marker.get_meta("face", Vector3.FORWARD)
	if state == State.IDLE:
		rotation.y = atan2(-face.x, -face.z)


## Off to `marker` (a short walk on the tower).
func _go_to(marker: Marker3D) -> void:
	if marker == null or marker == at_spot:
		_spot_left = randf_range(look_time_min, look_time_max)
		return
	if _cover_phase == Cover.HEALING:
		_cover_phase = Cover.NONE   # (someone's up here with him: no more patching up)
	going_to = marker
	holds_position = false
	_trip_time = 0.0
	_move_in = -1.0
	_path = PackedVector3Array()


func _of_kind(kind: String) -> Array[Marker3D]:
	var list: Array[Marker3D] = []
	for m in tower_spots:
		if is_instance_valid(m) and kind_of(m) == kind and m != at_spot:
			list.append(m)
	return list


## His next spot when calm: mostly another lookout; sometimes inside to hide, or down to the balcony; back out to a
## lookout after either.
func _next_spot() -> Marker3D:
	var looks := _of_kind("look")
	if at_spot != null and kind_of(at_spot) == "look":
		var roll := randf()
		var hides := _of_kind("hide")
		var lows := _of_kind("low")
		if roll < hide_chance and not hides.is_empty():
			return hides.pick_random()
		if roll < hide_chance + low_chance and not lows.is_empty():
			return lows.pick_random()
	return looks.pick_random() if not looks.is_empty() else null


## The lookout facing most toward `point` (what a spotter sees).
func _lookout_toward(point: Vector3) -> Marker3D:
	var best: Marker3D = null
	var best_dot := -INF
	for m in tower_spots:
		if not is_instance_valid(m) or kind_of(m) != "look":
			continue
		var face: Vector3 = m.get_meta("face", Vector3.FORWARD)
		var dot := _flat(face).normalized().dot(_flat(point - m.global_position).normalized())
		if dot > best_dot:
			best_dot = dot
			best = m
	return best


## The lookout farthest from `point` (the tower's core between them).
func _lookout_away_from(point: Vector3) -> Marker3D:
	var looks := _of_kind("look")
	looks.sort_custom(func(a: Marker3D, b: Marker3D) -> bool:
		return _flat(a.global_position - point).length() > _flat(b.global_position - point).length())
	return looks[0] if not looks.is_empty() else null


func _physics_process(delta: float) -> void:
	if state == State.DEAD or puppet:
		return
	_watch_with_spotters(delta)
	if going_to == null and not tower_spots.is_empty():
		if _move_in >= 0.0:
			_move_in -= delta
			if _move_in < 0.0:
				_dodge_hit()
		var fighting := state == State.ENGAGE and _can_see
		if not fighting:
			_spot_left -= delta
		if _spot_left <= 0.0 and going_to == null and _cover_phase != Cover.HEALING:   # (patched up first)
			_go_to(_next_spot())
		if going_to == null and _sees_close():
			_draw_sidearm()
			_go_to(_lookout_away_from(_target.global_position))   # (someone made it up here: back off, firing)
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


## Hit: the core between him and the shooter, inside for a moment or round to the far side.
func _dodge_hit() -> void:
	var from := _last_hit_from if _last_hit_from != Vector3.INF else global_position
	var hides := _of_kind("hide")
	if randf() < hit_hide_chance and not hides.is_empty():
		_move_hide = true
		_go_to(hides.pick_random())
	else:
		_go_to(_lookout_away_from(from))


## Whether he can see someone inside sidearm_range right now.
func _sees_close() -> bool:
	return _target != null and is_instance_valid(_target) and not _target.out_of_fight() and _can_see \
		and global_position.distance_to(_target.global_position) < sidearm_range


## What a spotter sees, he turns to: on the tower, he goes to the lookout facing it (when he isn't already on someone
## he can see).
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
			if going_to == null and not tower_spots.is_empty() and _move_in < 0.0:
				var toward := _lookout_toward(seen.global_position)
				if toward != at_spot:
					_go_to(toward)
		else:
			_last_seen = seen.global_position
		return


## On his way to `going_to`: walks the deck (or the stairs), and shoots his pistol at anyone close he can see.
func _trip(delta: float) -> void:
	# (Calm and far from everyone he thinks every few frames and glides between, Scav's level of detail: that glide ends
	# here. Left half done, it put him back at his old lookout the moment he arrived at the new one.)
	_lod_glide_finish()
	_lod_delta = 0.0
	_tick_delta = delta
	_lod_scale = 1.0
	_trip_time += delta
	_state_time += delta
	_since_threat += delta
	_prep_left = maxf(_prep_left - delta, 0.0)   # (lining up a fresh sighting: it stayed up, and he never fired)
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
	if _can_see and global_position.distance_to(_target.global_position) < sidearm_range * 1.5:   # (not someone on the ground below)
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
	if _arrived(goal) and absf(goal.y - global_position.y) < 2.5:   # (or as close as the walkable area goes)
		_settle_on(going_to)
		_calm_left = 4.0
	elif _trip_time > trip_limit:
		# (stuck on the way: he holds where he is for a bit, then tries another at_spot)
		going_to = null
		holds_position = true
		home_center = global_position
		_spot_left = randf_range(5.0, 10.0)


## He never uses the others' cover or flanks: his tower is his cover. (Badly hurt or picked to flank while on his way
## to another spot, he took a cover spot he couldn't go to and stood there not firing.)
func _try_take_cover(_radius := -1.0) -> void:
	pass


func _try_flank(_to_target: Vector3, _dist: float) -> void:
	pass


func _on_damaged(amount: int, source_position: Vector3) -> void:
	super(amount, source_position)
	if puppet or health.is_dead:
		return
	if going_to == null and _move_in < 0.0 and not tower_spots.is_empty():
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
