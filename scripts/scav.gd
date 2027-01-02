class_name Scav
extends "res://scripts/scav_hits.gd"
## Scav: armed scavenger. Patrols until it spots a player, then shoots in short bursts.
## Senses: seeing you = knows where you are. Hearing you = walks over to investigate roughly where the sound was.
## Losing sight of you = goes to where it last saw you, searches for a bit, then goes back to wandering.
## Moves along navigation paths (scripts/nav_baker.gd builds the map's walkable area at raid start), so it walks
## around buildings and crates.
## Raiders (the tougher AI faction, scenes/raider.tscn) use this script too, with tougher numbers and the
## "Raider behavior" settings on. (Real PMCs will be players, with multiplayer.)
## The AI is split into parts (0.14.6): see scav_base.gd. This last part is the per-frame brain, damage and
## death, and the online side.

const POP_SOUND := preload("res://audio/world/body_fall.wav")   # (sound polish: a body hitting the ground, was pop.wav)
const FLASH_MATERIAL := preload("res://materials/flash_white.tres")
var _sight_check_time := 0.0
var _hit_flash_time := 0.0
## Whether the hit-flash overlay is on right now (so the meshes are only touched when it changes).
var _flashing := false
var _walk_time := 0.0
## Tests: merge the model's parts headless too (they're only merged where something is drawn).
static var merge_headless := false
const NET_LEAN_IN := 1
const NET_WINDUP := 2
const NET_LUNGE := 4
## Patching itself up (0.40.73: apart from searching a container, NET_LEAN_IN), and off the ground. (1 << 10 is Volt's.)
const NET_HEAL := 128
const NET_AIR := 256
## Reloading (0.41.3).
const NET_RELOAD := 512
## Which way its last hit pushed it, in eighths of a turn (three bits, 0.43.0). (0 = straight back.)
const NET_HIT_SIDE := 11
## Puppet only: [arrival seconds, state] buffer, drawn RemotePlayer.INTERP_DELAY in the past like other players.
var _net_buffer: Array = []
## Puppet: stamped with the server's time (online raids), drawn at Network.client_view_time().
var net_clocked := false
var _net_hits := 0
## The gun it drops, rolled as it spawns so the parts show on the gun it holds (fit_gun_parts).
var _gun_stack: ItemStack


func _ready() -> void:
	add_to_group("enemies")
	_side = 1.0 if randf() < 0.5 else -1.0
	if loner:
		faction = StringName("%s_%d" % [faction, get_instance_id()])
	if skill_spread > 0.0 and not puppet:
		var skill := randf_range(1.0 - skill_spread, 1.0 + skill_spread)
		accuracy_near = minf(accuracy_near * skill, 1.0)
		accuracy_far *= skill
		accuracy_long *= skill
	if (operator_look or not fixed_outfit.is_empty()) and not puppet:
		pick_look(get_instance_id())
	if kit == "pmc" and not puppet:
		AILoadouts.roll_pmc_kit(self, get_instance_id())
	if loadout != "":
		var gun := AILoadouts.pick(loadout)
		AILoadouts.apply_style(self, gun)
		weapon_drop = gun
		shot_sound = GunSounds.shot(gun)
		carried_gun = gun
		if HeldGun.MODELS.has(gun):
			held_model = gun
	body_pose = BodyPose.new(model)
	if held_model != "":
		muzzle = HeldGun.show(model, held_model).get_node("Muzzle")
	if not puppet:
		fit_gun_parts(get_instance_id())
	# The model is an imported .glb, so the flash lives in this scene and moves onto its muzzle here.
	muzzle_flash.reparent(muzzle, false)
	muzzle_flash.visible = false
	_merge_model.call_deferred()
	health.damaged.connect(_on_damaged)
	health.died.connect(_on_died)
	_wear_gear()
	_heals_left = heals
	_voice = voice_pitch * randf_range(0.92, 1.08)
	# Its own copies of the hit shapes, so crouching this one doesn't shrink every scav.
	for shape_node: CollisionShape3D in [$BodyShape, $HeadShape]:
		shape_node.shape = shape_node.shape.duplicate()
	_setup_kneel()
	if glint:
		_make_glint()
	_unseen = not puppet and get_viewport() is RaidWorld
	if _unseen:
		model.top_level = true   # (its ~100 parts don't follow the body about: nothing reads where they are)


## In a raid on the server, where nobody sees the body (0.41.82): it isn't posed or animated there, a third of what an AI
## cost. Each player's game does that for its own copy (puppets). Only what the fight goes by still runs: `_process`.
var _unseen := false


