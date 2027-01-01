extends "res://scripts/scav_senses.gd"
## How the AI gets around: navigation paths, patrols and trips, following a leader, hunting, crouching,
## getting unstuck, footsteps, and the level of detail for far, calm AI.

## How far away you can hear an AI's footsteps (0.12.32, owner: you could hear every AI on the map
## walking, "like 30 crunching steps"). Gunshots still carry across the map. 0.22.2 (owner: AI footsteps too quiet,
## playtesters couldn't find enemies): 40 m, and louder (STEP_DB, STEP_UNIT_SIZE) so they carry out to it.
const STEP_HEAR_RANGE := 40.0
## How far its footsteps carry (an AI PMC's character can change it, PmcAI.apply_character).
var footstep_range := STEP_HEAR_RANGE
## How loud each AI step is (dB; was -6 before 0.22.2), and how far before it starts fading (m; was 2.5).
const STEP_DB := 0.0
const STEP_UNIT_SIZE := 4.0
## Current navigation path (to _path_goal) and the waypoint it's walking to.
var _path := PackedVector3Array()
var _ground_check_left := randf() * 0.5
var _path_index := 0
var _path_goal := Vector3.INF
var _repath_left := 0.0
## Where an idle scav is patrolling to (only used while _wander_dir isn't zero), and for how long.
var _wander_point := Vector3.ZERO
var _patrol_time := 0.0
## The loot container this patrol leg heads to (null = just a spot), whether it's jogging, and how long it
## has left searching a container.
var _patrol_container: Node3D = null
var _patrol_jog := false
var _knockback := Vector3.ZERO
var _wander_dir := Vector3.ZERO
var _wander_time := 0.0
var _cover_cooldown_left := 0.0
var home_edge := 0.0
var follow_offset := Vector3(2.0, 0.0, 1.5)
var _side := 1.0
var _stride_left := 0.0
const NET_SNEAK := 8
const NET_CROUCH := 32
## Crouched behind low cover (a tent, a car, a low wall): its head comes down to this fraction of its height
## (0.12.10; 0.23: it kneels, and the head stays where it was, owner: "keep old head height").
const CROUCH_HEIGHT := 0.6
## Its kneeling hitboxes, fitted to its model (BodyPose.measure, like the players' Hitbox.CROUCH_PARTS), per model.
static var _kneel_parts := {}


