class_name RemotePlayer
extends CharacterBody3D
## Another player in an online raid, as this machine sees them: a body moved by the states the server relays
## (no camera, no input). Shows where they are and look, crouching, leaning, aiming, sprinting, walking legs,
## lying prone on their elbows and crawling, downed (flat, dragging themselves), and lying on their back when dead. Drawn slightly in the past (INTERP_DELAY), smoothly between the last updates,
## so 20 updates a second look like continuous movement.

## A state is [position, yaw, pitch, lean, flags] (see capture()). Flags and hitbox sizes live in Hitbox.
const FLAG_CROUCH := Hitbox.FLAG_CROUCH
const FLAG_AIM := Hitbox.FLAG_AIM
const FLAG_SPRINT := Hitbox.FLAG_SPRINT
const FLAG_DEAD := Hitbox.FLAG_DEAD
const FLAG_EXTRACTED := Hitbox.FLAG_EXTRACTED
const FLAG_ARMED := Hitbox.FLAG_ARMED
const FLAG_DOWNED := Hitbox.FLAG_DOWNED
const FLAG_PRONE := Hitbox.FLAG_PRONE
## How far in the past other players are drawn (two updates' worth, so there's always one to move toward).
const INTERP_DELAY := 0.1
const GROUP := &"remote_players"
## How long a body takes to drop when they die (s; 0.40.73, was there in an instant).
const FALL_TIME := 0.85
## BodyPose's action for each Hitbox.ACT_* the hands do (vaulting's also moves the legs; swimming is its own pose).
const ACT_POSES := {Hitbox.ACT_RELOAD: "reload", Hitbox.ACT_BANDAGE: "bandage", Hitbox.ACT_KIT: "kit", Hitbox.ACT_DRINK: "drink",
	Hitbox.ACT_PILLS: "pills", Hitbox.ACT_NADE: "nade", Hitbox.ACT_WINDUP: "windup", Hitbox.ACT_THROW: "throw",
	Hitbox.ACT_KNIFE: "knife", Hitbox.ACT_VAULT: "vault", Hitbox.ACT_REVIVE: "revive"}
## Their footsteps (0.12.35, owner: teammates were silent online): every stride, louder and heard farther when
## they sprint, barely when they crouch. Max hearing distance per pace, meters. 0.22.3 (owner: louder, like the AI's
## in 0.22.2): walking and sprinting 6 dB louder, fading more slowly (STEP_UNIT_SIZE, was 3) and heard 10 m farther
## (were 25 and 35); crouching left as it was, so sneaking still works. 0.25.20 (owner: "still really hard to hear
## others' footsteps"): they were 3 dB quieter than the AI's; now walking +3 dB and sprinting +6 dB (were -3 and +2),
## fading more slowly (STEP_UNIT_SIZE 6, was 4) and heard 10 m farther (were 35 and 45). Crouching still as it was.
const STEP_RANGE_WALK := 45.0
const STEP_RANGE_SPRINT := 55.0
const STEP_RANGE_CROUCH := 6.0
const STEP_UNIT_SIZE := 6.0
const STEP_DB_WALK := 3.0
const STEP_DB_SPRINT := 6.0
## The gun reaches this far ahead of the body's middle (BodyPose holding it); a wall closer than that tucks it in.
const GUN_REACH := 0.95
## Over this much less room the gun goes from held out to fully tucked (the body itself keeps 0.4 m off walls).
const TUCK_SPAN := 0.4
## What the wall check sees: what stops players (Player collision_mask, without other bodies).
const WALL_MASK := 1 | Door.LAYER | BoxMap.BARS_LAYER | BoxMap.WINDOW_LAYER | BoxMap.PROPS_LAYER

@onready var model: Node3D = $Model
@onready var gun_model: Node3D = $Model/Gun
@onready var body_shape: CollisionShape3D = $BodyShape
@onready var head_shape: CollisionShape3D = $HeadShape
## Hips and legs, crouched or lying (standing, the body box covers them).
@onready var legs_shape: CollisionShape3D = $LegsShape

