extends "res://scripts/scav_fight.gd"
## How the AI answers a hit, at any distance and whatever it was doing (0.43.0, owner: "when they get shot, they need to do
## something"). Three layers:
## 1. The jolt: every hit, at once: the body snaps away from the shot (looks only, scav.gd `_show_hit`).
## 2. The stumble: a hit on the move breaks its stride for a moment, at most once per STUMBLE_GAP.
## 3. The answer: one short act that suits who it is (`hit_style`), at most one per answer_gap seconds: drops to a knee,
##    jumps aside, bolts for cover, turns and fires. Then the fight brain goes on, knowing where the shot came from.
## Nothing here can hold it helpless: between answers a fast gun only gets jolts, and only the first hit of a flinch
## delays its fire (`flinch_fire_delay`), as before.
## What it knows of the shooter stays as it was: someone it can't see gave away the direction, not the spot (`_unseen_spot`).

## SCARED: scavs and deckhands duck or bolt, holding their fire. TRAINED: Raiders, Troopers and guards take a knee or step
## aside and shoot back. BOSS: never ducks, turns on you at once, even off a path that led away from you. PMC: like a player,
## steps or crouches while firing, zigzags on the run. PERCH: snipers drop to a knee and keep aiming. OWN: only the jolt
## (Volt: volt.gd has his answers).
enum HitStyle { SCARED, TRAINED, BOSS, PMC, PERCH, OWN }
@export_group("Hit reactions")
@export var hit_style := HitStyle.SCARED
## Seconds between two answers (random in between).
@export var answer_gap := Vector2(2.2, 3.4)

enum Answer { NONE, DUCK, STEP, TURN }
const STUMBLE_TIME := 0.28
const STUMBLE_GAP := 1.6
const STUMBLE_SPEED := 0.3
const STEP_TIME := Vector2(0.35, 0.5)
## A boss hit from somewhere he can't see stops and turns to it this long.
const TURN_TIME := Vector2(0.6, 1.0)
## How long each kind stays down: SCARED holds its fire meanwhile, the others shoot from the knee.
const DUCK_TIME := {HitStyle.SCARED: Vector2(0.5, 0.8), HitStyle.TRAINED: Vector2(0.8, 1.4), HitStyle.PMC: Vector2(0.4, 0.8),
	HitStyle.PERCH: Vector2(0.6, 0.9)}
## The share of answers that are a knee, and (scavs caught out with nobody in sight) that are a run for cover.
const DUCK_CHANCE := {HitStyle.SCARED: 0.45, HitStyle.TRAINED: 0.5, HitStyle.PMC: 0.35, HitStyle.PERCH: 1.0}
## (AI PMCs don't bolt: they have their own ways into cover, and up close they press you, PmcAI._presses.)
const BOLT_CHANCE := {HitStyle.SCARED: 0.45, HitStyle.TRAINED: 0.25}
const BOLT_RADIUS := 8.0
## Turned round by a hit on its way somewhere, it stands and fires this long before it goes on.
const TURN_FIGHT := Vector2(1.2, 2.2)
## Shot by someone it can't see but could reach: the chance it fires a burst or two back toward where the shot came from.
const BLIND_FIRE := {HitStyle.TRAINED: 0.6, HitStyle.PMC: 0.4, HitStyle.BOSS: 0.8}
const BLIND_FIRE_TIME := Vector2(0.9, 1.6)
## Caught out past its area (`stays_home`) and shot: it stands and fights there this long after each hit, going no farther.
const STAND_GROUND := 4.0

var _answer := Answer.NONE
var _answer_left := 0.0
var _answer_wait := 0.0
var _stumble_left := 0.0
var _stumble_wait := 0.0
var _step_dir := 1.0
var _bolts := false
var _stand_ground_left := 0.0


## Every frame, before the brain.
func _tick_answers(delta: float) -> void:
	_answer_left -= delta
	_answer_wait -= delta
	_stumble_left -= delta
	_stumble_wait -= delta
	_stand_ground_left -= delta
	if _answer_left <= 0.0:
		_answer = Answer.NONE


## A hit from `source` (scav.gd _on_damaged, after its own part). `was_state`: what it was doing before that.
func _answer_the_hit(source: Vector3, was_state: State) -> void:
	if hit_style == HitStyle.OWN or health.is_dead:
		return
	if _stumble_wait <= 0.0 and _flat(velocity).length() > 1.0 and (hit_style != HitStyle.BOSS or health.last_hit_head):
		_stumble_wait = STUMBLE_GAP
		_stumble_left = STUMBLE_TIME
	if stays_home and not _near_home(global_position):
		# (It used to turn its back on whoever shot it and walk home, whatever hit it.)
		_stand_ground_left = STAND_GROUND
		_wary_left = wary_time
	if _windup_left > 0.0 or is_instance_valid(_grenade) or on_stairs() and not _can_see:
		return
	if _answer_wait > 0.0:
		if state == State.ENGAGE and _can_see and _cover_phase == Cover.NONE and is_instance_valid(_target) and _turned_away():
			_turn_and_fight()   # (every time: it never walks on with its back to someone who keeps hitting it)
		return
	_answer_wait = randf_range(answer_gap.x, answer_gap.y)
	if state == State.ENGAGE and was_state == State.ENGAGE:
		if _can_see and is_instance_valid(_target):
			_answer_in_sight()
		else:
			_answer_unseen(source)
	elif was_state in [State.IDLE, State.INVESTIGATE, State.SEARCH] and state == State.ALERT:
		_answer_caught_out()
	elif state == State.IDLE:
		_step_aside()   # (an AI PMC running off that doesn't stop to fight: it swerves)