## Standing on someone's head (another AI or a player): steps off it. Two AI that ended up in one spot used to
## stack, the top one's head stuck in the ceiling for good (0.12.35, owner's screenshot).
## (Checked with a ray down from its feet, not just what it bumped: with its head wedged in a ceiling it may not
## report the body under it.)
func _slide_off_heads() -> void:
	var feet := global_position + Vector3(0, 0.15, 0)
	var query := PhysicsRayQueryParameters3D.create(feet, feet + Vector3(0, -0.45, 0), 2 | 4, [get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	var other := hit.get("collider") as Node3D
	for i in get_slide_collision_count():
		var bump := get_slide_collision(i)
		if bump.get_collider() is CharacterBody3D and bump.get_normal().y > 0.5:
			other = bump.get_collider() as Node3D
	if other == null or other == self or not other is PhysicsBody3D:
		return
	# Drops through it to the floor (even wedged under a ceiling) and steps aside; they collide again in a moment.
	var away := _flat(global_position - other.global_position)
	away = away.normalized() if away.length() > 0.05 else Vector3.RIGHT.rotated(Vector3.UP, randf() * TAU)
	_knockback = away * 4.0
	if get_collision_exceptions().has(other):
		return   # (already passes through it: Bon and his guards)
	add_collision_exception_with(other)
	get_tree().create_timer(1.0, false, true).timeout.connect(func() -> void:
		if is_instance_valid(other) and is_inside_tree():
			remove_collision_exception_with(other))


## Trying to move but not getting anywhere (pressed against a wall, sliding along it) for a while: gives up on
## where it was going (0.12.8, owner: one hugged a building for 20 seconds).
var _unstick_left := 0.0
var _unstick_dir := Vector3.ZERO

func _check_stuck(delta: float, desired: Vector3) -> void:
	var want := _flat(desired)
	if want.length() < 0.5:
		_stuck_time = 0.0
		return
	var progress := _flat(get_real_velocity() / _lod_scale).dot(want.normalized())
	if progress < want.length() * 0.3:
		_stuck_time += delta
	else:
		_stuck_time = maxf(_stuck_time - delta * 2.0, 0.0)
	var stepping := _stuck_time > KERB_TIME and _stuck_time - delta * _lod_scale <= KERB_TIME   # (one early try, once)
	if _stuck_time > HELD_UP_TIME:
		_pass_door()
		stepping = true
	if stepping and is_on_floor() and _step_up(want.normalized()):
		_stuck_time = 0.0
	if _stuck_time < 1.5:
		return
	_stuck_time = 0.0
	_path.clear()
	_side = -_side
	# A short step to the side first (0.12.36: Bon's guards got caught for good on a ramp's edge and a corner on
	# the way to the trips' destinations, re-trying the same path forever).
	_unstick_left = 0.7
	_unstick_dir = want.normalized().rotated(Vector3.UP, PI / 2.0 * _side)
	if _cover_phase in [Cover.MOVING, Cover.FLANKING, Cover.PEEKING]:
		_cover_phase = Cover.NONE
		_cover_cooldown_left = cover_cooldown
	elif state == State.IDLE and leader != null:
		_follow_direct_left = 4.0
	elif state == State.IDLE:
		_wander_dir = Vector3.ZERO
		_wander_time = 0.0
	elif state == State.INVESTIGATE:
		_set_state(State.SEARCH)
	elif state == State.ENGAGE and not _can_see:
		# (0.15.28, owner: lost you up close and got stuck on the way: it still hunts for you, not a quick look)
		_set_state(State.SEARCH)
		_start_hunt()


## Getting nowhere this long (seconds): it deals with a door (_pass_door) or a kerb (_step_up) in its way.
const HELD_UP_TIME := 0.4
## ...but it tries a kerb almost at once (0.40.76: kerbs and road edges are solid now, and it stopped at each of them).
const KERB_TIME := 0.04
## The highest kerb or platform edge it steps onto: what the walkable area's paths go over (NavBaker's 0.25 m climb,
## measured in 0.25 m layers).
const STEP_HEIGHT := 0.45


## Up a kerb or a low platform's edge its path goes over (a carousel's floor, a kerb by the lake): it used to push
## against it, give up and wander off. True if it did.
func _step_up(dir: Vector3) -> bool:
	_lod_glide_finish()   # (from where its slow step took it, not halfway along the glide)
	if _path.size() < 2 or not test_move(global_transform, dir * 0.15):
		return false
	for height: float in [0.2, STEP_HEIGHT + 0.05]:   # (a low try first: a doorway has no room over its head for more)
		var up := Vector3(0, height, 0)
		var raised := global_transform.translated(up)
		if test_move(global_transform, up):
			return false
		for reach: float in [0.2, 0.4]:   # (further in when it meets the edge at a slant and would land on its corner)
			if test_move(raised, dir * reach):
				break   # (a wall, not a step, at this height)
			var down := KinematicCollision3D.new()
			if not test_move(raised.translated(dir * reach), -up, down) or down.get_normal().y < 0.9:
				continue
			var spot := raised.translated(dir * reach).origin + down.get_travel()
			# (onto the walkable area only, not up on a table or a crate)
			var walkable := AINav.closest(self, spot)
			if spot.y - global_position.y < 0.015 or _flat(walkable - spot).length() > 0.5 or absf(walkable.y - spot.y) > 0.6:
				return false
			global_position = spot
			return true
	return false


## Walking into a door and getting nowhere. Its paths ignore doors, so along a wall they can run into a leaf standing
## open (Bon once pushed against one for a minute): it goes through that one for a moment. One you shut in its face
## while it stood at it: it opens it again, as when it walks up to one.
func _pass_door() -> void:
	for i in get_slide_collision_count():
		var door := get_slide_collision(i).get_collider() as Door
		if door == null or get_collision_exceptions().has(door):
			continue
		if not door.is_open():
			door.ai_near(self)
			continue
		add_collision_exception_with(door)
		get_tree().create_timer(2.0, false, true).timeout.connect(func() -> void:
			if is_instance_valid(door) and is_inside_tree():
				remove_collision_exception_with(door))


## Scav footsteps, so you can hear them coming.
func _update_footsteps(delta: float) -> void:
	var speed := Vector2(velocity.x, velocity.z).length()
	if (not puppet and not is_on_floor()) or speed < 0.5:
		return
	_stride_left -= speed * delta
	if _stride_left <= 0.0:
		_stride_left = _step_length()
		if _sneaking() or _net_flags & NET_SNEAK:
			return  # sneaking up: no footstep sounds
		Surfaces.step(self, STEP_DB, true, 0.9, STEP_UNIT_SIZE, footstep_range)


## Meters between its footsteps.
func _step_length() -> float:
	return 1.4


## Looking around a spot (0.40.35): a sweep either side of `_look_center` with pauses (scav_base.gd).
func _look_around(delta: float) -> void:
	if is_nan(_look_center):
		_look_center = rotation.y
		_look_to = rotation.y
		_look_hold = 0.0
		_look_side = _side if _side != 0.0 else 1.0
	if _look_hold > 0.0:
		_look_hold -= delta
		return
	rotation.y = rotate_toward(rotation.y, _look_to, delta * LOOK_TURN)
	if absf(angle_difference(rotation.y, _look_to)) < 0.02:
		_look_hold = randf_range(0.5, 1.2)
		_look_side = -_look_side
		_look_to = _look_center + _look_side * _look_span * randf_range(0.6, 1.0)


## Lost you mid-fight: start hunting around where it last saw you.
func _start_hunt() -> void:
	_hunting = true
	_hunt_point = Vector3.INF
	_hunt_pause = 0.0
	_hunted.clear()


## Hunting: walk to a spot near where it lost you, look around there a moment, pick the next.
func _hunt(delta: float) -> Vector3:
	if _runs_in():
		_hunt_pause = minf(_hunt_pause, 0.3)   # (no standing about in the open)
	if _hunt_point == Vector3.INF or _hunt_pause > 0.0:
		_look_around(delta)   # (0.40.35: a sweep with pauses, not a spin)
		_hunt_pause -= delta
		if _hunt_pause <= 0.0:
			_look_center = NAN   # (the next pause looks round from where it faces then)
			_hunt_point = _pick_hunt_point()
			if _hunt_point == Vector3.INF:
				_hunt_pause = 1.0
		return Vector3.ZERO
	if _strays_from_guards(_hunt_point):
		_hunt_point = Vector3.INF   # (Bon: not that far from his guards, 0.21.18)
		_hunt_pause = 1.0
		return Vector3.ZERO
	var move := _path_velocity(_hunt_point, move_speed * (1.0 if _runs_in() else investigate_speed * 1.2))
	_face(move, delta, 5.0)
	if _arrived(_hunt_point):
		_hunted.append(_hunt_point)
		_hunt_point = Vector3.INF
		_hunt_pause = randf_range(1.5, 2.5)
	return move


## The next place to check: a walkable spot near where it lost you that it hasn't checked, isn't where another
## searcher is heading, and is preferably indoors (something overhead) where you'd hide.
func _pick_hunt_point() -> Vector3:
	var space := get_world_3d().direct_space_state
	var others: Array[Vector3] = []
	for node in RaidScope.nodes(self, &"enemies"):
		var ally := node as Scav
		if ally != null and ally != self and ally._hunting and ally._hunt_point != Vector3.INF:
			others.append(ally._hunt_point)
	var best := Vector3.INF
	var best_score := -INF
	for i in 10:
		var offset := Vector3(hunt_radius * sqrt(randf()), 0, 0).rotated(Vector3.UP, randf() * TAU)
		var spot := _stop_spot(_last_seen + offset)
		if spot == Vector3.ZERO or _flat(spot - global_position).length() < 3.0:
			continue
		if stays_home and not _near_home(spot):
			continue
		var score := randf() * 2.0
		var up := spot + Vector3(0, 1.0, 0)
		if not space.intersect_ray(PhysicsRayQueryParameters3D.create(up, up + Vector3(0, 8, 0), 1)).is_empty():
			score += 5.0   # indoors
		for p in others + _hunted:
			if _flat(p - spot).length() < 6.0:
				score -= 8.0
		if score > best_score:
			best_score = score
			best = spot
	return best


func _ducked() -> bool:
	return _crouched


## AI PMCs also go low by choice, lean and lie down (pmc_stance.gd); the two free bits (14, 15) of the net flags say so.
func _wants_low() -> bool:
	return false


func _stance_flags() -> int:
	return 0


## Crouching behind low cover: it kneels, hitboxes fitted to the kneeling model (puppets follow the server's flag).
func _update_crouch(delta: float) -> void:
	var want := (_net_flags & NET_CROUCH) != 0 if puppet else _crouched
	var amount := move_toward(_crouch_amount, 1.0 if want else 0.0, delta * 5.0)
	if amount == _crouch_amount:
		return
	var was_low := _crouch_amount >= 0.5
	_crouch_amount = amount
	if (amount >= 0.5) == was_low or _kneel.is_empty():
		return
	var shapes: Array[CollisionShape3D] = [$HeadShape, $BodyShape, _legs_shape]
	for i in shapes.size():
		var shape := shapes[i]
		if amount < 0.5:
			shape.transform = _shape_rest[i][0]
			(shape.shape as BoxShape3D).size = _shape_rest[i][1]
			shape.disabled = shape == _legs_shape
		else:
			var part: Array = _kneel[i]
			shape.transform = Transform3D(Basis(Vector3.RIGHT, part[3]), part[0])
			(shape.shape as BoxShape3D).size = part[1]
			shape.disabled = false


## Sets up the kneeling hitboxes (from _ready, once the model and its pose are there): a third box for the hips and
## legs, and where the boxes go.
func _setup_kneel() -> void:
	_legs_shape = CollisionShape3D.new()
	_legs_shape.name = "LegsShape"
	_legs_shape.shape = BoxShape3D.new()
	_legs_shape.disabled = true
	add_child(_legs_shape)
	for shape: CollisionShape3D in [$HeadShape, $BodyShape, _legs_shape]:
		_shape_rest.append([shape.transform, (shape.shape as BoxShape3D).size])
	if body_pose == null or not body_pose.ok():
		return
	# (Bon's model is scaled up: measured in the model's frame, then scaled like it.)
	var grow := model.scale.y
	body_pose.crouch_head = ($HeadShape as CollisionShape3D).position.y * CROUCH_HEIGHT / grow
	var key := "%s %.3f" % [kneel_model.resource_path if kneel_model != null else model.scene_file_path, grow]
	if not _kneel_parts.has(key):
		var parts := []
		var stand_in := kneel_model.instantiate() as Node3D if kneel_model != null else null
		if stand_in != null:
			stand_in.transform = model.transform
			add_child(stand_in)
		var pose := body_pose if stand_in == null else BodyPose.new(stand_in)
		if stand_in != null:
			pose.crouch_head = body_pose.crouch_head
		for part: Array in pose.measure({"crouch": 1.0}):
			parts.append([model.position + part[0] * grow, part[1] * grow, part[2], part[3]])
		_kneel_parts[key] = parts
		if stand_in != null:
			stand_in.free()
	_kneel = _kneel_parts[key]


var _dodge_dir := 0.0


## In a fight, friends keep a step apart instead of standing inside each other (Bon's guards can walk through him
## on patrol, so they don't box him in): a gentle push away from anyone closer than 1.5 m (0.12.29).
## (0.41.110, owner: "even when u get swarmed they are like somewhat separated": out in the open and not on its way to
## cover, they also drift apart until they're APART m from each other, as long as there's floor that way.)
const DRIFT := 1.2
var _apart := Vector3.ZERO
var _apart_check_left := 0.0
func _separation(delta: float) -> Vector3:
	_apart_check_left -= delta
	if _apart_check_left <= 0.0:
		_apart_check_left = 0.2
		_apart = Vector3.ZERO
		var drift := Vector3.ZERO
		for node in RaidScope.nodes(self, &"enemies"):
			var other := node as Scav
			if other == null or other == self or other.state == State.DEAD:
				continue
			var away := _flat(global_position - other.global_position)
			var d := away.length()
			if d < 1.5:
				_apart += (away / d if d > 0.01 else Vector3.RIGHT.rotated(Vector3.UP, randf() * TAU)) * (1.5 - d) * 2.0
			elif d < APART and other.faction == faction and absf(other.global_position.y - global_position.y) < ARRIVE_HEIGHT:
				drift += away / d * (APART - d) / APART
		if _apart == Vector3.ZERO and drift.length() > 0.1 and _cover_phase == Cover.NONE and not holds_position and not never_cover:
			drift = drift.limit_length(1.0) * DRIFT
			var step := global_position + drift.normalized()
			var floor_there := AINav.closest(self, step)
			if _flat(floor_there - step).length() < 0.3 and absf(floor_there.y - global_position.y) < 0.6:
				_apart = drift
	return _apart


## Coming over to you behind a friend who's going the same way (0.41.110): it hangs back until they're APART m ahead,
## so they don't come round the corner as one clump.
const FILE_PACE := 0.45
var _behind := false
var _behind_check_left := 0.0
func _file_in(delta: float, move: Vector3) -> Vector3:
	_behind_check_left -= delta
	if _behind_check_left <= 0.0:
		_behind_check_left = 0.3
		_behind = false
		var way := _flat(move).normalized()
		for other: Scav in _friends():
			var ahead := _flat(other.global_position - global_position)
			var going := _flat(other.velocity)
			if (ahead.length() < APART and absf(other.global_position.y - global_position.y) < ARRIVE_HEIGHT
					and ahead.normalized().dot(way) > 0.5 and going.length() > 0.5 and going.normalized().dot(way) > 0.5):
				_behind = true
				break
	return move * FILE_PACE if _behind else move


## Raiders closing in on where they think you are (investigating, or chasing without seeing you) move quietly.
func _sneaking() -> bool:
	if sneak_range <= 0.0:
		return false
	var spot := Vector3.INF
	if state == State.INVESTIGATE:
		spot = _goal
	elif state == State.ENGAGE and not _can_see and _cover_phase == Cover.NONE:
		spot = _last_seen
	return spot != Vector3.INF and _flat(spot - global_position).length() < sneak_range


## Velocity toward `goal` along a navigation path (around buildings and crates). Re-paths when the goal moves
## more than a meter or every second. If the goal can't be reached, the path ends at the closest point it can.
## Without a navigation map (e.g. before it's built) it walks straight, sliding off walls.
func _path_velocity(goal: Vector3, speed: float) -> Vector3:
	_repath_left -= _tick_delta
	if _path.is_empty() or _flat(goal - _path_goal).length() > 1.0 or _repath_left <= 0.0:
		_path_goal = goal
		_repath_left = 1.0
		_path = AINav.path(self, global_position, goal)
		_path_index = 1
	if _path.size() < 2:
		var direct := _flat(goal - global_position)
		if direct.length() < 0.1:
			return Vector3.ZERO
		var straight := direct.normalized() * speed
		return straight.rotated(Vector3.UP, PI * 0.4 * _side) if is_on_wall() else straight
	# (0.40.28: a point a floor above or below isn't passed just by standing under or over it)
	while (_path_index < _path.size() - 1 and _flat(_path[_path_index] - global_position).length() < 0.6
			and absf(_path[_path_index].y - global_position.y) < ARRIVE_HEIGHT):
		_path_index += 1
	var to_next := _flat(_path[_path_index] - global_position)
	if to_next.length() < 0.1:
		return Vector3.ZERO
	return to_next.normalized() * speed


## Reached `goal` (or the closest reachable point to it, if the path ended short).
## How far above or below a spot it can be and still count as there (0.40.28: on stairs and in buildings with floors,
## a spot right overhead or underfoot counted as reached, so it turned round under it).
const ARRIVE_HEIGHT := 2.0
func _arrived(goal: Vector3) -> bool:
	if _flat(goal - global_position).length() < 1.2 and absf(goal.y - global_position.y) < ARRIVE_HEIGHT:
		return true
	return (not _path.is_empty() and _flat(goal - _path_goal).length() <= 1.0
		and _flat(_path[_path.size() - 1] - global_position).length() < 1.2)


## The map's deep water (SwimZone; none on most maps), looked up once.
var _water: Array[Node] = []
var _water_known := false
## The ones within WATER_NEAR m of where it was when it last looked (0.41.82: Riptide has some 80, and going through them
## all every step was a fifth of its raid's cost on the server). Looked up again once it's half as far away.
const WATER_NEAR := 24.0
var _water_near: Array[SwimZone] = []
var _water_near_at := Vector3.INF


## Deep water (0.35.3, Riptide; owner: "if scavs fall in the water they walk on the ground in the water... we need
## them to not fall"): a move that would take it off an edge with the sea under it is stopped. Paths never leave the
## deck, but a dodge, backing off, a shove from a friend, a blast or a far AI's long step could. Nothing changes on
## a map without deep water.
func _keep_out_of_water(move: Vector3, reach: float) -> Vector3:
	if not _water_known:
		_water_known = true
		_water = RaidScope.nodes(self, SwimZone.GROUP)
	var flat := _flat(move)
	if _water.is_empty() or flat.length() < 0.1 or not is_on_floor():
		return move
	var ahead := global_position + flat.normalized() * (0.9 + reach)
	if _flat(ahead - _water_near_at).length_squared() > WATER_NEAR * WATER_NEAR * 0.25:
		_water_near_at = ahead
		_water_near.clear()
		for zone: SwimZone in _water:
			var off := (ahead - zone.global_position).abs() - zone.size * 0.5
			if off.x <= WATER_NEAR and off.z <= WATER_NEAR:
				_water_near.append(zone)
	var over_water := false
	for zone in _water_near:
		if zone.covers(ahead):
			over_water = true
			break
	if not over_water:
		return move
	var query := PhysicsRayQueryParameters3D.create(ahead + Vector3(0, 0.6, 0), ahead - Vector3(0, 2.0, 0), 1, [get_rid()])
	if not get_world_3d().direct_space_state.intersect_ray(query).is_empty():
		return move   # (a deck, a ramp or a barge under the step)
	return Vector3(0.0, move.y, 0.0)


## Short fight moves (a dodge, backing off): don't push into a wall; try the other side instead.
func _clear_of_walls(move: Vector3) -> Vector3:
	if move.length() < 0.1 or not _blocked(move):
		return move
	_dodge_dir = -_dodge_dir
	var flipped := Vector3(-move.x, 0.0, -move.z)
	return Vector3.ZERO if _blocked(flipped) else flipped


func _blocked(move: Vector3) -> bool:
	var from := global_position + Vector3(0, 0.6, 0)
	var query := PhysicsRayQueryParameters3D.create(from, from + move.normalized() * 1.0, 1, [get_rid()])
	return not get_world_3d().direct_space_state.intersect_ray(query).is_empty()


## Patrolling while unaware: walk to a destination in its area (`home_radius`; the whole map for a roamer), mostly
## loot spots, which are in and around buildings, sometimes anywhere reachable. Pause there, then pick the next one.
## `_wander_dir` is zero while pausing (`_wander_time` counts the pause down).
func _wander(delta: float) -> Vector3:
	# A duo partner sticks with its leader instead of picking its own patrol.
	if leader != null and is_instance_valid(leader) and leader.state != State.DEAD:
		var spot := leader.global_position + leader.global_basis.x * follow_offset.x + leader.global_basis.z * follow_offset.z
		_follow_direct_left -= delta
		if _follow_direct_left > 0.0:
			spot = leader.global_position   # (stuck getting to its own spot: just follow the leader's steps)
		if _flat(spot - global_position).length() < 1.5 or _waits_off_stairs(spot):
			_wander_dir = Vector3.ZERO
			return Vector3.ZERO
		_wander_dir = _flat(spot - global_position).normalized()
		# (fallen behind: jogs to catch up)
		var catch_up := leader._patrol_jog or _flat(spot - global_position).length() > 8.0
		var follow := _path_velocity(spot, move_speed * (1.0 if _runs_in() else (jog_speed if catch_up else patrol_speed) * 1.1))
		_face(follow, delta, 4.0)
		return follow
	if leader != null and not _lost_leader:
		# Its leader died (0.40.28): it starts a patrol of its own from here, not the last leg it never walked
		# (that was the map's middle for one that only ever followed).
		_lost_leader = true
		_wander_dir = Vector3.ZERO
		_wander_time = 0.0
	if _wander_dir == Vector3.ZERO:
		if _wander_time > 0.3 and not shelter_buildings.is_empty() and _in_the_open():
			_wander_time = 0.3   # (no roof over it: straight on, inside)
			_looting_left = 0.0
		_wander_time -= delta
		_looting_left -= delta
		if _looting_left > 0.0 and is_instance_valid(_patrol_container):
			_face(_flat(_patrol_container.global_position - global_position), delta, 4.0)
		if _wander_time > 0.0:
			return Vector3.ZERO
		_wander_point = _pick_patrol_point()
		_wander_dir = _flat(_wander_point - global_position).normalized()
		_patrol_time = 0.0
		if _wander_dir == Vector3.ZERO:
			_wander_time = 1.0
		return Vector3.ZERO
	# Leading guards (Bon): waits for one that's fallen far behind, a few seconds at most each time (0.12.36: on
	# trips out of the town hall they trailed 50 m behind).
	if _has_followers and not on_stairs():   # (0.41.17: on the stairs it walks on, and waits past them)
		if not _follower_behind(14.0):
			_waited = 0.0
		elif _waited < 6.0:
			_waited += delta
			return Vector3.ZERO
	_patrol_time += delta
	if _arrived(_wander_point) or _patrol_time > (90.0 if _trip_point != Vector3.INF else 45.0):
		_wander_dir = Vector3.ZERO
		if is_instance_valid(_patrol_container) and _flat(_patrol_container.global_position - global_position).length() < 3.5:
			# At a container: search it for a while, like a player would.
			_looting_left = randf_range(loot_time_min, loot_time_max)
			_wander_time = _looting_left + 0.5
		else:
			_wander_time = randf_range(patrol_pause_min, patrol_pause_max)
		return Vector3.ZERO
	var move := _path_velocity(_wander_point, move_speed * (1.0 if _runs_in() else jog_speed if _patrol_jog else patrol_speed))
	_face(move, delta, 4.0)
	return move


var _waited := 0.0
var _lost_leader := false
var _has_followers := false

# --- Keeping off the stairs (0.41.17, `keeps_off_stairs`) ---

## Standing on the stairs this long (s) with nobody in sight, it steps off them.
const STAIRS_LINGER := 0.3
## How often a patrol's next stop may be on another deck of its area: only then does it take the stairs.
const OTHER_DECK := 0.25
## The map's stairs (Stairs.of), looked up once; empty for the AI this isn't for.
var _stairs := {}
var _stairs_known := false
## How long it has stood on them, where it's stepping off to (INF: nowhere), and when it may look for a way off again.
var _stairs_time := 0.0
var _stairs_exit := Vector3.INF
var _stairs_retry := 0.0


## Whether its map has stairs noted (always false for the AI that doesn't keep off them).
func has_stairs() -> bool:
	if not _stairs_known:
		_stairs_known = true
		_stairs = Stairs.of(self) if keeps_off_stairs else {}
	return not _stairs.is_empty()


func _on_stairs_at(at: Vector3) -> bool:
	return has_stairs() and Stairs.covers(_stairs, at)


## On or right by the map's stairs (always false for the AI that doesn't keep off them).
func on_stairs() -> bool:
	return _on_stairs_at(global_position)


## The closest walkable point to `point`, for somewhere it means to stop: ZERO (none) when that's on the stairs.
func _stop_spot(point: Vector3) -> Vector3:
	var spot := AINav.closest(self, point)
	return Vector3.ZERO if spot != Vector3.ZERO and _on_stairs_at(spot) else spot


## The way to `spot` really gets there (one to the sea bed beside the lab ended up on the quay).
func _walks_to(spot: Vector3) -> bool:
	var way := AINav.path(self, global_position, spot)
	return not way.is_empty() and way[-1].distance_to(spot) < 3.0


## A guard whose place by its standing leader is on the stairs: it stays where it is, close by and off them.
func _waits_off_stairs(place_by_leader: Vector3) -> bool:
	return (keeps_off_stairs and leader._wander_dir == Vector3.ZERO and _flat(leader.global_position - global_position).length() < 8.0
			and absf(leader.global_position.y - global_position.y) < ARRIVE_HEIGHT and _on_stairs_at(place_by_leader) and not on_stairs())


## Runs after the brain: standing about on the stairs (`desired` is no move) with nobody in sight, it walks to the
## nearest spot off them instead. Someone in sight, it fights as ever.
func _step_off_stairs(delta: float, desired: Vector3) -> Vector3:
	if not keeps_off_stairs:
		return desired
	if desired.length() > 0.5 or (_can_see and state in [State.ALERT, State.ENGAGE]) or not on_stairs():
		_stairs_time = 0.0
		_stairs_exit = Vector3.INF
		return desired
	_stairs_time += delta
	_stairs_retry -= delta
	if _stairs_time < STAIRS_LINGER:
		return desired
	if _stairs_exit == Vector3.INF:
		if _stairs_retry > 0.0:
			return desired
		_stairs_retry = 2.0
		_stairs_exit = _way_off_stairs()
		if _stairs_exit == Vector3.INF:
			return desired
	var move := _path_velocity(_stairs_exit, move_speed * jog_speed)
	_face(move, delta, 5.0)
	return move


## The nearest walkable spot off the stairs, by the walk there; in its own area if there is one. INF if none.
func _way_off_stairs() -> Vector3:
	var best := Vector3.INF
	var best_walk := INF
	for up: float in [0.0, -3.5, 3.5]:
		for reach: float in [4.0, 7.0, 11.0]:
			for i in 8:
				var spot := _stop_spot(global_position + Vector3(reach, up, 0).rotated(Vector3.UP, i * TAU / 8.0))
				if spot == Vector3.ZERO or global_position.distance_to(spot) >= best_walk:
					continue
				var way := AINav.path(self, global_position, spot)
				if way.is_empty() or way[-1].distance_to(spot) > 0.5:
					continue
				var walk := AINav.path_length(way) + (0.0 if _in_home(spot) else 15.0)
				if walk < best_walk:
					best_walk = walk
					best = spot
	return best


## A follower of this one is more than `dist` meters away (not one that's in a fight or dead).
func _follower_behind(dist: float) -> bool:
	for node in RaidScope.nodes(self, &"enemies"):
		var other := node as Scav
		if (other != null and other.leader == self and other.state == State.IDLE
				and _flat(other.global_position - global_position).length() > dist):
			return true
	return false


## Its nearest living follower (Bon's guards), or null.
func _nearest_follower() -> Scav:
	var best: Scav = null
	var best_d := INF
	for node in RaidScope.nodes(self, &"enemies"):
		var other := node as Scav
		if other != null and other.leader == self and other.state != State.DEAD and not other.health.is_dead:
			var d := _flat(other.global_position - global_position).length()
			if d < best_d:
				best_d = d
				best = other
	return best


## Out past guard_leash from its nearest living guard, and going to `goal` would take it farther from them.
func _strays_from_guards(goal: Vector3) -> bool:
	if guard_leash <= 0.0 or not _has_followers:
		return false
	var guard := _nearest_follower()
	if guard == null:
		return false
	var away := _flat(guard.global_position - global_position).length()
	return away > guard_leash and _flat(goal - guard.global_position).length() > away


## Starts following `new_leader` (a boss's guard, a Raider's partner). Followers and their leader walk through each
## other (0.12.20: Bon's guards boxed him into a corner of the town hall and none of them could move).
func follow(new_leader: Scav) -> void:
	leader = new_leader
	new_leader._has_followers = true
	for node in RaidScope.nodes(self, &"enemies"):
		var other := node as Scav
		if other != null and other != self and (other == new_leader or other.leader == new_leader):
			add_collision_exception_with(other)
			other.add_collision_exception_with(self)


var _trips_left := -1
var _next_trip_at := 0.0
## Where its current trip goes (INF: at home). Its guards check it too.
var _trip_point := Vector3.INF

func _pick_patrol_point() -> Vector3:
	# (not the ones behind key doors, 0.14.0: the AI can't get in there)
	var spots := RaidScope.nodes(self, &"loot_containers").filter(func(c: Node) -> bool: return not c.has_meta("locked"))
	if shelter and not shelter_buildings.is_empty():
		var inside := _pick_shelter_stop(spots)
		return inside if inside != Vector3.ZERO else global_position
	if _trip_point != Vector3.INF and _in_home(global_position):
		_trip_point = Vector3.INF   # back from its trip
	if excursions > 0 and home_radius > 0.0:
		if _trips_left < 0:
			_trips_left = excursions
			_next_trip_at = randf_range(60.0, 200.0)
		if _trips_left > 0 and _alive_time >= _next_trip_at and _trip_point == Vector3.INF:
			var trip := _pick_trip(spots)
			if trip != Vector3.ZERO:
				_trips_left -= 1
				if randf() > second_excursion_chance:
					_trips_left = 0
				_next_trip_at = _alive_time + randf_range(150.0, 250.0)
				_trip_point = trip
				_patrol_jog = false
				return trip
	if home_radius > 0.0:
		spots = spots.filter(func(c: Node) -> bool: return _in_home((c as Node3D).global_position))
		# Out of its area (after a fight): head straight back in.
		if not _in_home(global_position):
			_patrol_container = null
			var back := AINav.closest(self, home_center)
			if back != Vector3.ZERO:
				return back
	if not indoor_rooms.is_empty() and _trip_point == Vector3.INF:
		var stop := _pick_room(spots) if randf() < indoor_patrol else _step_out()
		if stop != Vector3.ZERO:
			return stop
	_patrol_jog = randf() < jog_chance
	# Open-ground stops prefer a spot next to a wall or other cover (0.12.7, owner: patrol behind cover, not out
	# in the open where anyone on a hill can pick them off).
	var fallback := Vector3.INF
	# (0.41.17: off the stairs for real: most stops are on the deck it's on, now and then one on another)
	var this_deck := keeps_off_stairs and home_radius > 0.0 and has_stairs() and randf() >= OTHER_DECK
	for attempt in 16 if this_deck else 8:
		var spot: Vector3
		_patrol_container = null
		# (Loot spots, inside buildings, 45% of the time: 0.12.24, owner: patrol a lot, not go for loot.)
		if not spots.is_empty() and randf() < 0.45:
			_patrol_container = spots.pick_random() as Node3D
			# Walk up next to it (the closest walkable point to the container).
			spot = _stop_spot(_patrol_container.global_position)
		elif home_radius > 0.0 and randf() < outside_patrol:
			# Just outside its area (round its building): allowed though it's past the edge.
			var out := Vector3(randf_range(home_radius, home_radius + 12.0), 0, 0).rotated(Vector3.UP, randf() * TAU)
			spot = _stop_spot(home_center + out)
			if keeps_off_stairs and has_stairs() and (not _in_height(spot) or (this_deck and absf(spot.y - global_position.y) > ARRIVE_HEIGHT)):
				continue   # (0.41.17: round its own decks; Raijin walked up all the stairs to the quay and back)
			if spot != Vector3.ZERO and _flat(spot - global_position).length() > 6.0 and (not keeps_off_stairs or not has_stairs() or _walks_to(spot)):
				return spot
			continue
		elif home_radius > 0.0:
			var offset := Vector3(home_radius * lerpf(home_edge, 1.0, sqrt(randf())), 0, 0).rotated(Vector3.UP, randf() * TAU)
			spot = _stop_spot(home_center + offset)
		else:
			spot = AINav.random_point(self)
			if _on_stairs_at(spot):
				continue
		if spot != Vector3.ZERO and _flat(spot - global_position).length() > 6.0 and (home_radius <= 0.0 or _in_home(spot)):
			if this_deck and absf(spot.y - global_position.y) > ARRIVE_HEIGHT:
				continue
			if keeps_off_stairs and has_stairs() and not _walks_to(spot):
				continue
			if (_patrol_container != null or _has_cover_at(spot)) and not _patrol_taken(spot):
				return spot
			if fallback == Vector3.INF:
				fallback = spot
	_patrol_container = null
	if fallback != Vector3.INF:
		return fallback
	# No navigation map yet: somewhere a few meters ahead.
	return global_position + _flat(-global_basis.z).normalized().rotated(Vector3.UP, randf_range(-1.2, 1.2)) * 6.0


## A sheltering AI's next stop: another room of its building, or now and then (OTHER_BUILDING) the nearest rooms of another
## building in its area, which it takes as its own. In the open it goes to the nearest building there is.
const OTHER_BUILDING := 0.12
const OTHER_FAR := 60.0
func _pick_shelter_stop(spots: Array[Node]) -> Vector3:
	_patrol_container = null
	_patrol_jog = false
	if _in_the_open() or indoor_rooms.is_empty() or (shelter_buildings.size() > 1 and randf() < OTHER_BUILDING):
		var here := indoor_rooms
		var best: Array[Vector3] = []
		var best_at := Vector3.INF
		var go_on := not _in_the_open()   # (moving on: not the one it's in)
		for rooms: Array[Vector3] in shelter_buildings:
			if go_on and rooms == here:
				continue
			for room in rooms:
				if go_on and _flat(room - global_position).length() > OTHER_FAR:
					continue   # (not a run right across the park)
				if _flat(room - global_position).length() < 2.5 and absf(room.y - global_position.y) < ARRIVE_HEIGHT:
					continue   # (it's at that one, and still not under a roof)
				if _flat(room - global_position).length() < _flat(best_at - global_position).length() and not _room_taken(room):
					best_at = room
					best = rooms
		if not best.is_empty():
			indoor_rooms = best
			var at := AINav.closest(self, best_at)
			if at != Vector3.ZERO:
				return at
	# (loot in its area's height only: the park's coaster station stands right on top of The Works' costume store)
	return _pick_room(spots.filter(func(c: Node) -> bool:
		var at := (c as Node3D).global_position
		return _in_height(at) and _roofed(at))) if not indoor_rooms.is_empty() else Vector3.ZERO


## Under a roof (a loot spot by the back door isn't).
func _roofed(at: Vector3) -> bool:
	var from := at + Vector3(0, 1.8, 0)
	return not get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3(0, 12, 0), 1)).is_empty()


