class_name Player
extends "res://scripts/player_movement.gd"
## First-person controller: WASD to move, mouse to look, Shift to sprint, Space to jump, C to crouch, Q/E to lean.
## Aiming down sights (RMB, handled by the Gun) slows you down, zooms the camera and stops sprinting.
## Split into parts (0.14.6): see player_base.gd. This part is input, the per-frame update, items and the hotbar,
## damage and the online side.

## Proxy only: a scav rifle-butted this player (the server passes it on to their game).
signal bashed(amount: int, from: Vector3, shove: float, aim_block: float)
## We killed something (0.18.9, the kill feed): what it was, by its scene's name ("scav", "raider", "boss"...).
signal killed(what: String)

const HURT_SOUND := preload("res://audio/hurt.wav")
const HEAL_SOUND := preload("res://audio/items/heal_start.wav")
const THROW_SOUND := preload("res://audio/throw.wav")
## Grenades (0.14.5): how hard you throw (m/s along your view, plus a little up), and the wait between throws.
const THROW_SPEED := 15.0
const THROW_LIFT := 3.0
const THROW_COOLDOWN := 1.0
## The gun can't fire for this long after a throw, and you can't throw this soon after a shot (owner 0.14.14).
const THROW_BUSY := 0.6
const THROW_AFTER_SHOT := 0.3
## Touch look speed (radians per pixel of finger drag at 1x sensitivity, 0.29.9): a drag across a 720 px high
## screen turns about 125 degrees.
const TOUCH_LOOK := 0.003
## Grenade in hand (0.14.17, owner): key 4 pulls it out (this long), click throws it (after a short wind-up),
## key 4 again puts it away.
const NADE_PULL_TIME := 0.45
const NADE_WINDUP_TIME := 0.18
## A heal or drink can be cancelled (right-click, item back) once it's this far in: no heal-cancel spam (owner).
const HEAL_CANCEL_AFTER := 1.0
## Blood-red sparks where the player's gun or knife hits someone.
const HIT_COLOR := Color(0.95, 0.25, 0.2)
## Key 3 / the meds slot (owner, 0.9.3): a tap uses the med, holding this long switches to the next one,
## and keeping it held switches again every MEDS_REPEAT_TIME.
const MEDS_HOLD_TIME := 0.35
const MEDS_REPEAT_TIME := 0.5
## Jumping (0.18.3, owner: "fix jumping, it just feels bad"): a press this long before landing still jumps, and you
## can still jump this long after walking off an edge; ledges up to STEP_HEIGHT are stepped onto; only a landing faster
## than SLOW_LANDING_SPEED (a drop of about 1 m) slows you down after.
## 0.40.31 (owner: rubble "you should be able to walk over it", and stuck on the station's last stair): steps up to knee
## high (0.35 until then; rubble chunks are 0.35-0.6 m), smoothed for the eyes (STEP_EASE).
const JUMP_BUFFER := 0.2
const COYOTE_TIME := 0.12
const STEP_HEIGHT := 0.6
const STEP_HOLD := 0.15
## Walking off something no taller than this (a kerb, a stair, rubble) isn't a landing: no camera dip, no thud.
const STEP_DOWN := 0.45
const SLOW_LANDING_SPEED := 5.0
## On the game server, each player in a raid is a proxy: a body the AI can see, hear, shoot and bash, moved by the
## states their game sends (apply_net_state). No input, camera, profile or physics of its own. Set before adding.
var proxy := false
## At the hideout's shooting range (0.21.1): no raid. Your loadout isn't loaded or wiped (the range gives you the
## gun), nothing is saved, no ambience. Set before the player is added; the next player made starts with it off.
static var practice := false
var at_range := false
## Enemies killed this raid (gun or knife).
var kills := 0
## Downed: a teammate is holding F on us (shown as a bar; the server tells us when it starts and stops).
var being_revived := false
var revive_time_left := 0.0
## Asked when health reaches 0: can a teammate still come and revive us? Online, a teammate who is up and in the
## raid; offline, never (solo dies). Replaceable (the test stands in for a teammate).
var squad_check := Callable()
var heal_duration := 0.0
var _throw_cooldown_left := 0.0
## Where the body was before the latest physics step (perf, 0.39.1): the view is drawn between that and where it is
## now, so it glides on screens faster than the 60 physics steps a second instead of standing still and jumping.
var _tick_from := Vector3.INF
## The hand that holds grenades, meds and drinks (placeholder animations, 0.14.17).
var hand: HandItem
## 0 = no grenade out, 1 = pulling it out, 2 = holding it, 3 = winding up to throw.
var _nade_phase := 0
var _nade_time := 0.0
var _nade_id := ""
var _heal_grid: GridInventory
## The item being used was free kit (0.16.6) or found in raid (0.16.13): a cancelled use gives back the same kind.
var _heal_marks := 0
## How long key 3 (or the meds slot) has been held, -1 = not held; when it switches next; whether it switched.
var _meds_held := -1.0
var _meds_next_switch := 0.0
var _meds_switched := false
## Held with the key (not a touch), so a release we never hear about (let go in the pause menu) still counts.
var _meds_by_key := false
var _ground_check_left := 0.0
## How many ground checks in a row found the player inside something solid (0.19.4).
var _stuck_checks := 0
## Where they were on the last ground check, to tell "wedged and not moving" from "walking through a doorway" (0.30.4).
var _stuck_at := Vector3.ZERO
var _jump_cooldown_left := 0.0
## Jump pressed a moment before landing still jumps; walking off an edge you can still jump a moment after (0.18.3).
var _jump_buffer_left := 0.0
## Sprinting switched on with a tap ("Sprint: tap to toggle").
var _sprint_on := false
var _coyote_left := 0.0
## Just stepped up onto a ledge: carried on level for a moment, onto it.
var _step_hold_left := 0.0

# Mouse debug stats, shown by the HUD's F3 overlay.
var debug_recent_dx: Array[int] = []
var debug_max_delta := 0.0
var debug_spikes_dropped := 0
# Spike filter state: size and time of the last mouse move that was used, and whether the one before was dropped.
var _last_mouse_delta := 0.0
var _last_mouse_msec := 0
var _dropped_last_mouse := false