## In a fight with whoever shot it in view.
func _answer_in_sight() -> void:
	var dist := _flat(_target.global_position - global_position).length()
	if hit_style == HitStyle.BOSS:
		if _turned_away():
			_turn_and_fight()
		_weave_side = -_weave_side   # (jinks the other way)
		_weave_left = randf_range(0.4, 0.8)
		return
	match _cover_phase:
		Cover.NONE:
			if _turned_away():
				_turn_and_fight()
			_duck_or_step(dist)
		Cover.HOLDING:
			if perch_ducks:
				return
			_drop_cover()   # (that cover doesn't hide it: it fights)
			tactic = Tactic.NONE
			_duck_or_step(dist)
		Cover.MOVING:
			if perch_ducks:
				return
			# Under fire on its way: some shoot back over the shoulder, the way they do on other runs.
			if dist <= shoot_range and _flat(_cover_point - global_position).length() > RUN_BURST_MIN * 2.0 and randf() < maxf(run_fire, 0.33):
				_runs_shooting = true
				_run_quiet_left = 0.0
		Cover.FLANKING:
			pass   # (it breaks that off by itself, _update_cover)


## In a fight with whoever shot it out of view: it turns to where that came from and gets low, away, or fires back that way.
func _answer_unseen(source: Vector3) -> void:
	var from := _unseen_spot(source)
	_last_seen = from
	_lost_sight_time = 0.0
	if _cover_phase in [Cover.HOLDING, Cover.PEEKING] and not perch_ducks:
		if hit_style == HitStyle.BOSS:
			_drop_cover()   # (it didn't hide him: he doesn't sit there and take it)
		elif is_instance_valid(_target) and (not _cover_still_hides() or (not _cover_low
				and not _all_hidden(get_world_3d().direct_space_state, _target.eye_position(), global_position))):
			_drop_cover()
			_cover_cooldown_left = 0.0
			_try_take_cover(cover_search_radius)
			if _cover_phase != Cover.NONE:
				tactic = Tactic.COVER
				return
		else:
			_cover_low = true   # (down on a knee behind it, and stays a moment longer)
			_cover_hold_left = maxf(_cover_hold_left, 0.8)
			return
	if _cover_phase != Cover.NONE:
		return
	if hit_style == HitStyle.BOSS:
		_fled_left = 0.0   # (lying low somewhere that doesn't hide him: he thinks again)
	if _fires_blind(from):
		return
	if hit_style == HitStyle.BOSS:
		tactic = Tactic.NONE   # (thinks again, about where the shot came from)
		_hit_since_decide = true
		_answer = Answer.TURN
		_answer_left = randf_range(TURN_TIME.x, TURN_TIME.y)
		return
	if randf() < float(BOLT_CHANCE.get(hit_style, 0.0)) * 1.5 and not holds_position:
		_bolts = true
	tactic = Tactic.NONE
	_hit_since_decide = true
	_duck_or_step(_flat(from - global_position).length())


## A burst or two back toward where the shot came from.
func _fires_blind(from: Vector3) -> bool:
	if randf() >= float(BLIND_FIRE.get(hit_style, 0.0)) or _reload_left > 0.0 or global_position.distance_to(from) > _fire_reach() * 0.8 or _fogged(from):
		return false
	var at := from + Vector3(0, 1.1, 0)
	if _door_in_way(at) or not _has_line_to(at):
		return false
	_suppress_at = from
	_suppress_left = randf_range(BLIND_FIRE_TIME.x, BLIND_FIRE_TIME.y)
	_fire_timer = minf(_fire_timer, maxf(flinch_fire_delay, aim_time))
	_tactic_time = 0.0
	tactic = Tactic.SUPPRESS
	return true


## It hadn't noticed anyone: the shot is the first it knows of it (it's already turning, `_alert`).
func _answer_caught_out() -> void:
	if hit_style == HitStyle.BOSS:
		return
	if hit_style != HitStyle.PERCH and randf() < float(BOLT_CHANCE.get(hit_style, 0.0)):
		_bolts = true   # (as soon as it's turned: _decide)
		return
	_duck_or_step(_flat(_last_seen - global_position).length())


## Where it thinks someone it can't see shot it from: only the direction and roughly how far.
func _unseen_spot(source: Vector3) -> Vector3:
	return _rough_spot(source)