## An indoor guard's next stop in its building (0.20.14): another room, or now and then a loot spot in the building
## (any floor: up the stairs too). It walks. ZERO if there's nowhere to go.
func _pick_room(spots: Array[Node]) -> Vector3:
	_patrol_jog = false
	_patrol_container = null
	if randf() < 0.35:
		var inside := spots.filter(func(c: Node) -> bool:
			var at := (c as Node3D).global_position
			return indoor_rooms.any(func(r: Vector3) -> bool: return _flat(at - r).length() < 6.0 and absf(at.y - r.y) < 9.0))
		if not inside.is_empty():
			_patrol_container = inside.pick_random() as Node3D
			var at := _stop_spot(_patrol_container.global_position)
			if at != Vector3.ZERO:
				return at
			_patrol_container = null
	var rooms := indoor_rooms.duplicate()
	rooms.shuffle()
	for room: Vector3 in rooms:
		if _flat(room - global_position).length() < 3.0 or _room_taken(room):
			continue
		var at := _stop_spot(room)
		if at != Vector3.ZERO:
			return at
	# (one room, or the others taken: a few steps round this one)
	var near := _stop_spot(rooms[0] + Vector3(randf_range(-2.0, 2.0), 0.0, randf_range(-2.0, 2.0)))
	return near if near != Vector3.ZERO and _flat(near - rooms[0]).length() < 3.0 else Vector3.ZERO