func _ready() -> void:
	add_to_group("player")
	# The capsule comes from player.tscn and is shared by every instance; give each player its own,
	# so one player crouching doesn't shrink the others.
	body_shape.shape = body_shape.shape.duplicate()
	at_range = practice or (Network.main.spectating and not proxy)   # (a raid we only watch: nothing of ours is in it, RaidCamera)
	practice = false
	if not proxy and not at_range:
		Ambience.start(self)   # (0.20.5: wind, woods, water, the far-off war)
	if proxy:
		camera.current = false
		# Keep the body in the physics world with its processing off (0.16.9): by default a disabled body is taken out
		# of physics, so the server's scav shots went straight through every player online.
		disable_mode = CollisionObject3D.DISABLE_MODE_KEEP_ACTIVE
		for node: Node in [self, gun, knife, interactor]:
			node.process_mode = Node.PROCESS_MODE_DISABLED
		return
	_spawn_position = global_position
	_last_floor_y = global_position.y
	Profile.load_profile()
	Characters.begin(Profile.characters)
	_apply_character()
	Effects.warm_up(camera)
	hand = HandItem.new()
	camera.add_child(hand)
	var climb_hands := ClimbHands.new()
	climb_hands.player = self
	camera.add_child(climb_hands)
	var fists := FistHands.new()
	fists.name = "FistHands"
	fists.player = self
	camera.add_child(fists)
	if not at_range and OwnShadow.wanted():
		add_child(OwnShadow.new(self))
	inventory.equipment_changed.connect(_on_equipment_changed)
	# Bring in the loadout from the hideout (or the starter kit on a new profile).
	if not at_range:
		Profile.load_profile()
		if RaidMap.training:   # (the practice raid: you bring nothing, and your loadout stays home)
			Profile.apply_inventory(inventory, {})
		else:
			Profile.apply_inventory(inventory, Profile.loadout)
			Profile.raid_begun()
	health.damaged.connect(_on_damaged)
	health.armor_hit.connect(_on_armor_hit)
	health.died.connect(_on_died)
	health.downed.connect(_on_downed)
	health.revived.connect(_on_revived)
	squad_check = teammate_can_revive
	health.can_go_down = func() -> bool: return squad_check.call()


## A teammate started (or stopped) reviving us.
func set_being_revived(on: bool) -> void:
	if on and downed and not being_revived and not proxy:
		WorldSounds.own_soft(self, WorldSounds.REVIVING, WorldSounds.REVIVING_DB)
	being_revived = on and downed
	revive_time_left = Network.REVIVE_TIME if being_revived else 0.0


## Our teammate finished reviving us: back up with a little health.
func revive() -> void:
	health.revive(revive_health)


## Called by the Raid when you make it out.
func extract() -> void:
	extracted = true
	if is_healing():
		_give_back_heal()   # (not used up yet: it comes home with you)
	heal_time_left = 0.0
	gun.is_reloading = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


## H key: use the heal item that best fits how hurt you are.
func try_heal() -> void:
	var found := inventory.find_heal(health.max_health - health.current)
	if not found.is_empty():
		use_item(found[0], found[1])


## Key 3: use the med it shows (the one picked by holding 3, or the best fit on Auto).
func use_meds() -> void:
	var found := inventory.find_meds(health.max_health - health.current)
	if not found.is_empty():
		use_item(found[0], found[1])


## Key 3 (or a touch on the meds slot) went down: a quick release uses the med, holding switches it.
func meds_press() -> void:
	if out_of_fight():
		return
	_meds_held = 0.0
	_meds_next_switch = MEDS_HOLD_TIME
	_meds_switched = false
	_meds_by_key = Input.is_action_pressed("hotbar_3")


func meds_release() -> void:
	if _meds_held < 0.0:
		return
	_meds_held = -1.0
	if not _meds_switched:
		use_meds()


## A hotbar slot (0 = key 3): 3 uses the picked med (Auto = best fit, like H), 4 uses what's bound there, the knife slot swings it.
func use_hotbar(index: int) -> void:
	if downed:
		return
	if index == Inventory.MEDS_KEY:
		use_meds()
		return
	if index == Inventory.KNIFE_KEY:
		knife.swing()
		return
	var id := inventory.hotbar[index]
	if id == "":
		return
	var found := inventory.find(id)
	if not found.is_empty():
		use_item(found[0], found[1])


## Feedback for a hit the player's gun or knife landed (after the damage): damage number, sparks, kill count.
## `critical` = headshot or backstab (bigger damage number). The caller plays its own sound.
## `weapon`: the item id it was done with ("knife" for the knife), for quests.
func on_hit_landed(target_health: Health, pos: Vector3, normal: Vector3, amount: int, critical: bool, weapon := "") -> void:
	var world := get_tree().current_scene
	if GameSettings.damage_numbers:
		Effects.damage_number(world, pos, amount, critical)
	Effects.impact(world, pos, normal, HIT_COLOR, 12)
	if target_health.is_dead:
		kills += 1
		var victim := target_health.get_parent()
		if victim != null and victim.scene_file_path != "":
			var what := victim.scene_file_path.get_file().get_basename()
			var quiet: bool = weapon != "knife" and gun.weapon != null and gun.weapon.id == weapon and ItemDB.has_suppressor(gun.weapon)
			Quests.record_kill(what, weapon, Quests.kill_tags(global_position, (victim as Node3D).global_position, quiet))
			killed.emit(what)


func _hotbar_key(event: InputEvent) -> int:
	# Keys 3, 4 and 5 (the knife is on V, not a number key).
	for i in Inventory.HOTBAR_SIZE:
		if i != Inventory.KNIFE_KEY and event.is_action_pressed(Inventory.KEY_ACTIONS[i]):
			return i
	return -1


func _on_equipment_changed() -> void:
	health.damage_multiplier = 1.0 - inventory.armor_reduction()
	health.head_multiplier = 1.0 - inventory.helmet_reduction()


## Hits wear the armor (or on the head, the helmet) down (0.14.0), and worn gear stops less from the next one.
## 0.31.14: you hear it, a clink on the plate or the helmet, and a crack when that hit wears it out.
func _on_armor_hit(amount: int, head: bool) -> void:
	var piece: ItemStack = inventory.equipment["helmet" if head else "armor"]
	if inventory.wear_armor(amount, head):
		_on_equipment_changed()
		if not proxy:
			if piece.durability <= 0:
				WorldSounds.own_soft(self, WorldSounds.GEAR_BREAK, WorldSounds.GEAR_BREAK_DB, 0.03)
			else:
				WorldSounds.own_soft(self, WorldSounds.ARMOR_HIT, WorldSounds.ARMOR_DB + (1.0 if head else 0.0), 0.05)


