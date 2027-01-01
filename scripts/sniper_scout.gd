class_name SniperScout
extends Scav
## The park's sniper scav (0.43.1, scenes/sniper_scout.tscn; owner: "make sure they have randomized paths and are not easy to
## snipe down themselves by being on edge, if they are on edge they are scouting and have purpose then fall back if needed").
## An ordinary sniper scav (same gun, health and numbers) with a whole roof, deck or hotel floor to itself: `lookouts` by the
## edge and `rests` out of sight, from its map (SNIPER_SPOTS in tools/gen_park.py, found by tools/park_sniper_spots.gd).
## Calm, it's out of sight most of the time: from a rest it goes to a random lookout, looks the park over from side to side for a
## few seconds, and goes back to a random rest. After a noise it goes to the lookout that faces it. In a fight it steps up, takes
## one or two shots without standing still, falls back out of your sight, and comes up at another lookout that can see where you
## were. Hit, it fires back at most once and falls back; badly hurt it goes at once and stays down longer.
## Other maps' snipers are the plain scene. Online the server runs it and players see the ordinary sniper (net_kind 2).

## Calm: how long it rests and how long it looks out (seconds), how often it goes on to another
## rest first or to a lookout far off, and its pace (share of move_speed).
const REST_TIME := Vector2(4.0, 9.0)
const LOOK_TIME := Vector2(3.5, 6.5)
const WANDER_CHANCE := 0.25
const CALM_PACE := 0.7
## Looking out it turns this far (radians) to each side, somewhere else every SWEEP_TIME seconds.
const SWEEP := 0.9
const SWEEP_TIME := Vector2(0.9, 1.8)
## Noticing someone, it stays up to this much longer.
const NOTICE_TIME := 2.5
## In a fight: shots before it falls back, the longest it's up at once, how long it still has to fire back once hit, how long it
## stays down (and badly hurt), and how long it keeps looking for someone it lost.
const SHOTS_UP := Vector2i(1, 2)
const UP_TIME := 5.5
const FIRE_BACK := 1.2
const DOWN_TIME := Vector2(2.0, 4.0)
const DOWN_TIME_HURT := Vector2(5.0, 8.0)
const FIGHT_MEMORY := 22.0
## Up at the edge it steps this far to each side, there and back in PACE_TIME seconds.
const PACE := 0.6
const PACE_TIME := 2.6
const RUN := 1.25
## In a fight it uses the spots within this walk (m) of where it is; a walk that takes longer than TRIP_LIMIT ends where it stands.
const NEAR := 16.0
const TRIP_LIMIT := 14.0
const REST_LOD := 45.0

var lookouts := PackedVector3Array()
## Which way each lookout looks out.
var ways := PackedVector3Array()
var rests := PackedVector3Array()
## Lookouts a player still loading in could be seen from: not used until the spawner's start guard is over (it clears this).
var barred := PackedVector3Array()

var _goal_spot := Vector3.INF
var _goal_way := Vector3.ZERO
var _at_lookout := false
var _stay := 0.0
var _trip := 0.0
var _sweep_left := 0.0
var _sweep_to := 0.0
var _recent: Array[Vector3] = []
var _was_calm := true
var _noise_at := Vector3.INF
# In a fight
var _up := 0.0
var _up_at := Vector3.INF
var _up_shots := 1
var _shots_seen := 0
var _hits_seen := 0
var _hit_ago := -1.0
var _lost := 0.0


## The spawner's hand-over. It starts at one of its rests.
func take_nest(looks: PackedVector3Array, look_ways: PackedVector3Array, hidden: PackedVector3Array) -> void:
	lookouts = looks
	ways = look_ways
	rests = hidden
	var middle := Vector3.ZERO
	for spot in lookouts + rests:
		middle += spot / float(lookouts.size() + rests.size())
	home_center = middle
	home_radius = 0.0
	for spot in lookouts + rests:
		home_radius = maxf(home_radius, _flat(spot - middle).length() + 2.0)
	if not rests.is_empty():
		global_position = rests[randi() % rests.size()]
	_goal_spot = global_position
	_at_lookout = false
	_stay = randf_range(1.0, REST_TIME.y)