var peer_id := 0
var player_name := ""
## In our party: gets a name tag (friendly fire is on, so you need to tell them apart). Others get none.
var teammate := false
## Online raids: states are stamped with the server's time and drawn at Network.client_view_time().
var clocked := false
## No footsteps (the free camera's stand-in for you, 0.31.12: your own steps already play).
var quiet := false
## How far their footsteps carry (their character's, from their look's tag: Characters.steps_of_look; 0.37.0).
var step_mult := 1.0
## The state being shown right now.
var shown: Array = []
## Their gun skins, weapon -> skin (0.40.65, GunSkins, from their look text). Loaded as they join, so the first time they
## draw a gun doesn't wait for its model.
var gun_skins := {}:
	set(value):
		gun_skins = value
		for weapon: String in value:
			HeldGun.scene(weapon, value[weapon])
## The gun they hold and its fitted parts, as the server last relayed them (Network.remote_parts: [weapon id,
## {slot: part id}], or [] for none yet): shown on their held gun when it's that gun. Looks only.
var gun_parts: Array = []
## What they have on, as the server last relayed it (Network.remote_gear: [armor, helmet, backpack] item ids, "" = none;
## [] = nothing heard, shown as their outfit alone), on their body (WornGear, 0.40.73). Looks only.
var gear: Array = []:
	set(value):
		if value == gear:
			return
		gear = value
		if is_node_ready():
			_wear()
## The muzzle flash on their held gun (made on their first shot, `flash`) and how long it stays.
var _flash: MeshInstance3D
var _flash_left := 0.0
## [arrival seconds, state], oldest first.
var _buffer: Array = []
var _stride_left := 0.0
var _crouch := 0.0
var _lean := 0.0
var _down := 0.0
var _fell_at := 0   # (when they finished falling)
var _cleared := false
## 0..1: how far they're lying prone, and downed.
var _prone := 0.0
## On a ladder (0.32.1): how far to turn the body to face it, the last height (for the climbing rhythm), and how far to
## the next rung sound.
var _climb_yaw := 0.0
var _climb_y := 0.0
var _rung_left := 0.0
var _downed := 0.0
var _was_downed := false
## Their name tag (teammates only), turned red while they're downed.
var _tag: Node3D
## Poses the jointed model (0.23): walking, kneeling, prone on the elbows, crawling, downed, dead.
var pose: BodyPose
## The neck joint: looking up and down tilts the head.
var head_pivot: Node3D
var _was_hit := false
## What their hands are doing (Hitbox.ACT_*), for how long now, and how long it takes (0.40.73).
var _act := 0
var _act_time := 0.0
var _act_length := 1.0
## How fast they're moving over the ground, smoothed (m/s): which way the legs step.
var _going := Vector3.ZERO
## How the lying body is tilted to the ground right now (eased in as they lie down).
var _tilt := Basis.IDENTITY
## When they last flinched (seconds), so one hit doesn't show twice (our confirmed shot, then their state saying so).
var _flinched_at := -10.0


## What other players need to draw us.
static func capture(player: Player) -> Array:
	var flags := 0
	if player.is_crouching:
		flags |= FLAG_CROUCH
	if player.gun.is_aiming():
		flags |= FLAG_AIM
	if player.is_sprinting():
		flags |= FLAG_SPRINT
	if player.is_dead:
		flags |= FLAG_DEAD
	if player.extracted:
		flags |= FLAG_EXTRACTED
	if player.downed:
		flags |= FLAG_DOWNED
	if player.is_prone:
		flags |= FLAG_PRONE
	if player.gun.weapon != null:
		flags |= FLAG_ARMED | maxi(AILoadouts.NET_GUNS.find(player.gun.weapon.id), 0) << Hitbox.GUN_SHIFT
	if player.is_low():
		flags |= Hitbox.FLAG_LOW
	if player.hurt_flash():
		flags |= Hitbox.FLAG_HIT
	flags |= act_of_player(player) << Hitbox.ACT_SHIFT
	if (not player.is_on_floor() and absf(player.velocity.y) > 1.0 and not player.is_climbing() and not player.is_vaulting()
			and not player.is_swimming() and not player.is_prone):
		flags |= Hitbox.FLAG_AIR
	# The lean as far as it really went (0.25.19): next to a wall the head only moves as far as there's room
	# (_update_lean), so the body others see, and its hitboxes, tip only that far, never into the wall.
	var lean := clampf(player.head.position.x / player.lean_distance, -1.0, 1.0) if player.lean_distance > 0.0 else 0.0
	return [player.global_position, player.rotation.y, player.head.rotation.x, lean, flags]