## Use one item from a stack: a heal or a drink takes a few seconds (you can't shoot meanwhile); a grenade is thrown.
func use_item(grid: GridInventory, stack: ItemStack) -> void:
	if ItemDB.kind(stack.id) == "throwable":
		toggle_grenade(stack.id)
		return
	# (right-click cancels a heal or drink: _unhandled_input, owner 0.14.18)
	if is_healing():
		return
	if _nade_phase != 0:
		return
	match ItemDB.kind(stack.id):
		"drink":
			if not hands_free():
				return
		"heal":
			if not hands_free() or health.current >= health.max_health:
				return
		_:
			return
	# Nothing taken = the stack is already gone (e.g. used mid-drag); don't heal for free.
	# (The stack you used, so a cancelled use gives back the same kind: free kit or not.)
	if stack in grid.stacks and stack.count > 0:
		stack.count -= 1
		if stack.count <= 0:
			grid.stacks.erase(stack)
		grid.changed.emit()
	elif grid.take(stack.id, 1) == 0:
		return
	gun.is_reloading = false   # (0.40.56, owner: one or the other; no rounds lost, press R again after)
	_heal_marks = stack.marks()
	_heal_item = stack.id
	_heal_grid = grid
	heal_duration = ItemDB.item(stack.id)["use_time"] * Characters.mult("heal_time")
	if hand != null:
		hand.show_item(stack.id, heal_duration)
	heal_time_left = heal_duration
	Network.main.report_noise(self, Network.NOISE_HEAL, global_position)   # (0.39.21: AI PMCs close by hear it)
	Effects.sound(get_tree().current_scene, HEAL_SOUND, -4.0)
	if WorldSounds.ITEMS.has(stack.id):
		WorldSounds.own(self, WorldSounds.ITEMS[stack.id], -8.0)


func _unhandled_input(event: InputEvent) -> void:
	if not takes_input():
		return
	# Capturing the mouse (click to play) is handled by the HUD's pause menu.
	var hotbar_index := -1 if downed else _hotbar_key(event)
	if downed and not (event is InputEventMouseMotion or event.is_action_pressed("ui_cancel")):
		return  # Downed: you can only look around (and crawl).
	if event.is_action_pressed("aim") and is_healing():
		cancel_heal()   # right-click (owner, 0.14.18; a touch button for phones comes with the touch controls)
	elif event.is_action_pressed("heal"):
		try_heal()
	elif event.is_action_pressed("weapon_1"):
		put_away_grenade()
		gun.select_slot("primary")
	elif event.is_action_pressed("weapon_2"):
		put_away_grenade()
		gun.select_slot("secondary")
	elif hotbar_index == Inventory.MEDS_KEY:
		meds_press()
	elif event.is_action_released("hotbar_3"):
		meds_release()
	elif hotbar_index >= 0:
		use_hotbar(hotbar_index)
	elif event.is_action_pressed("crouch"):
		press_crouch()
	elif event.is_action_pressed("prone"):
		press_prone()
	elif (GameSettings.lean_toggle or TouchInput.active) and (event.is_action_pressed("lean_left") or event.is_action_pressed("lean_right")):
		var dir := -1 if event.is_action_pressed("lean_left") else 1
		_lean_toggled = 0 if _lean_toggled == dir else dir
	elif event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var delta_len: float = event.screen_relative.length()
		debug_max_delta = maxf(debug_max_delta, delta_len)
		debug_recent_dx.append(roundi(event.screen_relative.x))
		if debug_recent_dx.size() > 12:
			debug_recent_dx.pop_front()
		if is_mouse_spike(delta_len, Time.get_ticks_msec()):
			debug_spikes_dropped += 1
			return
		# Zoomed in = slower look, so aiming feels the same at any zoom.
		var sens := mouse_sensitivity * look_speed()
		look_by(-event.screen_relative.y * sens * look_up_sign(), -event.screen_relative.x * sens)


## Turns the view (radians), like moving the mouse: pulling against recoil pays it off.
func look_by(pitch: float, yaw: float) -> void:
	_look(pitch, yaw)
	# Pulling against recoil pays it off, so it won't also return on its own.
	if pitch * _recoil_debt.x < 0.0:
		_recoil_debt.x = 0.0 if absf(pitch) >= absf(_recoil_debt.x) else _recoil_debt.x + pitch
	if yaw * _recoil_debt.y < 0.0:
		_recoil_debt.y = 0.0 if absf(yaw) >= absf(_recoil_debt.y) else _recoil_debt.y + yaw


## Sprint held, or switched on with "Sprint: tap to toggle" (0.41.28; touch screens sprint with the stick).
func sprint_held() -> bool:
	return _sprint_on if tap_to_sprint() else Input.is_action_pressed("sprint")


static func tap_to_sprint() -> bool:
	return GameSettings.sprint_toggle and not TouchInput.active


## A tap switches sprinting on or off; it ends when you stop going forward, aim, or fire.
func _update_sprint_toggle(input_dir: Vector2) -> void:
	if not tap_to_sprint() or input_dir.y >= -0.5 or gun.wants_aim() or gun.wants_fire():
		_sprint_on = false
	elif Input.is_action_just_pressed("sprint"):
		_sprint_on = not _sprint_on


## A finger dragged `delta` (screen pixels) on the look side of a touch screen. Zoomed in = slower, like the mouse.
func touch_look(delta: Vector2) -> void:
	var sens := TOUCH_LOOK * look_speed()
	look_by(-delta.y * sens * look_up_sign(), -delta.x * sens)


## The player's look speed settings, slower with the zoom; the aim sensitivity comes in as the gun comes up (0.41.28).
func look_speed() -> float:
	return GameSettings.sensitivity * lerpf(1.0, GameSettings.aim_sensitivity, gun.aim) * camera.fov / lerpf(GameSettings.camera_fov(base_fov), base_fov, gun.aim)


static func look_up_sign() -> float:
	return -1.0 if GameSettings.invert_y else 1.0


## Chrome sometimes reports one huge bogus jump out of nowhere. A real fast turn builds up over a few moves
## and keeps going, so only a lone jump far bigger than the move before it is dropped, never two in a row.
## (Before 0.17.7 every move over max_mouse_delta was dropped, which ate fast turns on high-DPI mice.)
func is_mouse_spike(delta_len: float, now_msec: int) -> bool:
	var before := _last_mouse_delta if now_msec - _last_mouse_msec < 100 else 0.0
	if delta_len > maxf(max_mouse_delta, before * 4.0) and not _dropped_last_mouse:
		_dropped_last_mouse = true
		return true
	_dropped_last_mouse = false
	_last_mouse_delta = delta_len
	_last_mouse_msec = now_msec
	return false


func _exit_tree() -> void:
	Hearing.set_indoors(false)   # (the indoor echo is off outside a raid)
	Hearing.reset_duck()         # (and no fight carries over into the hideout)


