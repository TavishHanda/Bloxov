extends "res://scripts/scav_movement.gd"
## The AI in a fight: the tactics brain, cover and peeking, flanking, suppressing, shooting, melee and healing.

const BASH_SOUND := preload("res://audio/swing.wav")
const HEAL_SOUND := preload("res://audio/items/heal_start.wav")
## Of its hits on a player, this share land on the head (0.14.2: the helmet takes those, the armor the rest). The
## damage is the same either way: AI don't get headshot damage.
const HEAD_HIT_CHANCE := 0.15
var _fire_timer := 0.0
var _shots_left := 0
var _flinch_left := 0.0
var _melee_cooldown_left := 0.0
var _cover_point := Vector3.ZERO
var _cover_hold_left := 0.0
## Heals left this life, and time left on the current heal.
var _heals_left := 0
var _heal_left := 0.0
## How long since it last had a line of sight to its target (for patching up once things go quiet).
var _unseen_time := 0.0
## > 0 while winding up a bash.
var _windup_left := 0.0
var _lunge_left := 0.0
var _muzzle_flash_time := 0.0
## Times it has been hit (sent to puppets so they flash when it goes up).
var hits_taken := 0

## Online (0.7.8): the AI runs on the server; each player sees a puppet copy that only shows what the server's
## scav does (moved by net_push, no thinking of its own). The server sends net_capture() and these events.
signal fired(end: Vector3)
signal bash_started


## Out of the fight (its target died or left, it was called home): a bash it was winding up is dropped too, or it stays
## leaning back, never patches up and carries on with the bash in its next fight.
func _set_state(new_state: State) -> void:
	if new_state != State.ENGAGE:
		_windup_left = 0.0
	if new_state == State.IDLE and _reload_left <= 0.0:
		_mag_left = -1   # (calm again: its gun is topped up)
	super(new_state)


## Rifle-butt bash: wind up (visible), then hit if the target is still in reach.
func _update_melee(delta: float, dist: float) -> void:
	if _windup_left <= 0.0:
		_windup_left = melee_windup
		bash_started.emit()
		_hold_fire()
		net_bash_started()
		return
	_windup_left -= delta
	if _windup_left > 0.0:
		return
	_melee_cooldown_left = melee_cooldown
	_lunge_left = 0.15
	if dist <= melee_range + 0.5 and not _door_in_way(_target.global_position + Vector3(0, 1.2, 0)):
		var rival := _target as Scav
		if rival != null:
			rival.take_bash_from(self, melee_damage, melee_shove)   # (another AI, 0.36.10)
		else:
			_target.take_bash(melee_damage, global_position, melee_shove, melee_aim_block)
var _tactic_time := 0.0
## STAND: how long it trades shots in the open before looking for cover (or a flank) again.
var _stand_time := 0.0
## Got shot since it last decided (makes a plan in the open rethink).
var _hit_since_decide := false
## Its last plan in the open was standing and shooting (so next it moves to cover: shoot first, then cover).
var _stood_last := false
## never_cover AI: how long this chase lasts before a break, whether it's on a break, and where it's stepping to.
var _chase_burst := 0.0
var _chase_break := false
var _pausing := false
var _reposition_to := Vector3.INF
var _suppress_at := Vector3.ZERO
## Moving to cover after trading shots in the open: strafes there still shooting (0.12.37).
var _strafe_to_cover := false
## A quick sidestep after getting shot in the open (the only sideways move it makes there).
var _dodge_left := 0.0
## When it set off to cover or round a flank: how far off you were (INF if it couldn't see you) and where you were.
var _move_seen_from := INF
var _move_target_from := Vector3.ZERO


## Boss tactics (0.40.47): which way it's weaving and for how long, when it gives its men orders again, and whether it
## has made up its mind about the corner you went behind.
const WEAVE_MIN := 0.6
const WEAVE_MAX := 1.3
## The longest way round to the corner you're behind (meters): a few seconds, so it never seems to walk off.
const CORNER_FLANK_WALK := 14.0
## The longest way round to your side for a hunter (`circles`).
const CIRCLE_WALK := 22.0
## How long a commander (`stand_off`) waits for you to show while his guards go in (seconds).
const HANG_BACK := 8.0
var _weave_side := 1.0
var _weave_left := 0.0
var _orders_left := 0.0
var _corner_done := false


## `move` with a share of its speed going sideways (bosses, `weave`); as it was for everyone else. `speed`: how fast it
## moves in all.
func _weaving(delta: float, move: Vector3, to_target: Vector3, speed: float) -> Vector3:
	if weave <= 0.0 or holds_position:
		return move
	_weave_left -= delta
	if _weave_left <= 0.0:
		_weave_left = randf_range(WEAVE_MIN, WEAVE_MAX)
		_weave_side = -_weave_side
	var side := _flat(to_target).normalized().cross(Vector3.UP) * _weave_side
	if _blocked(side) or not _floor_at(side):
		_weave_side = -_weave_side
		side = -side
		if _blocked(side) or not _floor_at(side):
			return move
	return move * sqrt(1.0 - weave * weave) + side * speed * weave


## Trading shots, but on the stairs (owner, 2026-12-25: "a lot of fights happen around the stairways because of where
## people stand and how they react"): it keeps firing and walks off them (`keeps_off_stairs`).
func _fight_off_stairs() -> void:
	if tactic == Tactic.STAND and not holds_position and on_stairs():
		_reposition_to = _way_off_stairs()


## Too close for a commander (`stand_off`): a step back, if there's room behind him.
func _back_off(to_target: Vector3, dist: float) -> Vector3:
	if dist >= stand_off.x:
		return Vector3.ZERO
	var back := -_flat(to_target).normalized()
	if _blocked(back) or not _floor_at(back) or _strays_from_guards(global_position + back * 2.0):
		return Vector3.ZERO
	return back * move_speed * push_speed


## Walkable floor a step away toward `dir` (so weaving never takes it off a ledge).
func _floor_at(dir: Vector3) -> bool:
	var at := global_position + dir * 0.9
	var spot := AINav.closest(self, at)
	return spot == Vector3.ZERO or (_flat(spot - at).length() < 0.35 and absf(spot.y - global_position.y) < 0.6)


## Sends its men round your sides (bosses, `orders_every`): the two nearest that are free to go, one each way.
func _give_orders(delta: float) -> void:
	_orders_left -= delta
	if orders_every <= 0.0 or not _has_followers or _orders_left > 0.0:
		return
	_orders_left = orders_every
	var free: Array[Scav] = []
	for node in RaidScope.nodes(self, &"enemies"):
		var man := node as Scav
		if man != null and man.leader == self and man.state == State.ENGAGE and man._target == _target and not man._opening \
				and not man.is_hurt() and man._cover_phase in [Cover.NONE, Cover.HOLDING]:
			free.append(man)
	free.sort_custom(func(a: Scav, b: Scav) -> bool:
		return global_position.distance_to(a.global_position) < global_position.distance_to(b.global_position))
	var side := 1.0 if randf() < 0.5 else -1.0
	var sent := false
	for man: Scav in free.slice(0, 2):
		var to_target := _target.global_position - man.global_position
		if man._try_flank(to_target, _flat(to_target).length(), side):
			side = -side
			sent = true
	if sent:
		_bark("push")


## You just went behind something (bosses, `corner_fire`): it fires at that corner a moment.
func _try_corner_fire() -> bool:
	if corner_fire <= 0.0 or _corner_done or _lost_sight_time > 1.0 or global_position.distance_to(_suppress_at) > _fire_reach() * 0.8:
		return false
	_corner_done = true
	var at := _suppress_at + Vector3(0, 1.1, 0)
	if _door_in_way(at) or not _has_line_to(at):
		return false
	_suppress_left = corner_fire * randf_range(0.7, 1.3)
	_fire_timer = minf(_fire_timer, 0.15)
	return true


## Then, sometimes, it comes round another way (bosses, `corner_flank`), not at the corner you're watching.
func _try_corner_flank() -> bool:
	if corner_flank <= 0.0 or not _corner_done or _target == null or _lost_sight_time > track_time or randf() >= corner_flank:
		return false
	var to_target := _target.global_position - global_position
	if _flat(to_target).length() > track_range or not _try_flank(to_target, _flat(to_target).length(), 1.0 if randf() < 0.5 else -1.0, CORNER_FLANK_WALK):
		return false
	if _strays_from_guards(_cover_point):
		_cover_phase = Cover.NONE   # (Bon: not away from his guards, 0.21.18)
		return false
	return true


