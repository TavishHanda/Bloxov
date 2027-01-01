class_name Volt
extends Scav
## Volt (0.40.21): the park's sniper boss (map 3; owner OK'd the plan 2026-12-07 and the build 2026-12-12; 2026-12-13:
## not a 2-minute walk between perches, he patrols his tower, looks out to different parts, hides inside a bit). He lives on the Drop Tower (EnemySpawner._spawn_perch_boss gives him the
## map's "volt_spot" markers: lookouts round the top deck's edge, the stair core at the top to hide in, the mid
## balcony). Calm, he walks the deck from lookout to lookout (15-30 s at each, looking out over that side), now and then
## ducks into the stair core for a bit or goes down to the balcony. In a fight (0.40.47, owner: "when he gets shot, he
## just runs away, he doesn't even shoot back") he steps up to the rail, so he sees down past it; hit by someone he can
## see, he fires back first, then moves to another lookout that can still see them; hit by someone he can't, he goes to
## one that can. He keeps after them for fight_memory seconds, and only ducks inside when badly hurt, briefly.
## What his spotters see, he goes to the side facing it.
## 0.40.66 (owner: "make sure volt doesn't patrol too close to the edge ... if he does make sure he can shoot and snipe the
## player and repositions fast, don't want him standing still on the edge getting sniped"): at a lookout he stands back by
## the stair core, where the deck hides him from below. Calm, he steps up to the rail only now and then for a short look;
## in a fight only when his next shot is ready, never still, and after each shot he runs to another lookout.
## Fair warning: he holds aim a second before firing (aim_time). No scope glint (0.40.82, owner: harder to spot); losing
## sight of you starts that second again. Someone close (sidearm_range): he draws his pistol and backs off to the far
## side, firing. Head hits do head_mult (75 x 2). Online the server runs him; puppets are this scene too (net_kind 7)
## and get his pistol from NET_SIDEARM. Without spots (no tower on the map) he just holds the perch he starts on.

## How long he stays at one lookout, back from the rail (seconds), hides inside, or stays on the balcony.
@export var look_time_min := 6.0
@export var look_time_max := 12.0
@export var low_time_min := 5.0
@export var low_time_max := 8.0
@export var hide_time_min := 8.0
@export var hide_time_max := 15.0
## Chances, when he moves on from a lookout, to hide inside or go down to the balcony instead of another lookout.
@export var hide_chance := 0.2
@export var low_chance := 0.1
## Calm, leaving a lookout: the chance he first steps up to the rail for a look, and for how long. (Someone he's just
## noticing keeps him there up to notice_time longer.)
@export var edge_chance := 0.4
@export var edge_time_min := 2.0
@export var edge_time_max := 3.5
@export var notice_time := 2.0
## In a fight: the longest he's up at the rail at once, and how soon after a shot he runs.
@export var edge_fight := 3.5
@export var move_after_shot := 0.3
## Up at the rail he never stands still: this far to each side, there and back in about pace_time seconds.
@export var pace := 0.8
@export var pace_time := 2.4
## His running speed between lookouts in a fight (move_speed when calm).
@export var fight_speed := 5.2
## Hit by someone he can't see, he moves this soon. Hit by someone he can see, he moves once he has fired back, or
## after fire_back_limit seconds at most.
@export var move_after_hit := 0.5
@export var fire_back_limit := 2.5
## Badly hurt (hurt_fraction), he ducks out of sight for hit_hide_min-max seconds, at most once per hide_again seconds:
## inside if the stair core is within hide_near meters, otherwise back from the rail (from the ground the deck hides
## him there).
@export var hit_hide_min := 2.0
@export var hit_hide_max := 3.0
@export var hide_again := 15.0
@export var hide_near := 7.0
## Up at the rail he stands this much closer to it than his lookout spot, to see down over it; otherwise this much
## farther back.
@export var rail_step := 0.65
@export var stand_back := 1.8
## Out of sight of who he's fighting, he keeps looking for them from one lookout after another this long.
@export var fight_memory := 25.0
## Anyone he sees this close: out comes the pistol and he backs off.
@export var sidearm_range := 15.0
## His sidearm and its numbers: a Jolt (0.40.81, owner: "how does he shoot so fast at close range?"; it was a Stinger in
## bursts of 2-4, faster than a player can click one). One hard shot at a time.
## 0.43.0 (owner: "i feel like his secondary is just insane rn"): six shots, then the reload every AI does, and the gun's
## own falloff. It also fired twice as fast as sidearm_cooldown says (_trip counted the wait between shots twice).
@export var sidearm := "jolt"
@export var sidearm_damage := 30
@export var sidearm_burst := 1
@export var sidearm_cooldown := 0.65
## The pistol's first shot after a fresh sighting is rushed, as every AI's is. His rifle's isn't (first_shot_accuracy_mult
## in his scene, 0.43.0, owner: "just missing too many sniper shots from far away"): he runs to another lookout after each
## shot, so every one of them counted as a fresh sighting, though he aims a full second first.
@export var sidearm_first_shot := 0.7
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
var spotters: Array[Scav] = []   # (and his tower guards)
var _spot_left := 0.0
var _move_in := -1.0
var _move_hide := false
var _hide_cooldown := 0.0
var _fight_left := 0.0
## Holding his lookout until he has fired back.
var _shoot_first := false
## Backed off from the rail for this much longer (badly hurt, or nowhere better to go).
var _back_left := 0.0
## Up at the rail for this much longer (0: back by the stair core), how long he's been up, and whether he has had his
## look from this lookout.
var _edge_left := 0.0
var _edge_time := 0.0
var _looked := false
## Lookouts he's watched from in vain since he last saw who he's fighting: he tries the others first.
var _blind: Array[Marker3D] = []
var _trip_time := 0.0
var _spot_check_left := 0.0
var _trip_sight_left := 0.0
var _calm_left := 0.0
var _rifle := {}
var sidearm_out := false