func _process(delta: float) -> void:
	Hearing.listen(self, delta)
	if not proxy:
		_body_sounds(delta)
	recoil.rotation = recoil.rotation.lerp(Vector3.ZERO, minf(recoil_recovery * delta, 1.0))
	_recoil_return_wait -= delta
	if _recoil_return_wait <= 0.0 and _recoil_debt != Vector2.ZERO:
		var step := _recoil_debt * minf(recoil_return_speed * delta, 1.0)
		if _recoil_debt.length() < 0.0005:
			step = _recoil_debt
		_look(-step.x, -step.y)
		_recoil_debt -= step
	_trauma = maxf(_trauma - delta * 1.8, 0.0)
	var shake := _trauma * _trauma if GameSettings.camera_motion else 0.0
	camera.h_offset = randf_range(-1.0, 1.0) * 0.06 * shake
	camera.v_offset = randf_range(-1.0, 1.0) * 0.06 * shake
	_update_camera_motion(delta, shake)
	if hand != null:
		hand.position = ArmBob.offset(step_phase(), arm_swing, arm_sprint)[0] if GameSettings.arm_bob else Vector3.ZERO
	# Eyes move smoothly between standing and crouched height.
	if not controls_locked():
		var eye := crouch_eye_height if is_crouching else stand_eye_height
		if is_prone or (is_vaulting() and _vault_duck):
			eye = prone_eye_height if is_prone else crouch_eye_height
		if downed:
			eye = downed_eye_height
		if _swimming:
			eye = stand_eye_height   # (0.39.24: afloat you're always upright, even downed)
		if _eye_t < _eye_time and not downed and not _swimming and not is_vaulting():
			head.position.y = lerpf(_eye_from, eye, ease(_eye_t / _eye_time, 0.5))   # (quick at first)
		else:
			head.position.y = lerpf(head.position.y, eye, minf(delta * 10.0, 1.0))
		if _swimming:
			# Never under the water (0.39.24): the eyes stay just above the surface, even sinking after a plunge.
			head.position.y = maxf(head.position.y, _swim_surface + SWIM_EYE_CLEAR - global_position.y)
		# Prone, the eyes are in the lying body's head (0.25.26, owner): where others see it, ahead of your middle.
		head.position.z = lerpf(head.position.z, prone_eye_z() if is_prone else 0.0, minf(delta * 10.0, 1.0))
		if is_prone or is_vaulting():
			_keep_eyes_inside()
	_update_lean(delta)
	if _meds_held >= 0.0:
		if out_of_fight() or (_meds_by_key and not Input.is_action_pressed("hotbar_3")):
			_meds_held = -1.0
		else:
			_meds_held += delta
			if _meds_held >= _meds_next_switch:
				inventory.cycle_meds()
				_meds_switched = true
				_meds_next_switch += MEDS_REPEAT_TIME
	if downed:
		health.bleed(delta)
		revive_time_left -= delta
		# (never told it stopped, e.g. they lost connection: give up on it a moment after it should have finished)
		if being_revived and revive_time_left < -1.0:
			set_being_revived(false)
		# Nobody left who could revive us (both down, they died, extracted or left): that's it.
		if downed and not squad_check.call():
			health.kill()
	if is_healing() and (is_climbing() or is_swimming()):
		_stop_heal()   # (0.40.56, owner: no hands for it on a ladder or in the water)
	if heal_time_left > 0.0:
		heal_time_left -= delta
		if heal_time_left <= 0.0:
			heal_time_left = 0.0
			if ItemDB.kind(_heal_item) == "drink":
				stamina = max_stamina
				is_exhausted = false
				drink_boost_left = float(ItemDB.item(_heal_item)["boost_time"])
			else:
				health.heal(ItemDB.item(_heal_item)["heal"])
				Network.main.report_heal(_heal_item)   # (online, the server counts it, 0.25.2)
	_update_grenade(delta)
	# Heal done or stopped (finished, cancelled, downed...): the hand goes back down.
	if hand != null and hand.pose == HandItem.Pose.HELD and _nade_phase == 0 and not is_healing():
		hand.put_away()
	drink_boost_left = maxf(drink_boost_left - delta, 0.0)
	_throw_cooldown_left -= delta
	_smooth_view()


## Draws the view part way between the last two physics steps (Engine.get_physics_interpolation_fraction), so the
## camera moves the same amount every drawn frame. Looks only: the body and everything the game checks stay at the
## physics position. A jump of over a metre in one step (teleport, respawn) isn't smoothed.
func _smooth_view() -> void:
	if proxy or _tick_from == Vector3.INF:
		return
	var offset := _tick_from.lerp(global_position, Engine.get_physics_interpolation_fraction()) - global_position
	if offset.length_squared() > 1.0:
		offset = Vector3.ZERO
	recoil.position = head.global_basis.inverse() * offset