func _ready() -> void:
	super()
	fired.connect(func(_end: Vector3) -> void: _shots_seen += 1)


## Calm and away from the edge it can see next to nobody, so it takes the far AIs' slow tick (Scav._lod_skip) from REST_LOD m on
## and not only past its 120 m of sight, which is the whole park: that made each cost as much as an AI in front of you.
func _far_from_players() -> bool:
	if _at_lookout or lookouts.is_empty() or _spot > 0.0:
		return super()
	for node in RaidScope.nodes(self, &"player"):
		if (node as Node3D).global_position.distance_squared_to(global_position) < REST_LOD * REST_LOD:
			return false
	return true


# --- Calm ---

func _scan(delta: float) -> Vector3:
	if lookouts.is_empty():
		return super(delta)
	if _cover_phase != Cover.HEALING:
		_cover_phase = Cover.NONE
	if not _was_calm:   # (back from a fight: out of sight first)
		_was_calm = true
		_goal_spot = _pick_rest()
		_at_lookout = false
		_trip = 0.0
		_stay = randf_range(REST_TIME.x, REST_TIME.y)
	if _noise_at != Vector3.INF:
		var toward := _lookout_for(_noise_at, INF)
		_noise_at = Vector3.INF
		if toward >= 0:
			_head_for(toward)
	if _flat(_goal_spot - global_position).length() > 0.45 and _trip < TRIP_LIMIT * 2.0:
		_trip += delta
		var way := _path_velocity(_goal_spot, move_speed * CALM_PACE)
		if way != Vector3.ZERO:
			_face(way, delta, 5.0)
			return way
	_stay -= delta
	_look_about(delta)
	if _at_lookout and _spot > 0.2 and _stay > -NOTICE_TIME:
		return Vector3.ZERO   # (someone's there: it looks a bit longer)
	if _stay <= 0.0:
		_move_on()
	return Vector3.ZERO


## From a lookout back to a rest; from a rest to a lookout, or sometimes round by another rest.
func _move_on() -> void:
	_trip = 0.0
	if not _at_lookout and randf() >= WANDER_CHANCE:
		var open: Array[int] = []
		var near: Array[int] = []
		for i in lookouts.size():
			if not barred.has(lookouts[i]) and not _recent.has(lookouts[i]):
				open.append(i)
				if _walk_to(lookouts[i]) < NEAR:
					near.append(i)
		if not open.is_empty():
			_head_for((near if not near.is_empty() and randf() >= WANDER_CHANCE else open).pick_random())
			return
	_goal_spot = _pick_rest()
	_at_lookout = false
	_stay = randf_range(REST_TIME.x, REST_TIME.y)


func _head_for(lookout: int) -> void:
	_trip = 0.0
	_goal_spot = lookouts[lookout]
	_goal_way = ways[lookout]
	_at_lookout = true
	_stay = randf_range(LOOK_TIME.x, LOOK_TIME.y)
	_sweep_left = 0.0
	_recent.append(_goal_spot)   # (not the last ones again)
	while _recent.size() > maxi(1, lookouts.size() / 3):
		_recent.pop_front()


## One of the rests close by, any but the one it's at.
func _pick_rest() -> Vector3:
	var near: Array[Vector3] = []
	for spot in rests:
		if _flat(spot - global_position).length() > 1.0 and _walk_to(spot) < NEAR:
			near.append(spot)
	return near.pick_random() if not near.is_empty() else (rests[randi() % rests.size()] if not rests.is_empty() else global_position)