func _fight(delta: float, sees: bool, to_target: Vector3, dist: float) -> Vector3:
	_tactic_time += delta
	_no_rush_left -= delta
	_dodge_left -= delta
	_prep_left = maxf(_prep_left - delta, 0.0)
	if (not sees and _lost_sight_time < track_time and _target != null and is_instance_valid(_target)
			and dist < track_range):
		_last_seen = _target.global_position   # still knows where you are for a few seconds after losing sight
	# A bash wound up but cut off (lost sight, off to cover): dropped, not frozen half-done (0.40.28: a frozen
	# wind-up blocked healing for the rest of the raid and landed later from any range).
	if _windup_left > 0.0 and (not sees or _cover_phase != Cover.NONE):
		_windup_left = 0.0
	if sees:
		_fled_left = 0.0
		_suppress_left = 0.0
		_may_suppress = true
		_last_seen = _target.global_position
		_suppress_at = _last_seen   # (pinning you down: where it last SAW you, not where it knows you went)
		_lost_sight_time = 0.0
		_spot = 0.0
		_corner_done = false
		_give_orders(delta)
	if perch_ducks and _duck_on_perch(delta, sees, to_target, dist):
		return _perch_move
	# The cover plans (cover + peeking, flanking, falling back to heal) run their own steps until they end.
	# (0.40.28: what it saw is noted above first, so it never pins down a spot it saw you leave long ago.)
	if _cover_phase != Cover.NONE:
		var move := _update_cover(delta, sees, to_target, dist)
		if _cover_phase == Cover.NONE:
			tactic = Tactic.NONE   # done: decide again next frame
			_hit_since_decide = false   # (a hit during the cover plan was answered by it: not "sniped" later)
		return move
	if sees:
		# Reflexes.
		if _windup_left > 0.0 or (dist < melee_range and _melee_cooldown_left <= 0.0):
			_face(to_target, delta)
			_update_melee(delta, dist)
			return Vector3.ZERO
		if dist < min_distance:
			_face(to_target, delta)
			_update_shooting(delta, dist)
			return _clear_of_walls(-to_target.normalized() * move_speed * 0.7)
	else:
		_lost_sight_time += delta
	if tactic == Tactic.NONE or _should_rethink(sees, dist):
		_decide(sees, to_target, dist)
		_fight_off_stairs()
		if _cover_phase != Cover.NONE:
			return _update_cover(delta, sees, to_target, dist)
	match tactic:
		Tactic.STAND:
			# Trades shots where it stands; the only sideways move is a quick dodge right after being hit.
			_face(to_target, delta)
			_update_shooting(delta, dist)
			if _reposition_to != Vector3.INF:
				if _arrived(_reposition_to):
					_reposition_to = Vector3.INF
				else:
					return _path_velocity(_reposition_to, move_speed * push_speed)
			if weave > 0.0:
				return _weaving(delta, _back_off(to_target, dist), to_target, move_speed * push_speed)
			if _dodge_left > 0.0 and not holds_position:
				return _clear_of_walls(to_target.normalized().cross(Vector3.UP) * _dodge_dir * move_speed * 0.8)
			return Vector3.ZERO
		Tactic.PUSH:
			# (0.40.28: like CHASE, where the path bends it faces where it's going and holds fire: no sideways or
			# backwards walking across your view, 0.12.28.)
			_take_turn()
			var push_move := _path_velocity(_target.global_position, move_speed * push_speed)
			if push_move.length() > 0.1 and _flat(push_move).normalized().dot(_flat(to_target).normalized()) < 0.5:
				_face(push_move, delta)
				_hold_fire()
			else:
				_face(to_target, delta)
				_update_shooting(delta, dist)
				push_move = _weaving(delta, push_move, to_target, move_speed * push_speed)
			return push_move
		Tactic.CHASE:
			# Walks straight at you shooting. Where the path bends round something it faces where it's going and
			# holds fire for those steps, so it never walks sideways across your view.
			_take_turn()
			var chase_move := _path_velocity(_target.global_position, move_speed * push_speed)
			if chase_move.length() > 0.1 and _flat(chase_move).normalized().dot(_flat(to_target).normalized()) < 0.5:
				_face(chase_move, delta)
				_hold_fire()
			else:
				_face(to_target, delta)
				_update_shooting(delta, dist)
				chase_move = _weaving(delta, chase_move, to_target, move_speed * push_speed)
			return chase_move
		Tactic.ADVANCE:
			_hold_fire()
			if holds_position:
				_face(to_target, delta)
				return Vector3.ZERO
			return _close_in(delta, _target.global_position, to_target)
		Tactic.SUPPRESS:
			# Pinning you down: keeps firing at where you ducked out of sight.
			_suppress_left -= delta
			_face(_flat(_suppress_at - global_position), delta)
			_update_shooting(delta, global_position.distance_to(_suppress_at), true)
			return Vector3.ZERO
		Tactic.PURSUE:
			if _rush_to != Vector3.INF:
				return _rush_sniper(delta, sees, to_target, dist)
			# Ran off from a sniper it can't fight: stays hidden, watching that way, until FLEE_TIME is up.
			if _fled_left > 0.0:
				_fled_left -= delta
				_face(_flat(_last_seen - global_position), delta)
				_lost_sight_time = 0.0
				return Vector3.ZERO
			# Keeps in from someone that far off (`shelter`): waits for them to show, then goes back to its building.
			if shelter and _flat(_last_seen - global_position).length() > SHELTER_RANGE:
				if _lost_sight_time > give_up_time:
					_set_state(State.IDLE)
					_wander_dir = Vector3.ZERO
					_wander_time = 0.0
					_wary_left = wary_time
					return Vector3.ZERO
				return _wait_for_target(delta)
			# Lost sight: go to where it last saw you (it doesn't know where you went), then search.
			if _holding_aim():
				_face(_flat(_corner_at - global_position), delta)
				return Vector3.ZERO
			if _arrived(_last_seen) or _lost_sight_time > give_up_time:
				_set_state(State.SEARCH)
				_start_hunt()
				_bark("lost", 0.6)
				return Vector3.ZERO
			if stand_off.y > 0.0 and _has_followers and _lost_sight_time < HANG_BACK and _flat(_last_seen - global_position).length() <= stand_off.y:
				return _wait_for_target(delta)   # (the commander: his guards go in)
			if holds_position or is_hurt() or _strays_from_guards(_last_seen):   # (badly hurt: it doesn't come after you, it waits for you to show; Bon: not away from his guards)
				return _wait_for_target(delta)
			if _flat(_last_seen - global_position).length() > shoot_range:
				return _close_in(delta, _last_seen, _flat(_last_seen - global_position))
			if not _my_turn():
				return _wait_for_target(delta)   # (someone else is going in after you: it covers that corner)
			_take_turn()
			var move := _path_velocity(_last_seen, move_speed)
			_face(move, delta)
			return move
	return Vector3.ZERO


## Whether the current plan no longer fits (something real changed).
func _should_rethink(sees: bool, dist: float) -> bool:
	match tactic:
		Tactic.STAND:
			return (not sees or dist > shoot_range or _can_push(dist) or _tactic_time > _stand_time
				or (_hit_since_decide and _dodge_left <= 0.0 and _tactic_time > 1.0)
				or (not _pausing and _can_chase(dist) and dist > chase_stop + 3.0))
		Tactic.CHASE:
			# (Getting hit doesn't stop it: it keeps coming.)
			if never_cover and _tactic_time > _chase_burst:
				_chase_break = true
				return true
			return not sees or not _can_chase(dist) or dist <= chase_stop or _can_push(dist)
		Tactic.PUSH:
			return not sees or not _can_push(dist)
		Tactic.ADVANCE:
			return not sees or dist <= shoot_range
		Tactic.SUPPRESS:
			return sees or _suppress_left <= 0.0
		Tactic.PURSUE:
			if _rush_to != Vector3.INF:
				return sees and dist <= shoot_range - RUSH_MARGIN   # (well into range first: a hit would knock it back out)
			# (A boss sniped again while it goes about its business: it answers that, 0.40.57.)
			return sees or (_hit_since_decide and _tactic_time > 1.0 and _sniped_boss(dist))
	return true


## Sniped from out of its range: how long it stays hidden after running off before it goes looking (seconds).
const FLEE_TIME := 20.0
var _fled_left := 0.0

## A never_cover boss sniped from beyond its range (0.40.57, owner: Raijin "was just literally standing still outside,
## taking all the shots", then picked "come at you, or get out of sight"): it runs to the nearest spot on the way to you
## it can shoot from; with none it can walk to (or you still out of its range or view there), it gets out of your sight
## and lies low, as other AI do. RUSH_WALK: the longest run it makes (meters); RUSH_MARGIN: how far inside its range it goes.
const RUSH_WALK := 60.0
const RUSH_MARGIN := 12.0
## With nowhere to hide close by, it looks this far.
const BOSS_HIDE_RADIUS := 40.0
var _rush_to := Vector3.INF
var _rush_left := 0.0
## Rushed and it didn't work: hides instead of rushing until this runs out.
var _no_rush_left := 0.0


func _sniped_boss(dist: float) -> bool:
	return never_cover and not holds_position and _target != null and is_instance_valid(_target) and dist > _fire_reach()


## Where on its way to you it comes inside its range, INF if it can't get there (no way, too far a run, out of its area).
func _rush_spot() -> Vector3:
	var goal: Vector3 = _target.global_position
	var points := AINav.path(self, global_position, goal)
	var walked := 0.0
	for i in range(1, points.size()):
		walked += points[i].distance_to(points[i - 1])
		var reach := shoot_range - RUSH_MARGIN
		if _flat(goal - points[i]).length() <= reach:
			# (Paths have long straight legs: the spot is where this leg crosses into range.)
			var spot := points[i]
			for step in range(1, 11):
				var at := points[i - 1].lerp(points[i], step / 10.0)
				if _flat(goal - at).length() <= reach:
					spot = at
					break
			walked -= spot.distance_to(points[i])
			if walked > RUSH_WALK or _strays_from_guards(spot) or (stays_home and not _near_home(spot)):
				return Vector3.INF
			return spot
		if walked > RUSH_WALK:
			return Vector3.INF
	return Vector3.INF


## Running at whoever sniped it, firing as soon as it can. Seeing you well in range ends it (_should_rethink).
func _rush_sniper(delta: float, sees: bool, to_target: Vector3, dist: float) -> Vector3:
	_rush_left -= delta
	_lost_sight_time = 0.0
	if _arrived(_rush_to) or _rush_left <= 0.0:
		_rush_to = Vector3.INF
		_no_rush_left = FLEE_TIME
		_hold_fire()
		return Vector3.ZERO
	var move := _path_velocity(_rush_to, move_speed * push_speed)
	if sees and dist <= shoot_range and _flat(move).normalized().dot(_flat(to_target).normalized()) >= 0.5:
		_face(to_target, delta)
		_update_shooting(delta, dist)
	else:
		_face(move, delta)
		_hold_fire()
	return move


## Picks the plan, in order: lost you: pin you down (if a friend can flank) or go after you; too far: move up;
## you're reloading or healing: push; otherwise get to cover (sometimes flank in a lull), and only with no cover
## anywhere near, trade shots in the open. Badly hurt it never pushes or flanks, and it never runs away: it
## repositions to cover and keeps fighting (0.12.32, owner), patching up once the fight goes quiet.
func _decide(sees: bool, to_target: Vector3, dist: float) -> void:
	_tactic_time = 0.0
	_rush_to = Vector3.INF
	var was_hit := _hit_since_decide
	_hit_since_decide = false
	_pausing = false
	_reposition_to = Vector3.INF
	if _run_to_shelter(sees or was_hit, dist):
		_opening = false
		tactic = Tactic.COVER
		return
	if not sees:
		_chase_break = false
		# Sniped from beyond its own range, with no way to shoot back (0.15.26, owner): it runs off somewhere farther
		# away that the shooter can't see, then lies low for a while (FLEE_TIME) before it goes looking.
		# (A boss runs at you instead if it can get in range, and hides anywhere you can't see, 0.40.57.)
		var boss := _sniped_boss(dist)
		# (0.41.62: not at someone the fog hides, though: then he only gets out of sight.)
		if was_hit and boss and _no_rush_left <= 0.0 and not _fogged(_target.global_position):
			_rush_to = _rush_spot()
			if _rush_to != Vector3.INF:
				_last_seen = _target.global_position
				_rush_left = AINav.path_length(AINav.path(self, global_position, _rush_to)) / maxf(move_speed * push_speed, 0.5) * 1.5 + 2.0
				tactic = Tactic.PURSUE
				_bark("push")
				return
		if was_hit and _target != null and dist > _fire_reach() and not holds_position:
			var away := _find_cover(HIT_COVER_RADIUS) if not boss else Vector3.INF   # (0.41.34: right beside it first)
			if away == Vector3.INF:
				away = _find_cover(cover_search_radius * 2.0, 0.0 if boss else 8.0)
			if away == Vector3.INF and boss:
				away = _find_cover(BOSS_HIDE_RADIUS)
			if away != Vector3.INF:
				_cover_point = away
				_cover_low = _found_low
				_cover_phase = Cover.MOVING
				_peeks_left = 0
				_peek_point = global_position
				_note_move_start()
				_bark("cover", 0.35)
				_fled_left = FLEE_TIME
				tactic = Tactic.COVER
				return
		if shelter and dist > SHELTER_RANGE and _in_the_open():
			tactic = Tactic.PURSUE   # (out of your sight: it doesn't stand out here firing at a corner)
		elif _suppress_left > 0.0 or _try_suppress() or _try_corner_fire():
			tactic = Tactic.SUPPRESS
		elif _try_corner_flank():
			tactic = Tactic.FLANK
		else:
			tactic = Tactic.PURSUE
		return
	if dist > shoot_range:
		tactic = Tactic.ADVANCE
		return
	# Opening volley (0.17.9, owner): the first thing it does in a fight it can see you in is stand and shoot,
	# before any push, flank or cover run. Badly hurt it still goes for cover first.
	if _opening:
		_opening = false
		if not is_hurt():
			_stood_last = true
			_pausing = true   # (holds its ground for the volley even in chase range)
			tactic = Tactic.STAND
			_stand_time = randf_range(2.0, 3.0)
			_fire_timer = minf(_fire_timer, aim_time)
			return
	if _can_push(dist):
		tactic = Tactic.PUSH
		_bark("push")
		return
	# In range to really hurt you: mostly it comes at you (a flank in a lull still counts), sometimes cover first.
	if _chase_break:
		# A break between chases (never_cover AI, owner): stands and fires, or steps aside firing, then comes on.
		_chase_break = false
		if circles > 0.0 and randf() < circles and _try_flank(to_target, dist, 1.0 if randf() < 0.5 else -1.0, CIRCLE_WALK):
			if not _strays_from_guards(_cover_point):
				tactic = Tactic.FLANK
				return
			_cover_phase = Cover.NONE
		_pausing = true
		_stood_last = true
		tactic = Tactic.STAND
		_stand_time = randf_range(chase_pause_min, chase_pause_max)
		_fire_timer = minf(_fire_timer, 0.15)   # (owner: never just standing there: it opens fire right away)
		if randf() < reposition_chance:
			_reposition_to = _side_step(to_target)
		return
	if _can_chase(dist) and dist > chase_stop:
		if _since_threat > lull_time and dist >= close_fight_range and randf() < flank_chance:
			_try_flank(to_target, dist)
			if _cover_phase == Cover.FLANKING:
				tactic = Tactic.FLANK
				return
			_cover_phase = Cover.NONE   # (no hidden flank spot: it took cover instead; chase or cover rolls below)
		if never_cover or randf() >= chase_cover_chance or _cover_cooldown_left > 0.0:
			if tactic != Tactic.CHASE:
				_bark("push", 0.4)
			tactic = Tactic.CHASE
			_chase_burst = randf_range(chase_burst_min, chase_burst_max)
			return
	# Its first instinct is to shoot (0.12.36, owner: in the open they still ran first): a healthy AI that wasn't
	# just trading shots stands and fires for a couple of seconds before it moves to cover. Badly hurt, cover first.
	if not is_hurt() and tactic != Tactic.STAND and not _stood_last:
		_stood_last = true
		tactic = Tactic.STAND
		_stand_time = randf_range(2.0, 3.0)
		return
	var from_the_open := _stood_last and dist > chase_range
	_stood_last = false
	_strafe_to_cover = false
	if not holds_position and _cover_cooldown_left <= 0.0:
		# Up close (inside a building, round a corner) its first instinct is to shoot back: it only ducks into cover
		# that's a step or two away (0.12.30, owner: one ran around looking for cover while he shot it).
		if dist < close_fight_range:
			_try_take_cover(close_cover_radius)
		elif _since_threat > lull_time and randf() < flank_chance and not is_hurt():
			_try_flank(to_target, dist)   # (takes cover instead if there's no hidden spot to flank to)
		else:
			# (0.40.35, owner: just shot, it doesn't walk off to cover a long way away: close cover or it fights)
			_try_take_cover(HIT_COVER_RADIUS if was_hit else -1.0)
		if _cover_phase != Cover.NONE:
			tactic = Tactic.FLANK if _cover_phase == Cover.FLANKING else Tactic.COVER
			_strafe_to_cover = from_the_open and _cover_phase == Cover.MOVING
			return
	# No cover within a few steps (0.41.34, owner: "if theres no cover near them it just makes them run away and dumb"):
	# it keeps shooting, on the move from spot to spot.
	tactic = Tactic.STAND
	_stand_time = randf_range(2.0, 3.0) * (0.5 if is_hurt() else 1.0)   # badly hurt: looks for cover again sooner
	if not holds_position and not never_cover and _reload_left <= 0.0:
		_reposition_to = _side_step(to_target)