func _physics_process(delta: float) -> void:
	_tick_from = global_position
	_update_stance(delta)
	if is_vaulting():
		_update_vault(delta)
		return
	if _update_climb(delta):
		return
	if _update_swim(delta):
		return
	_step_hold_left -= delta
	var on_floor := is_on_floor() or _step_hold_left > 0.0
	if not on_floor:
		velocity += get_gravity() * delta * (fall_gravity_multiplier if velocity.y < 0.0 else 1.0)
		_fall_speed = maxf(_fall_speed, -velocity.y)
	_jump_cooldown_left -= delta
	_landing_left -= delta
	_jump_buffer_left -= delta
	_coyote_left = COYOTE_TIME if on_floor else _coyote_left - delta
	if on_floor and velocity.y <= 0.0 and _jump_cooldown_left > jump_cooldown:
		_jump_cooldown_left = jump_cooldown   # (0.40.31: counted from landing)

	var input_dir := Vector2.ZERO
	if takes_input():
		input_dir = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
		if Input.is_action_just_pressed("jump"):
			_jump_buffer_left = JUMP_BUFFER
		var can_jump := on_floor or (_coyote_left > 0.0 and velocity.y <= 0.0)
		# Vaulting (0.40.31, owner: "clunky"): Space at cover goes over it walking in OR standing facing it (not backing
		# off it); in the air, Space pressed or held at a ledge climbs it (a jump that falls short catches the edge).
		var vault_ok := not is_prone and not is_healing() and not downed and stamina >= jump_cost and input_dir.y <= 0.3
		if not on_floor and vault_ok and _coyote_left <= 0.0 and velocity.y > -8.0 \
				and (_jump_buffer_left > 0.0 or Input.is_action_pressed("jump")) and input_dir.y < -0.3 and try_vault(true):
			_jump_buffer_left = 0.0
			_use_stamina(jump_cost)
		elif _jump_buffer_left > 0.0 and can_jump and not downed and not is_vaulting():
			_jump_buffer_left = 0.0
			if on_floor and vault_ok and try_vault():
				_use_stamina(jump_cost)
			elif is_crouching:
				request_stance(STAND)
			elif _jump_cooldown_left <= 0.0 and stamina >= jump_cost:
				velocity.y = jump_velocity
				_jump_cooldown_left = 10.0   # (counts down from landing)
				WorldSounds.own(self, WorldSounds.take(WorldSounds.JUMP), -10.0)
				_coyote_left = 0.0
				_use_stamina(jump_cost)
	_move_input = input_dir

	# Sprint: only forward-ish, on the ground, not while healing, needs stamina. Sprinting stands you up.
	_update_sprint_toggle(input_dir)
	var wants_sprint := (not out_of_fight() and on_floor and (not is_healing() or _heal_sprint()) and not is_exhausted
		and sprint_held() and input_dir.y < -0.5 and not gun.wants_aim() and not gun.wants_fire() and not is_leaning()
		and not BoxMap.is_wading(self))
	if wants_sprint and is_crouching and _stance_left <= 0.0:
		request_stance(STAND)
	_sprinting = wants_sprint and not is_crouching
	_update_stamina(delta)

	var target := _target_velocity(input_dir)
	var horizontal := Vector3(velocity.x, 0.0, velocity.z)
	if on_floor:
		var rate := ground_acceleration if target.length() > horizontal.length() else ground_deceleration
		horizontal = horizontal.move_toward(target, rate * delta)
	else:
		# In the air you keep your momentum and can only nudge it.
		horizontal = horizontal.move_toward(target, air_control * delta)
	velocity.x = horizontal.x
	velocity.z = horizontal.z

	move_and_slide()
	_break_glass()
	_step_up(horizontal, delta)

	# Landing (0.18.3: an ordinary jump doesn't slow you down after; a drop from higher still does).
	# (0.40.82, playtest: the camera jumped on every slight height change) a jump counts its cooldown down from 10.
	var small_drop := _jump_cooldown_left <= jump_cooldown and _last_floor_y - global_position.y <= STEP_DOWN
	if is_on_floor() and not _was_on_floor and _fall_speed > 2.0 and not small_drop:
		if _fall_speed > SLOW_LANDING_SPEED:
			_landing_left = landing_slowdown_time
		_landing_dip = clampf(_fall_speed * 0.02, 0.03, 0.15)
		_play_step(4.0)
		WorldSounds.own(self, WorldSounds.take(WorldSounds.LAND), clampf(-16.0 + _fall_speed * 1.2, -14.0, 0.0))
		_make_noise(landing_noise)
		var dropped := maxf(_last_floor_y - global_position.y, 0.0)
		if dropped > safe_fall_height and not out_of_fight():
			_landing_dip = 0.2
			health.take_damage(ceili((dropped - safe_fall_height) * fall_damage_per_meter), global_position, true)
	if is_on_floor():
		_fall_speed = 0.0
		_last_floor_y = global_position.y
	_was_on_floor = is_on_floor()
	_update_footsteps(delta)

	if is_nan(_map_kill_height):
		_map_kill_height = kill_height
		var above := get_parent()
		while above != null:
			if above.has_meta(&"kill_height"):
				_map_kill_height = float(above.get_meta(&"kill_height"))
				break
			above = above.get_parent()
	if global_position.y < _map_kill_height:
		global_position = _spawn_position
		velocity = Vector3.ZERO
		_fall_speed = 0.0
		_last_floor_y = global_position.y
	# Somehow under the hills (the ground is solid from below too, so you'd be stuck there): back on top.
	_ground_check_left -= delta
	if _ground_check_left <= 0.0:
		_ground_check_left = 0.5
		var lifted := BoxMap.above_ground(self, global_position)
		if lifted != global_position:
			global_position = lifted
			velocity = Vector3.ZERO
			_fall_speed = 0.0
			_last_floor_y = global_position.y
		_free_if_stuck()


## Walking into a low ledge (a kerb, a lump of rubble, a step up onto a slab: up to STEP_HEIGHT) steps up onto it
## instead of stopping you dead (0.18.3, owner: "fix jumping, it just feels bad"). On the ground, walking into something:
## if there's floor just past it no higher than a step, and room above, you're lifted onto its height and walk on.

## Pushing into a whole window pane breaks it (0.18.8, owner: "make windows breakable"), so you can go through it.
func _break_glass() -> void:
	for i in get_slide_collision_count():
		var hit := get_slide_collision(i)
		var body := hit.get_collider() as CollisionObject3D
		if body != null and body.collision_layer == BoxMap.WINDOW_LAYER:
			BoxMap.break_window_at(body, hit.get_collider_shape_index(), true)


## Inside a rock, a bank or a wall for two checks running (0.19.4): put back out on the nearest free spot. Also a body
## wedged in a gap narrower than it is (0.30.4): held by two faces, it can't fall or walk out, so put it on a free spot
## once it has been trying to move and getting nowhere for a second (a player just standing in a doorway isn't moved).
func _free_if_stuck() -> void:
	var capsule := body_shape.shape as CapsuleShape3D
	if is_vaulting() or _climbing != null:
		_stuck_checks = 0
		return
	var inside := BoxMap.stuck_inside(self, global_position, capsule.radius, capsule.height)
	var caught := inside or (BoxMap.wedged(self, global_position, capsule.radius, capsule.height)
		and (_move_input != Vector2.ZERO or velocity.length() > 0.5))
	if not caught:
		_stuck_checks = 0
		_stuck_at = global_position
		return
	if global_position.distance_to(_stuck_at) > 0.15:
		_stuck_checks = 0
		_stuck_at = global_position
	_stuck_checks += 1
	if _stuck_checks < 2:
		return
	_stuck_checks = 0
	var spot := BoxMap.free_spot(self, global_position, capsule.radius, capsule.height)
	if spot != global_position:
		global_position = spot
		velocity = Vector3.ZERO
		_fall_speed = 0.0
		_last_floor_y = spot.y