## What `player`'s hands are doing, for the others to see (Hitbox.ACT_*, 0.40.73).
static func act_of_player(player: Player) -> int:
	if player.is_dead or player.downed or player.is_climbing():
		return 0
	if player.is_vaulting():
		return Hitbox.ACT_VAULT
	if player.is_swimming():
		return Hitbox.ACT_SWIM
	if player.knife.is_swinging():
		return Hitbox.ACT_KNIFE
	if player.is_throwing():
		return {0: Hitbox.ACT_THROW, 3: Hitbox.ACT_WINDUP}.get(player._nade_phase, Hitbox.ACT_NADE)
	if player.is_healing():
		match player._heal_item:
			"energy_drink":
				return Hitbox.ACT_DRINK
			"painkillers":
				return Hitbox.ACT_PILLS
			"medkit", "trauma_kit":
				return Hitbox.ACT_KIT
		return Hitbox.ACT_BANDAGE
	if player.interactor.is_reviving():
		return Hitbox.ACT_REVIVE
	return Hitbox.ACT_RELOAD if player.gun.is_reloading else 0


## The gear `player` has on: [armor, helmet, backpack] item ids, "" = none.
static func gear_of(player: Player) -> Array:
	return ["armor", "helmet", "backpack"].map(func(slot: String) -> String:
		var stack := player.inventory.equipped(slot)
		return stack.id if stack != null else "")


func _wear() -> void:
	var on := gear if gear.size() == 3 else ["", "", ""]
	WornGear.wear(model as PixelModel, on[0], on[1], on[2])


func _ready() -> void:
	add_to_group(GROUP)
	pose = BodyPose.new(model)
	head_pivot = pose.joint("Neck")
	if not gear.is_empty():
		_wear()
	if DisplayServer.get_name() != "headless":
		(model as PixelModel).merge_parts.call_deferred()   # one draw call for the body (0.23)
	# Each body gets its own shapes so crouching one doesn't shrink the others.
	for shape: CollisionShape3D in [body_shape, head_shape, legs_shape]:
		shape.shape = shape.shape.duplicate()
	if teammate:
		# A small name tag over a teammate's head (owner: small; other players get none, PvP). Just a marker: the
		# HUD draws it crisp in the pixel font (WorldLabelsHUD, 0.8.16).
		var tag := Node3D.new()
		tag.name = "NameTag"
		tag.set_meta("label_kind", "name")
		tag.set_meta("label_text", player_name)
		tag.add_to_group(Effects.WORLD_LABELS)
		tag.position.y = 2.25
		add_child(tag)
		_tag = tag


## They were hit (0.25.22, owner: "when u shoot them give the model like a flinch"): the body jolts away from the shot
## and springs back. Looks only. `travel`: the way the bullet went (world), or zero for a hit from who knows where.
func flinch(travel: Vector3) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if now - _flinched_at < 0.35:
		return
	_flinched_at = now
	pose.flinch(model.global_basis.inverse() * travel)


## Downed and a teammate: we can revive them.
func can_be_revived() -> bool:
	if not teammate or shown.is_empty():
		return false
	var flags: int = shown[4]
	return flags & FLAG_DOWNED != 0 and flags & (FLAG_DEAD | FLAG_EXTRACTED) == 0