## At a lookout it looks over its side of the park; at a rest just round about.
func _look_about(delta: float) -> void:
	_sweep_left -= delta
	if _sweep_left <= 0.0:
		_sweep_left = randf_range(SWEEP_TIME.x, SWEEP_TIME.y) * (1.0 if _at_lookout else 2.0)
		_sweep_to = (atan2(-_goal_way.x, -_goal_way.z) + randf_range(-SWEEP, SWEEP)) if _at_lookout else rotation.y + randf_range(-1.2, 1.2)
	rotation.y = lerp_angle(rotation.y, _sweep_to, minf(delta * 3.0, 1.0))


func _set_state(new_state: State) -> void:
	if new_state == State.SEARCH and state == State.INVESTIGATE:
		_noise_at = _goal
	if new_state in [State.ALERT, State.ENGAGE]:
		if _was_calm:
			_up = 0.0
			_up_at = Vector3.INF
			_new_look()
		_was_calm = false
	super(new_state)


## (Resting, it kneels: some rests are behind a low wall.)
func _ducks_from_hit() -> bool:
	return super() or (state in [State.IDLE, State.SEARCH] and not _at_lookout and not lookouts.is_empty()
		and _flat(_goal_spot - global_position).length() <= 0.6)


# --- In a fight ---

func _new_look() -> void:
	_up_shots = randi_range(SHOTS_UP.x, SHOTS_UP.y)
	_shots_seen = 0
	_hits_seen = hits_taken
	_hit_ago = -1.0


## Its whole fight, but for someone up there with it (the ordinary fight): at the edge (Cover.NONE), falling back (MOVING), down
## out of sight (HOLDING), on its way up somewhere else (PEEKING).
func _duck_on_perch(delta: float, sees: bool, to_target: Vector3, dist: float) -> bool:
	if lookouts.is_empty():
		return super(delta, sees, to_target, dist)
	_perch_move = Vector3.ZERO
	if sees and global_position.distance_to(_target.global_position) < close_fight_range:
		_cover_phase = Cover.NONE
		_new_look()
		_up = 0.0
		return false
	_lost = 0.0 if sees else _lost + delta
	if _lost > FIGHT_MEMORY:
		_lost = 0.0
		_hold_fire()
		_cover_phase = Cover.NONE
		_set_state(State.SEARCH)
		return true
	match _cover_phase:
		Cover.MOVING:
			_hold_fire()
			_trip += delta
			_perch_move = _path_velocity(_cover_point, move_speed * RUN)
			_face(_perch_move, delta)
			if _flat(_cover_point - global_position).length() < 0.4 or _trip > TRIP_LIMIT or _perch_move == Vector3.ZERO:
				_cover_phase = Cover.HOLDING
				_cover_low = true
				var down := DOWN_TIME_HURT if is_hurt() else DOWN_TIME
				_cover_hold_left = randf_range(down.x, down.y)
		Cover.HOLDING:
			_hold_fire()
			_face(_flat(_last_seen - global_position), delta)
			_cover_hold_left -= delta
			if hits_taken != _hits_seen:   # (found down there: somewhere else)
				_fall_back()
			elif _cover_hold_left <= 0.0:
				_come_up()
		Cover.PEEKING:
			_trip += delta
			_perch_move = _path_velocity(_peek_point, move_speed)
			if sees:   # (it lines the shot up as soon as it can see you)
				_face(to_target, delta)
				_shoot(delta, dist)
			else:
				_face(_perch_move, delta)
			if hits_taken != _hits_seen or _shots_seen >= _up_shots:
				_fall_back()
			elif _flat(_peek_point - global_position).length() < 0.45 or _trip > TRIP_LIMIT or _perch_move == Vector3.ZERO:
				_cover_phase = Cover.NONE
				_up = 0.0
				_up_at = global_position
		_:
			_at_the_edge(delta, sees, to_target, dist)
	return true


func _shoot(delta: float, dist: float) -> void:
	if dist <= shoot_range:
		_update_shooting(delta, dist)