## Moving from spot to spot shooting, it stays about this near where it began (meters).
const STEP_ROOM := 5.0
var _step_side := 1.0 if randf() < 0.5 else -1.0
var _step_home := Vector3.INF
var _stepped_at := -INF


## A spot a few meters to one side (and a little closer) it can walk to while firing, or INF if there's none.
func _side_step(to_target: Vector3) -> Vector3:
	var forward := _flat(to_target).normalized()
	var right := forward.cross(Vector3.UP)
	if never_cover:
		_step_side = 1.0 if randf() < 0.5 else -1.0
	else:
		# (0.41.34: on the same way for a step or two, then back: not a new side every time, and it doesn't wander off.)
		if _alive_time - _stepped_at > 6.0 or _flat(global_position - _step_home).length() > STEP_ROOM * 2.0:
			_step_home = global_position
		_stepped_at = _alive_time
		if _flat(global_position + right * _step_side * 4.0 - _step_home).length() > STEP_ROOM:
			_step_side = -_step_side
	if not never_cover and _crowded(global_position - right * _step_side * 4.0) < _crowded(global_position + right * _step_side * 4.0):
		_step_side = -_step_side   # (0.41.110: away from a friend, not into them)
	for s: float in [_step_side, -_step_side]:
		var spot := _stop_spot(global_position + right * s * 4.0 + forward * (0.0 if is_hurt() and not never_cover else 1.0))
		if spot != Vector3.ZERO and _flat(spot - global_position).length() > 2.0:
			_step_side = s
			return spot
	return Vector3.INF


## You're reloading or healing and it's not hurt: worth rushing you.
func _can_push(dist: float) -> bool:
	return (_target_busy() and dist > stand_off.y and _reload_left <= 0.0 and not holds_position and not is_hurt() and dist > min_distance + 2.0
		and not _leashed_from_target() and _my_turn())


## Close enough to really hurt you, and fit and free to come after you.
func _can_chase(dist: float) -> bool:
	return dist <= chase_range and dist > stand_off.y and _reload_left <= 0.0 and not holds_position and not is_hurt() and not _leashed_from_target() and _my_turn()


## Only one enemy at a time comes at a player, with a breather in between (0.41.34, PushTurns). Bosses come when they
## like, and against another AI there are no turns.
func _my_turn() -> bool:
	return never_cover or not _target is Player or PushTurns.free_for(self, _target)


func _take_turn() -> void:
	if not never_cover and _target is Player:
		PushTurns.take(self, _target)


## Bon out at the end of his guard leash with you farther on (0.21.18): he holds there instead of coming after you.
func _leashed_from_target() -> bool:
	return _target != null and is_instance_valid(_target) and _strays_from_guards(_target.global_position)


## Too far away to shoot (e.g. you're up on a hill): it moves up cover to cover (0.12.7, owner: they went into
## cover, then just walked at him in the open). With no cover ahead it waits where it is, out of sight if it can.
func _close_in(delta: float, goal: Vector3, to_goal: Vector3) -> Vector3:
	if _strays_from_guards(goal):
		_face(to_goal, delta)
		return Vector3.ZERO   # (Bon: holds at his guard leash, 0.21.18)
	if shelter and to_goal.length() > SHELTER_RANGE:
		# Someone it can't reach with its gun: out of their sight, not over to them.
		# (0.41.74: only past SHELTER_RANGE, like the rest of keeping in. A shotgun reaches 22 m: from there to 30 m
		# it stood in the open looking at you. And with nothing to hide behind close by, it looks farther.)
		_face(to_goal, delta)
		if _can_see and _cover_cooldown_left <= 0.0:
			_try_take_cover()
			if _cover_phase == Cover.NONE:
				_try_take_cover(cover_search_radius * 2.0)
		return Vector3.ZERO
	_advance_check_left -= delta
	if _advance_check_left <= 0.0 and not never_cover:
		_advance_check_left = 0.6
		var spot := _find_advance_cover(goal)
		if spot != Vector3.INF:
			_cover_point = spot
			_cover_low = false
			_cover_phase = Cover.MOVING
			_strafe_to_cover = false
			_peek_point = Vector3.INF
			_peeks_left = 0
			_note_move_start()
			return _path_velocity(spot, move_speed)
		if _can_see and _cover_cooldown_left <= 0.0:
			_try_take_cover()   # nothing closer: at least get out of your sight
			if (_cover_phase == Cover.MOVING
					and _flat(_cover_point - goal).length() > _flat(global_position - goal).length() + 1.0):
				_cover_phase = Cover.NONE   # (0.40.35, owner: closing in, it never backs away to hide)
			if _cover_phase != Cover.NONE:
				return Vector3.ZERO
	_face(to_goal, delta)
	if _can_see and _lost_sight_time <= 0.0 and (never_cover or _no_cover_around()):
		# Out in the open with nowhere to hide: rush straight in.
		return _path_velocity(goal, move_speed)
	return Vector3.ZERO


## True when it already checked and there's no cover near here worth going to.
func _no_cover_around() -> bool:
	return _cover_cooldown_left > 0.0 and _cover_phase == Cover.NONE


## The next spot of cover toward `goal`: a few meters closer to it and out of its view, or INF if there's none.
func _find_advance_cover(goal: Vector3) -> Vector3:
	var eyes := goal + Vector3(0, 1.6, 0)
	if _target != null and _can_see:
		eyes = _target.eye_position()
	var to_goal := _flat(goal - global_position)
	var dist := to_goal.length()
	if dist < 1.0:
		return Vector3.INF
	var forward := to_goal / dist
	var space := get_world_3d().direct_space_state
	var best := Vector3.INF
	var best_left := dist - 5.0   # must gain at least 5 m
	for radius in [8.0, 13.0, 18.0]:
		for i in 7:
			var dir := forward.rotated(Vector3.UP, deg_to_rad(-60.0 + i * 20.0))
			var spot := _stop_spot(global_position + dir * radius)
			if spot == Vector3.ZERO:
				continue
			var left := _flat(goal - spot).length()
			if left >= best_left or left < shoot_range * 0.5 or _crowded(spot) > 0.0:
				continue   # (0.41.110: nor beside a friend)
			var query := PhysicsRayQueryParameters3D.create(eyes, spot + Vector3(0, 1.3, 0), 1)
			if space.intersect_ray(query).is_empty():
				continue  # it would be in view there
			var way := AINav.path(self, global_position, spot)
			if AINav.path_length(way) > radius * 1.6 or not _gets_to(way, spot):
				continue
			best = spot
			best_left = left
	return best


## Looks for a walkable spot nearby that the target can't see; starts moving there if it finds one.
func _try_take_cover(radius := -1.0) -> void:
	_strafe_to_cover = false
	_run_and_gun = false
	_to_room = false
	_run_check_left = RUN_CHECK
	_runs_shooting = run_fire > 0.0 and randf() < run_fire
	_run_burst_left = 0.0
	_run_quiet_left = randf_range(0.2, 0.5) if _runs_shooting else 0.0
	_cover_cooldown_left = cover_cooldown
	if never_cover or _target == null:
		return
	# Where it could shoot back instead, only cover it's almost at (0.41.34, owner: "only make them go back behind cover
	# if they are like very close to it").
	if radius < 0.0 and _target != null and global_position.distance_to(_target.global_position) <= shoot_range:
		radius = HIT_COVER_RADIUS
	var spot := _find_cover(radius)
	if spot != Vector3.INF:
		_cover_point = spot
		_cover_low = _found_low
		_cover_phase = Cover.MOVING
		_note_move_start()
		_bark("cover", 0.35)
		# Where it stands now can see you: that's where it peeks out from (not from the stairs: a step out of its cover).
		_peek_point = global_position if not on_stairs() else _peek_by(spot)
		# (Too far to shoot back from there: no point peeking out, it moves up cover to cover instead.)
		_peeks_left = peeks if _peek_point != Vector3.INF and _target != null and global_position.distance_to(_target.global_position) <= shoot_range else 0
		if _target != null and _can_chase(global_position.distance_to(_target.global_position)):
			_peeks_left = mini(_peeks_left, 1)   # in chase range: one peek, then it comes after you
	else:
		_cover_cooldown_left = 3.0  # nothing nearby: keep fighting, look again soon


