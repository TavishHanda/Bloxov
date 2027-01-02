extends "res://scripts/scav_base.gd"
## The AI's senses: seeing and spotting players, hearing noises, alerting and calling others, its voice.

const BARK_HEAR_RANGE := 50.0
## Held back on alert: how far either side of the trouble it looks (0.40.35).
const HOLD_LOOK_SPAN := 0.5
## Gunshots carry this share of their noise radius to the AI (0.20.10, owner: AI came from too far). Whether a shot
## alarms them (alarm_noise) still uses the full radius.
const GUNSHOT_HEARING := 0.75
## Callouts (0.12.12; 0.12.27, owner: cartoony gibberish, no real voice lines): barks from tools/gen_voice_placeholders.py,
## 3 takes per kind (audio/voice/<kind>.wav, <kind>_2.wav, <kind>_3.wav).
const VOICE := {
	"spotted": preload("res://audio/voice/spotted.wav"), "lost": preload("res://audio/voice/lost.wav"),
	"cover": preload("res://audio/voice/cover.wav"), "flank": preload("res://audio/voice/flank.wav"),
	"hurt": preload("res://audio/voice/hurt.wav"), "man_down": preload("res://audio/voice/man_down.wav"),
	"help": preload("res://audio/voice/help.wav"), "push": preload("res://audio/voice/push.wav"),
	"heal": preload("res://audio/voice/heal.wav"),
}

## Who it's after: a player, or (0.36.10) an AI it may fight (_may_fight). An AI answers the same questions a player
## does (Scav: eye_position, chest_height, out_of_fight, is_crouching, is_sprinting, is_healing, is_low...).
var _target: Node3D
var _woods_map: BoxMap
var _woods_trees := 0
var _woods_check_at := 0
## Where the target was last seen (or where a hit came from), and where a heard sound came from.
var _last_seen := Vector3.ZERO
var _goal := Vector3.ZERO
var _looting_left := 0.0
## 0..1: how close it is to noticing you (fills while you're in view, drains when you're not).
var _spot := 0.0
## How long it takes in ALERT before it starts aiming (reaction_time, or startle_reaction_time when shot at).
var _reaction := 0.0
var _can_see := false
## Cover: seconds since the last threat, where it's heading/holding, and the cooldown.
enum Cover { NONE, MOVING, HOLDING, HEALING, FLANKING, PEEKING }
var _since_threat := 0.0
var _cover_phase := Cover.NONE
## Where it last heard something, and how long it still stands looking that way first.
var _heard_at := Vector3.ZERO
var _look_at_sound_left := 0.0
signal alerted
## Said a callout (VOICE key); online the server sends it on so players hear it.
signal barked(kind: String)
const NET_AIM := 16


## On its way to a sound, it stops to look round at another quiet one at most this often (seconds).
const LOOK_ROUND_GAP := 4.0
var _looked_round_at := -INF


## Called via the "enemies" group by anything that makes noise (shots, footsteps, knife, searching).
## Unaware scavs walk over to investigate; scavs already fighting ignore it.
func hear_noise(pos: Vector3, radius: float, gunshot := false) -> void:
	if puppet:
		return
	var loud := gunshot or radius >= alarm_noise
	if loud:
		FightBudget.stir(self, pos)
	var reach := radius * hearing_mult * (GUNSHOT_HEARING if gunshot else 1.0)
	if state not in [State.IDLE, State.INVESTIGATE, State.SEARCH] or global_position.distance_to(pos) > reach:
		return
	if stays_home and not _near_home(pos):
		return
	if _keeps_in_from(pos):
		return
	if radius >= alarm_noise and uses_fight_budget and not _is_responding() and _responders() >= max_responders:
		_hold_alert(pos)
		return
	if loud and not _is_responding() and not _fight_ticket(pos):
		_hold_alert(pos)
		return
	_goal = _spot_near(pos)
	_looting_left = 0.0   # (0.40.28: off to look: no longer bent over a container, so no slower spotting)
	# First it snaps round to look where the sound came from (0.12.30, owner: walking right past them, they never
	# looked); then it walks over. (Not again for every footstep it's already looking toward.)
	var to_sound := _flat(pos - global_position)
	# (Nor for one after another when the way there leads off from the sound: with someone running about on the deck above
	# it, each step turned it to them, then back to its way, and it never got going, turning on the spot.)
	if state != State.INVESTIGATE or ((loud or _alive_time - _looked_round_at > LOOK_ROUND_GAP) and to_sound.length() > 0.1
			and _flat(-global_basis.z).normalized().dot(to_sound.normalized()) < 0.5):
		_heard_at = pos
		_look_at_sound_left = 0.85
		_looked_round_at = _alive_time
	if state != State.INVESTIGATE:
		_set_state(State.INVESTIGATE)
	else:
		_state_time = 0.0   # (0.40.28: a fresh noise is a fresh look: it doesn't give up halfway there)
	_set_investigate_limit()
	if radius >= alarm_noise:
		_alarmed = true