func _physics_process(delta: float) -> void:
	if state == State.DEAD or puppet:
		return
	if _lod_skip(delta):
		return
	delta += _lod_delta
	_lod_delta = 0.0
	_lod_glide_finish()
	_tick_delta = delta
	_lod_scale = delta / get_physics_process_delta_time()
	var moved_from := global_position
	var turned_from := rotation.y
	# Somehow under the hills (0.13.9, owner: a friend saw one in the floor; the ground is solid from below, so it
	# would be stuck there): back on top, like players.
	_ground_check_left -= delta
	if _ground_check_left <= 0.0:
		_ground_check_left = 0.5
		global_position = BoxMap.above_ground(self, global_position)
	if not is_on_floor():
		velocity += get_gravity() * delta
	_state_time += delta
	_alive_time += delta
	_melee_cooldown_left -= delta
	_since_threat += delta
	_since_dodge += delta
	_cover_cooldown_left -= delta
	_bark_left -= delta
	if state == State.IDLE and not holds_position and not puppet:
		_mutter_left -= delta
		if _mutter_left <= 0.0:
			if _mutter_left > -1.0:   # (-1: just started, roll the first wait)
				_chatter("idle")
			_mutter_left = _mutter_dice.randf_range(20.0, 50.0)
	# Crouched only while hiding at low cover (holding, or patching up there); up again to peek or move.
	# (0.43.0: or down on a knee for a moment because it was hit.)
	_tick_answers(delta)
	_crouched = (_cover_low and state == State.ENGAGE and _cover_phase in [Cover.HOLDING, Cover.HEALING]) or _ducks_from_hit() or _wants_low()

	if _target == null or not is_instance_valid(_target) or _target.out_of_fight():
		_target = _pick_target()
	elif _sight_check_time - delta <= 0.0 and _recheck_target():
		_can_see = false   # (0.36.10: an AI it may fight took over, or gave way: this frame's sight check is for them)

	var to_target := Vector3.ZERO
	var dist := INF
	if _target != null and not _target.out_of_fight():
		to_target = _target.global_position - global_position
		to_target.y = 0.0
		dist = to_target.length()

	_sight_check_time -= delta
	if _sight_check_time <= 0.0:
		_sight_check_time = 0.1
		var had_eyes := _can_see
		_can_see = dist < _sight_reach() and _has_line_of_sight() and not _leaves_in_way()
		# Fresh sighting in a fight (it was already primed, looking your way): give it a moment to line the shot
		# up instead of firing the instant you cross a window. Quick up close, longer far away.
		if _can_see and not had_eyes and state == State.ENGAGE and _blind_time > reacquire_grace:
			_prep_left = _reaction_for(dist)
			_snap_shot = true
			if _aim_was_held():
				_prep_left = minf(_prep_left, HELD_REACTION)
				_fire_timer = minf(_fire_timer, HELD_REACTION)
	if _can_see and holds_aim:
		_note_corner()
	_blind_time = 0.0 if _can_see else _blind_time + delta
	_unseen_time = 0.0 if _can_see else _unseen_time + delta

	# Fighting an AI PMC it hasn't seen for a while (0.36.13): it lets it go. (Never a real player: those it hunts as ever.)
	if _unseen_time > BOT_GIVE_UP and state == State.ENGAGE and _target is Scav and not counts_as_pmc():
		_cover_phase = Cover.NONE
		_hold_fire()
		_set_state(State.IDLE)
		_wander_dir = Vector3.ZERO
		_wander_time = 0.0

	# Chased you too far from its area: give up and head back (it won't re-spot you for a few seconds unless shot).
	_home_return_left -= delta
	_wary_left -= delta
	# (0.43.0: not in the middle of being shot at, _stand_ground_left: it stands and fights there first.)
	if stays_home and _stand_ground_left <= 0.0 and state in [State.ALERT, State.ENGAGE, State.INVESTIGATE] and not _near_home(global_position):
		_cover_phase = Cover.NONE
		_hold_fire()
		_set_state(State.IDLE)
		_wander_dir = Vector3.ZERO
		_wander_time = 0.0
		_home_return_left = 6.0

	_tick_reload(delta)
	var desired := Vector3.ZERO
	var dodge := _dodge_grenade(delta)
	var dodging := dodge != Vector3.INF
	if dodging:
		desired = dodge
	match -1 if dodging else state:   # (a grenade at its feet comes before whatever it was doing)
		State.IDLE:
			desired = _scan(delta) if holds_position else _wander(delta)
			if _home_return_left <= 0.0 and _spotting(delta, to_target, dist, spot_suspicious_mult if _wary_left > 0.0 else 1.0):
				_alert(_target.global_position)
			elif _looting_left <= 0.0:
				_find_body(delta)
		State.INVESTIGATE:
			# Walk over to where the sound was, looking that way.
			if holds_position:   # look toward the noise from the perch
				_face(_flat(_goal - global_position), delta, 3.0)
				if _state_time > 3.0:
					_set_state(State.SEARCH)
			else:
				_look_at_sound_left -= delta
				if _look_at_sound_left > 0.6:
					pass   # a moment to register it ("huh?")
				elif _look_at_sound_left > 0.0:
					_face(_flat(_heard_at - global_position), delta, 14.0)
				else:
					desired = _path_velocity(_goal, move_speed * (1.0 if _runs_in() else jog_speed if _answering_call or _alarmed else investigate_speed))
					_face(desired, delta)
					if _is_responding():
						desired = _file_in(delta, desired)
			if _spotting(delta, to_target, dist, spot_suspicious_mult):
				_alert(_target.global_position)
			elif _arrived(_goal) or _state_time > _investigate_limit:
				_set_state(State.SEARCH)
		State.SEARCH:
			if _hunting and not holds_position:
				desired = _hunt(delta)
			elif holds_position:
				desired = _scan(delta)   # (0.40.28: a sniper looks out over the area as on its perch, no spinning on the spot)
			else:
				# Look around the spot, then go back to wandering (0.40.35: a sweep with pauses, not a spin).
				_look_around(delta)
			if _spotting(delta, to_target, dist, spot_suspicious_mult):
				_alert(_target.global_position)
			elif _state_time > (hunt_time if _hunting else search_time) or (not _hunting and _state_time > 1.5 and _runs_in()):
				if _hunting:
					_wary_left = wary_time
				_set_state(State.IDLE)
		State.ALERT:
			# Turn toward you if it can see you, else toward where it knows you were.
			_face(to_target if _can_see else _flat(_last_seen - global_position), delta)
			if _state_time >= _reaction:
				_set_state(State.ENGAGE)
				_fire_timer = aim_time
				# No running for cover on first sight, even far off (0.17.9, owner: it read as running away): in
				# range it opens fire, out of range it moves up until it can (see _decide's opening volley).
		State.ENGAGE:
			# Keeps tracking you while it can see you; once it has lost you for a moment it has to re-spot you.
			var sees := _can_see and (_lost_sight_time < maxf(reacquire_grace, track_time)
				or _spotting(delta, to_target, dist, spot_reacquire_mult))
			if dist == INF:
				_set_state(State.IDLE)
			else:
				desired = _fight(delta, sees, to_target, dist) + _separation(delta)

	# The fight's gone quiet (out of sight a while, nothing shooting at it): patch up where it is.
	if _cover_phase == Cover.HEALING and state != State.ENGAGE:
		desired = Vector3.ZERO
		_tick_heal(delta)
	elif not dodging and _quiet_enough_to_heal() and (_stairs_time > 6.0 or not on_stairs()):   # (0.41.17: off the stairs first, if it can)
		_start_heal()
	if not dodging:
		desired = _answering(delta, desired)
		if _cover_phase != Cover.HEALING:
			desired = _step_off_stairs(delta, desired)
	if holds_position and home_radius > 0.0 and not _in_home(global_position + desired * delta * 4.0):
		desired = Vector3.ZERO   # the edge of its perch
	if _sneaking():
		desired *= 0.55
	if is_wounded():
		desired *= wounded_speed
	if BoxMap.is_wading(self):   # slower through water, like players (0.11.20)
		desired *= 0.6
	if BoxMap.in_bush(self):     # and through bushes (0.18.3)
		desired *= 0.7
	_unstick_left -= delta
	if _unstick_left > 0.0 and desired.length() > 0.5:
		desired = _unstick_dir * desired.length()
	_knockback = _knockback.lerp(Vector3.ZERO, minf(delta * 8.0, 1.0))
	velocity.x = desired.x + _knockback.x
	velocity.z = desired.z + _knockback.z
	velocity = _keep_out_of_water(velocity, _flat(velocity).length() * delta * maxf(_lod_scale, 1.0))
	if _lod_scale > 1.01:
		# (A slow tick: moves as far as all the frames it skipped would have.)
		velocity *= _lod_scale
		move_and_slide()
		velocity /= _lod_scale
		_lod_glide_start(moved_from, turned_from)
	else:
		move_and_slide()
	_slide_off_heads()
	_check_stuck(delta, desired)
	_update_footsteps(delta)


