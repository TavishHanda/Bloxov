class_name BloxovAI
extends PmcAI
## Bloxov, the super AI PMC (0.40.60, owner 2026-12-22): in 1 raid in BotNames.BLOXOV_ONE_IN that has AI PMCs he takes one bot's place
## (RaidWorld.spawn_bots). The best shot of them (0.43.0, HIS_SKILL) and much smarter. scenes/bloxov_ai.tscn has his
## gear and loot. He is an AI PMC in every system (kills, quests, XP). Nobody is told he's in the raid (owner): his
## black and gold look and his gold name in the kill feed give him away.
## What he does differently is all here, as overrides, so ordinary bots stay as they were: he goes toward gunfire,
## doesn't steer round other AI and never extracts; how he fights is under "How he plays". He searches places but takes nothing.

const GOLD := Color("d9a520")
## His armor, helmet and backpack are dyed to match (0.40.73).
const KIT_BLACK := Color(0.3, 0.3, 0.34)
## His gold trim: [joint, size, middle], in the joint's own space (the model faces -Z).
const TRIM := [
	["Neck", Vector3(0.56, 0.05, 0.545), Vector3(0, 0.375, -0.0127)],
	["Neck", Vector3(0.09, 0.03, 0.44), Vector3(0, 0.55, -0.0127)],
	["Spine", Vector3(0.36, 0.05, 0.03), Vector3(0, 0.66, -0.325)],
	["Spine", Vector3(0.05, 0.3, 0.03), Vector3(-0.28, 0.5, -0.325)],
	["Spine", Vector3(0.05, 0.3, 0.03), Vector3(0.28, 0.5, -0.325)],
	["Spine", Vector3(0.3, 0.05, 0.03), Vector3(0, 0.6, 0.315)],
	["Hips", Vector3(0.8, 0.05, 0.48), Vector3(0, 0.05, 0)],
	["ArmL", Vector3(0.236, 0.1, 0.224), Vector3(-0.006, 0.0, 0)],
	["ArmR", Vector3(0.236, 0.1, 0.224), Vector3(0.006, 0.0, 0)],
	["KneeL", Vector3(0.2, 0.11, 0.03), Vector3(0, -0.03, -0.19)],
	["KneeR", Vector3(0.2, 0.11, 0.03), Vector3(0, -0.03, -0.19)],
]
static var _trim_meshes: Array[BoxMesh] = []


func _ready() -> void:
	super()
	if puppet:
		return
	curious = true
	_nades_left = NADES
	_taken = MAX_TAKEN   # (pockets full from the start: he leaves the loot in the boxes)


## A better shot than any other AI PMC (0.43.0, owner: "the best being bloxov by a longshot"; PmcAI.SKILL). Until then he had the
## same numbers as the rest (owner, 2026-12-22).
const HIS_SKILL := {"aim": 1.2, "wait": 0.75, "react": 0.75, "first": 0.9, "shaken": 0.15}


func _skill() -> Dictionary:
	return HIS_SKILL


## Always himself: none of the six characters' looks or traits.
func dress_as_character(seed_value: int) -> void:
	character_seed = seed_value
	_seeded = true


func apply_character(_mult: Dictionary) -> void:
	pass


## All black (fixed_outfit) with gold trim. The trim is only for screens, never the server.
func pick_look(seed_value: int) -> void:
	super(seed_value)
	WornGear.wear(model as PixelModel, armor, helmet, body_pack, KIT_BLACK)
	if DisplayServer.get_name() == "headless" or model.has_meta("trim"):
		return
	model.set_meta("trim", true)
	if _trim_meshes.is_empty():
		var gold := StandardMaterial3D.new()
		gold.albedo_color = GOLD
		gold.roughness = 1.0
		for piece: Array in TRIM:
			var box := BoxMesh.new()
			box.size = piece[1]
			box.material = gold
			_trim_meshes.append(box)
	for i in TRIM.size():
		var joint := model.find_child(TRIM[i][0], true, false) as Node3D
		if joint == null:
			continue
		var part := MeshInstance3D.new()
		part.mesh = _trim_meshes[i]
		part.position = TRIM[i][2]
		joint.add_child(part)


# ---- How he plays -------------------------------------------------------------------------------------------------
# (owner 2026-12-22: "not give him better stats but instead just make him super smart".) Same health, damage and heals
# as any AI PMC; a better aim since 0.43.0. He only knows what he sees and hears. The weaving and the shots at the corner you ducked behind
# are the bosses' settings (`weave`, `corner_fire`, `corner_flank`, bloxov_ai.tscn).