## Trouble at `pos` that a sheltering AI (`shelter`) doesn't walk out to: inside, it watches that way; outside, it goes
## on running to its building, quicker to spot anyone.
func _keeps_in_from(pos: Vector3) -> bool:
	if not shelter or _flat(pos - global_position).length() <= SHELTER_RANGE:
		return false
	if _in_the_open():
		_wary_left = wary_time
	else:
		_hold_alert(pos)
	return true


## No roof over it (only partly under one counts as out). Looked at a few times a second, only when asked.
var _open_now := false
var _open_checked := -1.0
func _in_the_open() -> bool:
	if _open_checked >= 0.0 and absf(_alive_time - _open_checked) < 0.3:
		return _open_now
	_open_checked = _alive_time
	_open_now = false
	var space := get_world_3d().direct_space_state
	for off: Vector3 in [Vector3.ZERO, Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]:
		var from := global_position + Vector3(0, 1.2, 0) + off
		if space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3(0, 12, 0), 1)).is_empty():
			_open_now = true
			break
	return _open_now


## Out in the open with a building to go to: it runs, and doesn't hang about.
func _runs_in() -> bool:
	return shelter and _in_the_open()


## How long it may take getting over to `_goal` before it gives up and looks around where it is (0.40.28: was a flat
## 15 s, too short to walk to a far gunshot): 15 s, or the walk there at half its pace if that's longer.
var _investigate_limit := 15.0
func _set_investigate_limit() -> void:
	_investigate_limit = maxf(15.0, _flat(_goal - global_position).length() / maxf(move_speed * 0.5, 0.5))


## How far it sees: sight_range, but once it's in a fight never less than it can shoot. (0.40.54, owner: Raijin stood
## there taking shots from high up. Bosses spot you from 60 m and shoot to 80: shot from in between, they never saw who
## it was and never fired back.)
func _sight_reach() -> float:
	var reach := maxf(sight_range, shoot_range) if state in [State.ALERT, State.ENGAGE] else sight_range
	return minf(reach, Look.ai_sight_limit(self))   # (nobody sees through the fog)


## How far it can shoot at someone: its gun's range, or as far as the fog lets it see (0.41.62).
func _fire_reach() -> float:
	return minf(shoot_range, Look.ai_sight_limit(self))


## Whether the fog hides `pos` from it (0.41.62).
func _fogged(pos: Vector3) -> bool:
	return _flat(pos - global_position).length() >= Look.ai_sight_limit(self)


## Where it thinks a shot from `shooter_pos` came from: right there, or through the fog only roughly (0.41.62), as with
## a near miss: the farther, the rougher.
func _shot_guess(shooter_pos: Vector3) -> Vector3:
	return _rough_spot(shooter_pos) if _fogged(shooter_pos) else shooter_pos


func _rough_spot(pos: Vector3) -> Vector3:
	return pos + Vector3(randf_range(-1.0, 1.0), 0.0, randf_range(-1.0, 1.0)) * global_position.distance_to(pos) * 0.15


## Fills the spot meter while the target is in view (by distance, stance, movement); true once it's noticed.
func _spotting(delta: float, to_target: Vector3, dist: float, mult: float) -> bool:
	# (No target: everyone left, died or extracted since the last sight check.)
	if _target == null or not (_can_see and _in_view(to_target)):
		_spot = maxf(_spot - delta * 0.5, 0.0)
		return false
	var t := lerpf(spot_time_near, spot_time_far, clampf((dist - 5.0) / maxf(sight_range - 5.0, 1.0), 0.0, 1.0))
	if state != State.ENGAGE:
		var trees := _trees_in_way()
		if trees >= woods_hide_trees and dist > woods_hide_range:
			_spot = maxf(_spot - delta * 0.5, 0.0)
			return false
		t *= pow(woods_spot_mult, trees)
	if _target.is_crouching:
		t *= spot_crouch_mult
	if _looting_left > 0.0:
		t *= spot_looting_mult
	if _target.is_sprinting():
		t *= spot_sprint_mult
	elif _target.horizontal_speed() < 0.5:
		t *= spot_still_mult
	_spot += delta / maxf(t * mult, 0.01)
	return _spot >= 1.0