## Caught in the open by someone more than SHELTER_RANGE away (`shelter`, 0.40.66): off at a run to whichever is the
## shorter way, cover or the nearest building, shooting on the way as on any cover run. True if it's going.
const SHELTER_COVER := 16.0
const SHELTER_WALK := 60.0
## With whoever it is in range of its gun (0.41.34): only a roof about this near, or cover a few steps away.
const SHELTER_WALK_FIGHTING := 25.0
var _shelter_try_at := 0.0
var _cover_failed := false
## It's off to a building, not to cover: what counts is the roof, not whether you can see that spot.
var _to_room := false
func _run_to_shelter(noticed: bool, dist: float) -> bool:
	if (not shelter or not noticed or holds_position or never_cover or dist <= SHELTER_RANGE or _target == null
			or _alive_time < _shelter_try_at or not _in_the_open()):
		return false
	_shelter_try_at = _alive_time + 1.5
	var fights := _can_see and dist <= shoot_range
	var cover := _find_cover(HIT_COVER_RADIUS if fights else SHELTER_COVER, -SHELTER_COVER * 0.6) if not _cover_failed else Vector3.INF
	var low := _found_low
	var way := AINav.path(self, global_position, cover) if cover != Vector3.INF else PackedVector3Array()
	if cover != Vector3.INF and not _gets_to(way, cover):
		cover = Vector3.INF
	var way_to_cover := AINav.path_length(way) if cover != Vector3.INF else INF
	_cover_failed = false
	var room := _nearest_room(minf(way_to_cover * 1.5, SHELTER_WALK_FIGHTING if fights else SHELTER_WALK))   # (inside is worth a few more steps)
	if cover == Vector3.INF and room == Vector3.INF:
		return false
	# (0.41.34: it's as good as there already, half under the edge of a roof: it fights from here. It used to pick the
	# same spot again every other frame while you shot it, twitching on the spot and never firing.)
	if _flat((room if room != Vector3.INF else cover) - global_position).length() < 1.5:
		return false
	_strafe_to_cover = false
	_run_and_gun = false
	_to_room = false
	_run_check_left = RUN_CHECK
	_runs_shooting = run_fire > 0.0 and randf() < run_fire
	_run_burst_left = 0.0
	_run_quiet_left = randf_range(0.2, 0.5) if _runs_shooting else 0.0
	_cover_cooldown_left = cover_cooldown
	_cover_point = room if room != Vector3.INF else cover
	_to_room = room != Vector3.INF
	_cover_low = low and room == Vector3.INF
	_cover_phase = Cover.MOVING
	_note_move_start()
	_bark("cover", 0.35)
	_peek_point = _peek_by(_cover_point) if room == Vector3.INF and dist <= shoot_range else Vector3.INF
	_peeks_left = peeks if _peek_point != Vector3.INF else 0
	return true


## The nearest room spot of its area's buildings within `longest` meters' walk, or INF.
func _nearest_room(longest: float) -> Vector3:
	var near: Array[Vector3] = []
	for rooms: Array in shelter_buildings:
		for room: Vector3 in rooms:
			if _flat(room - global_position).length() <= longest:
				near.append(room)
	near.sort_custom(func(a: Vector3, b: Vector3) -> bool:
		return a.distance_squared_to(global_position) < b.distance_squared_to(global_position))
	for room in near.slice(0, 4):
		var at := AINav.closest(self, room)
		if at == Vector3.ZERO or _spot_taken(at):
			continue
		var way := AINav.path(self, global_position, at)
		if AINav.path_length(way) <= longest and _gets_to(way, at):   # (0.41.34: a way that stops short looked like the shortest)
			return at
	return Vector3.INF


## A step or two out of cover `spot`, where it can see (and shoot) who it's fighting; INF if there's none.
func _peek_by(spot: Vector3) -> Vector3:
	var space := get_world_3d().direct_space_state
	var eyes: Vector3 = _target.eye_position()
	for reach: float in [1.2, 2.2]:
		for i in 8:
			var at := _stop_spot(spot + Vector3(reach, 0, 0).rotated(Vector3.UP, i * TAU / 8.0))
			if at != Vector3.ZERO and _flat(at - spot).length() < 3.0 \
					and space.intersect_ray(PhysicsRayQueryParameters3D.create(eyes, at + Vector3(0, 1.6, 0), 1)).is_empty():
				return at
	return Vector3.INF


## Circle around the target: a reachable spot off to one side at about the same distance (Raiders, scavs since 0.12.3).
## A flank (0.12.28-0.12.29, owner: no sideways runs across your view, no messy loops): it circles to a spot
## 50-90 degrees round from where it is now, 10-20 m from where it knows you are, that you can't see, along a path
## that's not too long and doesn't pass close to you. With no such spot it takes cover instead.
## True if it's going round. `side` (0.40.47, a boss's orders): the way to try first (0 = either), and with no way round
## it goes on with what it was doing. `longest`: the longest way round it'll walk (meters).
func _try_flank(to_target: Vector3, dist: float, side := 0.0, longest := 30.0) -> bool:
	var cooldown_was := _cover_cooldown_left
	_cover_cooldown_left = cover_cooldown
	var center := global_position + _flat(to_target)
	var eyes: Vector3 = _target.eye_position()
	var space := get_world_3d().direct_space_state
	var back := -_flat(to_target).normalized()   # from you toward it
	var radius := clampf(dist, 10.0, 20.0)
	var first := side if side != 0.0 else (1.0 if randf() < 0.5 else -1.0)
	for side_sign: float in [first, -first]:
		for angle: float in [70.0, 50.0, 90.0]:
			var spot := _stop_spot(center + back.rotated(Vector3.UP, deg_to_rad(angle) * side_sign) * radius)
			if spot == Vector3.ZERO or _flat(spot - global_position).length() < 4.0:
				continue
			if space.intersect_ray(PhysicsRayQueryParameters3D.create(spot + Vector3.UP * 1.5, eyes, 1)).is_empty():
				continue   # you'd see it get there
			var route := AINav.path(self, global_position, spot)
			var length := AINav.path_length(route)
			if length > longest or length > _flat(spot - global_position).length() * 2.0:
				continue   # a long loop round
			var too_close := false
			for point in route:
				if _flat(point - center).length() < 6.0:
					too_close = true
					break
			if too_close:
				continue   # the way there runs right past you
			_cover_point = spot
			_cover_low = false
			_cover_phase = Cover.FLANKING
			_note_move_start()
			_bark("flank")
			return true
	if side != 0.0:
		_cover_cooldown_left = cooldown_was
		return false
	_cover_cooldown_left = 0.0
	_try_take_cover()
	return false


## Lost sight of everyone a while and nothing's shooting at it: worth patching up (if it's lost a fair bit).
func _quiet_enough_to_heal() -> bool:
	return (_heals_left > 0 and _cover_phase != Cover.HEALING and state in [State.ENGAGE, State.SEARCH, State.IDLE]
		and health.current <= health.max_health - heal_amount / 2 and _since_threat >= quiet_heal_time
		and _unseen_time >= quiet_heal_time and _windup_left <= 0.0)


## Patching up: true when done (healed).
func _tick_heal(delta: float) -> bool:
	_heal_left -= delta
	_hold_fire()
	if _heal_left > 0.0:
		return false
	health.heal(heal_amount)
	_heals_left -= 1
	_was_wounded = is_wounded()
	_cover_phase = Cover.NONE
	_lost_sight_time = 0.0
	_may_suppress = false   # (0.40.28: "just lost you" was long ago: no pinning down an old spot)
	return true


func _start_heal() -> void:
	_cover_phase = Cover.HEALING
	_suppress_left = 0.0   # (0.40.28: pinning-down time left over doesn't come back after the heal)
	_may_suppress = false
	_corner_done = true   # (nor does a boss get up from it and fire at the corner you left long ago)
	_heal_left = heal_time
	_hold_fire()
	_bark("heal")
	Effects.sound_at(get_tree().current_scene, HEAL_SOUND, global_position, -6.0, 0.1, 1.0, 6.0, 20.0)


## Cover runs (0.40.35, owner): how often it re-checks on the way, how far off (in seconds of running) the cover must
## still be for it to fire back instead of just running, the accuracy of those rushed shots, how much faster a badly
## hurt AI goes, and how far it looks for cover right after a hit (about 6 m of walking at most).
const RUN_CHECK := 0.5
const RUN_FAR_TIME := 2.0
const RUN_AND_GUN_ACCURACY := 0.5
const HURT_RUN_SPEED := 1.2
const HIT_COVER_RADIUS := 4.0
var _run_check_left := 0.0
var _run_and_gun := false
## Bursts on the run (0.40.50, owner: "they can shoot when running away"): on the runs `run_fire` picks, it turns to
## you for one quick burst (given up after RUN_BURST_TIME s), then turns away and runs for RUN_QUIET s before the next.
## Not over the last RUN_BURST_MIN meters: it gets in.
const RUN_BURST_TIME := 1.6
const RUN_QUIET := Vector2(0.7, 1.2)
const RUN_BURST_MIN := 2.0
var _runs_shooting := false
var _run_burst_left := 0.0
var _run_quiet_left := 0.0


## Whether this is a moment to be turned to you for a burst on its run to cover.
func _update_run_burst(delta: float, sees: bool, dist: float) -> bool:
	if not _runs_shooting or _strafe_to_cover:
		return false
	if _run_burst_left > 0.0:
		_run_burst_left -= delta
		if _run_burst_left > 0.0 and sees and dist <= shoot_range:
			return true
		_end_run_burst()
		return false
	_run_quiet_left -= delta
	if (_run_quiet_left > 0.0 or not sees or dist > shoot_range
			or _flat(_cover_point - global_position).length() <= RUN_BURST_MIN):
		return false
	_run_burst_left = RUN_BURST_TIME
	_run_and_gun = true
	_fire_timer = aim_time   # (running held it back: the pause since its last burst is long over)
	return true


func _end_run_burst() -> void:
	_run_burst_left = 0.0
	_run_quiet_left = randf_range(RUN_QUIET.x, RUN_QUIET.y)
	_run_and_gun = false


## The closest walkable spot within `radius` (by walking distance) the target can't see; INF if none. Retreating
## (`farther` > 0), only spots at least that much farther from the target than it is now count.
func _find_cover(radius := -1.0, farther := 0.0) -> Vector3:
	if radius < 0.0:
		radius = cover_search_radius
	var my_dist := _flat(global_position - _target.global_position).length()
	var eyes: Vector3 = _target.eye_position()
	var space := get_world_3d().direct_space_state
	var best := Vector3.INF
	var best_walk := INF
	var best_whole := false
	_found_low = false
	# First the far side of things right around it (a tree trunk, a tent, a car, a wall corner, a hillside): the
	# circle samples below easily miss something as thin as a trunk (0.12.10, owner: one didn't hide behind the
	# tents or trees at the camp).
	var away := _flat(global_position - _target.global_position).normalized()
	var chest := global_position + Vector3(0, 1.0, 0)
	for i in 16:
		var dir := Vector3.FORWARD.rotated(Vector3.UP, i * TAU / 16.0)
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(chest, chest + dir * radius, 1, [get_rid()]))
		if hit.is_empty():
			continue
		var behind: Vector3 = hit.position + away * 0.9 - dir * 0.3
		var spot := _stop_spot(Vector3(behind.x, global_position.y, behind.z))
		if spot == Vector3.ZERO or _flat(spot - behind).length() > 1.5:
			continue
		var hides := _hides_at(space, eyes, spot)
		if hides == 0 or _spot_taken(spot) or _flat(spot - _target.global_position).length() < my_dist + farther:
			continue  # the target could see it there, or a friend is already hiding there
		var extra := (3.0 if hides == 1 else 0.0) + _crowded(spot)
		# (Low cover, where it has to crouch, counts as a few meters farther: it prefers a spot it can stand at. So does one
		# that leaves an edge of it showing.)
		var whole := hides == 1 or _all_hidden(space, eyes, spot)
		if not whole:
			extra += EDGE_SHOWS
		if _flat(spot - global_position).length() + extra >= best_walk:
			continue   # (can't beat the best so far even in a straight line: no path worked out, 0.40.28)
		var way := AINav.path(self, global_position, spot)
		var walk := AINav.path_length(way)
		if not _gets_to(way, spot):
			continue
		if walk <= radius * 1.6 and walk + extra < best_walk:
			best = spot
			best_walk = walk + extra
			_found_low = hides == 1
			best_whole = whole
	if best != Vector3.INF and best_whole:
		return best
	for ring: float in [3.0, 5.0, radius]:
		for i in 12:
			var dir := Vector3.FORWARD.rotated(Vector3.UP, i * TAU / 12.0)
			var spot := _stop_spot(global_position + dir * ring)
			if spot == Vector3.ZERO or _flat(spot - global_position).length() > ring + 1.0:
				continue
			if _hides_at(space, eyes, spot) != 2 or _spot_taken(spot) or _flat(spot - _target.global_position).length() < my_dist + farther:
				continue  # the target could see it there, or a friend is already hiding there
			# Judge by walking distance: a spot inside a building may be close in a straight line but far around.
			var extra := _crowded(spot)
			if _flat(spot - global_position).length() + extra >= best_walk:
				continue
			var whole := _all_hidden(space, eyes, spot)
			if not whole:
				extra += EDGE_SHOWS
			if _flat(spot - global_position).length() + extra >= best_walk:
				continue
			var way := AINav.path(self, global_position, spot)
			var walk := AINav.path_length(way)
			if not _gets_to(way, spot):
				continue
			if walk <= ring * 1.6 and walk + extra < best_walk:
				best = spot
				best_walk = walk + extra
				_found_low = false
				best_whole = whole
		if best != Vector3.INF and best_whole:
			break
	return best