func _step_up(horizontal: Vector3, delta: float) -> void:
	if not _was_on_floor or not is_on_wall() or horizontal.length() < 0.5 or is_prone:
		return
	var radius := (body_shape.shape as CapsuleShape3D).radius
	var feet := global_position
	var probe := feet + horizontal.normalized() * (radius + 0.12)
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(
		probe + Vector3.UP * (STEP_HEIGHT + 0.05), probe + Vector3.UP * 0.02, 1, [get_rid()]))
	# (0.19.4: from inside a bank, its skin looked like a step to stand on)
	if hit.is_empty() or hit["normal"].y < 0.7 or BoxMap.hit_from_behind(hit, Vector3.DOWN):
		return
	var rise: float = hit["position"].y - feet.y + 0.02
	if rise > STEP_HEIGHT + 0.02 or test_move(global_transform, Vector3.UP * rise):
		return
	# (0.40.31: and room to walk on once up there, so a knee-high ledge under a window doesn't lift you into the wall)
	if rise > 0.3 and test_move(global_transform.translated(Vector3.UP * (rise + 0.04)), horizontal.normalized() * 0.2):
		return
	global_position.y += rise
	# (0.40.82: the view is drawn between the last two physics steps, so the step's start moves up too. Without this the
	# rise was taken off twice and the camera dropped under you for a frame at every kerb and stair.)
	_tick_from.y += rise
	_step_ease += rise   # (the eyes follow over a moment: walking up over rubble, not popping up onto it)
	velocity = Vector3(horizontal.x, 0.0, horizontal.z)
	_step_hold_left = STEP_HOLD   # (walk on over the edge at that height, as if on the floor)


## A grenade out, or just thrown: the gun can't fire until the arm is back (0.14.14, owner: no shooting while throwing).
func is_throwing() -> bool:
	return _nade_phase != 0 or _throw_cooldown_left > THROW_COOLDOWN - THROW_BUSY


## Healing, drinking or a grenade out: the gun is lowered out of the way.
func hands_busy() -> bool:
	return is_healing() or is_throwing()


## A heal or drink far enough in to cancel (HEAL_CANCEL_AFTER s: no heal-cancel spam).
func can_cancel_heal() -> bool:
	return is_healing() and heal_duration - heal_time_left >= HEAL_CANCEL_AFTER


## Right-click while healing or drinking: stops it, no effect, and the item goes back where it came from.
func cancel_heal() -> bool:
	if not can_cancel_heal():
		return false
	_stop_heal()
	return true


## Stops the heal or drink in your hand (if any), no effect, and you keep it.
func _stop_heal() -> void:
	if not is_healing():
		return
	heal_time_left = 0.0
	if _give_back_heal() > 0:
		# No room left for it (something else took its spot): at your feet, like anything else that doesn't fit.
		var stack := ItemStack.new(_heal_item)
		stack.set_marks(_heal_marks)
		drop_on_ground(stack)


## Puts the heal or drink in your hand back where it came from, else anywhere on you. Returns 1 if there was no room.
## Only into a grid you're wearing: one used out of a crate or a body, or out of a backpack you've since swapped, used
## to go back in there, which online (someone else's crate again by then) or in the old backpack lost it.
func _give_back_heal() -> int:
	var left := 1
	if inventory.grids().has(_heal_grid):
		left = _heal_grid.add(_heal_item, 1, _heal_marks)
	for grid in inventory.grids():
		if left > 0:
			left = grid.add(_heal_item, left, _heal_marks)
	return left


## Drops a loose stack: it lies on the ground in front of you as itself (GroundItem, 0.40.91).
func drop_on_ground(stack: ItemStack) -> void:
	if Network.main.in_online_raid():
		# Online, the server puts it there (so everyone sees the same one).
		Network.main.drop_items([GridInventory.stack_data(stack)])
		return
	GroundItem.lay(get_tree().current_scene, GroundItem.spot_for(self, global_position, -global_basis.z, stack.id), stack)


## Key 4 with a grenade bound: pull one out (then click to throw), or put it away if it's already out.
func toggle_grenade(id: String) -> void:
	if _nade_phase == 1 or _nade_phase == 2:
		put_away_grenade()
		return
	if (_nade_phase != 0 or not hands_free() or _throw_cooldown_left > 0.0 or gun.since_shot() < THROW_AFTER_SHOT
			or inventory.count_of(id) == 0):
		return
	_nade_id = id
	_nade_phase = 1
	_nade_time = NADE_PULL_TIME
	WorldSounds.own(self, WorldSounds.PIN, -10.0)
	if hand != null:
		hand.show_item(id, NADE_PULL_TIME)


func put_away_grenade() -> void:
	if _nade_phase == 0:
		return
	_nade_phase = 0
	if hand != null:
		hand.put_away()


## Click with a grenade out: wind up and throw it.
func throw_held_grenade() -> void:
	if _nade_phase != 2:
		return
	_nade_phase = 3
	_nade_time = NADE_WINDUP_TIME
	if hand != null:
		hand.wind_up()


func _update_grenade(delta: float) -> void:
	if _nade_phase == 0:
		return
	if not hands_free():
		put_away_grenade()
		return
	_nade_time -= delta
	match _nade_phase:
		1:
			if _nade_time <= 0.0:
				_nade_phase = 2
		2:
			if Input.is_action_just_pressed("shoot") and TouchInput.playing() and not interactor.blocked:
				throw_held_grenade()
		3:
			if _nade_time <= 0.0:
				_nade_phase = 0
				var found := inventory.find(_nade_id)
				if found.is_empty():
					hand.put_away()
					return
				throw_grenade(found[0], found[1])
				hand.throw()


## Throws one grenade from `stack` where you're looking (offline it does the damage; online the server's copy does).
func throw_grenade(grid: GridInventory, stack: ItemStack) -> void:
	# (not mid-burst either: shooting and throwing at once, owner 0.14.14)
	if not hands_free() or _throw_cooldown_left > 0.0 or gun.since_shot() < THROW_AFTER_SHOT or grid.take(stack.id, 1) == 0:
		return
	_throw_cooldown_left = THROW_COOLDOWN
	var forward := -camera.global_basis.z
	var from := Grenade.hand_point(self, camera.global_position, camera.global_position + forward * 0.5)
	BoxMap.break_window_along(self, camera.global_position, from)   # (thrown with your nose to the glass)
	var vel := forward * THROW_SPEED + Vector3.UP * THROW_LIFT + Vector3(velocity.x, 0, velocity.z) * 0.5
	var online := Network.main.in_online_raid()
	var grenade := Grenade.spawn(get_tree().current_scene, from, vel, not online)
	if not online:
		grenade.on_kill = _on_grenade_kill
	if online:
		Network.main.send_grenade(from, vel)
	Effects.sound(get_tree().current_scene, THROW_SOUND, -4.0)


## Offline: our grenade killed `target`. It counts like a gun's or the knife's (on_hit_landed).
func _on_grenade_kill(target: String, _ai: Node) -> void:
	kills += 1
	Quests.record_kill(target, "grenade", ["grenade"])
	killed.emit(target)


