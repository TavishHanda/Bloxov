class_name BossAI
extends Scav
## How Bon, Raijin, Ace and Orbit choose what to do (owner, 2026-12-30: "I don't like how bosses just stand still for 5
## seconds ... they should have like a list of things they do", and "make like the bosses fun to fight"; Volt has his own,
## volt.gd). The moment he loses sight of you, and again after each thing he does, he looks at how the fight stands, gives
## every plan a score and goes with the best one:
##   PUSH   comes round the corner after you        (he's healthy; you're reloading, healing or low; you're close)
##   FLANK  comes round another way                 (you keep going back to the same corner)
##   PIN    a second of fire at your corner, on the move, while his guards go round (you've only just gone)
##   HEAL   gets behind something and patches up once (he's hurt and has room)
##   MOVE   runs to another spot that watches where you'd come out, and waits there a moment
## `likes_*` are who he is: the same fight looks different to each. What he did last scores less, so he doesn't repeat
## himself, and a plan runs to its end or until he sees you, so he doesn't dither.
## What the praised ones have in common, and what it means here:
## - You can tell what he's up to (Halo: "avoid hidden states"; F.E.A.R.'s soldiers say it): he calls each plan out.
## - He answers what you do, not a dice roll (Halo), and doesn't cheat: he knows where you are only as every AI does.
## - He leaves you openings, and you get something for taking them (Doom Eternal; Halo's Hunter): he reloads, where you can see
##   and hear it, and a hit while he patches up costs him that heal.
## - The end of the fight isn't the dullest part (Halo's enemies "break": flee or go berserk): badly hurt they move and patch
##   up more. Raijin turns round altogether (`backs_off_below`; owner, 2026-12-30: "Raijin should come at u at high hp and
##   heal at low like normal"), and once he has nothing left to patch up with he comes at you again.

enum Plan { NONE, PUSH, FLANK, PIN, HEAL, MOVE, HOME }

@export_group("Boss brain")
@export var likes_push := 1.0
@export var likes_flank := 0.7
@export var likes_pin := 0.8
@export var likes_heal := 0.7
@export var likes_move := 0.7
## Above this share of his health he comes at you and doesn't patch up; below it he stops coming, gets out of your sight
## and patches up, as long as he has something to do it with (0: patches up when it suits him).
@export_range(0.0, 1.0) var backs_off_below := 0.0
## Goes quiet as he closes in on where he thinks you are (`sneak_range`); the others come at a run and you hear them.
@export var stalks := false
## Raijin (2027-01-02, owner: "can we make him reset towards teh lab after he loses LOS? i dont want players baiting him up to
## the deck"): comes after you out of his area only while he sees you, and never more than OUT_UP m above it (the deck over
## the lab) or OUT_SIDE m past its edge; farther than that he falls back, firing. Out of his sight out there he goes home
## (Plan.HOME). He isn't a free kill on the way: he turns and fights whoever he sees, behind him too.
@export var goes_home := false

## For the first second (HOLD_AIM) he holds his aim on the corner you went behind, as Raiders and AI PMCs do (0.43.10: peek
## there again and he fires at once), stepping from side to side within HOLD_STEP m of where he stood, not a statue. Then he
## makes up his mind. Against another AI there's no corner to hold (`_holding_aim`): out of his sight this long, it's gone;
## until then he steps back the way he came, so a post between them doesn't have him set off one way and another.
const HOLD_STEP := 1.0
const GONE := 0.35
## How long he fires at the corner you went behind, and stands watching from a new spot (seconds).
const PIN_TIME := Vector2(0.8, 1.5)
const WATCH_TIME := Vector2(1.2, 2.4)
## Between two heals, how far off you have to be, and how far he looks for somewhere to do it.
const HEAL_AGAIN := 12.0
const HEAL_ROOM := 7.0
const HEAL_RETRY := 4.0   # (nowhere to go for it, or he was stopped on the way)
## On his way to do it: come this close and he turns and fights; at the spot, he gives it this long to lose you.
const HEAL_CAUGHT := 3.5
const HEAL_SETTLE := 0.5
const HEAL_WALK := 16.0
## A new spot: this far from where you went, and the longest walk there.
const MOVE_NEAR := 7.0
const MOVE_FAR := 18.0
const MOVE_WALK := 24.0
const BREAK_OUT_WALK := 40.0   # (from a spot he's been stuck shooting at)
## The longest way round to you.
const FLANK_WALK := 30.0
## The same corner: within this many meters, within this many seconds.
const CAMP_ROOM := 6.0
const CAMP_TIME := 30.0
## Backed into a corner this long with you too close for him (`stand_off`), or shooting it out from one spot this long, he
## goes to another.
const CORNERED := 1.2
const ROOTED := 4.0
const ROOTED_ROOM := 1.2
const SAY_GAP := 2.0
const OUT_UP := 5.0
const OUT_SIDE := 10.0
## Plans he tries at one go: looking for a spot takes the computer a while, so the rest wait for the next go.
const TRIES := 2