func _ready() -> void:
	super()
	if not puppet:   # (always on his body, as his Arclight is: 0.43.0, owner)
		extra_drops = extra_drops + PackedStringArray([sidearm])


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


## His guards up here (0.40.66): they and he walk through each other (the deck and the stairs are narrow), and he turns
## to whoever they see, as with his spotters.
func take_tower_guards(guards: Array[Scav]) -> void:
	for guard in guards:
		add_collision_exception_with(guard)
		guard.add_collision_exception_with(self)
		spotters.append(guard)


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
	home_radius = 3.5   # (room to step up to the rail and back)
	home_height = 0.0
	_move_in = -1.0
	match kind_of(marker):
		"hide":
			_spot_left = randf_range(hit_hide_min, hit_hide_max) if _move_hide else randf_range(hide_time_min, hide_time_max)
		"low":
			_spot_left = randf_range(low_time_min, low_time_max)
		_:
			_spot_left = randf_range(look_time_min, look_time_max)
	_move_hide = false
	_edge_left = 0.0
	_looked = false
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
	_shoot_first = false
	_back_left = 0.0
	_edge_left = 0.0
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


## Where he stands at lookout `marker` in a fight: up at the rail (`step` meters nearer to it than the marker), on the
## floor (the markers float a little above it, which made him think he could see more than he can).
func _rail_spot(marker: Marker3D, step := rail_step) -> Vector3:
	var face: Vector3 = marker.get_meta("face", Vector3.FORWARD)
	var spot := marker.global_position + Vector3(signf(face.x), 0.0, signf(face.z)) * step
	var floor_hit := get_world_3d().direct_space_state.intersect_ray(
		PhysicsRayQueryParameters3D.create(spot + Vector3(0, 0.5, 0), spot + Vector3(0, -1.0, 0), 1, [get_rid()]))
	return floor_hit.position if not floor_hit.is_empty() else spot