## Down on a knee, or a quick step to the side.
func _duck_or_step(dist: float) -> void:
	if dist > melee_range * 3.0 and randf() < float(DUCK_CHANCE.get(hit_style, 0.0)) and _knee_is_fair():
		var time: Vector2 = DUCK_TIME[hit_style]
		_answer = Answer.DUCK
		_answer_left = randf_range(time.x, time.y)
		if hit_style != HitStyle.SCARED and tactic in [Tactic.CHASE, Tactic.PUSH]:
			_turn_and_fight()   # (it shoots from the knee, then comes on)
		return
	_step_aside()


func _step_aside() -> void:
	if holds_position:
		return
	_answer = Answer.STEP
	_answer_left = randf_range(STEP_TIME.x, STEP_TIME.y)
	_step_dir = -_step_dir if randf() < 0.7 else _step_dir


## On a knee it would shoot over something that hides it from you: it stays up there.
func _knee_is_fair() -> bool:
	if hit_style == HitStyle.SCARED or not is_instance_valid(_target) or not _can_see:
		return true
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(
		_target.eye_position(), global_position + Vector3(0, 0.75, 0), 1, [get_rid()])).is_empty()


## It isn't facing whoever it can see: following a path that leads the other way, say.
func _turned_away() -> bool:
	return _flat(-global_basis.z).normalized().dot(_flat(_target.global_position - global_position).normalized()) < 0.7


## Stops where it is, turns to them and fires, then goes on. (0.43.0, owner: Orbit "was walking up a ramp while getting shot
## at and he just wasnt shooting back": coming at someone by a way that led away from them, the AI walked it with its back
## to them, holding its fire.)
func _turn_and_fight() -> void:
	if not is_instance_valid(_target) or _flat(_target.global_position - global_position).length() > shoot_range or _reload_left > 0.0:
		return
	_cover_phase = Cover.NONE
	tactic = Tactic.STAND
	_tactic_time = 0.0
	_stand_time = randf_range(TURN_FIGHT.x, TURN_FIGHT.y)
	_pausing = true
	_reposition_to = Vector3.INF
	_stood_last = true
	_fire_timer = minf(_fire_timer, aim_time)


func _decide(sees: bool, to_target: Vector3, dist: float) -> void:
	if _bolts:
		_bolts = false
		# (From beyond its reach it runs off and lies low instead, as ever: the rest of _decide.)
		if not holds_position and not never_cover and dist > close_fight_range and dist <= _fire_reach() and is_instance_valid(_target):
			_opening = false
			_try_take_cover(BOLT_RADIUS)
			if _cover_phase != Cover.NONE:
				tactic = Tactic.COVER
				_tactic_time = 0.0
				_hit_since_decide = false
				return
			_step_aside()
	super(sees, to_target, dist)


## Standing its ground out past its area: no farther from home than it is.
func _strays_from_guards(goal: Vector3) -> bool:
	if _stand_ground_left > 0.0 and not _near_home(global_position):
		return _flat(goal - home_center).length() > _flat(global_position - home_center).length() - 1.0
	return super(goal)


## The answer on top of what the brain wants this frame (`desired`): how it moves instead.
func _answering(delta: float, desired: Vector3) -> Vector3:
	if _stumble_left > 0.0:
		desired *= STUMBLE_SPEED
	if _answer == Answer.NONE or state not in [State.ALERT, State.ENGAGE, State.IDLE]:
		return desired
	if _cover_phase in [Cover.MOVING, Cover.FLANKING, Cover.HEALING] and _answer != Answer.STEP:
		return desired   # (it's off to cover: that comes first)
	if _answer == Answer.DUCK:
		if hit_style == HitStyle.SCARED:
			_hold_fire()
		return Vector3.ZERO
	if _answer == Answer.TURN:
		if _can_see:
			return desired
		_face(_flat(_last_seen - global_position), delta)
		return Vector3.ZERO
	if on_stairs():
		return desired
	if state == State.IDLE:
		# On the run: swerves off its way.
		var swerve := desired.rotated(Vector3.UP, _step_dir * PI * 0.28)
		return swerve if desired.length() > 1.0 and not _blocked(swerve) and _floor_at(swerve.normalized()) else desired
	var to_shot := _flat((_target.global_position if _can_see and is_instance_valid(_target) else _last_seen) - global_position)
	if to_shot.length() < 0.1 or _cover_phase in [Cover.MOVING, Cover.FLANKING, Cover.HEALING, Cover.HOLDING]:
		return desired
	var side := to_shot.normalized().cross(Vector3.UP) * _step_dir
	if _blocked(side) or not _floor_at(side):
		_step_dir = -_step_dir
		side = -side
		if _blocked(side) or not _floor_at(side):
			return desired
	_face(to_shot, delta)
	return side * move_speed


## Kneeling because it was hit (scav.gd's `_crouched`).
func _ducks_from_hit() -> bool:
	return _answer == Answer.DUCK and state in [State.ALERT, State.ENGAGE] and _cover_phase not in [Cover.MOVING, Cover.FLANKING]