## Ambush: the chance, when he loses you, that he waits out of the way with that spot in his sights; for how long.
const AMBUSH_CHANCE := 0.5
const AMBUSH_MIN := 7.0
const AMBUSH_MAX := 12.0
const AMBUSH_REACH := 14.0
const AMBUSH_OFF := 30.0          # at least this many degrees off the line you last saw him on
## Distance: he keeps this far from a shotgun and comes at a sniper from up to SNIPER_CHASE m. He knows the gun by its
## shot (its noise), so a suppressor hides it.
const SHOTGUN_KEEP := 18.0
const SNIPER_CHASE := 60.0
## Grenades (owner 2026-12-22: "yes, plus grenades"; the bosses have none): this many. What he didn't throw is on his body.
const NADES := 2
## Gunfire farther off than OVERLOOK_BEYOND m: he stops OVERLOOK_AT m short with a view of it, watches OVERLOOK_WAIT s
## and leaves two AI that are busy with each other to it, then goes in.
const OVERLOOK_BEYOND := 40.0
const OVERLOOK_AT := 30.0
const OVERLOOK_WAIT := 10.0

var _ambush_at := Vector3.INF
var _ambush_left := 0.0
var _ambush_rolled := false
var _their_gun := ""              # "shotgun", "sniper" or "" (anything else, or not heard yet)
var _own_chase := 0.0
var _overlook := Vector3.INF
var _overlook_left := 0.0


## He stays until the raid ends.
func wants_to_leave() -> bool:
	return false


## No fixed route: he roams from place to place (never the boss's area, `places`) and to any shooting he hears.
func _pick_route() -> void:
	_route_picked = true


## Nobody to steer round.
func _others_at() -> Array:
	return []


func _keep_apart() -> void:
	pass


## He backs off from other AI as he does from players (`_try_retreat`).
func _check_break_off() -> void:
	pass


func _careful_with(_foe: Node3D) -> bool:
	return true


## (0.41.4, owner: he hid from nearly every hit.) Close to a player he presses like any AI PMC: shoots back instead of
## ducking from their shots, and doesn't stay out of sight longer than HIDE_MOST s (`_come_out`), ambushes included,
## unless he's patching up.
const HIDE_MOST := 4.0
const OUT_FOR := 3.0


func _come_out() -> void:
	if (state != State.ENGAGE or _unseen_time < HIDE_MOST or _cover_phase == Cover.HEALING or _retreating or is_reloading()
			or _nade_wind_up > 0.0 or not _presses()):
		return
	_ambush_left = 0.0
	_ambush_rolled = true
	if _cover_phase in [Cover.HOLDING, Cover.MOVING]:
		_cover_phase = Cover.NONE
		tactic = Tactic.NONE
		_cover_cooldown_left = maxf(_cover_cooldown_left, OUT_FOR)


## He doesn't give up on someone he lost: the hunt is his job.
func _gives_up_foe() -> bool:
	return false


func _physics_process(delta: float) -> void:
	if not puppet and state != State.DEAD:
		_overlook_left -= delta
		if state != State.ENGAGE:
			_ambush_left = 0.0
			_ambush_rolled = false
			_their_gun = ""
		_suit_distance()
		_come_out()
	super(delta)
	if not puppet and state == State.SEARCH and _overlook != Vector3.INF:
		var at := _overlook   # (there: watches the fight from here, then goes in)
		_overlook = Vector3.INF
		_overlook_left = OVERLOOK_WAIT
		_watch(at, OVERLOOK_WAIT, true, false)


# --- Fighting: distance, ambush, backing off ---

## What he hears of the one he's fighting tells him their gun.
func hear_noise(pos: Vector3, radius: float, gunshot := false) -> void:
	if not puppet and gunshot and is_instance_valid(_target) and _flat(_target.global_position - pos).length() < 2.0:
		_their_gun = _gun_by_noise(radius)
	var was := state
	super(pos, radius, gunshot)
	if gunshot and state == State.INVESTIGATE and was in [State.IDLE, State.INVESTIGATE, State.SEARCH]:
		_overlook_fight(pos)


static func _gun_by_noise(radius: float) -> String:
	if radius >= 50.0:
		return "sniper"
	return "shotgun" if is_equal_approx(radius, float(ItemDB.ITEMS["shotgun"]["noise"])) else ""