## Whether the path `way` really ends at `spot` (one to the top of a crate stops beside it, in plain view).
## (0.41.34: asked of everyone's cover, not just the bosses'. A way that stops short is a short one, so spots it could
## never get to looked the nearest of all, and it stood there in view "in cover".)
func _gets_to(way: PackedVector3Array, spot: Vector3) -> bool:
	return not way.is_empty() and way[-1].distance_to(spot) < 0.5


## Lost sight of you and won't come after you (holds its spot, badly hurt, or Bon at his guard leash): it waits
## where it is, watching where it last saw you. (0.39.14: AI PMCs override it: hurt, they get into cover first.)
func _wait_for_target(delta: float) -> Vector3:
	_face(_flat(_last_seen - global_position), delta)
	return Vector3.ZERO


## Shoots while it runs to cover (the AI do only out in the open after trading shots, `_strafe_to_cover`; AI PMCs
## always do, 0.39.14).
func _fires_on_cover_runs() -> bool:
	return false


## A friend is at (or heading to) cover within 2 m of `spot`: each AI gets its own spot, so they don't bunch up
## behind the same box (0.12.29).
func _spot_taken(spot: Vector3) -> bool:
	for node in RaidScope.nodes(self, &"enemies"):
		var other := node as Scav
		if other == null or other == self or other.state == State.DEAD:
			continue
		if _flat(other.global_position - spot).length() < 2.0:
			return true
		if other._cover_phase != Cover.NONE and _flat(other._cover_point - spot).length() < 2.0:
			return true
	return false


## How much a friend near `spot` counts against it, in meters of extra walk (0.41.110): 0 with nobody within APART m,
## so it takes cover of its own a little farther off rather than next to a friend, but next to one rather than none.
func _crowded(spot: Vector3) -> float:
	var nearest := APART
	for other: Scav in _friends():
		nearest = minf(nearest, _flat(other.global_position - spot).length())
		if other._cover_phase != Cover.NONE:
			nearest = minf(nearest, _flat(other._cover_point - spot).length())
	return (APART - nearest) * 1.5


## Whether `spot` is hidden from `eyes`: 2 standing up, 1 only crouched (low cover), 0 not at all.
func _hides_at(space: PhysicsDirectSpaceState3D, eyes: Vector3, spot: Vector3) -> int:
	# (0.40.28: the head, not just the chest, must be hidden to count as cover standing up; chest-high walls left
	# heads showing over the top while it thought it was hidden.)
	if (not space.intersect_ray(PhysicsRayQueryParameters3D.create(eyes, spot + Vector3(0, 1.3, 0), 1)).is_empty()
			and not space.intersect_ray(PhysicsRayQueryParameters3D.create(eyes, spot + Vector3(0, 1.75, 0), 1)).is_empty()):
		if never_cover:
			# (A boss hiding from a sniper, 0.40.57: a railing's bars don't count, the rest of it must be hidden too.)
			for up: float in [0.6, 1.0, 1.55]:
				if space.intersect_ray(PhysicsRayQueryParameters3D.create(eyes, spot + Vector3(0, up, 0), 1)).is_empty():
					return 0
		return 2
	if never_cover:
		return 0   # (bosses don't kneel behind low cover)
	var head := spot + Vector3(0, 1.71 * CROUCH_HEIGHT + 0.2, 0)
	if (not space.intersect_ray(PhysicsRayQueryParameters3D.create(eyes, head, 1)).is_empty()
			and not space.intersect_ray(PhysicsRayQueryParameters3D.create(eyes, spot + Vector3(0, 0.5, 0), 1)).is_empty()):
		return 1
	return 0


## Whether nothing of it shows at `spot` to someone at `eyes`, standing up (2027-01-02, owner: "they're not fully hidden and
## they're just sitting behind cover"): the corners of its head and body, a little wider than they are, for the last
## step it doesn't take. Cover that leaves an edge showing counts as EDGE_SHOWS m farther off: better than none.
const EDGE_SHOWS := 4.0
const OUTLINE: Array[Vector2] = [Vector2(0.0, 1.97), Vector2(0.32, 1.95), Vector2(-0.32, 1.95), Vector2(0.32, 1.4), Vector2(-0.32, 1.4),
	Vector2(0.45, 1.25), Vector2(-0.45, 1.25), Vector2(0.45, 0.5), Vector2(-0.45, 0.5), Vector2(0.0, 0.8)]
func _all_hidden(space: PhysicsDirectSpaceState3D, eyes: Vector3, spot: Vector3) -> bool:
	var side := _flat(spot - eyes).normalized().cross(Vector3.UP)
	for at in OUTLINE:
		if space.intersect_ray(PhysicsRayQueryParameters3D.create(eyes, spot + side * at.x + Vector3(0, at.y, 0), 1)).is_empty():
			return false
	return true


## In cover (or patching up) and part of it still shows, its legs too: a step or two farther in, where nothing does.
const TUCK_GAP := 0.5
const TUCK_TIME := 1.2
var _tuck_to := Vector3.INF
var _tuck_left := 0.0
var _tuck_wait := 0.0
func _tuck_in(delta: float, sees: bool) -> Vector3:
	_tuck_wait -= delta
	_tuck_left -= delta
	if _tuck_wait <= 0.0 and _tuck_left <= 0.0 and not holds_position and not _cover_low and is_instance_valid(_target):
		_tuck_wait = TUCK_GAP
		_tuck_to = (_tuck_spot() if sees or not _all_hidden(get_world_3d().direct_space_state, _target.eye_position(), global_position)
			else Vector3.INF)
		_tuck_left = TUCK_TIME if _tuck_to != Vector3.INF else 0.0
	if _tuck_left <= 0.0 or _tuck_to == Vector3.INF:
		return Vector3.ZERO
	var step := _flat(_tuck_to - global_position)
	if step.length() < 0.1:
		_tuck_left = 0.0
		return Vector3.ZERO
	return step.normalized() * minf(move_speed * 0.8, step.length() * 8.0)


## The nearest spot a step or two away where nothing of it shows, INF if there's none.
func _tuck_spot() -> Vector3:
	var space := get_world_3d().direct_space_state
	var eyes: Vector3 = _target.eye_position()
	var away := _flat(global_position - _target.global_position).normalized()
	for reach: float in [0.5, 1.0, 1.6]:
		for turn: float in [90.0, -90.0, 45.0, -45.0, 0.0, 135.0, -135.0]:
			var dir := away.rotated(Vector3.UP, deg_to_rad(turn))
			var spot := _stop_spot(global_position + dir * reach)
			if spot == Vector3.ZERO or _flat(spot - global_position).length() < 0.2 or _flat(spot - global_position - dir * reach).length() > 0.4 \
					or absf(spot.y - global_position.y) > 0.6 or not _all_hidden(space, eyes, spot):
				continue
			if space.intersect_ray(PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 0.6, 0), spot + Vector3(0, 0.6, 0), 1, [get_rid()])).is_empty():
				return spot
	return Vector3.INF


## True if it's not getting anywhere (e.g. the last bit of the path is blocked by another scav).
func _cover_stuck(move: Vector3) -> bool:
	return move.length() < 0.05 or (get_real_velocity().length() < 0.1 and _flat(_cover_point - global_position).length() < 1.2)