## How many trees stand between it and its target (woods_near), looked up a few times a second.
func _trees_in_way() -> int:
	var now := Time.get_ticks_msec()
	if now >= _woods_check_at:
		_woods_check_at = now + 250
		_woods_trees = 0
		if _woods_map == null or not is_instance_valid(_woods_map):
			for node in RaidScope.nodes(self, &"box_maps"):
				_woods_map = node as BoxMap
				break
		if _woods_map != null:
			_woods_trees = _woods_map.trees_between(global_position, _target.global_position, woods_near)
	return _woods_trees


## A bullet from `shooter_pos` passed close by: unaware scavs turn toward roughly where it came from.
func notice_near_miss(shooter_pos: Vector3) -> void:
	if puppet:
		return
	_since_threat = 0.0
	if state not in [State.IDLE, State.INVESTIGATE, State.SEARCH]:
		return
	# The farther the shooter, the rougher its guess.
	_alert(_rough_spot(shooter_pos), startle_reaction_time)


## An AI PMC fired at `pos` (0.36.13, owner: a bot's shots pull 1 scav, not 4). Unaware and in earshot, it goes and
## looks only if that fight still has room (BotFight); otherwise it carries on as if it heard nothing.
func hear_bot_shot(pos: Vector3, radius: float) -> void:
	if puppet or state not in [State.IDLE, State.INVESTIGATE, State.SEARCH] or _is_responding():
		return
	if global_position.distance_to(pos) > radius * hearing_mult * GUNSHOT_HEARING:
		return
	if stays_home and not _near_home(pos):
		return
	if uses_fight_budget and _responders() >= max_responders:
		return   # (0.40.28: it wouldn't go anyway: it leaves that fight's one ticket for another AI)
	if BotFight.take(self, pos):
		hear_noise(pos, radius, true)


## How long it needs to line a shot up at someone `dist` away: quick up close, slow far off (reaction_time at your
## feet, reaction_time_far at reaction_range and beyond).
func _reaction_for(dist: float) -> float:
	return lerpf(reaction_time, reaction_time_far, clampf(dist / maxf(reaction_range, 0.01), 0.0, 1.0))


## Spotted (or got shot by) someone at `known_pos`: get ready to fight, starting to aim after `reaction` seconds
## (-1 = the distance-scaled reaction time for how far away they are).
func _alert(known_pos: Vector3, reaction := -1.0) -> void:
	# (Ones that came because of a call don't call again, so one fight doesn't pull in the whole map.)
	if state in [State.IDLE, State.INVESTIGATE, State.SEARCH]:
		if not _answering_call and _call_for_help(known_pos):
			_bark("help")
		else:
			_bark("spotted")   # (0.22.7: every time, now that it's the only "it's seen you" sound; was 70%)
	_reaction = _reaction_for(global_position.distance_to(known_pos)) if reaction < 0.0 else reaction
	_cover_phase = Cover.NONE
	_spot = 0.0
	_looting_left = 0.0
	_last_seen = known_pos
	_set_state(State.ALERT)
	alerted.emit()


## A fight starts: unaware AI nearby (its zone-mates, mostly) come over to help.
## True if anyone was in earshot.
func _call_for_help(known_pos: Vector3) -> bool:
	if help_radius <= 0.0 or puppet:
		return false
	var called := false
	var bot_fight := _target is Scav   # (0.36.13: it's fighting an AI PMC, a fight that pulls in BotFight.BUDGET at most)
	for node in RaidScope.nodes(self, &"enemies"):
		var ally := node as Scav
		if ally != null and ally != self and ally.faction == faction and global_position.distance_to(ally.global_position) <= help_radius:
			if bot_fight and (ally.state not in [State.IDLE, State.INVESTIGATE, State.SEARCH] or ally._is_responding()
					or not ally._would_answer(known_pos) or not BotFight.take(self, known_pos)):
				continue   # (0.40.28: one that wouldn't come doesn't use up the fight's ticket)
			ally.answer_call(known_pos)
			called = true
	return called