## Looks only: how long a body's pose can stand still before it's brought up to date (seconds). Posing every AI every frame cost
## more than drawing the whole map. In view it's still faster than anyone can see (and on a 60 FPS screen, every frame); far off
## or out of view it's slower. The hitboxes never wait.
const POSE_NEAR := 0.0115
const POSE_FAR := 0.022        # past FAR_OFF m, not through a scope
const POSE_SHADOW := 0.03      # out of view, but near enough for its shadow to be in view
const POSE_UNSEEN := 0.12
const FAR_OFF := 40.0
static var pose_rests := true   # (off: to measure without it)
var _pose_owed := 0.0
var _pose_waiting := false      # (this frame)


func _pose_waits(delta: float) -> bool:
	var owed := _pose_owed + delta
	if owed >= POSE_UNSEEN or not pose_rests:
		return false
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return false
	var middle := global_position + Vector3.UP
	var away := camera.global_position.distance_to(middle)
	if away > 4.0 and not _edge_in_view(camera, middle):
		return owed < (POSE_UNSEEN if away > 15.0 else POSE_SHADOW)
	return owed < (POSE_FAR if away > FAR_OFF and camera.fov > 50.0 else POSE_NEAR)


## Part of it can be in view when its middle isn't.
func _edge_in_view(camera: Camera3D, middle: Vector3) -> bool:
	for plane in camera.get_frustum():
		if plane.distance_to(middle) > 2.5:
			return false
	return true