var plan := Plan.NONE
var _last_plans: Array[int] = []
var _watch_left := 0.0
var _heal_wait := 0.0
var _off_to_heal := false
var _settling := 0.0
var _seen_healing := 0.0
## Where and when you got out of his sight lately: [place, his clock].
var _corners: Array = []
var _saw := false
var _cornered := 0.0
var _rooted := 0.0
var _rooted_at := Vector3.INF
var _breaking_out := 0.0
var _idle := 0.0
var _home_spot := Vector3.ZERO
var _home_time := 0.0
const HOME_GIVE_UP := 60.0
## Noise from outside his area stops him to look that way at most this often (seconds): he goes on with his patrol.
const LOOK_OUT_GAP := 25.0
var _looked_out_at := -INF


func _physics_process(delta: float) -> void:
	_heal_wait -= delta
	super(delta)


func _set_state(new_state: State) -> void:
	plan = Plan.NONE
	_watch_left = 0.0
	_off_to_heal = false
	super(new_state)


## Low, with something left to patch up with: he keeps away from you.
func _backs_off() -> bool:
	return _heals_left > 0 and health.current < health.max_health * backs_off_below


func _can_push(dist: float) -> bool:
	return not _backs_off() and super(dist)


func _can_chase(dist: float) -> bool:
	return not _backs_off() and super(dist)


func _sneaking() -> bool:
	return stalks and super()


## Out of his area (`goes_home`).
func _is_out() -> bool:
	return goes_home and not _in_home(global_position)


## As far out as he'll come after someone.
func _too_far_out(at: Vector3) -> bool:
	return goes_home and home_radius > 0.0 and (not _in_height(at, OUT_UP) or _flat(at - home_center).length() > home_radius + OUT_SIDE)


func _strays_from_guards(goal: Vector3) -> bool:
	if goes_home and (_too_far_out(goal) or (not _can_see and not _in_home(goal))):
		return true
	return super(goal)


## Noise and calls from outside his area: he looks that way, he doesn't go.
func _keeps_in_from(pos: Vector3) -> bool:
	if goes_home and not _in_home(pos):
		if not _is_responding() and _alive_time - _looked_out_at > LOOK_OUT_GAP:
			_looked_out_at = _alive_time
			_hold_alert(pos)
		_wary_left = wary_time
		return true
	return super(pos)


## On his way home: as quick to turn on you as when he's after you.
func _go_home(delta: float) -> Vector3:
	_lost_sight_time = 0.0
	_home_time += delta
	if not _is_out() or _home_time > HOME_GIVE_UP:
		# Back: looks round, then goes on with his patrol.
		_wary_left = wary_time
		_set_state(State.SEARCH)
		return Vector3.ZERO
	var move := _path_velocity(_home_spot, move_speed)
	_face(move, delta)
	_hold_fire()
	return move


## You got away out of his area: he looks round, no hunting for you out there.
func _start_hunt() -> void:
	if goes_home and not _in_home(_last_seen):
		return
	super()


func _find_home() -> Vector3:
	return AINav.closest(self, home_center)


## With nobody left to send in, a commander comes himself.
func _alone() -> bool:
	return _has_followers and _nearest_follower() == null