## How far apart (m) AI that come at the same player like to stay (0.41.110).
const APART := 5.0


## The other AI of its own side that are still alive.
func _friends() -> Array[Node]:
	var friends: Array[Node] = []
	for node in RaidScope.nodes(self, &"enemies"):
		var other := node as Scav
		if other != null and other != self and other.faction == faction and other.state != State.DEAD:
			friends.append(other)
	return friends


## Where it goes to look for whoever's at `pos`: within `noise_uncertainty` m of there. With friends going to the same
## place (0.41.110, owner: swarming you, they should be "somewhat separated") it takes a spot of its own a few meters
## round it, in the same room or yard, so they come at you spread out.
const OWN_SPOT := Vector2(4.0, 8.0)
func _spot_near(pos: Vector3) -> Vector3:
	var spot := pos + Vector3(randf_range(-1.0, 1.0), 0.0, randf_range(-1.0, 1.0)).normalized() * randf() * noise_uncertainty
	var theirs: Array[Vector3] = []
	for other: Scav in _friends():
		if other.state == State.INVESTIGATE and _flat(other._goal - pos).length() < OWN_SPOT.y * 2.0:
			theirs.append(other._goal)
		elif other.state in [State.ALERT, State.ENGAGE] and _flat(other.global_position - pos).length() < OWN_SPOT.y * 2.0:
			theirs.append(other.global_position)
	if theirs.is_empty():
		return spot
	var room := func(at: Vector3) -> float:
		var nearest := APART
		for p in theirs:
			nearest = minf(nearest, _flat(p - at).length())
		return nearest
	var most: float = room.call(spot)
	var space := get_world_3d().direct_space_state
	for i in 8:
		if most >= APART:
			break
		var at := AINav.closest(self, pos + Vector3(randf_range(OWN_SPOT.x, OWN_SPOT.y), 0, 0).rotated(Vector3.UP, randf() * TAU))
		if at == Vector3.ZERO or absf(at.y - pos.y) > 1.8 or _flat(at - pos).length() > OWN_SPOT.y + 1.0:
			continue
		var has: float = room.call(at)
		if has > most and space.intersect_ray(PhysicsRayQueryParameters3D.create(pos + Vector3.UP, at + Vector3.UP, 1)).is_empty():
			most = has
			spot = at
	return spot


## Whether it would come over to a fight at `pos` if called (0.40.28; answer_call's own checks, before any ticket).
func _would_answer(pos: Vector3) -> bool:
	return (not puppet and not holds_position and state in [State.IDLE, State.INVESTIGATE, State.SEARCH]
		and not (stays_home and not _near_home(pos))
		and not (shelter and _flat(pos - global_position).length() > SHELTER_RANGE)
		and (_is_responding() or not uses_fight_budget or _responders() < max_responders))


## Another AI called for help: if unaware, jog over toward where the fight is (not exactly where you are).
## True if it's coming (0.40.28).
func answer_call(pos: Vector3) -> bool:
	if puppet or holds_position or state not in [State.IDLE, State.INVESTIGATE, State.SEARCH]:
		return false
	if stays_home and not _near_home(pos):
		return false
	if _keeps_in_from(pos):
		return false
	if not _is_responding() and (_responders() >= max_responders or not _fight_ticket(pos)):
		_hold_alert(pos)
		return false
	_goal = _spot_near(pos)
	_looting_left = 0.0
	_answering_call = true
	_set_state(State.INVESTIGATE)
	_set_investigate_limit()
	return true


## Heading over to a fight it heard or was called to.
func _is_responding() -> bool:
	return state == State.INVESTIGATE and (_answering_call or _alarmed)


## How many AI in this raid are heading over to a fight right now.
func _responders() -> int:
	var count := 0
	for node in RaidScope.nodes(self, &"enemies"):
		var ally := node as Scav
		if ally != null and ally != self and ally.uses_fight_budget and ally._is_responding():
			count += 1
	return count


## A FightBudget ticket to join the fight at `pos` (AI that leave the budget out, AI PMCs, always go).
func _fight_ticket(pos: Vector3) -> bool:
	return not uses_fight_budget or FightBudget.take(self, pos)