func _process(delta: float) -> void:
	if state == State.DEAD:
		return
	if puppet:
		_puppet_update(delta)
	_pose_waiting = not _unseen and _pose_waits(delta)
	if _pose_waiting:
		_pose_owed += delta
	if _unseen or _pose_waiting:
		_flinch_left -= delta
		_lunge_left -= delta
		_update_crouch(delta)   # (the hitboxes: kneeling, and bent over a container)
		_bend_head(delta, _looting_left > 0.0 and state == State.IDLE)
		return
	var frame := delta   # (the hitboxes went on by themselves while the pose waited)
	delta += _pose_owed
	_pose_owed = 0.0
	var speed := Vector2(velocity.x, velocity.z).length()
	_walk_time += delta * speed * 2.5

	_muzzle_flash_time -= delta
	muzzle_flash.visible = _muzzle_flash_time > 0.0
	_update_glint()

	_hit_flash_time -= delta
	_flinch_left -= frame
	_lunge_left -= frame
	# Visible jolt when hit: the body snaps back and settles. Bash: leans back to wind up, then lunges.
	# (The model faces -Z, so a positive X rotation tips it backward and a negative one forward.)
	# (0.43.0: away from the shot, whichever side it came from; it always tipped backward.)
	_rock_left -= delta
	var rock := HIT_ROCK * maxf(_rock_left, 0.0) / HIT_ROCK_TIME
	var tilt := rock * _hit_side.x
	var healing := _net_flags & NET_HEAL != 0 if puppet else is_healing()
	var searching := _looting_left > 0.0 and state == State.IDLE
	if _windup_left > 0.0:
		tilt += 0.35 * (1.0 - _windup_left / melee_windup)
		if puppet:
			_windup_left -= delta
	elif _lunge_left > 0.0:
		tilt -= 0.4
	model.rotation.x = tilt
	# Limping: the body dips to one side with every other step.
	_limp = move_toward(_limp, 1.0 if is_wounded() else 0.0, delta * 3.0)
	model.rotation.z = _limp * maxf(sin(_walk_time), 0.0) * 0.18 * minf(speed / 1.5, 1.0) - rock * _hit_side.y
	_update_crouch(frame)
	body_pose.speed = speed
	# (0.40.73: the hands do what it's doing, the legs step the way it goes, the gun is up only when it's alert)
	var going := global_basis.inverse() * velocity
	body_pose.move = Vector2(going.x, -going.z)
	_show_reload(delta)
	body_pose.act = "kit" if healing else (_reload_act() if _reload_shown > 0.0 else ("search" if searching else ""))
	body_pose.aim = move_toward(body_pose.aim, 1.0 if _gun_up() else 0.0, delta * 5.0)
	body_pose.sprint = move_toward(body_pose.sprint, 1.0 if speed > SPRINT_LOOK and not _gun_up() else 0.0, delta * 4.0)
	var in_air := _net_flags & NET_AIR != 0 if puppet else _off_floor()
	body_pose.air = move_toward(body_pose.air, 1.0 if in_air else 0.0, delta * 8.0)
	body_pose.thrust = move_toward(body_pose.thrust, -1.0 if _windup_left > 0.0 else (1.0 if _lunge_left > 0.0 else 0.0), delta * 12.0)
	_gun_slope_left -= delta
	body_pose.gun_pitch = move_toward(body_pose.gun_pitch, _gun_slope if _gun_slope_left > 0.0 and _gun_up() else 0.0, delta * 6.0)
	body_pose.crouch = _crouch_amount
	_update_tuck(delta)
	_bend_head(frame, searching)
	body_pose.update(delta)
	var flashing := _hit_flash_time > 0.0
	if flashing != _flashing:
		_flashing = flashing
		var overlay: Material = FLASH_MATERIAL if flashing else null
		for mesh in model.find_children("*", "GeometryInstance3D", true, false):
			(mesh as GeometryInstance3D).material_overlay = overlay
var _home_return_left := 0.0


## A wall right in front: the gun comes in to the chest, like other players' (0.41.63, owner: "I just saw a guy through
## the wall": an AI's gun and hands stuck out the other side, by up to half a meter). Looks only, so only for those near
## enough to a camera to see it (the server has none), and looked up a few times a second.
const TUCK_SEEN := 60.0
var _tuck := 0.0
var _tuck_check_left := randf() * 0.1
func _update_tuck(delta: float) -> void:
	_tuck_check_left -= delta
	if _tuck_check_left <= 0.0:
		_tuck_check_left = 0.1
		var camera := get_viewport().get_camera_3d()
		_tuck = (body_pose.tuck_for_wall(get_rid(), RemotePlayer.WALL_MASK) if camera != null
			and camera.global_position.distance_to(global_position) < TUCK_SEEN else 0.0)
	body_pose.tuck = move_toward(body_pose.tuck, _tuck, delta * 6.0)