## Pinning you down and sending men round is a plan of his here, not the 5 seconds of it every AI has.
func _try_suppress() -> bool:
	return false


func _try_corner_fire() -> bool:
	return false


## In a fight he patches up when he decides to; once it's over, as everyone does.
func _quiet_enough_to_heal() -> bool:
	return (state != State.ENGAGE or _fled_left > 0.0) and super()


func _start_heal() -> void:
	_heal_wait = HEAL_AGAIN
	_off_to_heal = false
	_bark_left = 0.0
	super()


func _take_hit(source_position: Vector3) -> void:
	if is_healing() and _heals_left > 0:
		_heals_left -= 1   # (caught at it: that one's gone)
	super(source_position)


func _fight(delta: float, sees: bool, to_target: Vector3, dist: float) -> Vector3:
	if stand_off != Vector2.ZERO and _alone():
		stand_off = Vector2.ZERO
		_say("push")
	if sees:
		plan = Plan.NONE
		_watch_left = 0.0
		if _cover_phase == Cover.NONE:
			_off_to_heal = false
		if _backs_off() and _heal_wait <= 0.0 and _cover_phase == Cover.NONE and _windup_left <= 0.0:
			# Low and in your sight: out of it, to patch up. Come at him on the way and he turns to fight.
			_heal_wait = HEAL_RETRY
			if _begin(Plan.HEAL, to_target):
				plan = Plan.HEAL
				_hit_since_decide = false
		if global_position.distance_to(_rooted_at) > ROOTED_ROOM:
			_rooted_at = global_position
			_rooted = 0.0
		if goes_home and _is_out() and (tactic != Tactic.STAND or _reposition_to == Vector3.INF) and (_too_far_out(global_position) or _too_far_out(_target.global_position)) \
				and _cover_phase == Cover.NONE and _windup_left <= 0.0:
			# As far as he comes: back toward home, firing at you as he goes.
			tactic = Tactic.STAND
			_tactic_time = 0.0
			_pausing = true
			_reposition_to = _find_home()
			_breaking_out = 3.0
		_rooted += delta
		if (_cornered > CORNERED or _rooted > ROOTED) and _cover_phase == Cover.NONE and _windup_left <= 0.0:
			_cornered = 0.0
			_rooted = 0.0
			_break_out()
	elif _saw:
		_breaking_out = 0.0
		_note_hiding()
	_saw = sees
	_breaking_out -= delta
	if plan == Plan.HOME and not sees and _cover_phase == Cover.NONE and tactic == Tactic.PURSUE:
		return _go_home(delta)
	var watching := _watch_left > 0.0 and not sees and _cover_phase == Cover.NONE
	var lost := _lost_sight_time
	if watching:
		_watch_left -= delta
		_fled_left = 1.0   # (stands watching that way: scav_fight.gd, PURSUE)
	var move := super(delta, sees, to_target, dist)
	if watching:
		_fled_left = 0.0
		if not sees:
			_lost_sight_time = lost + delta
	_idle = _idle + delta if plan == Plan.PUSH and move.length() < 0.3 else 0.0
	if sees or _cover_phase != Cover.NONE:
		return move
	# On the move while he fires at a corner or watches one, never a statue.
	if tactic == Tactic.PURSUE and plan == Plan.NONE and _holding_aim():
		var corner := _flat(_corner_at - global_position)
		var back := _flat(_corner_from - global_position)
		if back.length() > HOLD_STEP:
			_weave_side = 1.0 if corner.normalized().cross(Vector3.UP).dot(back) > 0.0 else -1.0
			_weave_left = 0.3
		return _weaving(delta, Vector3.ZERO, corner, move_speed * 0.6)
	if tactic == Tactic.SUPPRESS or watching:
		var that_way := _flat((_suppress_at if tactic == Tactic.SUPPRESS else _last_seen) - global_position)
		return _weaving(delta, Vector3.ZERO, that_way, move_speed * (0.8 if tactic == Tactic.SUPPRESS else 0.45))
	return move