## Moving to cover (still shooting if it has a shot), then holding a moment; after that it goes back to the fight
## (if it can't see you from cover, it heads to where it last saw you = peeking out).
func _update_cover(delta: float, sees: bool, to_target: Vector3, dist: float) -> Vector3:
	if _cover_phase == Cover.FLANKING:
		# Runs there facing where it's going (not sideways while shooting at you); shot on the way: fights back.
		var flank_move := _path_velocity(_cover_point, move_speed)
		_face(flank_move, delta)
		_hold_fire()
		# Done, stuck, shot at, it runs into you up close, or you show up: back to deciding (and fighting).
		var fight := _fight_instead(sees, dist)
		if _arrived(_cover_point) or _cover_stuck(flank_move) or (sees and (_flinch_left > 0.0 or dist < 10.0)) or fight:
			_cover_phase = Cover.NONE
			_lost_sight_time = 0.0
			if fight:
				_cover_cooldown_left = cover_cooldown   # (shoots first, not straight off to cover again)
		return flank_move
	if _cover_phase == Cover.MOVING:
		# Runs to cover with intent: facing where it's going, not shooting (0.12.36, owner; 0.12.28: no sideways
		# walking to cover while shooting at you). The last step in it turns to face you.
		# Except out in the open after trading shots (0.12.37, owner: "they shoot a few times then run to cover,
		# which is unrealistic"): there it strafes over still shooting at you.
		# Re-checks every RUN_CHECK s (0.40.35, owner: a shot scav walked 5-7 s to cover and never fired back): it sees
		# you in range with the cover still a couple of seconds off, so it fires back on the way (rushed shots).
		var run_speed := move_speed * (HURT_RUN_SPEED if is_hurt() else 1.0)   # (badly hurt: it hurries)
		_run_check_left -= delta
		if _run_check_left <= 0.0:
			_run_check_left = RUN_CHECK
			if sees and dist <= shoot_range and not _to_room and not _cover_still_hides():
				_drop_cover()
				return Vector3.ZERO
			if (not _strafe_to_cover and not _runs_shooting and not (shelter and dist > SHELTER_RANGE) and sees and dist <= shoot_range
					and _flat(_cover_point - global_position).length() > run_speed * RUN_FAR_TIME):
				_strafe_to_cover = true
				_run_and_gun = true
		# Or, on the runs it shoots on (0.40.50, owner), a burst at a time, running properly in between.
		var bursting := _update_run_burst(delta, sees, dist)
		if (bursting or _strafe_to_cover or _fires_on_cover_runs()) and _reload_left <= 0.0 and sees and dist <= shoot_range:
			if _run_and_gun and _fight_instead(sees, dist) and _flat(_cover_point - global_position).length() > 2.0:
				_cover_phase = Cover.NONE   # (you came at it: it stops and fights, as on any cover run, 0.14.11)
				_cover_cooldown_left = cover_cooldown
				return Vector3.ZERO
			var strafe := _path_velocity(_cover_point, run_speed * 0.85)
			_face(to_target, delta)
			if bursting and (-global_basis.z).dot(_flat(to_target).normalized()) < 0.85:
				_hold_fire()   # (still turning round to you)
			else:
				var timer := _fire_timer
				_update_shooting(delta, dist)
				if bursting and _shots_left <= 0 and _fire_timer > timer:
					_end_run_burst()   # (burst done: turns and runs)
			if _flat(_cover_point - global_position).length() < 0.4 or _cover_stuck(strafe):
				_cover_phase = Cover.HOLDING
				_cover_hold_left = cover_hold_time
			return strafe
		var move := _path_velocity(_cover_point, run_speed)
		if move.length() < 0.5:
			_face(to_target if sees else _flat(_last_seen - global_position), delta)
		else:
			_face(move, delta)
		_hold_fire()
		# Shot up close on the way, with the cover still a way off: turns and fights instead of running with its
		# back to you (0.12.31).
		# Same when you show up or come at it while it's on its way (0.14.11, owner).
		if (sees and (_hit_since_decide and dist < close_fight_range or _fight_instead(sees, dist))
				and _flat(_cover_point - global_position).length() > 2.0):
			_cover_phase = Cover.NONE
			_cover_cooldown_left = cover_cooldown
			return Vector3.ZERO
		# Get all the way in (normal arriving allows 1.2 m, which can leave it peeking past the corner).
		if _flat(_cover_point - global_position).length() < 0.4 or _cover_stuck(move):
			_cover_phase = Cover.HOLDING
			_cover_hold_left = cover_hold_time * (1.5 if is_hurt() else 1.0)   # badly hurt: stays down a bit longer
		return move
	if _cover_phase == Cover.HEALING:
		# (0.40.35, owner: it turns to you if you show up, and stops patching up to fight if you come close)
		if sees and dist < close_fight_range:
			_cover_phase = Cover.NONE
			return Vector3.ZERO
		_face(to_target if sees else _flat(_last_seen - global_position), delta)
		_tick_heal(delta)
		return _tuck_in(delta, sees)
	_cover_hold_left -= delta
	if _cover_phase == Cover.PEEKING:
		return _update_peek(delta, sees, to_target, dist)
	if sees and dist < close_fight_range:
		# Holding in cover and you walk up on it (0.40.35, owner): it fights instead of waiting out the hold.
		_cover_phase = Cover.NONE
		_cover_cooldown_left = cover_cooldown
		return Vector3.ZERO
	# You've moved and can see it there: it fights instead of sitting out the hold in plain view (0.41.34).
	_seen_holding = _seen_holding + delta if sees and dist <= shoot_range and _reload_left <= 0.0 else 0.0
	var tuck := _tuck_in(delta, sees)
	if tuck != Vector3.ZERO:
		_seen_holding = 0.0   # (a step farther in first)
	if _seen_holding > SEEN_IN_COVER and (not _cover_low or not _cover_still_hides()):
		_drop_cover()
		return Vector3.ZERO
	if shelter and dist > SHELTER_RANGE and (_hit_since_decide or (sees and not _cover_low)) and _in_the_open():
		# (That cover doesn't hide it, or it couldn't get all the way in: on to a building.)
		_cover_phase = Cover.NONE
		_cover_failed = true
		_shelter_try_at = 0.0
		_hit_since_decide = false
		if _run_to_shelter(true, dist):
			return Vector3.ZERO
	if _target_busy() and _reload_left <= 0.0 and _my_turn():
		_cover_hold_left = 0.0   # you're reloading or healing: come out now
	_face(_flat(_last_seen - global_position), delta)
	_hold_fire()
	if _cover_hold_left <= 0.0:
		_lost_sight_time = 0.0
		if _peeks_left > 0 and _peek_point != Vector3.INF and not _target_busy():
			_peeks_left -= 1
			_cover_phase = Cover.PEEKING
			_peek_left = randf_range(peek_time_min, peek_time_max)
			_peek_blind = 0.0
		else:
			_cover_phase = Cover.NONE   # done peeking (or you're reloading): back to the open fight / chase
	return tuck


## Peeking out of cover: step to where it could see you, shoot while it can, then duck back into cover.
## If it gets there and you're gone, it stops hiding and goes after you.
func _update_peek(delta: float, sees: bool, to_target: Vector3, dist: float) -> Vector3:
	var move := Vector3.ZERO
	if not sees:
		move = _path_velocity(_peek_point, move_speed * 0.8)
		# The last step or two out it faces you, ready to shoot; farther than that it walks there facing ahead
		# (0.12.30: no long sideways walks out of cover).
		var out_left := _flat(_peek_point - global_position).length()
		_face(_flat(_last_seen - global_position) if out_left < 2.0 else move, delta)
		_hold_fire()
		if _arrived(_peek_point) or _cover_stuck(move):
			_peek_blind += delta
			if _peek_blind > 1.0:
				_cover_phase = Cover.NONE   # you moved: find you
				_lost_sight_time = 0.0
		return move
	_peek_blind = 0.0
	_face(to_target, delta)
	if dist > shoot_range:
		# You've stepped back out of its gun's range (0.41.74, owner: "I'm literally standing still in front of this AI
		# after he went behind cover, and he's just not shooting"): it stood there looking at you, peek after peek. It
		# moves up instead, as it does whenever you're too far to shoot.
		_cover_phase = Cover.NONE
		_hold_fire()
		return Vector3.ZERO
	_update_shooting(delta, dist)
	_peek_left -= delta
	# Done (and between bursts), or getting hit: duck back in.
	if (_peek_left <= 0.0 or _flinch_left > 0.0) and _shots_left <= 0:
		# Last peek with you in chase range: it comes straight out after you instead of ducking back in.
		_cover_phase = Cover.NONE if _peeks_left <= 0 and _can_chase(dist) and _flinch_left <= 0.0 else Cover.MOVING
		if _cover_phase == Cover.MOVING:
			if not _cover_still_hides():
				_drop_cover()   # (you've moved round: that spot is no cover from there)
				return Vector3.ZERO
			_note_move_start()
	return move


## Cover is only cover from where you were when it picked the spot (0.41.34, owner: "they kind of tweak out at finding
## cover based on where they're getting shot at"): it checks again on the way there, sitting there and ducking back.
const SEEN_IN_COVER := 0.4
var _seen_holding := 0.0


func _cover_still_hides() -> bool:
	return _hides_at(get_world_3d().direct_space_state, _target.eye_position(), _cover_point) != 0


func _drop_cover() -> void:
	_cover_phase = Cover.NONE
	_cover_cooldown_left = cover_cooldown
	_seen_holding = 0.0


## Setting off to cover or round a flank: remembers where you were (see _fight_instead).
func _note_move_start() -> void:
	_move_seen_from = INF
	if _target != null and is_instance_valid(_target):
		_move_target_from = _target.global_position
		if _can_see:
			_move_seen_from = _flat(_target.global_position - global_position).length()


## On its way to cover or round a flank and you show up (0.14.11, owner: one kept repositioning while he walked
## right up to it): it stops and fights if it set off with you out of sight or out of range and now sees you in
## range, or you've come at it (moved a few meters, now close).
func _fight_instead(sees: bool, dist: float) -> bool:
	if not sees or dist > shoot_range or _target == null:
		return false
	if _move_seen_from > shoot_range:
		return true
	return dist < close_fight_range and _flat(_target.global_position - _move_target_from).length() > 3.0


# --- Holding a corner (`holds_aim`, 0.43.10) ---

const HOLD_AIM := 1.0
## A person's reaction to something they're already aiming at.
const HELD_REACTION := 0.2
## Back out within CORNER_NEAR m of where you went out of sight, with it still standing within HELD_STEP m of where it was
## then and aimed that way (within about 25 degrees): it was waiting for that.
const CORNER_NEAR := 3.0
const HELD_STEP := 1.5
const HELD_AIM_COS := 0.9
## Where it last saw a player, and where it stood then (INF: nobody yet, or it's an AI).
var _corner_at := Vector3.INF
var _corner_from := Vector3.INF


func _note_corner() -> void:
	_corner_at = _target.global_position if is_instance_valid(_target) and not _target is Scav else Vector3.INF
	_corner_from = global_position


## Just lost a player in range: it waits for them there before it goes after them.
func _holding_aim() -> bool:
	return (holds_aim and _corner_at != Vector3.INF and _blind_time < HOLD_AIM
		and _flat(_corner_at - global_position).length() <= shoot_range)


## They came back out just where it was aiming.
func _aim_was_held() -> bool:
	if not holds_aim or _corner_at == Vector3.INF or not is_instance_valid(_target) or _target is Scav:
		return false
	return (_target.global_position.distance_to(_corner_at) < CORNER_NEAR and global_position.distance_to(_corner_from) < HELD_STEP
		and _flat(-global_basis.z).normalized().dot(_flat(_target.global_position - global_position).normalized()) > HELD_AIM_COS)


## No shot right now: drop the burst and re-aim when a shot comes back.
func _hold_fire() -> void:
	_shots_left = 0
	_fire_timer = maxf(_fire_timer, aim_time)


func _update_shooting(delta: float, dist: float, suppressing := false) -> void:
	if _reload_left > 0.0:
		_hold_fire()
		return
	_fire_timer -= delta
	if _prep_left > 0.0:
		return   # still lining the shot up after a fresh sighting (a quick pass behind a window isn't a free kill)
	if _fire_timer > 0.0:
		return
	if _shots_left <= 0:
		_shots_left = _burst_length(dist)
		_start_burst()
	if suppressing:
		_fire_at_point(_suppress_at + Vector3(0, 1.1, 0))
	else:
		_fire_at_target(dist)
	_shots_left -= 1
	if _shots_left > 0:
		_fire_timer = burst_interval
	else:
		_fire_timer = randf_range(burst_cooldown_min, burst_cooldown_max)
	_count_bullet()


# --- Reloading (0.41.3, owner: "they run out of bullets") ---

## How long it stops to reload, whatever the gun (seconds).
const RELOAD_TIME := 2.5
## Bullets left in its gun (-1: a full magazine) and time left on the reload.
var _mag_left := -1
var _reload_left := 0.0


func is_reloading() -> bool:
	return _reload_left > 0.0


func _count_bullet() -> void:
	if not reloads:
		return
	if _mag_left < 0:
		_mag_left = int(ItemDB.ITEMS.get(carried_gun, {}).get("mag", 30) * mag_times)
	_mag_left -= 1
	if _mag_left <= 0:
		_start_reload()


## Empty: it reloads behind cover if there's some a few steps away, otherwise where it is, stepping aside.
func _start_reload() -> void:
	_reload_left = RELOAD_TIME
	_suppress_left = 0.0
	_hold_fire()
	if _cover_phase == Cover.PEEKING:
		_peek_left = 0.0   # (ducks back in)
	if _cover_phase != Cover.NONE or state != State.ENGAGE or never_cover or holds_position or not _can_see or not is_instance_valid(_target):
		return
	var dist := global_position.distance_to(_target.global_position)
	_try_take_cover(close_cover_radius if dist < close_fight_range else HIT_COVER_RADIUS)
	_runs_shooting = false
	if _cover_phase != Cover.NONE:
		tactic = Tactic.COVER
		return
	tactic = Tactic.STAND
	_tactic_time = 0.0
	_stand_time = RELOAD_TIME
	_reposition_to = _side_step(_target.global_position - global_position)


func _tick_reload(delta: float) -> void:
	if _reload_left <= 0.0 or _cover_phase == Cover.HEALING:
		return
	_reload_left -= delta
	if _cover_phase == Cover.HOLDING:
		_cover_hold_left = maxf(_cover_hold_left, minf(_reload_left, 0.2))   # (stays down till it's done)
	if _reload_left <= 0.0:
		_mag_left = -1


# --- Grenades (0.41.3, owner: "everyone runs from grenades") ---

const GRENADE_RUN := 1.25
## It runs to this far past the blast's reach, or behind a wall.
const GRENADE_CLEAR := 1.0
var _grenade: Grenade = null
var _grenade_wait := 0.0
var _grenade_frozen := false
var _grenade_to := Vector3.INF
var _grenade_going := false