## How much of the old push, aim kick and shake you get when you're hit, by a shot, a blast or a bash (0.43.1, owner:
## "reduce the knockback from like getting hit by like 50%"). Only yours: AI hit by anyone are shoved as before.
const HIT_KNOCK := 0.5


func _on_damaged(amount: int, source_position: Vector3) -> void:
	_hurt_at = Time.get_ticks_msec() / 1000.0
	_check_overdrive()
	add_shake(0.55 * sqrt(HIT_KNOCK))   # (what you see of a shake is its amount squared)
	# Flinch: getting shot throws your aim off and loosens your next shots.
	var flinch := flinch_deg * clampf(amount / 25.0, 0.4, 2.0) * HIT_KNOCK
	add_kick(flinch * randf_range(0.6, 1.0), flinch * randf_range(-0.7, 0.7))
	gun.add_flinch(amount)
	Effects.sound(get_tree().current_scene, HURT_SOUND, 0.0, 0.1)
	var push := global_position - source_position
	push.y = 0.0
	if push.length() > 0.01:
		velocity += push.normalized() * 2.5 * HIT_KNOCK


## Hit by an enemy's melee bash: normal damage and flinch, plus a hard shove and a moment you can't aim.
func take_bash(amount: int, from: Vector3, shove: float, aim_block: float) -> void:
	if proxy:
		bashed.emit(amount, from, shove, aim_block)
		return
	if extracted:
		return
	health.take_damage(amount, from)
	var push := global_position - from
	push.y = 0.0
	if push.length() > 0.01:
		velocity += push.normalized() * shove * HIT_KNOCK
	add_kick(3.0 * HIT_KNOCK, randf_range(-2.0, 2.0) * HIT_KNOCK)
	gun.block_aim(aim_block)


## An AI's opening burst (0.21.18, owner: "a raider should not be able to kill you instantly without being able to
## react"): bar a small chance, a shot of it that would kill you (or put you down) misses instead. The chance is
## OPENING_KILL_CHANCE with no armor, less with armor and a helmet on (less the more worn they are), and none with
## the best of both. Bon and his guards' bursts aren't opening ones (Scav.opening_can_kill).
const OPENING_KILL_CHANCE := 0.2
const FULL_ARMOR := 0.4      # (heavy armor's reduction)
const FULL_HELMET := 0.45    # (the combat helmet's)
const ARMOR_SHARE := 0.7     # (how much of the protection the vest gives; the helmet the rest)
## Each opening burst's roll: true = it may kill (one roll a burst).
var _opening_rolls := {}
## Proxy (server): for the hit being passed on to the player's game (RaidWorld reads it), -1 if it wasn't an AI's
## shot, else its opening-burst number (0: not an opening burst).
var last_hit_burst := -1


## A shot from the AI that hit (`burst`: its opening-burst number, 0 for any other burst).
func take_ai_hit(amount: int, from: Vector3, head: bool, burst: int) -> void:
	if proxy:
		last_hit_burst = burst
		health.take_damage(amount, from, false, head)   # (passed on to the player's game, which decides)
		last_hit_burst = -1
		return
	if not extracted and not spares_hit(amount, head, burst):   # (out: the end of a burst can't hurt you any more)
		health.take_damage(amount, from, false, head)


## Whether walls (or the ground) are between an AI standing at `from` and every part of you: neither its chest nor
## its eyes have a line to your chest or head. (Shut doors count, 0.21.19; shots pass glass and bars.)
func hidden_from(from: Vector3) -> bool:
	var space := get_world_3d().direct_space_state
	var chest := global_position + Vector3(0, chest_height(), 0)
	var head := eye_position() - Vector3(0, 0.1, 0)
	for eye in [from + Vector3(0, 1.3, 0), from + Vector3(0, 1.65, 0)]:
		for part in [chest, head]:
			var query := PhysicsRayQueryParameters3D.create(eye, part, 1 | Door.LAYER | BoxMap.LEAVES_LAYER, [get_rid()])
			if space.intersect_ray(query).is_empty():
				return false
	# (Half behind a corner it shoots from the side of it that sees you: scav_fight.gd, _fire_at_target.)
	var right := (global_position - from).cross(Vector3.UP).normalized()
	for edge: Vector2 in Scav.EDGES + Scav.CORNERS:
		var query := PhysicsRayQueryParameters3D.create(from + right * edge.x + Vector3(0, edge.y, 0), eye_position(), 1 | Door.LAYER | BoxMap.LEAVES_LAYER, [get_rid()])
		if space.intersect_ray(query).is_empty():
			return false
	return true


## Chance an AI's opening burst may kill you, with the armor and helmet you have on now.
func opening_kill_chance() -> float:
	var armor := clampf(inventory.armor_reduction() / FULL_ARMOR, 0.0, 1.0)
	var helmet := clampf(inventory.helmet_reduction() / FULL_HELMET, 0.0, 1.0)
	return OPENING_KILL_CHANCE * (1.0 - armor * ARMOR_SHARE - helmet * (1.0 - ARMOR_SHARE))


## True if this hit of an opening burst would kill you (or put you down) and the burst's roll says it can't: it
## misses instead. `roll` (tests) replaces the burst's dice the first time it's seen.
func spares_hit(amount: int, head: bool, burst: int, roll := -1.0) -> bool:
	if burst <= 0 or health.is_dead or health.is_downed:
		return false
	if not _opening_rolls.has(burst):
		if _opening_rolls.size() > 32:
			_opening_rolls.clear()
		_opening_rolls[burst] = (randf() if roll < 0.0 else roll) < opening_kill_chance()
	if _opening_rolls[burst]:
		return false
	var multiplier := health.head_multiplier if head else health.damage_multiplier
	return maxi(roundi(amount * multiplier), 1) >= health.current


## Your own body (0.31.14, owner): a soft heartbeat when you're badly hurt. Quiet, so other people's steps and shots
## still come through. (The out-of-breath sound at low stamina is gone everywhere since 0.38.13, owner: "remove the
## wooshing noise at low stamina completely"; it was already off on Riptide via the map's `no_breath`, 0.35.26.)
const HEARTBEAT_BELOW := 0.3      # of max health
const HEARTBEAT_EVERY := 0.95
## It only tells you that you're badly hurt (0.43, owner: constantly in your ears while you listen for enemies is "annoying"):
## this many beats, each softer, then quiet until you've healed above the line and dropped below it again.
const HEARTBEATS := 6
const HEARTBEAT_FADE_DB := 2.5    # quieter each beat
var _heart_wait := 0.0
var _heart_beats := 0