## Off to patch up: he backs away to the spot firing at you, and isn't turned round by every hit on the way.
func _update_cover(delta: float, sees: bool, to_target: Vector3, dist: float) -> Vector3:
	if _cover_phase == Cover.HEALING:
		# Part of him shows and there's nowhere better a step away: he gets up and fights.
		_seen_healing = _seen_healing + delta if sees and _tuck_left <= 0.0 else 0.0
		if _seen_healing > SEEN_IN_COVER:
			_seen_healing = 0.0
			_cover_phase = Cover.NONE
			_heal_wait = HEAL_RETRY
			return Vector3.ZERO
	if not _off_to_heal or _cover_phase not in [Cover.MOVING, Cover.HOLDING]:
		return super(delta, sees, to_target, dist)
	var move := _path_velocity(_cover_point, move_speed)
	var there := _flat(_cover_point - global_position).length() < 0.4 or _cover_stuck(move)
	if sees:
		_face(to_target, delta)
		_update_shooting(delta, dist)
	else:
		_face(move if not there else _flat(_last_seen - global_position), delta)
		_hold_fire()
	if there:
		_settling += delta
		move = Vector3.ZERO
		if not sees:
			_start_heal()
			return move
		move = _tuck_in(delta, sees)
	if (sees and dist < HEAL_CAUGHT) or _settling > HEAL_SETTLE:
		_cover_phase = Cover.NONE
		_off_to_heal = false
		_heal_wait = HEAL_RETRY
	return move


func _should_rethink(sees: bool, dist: float) -> bool:
	if plan == Plan.HOME and not sees and tactic == Tactic.PURSUE:
		return false
	if not sees and tactic == Tactic.PURSUE and plan == Plan.NONE and _holding_aim():
		return false
	if not sees and tactic == Tactic.PURSUE and _rush_to == Vector3.INF and _fled_left <= 0.0 and (plan != Plan.PUSH or _idle > 0.7):
		return true   # (done watching, or he can't come any farther: Bon at the end of his guards' leash)
	if sees and _breaking_out > 0.0 and _reposition_to != Vector3.INF and tactic == Tactic.STAND:
		return false   # (on his way, whatever you do)
	return super(sees, dist)


func _decide(sees: bool, to_target: Vector3, dist: float) -> void:
	if sees or _bolts or (_hit_since_decide and _sniped_boss(dist)) or _target == null or not is_instance_valid(_target):
		super(sees, to_target, dist)
		return
	_tactic_time = 0.0
	_rush_to = Vector3.INF
	_hit_since_decide = false
	_pausing = false
	_chase_break = false
	_reposition_to = Vector3.INF
	if _fled_left > 0.0:
		plan = Plan.NONE
		tactic = Tactic.PURSUE   # (ran from a sniper: he lies low a while, as ever)
		return
	if plan == Plan.MOVE and _watch_left <= 0.0 and _flat(_cover_point - global_position).length() < 1.5:
		# Just got to his new spot: watches from there a moment before he makes up his mind again.
		plan = Plan.NONE
		_watch_left = randf_range(WATCH_TIME.x, WATCH_TIME.y)
		tactic = Tactic.PURSUE
		return
	if _holding_aim() and plan == Plan.NONE:
		tactic = Tactic.PURSUE
		return
	if _lost_sight_time < GONE and plan == Plan.NONE:
		_weave_side = -_weave_side
		_weave_left = WEAVE_MAX
		_watch_left = GONE
		tactic = Tactic.PURSUE
		return
	if _is_out():
		# Out after you and lost you: home he goes. (Low, he patches up first if there's somewhere.)
		for choice: int in [Plan.HEAL, Plan.HOME] if _backs_off() and _heal_wait <= 0.0 else [Plan.HOME]:
			if _begin(choice, to_target):
				plan = choice as Plan
				return
	var scores := _scores(dist)
	var order := scores.keys()
	order.sort_custom(func(a: int, b: int) -> bool: return scores[a] > scores[b])
	var tries := 0
	for choice: int in order:
		if scores[choice] <= 0.0 or tries >= TRIES:
			break
		var works := _begin(choice, to_target)
		_last_plans.push_front(choice)
		if _last_plans.size() > 2:
			_last_plans.pop_back()
		if works:
			plan = choice as Plan
			return
		tries += 1
	# Nothing he can do from here: he keeps that way covered, and thinks again.
	plan = Plan.NONE
	tactic = Tactic.PURSUE
	_watch_left = 0.25