## Bent over a container, its head is this far ahead of where it is standing up (BodyPose's "search"): its head hitbox
## goes with it (0.41.63: a shot at the middle of a looting scav's head from the side went past it).
const SEARCH_HEAD := Vector3(0, -0.05, -0.33)
var _head_bend := 0.0
func _bend_head(delta: float, searching: bool) -> void:
	var bend := move_toward(_head_bend, 1.0 if searching and _crouch_amount < 0.5 else 0.0, delta * 7.0)
	if bend == _head_bend or _shape_rest.is_empty():
		return
	_head_bend = bend
	if _crouch_amount < 0.5:   # (kneeling has its own boxes, _update_crouch)
		var rest: Transform3D = _shape_rest[0][0]
		($HeadShape as CollisionShape3D).transform = rest.translated(SEARCH_HEAD * model.scale.y * bend)


## From this fast an AI that isn't fighting runs like a sprinting player, gun low (m/s).
const SPRINT_LOOK := 4.6


## The reload as you see and hear it (0.41.3; puppets: the server's flag): the magazine out as it starts and in near the
## end, loud enough to hear from across a street.
const RELOAD_OUT := preload("res://audio/mag_out.wav")
const RELOAD_IN := preload("res://audio/mag_in.wav")
const SHELL_IN := preload("res://audio/shell_in.wav")
const RELOAD_IN_AT := 1.7
var _reload_shown := 0.0


func _show_reload(delta: float) -> void:
	if not (_net_flags & NET_RELOAD != 0 if puppet else is_reloading()):
		_reload_shown = 0.0
		return
	var before := _reload_shown
	_reload_shown += delta
	if before == 0.0:
		_reload_sound(RELOAD_OUT)
	elif before < RELOAD_IN_AT and _reload_shown >= RELOAD_IN_AT:
		_reload_sound(SHELL_IN if ItemDB.ITEMS.get(carried_gun, {}).get("load_one", false) else RELOAD_IN)


func _reload_sound(stream: AudioStream) -> void:
	Effects.sound_at(get_tree().current_scene, stream, global_position, 2.0, 0.05, 1.0, 8.0, 35.0)


func _reload_act() -> String:
	if ItemDB.ITEMS.get(carried_gun, {}).get("load_one", false):
		body_pose.act_t = fposmod(_reload_shown, 0.5) / 0.5   # (one shell after another)
		return "shells"
	body_pose.act_t = clampf(_reload_shown / RELOAD_TIME, 0.0, 1.0)
	return "reload"


## Alert or fighting: gun at the shoulder.
func _gun_up() -> bool:
	return _net_flags & NET_AIM != 0 if puppet else state in [State.ALERT, State.ENGAGE]


func _off_floor() -> bool:
	return not is_on_floor() and absf(velocity.y) > 1.5
var _limp := 0.0
var _since_dodge := INF


func _on_damaged(_amount: int, source_position: Vector3) -> void:
	var was := state
	_take_hit(source_position)
	if not puppet and state != State.DEAD:
		_answer_the_hit(source_position, was)


func _take_hit(source_position: Vector3) -> void:
	hits_taken += 1
	_note_hit_side(source_position)
	_show_hit()
	_target_shooter(source_position)
	_since_threat = 0.0
	_last_hit_from = source_position
	if _cover_phase == Cover.HEALING:
		_cover_phase = Cover.NONE   # interrupted: back to fighting (it patches up again once it's quiet)
	if _flinch_left <= 0.0:
		_fire_timer = maxf(_fire_timer, flinch_fire_delay)
	_flinch_left = flinch_time
	_hit_since_decide = true
	if tactic == Tactic.STAND and _cover_phase == Cover.NONE and _dodge_left <= 0.0:
		_dodge_left = 0.35
		if _since_dodge > 2.0 or _dodge_dir == 0.0:   # (0.41.34: under steady fire it keeps going one way, no jittering)
			_dodge_dir = -1.0 if randf() < 0.5 else 1.0
		_since_dodge = 0.0
	if not health.is_dead and is_wounded() and not _was_wounded:
		# Just got badly hurt: shout for help and get into cover (close by if you're close).
		_was_wounded = true
		_bark_left = 0.0
		_bark("help")
		if _target != null:
			_call_for_help(_target.global_position)
		if not holds_position and _cover_phase == Cover.NONE and state == State.ENGAGE:
			if _run_to_shelter(true, global_position.distance_to(_target.global_position) if _target != null else 0.0):
				tactic = Tactic.COVER
				_hit_since_decide = false
				return
			# (0.40.35, owner: close cover only, about 6 m of walking at most; none that close: it fights where it is)
			_try_take_cover(close_cover_radius if _can_see and _target != null and global_position.distance_to(_target.global_position) < close_fight_range else HIT_COVER_RADIUS)
			_hit_since_decide = false   # (this hit is why it's going: don't count it as being shot on the way)
	elif not health.is_dead:
		_bark("hurt", 0.5)
	var push := global_position - source_position
	push.y = 0.0
	if push.length() > 0.01:
		_knockback = push.normalized() * 3.0
	# Getting shot while unaware: it knows roughly where that came from.
	if state in [State.IDLE, State.INVESTIGATE, State.SEARCH]:
		_alert(_shot_guess(source_position), startle_reaction_time)