## An indoor guard's stop outside: round its building, a few meters out (it comes back in after).
func _step_out() -> Vector3:
	_patrol_container = null
	_patrol_jog = false
	var middle := Vector3.ZERO
	for room in indoor_rooms:
		middle += room
	middle /= indoor_rooms.size()
	var reach := 0.0
	for room in indoor_rooms:
		reach = maxf(reach, _flat(room - middle).length())
	var at := _stop_spot(middle + Vector3(reach + randf_range(6.0, 12.0), 0, 0).rotated(Vector3.UP, randf() * TAU))
	return at if at != Vector3.ZERO and (home_radius <= 0.0 or _in_home(at)) else Vector3.ZERO


## Another AI is already standing in or heading for that room spot.
func _room_taken(room: Vector3) -> bool:
	for node in RaidScope.nodes(self, &"enemies"):
		var other := node as Scav
		if other != null and other != self and other.state == State.IDLE and (_flat(other.global_position - room).length() < 2.0
				or (other._wander_dir != Vector3.ZERO and _flat(other._wander_point - room).length() < 2.0)):
			return true
	return false


## Another patrolling AI (not its own group) is already heading for somewhere near `spot` (owner, 0.15.16: four AI
## walking the same path round the depot). Picking somewhere else keeps them spread out.
func _patrol_taken(spot: Vector3) -> bool:
	for node in RaidScope.nodes(self, &"enemies"):
		var other := node as Scav
		if (other != null and other != self and other.leader == null and other != leader and other.state == State.IDLE
				and other._wander_dir != Vector3.ZERO and _flat(other._wander_point - spot).length() < 12.0):
			return true
	return false


