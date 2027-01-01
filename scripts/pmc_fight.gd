class_name PmcFight
extends PmcStance
## How the AI PMCs fight like players (0.43.6, owner 2026-12-27, "make sure that AI PMC are programmed to fight like the
## real players"): what only Bloxov did before (0.40.60), moved here so every AI PMC does it: a new cover and another spot
## to look out from after each peek, backing off to patch up when badly hurt, and a grenade at someone who camps. No
## better numbers. How they lean, crouch and lie down: pmc_stance.gd. PmcAI (pmc_ai.gd) builds on this; scavs, Raiders and bosses never use it (their behaviour is locked).

## New cover, new angle: a cover or peek spot he used in the last USED_FOR s counts as taken (within USED_NEAR m).
const USED_FOR := 25.0
const USED_NEAR := 3.0
const NEXT_COVER := 10.0
const ANGLE_FROM := 1.5
const ANGLE_TO := 4.5
## Badly hurt with a heal left he runs to cover farther off and patches up as soon as he has been out of sight QUIET s.
const RETREAT_FAR := 28.0
const RETREAT_QUIET := 1.5
const RETREAT_COOLDOWN := 15.0
## Grenades (`_nades_left`: Bloxov two, a Geared AI PMC the one in its kit, the rest none): thrown at the last spot he SAW
## you once you've been behind cover round there CAMPING s, from NADE_NEAR-NADE_FAR m, at most one every NADE_GAP s. The same
## grenade as yours, 3 s fuse and all. What it didn't throw is on its body.
const CAMPING := 6.0
const CAMP_SPOT := 4.0
const NADE_NEAR := 10.0
const NADE_FAR := 20.0
const NADE_GAP := 12.0
const NADE_WIND_UP := 0.5

var _used: Array = []             # [spot, seconds left]
var _retreating := false
var _retreat_cooldown := 0.0
var _nades_left := 0
var _nade_gap := 0.0
var _nade_wind_up := 0.0
var _camp_at := Vector3.INF
var _camp_time := 0.0


## Whether it backs off to heal from `foe`, and throws grenades at them (PmcAI: real players only).
func _careful_with(_foe: Node3D) -> bool:
	return true


func _physics_process(delta: float) -> void:
	if not puppet and state != State.DEAD:
		_retreat_cooldown -= delta
		_nade_gap -= delta
		for entry: Array in _used:
			entry[1] -= delta
		_used = _used.filter(func(entry: Array) -> bool: return entry[1] > 0.0)
		if state != State.ENGAGE:
			_camp_at = Vector3.INF
			_nade_wind_up = 0.0
			_retreating = _retreating and _cover_phase == Cover.HEALING
	super(delta)


func _decide(sees: bool, to_target: Vector3, dist: float) -> void:
	if not _try_retreat():
		super(sees, to_target, dist)


func _fight(delta: float, sees: bool, to_target: Vector3, dist: float) -> Vector3:
	return Vector3.ZERO if _update_grenade(delta, sees) else super(delta, sees, to_target, dist)


# --- New cover, new angle ---

func _spot_taken(spot: Vector3) -> bool:
	return _was_used(spot) or super(spot)


func _was_used(spot: Vector3) -> bool:
	return _used.any(func(entry: Array) -> bool: return _flat(entry[0] - spot).length() < USED_NEAR)


func _use(spot: Vector3) -> void:
	if spot != Vector3.INF:
		_used.append([spot, USED_FOR])


## Ducking back in after a peek: into other cover close by, with another spot to look out from, if there is any.
func _update_peek(delta: float, sees: bool, to_target: Vector3, dist: float) -> Vector3:
	var move := super(delta, sees, to_target, dist)
	if _cover_phase == Cover.MOVING:
		_change_angle()
	return move


func _change_angle() -> void:
	_use(_peek_point)
	_use(_cover_point)
	var spot := _find_cover(NEXT_COVER)
	if spot == Vector3.INF:
		return
	var low := _found_low
	var look := _angle_from(spot)
	if look == Vector3.INF:
		return
	_cover_point = spot
	_cover_low = low
	_peek_point = look
	_note_move_start()


## A step out of the cover at `spot` with a clear line to where he last saw you, not one he looked out from lately.
func _angle_from(spot: Vector3) -> Vector3:
	var best := Vector3.INF
	var best_walk := INF
	for i in 12:
		for r: float in [ANGLE_FROM, 3.0, ANGLE_TO]:
			var at := _stop_spot(spot + Vector3(r, 0, 0).rotated(Vector3.UP, i * TAU / 12.0))
			if at == Vector3.ZERO or absf(at.y - spot.y) > 1.0 or _was_used(at):
				continue
			var walk := _flat(at - spot).length()
			if walk < 1.0 or walk >= best_walk or not _sees_from(at, _last_seen):
				continue
			best = at
			best_walk = walk
	return best