## The jolt you see on every hit, from any distance (0.43.0): the flash, and the chest and head snapping away from the shot
## as other players' do (BodyPose.flinch), on top of the whole body rocking that way (`_process`).
const HIT_ROCK := 0.34
const HIT_ROCK_TIME := 0.3
## Shot over and over (a boss), it comes back up between two rocks; it was held leaning over as long as the hits came.
const HIT_ROCK_GAP := 0.25
var _rock_left := 0.0
const JOLT_GAP := 0.3
## Which way it was pushed, in its own frame: x back (+) or forward, y to its right (+) or left.
var _hit_side := Vector2(1, 0)
var _jolted_at := -10.0


func _note_hit_side(source_position: Vector3) -> void:
	var push := _flat(global_position - source_position)
	if push.length() > 0.05:
		push = global_basis.inverse() * push.normalized()
		_hit_side = Vector2(push.z, push.x).normalized()


func _show_hit() -> void:
	if _rock_left <= -HIT_ROCK_GAP or hits_taken <= 1:
		_rock_left = HIT_ROCK_TIME
	_hit_flash_time = 0.08
	if _unseen or body_pose == null or Time.get_ticks_msec() / 1000.0 - _jolted_at < JOLT_GAP:
		return
	_jolted_at = Time.get_ticks_msec() / 1000.0
	body_pose.flinch(Vector3(_hit_side.y, 0.0, _hit_side.x))


## Hit by another AI's shot (0.36.10, AI PMCs fight AI): the same hit a player's bullet is (its health, through its
## armor or helmet), so its reaction (_on_damaged), death, body and loot all follow as they do then. It remembers who
## for that moment: it turns on them, and the server's kill feed names them.
func take_hit_from(attacker: Node3D, amount: int, head: bool) -> void:
	_hit_by = attacker
	health.take_damage(amount, attacker.global_position, false, head)
	_hit_by = null


## Bashed by another AI (0.36.10): the hit, and the shove a bashed player gets.
func take_bash_from(attacker: Node3D, amount: int, shove: float) -> void:
	take_hit_from(attacker, amount, false)
	var push := _flat(global_position - attacker.global_position)
	if push.length() > 0.01:
		_knockback = push.normalized() * shove


# What an AI that fights it asks of its target (0.36.10): the answers a player gives, from its own state.

## Dead, gone (an AI PMC that left) or only a copy of the server's: nobody fights it.
func out_of_fight() -> bool:
	return state == State.DEAD or puppet or health.is_dead or not is_inside_tree()


## Its eyes: the middle of its head box (it moves down when it kneels).
func eye_position() -> Vector3:
	return ($HeadShape as Node3D).global_position


## Where its chest is above its feet (where the AI aim; lower when it kneels).
func chest_height() -> float:
	return (($HeadShape as Node3D).global_position.y - global_position.y) * 0.72


func horizontal_speed() -> float:
	return Vector2(velocity.x, velocity.z).length()


## Running flat out (to cover, round a flank, after someone), not walking or jogging.
func is_sprinting() -> bool:
	return horizontal_speed() > move_speed * 0.9


## Kneeling behind low cover.
var is_crouching: bool:
	get:
		return _crouched


## Patching itself up.
func is_healing() -> bool:
	return _cover_phase == Cover.HEALING


## Under 40% health (as Player.is_low: a moment to push).
func is_low() -> bool:
	return health.current < health.max_health * Player.LOW_HEALTH


## Its armor and helmet, worn (see `armor`).
var _gear: Array[ItemStack] = []
## gear_holds: the hits its gear took while it was alive ([stack, damage]), worn in when it dies.
var _held_wear: Array = []


## One mesh per moving part instead of one per piece of clothing (0.18.12, fewer draw calls). Deferred: online, a
## puppet's outfit is picked just after it joins the tree (and picking again re-merges anyway).
## Its outfit from `seed_value` (online: the server's id, so every screen shows the same one): a ready-made player
## outfit for an operator_look AI (AI PMCs), otherwise a mix of its model's parts.
func pick_look(seed_value: int) -> void:
	var pixel := model as PixelModel
	if pixel == null:
		return
	if operator_look:
		# Its hat matches its real helmet: a helmeted AI PMC (AILoadouts.pmc_helmet) wears one of the helmet outfits.
		var helmeted := kit == "pmc" and AILoadouts.pmc_helmet(seed_value) != ""
		var options: Array = Operators.LIST.filter(func(entry: Dictionary) -> bool:
			return kit != "pmc" or String(entry["look"]["Hat"]).begins_with("helmet") == helmeted)
		pixel.pick_outfit(options[posmod(seed_value, options.size())]["look"])
	else:
		pixel.pick_outfit_seeded(seed_value, fixed_outfit)