## How good each plan looks right now (0 = not now).
func _scores(_dist: float) -> Dictionary:
	var life := float(health.current) / health.max_health
	var off := _flat(_last_seen - global_position).length()
	var busy := _target_busy() and _lost_sight_time < track_time
	var camp := mini(_times_at_that_corner() - 1, 3)
	var men := _men_free()
	var held_back := _strays_from_guards(_last_seen) or (stand_off.y > 0.0 and off < stand_off.y)
	var low := _backs_off()
	var scores := {
		Plan.PUSH: 0.0 if held_back or low else likes_push * (1.0 if backs_off_below > 0.0 else 0.45 + 0.55 * life) * (1.6 if busy else 1.0)
			* lerpf(1.1, 0.7, clampf((off - 10.0) / 25.0, 0.0, 1.0)) * (0.8 if camp >= 2 else 1.0),
		Plan.FLANK: 0.0 if off > track_range or (goes_home and not _in_home(_last_seen)) else likes_flank * (0.65 + 0.3 * camp),
		Plan.PIN: 0.0 if _lost_sight_time > HOLD_AIM + 0.6 or off > _fire_reach() * 0.8 else likes_pin * (0.75 + 0.25 * men),
		Plan.HEAL: 0.0 if _heals_left <= 0 or _heal_wait > 0.0 or health.current > health.max_health - heal_amount or (backs_off_below > 0.0 and not low)
			else 3.0 if low else likes_heal * minf((1.0 - life) * 2.0, 1.4) * (1.0 if off > HEAL_ROOM else 0.4) * (0.5 if busy else 1.0),
		Plan.MOVE: likes_move * (0.55 + 0.25 * camp) * (1.3 if is_wounded() else 1.0),
	}
	for i in _last_plans.size():
		scores[_last_plans[i]] *= 0.45 if i == 0 else 0.8
	for choice: int in scores:
		scores[choice] *= randf_range(0.85, 1.15)
	return scores


## Sets off on `choice`; false if there's no way to do it from here.
func _begin(choice: int, to_target: Vector3) -> bool:
	match choice:
		Plan.HOME:
			tactic = Tactic.PURSUE
			_home_spot = _find_home()
			_home_time = 0.0
			return _home_spot != Vector3.ZERO
		Plan.PUSH:
			tactic = Tactic.PURSUE
			_say("push")
			return true
		Plan.FLANK:
			if not _try_flank(to_target, _flat(to_target).length(), 1.0 if randf() < 0.5 else -1.0, FLANK_WALK):
				return false
			if _strays_from_guards(_cover_point):
				_cover_phase = Cover.NONE
				return false
			tactic = Tactic.FLANK
			_say("flank")
			return true
		Plan.PIN:
			var at := _suppress_at + Vector3(0, 1.1, 0)
			if _door_in_way(at) or not _has_line_to(at):
				return false
			tactic = Tactic.SUPPRESS
			_suppress_left = randf_range(PIN_TIME.x, PIN_TIME.y)
			_fire_timer = minf(_fire_timer, 0.15)
			_orders_left = 0.0
			_give_orders(0.0)
			return true
		Plan.HEAL:
			# Behind something, a few steps off; with nowhere to go, where he is if you're well away.
			var spot := _find_cover(HEAL_WALK)
			if spot == Vector3.INF:
				if _can_see:
					return false
				if _flat(_last_seen - global_position).length() < HEAL_ROOM * 2.0:
					return false
				_start_heal()
				return true
			_off_to_heal = true
			_settling = 0.0
			_cover_point = spot
			_cover_low = false
			_cover_phase = Cover.MOVING
			_peeks_left = 0
			_peek_point = Vector3.INF
			_note_move_start()
			tactic = Tactic.COVER
			_say("cover")
			return true
		Plan.MOVE:
			var spot := _new_spot(MOVE_NEAR, MOVE_FAR, MOVE_WALK)
			if spot == Vector3.INF:
				return false
			_cover_point = spot
			_cover_low = false
			_cover_phase = Cover.FLANKING
			_note_move_start()
			tactic = Tactic.FLANK
			_say("cover")
			return true
	return false