## Adds a state from `at` (seconds; -1 = arrived now). An old one again (nothing new from them yet) is left out.
func push_state(state: Array, at := -1.0) -> void:
	if at < 0.0:
		at = Time.get_ticks_msec() / 1000.0
	if shown.is_empty():
		shown = state
		global_position = state[0]
		rotation.y = state[1]
	if clocked and not _buffer.is_empty() and at <= _buffer[-1][0]:
		return
	_buffer.append([at, state])
	if _buffer.size() > 20:
		_buffer.pop_front()


func _process(delta: float) -> void:
	if is_instance_valid(_flash) and _flash.visible:
		_flash_left -= delta
		_flash.visible = _flash_left > 0.0
	if _buffer.is_empty():
		return
	update_view(Network.main.client_view_time() if clocked else Time.get_ticks_msec() / 1000.0 - INTERP_DELAY, delta)


## Puts the body where it was at `time` (between the two buffered states around it) and animates it.
func update_view(time: float, delta: float) -> void:
	while _buffer.size() > 2 and _buffer[1][0] <= time:
		_buffer.pop_front()
	var a: Array = _buffer[0]
	var b: Array = _buffer[1] if _buffer.size() > 1 else a
	var t := 1.0 if b[0] <= a[0] else clampf((time - a[0]) / (b[0] - a[0]), 0.0, 1.0)
	var from: Array = a[1]
	var to: Array = b[1]
	var old_position := global_position
	var old_yaw := rotation.y
	global_position = (from[0] as Vector3).lerp(to[0], t)
	rotation.y = lerp_angle(from[1], to[1], t)
	pose.turn = angle_difference(old_yaw, rotation.y) / maxf(delta, 0.001)
	var pitch := lerpf(from[2], to[2], t)
	shown = to
	var flags: int = to[4]
	visible = not flags & FLAG_EXTRACTED
	var step := minf(delta * 10.0, 1.0)
	_crouch = lerpf(_crouch, 1.0 if flags & FLAG_CROUCH else 0.0, step)
	_lean = lerpf(from[3], to[3], t)
	_down = move_toward(_down, 1.0, delta / FALL_TIME) if flags & FLAG_DEAD else 0.0
	if _down < 1.0:
		_fell_at = Time.get_ticks_msec()
	_prone = lerpf(_prone, 1.0 if flags & FLAG_PRONE and not flags & (FLAG_DEAD | FLAG_DOWNED) else 0.0, step)
	_downed = lerpf(_downed, 1.0 if flags & FLAG_DOWNED and not flags & FLAG_DEAD else 0.0, step)
	if _tag != null:
		_tag.set_meta("label_downed", flags & FLAG_DOWNED != 0 and not flags & FLAG_DEAD)
		_tag.position.y = lerpf(2.25, 0.9, maxf(_prone, _downed))
	# Just hit (their game says so, 0.25.22): they flinch, unless we already showed it when our own shot landed.
	if flags & Hitbox.FLAG_HIT and not _was_hit:
		flinch(Vector3.ZERO)
	_was_hit = flags & Hitbox.FLAG_HIT != 0
	_follow_act(flags, delta)
	# Going down and getting back up (0.31.14): heard where they are, so you know a teammate needs you.
	var is_down := flags & FLAG_DOWNED != 0 and not flags & FLAG_DEAD
	if is_down != _was_downed and not flags & FLAG_DEAD:
		if is_down:
			WorldSounds.at_soft(get_parent(), WorldSounds.DOWNED, global_position, WorldSounds.DOWNED_DB, WorldSounds.TEAMMATE_RANGE)
		else:
			WorldSounds.at_soft(get_parent(), WorldSounds.GET_UP, global_position, WorldSounds.GET_UP_DB, WorldSounds.TEAMMATE_RANGE)
	_was_downed = is_down
	# (0.40.73: over the ground only, so a jump or a fall doesn't make the legs run; and which way, so they step that way)
	var going := (global_position - old_position) / maxf(delta, 0.001)
	going.y = 0.0
	_going = _going.lerp(going, 1.0 - exp(-delta * 14.0)) if going.length() < 15.0 else Vector3.ZERO
	var local := global_basis.inverse() * _going
	pose.move = Vector2(local.x, -local.z)
	_pose(pitch, flags, going.length() if going.length() < 15.0 else 0.0, delta)
	var flat_speed := Vector2(global_position.x - old_position.x, global_position.z - old_position.z).length() / maxf(delta, 0.001)
	_footsteps(flags, flat_speed, delta)