func _at_the_edge(delta: float, sees: bool, to_target: Vector3, dist: float) -> void:
	if _up_at == Vector3.INF:
		if not sees and not Array(lookouts).any(func(at: Vector3) -> bool: return _flat(at - global_position).length() < 1.5):
			_come_up()   # (caught away from the edge: up to a lookout first)
			return
		_up_at = global_position
	_up += delta
	if hits_taken != _hits_seen and _hit_ago < 0.0:
		_hit_ago = 0.0
	if _hit_ago >= 0.0:
		_hit_ago += delta
	if sees:
		_face(to_target, delta)
		_shoot(delta, dist)
	else:
		_face(_flat(_last_seen - global_position), delta)
	# (Never still up there.)
	var out := _flat(_last_seen - global_position).normalized()
	var want := _up_at + out.cross(Vector3.UP) * sin(_up * TAU / PACE_TIME) * PACE
	var step := _flat(want - global_position)
	if step.length() > 0.08 and _floor_at(step.normalized()):
		_perch_move = step.normalized() * minf(move_speed * 0.6, step.length() / maxf(delta, 0.001))
	if (_shots_seen >= _up_shots or _up > UP_TIME or (_hit_ago >= 0.0 and (is_hurt() or not sees or _shots_seen > 0 or _hit_ago > FIRE_BACK))
			or (not sees and _up > UP_TIME * 0.5)):
		_fall_back()


## Out of sight: to one of the two nearest spots whoever it's fighting can't see (kneeling there), or with none the best hidden.
func _fall_back() -> void:
	_new_look()
	_up_at = Vector3.INF
	_trip = 0.0
	_cover_phase = Cover.MOVING
	var space := get_world_3d().direct_space_state
	var eyes: Vector3 = _target.eye_position() if _can_see and is_instance_valid(_target) else _last_seen + Vector3(0, 1.6, 0)
	var hidden: Array[Vector3] = []
	var nearest := Vector3.INF
	var walks := {}
	for spot in rests:
		walks[spot] = _walk_to(spot)
		if nearest == Vector3.INF or walks[spot] < walks[nearest]:
			nearest = spot
		if walks[spot] < NEAR and _hides_at(space, eyes, spot) > 0:
			hidden.append(spot)
	hidden.sort_custom(func(a: Vector3, b: Vector3) -> bool: return walks[a] < walks[b])
	if not hidden.is_empty():
		_cover_point = hidden[randi() % mini(2, hidden.size())]
	else:
		_cover_point = nearest if nearest != Vector3.INF else global_position


## Up again: at another lookout that can see where you were, or with none, one that faces that way.
func _come_up() -> void:
	_new_look()
	_trip = 0.0
	_cover_phase = Cover.PEEKING
	var pick := _lookout_for(_last_seen, NEAR)
	if pick < 0:
		_peek_point = global_position
		return
	_peek_point = lookouts[pick]
	_recent.append(_peek_point)
	while _recent.size() > maxi(1, lookouts.size() / 3):
		_recent.pop_front()


## A lookout with a clear line to `point` within `reach` m of walking, not one of the last ones if there's another; with no such
## line the one that faces it most. -1 with none it may use.
func _lookout_for(point: Vector3, reach: float) -> int:
	var space := get_world_3d().direct_space_state
	var good: Array[int] = []
	var fresh: Array[int] = []
	var best := -1
	var best_dot := -INF
	for i in lookouts.size():
		var at := lookouts[i]
		if barred.has(at) or _walk_to(at) > reach:
			continue
		var facing := ways[i].dot(_flat(point - at).normalized())
		if facing > best_dot:
			best_dot = facing
			best = i
		if space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3(0, 1.65, 0), point + Vector3(0, 1.4, 0), 1, [get_rid()])).is_empty():
			good.append(i)
			if not _recent.has(at):
				fresh.append(i)
	if not fresh.is_empty():
		return fresh.pick_random()
	return good.pick_random() if not good.is_empty() else best


func _walk_to(spot: Vector3) -> float:
	return AINav.path_length(AINav.path(self, global_position, spot)) if _flat(spot - global_position).length() > 0.3 else 0.0