## Enough others are already going: it stays put, on alert, looking toward the trouble (quicker to spot you).
func _hold_alert(pos: Vector3) -> void:
	_looting_left = 0.0
	_goal = pos
	if state != State.SEARCH:
		_set_state(State.SEARCH)
	# (0.40.35, owner: it turns to the trouble and keeps watching that way, a small sweep, no snap and no spin)
	_look_toward(pos, HOLD_LOOK_SPAN)


## The target is reloading, healing or under 40% health (a moment to push).
func _target_busy() -> bool:
	return _target != null and is_instance_valid(_target) and (_target.is_healing() or _target_reloading()
		or _target.is_low())   # (0.15.18, owner: you're under 40% health, so they come at you)


## The target is a player reloading (the AI have no reloading to catch them at).
func _target_reloading() -> bool:
	var player := _target as Player
	return player != null and player.gun != null and player.gun.is_reloading


## The closest player who can still be fought (co-op ready: never assumes a single player); with AI it may fight
## in the raid (0.36.10), the closest of those can take their place (_with_rivals).
func _pick_target() -> Node3D:
	var best: Player = null
	var best_dist := INF
	for node in RaidScope.nodes(self, &"player"):
		var player := node as Player
		if player == null or player.out_of_fight():
			continue
		var d := global_position.distance_to(player.global_position)
		if d < best_dist:
			best = player
			best_dist = d
	return _with_rivals(best)


## Who it may fight besides players (0.36.10, owner): an AI PMC fights every other AI, bots included; every other AI
## fights AI PMCs only (scavs, Raiders, snipers and Bon never fight each other).
func _may_fight(other: Scav) -> bool:
	return other != self and not other.puppet and (counts_as_pmc() or other.counts_as_pmc())


## (Its target counts as this much closer than it is, so two at about the same distance don't swap back and forth.)
const RIVAL_STICK := 2.0


func _rival_dist(node: Node3D) -> float:
	return global_position.distance_to(node.global_position) - (RIVAL_STICK if node == _target else 0.0)


## The closest AI it may fight that's still in the fight (null if none: always, in a raid with no AI PMCs).
func _closest_rival() -> Scav:
	var best: Scav = null
	var best_dist := INF
	for node in RaidScope.nodes(self, &"enemies" if counts_as_pmc() else &"pmc_bots"):
		var other := node as Scav
		if other == null or not _may_fight(other) or other.out_of_fight():
			continue
		var d := _rival_dist(other)
		if d < best_dist:
			best = other
			best_dist = d
	return best


## `player` (the player it would go after, or null), or a closer AI it may fight. A player it can see always wins over
## an AI it can't (owner: so a scav never stares at a wall with a bot behind it while a player walks past in view).
func _with_rivals(player: Node3D) -> Node3D:
	var rival := _closest_rival()
	if rival == null:
		return player
	if player == null:
		return rival
	if _rival_dist(rival) >= _rival_dist(player):
		return player
	if _sees_body(player) and not _sees_body(rival):
		return player
	return rival


## Whether it could see `body` from here (in sight range, no wall, door, tree top or bush between: the sight check's
## test, for someone who isn't its target).
func _sees_body(body: Node3D) -> bool:
	if _flat(body.global_position - global_position).length() >= _sight_reach():
		return false
	var eyes := global_position + Vector3(0, 1.65, 0)
	var to: Vector3 = body.eye_position()
	var space := get_world_3d().direct_space_state
	if not space.intersect_ray(PhysicsRayQueryParameters3D.create(eyes, to, 1 | Door.LAYER, [get_rid()])).is_empty():
		return false
	return space.intersect_ray(PhysicsRayQueryParameters3D.create(eyes, to, BoxMap.LEAVES_LAYER | BoxMap.BUSH_LAYER, [get_rid()])).is_empty()


## With AI it may fight about (0.36.10), it looks again at who to go after with every sight check: a player it's
## after stays its player (as before: it doesn't swap to a closer player), but a closer AI can take over, and from an
## AI it goes back to a player or a closer AI. True if the target changed. (With none about, nothing changes.)
func _recheck_target() -> bool:
	var player: Node3D = _target if _target is Player else null
	if player == null:
		var best_dist := INF
		for node in RaidScope.nodes(self, &"player"):
			var other := node as Player
			if other == null or other.out_of_fight():
				continue
			var d := global_position.distance_to(other.global_position)
			if d < best_dist:
				player = other
				best_dist = d
	var pick := _with_rivals(player)
	if pick == null or pick == _target:
		return false
	_target = pick
	_lost_sight_time = 0.0
	return true