## The gun it will drop, attachments and all, rolled from `seed_value` (online: the server's id, so every screen rolls
## the same parts without sending them), and those parts shown on the gun it holds. Puppets: NetRaid calls it.
func fit_gun_parts(seed_value: int) -> void:
	if weapon_drop == "" or not ItemDB.ITEMS.has(weapon_drop):
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var tier := pmc_tier if not puppet else AILoadouts.pmc_tier(seed_value)
	_gun_stack = AILoadouts.pmc_gun(weapon_drop, tier, rng) if kit == "pmc" \
		else AILoadouts.dropped_gun(weapon_drop, drop_parts, drop_part_chance, rng)
	var gun := model.get_node_or_null("Gun") as Node3D
	if gun != null and gun.get_meta("gun", "") == weapon_drop:
		HeldGun.dress(gun, weapon_drop, _gun_stack.attachments)


func _merge_model() -> void:
	if DisplayServer.get_name() != "headless" or merge_headless:
		(model as PixelModel).merge_parts()
		Layered.apply(model)   # (its backpack; the gun came joined, HeldGun.show)


func _wear_gear() -> void:
	for id in [armor, helmet]:
		if ItemDB.ITEMS.has(id):
			_gear.append(ItemStack.new(id))
	_update_gear()
	health.armor_hit.connect(func(amount: int, head: bool) -> void:
		var hit_gear := _gear_for(head)
		if hit_gear == null:
			return
		if gear_holds:
			_held_wear.append([hit_gear, amount])   # (the wear it would have taken: its body gets it, _on_died)
			return
		if hit_gear.durability > 0:
			ItemDB.wear(hit_gear, amount)
			_update_gear())


func _gear_for(head: bool) -> ItemStack:
	for stack in _gear:
		if (ItemDB.kind(stack.id) == "helmet") == head:
			return stack
	return null


func _update_gear() -> void:
	health.damage_multiplier = 1.0 - ItemDB.reduction(_gear_for(false))
	health.head_multiplier = 1.0 - ItemDB.reduction(_gear_for(true))


func _on_died() -> void:
	state = State.DEAD
	if _hit_by != null and is_instance_valid(_hit_by):
		killer_ai_id = _hit_by.get_instance_id()   # (killed by an AI's hit, 0.36.10: the kill feed's business)
	remove_from_group("enemies")
	var world := get_tree().current_scene
	if FallenBody.take(self) == null:
		Effects.burst(world, global_position + Vector3(0, 0.9, 0), burst_color)
	Effects.sound_at(world, POP_SOUND, global_position)
	if not puppet and _last_hit_from != Vector3.INF:
		_warn_friends()
	if puppet:
		queue_free()  # its body (and loot) is the server's
		return
	var drops: Array = []
	if weapon_drop != "" and randf() < weapon_drop_chance:
		var gun_stack := _gun_stack if _gun_stack != null and _gun_stack.id == weapon_drop \
			else AILoadouts.pmc_gun(weapon_drop, pmc_tier) if kit == "pmc" \
			else AILoadouts.dropped_gun(weapon_drop, drop_parts, drop_part_chance)
		if kit == "pmc":
			gun_stack.durability = ItemDB.found_durability(weapon_drop)   # (worn 40-100%, like any found gun)
		drops.append(gun_stack)
	for id in extra_drops:
		drops.append([id, 1])
	for id: String in chance_drops:
		if randf() < float(chance_drops[id]):
			drops.append([id, 1])
	for id in ItemDB.TABLE_CHANCES.get(loot_table, {}):
		if randf() < ItemDB.TABLE_CHANCES[loot_table][id]:
			drops.append([id, 1])
	# (0.41.24, owner: "if a scav's using a pistol, make it drop pistol ammo") Rounds for every gun it carried are always
	# on its body, whether or not the gun is. AI PMCs already have theirs (pmc_extras below).
	if kit != "pmc":
		for gun: String in [weapon_drop] + Array(extra_drops):
			var ammo: String = ItemDB.ITEMS.get(gun, {}).get("ammo", "")
			if ammo != "":
				drops.append([ammo, ItemDB.roll_count(ammo)])
	for hit: Array in _held_wear:
		if hit[0].durability > 0:
			ItemDB.wear(hit[0], hit[1])
	for stack in _gear:
		drops.append(stack)
	# (0.36.7: what an AI PMC took from containers; 0.38.9: it's in the backpack it wears, like a player's)
	var in_pack: Array = carried_loot.duplicate() if kit == "pmc" else []
	# (0.39.29: Orbit and Ace wear a backpack, their rolled loot inside it)
	var rolled: Array = in_pack if body_pack != "" else drops
	if body_pack != "":
		drops.append(ItemStack.new(body_pack))
	for i in randi_range(min_drops, max_drops):
		var id := ItemDB.roll(loot_table)
		rolled.append([id, ItemDB.roll_count(id)])
	var bonus := AILoadouts.bonus_valuable(bonus_valuable)
	if bonus != "":
		rolled.append([bonus, 1])
	if kit == "pmc":
		drops.append_array(AILoadouts.pmc_extras(carried_gun, pack, pmc_tier, _nades_thrown))
	var title := body_name
	if bot_name != "":
		# (an AI PMC, 0.36.2: a player's body, dog tag and all)
		title = "%s's Body" % bot_name
		var tag := ItemStack.new(tag_item)
		if tag_item == "player_tag":
			tag.label = bot_name.left(ItemStack.LABEL_MAX)
		drops.append(tag)
	in_pack = in_pack.map(func(entry: Variant) -> ItemStack:
		if entry is ItemStack:
			return entry
		var stack := ItemStack.new(entry[0], entry[1])
		stack.durability = ItemDB.found_durability(stack.id)
		return stack)
	for drop: Variant in drops + in_pack:
		if drop is ItemStack:
			(drop as ItemStack).mark_found()   # (its gun, the gun's attachments and worn gear are found in raid, 0.16.13)
	# Into the raid it died in (on the server, that's one of several raids, and there's no current scene).
	# (Scavs: their body shows as the backpack they wore, LootContainer.BACKPACK_BODIES, 0.17.12.)
	var bag := LootContainer.spawn_bag(get_parent(), global_position, title, drops, 1.0, true, in_pack)
	if _hit_by is Scav and is_instance_valid(_hit_by) and _hit_by.has_method(&"killed_an_ai"):
		_hit_by.call(&"killed_an_ai", bag)   # (an AI PMC loots its kills, 0.43.6)
	if not _someone_knows():
		bag.set_meta("side", faction)
		bag.add_to_group(UNFOUND)
	queue_free()