## A grenade landed close by with nothing in between (Grenade._tell_ai).
func notice_grenade(grenade: Grenade) -> void:
	if state == State.DEAD or puppet or is_instance_valid(_grenade):
		return
	_grenade = grenade
	_grenade_going = false
	_grenade_wait = grenade_reaction * randf_range(0.8, 1.2)
	_grenade_frozen = randf() < grenade_freeze


## Getting away from a grenade: how it moves this frame, or INF when there's none (or it hasn't reacted yet).
func _dodge_grenade(delta: float) -> Vector3:
	if _grenade == null:
		return Vector3.INF
	if not is_instance_valid(_grenade) or _grenade.exploded:
		_grenade = null
		return Vector3.INF
	_grenade_wait -= delta
	if _grenade_wait > 0.0:
		return Vector3.INF
	if not _grenade_going:
		_grenade_going = true
		_cover_phase = Cover.NONE
		tactic = Tactic.NONE
		_windup_left = 0.0
		_suppress_left = 0.0
		_grenade_to = Vector3.INF if _grenade_frozen else _spot_from_grenade(_grenade.global_position, _grenade.radius)
	var to_it := _flat(_grenade.global_position - global_position)
	if _grenade_frozen:
		_hold_fire()
		_face(to_it, delta)
		return Vector3.ZERO
	if _grenade_to != Vector3.INF and _flat(_grenade_to - global_position).length() < 0.5:
		# Safe: fights on from here until it has gone off.
		if state == State.ENGAGE and _can_see and _target != null:
			_face(_flat(_target.global_position - global_position), delta)
			_update_shooting(delta, global_position.distance_to(_target.global_position))
		return Vector3.ZERO
	_hold_fire()
	var speed := move_speed * GRENADE_RUN
	var move := _path_velocity(_grenade_to, speed) if _grenade_to != Vector3.INF else _clear_of_walls(-to_it.normalized() * speed)
	_face(move, delta)
	return move


## The nearest spot the blast at `at` can't reach: far enough, or behind something; else the farthest from it. INF if
## there's nowhere to go.
func _spot_from_grenade(at: Vector3, reach: float) -> Vector3:
	var space := get_world_3d().direct_space_state
	var best := Vector3.INF
	var best_walk := INF
	var farthest := Vector3.INF
	var farthest_off := _flat(global_position - at).length()
	for r: float in [2.5, 5.0, 8.0]:
		for i in 12:
			var spot := AINav.closest(self, global_position + Vector3(r, 0, 0).rotated(Vector3.UP, i * TAU / 12.0))
			if spot == Vector3.ZERO or (holds_position and not _on_perch(spot)):
				continue
			var walk := AINav.path_length(AINav.path(self, global_position, spot))
			if walk > r * 1.6 or walk >= best_walk:
				continue
			var off := spot.distance_to(at)
			if off > reach + GRENADE_CLEAR or not space.intersect_ray(
					PhysicsRayQueryParameters3D.create(at + Vector3(0, 0.3, 0), spot + Vector3(0, 0.9, 0), 1)).is_empty():
				best = spot
				best_walk = walk
			elif off > farthest_off:
				farthest = spot
				farthest_off = off
		if best != Vector3.INF:
			return best
	return farthest


# --- A sniper on its perch (0.41.3, owner: it stood in plain view while being shot) ---

const DUCK_MIN := 2.0
const DUCK_MAX := 4.0
const DUCK_SHOTS := 2
const DUCK_LATE := 1.5
## Another spot on its perch: at least this far from the one it was just seen at (meters).
const PERCH_STEP := 1.5
## Longest walk to a spot on the perch before it makes do with where it is (seconds).
const PERCH_WALK := 2.5
var _duck_hits := 0
var _duck_shots := 0
var _duck_walk := 0.0
var _duck_late := 0.0
var _shown_at := Vector3.INF


## A spot on its perch it can stand at (a bit in from the edge of its area, where it's stopped).
func _on_perch(spot: Vector3) -> bool:
	return absf(spot.y - global_position.y) < 0.8 and (home_radius <= 0.0 or _flat(spot - home_center).length() <= home_radius - 0.4)


func _perch_spots() -> Array[Vector3]:
	var spots: Array[Vector3] = [global_position]
	for r: float in [1.2, 2.4]:
		for i in 12:
			var spot := AINav.closest(self, home_center + Vector3(r, 0, 0).rotated(Vector3.UP, i * TAU / 12.0))
			if spot != Vector3.ZERO and _on_perch(spot) and AINav.path_length(AINav.path(self, global_position, spot)) < home_radius * 2.5:
				spots.append(spot)
	return spots


## Hit, or two shots fired from one spot: out of sight, a few seconds down, up again somewhere else. True while it's at
## that (`_perch_move` is how it moves).
var _perch_move := Vector3.ZERO
func _duck_on_perch(delta: float, sees: bool, to_target: Vector3, dist: float) -> bool:
	_perch_move = Vector3.ZERO
	if dist < close_fight_range:   # (someone up there with it: it fights)
		_cover_phase = Cover.NONE
		_duck_hits = hits_taken
		_duck_shots = 0
		return false
	if _cover_phase == Cover.NONE:
		# (Hit, it gets one shot off from there first, if it can within DUCK_LATE s.)
		_duck_late = _duck_late + delta if hits_taken != _duck_hits else 0.0
		if _duck_shots < DUCK_SHOTS and (hits_taken == _duck_hits or (_duck_shots < 1 and _duck_late < DUCK_LATE)):
			return false
		_duck_down()
	_duck_walk += delta
	if _cover_phase != Cover.PEEKING:
		_fire_timer -= delta   # (the bolt's worked while it's down; then a full aim again, _hold_fire)
	match _cover_phase:
		Cover.MOVING:
			_hold_fire()
			_perch_move = _path_velocity(_cover_point, move_speed)
			_face(_perch_move, delta)
			if _flat(_cover_point - global_position).length() < 0.35 or _duck_walk > PERCH_WALK:
				_cover_phase = Cover.HOLDING
				_cover_hold_left = randf_range(DUCK_MIN, DUCK_MAX)
		Cover.HOLDING:
			_hold_fire()
			_face(_flat(_last_seen - global_position), delta)
			_cover_hold_left -= delta
			if _cover_hold_left <= 0.0:
				_come_up()
		Cover.PEEKING:
			# (Lines the shot up as soon as it can see you, on its way too.)
			_perch_move = _path_velocity(_peek_point, move_speed * 0.8)
			if sees:
				_face(to_target, delta)
				if dist <= shoot_range:
					_update_shooting(delta, dist)
			else:
				_face(_flat(_last_seen - global_position), delta)
			if _flat(_peek_point - global_position).length() < 0.35 or _duck_walk > PERCH_WALK:
				_cover_phase = Cover.NONE
				tactic = Tactic.NONE
				_lost_sight_time = 0.0
	return true


## The nearest spot on the perch the target can't see, standing or kneeling; with none, it kneels as far back as it can.
func _duck_down() -> void:
	_duck_hits = hits_taken
	_duck_shots = 0
	_duck_walk = 0.0
	_shown_at = global_position
	_cover_phase = Cover.MOVING
	_cover_point = global_position
	_cover_low = true
	var space := get_world_3d().direct_space_state
	var eyes: Vector3 = _target.eye_position()
	var best_walk := INF
	var back := 0.0
	for spot in _perch_spots():
		var walk := _flat(spot - global_position).length()
		var hides := _hides_at(space, eyes, spot)
		if hides > 0 and walk < best_walk:
			best_walk = walk
			_cover_point = spot
			_cover_low = hides == 1
		elif best_walk == INF and _flat(spot - eyes).length() - _flat(global_position - eyes).length() > back:
			back = _flat(spot - eyes).length() - _flat(global_position - eyes).length()
			_cover_point = spot


## Up again: at a spot with a line to where it last saw you, away from the one it was seen at.
func _come_up() -> void:
	_cover_phase = Cover.PEEKING
	_duck_walk = 0.0
	_duck_hits = hits_taken
	_peek_point = _shown_at
	var good: Array[Vector3] = []
	for spot in _perch_spots():
		if _flat(spot - _shown_at).length() >= PERCH_STEP and get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(
				spot + Vector3(0, 1.65, 0), _last_seen + Vector3(0, 1.5, 0), 1, [get_rid()])).is_empty():
			good.append(spot)
	if not good.is_empty():
		_peek_point = good.pick_random()


## Its first burst at someone in a fight (0.21.18, owner: "a raider should not be able to kill you instantly without
## being able to react; only Bon and his guards should"): the burst gets a number the player's side uses to keep it
## from killing them, bar a small chance that shrinks with their armor (Player.opening_kill_chance). Later bursts,
## and Bon's and his guards', are 0 (no such limit).
static var _burst_numbers := 0
var _opening_burst := 0


func _start_burst() -> void:
	_duck_shots += 1
	_opening_burst = 0
	# (An AI it fights gets no such mercy, 0.36.10, owner: that's for real players.)
	if _opened_on != _target and not opening_can_kill and not (leader != null and is_instance_valid(leader) and leader.opening_can_kill) \
			and not (_target is Scav):
		_burst_numbers += 1
		_opening_burst = _burst_numbers
	_opened_on = _target


## How much lower its gun and eyes are on a knee (its head hitbox comes down this far, CROUCH_HEIGHT).
const KNEE_DROP := 0.62


## A shot that hit its target.
func _hit_target() -> void:
	var head := randf() < HEAD_HIT_CHANCE
	var rival := _target as Scav
	if rival != null:
		rival.take_hit_from(self, shot_damage, head)   # (another AI, 0.36.10: as a player's bullet does, no mercy)
	elif _target.has_method("take_ai_hit"):
		_target.take_ai_hit(shot_damage, global_position, head, _opening_burst)
	else:
		_target.health.take_damage(shot_damage, global_position, false, head)
	if _target.health.is_dead:
		_chatter("taunt")   # (0.20.4: a smug chuckle)


## A burst's length: random, longer up close (up to burst_size + 2 inside 10 m), short taps far away.
func _burst_length(dist: float) -> int:
	if burst_size <= 1:
		return 1
	if dist < 10.0:
		return randi_range(burst_size, burst_size + 2)
	if dist < 25.0:
		return randi_range(2, burst_size + 1)
	return randi_range(1, maxi(burst_size - 1, 1))


## How much lower its eyes and gun are than standing up.
func _stance_drop() -> Vector3:
	return Vector3(0, KNEE_DROP * _crouch_amount, 0)