func _body_sounds(delta: float) -> void:
	_heart_wait -= delta
	if health == null or health.is_dead or extracted or get_tree().paused:
		return
	if health.current >= health.max_health * HEARTBEAT_BELOW:
		_heart_beats = 0
	elif _heart_wait <= 0.0 and _heart_beats < HEARTBEATS:
		_heart_wait = HEARTBEAT_EVERY
		WorldSounds.own_soft(self, WorldSounds.HEARTBEAT, WorldSounds.HEARTBEAT_DB - HEARTBEAT_FADE_DB * _heart_beats, 0.0)
		_heart_beats += 1


## Under 40% health (0.15.18, owner): the AI get aggressive and push you. A proxy goes by its player's game.
const LOW_HEALTH := 0.4
var _net_low := false

func is_low() -> bool:
	if proxy:
		return _net_low
	return health.current < health.max_health * LOW_HEALTH


## Hit in the last moment (0.25.22): sent online so other players see the body flinch (Hitbox.FLAG_HIT).
var _hurt_at := -10.0

func hurt_flash() -> bool:
	return Time.get_ticks_msec() / 1000.0 - _hurt_at < 0.25


## Proxy: moves this body to match a state from the player's game (RemotePlayer.capture), and makes the footstep
## noise their movement would (scavs on the server hear it).
func apply_net_state(state: Array) -> void:
	var flags: int = state[4]
	var moved := Vector2(state[0].x - global_position.x, state[0].z - global_position.z).length()
	global_position = state[0]
	rotation.y = state[1]
	head.rotation.x = state[2]
	lean = state[3]
	is_crouching = flags & Hitbox.FLAG_CROUCH != 0
	is_prone = flags & Hitbox.FLAG_PRONE != 0
	_sprinting = flags & Hitbox.FLAG_SPRINT != 0
	is_dead = flags & Hitbox.FLAG_DEAD != 0
	extracted = flags & Hitbox.FLAG_EXTRACTED != 0
	downed = flags & Hitbox.FLAG_DOWNED != 0
	_net_low = flags & Hitbox.FLAG_LOW != 0
	var low := is_crouching or downed
	var capsule := body_shape.shape as CapsuleShape3D
	capsule.height = prone_height if is_prone else (crouch_height if low else stand_height)
	body_shape.position.y = capsule.height * 0.5
	var eye := downed_eye_height if downed else (crouch_eye_height if is_crouching else stand_eye_height)
	if is_prone:
		eye = prone_eye_height
	head.position = Vector3(lean * lean_distance, eye, prone_eye_z() if is_prone else 0.0)
	set_lying(is_prone)
	velocity = Vector3(moved * Network.SEND_RATE, 0, 0)
	if is_prone or downed or out_of_fight():
		return
	if is_crouching:
		# Crouch-walking (0.39.21): only the AI PMCs hear it, right next to them (PmcAI.PLAYER_STEP_HEARING); scavs
		# hear nothing, as before.
		_stride_left -= moved
		if _stride_left <= 0.0 and moved > 0.01:
			_stride_left = crouch_stride
			RaidScope.call_all(self, &"pmc_bots", &"hear_noise", [global_position, crouch_noise])
		return
	_stride_left -= moved
	if _stride_left <= 0.0 and moved > 0.01:
		_stride_left = sprint_stride if _sprinting else walk_stride
		_make_noise(sprint_noise if _sprinting else walk_noise)


## 0 HP with a teammate up: down on the ground (crawl only), the gun put away, the downed bar draining.
func _on_downed() -> void:
	if not proxy:
		WorldSounds.own_soft(self, WorldSounds.DOWNED, WorldSounds.DOWNED_DB, 0.03)
	downed = true
	_stop_heal()   # (0.40.56, owner: you keep the med)
	gun.is_reloading = false   # (it used to carry on while you were down, sounds and all)
	being_revived = false
	_sprinting = false
	_lean_toggled = 0
	# Low like crouching (the capsule), even under a low ceiling; standing back up waits for room (set_crouching).
	is_prone = false
	is_crouching = true
	var capsule := body_shape.shape as CapsuleShape3D
	capsule.height = crouch_height
	body_shape.position.y = capsule.height * 0.5
	set_lying(false)
	gun.visible = false


func _on_revived() -> void:
	if not proxy and downed:
		WorldSounds.own_soft(self, WorldSounds.GET_UP, WorldSounds.GET_UP_DB)
	downed = false
	being_revived = false
	revive_time_left = 0.0
	gun.visible = true


func _on_died() -> void:
	is_dead = true
	downed = false
	being_revived = false
	heal_time_left = 0.0
	gun.is_reloading = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	# (0.40.7) The fall: the knees go first (a short sag), then you drop to the ground, rolling onto your side and
	# looking a little down; the end screen's dark red fade plays over it.
	var tween := create_tween()
	tween.tween_property(head, "position:y", head.position.y - 0.25, 0.18).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.tween_property(head, "position:y", 0.35, 0.55).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	var roll := create_tween().set_parallel(true)
	roll.tween_property(head, "rotation:z", 1.25, 0.75).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	roll.tween_property(head, "rotation:x", head.rotation.x - 0.25, 0.75).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


## The picked character's traits (0.37.0, see Characters): movement, stamina, jumping and noise here; the gun reads
## its own (Gun._apply_stats). Set once as we spawn; nothing changes mid-raid.
func _apply_character() -> void:
	var move := Characters.mult("move")
	walk_speed *= move
	crouch_speed *= move
	sprint_speed *= move * Characters.mult("sprint")
	max_stamina *= Characters.mult("stamina_max")
	stamina = max_stamina
	sprint_drain *= Characters.mult("sprint_stamina")
	stamina_regen *= Characters.mult("stamina_regen")
	jump_velocity *= sqrt(Characters.mult("jump"))   # (jump height grows with the square of the speed)
	ads_move_multiplier *= Characters.mult("aim_move")
	var steps := Characters.mult("steps")
	walk_noise *= steps
	sprint_noise *= steps
	crouch_noise *= steps
	prone_noise *= steps
	landing_noise *= steps
	vault_noise *= steps
	gun.switch_time *= Characters.mult("swap")


## NINE's Overdrive: once per raid, dropping below 30% health gives seconds of sprint that use no stamina (the
## energy drink's boost).
var _overdrive_used := false

func _check_overdrive() -> void:
	if _overdrive_used or Characters.active_passive != "overdrive" or health.is_dead:
		return
	if float(health.current) < float(health.max_health) * Characters.OVERDRIVE_BELOW:
		_overdrive_used = true
		drink_boost_left = maxf(drink_boost_left, float(Characters.PASSIVES["overdrive"]["ranks"][Characters.active_rank - 1]))