## Shot by someone other than who it's fighting (co-op): it turns on the one shooting it (0.12.31; it used to keep
## its eyes on the closest player while someone else shot it). Hit by an AI it may fight (0.36.10): on that one.
## Once turned, it stays on them for TURN_ON seconds while it can see them: with two people shooting it at once, every hit
## used to turn it round to the other one, a boss about twice a second, spinning on the spot between them.
const TURN_ON := Vector2(2.0, 3.0)
var _turned_on_at := -INF
var _turned_on_for := 0.0
func _target_shooter(source_position: Vector3) -> void:
	if state == State.ENGAGE and _can_see and _alive_time - _turned_on_at < _turned_on_for:
		return
	if _hit_by != null:
		var shooter := _hit_by as Scav
		if shooter != null and is_instance_valid(shooter) and shooter != _target and _may_fight(shooter) and not shooter.out_of_fight():
			_turn_on(shooter)
		return
	for node in RaidScope.nodes(self, &"player"):
		var player := node as Player
		if player != null and player != _target and not player.out_of_fight() \
				and player.global_position.distance_to(source_position) < 2.5:
			_turn_on(player)
			return


func _turn_on(who: Node3D) -> void:
	_target = who
	_lost_sight_time = 0.0
	_turned_on_at = _alive_time
	_turned_on_for = randf_range(TURN_ON.x, TURN_ON.y)


## Something threatened it (a shot fired, a hit, a near miss): no break in the fight right now.
func notice_threat() -> void:
	if puppet:
		return
	_since_threat = 0.0


var _glint: MeshInstance3D = null
var _bark_left := 0.0
## Seconds to its next mutter while wandering (0.20.4; its own dice, so the AI's other rolls don't change).
var _mutter_left := -1.0
static var _mutter_dice := RandomNumberGenerator.new()
var _voice := 1.0
## Where the last hit on it came from (friends nearby turn that way when it dies).
var _last_hit_from := Vector3.INF


## The scope glint: a bright spot by the head that always faces the camera.
func _make_glint() -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2(0.5, 0.5)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.billboard_keep_scale = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(1.0, 0.98, 0.8, 1.0)
	var tex := GradientTexture2D.new()
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(0.5, 0.0)
	var grad := Gradient.new()
	# A solid bright core with a soft edge (an additive glow vanished against the bright sky).
	grad.set_color(0, Color(1, 1, 1, 1))
	grad.set_color(1, Color(1, 1, 1, 0))
	grad.add_point(0.22, Color(1, 1, 1, 1))
	grad.add_point(0.5, Color(1, 0.8, 0.25, 0.9))
	tex.gradient = grad
	mat.albedo_texture = tex
	quad.material = mat
	_glint = MeshInstance3D.new()
	_glint.mesh = quad
	_glint.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_glint.position = Vector3(0.12, 1.72, -0.45)
	_glint.visible = false
	add_child(_glint)


## How bright its scope glint looks from `eye` (0 = none): full while it aims your way, a faint flicker as its
## scan sweeps past you, nothing when it faces away or you're right next to it.
func glint_strength(eye: Vector3) -> float:
	if not glint or state == State.DEAD or (_net_flags & 32 != 0 if puppet else _ducked()):
		return 0.0   # (0.41.3: nor while it kneels out of sight; 32 = NET_CROUCH)
	var to_eye := _flat(eye - global_position)
	if to_eye.length() < 12.0:
		return 0.0
	var facing := _flat(-global_basis.z).normalized()
	var angle := rad_to_deg(facing.angle_to(to_eye.normalized()))
	var aiming := (_net_flags & NET_AIM) != 0 if puppet else state in [State.ALERT, State.ENGAGE]
	if aiming:
		return clampf((40.0 - angle) / 15.0, 0.0, 1.0)
	return clampf((14.0 - angle) / 8.0, 0.0, 1.0) * 0.5


## Kneeling behind something (set further down the chain, scav_movement.gd).
func _ducked() -> bool:
	return false