func _footsteps(flags: int, speed: float, delta: float) -> void:
	if quiet or not visible or flags & (FLAG_DEAD | FLAG_DOWNED | Hitbox.FLAG_AIR) or speed < 0.5 or speed > 15.0:   # (a jump in position: no steps)
		_stride_left = minf(_stride_left, 0.3)
		return
	_stride_left -= speed * delta
	if _stride_left > 0.0:
		return
	var volume := STEP_DB_WALK
	var reach := STEP_RANGE_WALK
	var unit_size := STEP_UNIT_SIZE
	_stride_left = 1.5
	if flags & FLAG_CROUCH:
		volume = -16.0
		reach = STEP_RANGE_CROUCH
		unit_size = 3.0
		_stride_left = 1.1
	elif flags & FLAG_SPRINT:
		volume = STEP_DB_SPRINT
		reach = STEP_RANGE_SPRINT
		_stride_left = 1.9
	Surfaces.step(self, volume, true, 1.0, unit_size, reach * step_mult)


## What their hands do (0.40.73): the same thing their own game shows them, started when their state first says so.
func _follow_act(flags: int, delta: float) -> void:
	var act := Hitbox.act_of(flags)
	if act != _act:
		_act = act
		_act_time = 0.0
		_act_length = _length_of(act, flags)
	else:
		_act_time += delta
	var weapon: String = AILoadouts.NET_GUNS[Hitbox.gun_of(flags)] if Hitbox.gun_of(flags) < AILoadouts.NET_GUNS.size() else ""
	var doing: String = ACT_POSES.get(act, "")
	if act == Hitbox.ACT_RELOAD and ItemDB.ITEMS.get(weapon, {}).get("load_one", false):
		doing = "shells"
		_act_time = fposmod(_act_time, _act_length)   # (one after another)
	pose.act = doing
	pose.act_t = clampf(_act_time / _act_length, 0.0, 1.0)
	pose.air = move_toward(pose.air, 1.0 if flags & Hitbox.FLAG_AIR else 0.0, delta * 8.0)
	pose.vault = move_toward(pose.vault, 1.0 if act == Hitbox.ACT_VAULT else 0.0, delta * 8.0)
	pose.swim = move_toward(pose.swim, 1.0 if act == Hitbox.ACT_SWIM else 0.0, delta * 5.0)


## How long the action takes (s): the reload of the gun they hold with its parts, the med's use time...
func _length_of(act: int, flags: int) -> float:
	match act:
		Hitbox.ACT_RELOAD:
			var index := Hitbox.gun_of(flags)
			if index < AILoadouts.NET_GUNS.size() and ItemDB.ITEMS.has(AILoadouts.NET_GUNS[index]):
				var gun := ItemStack.new(AILoadouts.NET_GUNS[index])
				if gun_parts.size() == 2 and gun_parts[0] == gun.id:
					gun.attachments = (gun_parts[1] as Dictionary).duplicate()
				return maxf(float(ItemDB.weapon_stats(gun)["reload"]), 0.2)
		Hitbox.ACT_DRINK:
			return float(ItemDB.item("energy_drink")["use_time"])
		Hitbox.ACT_PILLS:
			return float(ItemDB.item("painkillers")["use_time"])
		Hitbox.ACT_THROW:
			return HandItem.THROW_TIME
		Hitbox.ACT_KNIFE:
			return 0.55   # (Knife.swing_time)
	return 1.0


## The ladder they're on, if any: up off its foot, on its climbing side, in the middle (null = none).
func _ladder_here(flags: int) -> Ladder:
	if flags & (FLAG_DEAD | FLAG_DOWNED | FLAG_PRONE | FLAG_EXTRACTED):
		return null
	for node: Node in RaidScope.nodes(self, Ladder.GROUP):
		var ladder := node as Ladder
		var local := ladder.global_transform.affine_inverse() * global_position
		if absf(local.x) < 0.45 and local.z > 0.2 and local.z < 0.9 and local.y > 0.2 and local.y < ladder.height - 0.15:
			return ladder
	return null