## Whether he could see someone standing at `point` from the rail of lookout `marker`.
func _sees_from(marker: Marker3D, point: Vector3) -> bool:
	var query := PhysicsRayQueryParameters3D.create(_rail_spot(marker) + Vector3(0, 1.65, 0), point + Vector3(0, 1.6, 0),
		1 | Door.LAYER | BoxMap.LEAVES_LAYER | BoxMap.BUSH_LAYER, [get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()


## The lookout to fight `point` from: one that can see it, facing it best (`vary`: one of the two
## nearest that can, so he isn't long on his way); with none,
## the one facing it. Null if he's already at the best one.
func _fight_spot(point: Vector3, vary := false) -> Marker3D:
	var seeing := _of_kind("look").filter(func(m: Marker3D) -> bool: return _sees_from(m, point))
	if seeing.is_empty():
		var toward := _lookout_toward(point)
		return toward if toward != at_spot else null
	var fresh := seeing.filter(func(m: Marker3D) -> bool: return not _blind.has(m))
	if not fresh.is_empty():
		seeing = fresh
	var score := func(m: Marker3D) -> float:
		var face: Vector3 = m.get_meta("face", Vector3.FORWARD)
		return _flat(face).normalized().dot(_flat(point - m.global_position).normalized())
	seeing.sort_custom(func(a: Marker3D, b: Marker3D) -> bool: return score.call(a) > score.call(b))
	if vary:
		seeing.sort_custom(func(a: Marker3D, b: Marker3D) -> bool:
			return _flat(a.global_position - global_position).length() < _flat(b.global_position - global_position).length())
		return seeing[randi() % mini(2, seeing.size())]
	return seeing[0]


## Where he stands at lookout `marker` when he isn't looking over the rail.
func _back_spot(marker: Marker3D) -> Vector3:
	return _rail_spot(marker, -stand_back) if kind_of(marker) == "look" else marker.global_position


## At a lookout: toward where he should be standing now, back by the stair core, or up at the rail, stepping from side
## to side.
func _stand(delta: float) -> Vector3:
	if at_spot == null or going_to != null or tower_spots.is_empty() or kind_of(at_spot) != "look":
		return Vector3.ZERO
	var to := _back_spot(at_spot) - global_position
	if _edge_left > 0.0:
		var face: Vector3 = at_spot.get_meta("face", Vector3.FORWARD)
		var corner := absf(face.x) > 0.1 and absf(face.z) > 0.1   # (less room to the side there)
		var side := _flat(face).normalized().cross(Vector3.UP) * sin(_edge_time * TAU / pace_time) * pace * (0.5 if corner else 1.0)
		to = _rail_spot(at_spot) + side - global_position
	to = _flat(to)
	return to.normalized() * minf(move_speed, to.length() / maxf(delta, 0.001)) if to.length() > 0.05 else Vector3.ZERO


## Calm: looks round as any sniper does, from where he should be standing.
func _scan(delta: float) -> Vector3:
	super(delta)
	return _stand(delta)


## In a fight at a lookout he steps up to the rail to shoot, and back from it.
func _fight(delta: float, sees: bool, to_target: Vector3, dist: float) -> Vector3:
	var move := super(delta, sees, to_target, dist)
	if at_spot == null or going_to != null or tower_spots.is_empty() or kind_of(at_spot) != "look":
		return move
	return _stand(delta)


## Up at the rail for `seconds`.
func _step_up_to_rail(seconds: float) -> void:
	if _edge_left <= 0.0:
		_edge_time = 0.0
	_edge_left = seconds
	_looked = true


## At a lookout in a fight: waits back from the rail until his next shot is ready, steps up, and is gone to another
## lookout edge_fight seconds later at most (_fire_at_target: sooner, once he has fired).
func _fight_from_lookout(delta: float) -> void:
	if _edge_left > 0.0:
		_edge_left -= delta
		_edge_time += delta
		if _edge_left <= 0.0:
			if not _can_see and not _blind.has(at_spot):
				_blind.append(at_spot)
			_leave_rail()
		return
	_fire_timer = maxf(_fire_timer - delta, aim_time)
	if _back_left <= 0.0 and _fire_timer <= aim_time + 0.1:
		_step_up_to_rail(edge_fight)


## Off to another lookout that can see who he's fighting; with none, back from the rail for a moment.
func _leave_rail() -> void:
	_edge_left = 0.0
	var spot := _fight_spot(_target.global_position if _can_see and _target != null else _last_seen, true)
	if spot != null:
		_go_to(spot)
	else:
		_back_left = randf_range(1.0, 1.8)


## Calm at a lookout (or inside, or on the balcony): his time there, maybe a short look over the rail, then on.
func _calm_at_spot(delta: float) -> void:
	if _edge_left > 0.0:
		_edge_time += delta
		if _spot <= 0.2 or _edge_time > edge_time_max + notice_time:   # (noticing someone: he keeps looking a bit)
			_edge_left -= delta
		if _edge_left > 0.0:
			return
		_spot_left = 0.0
	_spot_left -= delta
	if _spot_left > 0.0 or _cover_phase == Cover.HEALING:   # (patched up first)
		return
	if kind_of(at_spot) == "look" and not _looked and randf() < edge_chance:
		_step_up_to_rail(randf_range(edge_time_min, edge_time_max))
		return
	_go_to(_next_spot())


func _physics_process(delta: float) -> void:
	if state == State.DEAD or puppet:
		return
	_watch_with_spotters(delta)
	_hide_cooldown -= delta
	_fight_left -= delta
	if _back_left > 0.0:
		_back_left -= delta
		if _back_left <= 0.0 and going_to == null:
			var up := _fight_spot(_last_seen, true)   # (back up, from somewhere else)
			if up != null:
				_go_to(up)
	if state == State.ALERT:
		_fight_left = maxf(_fight_left, fight_memory * 0.6)   # (onto someone he can't see from here: he goes looking)
	if state == State.ENGAGE and _can_see:
		_fight_left = fight_memory
		_blind.clear()
	if going_to == null and not tower_spots.is_empty():
		if _move_in >= 0.0:
			_move_in -= delta
			if _move_in < 0.0:
				_answer_hit()
		var fighting := state == State.ENGAGE and _can_see
		var hunting := state == State.ENGAGE and _fight_left > 0.0
		if hunting:
			# (he doesn't give the fight up while he remembers it: he watches from side to side)
			_lost_sight_time = minf(_lost_sight_time, give_up_time * 0.9)
		if going_to != null:
			pass
		elif not fighting and not hunting:
			if state == State.ALERT and _edge_left > 0.0:
				_edge_time += delta
				move_and_collide(_stand(delta) * delta)   # (someone spotted: he keeps moving while he turns to them)
			elif state != State.ALERT:
				_calm_at_spot(delta)
		elif kind_of(at_spot) == "look":
			_fight_from_lookout(delta)
		else:
			_spot_left = minf(_spot_left, low_time_min) - delta
			if _spot_left <= 0.0 and not fighting and _move_in < 0.0:
				_leave_rail()   # (from inside or the balcony: back up to a lookout)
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
	elif state == State.ENGAGE and not _can_see and (tower_spots.is_empty() or _edge_left > 0.0):
		_fire_timer = maxf(_fire_timer, aim_time)   # (out of sight: the full aim again before the next shot)
	super(delta)


## Hit a moment ago: badly hurt, he ducks inside for a breath; otherwise he goes on fighting from another lookout that
## can see where the shot came from.
func _answer_hit() -> void:
	var from := _last_hit_from if _last_hit_from != Vector3.INF else _last_seen
	if _can_see and _target != null:
		from = _target.global_position
	_edge_left = 0.0
	if is_hurt() and _hide_cooldown <= 0.0:
		_hide_cooldown = hide_again
		var near := _of_kind("hide").filter(func(m: Marker3D) -> bool:
			return _flat(m.global_position - global_position).length() <= hide_near)
		if near.is_empty():
			_back_left = randf_range(hit_hide_min, hit_hide_max)
		else:
			_move_hide = true
			_go_to(near.pick_random())
		return
	var spot := _fight_spot(from, true)
	if spot != null:
		_go_to(spot)
	else:
		_back_left = randf_range(1.0, 1.8)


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
		_fight_left = maxf(_fight_left, 10.0)   # (he looks for them from his lookouts)
		if state in [State.IDLE, State.INVESTIGATE, State.SEARCH]:
			_alert(seen.global_position, reaction_time_far)
			if going_to == null and not tower_spots.is_empty() and _move_in < 0.0:
				var toward := _fight_spot(seen.global_position)
				if toward != null and not (at_spot != null and kind_of(at_spot) == "look" and _lookout_toward(seen.global_position) == at_spot
						and _sees_from(at_spot, seen.global_position)):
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
	_tick_reload(delta)
	var goal := _back_spot(going_to)
	var desired := _path_velocity(goal, fight_speed if state == State.ENGAGE else move_speed)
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
		_fire_timer = maxf(_fire_timer - delta, 0.0)   # (above, _update_shooting counts it)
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
		_fire_timer = maxf(_fire_timer, 0.2 if sidearm_out else aim_time)   # (a full aim from the new spot)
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


func _try_flank(_to_target: Vector3, _dist: float, _side := 0.0, _longest := 30.0) -> bool:
	return false


## His pistol's empty: he reloads on the move (no cover run or sidestep, as above).
func _start_reload() -> void:
	_reload_left = RELOAD_TIME
	_hold_fire()


## A grenade up here (0.41.3): off to a lookout on another side.
func notice_grenade(grenade: Grenade) -> void:
	if tower_spots.is_empty():
		super(grenade)
	elif state != State.DEAD and not puppet and going_to == null:
		_go_to(_lookout_away_from(grenade.global_position))


func _on_damaged(amount: int, source_position: Vector3) -> void:
	super(amount, source_position)
	if puppet or health.is_dead:
		return
	_fight_left = fight_memory
	if _target == null or not _can_see:
		_last_seen = source_position   # (he knows where the shot came from)
	if going_to != null or _move_in >= 0.0 or _back_left > 0.0 or tower_spots.is_empty() or at_spot == null:
		return
	if kind_of(at_spot) == "hide":
		_spot_left = 0.0   # (found him in there: back out to a lookout)
	elif kind_of(at_spot) == "look" and (_can_see or _sees_from(at_spot, source_position)) and not (is_hurt() and _hide_cooldown <= 0.0):
		_move_in = fire_back_limit   # (he can see them from here: he fires back first)
		if _edge_left <= 0.0:
			_step_up_to_rail(edge_fight)
		_shoot_first = true
	else:
		_move_in = move_after_hit


## Out with the pistol (the rifle's numbers kept to put back).
func _draw_sidearm() -> void:
	_calm_left = 4.0
	if sidearm_out:
		return
	sidearm_out = true
	_rifle = {"carried_gun": carried_gun, "shot_damage": shot_damage, "burst_size": burst_size,
		"burst_cooldown_min": burst_cooldown_min, "burst_cooldown_max": burst_cooldown_max, "aim_time": aim_time, "reloads": reloads,
		"first_shot_accuracy_mult": first_shot_accuracy_mult, "shot_sound": shot_sound, "shot_pitch": shot_pitch}
	shot_damage = sidearm_damage
	burst_size = sidearm_burst
	burst_cooldown_min = sidearm_cooldown
	burst_cooldown_max = sidearm_cooldown
	aim_time = 0.2
	first_shot_accuracy_mult = sidearm_first_shot
	reloads = true
	_mag_left = -1   # (full each time he draws it)
	_fire_timer = minf(_fire_timer, 0.3)
	_show_gun(sidearm)


## The rifle back (nobody close for a few seconds, settled on a perch).
func _holster() -> void:
	if not sidearm_out:
		return
	sidearm_out = false
	for stat: String in _rifle:
		set(stat, _rifle[stat])
	_reload_left = 0.0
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


## Fired: now he moves (a moment later, so you see where the shot came from).
func _fire_at_target(dist: float) -> void:
	super(dist)
	if sidearm_out or tower_spots.is_empty() or at_spot == null or going_to != null:
		return
	_shoot_first = false
	_move_in = move_after_shot if _move_in < 0.0 else minf(_move_in, move_after_shot)


## His rifle's head hits do head_mult (the pistol's are a scav's).
func _hit_target() -> void:
	if sidearm_out:
		var full := shot_damage
		shot_damage = roundi(full * ItemDB.falloff_mult(ItemDB.ITEMS[sidearm]["falloff"], global_position.distance_to(_target.global_position)))
		super()
		shot_damage = full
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