func _update_glint() -> void:
	if _glint == null:
		return
	var camera := get_viewport().get_camera_3d() if is_inside_tree() else null
	var strength := glint_strength(camera.global_position) if camera != null else 0.0
	_glint.visible = strength > 0.0
	if _glint.visible:
		# Grows with distance so it still reads as a bright dot far away, and twinkles a little.
		var dist := camera.global_position.distance_to(_glint.global_position)
		var size := clampf(dist * 0.06, 0.8, 8.0) * strength * randf_range(0.8, 1.15)
		_glint.scale = Vector3.ONE * size


## A clear line from its eyes to its target's. Once it knows someone's about, from either edge of its head and shoulders
## too (0.41.74, owner: "I just fully walked up to him ... and he just did not react at all"): half out past a corner, you
## saw it but the middle of its head was behind the wall, so it never saw you. (Exactly fair: from your eyes that same
## edge of it is in view.) Unaware, it's as before.
const EDGES: Array[Vector2] = [Vector2(0.2, 1.65), Vector2(-0.2, 1.65), Vector2(0.28, 1.2), Vector2(-0.28, 1.2)]
## And from the very corners of what you can hit (2027-01-02, owner: "my playtester could just see a sliver of Orbit's head
## ... and he was just standing behind the ramp and doing nothing because he thought he was behind cover"): the top and
## sides of the head, and the shoulders. Standing up only.
const CORNERS: Array[Vector2] = [Vector2(0.0, 1.93), Vector2(0.24, 1.9), Vector2(-0.24, 1.9), Vector2(0.24, 1.42), Vector2(-0.24, 1.42),
	Vector2(0.37, 1.15), Vector2(-0.37, 1.15)]
## Where on its body that line starts (from its feet).
var _eye_from := Vector3(0, 1.65, 0)


func _has_line_of_sight() -> bool:
	_eye_from = Vector3(0, 1.65, 0)
	if _target == null:
		return false
	if _clear_to_target(_eye_from):
		return true
	if state in [State.IDLE, State.DEAD] and _wary_left <= 0.0:
		return false
	var right := _flat(_target.global_position - global_position).normalized().cross(Vector3.UP)
	for edge: Vector2 in EDGES if _ducked() else EDGES + CORNERS:
		var from := right * edge.x + Vector3(0, edge.y, 0)
		if _clear_to_target(from):
			_eye_from = from
			return true
	return false


func _clear_to_target(from: Vector3) -> bool:
	var query := PhysicsRayQueryParameters3D.create(global_position + from, _target.eye_position(), 1 | Door.LAYER, [get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()


## Just died: unaware friends close by, or ones that see it go down, turn toward roughly where it was shot from.
func _warn_friends() -> void:
	var space := get_world_3d().direct_space_state
	var chest := global_position + Vector3(0, 1.2, 0)
	var said := false   # (one "man down" is enough)
	var by_bot := _hit_by is Scav
	for node in RaidScope.nodes(self, &"enemies"):
		var friend := node as Scav
		if friend == null or friend == self or friend.puppet or friend.faction != faction or friend.state not in [State.IDLE, State.INVESTIGATE, State.SEARCH]:
			continue
		var d := friend.global_position.distance_to(global_position)
		if d > buddy_see_radius:
			continue
		if d > buddy_hear_radius:
			var eyes := friend.global_position + Vector3(0, 1.65, 0)
			if not space.intersect_ray(PhysicsRayQueryParameters3D.create(eyes, chest, 1 | Door.LAYER)).is_empty():
				continue
		if by_bot and not BotFight.take(self, _last_hit_from):
			continue   # (0.36.13: dropped by an AI PMC, and that fight has pulled in its one: this friend didn't notice)
		if not _fight_ticket(_last_hit_from):
			friend._hold_alert(_last_hit_from)   # (the fight has pulled in enough: it watches that way, 0.28.11)
			continue
		friend.notice_near_miss(_last_hit_from)
		if not said:
			said = true
			friend._bark("man_down")


# --- Finding a body (0.41.5, owner: "a friend only reacts at the moment someone dies nearby") ---

## Bodies of the AI nobody of their side knows about yet (LootContainers, meta "side").
const UNFOUND := &"unfound_bodies"
const BODY_SIGHT := 18.0
const BODY_CHECK := 0.5
var _body_check_left := randf() * BODY_CHECK


## One of its own was near enough to know it died (fighting beside it, or told by _warn_friends).
func _someone_knows() -> bool:
	for node in RaidScope.nodes(self, &"enemies"):
		var friend := node as Scav
		if friend != null and friend != self and friend.faction == faction and friend.state in [State.ALERT, State.ENGAGE] \
				and friend.global_position.distance_to(global_position) < buddy_see_radius:
			return true
	return false


## On patrol: a body of its own side in view. It stops, calls it out and looks around, and it and its friends close by are
## wary for a while. Only the first to come by does; it doesn't learn where the shooter is.
func _find_body(delta: float) -> void:
	_body_check_left -= delta
	if not notices_bodies or _body_check_left > 0.0:
		return
	_body_check_left = BODY_CHECK
	for node in RaidScope.nodes(self, UNFOUND):
		var body := node as Node3D
		var to_body := body.global_position - global_position
		if body.get_meta("side", &"") != faction or to_body.length() > BODY_SIGHT or not _in_view(_flat(to_body)):
			continue
		var query := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 1.65, 0), body.global_position + Vector3(0, 0.6, 0),
			1 | Door.LAYER | BoxMap.LEAVES_LAYER, [get_rid()])
		if not get_world_3d().direct_space_state.intersect_ray(query).is_empty():
			continue
		body.remove_from_group(UNFOUND)
		_set_state(State.SEARCH)
		_look_toward(body.global_position, PI)
		_bark("man_down")
		_wary_left = wary_time
		for other in RaidScope.nodes(self, &"enemies"):
			var friend := other as Scav
			if friend != null and friend.faction == faction and friend.global_position.distance_to(global_position) < buddy_hear_radius:
				friend._wary_left = friend.wary_time
		return