func _fire_at_target(dist: float) -> void:
	# The bullet's path starts inside the scav's own body (excluded), not the gun barrel: with someone right
	# in its face, a ray from the barrel tip would start past them and miss. Chest height normally; from the
	# eyes when the chest's line is blocked (over a hill crest, a windowsill), since the eyes are what saw them.
	# (0.43.0: from a knee, that much lower.)
	var space := get_world_3d().direct_space_state
	var knee := _stance_drop()
	var chest_from := global_position + Vector3(0, 1.3, 0) - knee
	var eyes := global_position + Vector3(0, 1.65, 0) - knee
	var chest: Vector3 = _target.global_position + Vector3(0, _target.chest_height(), 0)
	var head: Vector3 = _target.eye_position() - Vector3(0, 0.1, 0)
	# Peeking around cover (leaning) or over a crest: aim at whatever part of them has a clear line.
	var from := chest_from
	var picked := false
	var edge := global_position + _eye_from - knee   # (0.41.74: half out past a corner, it shoots round it from the side that sees you)
	for option in [[chest_from, chest], [eyes, chest], [eyes, head], [edge, chest], [edge, head],
			[edge, _target.eye_position()]]:   # (the last one is the line it sees you along: whoever it sees, it can shoot at)
		if space.intersect_ray(PhysicsRayQueryParameters3D.create(option[0], option[1], 1 | Door.LAYER | BoxMap.LEAVES_LAYER, [get_rid()])).is_empty():
			from = option[0]
			chest = option[1]
			picked = true
			break
	if not picked:
		return  # no clear shot (seen over the crest, but every line hits the ground): don't shoot the hill

	var chance := hit_chance(dist)
	if _snap_shot:
		chance *= first_shot_accuracy_mult   # the rushed first shot after a fresh sighting
		_snap_shot = false
	if dist < point_blank_range:
		chance = maxf(chance, point_blank_accuracy)
	if _target.is_sprinting():
		chance -= moving_target_penalty
	if _flinch_left > 0.0:
		chance -= flinch_accuracy_penalty
	if _run_and_gun and _cover_phase == Cover.MOVING:
		chance *= RUN_AND_GUN_ACCURACY   # (0.40.35: firing back on the move to cover is rushed)
	if _reposition_to != Vector3.INF and tactic == Tactic.STAND and _cover_phase == Cover.NONE:
		chance *= move_accuracy
	chance *= _settling_in()
	var hit := randf() < chance

	var aim_point := chest
	if not hit:
		# Miss close enough that you see and hear it go by.
		var offset := Vector3(randf_range(-1.0, 1.0), randf_range(-0.6, 0.8), randf_range(-1.0, 1.0))
		aim_point = chest + offset.normalized() * randf_range(0.7, 1.5)

	var dir := (aim_point - from).normalized()
	var to := from + dir * (shoot_range + 20.0)
	# Missed shots ignore the player's hitbox so a "miss" can't land by accident.
	# (Tree tops stop the AI's shots too, 0.17.13; and shut doors, 0.21.19.)
	var mask := (1 | _target_layer() | Door.LAYER | BoxMap.LEAVES_LAYER) if hit else (1 | Door.LAYER | BoxMap.LEAVES_LAYER)
	var query := PhysicsRayQueryParameters3D.create(from, to, mask, [get_rid()])
	query.hit_from_inside = true
	var result := space.intersect_ray(query)
	var end := to
	if not result.is_empty():
		end = result.position
		if result.collider == _target:
			_hit_target()
		else:
			Effects.impact(get_tree().current_scene, end, result.normal, Color(0.85, 0.8, 0.6))
			WorldSounds.impact(get_tree().current_scene, end, result.normal, true)
	if not hit:
		_near_miss_rival(from, end)

	BoxMap.break_window_along(self, from, end, false)   # (0.18.8: its shots break glass too, and pass through)
	fired.emit(end)
	_shot_noise()
	net_fired(end)  # the tracer and sound still come from the gun


## Its shot is a noise other AI may hear (0.36.11, owner): a scav, Raider, sniper or Bon's shot is heard by the AI PMCs
## in the raid only (what AI do among themselves stays as it was); an AI PMC's is heard by everyone (PmcAI).
func _shot_noise() -> void:
	_noise_to(&"pmc_bots")


## Tells the AI in `group` (never itself) about its shot: `hear_noise(pos, radius, true)`, the call a player's shot
## makes, with the radius of the gun it carries (ItemDB "noise"; 25 if unknown, the server's default for a player).
func _noise_to(group: StringName) -> void:
	var listeners := RaidScope.nodes(self, group)
	if listeners.is_empty():
		return
	var radius := float(ItemDB.ITEMS.get(carried_gun, {}).get("noise", 25.0))
	for other in listeners:
		if other != self:
			other.hear_noise(global_position, radius, true)


## The physics layer its target's body is on: players' (2), or the AI's (4) when it fights an AI (0.36.10).
func _target_layer() -> int:
	var rival := _target as Scav
	return rival.collision_layer if rival != null else 2


## A shot at an AI it fights that missed (0.36.10): passing close by, it turns that AI toward it, as a player's shot
## passing close does (RaidWorld.shot_noise; a player hears AI shots go by themselves).
func _near_miss_rival(from: Vector3, end: Vector3) -> void:
	var rival := _target as Scav
	if rival == null or not is_instance_valid(rival):
		return
	var chest := rival.global_position + Vector3(0, 1.2, 0)
	if Geometry3D.get_closest_point_to_segment(chest, from, end).distance_to(chest) <= rival.near_miss_radius:
		rival.notice_near_miss(global_position)


## Suppressing: a shot at roughly `point` (where you were); it hits you only if you're in the way.
func _fire_at_point(point: Vector3) -> void:
	var space := get_world_3d().direct_space_state
	var from := global_position + Vector3(0, 1.65, 0)
	if _door_in_way(point):
		_suppress_left = 0.0   # (you shut a door on it: it stops pinning a door down and goes after you, 0.23.2)
		_hold_fire()
		return
	var aim := point + Vector3(randf_range(-0.8, 0.8), randf_range(-0.4, 0.6), randf_range(-0.8, 0.8))
	var to := from + (aim - from).normalized() * (shoot_range + 20.0)
	var query := PhysicsRayQueryParameters3D.create(from, to, 1 | _target_layer() | Door.LAYER | BoxMap.LEAVES_LAYER, [get_rid()])
	query.hit_from_inside = true
	var result := space.intersect_ray(query)
	var end := to
	if not result.is_empty():
		end = result.position
		if result.collider == _target:
			_hit_target()
		else:
			Effects.impact(get_tree().current_scene, end, result.normal, Color(0.85, 0.8, 0.6))
			WorldSounds.impact(get_tree().current_scene, end, result.normal, true)
			_near_miss_rival(from, end)
	BoxMap.break_window_along(self, from, end, false)   # (0.40.28: pinning-down shots break glass like aimed ones)
	fired.emit(end)
	_shot_noise()
	net_fired(end)


## Its shots from the eyes reach `point` (within 3 m) past the world's walls: worth pinning down (0.40.28).
func _has_line_to(point: Vector3) -> bool:
	var eyes := global_position + Vector3(0, 1.65, 0)
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(eyes, point, 1, [get_rid()]))
	return hit.is_empty() or (hit.position as Vector3).distance_to(point) < 3.0


## A shut door between its eyes and `point` (0.23.2, owner: the AI still tried to shoot through shut doors; their
## shots stopped at the door since 0.21.19, but suppressing fire kept hammering the door you'd just shut).
func _door_in_way(point: Vector3) -> bool:
	var eyes := global_position + Vector3(0, 1.65, 0)
	var query := PhysicsRayQueryParameters3D.create(eyes, point, Door.LAYER, [get_rid()])
	return not get_world_3d().direct_space_state.intersect_ray(query).is_empty()


## Just lost you: if another AI is fighting you too and nobody's suppressing yet, it pins you down and sends the
## nearest other one around to flank you. True if it's suppressing now.
func _try_suppress() -> bool:
	if not _may_suppress or _lost_sight_time > 1.0:
		return false
	_may_suppress = false   # (decided once each time it loses you)
	if randf() > suppress_chance or global_position.distance_to(_last_seen) > _fire_reach() * 0.8:
		return false
	if _door_in_way(_suppress_at + Vector3(0, 1.1, 0)):
		return false   # (gone through a door and shut it: nothing to pin down, 0.23.2)
	if not _has_line_to(_suppress_at + Vector3(0, 1.1, 0)):
		return false   # (0.40.28: a wall between it and that spot: its bursts would only hit the wall)
	var flanker: Scav = null
	var best := 40.0
	for node in RaidScope.nodes(self, &"enemies"):
		var ally := node as Scav
		if ally == null or ally == self or ally.faction != faction or ally.state != State.ENGAGE or ally._target != _target:
			continue
		if ally._opening and ally._can_see:
			continue   # (it's about to open fire on you: it doesn't break off to flank first)
		if ally._suppress_left > 0.0:
			return false   # someone already is
		var d := ally.global_position.distance_to(global_position)
		if d < best and not ally.holds_position and not ally.is_wounded() and ally._cover_phase in [Cover.NONE, Cover.HOLDING]:
			best = d
			flanker = ally
	if flanker == null:
		return false
	_suppress_left = suppress_time
	_bark_left = 0.0
	_bark("push")
	var to_target := _flat(_last_seen - flanker.global_position)
	flanker._try_flank(to_target, to_target.length())
	flanker._bark_left = 0.0
	flanker._bark("flank")
	return true
## Fighting from cover: where it peeks out from, how long this peek has left, how many peeks before it re-thinks,
## and how long it's stood at the peek spot without seeing you.
var _peek_point := Vector3.INF
var _peek_left := 0.0
var _peeks_left := 0
var _advance_check_left := 0.0
var _suppress_left := 0.0
var _may_suppress := true
var _was_wounded := false
## The cover spot it's heading for is low (only hides it crouched); it's crouching there now; how crouched it looks.
var _cover_low := false
var _found_low := false
var _peek_blind := 0.0
## Settling in (opening_shot_accuracy): shots fired since it started shooting, and when the last one was.
var _opening_shots := 0
var _last_shot_at := -1000.0


## Settling in (opening_shot_accuracy): this shot's hit chance multiplier, counting it as fired.
func _settling_in() -> float:
	var now := Time.get_ticks_msec() / 1000.0
	if now - _last_shot_at > opening_reset:
		_opening_shots = 0
	_last_shot_at = now
	_opening_shots += 1
	return opening_shot_accuracy[_opening_shots - 1] if _opening_shots <= opening_shot_accuracy.size() else 1.0


## Chance a bullet hits at `dist` meters (before point blank, sprinting and flinch adjustments).
func hit_chance(dist: float) -> float:
	if dist <= accuracy_range:
		return lerpf(accuracy_near, accuracy_far, dist / maxf(accuracy_range, 0.01))
	return lerpf(accuracy_far, accuracy_long, clampf((dist - accuracy_range) / maxf(shoot_range - accuracy_range, 1.0), 0.0, 1.0))


## Tracer, sound and flash from the gun for a shot ending at `end` (puppets: one the server's scav fired).
func net_fired(end: Vector3) -> void:
	var muzzle_pos := muzzle.global_position
	var world := get_tree().current_scene
	Effects.tracer(world, muzzle_pos, end)
	var camera := Hearing.listener(world)
	var heard := camera.global_position.distance_to(muzzle_pos) if camera else 0.0
	var place := GunSounds.Place.ROOM if Hearing.indoors else GunSounds.Place.OUTDOOR
	var block := Hearing.block_of(camera, muzzle_pos)
	var stream := GunSounds.shot_for(carried_gun, heard, place, block, Hearing.behind(camera, muzzle_pos))
	if Hearing.shot_heard(world, muzzle_pos, end, stream.get_length()):   # (0.38.13: less war far off)
		Effects.shot_at(world, stream, muzzle_pos,
			shot_volume_db + Hearing.at_you_db(world, muzzle_pos, end, shot_unit_size) + GunSounds.block_db(block),
			shot_pitch, shot_unit_size, GunSounds.block_delay(block))
		Hearing.gunshot(world, muzzle_pos, end, shot_volume_db)
	Hearing.heard_shot(world, muzzle_pos)   # (0.30.3: a fight ducks the ambience)
	_muzzle_flash_time = 0.05
	if body_pose != null:
		body_pose.kick()
		var chest := global_position + Vector3(0, 1.3, 0)
		_gun_slope = atan2(end.y - chest.y, Vector2(end.x - chest.x, end.z - chest.z).length())
		_gun_slope_left = GUN_SLOPE_TIME


## Bash wind-up sound (puppets: the server's scav started one).
func net_bash_started() -> void:
	Effects.sound_at(get_tree().current_scene, BASH_SOUND, global_position, -4.0, 0.1, 0.8, 6.0, 30.0)