## A trip's destination: a loot spot in another building (not in its area) within excursion_range, the bank half
## the time when there is one. ZERO if none.
func _pick_trip(spots: Array[Node]) -> Vector3:
	var away := spots.filter(func(c: Node) -> bool:
		var at := (c as Node3D).global_position
		return not _in_home(at) and _flat(at - home_center).length() <= excursion_range)
	if away.is_empty():
		return Vector3.ZERO
	var bank := away.filter(func(c: Node) -> bool: return c.get_meta("place", "") == "Bank")
	_patrol_container = ((bank if not bank.is_empty() and randf() < 0.5 else away).pick_random()) as Node3D
	return _stop_spot(_patrol_container.global_position)


## Something solid (a wall, crate, car) right next to `spot`, about chest high.
func _has_cover_at(spot: Vector3) -> bool:
	var space := get_world_3d().direct_space_state
	var from := spot + Vector3(0, 1.0, 0)
	for i in 8:
		var dir := Vector3.FORWARD.rotated(Vector3.UP, i * TAU / 8.0)
		if not space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + dir * 2.5, 1)).is_empty():
			return true
	return false


## A sniper on its perch, unaware: slowly sweeps its view one way, then the other, with the odd pause.
func _scan(delta: float) -> Vector3:
	_wander_time -= delta
	if _wander_time <= 0.0:
		_wander_time = randf_range(3.0, 7.0)
		_scan_dir = [-1.0, 0.0, 1.0].pick_random()
	rotation.y += delta * 0.35 * _scan_dir
	return Vector3.ZERO