## From standing at `at` he'd see someone's chest at `there`.
func _sees_from(at: Vector3, there: Vector3) -> bool:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(
		at + Vector3(0, 1.6, 0), there + Vector3(0, 1.2, 0), 1 | BoxMap.LEAVES_LAYER)).is_empty()


# --- Grenades ---

## Times how long you've been round the same spot; throws when you've sat out of his sight there too long. True while he
## winds up (he stands still for it).
func _update_grenade(delta: float, sees: bool) -> bool:
	if not is_instance_valid(_target):
		return false
	if _nade_wind_up > 0.0:
		_nade_wind_up -= delta
		_face(_flat(_camp_at - global_position), delta)
		_hold_fire()
		if _nade_wind_up <= 0.0:
			_throw_grenade()
		return true
	if sees:
		var at := _target.global_position
		if _camp_at == Vector3.INF or _flat(at - _camp_at).length() > CAMP_SPOT:
			_camp_at = at
			_camp_time = 0.0
	_camp_time += delta
	if (sees or _nades_left <= 0 or _nade_gap > 0.0 or _camp_at == Vector3.INF or _camp_time < CAMPING or _unseen_time < 1.5
			or _unseen_time > 12.0 or is_hurt() or not _careful_with(_target) or _cover_phase not in [Cover.NONE, Cover.HOLDING]):
		return false
	var dist := _flat(_camp_at - global_position).length()
	if dist < NADE_NEAR or dist > NADE_FAR or _throw_at(_camp_at) == Vector3.ZERO:
		return false
	_nade_wind_up = NADE_WIND_UP
	return true


func _throw_from() -> Vector3:
	return global_position + Vector3(0, 1.7, 0)


## The throw that lands at `spot`, flat or else lobbed; ZERO if a wall is in the way of both.
func _throw_at(spot: Vector3) -> Vector3:
	var from := _throw_from()
	var way := _flat(spot - from)
	for time: float in [way.length() / 15.0, 1.6]:
		var vel := way / time
		vel.y = (spot.y + 0.1 - from.y + 0.5 * Grenade.GRAVITY * time * time) / time
		var at := from
		var clear := true
		for i in range(1, 11):
			var t := time * i / 10.0
			var next := from + vel * t - Vector3(0, 0.5 * Grenade.GRAVITY * t * t, 0)
			var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at, next, 1))
			if not hit.is_empty():
				clear = (hit.position as Vector3).distance_to(spot) < 2.5
				break
			at = next
		if clear:
			return vel
	return Vector3.ZERO


func _throw_grenade() -> void:
	var vel := _throw_at(_camp_at)
	if vel == Vector3.ZERO:
		return
	_nades_left -= 1
	_nade_gap = NADE_GAP
	_camp_time = 0.0
	_nades_thrown += 1
	var left := Array(extra_drops)
	left.erase("grenade")
	extra_drops = PackedStringArray(left)
	var world := get_viewport() as RaidWorld
	if world != null:
		world.ai_throws_grenade(self, _throw_from(), vel)
	else:
		Grenade.spawn(get_parent(), _throw_from(), vel).thrower = self


# --- Backing off ---

## Badly hurt with a heal left: off to cover farther away, and no looking out until he has patched up.
func _try_retreat() -> bool:
	if not is_hurt() or _heals_left <= 0 or _retreat_cooldown > 0.0 or not is_instance_valid(_target) or not _careful_with(_target):
		return false
	_retreat_cooldown = RETREAT_COOLDOWN
	var spot := _find_cover(RETREAT_FAR, 4.0)
	if spot == Vector3.INF:
		spot = _find_cover(RETREAT_FAR)
	if spot == Vector3.INF:
		return false
	_cover_point = spot
	_cover_low = _found_low
	_cover_phase = Cover.MOVING
	_strafe_to_cover = false
	_peeks_left = 0
	_peek_point = global_position
	_note_move_start()
	tactic = Tactic.COVER
	_retreating = true
	return true


func _quiet_enough_to_heal() -> bool:
	if _retreating and _cover_phase == Cover.HOLDING and _heals_left > 0 and _unseen_time >= RETREAT_QUIET and _since_threat >= RETREAT_QUIET:
		return true
	return super()


func _update_cover(delta: float, sees: bool, to_target: Vector3, dist: float) -> Vector3:
	if _retreating and _cover_phase == Cover.HOLDING and not sees:
		_cover_hold_left = maxf(_cover_hold_left, 0.2)   # (stays down till he's patched up)
	var was := _cover_phase
	var move := super(delta, sees, to_target, dist)
	if _cover_phase == Cover.NONE and was != Cover.NONE:
		_retreating = false   # (patched up, or you found him: he fights again)
	return move