## Says a callout (`chance` of it, at most one per bark_cooldown); online the server passes it on to players.
func _bark(kind: String, chance := 1.0) -> void:
	if puppet or silent or _bark_left > 0.0 or randf() > chance:
		return
	_bark_left = bark_cooldown
	play_bark(kind)
	barked.emit(kind)


## Chatter (Sound update 0.20.4): a line that isn't a callout (muttering on patrol, a chuckle after a kill, a
## grenade warning). It doesn't use up the callout cooldown, so it never holds back a "spotted" or a "cover".
func _chatter(kind: String) -> void:
	if puppet or silent or _bark_left > 0.0:
		return
	play_bark(kind)
	barked.emit(kind)


## Muttering is quiet and only heard close by (0.20.4).
const MUTTER_RANGE := 20.0


## The callout's sound (puppets: the server's scav said it). 0.22.7 (owner: no more lock-on ding, "really emphasize
## the footsteps and their voicelines"): callouts 3 dB louder (were -1) and fading more slowly (BARK_UNIT_SIZE, was 8).
const BARK_DB := 2.0
const BARK_UNIT_SIZE := 10.0
func play_bark(kind: String) -> void:
	var stream := _voice_line(kind, voice_set)
	if stream != null and is_inside_tree():
		var mutter := kind == "idle"
		Effects.sound_at(get_tree().current_scene, stream, global_position + Vector3(0, 1.6, 0), -7.0 if mutter else BARK_DB, 0.03,
			_voice, 4.0 if mutter else BARK_UNIT_SIZE, MUTTER_RANGE if mutter else BARK_HEAR_RANGE, &"Voices")


## A random take of a callout: audio/voice/<kind>.wav, plus <kind>_2.wav, <kind>_3.wav... if they exist (a voice set:
## audio/voice/<set>/..., falling back to everyone's).
static var _voice_takes := {}


static func _voice_line(kind: String, set_name := "") -> AudioStream:
	var key := set_name + "/" + kind
	if not _voice_takes.has(key):
		var takes: Array[AudioStream] = []
		var folder := "res://audio/voice/" + (set_name + "/" if set_name != "" else "")
		if set_name == "" and VOICE.has(kind):
			takes.append(VOICE[kind])
		elif ResourceLoader.exists(folder + kind + ".wav"):
			takes.append(load(folder + kind + ".wav"))
		for i in range(2, 9):
			var path := "%s%s_%d.wav" % [folder, kind, i]
			if not ResourceLoader.exists(path):
				break
			takes.append(load(path))
		if takes.is_empty() and set_name != "":
			return _voice_line(kind)
		_voice_takes[key] = takes
	var options: Array[AudioStream] = _voice_takes[key]
	return options.pick_random() if not options.is_empty() else null