var _scan_dir := 1.0
var _stuck_time := 0.0
var _follow_direct_left := 0.0
var _hunt_point := Vector3.INF
var _hunt_pause := 0.0
var _hunted: Array[Vector3] = []
var _crouched := false
var _crouch_amount := 0.0
## Head, body and legs boxes standing ([transform, size]), and kneeling (BodyPose.measure parts).
var _shape_rest := []
var _kneel := []
var _legs_shape: CollisionShape3D


## Level of detail (0.14.4, health check: 32 AI took ~4 ms of every frame on a fast desktop, too much for phones,
## and the server runs every raid in one process). A calm AI (patrolling, unaware) that's farther from every player
## than it can see thinks and moves every LOD_FRAMES frames instead of every frame, catching up the time it skipped
## in one step. Nothing it does changes: it can't spot anyone from there anyway, and noises, shots and calls for help
## still reach it at once (they change its state, which brings it straight back to every frame). Between its ticks
## the body glides along the step it just took, so it moves as smoothly as before and its hitbox is where it's drawn.
const LOD_FRAMES := 6
## Players this close to it (beyond what it can see) keep it at full rate.
const LOD_MARGIN := 15.0
## (Tests switch it off to compare.)
static var lod_enabled := true
var _lod_far := false
var _lod_check_left := randf() * 0.5
var _lod_wait := randi() % LOD_FRAMES   # (spread over the frames so they don't all tick on the same one)
var _lod_delta := 0.0
## How many frames this tick stands for (1 at full rate).
var _lod_scale := 1.0
## The time this tick covers (more than one frame's on a slow tick).
var _tick_delta := 1.0 / 60.0
var _glide_from := Vector3.ZERO
var _glide_to := Vector3.ZERO
var _glide_yaw_from := 0.0
var _glide_yaw_to := 0.0
var _glide_frame := 0