func _pose(pitch: float, flags: int, speed: float, delta: float) -> void:
	# Lean tips the whole body around the feet. (The model faces -Z.) Lying down, the body lies along the slope of the
	# ground (0.25.31), as its hitboxes do here and on the server (Hitbox.ground_tilt).
	var hit_flags := 0
	if _crouch > 0.5:
		hit_flags |= FLAG_CROUCH
	if _prone > 0.5:
		hit_flags |= FLAG_PRONE
	if _downed > 0.5:
		hit_flags |= FLAG_DOWNED
	var lying := clampf(maxf(_prone + _downed, smoothstep(0.4, 0.9, _down)), 0.0, 1.0)
	var tilt := Basis.IDENTITY
	if lying > 0.01 and is_inside_tree():
		var on := FLAG_DOWNED if _downed > _prone else FLAG_PRONE
		tilt = Hitbox.ground_tilt(get_world_3d().direct_space_state, [global_position, rotation.y, 0.0, 0.0, on])
	_tilt = Basis(Quaternion.IDENTITY.slerp(tilt.get_rotation_quaternion(), lying))
	model.basis = _tilt * Basis(Vector3.BACK, -_lean * Hitbox.LEAN_ANGLE)
	# On a ladder (0.32.1, worked out from where they are, nothing extra sent): the body faces it and climbs hand over
	# hand, whichever way they look.
	var ladder := _ladder_here(flags)
	pose.climb = move_toward(pose.climb, 1.0 if ladder != null else 0.0, delta * 6.0)
	if ladder != null:
		var into := ladder.into()
		_climb_yaw = angle_difference(rotation.y, atan2(-into.x, -into.z))
		var moved := absf(global_position.y - _climb_y)
		pose.climb_phase += moved / (Ladder.RUNG_GAP * 2.0) * PI
		_rung_left -= moved
		if _rung_left <= 0.0 and moved < 1.0:
			_rung_left = Ladder.RUNG_GAP * 2.0
			if not quiet:
				WorldSounds.at_soft(get_parent(), WorldSounds.RUNG, global_position + Vector3.UP, -10.0, STEP_RANGE_WALK)
	_climb_y = global_position.y
	if pose.climb > 0.0:
		model.basis = Basis(Vector3.UP, _climb_yaw * pose.climb) * model.basis
	# They hold the model of the gun they have out (0.18.1), and none while unarmed.
	var gun := Hitbox.gun_of(flags)
	if gun > 0 and gun < AILoadouts.NET_GUNS.size():
		var held := HeldGun.show(model, AILoadouts.NET_GUNS[gun], str(gun_skins.get(AILoadouts.NET_GUNS[gun], "")))
		if held != gun_model:
			gun_model = held
			pose.swap()   # (0.40.73: they bring it up)
	if gun_parts.size() == 2 and gun_model.get_meta("gun", "") == gun_parts[0]:
		HeldGun.dress(gun_model, gun_parts[0], gun_parts[1])   # (GunViewModels.dress does nothing when they're on already)
	gun_model.visible = flags & FLAG_ARMED != 0 and _downed < 0.5 and pose.climb < 0.5 and pose.swim < 0.5
	pose.crouch = _crouch
	pose.prone = _prone
	pose.downed = _downed
	pose.dead = _down
	# Looking up and down tilts the head and the gun (0.40.81, owner; it was only the head).
	pose.pitch = pitch
	pose.gun_pitch = pitch
	pose.slope = asin(clampf(-_tilt.z.y, -1.0, 1.0))
	pose.aim = move_toward(pose.aim, 1.0 if flags & FLAG_AIM else 0.0, delta * 8.0)
	pose.sprint = move_toward(pose.sprint, 1.0 if flags & FLAG_SPRINT else 0.0, delta * 6.0)
	pose.armed = flags & FLAG_ARMED != 0 and pose.climb < 0.5
	var tuck := 0.0
	if pose.armed and _prone < 0.5 and _downed < 0.5 and _down < 0.5:
		tuck = clampf((GUN_REACH * cos(clampf(pitch, -BodyPose.GUN_TILT, BodyPose.GUN_TILT)) - _room_ahead()) / TUCK_SPAN, 0.0, 1.0)
	pose.tuck = move_toward(pose.tuck, tuck, delta * 6.0)
	pose.speed = speed if _down < 0.5 else 0.0
	pose.update(delta)
	# Hitboxes follow the pose: the same boxes as the server's (Hitbox.parts), fitted to the model kneeling, prone and
	# downed (0.23), tipped with a lean (0.13.8: a shoulder peeking round a corner is hittable).
	var parts := Hitbox.parts(hit_flags, _lean, pitch)
	var box_tilt := tilt if hit_flags & (FLAG_PRONE | FLAG_DOWNED) else Basis.IDENTITY
	var shapes: Array[CollisionShape3D] = [head_shape, body_shape, legs_shape]
	for i in shapes.size():
		var shape := shapes[i]
		if i >= parts.size():
			shape.disabled = true
			continue
		var part: Array = parts[i]
		shape.transform = Transform3D(box_tilt, Vector3.ZERO) * Transform3D(part[3], part[0])
		(shape.shape as BoxShape3D).size = part[1]
		shape.disabled = flags & FLAG_DEAD != 0