## Stuck shooting it out from one spot: off to another, firing as he goes.
func _break_out() -> void:
	var spot := _new_spot(stand_off.x, stand_off.y, BREAK_OUT_WALK) if stand_off != Vector2.ZERO else Vector3.INF
	if spot == Vector3.INF:
		spot = _new_spot(MOVE_NEAR, MOVE_FAR, BREAK_OUT_WALK)
	if spot == Vector3.INF:
		return
	tactic = Tactic.STAND
	_reposition_to = spot
	_breaking_out = 10.0
	_say("cover")


## A spot `near` to `far` meters from where he last saw you that looks onto it, well round from where he is and `walk`
## meters away at most, the way there not right past you. INF if there's none.
func _new_spot(near: float, far: float, walk: float) -> Vector3:
	var eyes := _last_seen + Vector3(0, 1.4, 0)
	var space := get_world_3d().direct_space_state
	var spots: Array = []
	var from_you := _flat(global_position - _last_seen).normalized()
	for i in 10:
		var there := _last_seen + Vector3(randf_range(near, far), 0, 0).rotated(Vector3.UP, i * TAU / 10.0 + randf() * 0.6)
		if _flat(there - global_position).length() > walk or from_you.dot(_flat(there - _last_seen).normalized()) > 0.85:
			continue   # (too far, or the side he's on now)
		var spot := _stop_spot(there)
		if spot == Vector3.ZERO or absf(spot.y - _last_seen.y) > 3.5:
			continue
		var step := _flat(spot - global_position).length()
		if step < 5.0 or step > walk or _spot_taken(spot) or _strays_from_guards(spot) or (stays_home and not _near_home(spot)):
			continue
		if not space.intersect_ray(PhysicsRayQueryParameters3D.create(spot + Vector3(0, 1.6, 0), eyes, 1 | Door.LAYER)).is_empty():
			continue
		var round_you := from_you.dot(_flat(spot - _last_seen).normalized())
		spots.append([-round_you * 4.0 - step * 0.25, spot])
	spots.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for entry: Array in spots.slice(0, 3):   # (finding the way there is what costs time)
		var way := AINav.path(self, global_position, entry[1])
		if _gets_to(way, entry[1]) and AINav.path_length(way) <= walk and not _passes_you(way):
			return entry[1]
	return Vector3.INF


## A way that runs right past where he last saw you.
func _passes_you(way: PackedVector3Array) -> bool:
	for point in way:
		if _flat(point - _last_seen).length() < 5.0:
			return true
	return false


## His men in this fight who could go round you.
func _men_free() -> int:
	var men := 0
	for node in RaidScope.nodes(self, &"enemies"):
		var man := node as Scav
		if man != null and man.leader == self and man.state == State.ENGAGE and man._target == _target:
			men += 1
	return men


func _note_hiding() -> void:
	_corners.append([_last_seen, _alive_time])
	while _corners.size() > 8:
		_corners.pop_front()


func _times_at_that_corner() -> int:
	var times := 0
	for corner: Array in _corners:
		if _alive_time - float(corner[1]) < CAMP_TIME and _flat(corner[0] - _last_seen).length() < CAMP_ROOM:
			times += 1
	return maxi(times, 1)


## Too close for him with no way back.
func _back_off(to_target: Vector3, dist: float) -> Vector3:
	var back := super(to_target, dist)
	_cornered = _cornered + _tick_delta if back == Vector3.ZERO and dist < stand_off.x else 0.0
	return back


## Calls out what he's going to do (at most one every SAY_GAP seconds).
func _say(kind: String) -> void:
	if _bark_left <= bark_cooldown - SAY_GAP:
		_bark_left = 0.0
		_bark(kind)