# --- Online ------------------------------------------------------------------------

## What puppets need to show this scav: [position, yaw, flags, hits_taken].
func net_capture() -> Array:
	var flags := 0
	if _looting_left > 0.0 and state == State.IDLE:
		flags |= NET_LEAN_IN
	if is_healing():
		flags |= NET_HEAL
	if _off_floor():
		flags |= NET_AIR
	if is_reloading():
		flags |= NET_RELOAD
	if _windup_left > 0.0:
		flags |= NET_WINDUP
	if _lunge_left > 0.0:
		flags |= NET_LUNGE
	if _sneaking():
		flags |= NET_SNEAK
	if state in [State.ALERT, State.ENGAGE]:
		flags |= NET_AIM
	if _crouched:
		flags |= NET_CROUCH
	if is_wounded():
		flags |= NET_WOUNDED
	flags |= posmod(roundi(_hit_side.angle() / (TAU / 8.0)), 8) << NET_HIT_SIDE
	flags |= _stance_flags()
	return [global_position, rotation.y, flags, hits_taken]


## Puppet: a new state from the server (`at` = arrival time in seconds).
func net_push(net_state: Array, at := -1.0) -> void:
	if at < 0.0:
		at = Time.get_ticks_msec() / 1000.0
	if _net_buffer.is_empty():
		global_position = net_state[0]
		rotation.y = net_state[1]
		_net_hits = net_state[3]
	_net_buffer.append([at, net_state])
	if _net_buffer.size() > 20:
		_net_buffer.pop_front()


## Puppet: the server's scav died (falls down, like offline; its body bag comes from the server).
func net_died() -> void:
	if state != State.DEAD:
		_on_died()


func _puppet_update(delta: float) -> void:
	if _net_buffer.is_empty():
		return
	var time := Network.main.client_view_time() if net_clocked else Time.get_ticks_msec() / 1000.0 - RemotePlayer.INTERP_DELAY
	while _net_buffer.size() > 2 and _net_buffer[1][0] <= time:
		_net_buffer.pop_front()
	var a: Array = _net_buffer[0]
	var b: Array = _net_buffer[1] if _net_buffer.size() > 1 else a
	var t := 1.0 if b[0] <= a[0] else clampf((time - a[0]) / (b[0] - a[0]), 0.0, 1.0)
	var old := global_position
	global_position = (a[1][0] as Vector3).lerp(b[1][0], t)
	rotation.y = lerp_angle(a[1][1], b[1][1], t)
	velocity = (global_position - old) / maxf(delta, 0.001)
	var flags: int = b[1][2]
	# Rising edges start the same animations the server's scav is playing.
	if flags & NET_WINDUP and not _net_flags & NET_WINDUP:
		_windup_left = melee_windup
	if flags & NET_LUNGE and not _net_flags & NET_LUNGE:
		_lunge_left = 0.15
	if not flags & NET_WINDUP:
		_windup_left = 0.0
	_net_flags = flags
	_looting_left = 1.0 if flags & NET_LEAN_IN else 0.0
	if b[1][3] > _net_hits:
		_net_hits = b[1][3]
		_flinch_left = flinch_time
		_hit_side = Vector2.from_angle((flags >> NET_HIT_SIDE & 7) * TAU / 8.0)
		_show_hit()
	_update_footsteps(delta)


## Tree tops or a bush between its eyes and yours (0.17.13, owner: the AI saw and shot through the leaves; bushes
## 0.18.3): it can't see you.
func _leaves_in_way() -> bool:
	var eyes := global_position + _eye_from
	var query := PhysicsRayQueryParameters3D.create(eyes, _target.eye_position(), BoxMap.LEAVES_LAYER | BoxMap.BUSH_LAYER,
		[get_rid()])
	return not get_world_3d().direct_space_state.intersect_ray(query).is_empty()