## Dead (whether or not they've finished falling), and lying still.
func is_dying() -> bool:
	return _down > 0.0


func has_fallen() -> bool:
	return _down >= 1.0 and Time.get_ticks_msec() - _fell_at > FallenBody.LIES * 1000.0


## Their kit bag (scripts/kit_bag.gd) takes the place of their body.
func clear_away() -> void:
	_cleared = true
	model.visible = false


## How far ahead the nearest wall is at gun height (0.25.19): two rays, down the middle and down the gun's side, so a
## thin pillar is seen too. GUN_REACH when nothing is that close.
## They fired: a muzzle flash of size `size` (the gun's "flash", as Gun shows ours) at their held gun's muzzle.
func flash(size: float) -> void:
	pose.kick()
	var muzzle := gun_model.get_node_or_null("Muzzle") as Node3D if is_instance_valid(gun_model) else null
	if muzzle == null:
		return
	if not is_instance_valid(_flash) or _flash.get_parent() != muzzle:
		var material := StandardMaterial3D.new()   # (the AI's flash, scav.tscn)
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.albedo_color = Color(1, 0.85, 0.35)
		var mesh := BoxMesh.new()
		mesh.material = material
		mesh.size = Vector3(0.16, 0.16, 0.02)
		_flash = MeshInstance3D.new()
		_flash.name = "Flash"
		_flash.mesh = mesh
		_flash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		muzzle.add_child(_flash)
	_flash_left = 0.045
	_flash.visible = gun_model.visible
	_flash.rotation.z = randf() * TAU
	_flash.scale = Vector3.ONE * size


## True for the instant their muzzle flash shows (spectating through their eyes draws its own).
func flashing() -> bool:
	return _flash_left > 0.0


## Hides their body and name tag from the camera looking out of their eyes (Spectator); hitboxes stay.
func hide_body(hide: bool) -> void:
	model.visible = not hide and not _cleared
	if _tag != null:
		_tag.visible = not hide


func _room_ahead() -> float:
	if not is_inside_tree():
		return GUN_REACH
	var space := get_world_3d().direct_space_state
	var forward := -model.global_basis.z.normalized()
	var height := lerpf(1.15, 0.65, _crouch)
	var room := GUN_REACH
	for x: float in [0.0, 0.15]:
		var from := model.global_transform * Vector3(x, height, 0.0)
		var query := PhysicsRayQueryParameters3D.create(from, from + forward * GUN_REACH, WALL_MASK, [get_rid()])
		var hit := space.intersect_ray(query)
		if not hit.is_empty():
			room = minf(room, from.distance_to(hit.position))
	return room