func _suit_distance() -> void:
	if _own_chase <= 0.0:
		_own_chase = chase_range
	var gun := _their_gun
	var rival := _target as Scav if is_instance_valid(_target) else null
	if rival != null and state == State.ENGAGE:
		gun = String(AILoadouts.STYLE_OF.get(rival.carried_gun, rival.carried_gun))
	chase_range = SNIPER_CHASE if gun == "sniper" else _own_chase
	min_distance = SHOTGUN_KEEP if gun == "shotgun" and carried_gun != "shotgun" else 1.5


func _can_chase(dist: float) -> bool:
	return (min_distance < SHOTGUN_KEEP or dist > SHOTGUN_KEEP + 6.0) and super(dist)


func _can_push(dist: float) -> bool:
	return _cover_phase != Cover.HEALING and super(dist)


func _decide(sees: bool, to_target: Vector3, dist: float) -> void:
	super(sees, to_target, dist)
	if _retreating:
		return
	if sees:
		_ambush_rolled = false
		_ambush_left = 0.0
	elif tactic == Tactic.PURSUE and not _ambush_rolled and not is_hurt() and _fled_left <= 0.0:
		_ambush_rolled = true
		if randf() < AMBUSH_CHANCE:
			_ambush_at = _ambush_spot()
			_ambush_left = randf_range(AMBUSH_MIN, AMBUSH_MAX) if _ambush_at != Vector3.INF else 0.0


func _fight(delta: float, sees: bool, to_target: Vector3, dist: float) -> Vector3:
	if sees or _cover_phase != Cover.NONE or tactic != Tactic.PURSUE:
		_ambush_left = 0.0
	if _ambush_left <= 0.0:
		return super(delta, sees, to_target, dist)
	if _update_grenade(delta, sees):
		return Vector3.ZERO
	# Waiting for you: at his spot, gun on where you went, until you show up or he runs out of patience.
	_ambush_left -= delta
	_hold_fire()
	var move := Vector3.ZERO
	if not _arrived(_ambush_at):
		move = _path_velocity(_ambush_at, move_speed)
		_face(move, delta)
	else:
		_face(_flat(_last_seen - global_position), delta)
	return move


## A spot near him that sees where you were, from another side than you last saw him on; INF if there's none.
func _ambush_spot() -> Vector3:
	var line := _flat(global_position - _last_seen)
	if line.length() < 4.0:
		return Vector3.INF
	var best := Vector3.INF
	var best_score := -INF
	for i in 16:
		for r: float in [5.0, 9.0, AMBUSH_REACH]:
			var spot := _stop_spot(global_position + Vector3(r, 0, 0).rotated(Vector3.UP, i * TAU / 16.0))
			if spot == Vector3.ZERO or _was_used(spot):
				continue
			var side := _flat(spot - _last_seen)
			var off := rad_to_deg(side.angle_to(line)) if side.length() > 0.1 else 0.0
			if side.length() < 7.0 or side.length() > shoot_range * 0.6 or off < AMBUSH_OFF or not _sees_from(spot, _last_seen):
				continue
			if AINav.path_length(AINav.path(self, global_position, spot)) > r * 2.0:
				continue
			var score := minf(off, 90.0) / 90.0 - _flat(spot - global_position).length() / 40.0
			if score > best_score:
				best_score = score
				best = spot
	return best


# --- Someone else's fight ---

## Shots he's off to look at: he stops short with a view of them.
func _overlook_fight(noise: Vector3) -> void:
	_overlook = Vector3.INF
	if _flat(noise - global_position).length() < OVERLOOK_BEYOND:
		return
	var back := _flat(global_position - noise).normalized()
	for turn: float in [0.0, 25.0, -25.0, 50.0, -50.0]:
		var spot := _stop_spot(noise + back.rotated(Vector3.UP, deg_to_rad(turn)) * OVERLOOK_AT)
		if spot != Vector3.ZERO and _sees_from(spot, noise):
			_goal = spot
			_set_investigate_limit()
			_overlook = noise
			return


## Watching: two AI busy with each other are left to it (unless they turn on him).
func _alert(known_pos: Vector3, reaction := -1.0) -> void:
	if not _hit_now and _overlook_left > 0.0 and is_instance_valid(_target) and _target is Scav:
		var them := _target as Scav
		if them.state == State.ENGAGE and is_instance_valid(them._target) and them._target != self:
			_spot = 0.0
			return
	_overlook = Vector3.INF
	super(known_pos, reaction)