## True to skip this physics frame (its time is saved up for the next slow tick).
func _lod_skip(delta: float) -> bool:
	_lod_check_left -= delta
	if _lod_check_left <= 0.0:
		_lod_check_left = 0.5
		_lod_far = _far_from_players()
	if not lod_enabled or not _lod_far or state != State.IDLE or _cover_phase == Cover.HEALING:
		return false
	_lod_wait -= 1
	if _lod_wait <= 0:
		_lod_wait = LOD_FRAMES
		return false
	_lod_delta += delta
	if _glide_frame > 0 and _glide_frame < LOD_FRAMES:
		_glide_frame += 1
		_glide_at(float(_glide_frame) / LOD_FRAMES)
	return true


func _far_from_players() -> bool:
	var range_sq := (sight_range + LOD_MARGIN) * (sight_range + LOD_MARGIN)
	for node in RaidScope.nodes(self, &"player"):
		if (node as Node3D).global_position.distance_squared_to(global_position) < range_sq:
			return false
	return true


## After a slow tick's move: back to where it started, then a share of the way each frame until the next tick.
func _lod_glide_start(from: Vector3, yaw_from: float) -> void:
	_glide_from = from
	_glide_to = global_position
	_glide_yaw_from = yaw_from
	_glide_yaw_to = rotation.y
	_glide_frame = 1
	_glide_at(1.0 / LOD_FRAMES)


## The rest of the way at once (before it thinks or moves again).
func _lod_glide_finish() -> void:
	if _glide_frame > 0:
		_glide_frame = 0
		_glide_at(1.0)


func _glide_at(t: float) -> void:
	global_position = _glide_from.lerp(_glide_to, t)
	rotation.y = lerp_angle(_glide_yaw_from, _glide_yaw_to, t)
