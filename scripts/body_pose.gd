class_name BodyPose
extends RefCounted
## Poses a jointed character model (0.23, art_source/scripts/make_character.py): scavs, Raiders and other players
## stand, walk, kneel or crouch-walk, lie prone on their elbows and crawl, lie downed and dead, with both hands on the
## gun they hold. Owner (2026-10-26): crouching used to squash the whole model and prone tipped it over stiff, "like
## you're dead". Looks only, but the hitboxes are fitted to these poses (measure(); Hitbox holds the players' boxes).
##
## The owner sets the inputs (crouch, prone, ...) each frame and calls update(delta). Joints are the model's nodes:
## Hips > Spine > Neck / ArmL > ElbowL / ArmR > ElbowR, Hips > LegL > KneeL / LegR > KneeR, and Gun beside Hips.
## Angles below are degrees; a limb hangs down its joint's -Y, so +X swings a leg or arm forward and tips the chest back.

## What the hands can be doing (0.40.73): where the gun goes meanwhile ("aside": lowered across the chest on its sling, "left":
## in the left hand, "up": tipped up in front to load it) and the thing in the hand (a model in hands.glb) and which hand.
const ACTS := {"reload": ["up", "", ""], "shells": ["up", "", ""], "bandage": ["aside", "item_bandage", "R"],
	"kit": ["aside", "item_medkit", "L"], "drink": ["aside", "item_can", "R"], "pills": ["aside", "item_pills", "R"],
	"nade": ["left", "item_grenade", "R"], "windup": ["left", "item_grenade", "R"], "throw": ["left", "", ""],
	"knife": ["left", "item_knife", "R"], "vault": ["right", "", ""], "revive": ["aside", "", ""], "search": ["aside", "", ""]}
## Where the put-by gun is: from the neck joint, turned (degrees).
const STOWS := {"aside": [Vector3(0.13, -0.5, -0.36), Vector3(-62, 28, 0)], "left": [Vector3(-0.2, -0.42, -0.36), Vector3(38, 12, 0)],
	"up": [Vector3(0.14, -0.3, -0.3), Vector3(20, 14, 16)], "right": [Vector3(0.3, -0.42, -0.24), Vector3(30, 0, 0)]}
## The gun and both arms turn about the shoulder (from the neck joint) for the look up or down, at most this far (radians),
## and are held this much further out at the steepest, clear of the face and the chest. Prone: only so far down and up.
const SHOULDER := Vector3(0.15, -0.14, 0.0)
const GUN_TILT := 1.2
const TILT_OUT := 0.3
## Crouched, only this far down (the barrel would go in the ground).
const CROUCH_DOWN := 0.8
## A gun shorter than this (grip to muzzle, m) is held out in front by the difference, at most SHORT_OUT, so a pistol or SMG
## isn't lost against the armor.
const LONG_GUN := 0.6
const SHORT_OUT := 0.18
const PRONE_DOWN := -0.1
const PRONE_UP := 0.6
## Things in the hand are drawn this much bigger than life, to suit the blocky hands and be made out at a distance.
const PROP_SCALE := 1.7
## A grenade even more so, and further out of the fist: worth seeing coming.
const NADE_SCALE := 2.6

const JOINTS := ["Hips", "Spine", "Neck", "ArmL", "ElbowL", "ArmR", "ElbowR", "LegL", "KneeL", "LegR", "KneeR"]
## Shoulder to elbow, and elbow to the middle of the hand (make_character.py UPPER, FORE + half a glove).
const UPPER := 0.30
const REACH := 0.33

## Crouched (0.23): sitting back on the right heel with the left foot planted ahead, or crouch-walking low; the hips
## are this high, and the chest leans just enough to put the middle of the head box exactly at `crouch_head` (the
## hitbox, owner: "keep the old head height", "the hitboxes need to be precise"), right above the feet. The legs reach
## the ground (_legs).
const KNEEL_HIPS := 0.17
## The middle of the head and headgear, from the neck joint (the head box's middle; make_character.py HEAD_Z, HEAD).
const HEAD_MID := Vector3(0, 0.33, -0.037) * 0.85   # (make_character.py HEAD_SCALE, 0.25.22)
## Tucked (see `tuck`): the grip this far from the neck, close in front of the chest, and the muzzle raised this much
## (radians), so nothing reaches past the front of the body's collision (0.4 m).
const TUCK_GRIP := Vector3(0.15, -0.36, -0.12)
const TUCK_RAISE := 1.2
## The gun reaches this far ahead of the body's middle; a wall closer than that tucks it in.
const GUN_REACH := 0.95
## Over this much less room the gun goes from held out to fully tucked (the body itself keeps 0.4 m off walls).
const TUCK_SPAN := 0.4
## Thigh and shin (hip to knee, knee to sole).
const THIGH := 0.29
const SHIN := 0.31
## Lying bodies are centred on the origin (0.25.22, owner: turning round while prone swung the whole body round the
## feet "absolutely crazy"; now it turns about its middle). The hips sit this far behind it, the head as far ahead.
const LIE_HIPS_Z := 0.33
## On the belly, chest up a little, head up looking ahead, legs apart; centred on the origin, where the lying hitboxes
## are (Hitbox.PRONE_*, DOWNED_*).
const PRONE := {"hips_pos": Vector3(0, 0.22, LIE_HIPS_Z), "hips_rot": Vector3(-90, 0, 0),
	"Neck": Vector3(65, 0, 0), "LegL": Vector3(0, 0, -12), "LegR": Vector3(0, 0, 12)}
## Downed: flat on the belly, head turned and down, the right arm reaching ahead to drag them, the left holding the
## wound (not the prone pose: no gun, nothing raised, so a prone player never reads as a downed one).
const DOWNED := {"hips_pos": Vector3(0, 0.22, LIE_HIPS_Z), "hips_rot": Vector3(-90, 0, 0), "Spine": Vector3(0, 0, 4),
	"Neck": Vector3(12, 35, 0), "ArmR": Vector3(165, 0, 18), "ElbowR": Vector3(-25, 0, 0),
	"ArmL": Vector3(60, 0, -10), "ElbowL": Vector3(-100, 0, 0), "LegL": Vector3(0, -50, -18), "KneeL": Vector3(-35, 0, 0),
	"LegR": Vector3(0, 0, 10)}
## Dead, fallen backward: on the back, arms flung out, head to one side (head toward +Z, like before).
const DEAD := {"hips_pos": Vector3(0, 0.22, 0.62), "hips_rot": Vector3(90, 0, 0), "Neck": Vector3(0, 40, 0),
	"ArmL": Vector3(10, 0, -75), "ElbowL": Vector3(-30, 0, 0), "ArmR": Vector3(-20, 0, 80), "ElbowR": Vector3(-15, 0, 0),
	"LegL": Vector3(0, 0, -14), "KneeL": Vector3(-10, 0, 0), "LegR": Vector3(0, 0, 8)}
## Dead after lying down (prone or downed): stays face down, limp (going on its back from there would swing it up
## through standing).
const DEAD_FACE_DOWN := {"hips_pos": Vector3(0, 0.22, LIE_HIPS_Z), "hips_rot": Vector3(-90, 0, 0), "Neck": Vector3(-5, 50, 0),
	"ArmR": Vector3(150, 0, 30), "ElbowR": Vector3(-20, 0, 0), "ArmL": Vector3(20, 0, -40), "LegL": Vector3(0, 0, -10),
	"LegR": Vector3(0, 0, 14), "KneeR": Vector3(-20, 0, 0)}

## Inputs, 0..1 unless said (the owner eases them in).
var crouch := 0.0
var prone := 0.0
var downed := 0.0
var dead := 0.0
## Looking up (+) or down (-), radians: nods the head.
var pitch := 0.0
## Where the gun points up (+) or down (-), radians (0.40.81, owner: other players' guns tilt with where they look), and how
## steep the ground they lie on is (the body lies along it; the gun shouldn't add it twice).
var gun_pitch := 0.0
var slope := 0.0
var aim := 0.0
var sprint := 0.0
## 0..1: a wall right in front, so the gun is pulled in and raised to the chest instead of poking through it (0.25.19,
## owner: other players saw a body's arms and gun stick through a pillar). Looks only: shots come from the eyes.
var tuck := 0.0
## 0..1: on a ladder (0.32.1; the body is turned to face it), and how far along the climb (radians: a pull per PI).
var climb := 0.0
var climb_phase := 0.0
## Holding a gun (shown and in both hands); else the arms hang and swing.
var armed := true
## Ground speed, m/s (drives the walk and crawl).
var speed := 0.0
## How fast they're turning, radians/s: turning on the spot shuffles the feet (or the knees, lying down).
var turn := 0.0
## Your own shadow (OwnShadow): your camera's step phase (one step per PI), so its feet land with the steps you see and hear.
## NAN (everyone else): the legs keep their own time.
var walk_phase := NAN
## Which way they're moving, in the body's own frame: x to the right, y ahead (0.40.73: the legs step that way instead of
## always running forward). Any length.
var move := Vector2(0, 1)
## 0..1: off the ground, going over something, afloat (0.40.73).
var air := 0.0
var vault := 0.0
var swim := 0.0
## What the hands are doing (0.40.73): "" or a key of ACTS, and how far through it is (0..1).
var act := ""
var act_t := 0.0
## -1..1: an AI's bash, wound up (-1) or landing (1).
var thrust := 0.0
## How high the middle of the head is when crouched (players: Hitbox; a kneeling scav keeps its old 1.03 m).
var crouch_head := Hitbox.CROUCH_HEAD

var model: Node3D
var _joints := {}
var _rest := {}
var _walk := 0.0
var _last_phase := 0.0
var _move := 0.0
var _dead_face_down := false
var _was_dead := false
## Smoothed speed and turn (network positions arrive in steps), and a clock for breathing.
var _speed := 0.0
var _turn := 0.0
var _time := 0.0
var _frame := 0.0
## The hit flinch (0.25.22): a spring knocked by flinch(), x = pushed back, y = pushed to the right.
var _flinch := Vector2.ZERO
var _flinch_vel := Vector2.ZERO
## Which way the last hit pushed them (as _flinch) and when (_time): a shot from behind drops them on their face.
var _pushed := Vector2.ZERO
var _pushed_at := -10.0
## Where the hips point relative to the chest (radians, + right), whether they're stepping backward, and the way the legs
## swing in the hips' frame (x right, y ahead).
var _hip_yaw := 0.0
var _backing := false
var _swing_dir := Vector2(0, 1)
## The landing (1 = just touched down), the gun's kick and a gun just brought up (1 = just now), seconds since the last
## shot, and how far the gun is lowered at ease.
var _was_air := false
var _vault_time := 0.0
var _land := 0.0
var _kick := 0.0
var _swap := 0.0
var _since_kick := 99.0
var _ease := 0.0
## The action being eased in or out, by how much, where its hands and the put-by gun are now (smoothed), and the thing held.
var _doing := ""
var _act_w := 0.0
var _hands := {}
var _stowed_at := Vector3.ZERO
var _stowed_turn := Quaternion.IDENTITY
var _prop: MeshInstance3D
var _mag_rest := Vector3.INF


func _init(model_node: Node3D) -> void:
	model = model_node
	for name: String in JOINTS:
		var joint := model.find_child(name, true, false) as Node3D
		if joint != null:
			_joints[name] = joint
			_rest[name] = joint.position
	# A scav's backpack rides on its back (it was placed on the model when the model didn't bend).
	var pack := model.get_node_or_null("Backpack") as Node3D
	if pack != null and _joints.has("Spine"):
		pack.reparent(_joints["Spine"])


## Whether this model has the joints (older models don't: nothing to pose).
func ok() -> bool:
	return _joints.size() == JOINTS.size()


func joint(name: String) -> Node3D:
	return _joints.get(name)


func update(delta: float) -> void:
	if not ok():
		return
	if dead > 0.0 and not _was_dead:
		_dead_face_down = prone + downed > 0.5 or (_pushed.x < -0.5 and _time - _pushed_at < 1.5)
		_start_fall()
	_was_dead = dead > 0.0
	_time += delta
	_frame = delta
	_speed = speed if delta <= 0.0 else move_toward(_speed, speed, delta * 14.0)
	_turn = turn if delta <= 0.0 else move_toward(_turn, turn, delta * 12.0)
	_flinch_spring(delta)
	_move = move_toward(_move, clampf(_speed / 1.2, 0.0, 1.0), delta * 4.0)
	var lying := clampf(prone + downed, 0.0, 1.0)
	var alive := 1.0 - dead
	# Turning on the spot steps the feet round too (not while walking: the walk covers it).
	var pace := maxf(_speed, absf(_turn) * 0.45 * (1.0 - downed))
	_steps(delta, lying)
	var backing := -1.0 if _backing else 1.0
	# Steps per metre (0.40.73): matched to how far the legs swing, so the feet don't skate. Short quick steps crouched.
	var per_metre := lerpf(lerpf(3.6, 2.8, clampf((_speed - 1.5) / 2.0, 0.0, 1.0)), 2.2, sprint)
	per_metre = lerpf(per_metre, 4.2, crouch)
	if is_nan(walk_phase) or _speed < 0.5 or lying > 0.5:
		_walk += delta * pace * lerpf(per_metre, 4.0, lying) * lerpf(backing, 1.0, lying)
	else:
		_walk += (walk_phase - _last_phase) * backing
		_walk += wrapf(walk_phase * backing - _walk, -PI, PI) * (1.0 - exp(-delta * 8.0))
	_last_phase = walk_phase
	_timers(delta)
	var pose := {}
	var low := crouch * (1.0 - lying)
	pose = _mix(pose, _crouched(), low)
	pose = _mix(pose, PRONE, prone)
	pose = _mix(pose, DOWNED, downed)
	pose = _mix(pose, DEAD_FACE_DOWN if _dead_face_down else DEAD, dead * dead)   # (tipping over, faster and faster)
	# The foot on the ground goes back at an even pace, as the ground does (a plain sine slides).
	var stride := asin(0.92 * sin(_walk)) / asin(0.92)
	var push := cos(_walk)
	var up := 1.0 - lying
	var grounded := 1.0 - maxf(maxf(air, vault), swim)
	# Walking and running (0.25.22, owner: "super static", "stiff"): the legs swing further and the knees lift higher
	# the faster they go, the hips dip as the legs spread (so the feet stay on the ground) and sway over the leg
	# they're on, the hips and shoulders twist against each other, and sprinting leans the body into it.
	var walk := minf(pace / 2.0, 1.0) * up * alive * grounded
	var run := sprint * (1.0 - crouch) * (1.0 - tuck) * walk
	var swing := stride * lerpf(lerpf(32.0, 42.0, clampf((_speed - 1.5) / 2.0, 0.0, 1.0)), 56.0, run) * walk
	var knee := lerpf(48.0, 88.0, run) * walk
	# (0.40.73, owner: strafing and backing up looked like running forward: the legs swing the way they're going, the hips
	# turned part of the way there while the chest keeps facing the aim)
	_add(pose, "LegL", Vector3(swing * _swing_dir.y, 0, swing * _swing_dir.x))
	_add(pose, "LegR", Vector3(-swing * _swing_dir.y, 0, -swing * _swing_dir.x))
	# (0.40.73: the knee bends on the leg coming through, off the ground; it used to bend on the one standing)
	_add(pose, "KneeL", Vector3(-maxf(push, 0.0) * knee, 0, 0))
	_add(pose, "KneeR", Vector3(-maxf(-push, 0.0) * knee, 0, 0))
	_add(pose, "LegL", Vector3(maxf(push, 0.0) * knee * 0.3, 0, 0))
	_add(pose, "LegR", Vector3(maxf(-push, 0.0) * knee * 0.3, 0, 0))
	var hip_turn := rad_to_deg(_hip_yaw) * walk * (1.0 - 0.6 * low)
	_add(pose, "hips_rot", Vector3(0, -hip_turn, 0))
	_add(pose, "Spine", Vector3(0, hip_turn, 0))
	var standing := walk * (1.0 - crouch)
	var dip := (1.0 - cos(deg_to_rad(swing))) * lerpf(0.5, 0.25, run) * standing
	_shift(pose, Vector3(stride * 0.03 * standing, -dip + absf(push) * 0.02 * run, 0))
	_add(pose, "hips_rot", Vector3(0, -stride * 7.0 * walk * backing, 0))
	_add(pose, "Spine", Vector3(-14.0 * run - 3.0 * walk * (1.0 - run) * backing, stride * 11.0 * walk * backing, 0))
	_add(pose, "Neck", Vector3(14.0 * run, -stride * 4.0 * walk * backing, 0))
	if low > 0.0:
		_shift(pose, Vector3(0, -absf(push) * 0.03 * walk * low, 0))
	# Standing still: breathing, a slow rise and fall of the chest.
	var still := (1.0 - walk) * up * alive
	_add(pose, "Spine", Vector3(sin(_time * 1.8) * 1.5 * still, 0, sin(_time * 0.6) * 1.0 * still))
	_off_ground(pose, up * alive)
	# Crawling: each knee in turn draws up along the ground (the leg rolls out so the knee bends sideways, not up),
	# the hips wiggle and the shoulders roll with it; downed, the reaching arm pulls.
	var crawl := minf(pace / 0.6, 1.0) * lying * alive
	var left := maxf(stride, 0.0) * crawl
	var right := maxf(-stride, 0.0) * crawl
	_add(pose, "LegL", Vector3(0, -60.0 * left, -25.0 * left))
	_add(pose, "KneeL", Vector3(-55.0 * left, 0, 0))
	_add(pose, "LegR", Vector3(0, 60.0 * right, 25.0 * right))
	_add(pose, "KneeR", Vector3(-55.0 * right, 0, 0))
	_add(pose, "hips_rot", Vector3(0, stride * 6.0 * crawl, 0))
	_add(pose, "Spine", Vector3(0, -stride * 8.0 * crawl, -stride * 5.0 * crawl))
	_add(pose, "ArmR", Vector3(stride * 15.0 * crawl * downed, 0, 0))
	_add(pose, "ElbowR", Vector3(-maxf(stride, 0.0) * 40.0 * crawl * downed, 0, 0))
	# Looking up and down nods the head (less when lying: the head is already up; not downed). Hitbox.parts nods the
	# head box the same way.
	_add(pose, "Neck", Vector3(rad_to_deg(Hitbox.nod(pitch, prone)) * (1.0 - downed) * alive, 0, 0))
	# Hit: the chest and head snap away from the shot and spring back (less lying down).
	var jolt := _flinch * alive * lerpf(1.0, 0.45, lying)
	_add(pose, "Spine", Vector3(22.0 * jolt.x, 0, -16.0 * jolt.y))
	_add(pose, "Neck", Vector3(12.0 * jolt.x, 0, -8.0 * jolt.y))
	_shift(pose, Vector3(0.04 * jolt.y, 0, 0.05 * jolt.x) * up)
	_act_body(pose)
	var with_gun := armed and downed < 0.5 and dead <= 0.0 and swim < 0.5
	if not with_gun:
		# Arms hang and swing against the legs (pumping when running).
		var arm := lerpf(0.6, 1.1, run)
		_add(pose, "ArmL", Vector3(-swing * arm, 0, -6.0 * up))
		_add(pose, "ArmR", Vector3(swing * arm, 0, 6.0 * up))
		_add(pose, "ElbowL", Vector3(-25.0 * run, 0, 0))
		_add(pose, "ElbowR", Vector3(-25.0 * run, 0, 0))
	if climb > 0.0:
		# Climbing: one knee up on a rung while the other leg pushes, in turn, the body close in to the ladder.
		var c := sin(climb_phase)
		var w := climb * alive
		_add(pose, "LegL", Vector3((45.0 + 25.0 * c) * w, 0, 0))
		_add(pose, "KneeL", Vector3(-(45.0 + 25.0 * c) * w, 0, 0))
		_add(pose, "LegR", Vector3((45.0 - 25.0 * c) * w, 0, 0))
		_add(pose, "KneeR", Vector3(-(45.0 - 25.0 * c) * w, 0, 0))
		_shift(pose, Vector3(0, -0.12 * w, 0))
	_apply(pose)
	if climb > 0.01:
		_climb_arms()
	if swim > 0.01:
		_swim_arms()
	if low > 0.01:
		_legs(low, stride * walk)
	_ground_feet()
	var gun := model.get_node_or_null("Gun") as Node3D
	if dead > 0.0 and _fall != "":
		_fall_down(gun)
	var hands := {}
	if gun != null and with_gun:
		hands = _hold(gun, lying, crawl * stride, stride * walk)
	if _act_w > 0.0 and downed < 0.5 and dead < 0.5:
		_act_hands(gun if with_gun else null, hands)
	else:
		_hands.clear()
	_show_prop()


# --- Falling down dead (0.40.94, owner: players fell "stiff like a plank"; art_source/scripts/make_falls.py) ---

const FALL_CLIPS := "res://assets/models/characters/falls.glb"
## The falls one after the other in its one animation, and how many frames each has (as in the script).
const FALLS: Array[String] = ["back", "front", "side"]
const FALL_STEPS := 46
const FALL_FPS := 30.0
static var _falls: Animation
static var _fall_tracks := {}
## Which fall this is ("" for one who was lying down), and where every joint and the gun were as it began.
var _fall := ""
var _fall_from := {}
var _gun_at := Vector3.ZERO
var _gun_turn := Quaternion.IDENTITY


static func _load_falls() -> void:
	if _falls != null:
		return
	var scene := (load(FALL_CLIPS) as PackedScene).instantiate()
	var player := scene.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	_falls = player.get_animation(player.get_animation_list()[0])
	for i in _falls.get_track_count():
		var name := String(_falls.track_get_path(i)).get_file()
		if _falls.track_get_type(i) == Animation.TYPE_ROTATION_3D:
			_fall_tracks[name] = i
		elif name == "Hips" and _falls.track_get_type(i) == Animation.TYPE_POSITION_3D:
			_fall_tracks["at"] = i
	scene.free()


## Picks the fall by where the last shot came from: behind, onto the face; in front, onto the back or folding up sideways.
func _start_fall() -> void:
	_fall = ""
	if prone + downed > 0.5 or swim > 0.5:
		return
	_load_falls()
	_fall = "front" if _dead_face_down else "side" if absf(_pushed.y) > 0.6 or int(_time * 7.0) % 3 == 0 else "back"
	_fall_from.clear()
	for name: String in JOINTS:
		_fall_from[name] = (_joints[name] as Node3D).quaternion
	_fall_from["at"] = (_joints["Hips"] as Node3D).position
	var gun := model.get_node_or_null("Gun") as Node3D
	if gun != null:
		_gun_at = gun.position
		_gun_turn = gun.quaternion


## `dead` through the fall, eased over from how they stood; the gun slips out of their hands and lands beside them.
func _fall_down(gun: Node3D) -> void:
	var at := (FALLS.find(_fall) * FALL_STEPS + clampf(dead, 0.0, 1.0) * (FALL_STEPS - 1)) / FALL_FPS
	var over := smoothstep(0.0, 0.3, dead)
	for name: String in JOINTS:
		var node := _joints[name] as Node3D
		if name != "Hips":
			node.position = _rest[name]
		node.quaternion = (_fall_from[name] as Quaternion).slerp(_falls.rotation_track_interpolate(_fall_tracks[name], at), over)
	(_joints["Hips"] as Node3D).position = (_fall_from["at"] as Vector3).lerp(_falls.position_track_interpolate(_fall_tracks["at"], at), over)
	if gun == null:
		return
	var drop := clampf((dead - 0.06) / 0.4, 0.0, 1.0)
	var flat := Transform3D(Basis.from_euler(Vector3(0.0, 0.7, PI * 0.5)), Vector3(0.42, 0.04, -0.62))
	var place := Transform3D(Basis(_gun_turn), _gun_at).interpolate_with(flat, drop)
	place.origin.y = lerpf(_gun_at.y, 0.04, drop * drop) + 0.05 * sin(PI * clampf((dead - 0.46) / 0.14, 0.0, 1.0))
	gun.transform = place


## Both hands up on the rungs ahead, one above the other, swapping with each pull (the model faces the ladder).
func _climb_arms() -> void:
	var c := sin(climb_phase)
	var frame := model.global_basis.orthonormalized()
	var ahead := frame * Vector3(0, 0, -0.5)
	var at := model.global_position
	var side := frame.x
	var down := -frame.y
	for s: String in ["L", "R"]:
		var x := -0.17 if s == "L" else 0.17
		var y := 1.55 + (0.22 if s == "L" else -0.22) * c
		var hand := at + ahead + side * x + frame.y * y
		var shoulder := (_joints["Arm" + s] as Node3D).global_position
		var reach := shoulder.lerp(hand, climb)
		_reach(s, reach, down + side * signf(x) * 0.6)


## A shot hit them (looks only): `from_dir` is the way the bullet travelled, in the model's frame (the model faces -Z).
func flinch(from_dir: Vector3) -> void:
	var push := Vector2(from_dir.z, from_dir.x)
	if push.length_squared() < 0.01:
		push = Vector2(1.0, randf_range(-0.6, 0.6))
	_flinch_vel += push.normalized() * 18.0
	_pushed = push.normalized()
	_pushed_at = _time


## They fired (0.40.73): the gun jumps back into the shoulder and up.
func kick() -> void:
	_kick = 1.0
	_since_kick = 0.0


## They took out another gun (0.40.73): it comes up from below.
func swap() -> void:
	_swap = 1.0


## Which way the legs step for the way they're moving (0.40.73): the hips turn up to 50 degrees toward it, the legs swing
## sideways for the rest, and going backward the steps run in reverse.
func _steps(delta: float, lying: float) -> void:
	var a := 0.0
	if _speed > 0.3 and move.length_squared() > 0.0001:
		a = atan2(move.x, move.y)
		if _backing and absf(a) < deg_to_rad(80.0):
			_backing = false
		elif not _backing and absf(a) > deg_to_rad(100.0):
			_backing = true
		if _backing:
			a = wrapf(a - PI, -PI, PI)
	else:
		_backing = false
	if lying > 0.5:
		a = 0.0
	var most := deg_to_rad(50.0)
	_hip_yaw = move_toward(_hip_yaw, clampf(a, -most, most), delta * 7.0)
	var rest := a - clampf(a, -most, most)
	_swing_dir = _swing_dir.move_toward(Vector2(sin(rest), cos(rest)), delta * 8.0)


func _timers(delta: float) -> void:
	var is_air := air > 0.5
	if _was_air and not is_air:
		_land = 1.0
	_was_air = is_air
	_land = move_toward(_land, 0.0, delta * 3.5)
	_kick = _kick * exp(-delta * 14.0)
	_swap = move_toward(_swap, 0.0, delta * 3.0)
	_since_kick += delta
	# At ease the gun points a little down; it's level when they aim, have just fired, or lie prone (0.40.73).
	_ease = move_toward(_ease, 1.0 if aim < 0.1 and _since_kick > 1.5 else 0.0, delta * (2.0 if _since_kick > 1.5 else 10.0))
	if act != "" and act != _doing:
		_doing = act
	_act_w = move_toward(_act_w, 1.0 if act != "" else 0.0, delta * 7.0)
	if _act_w <= 0.0:
		_doing = ""


## Jumping, falling, landing, going over something and swimming (0.40.73).
func _off_ground(pose: Dictionary, w: float) -> void:
	var a := air * w * (1.0 - vault) * (1.0 - swim)
	if a > 0.0:
		_add(pose, "LegL", Vector3(58, 0, -4) * a)
		_add(pose, "KneeL", Vector3(-84, 0, 0) * a)
		_add(pose, "LegR", Vector3(-14, 0, 5) * a)
		_add(pose, "KneeR", Vector3(-46, 0, 0) * a)
		_add(pose, "Spine", Vector3(-6, 0, 0) * a)
	if _land > 0.0:
		# The knees take the landing: both bend and the hips sink as far, so the feet stay put.
		var bend := 36.0 * sin(PI * _land * _land) * w * (1.0 - crouch)
		_add(pose, "LegL", Vector3(bend, 0, 0))
		_add(pose, "LegR", Vector3(bend, 0, 0))
		_add(pose, "KneeL", Vector3(-bend * 2.0, 0, 0))
		_add(pose, "KneeR", Vector3(-bend * 2.0, 0, 0))
		_add(pose, "Spine", Vector3(-bend * 0.35, 0, 0))
		_add(pose, "Neck", Vector3(bend * 0.25, 0, 0))
		_shift(pose, Vector3(0, -(THIGH + SHIN) * (1.0 - cos(deg_to_rad(bend))), 0))
	var v := vault * w
	_vault_time = _vault_time + _frame if vault > 0.05 else 0.0
	if v > 0.0:
		# (0.40.94) One hand down on it, the body tips over that arm and the legs swing through together to the other side,
		# then reach for the ground.
		var through := smoothstep(0.05, 0.4, _vault_time)
		_add(pose, "hips_rot", Vector3(8.0 - 14.0 * through, 0, 26) * v)
		_add(pose, "LegL", Vector3(lerpf(30.0, 84.0, through), 0, lerpf(6.0, 24.0, through)) * v)
		_add(pose, "KneeL", Vector3(lerpf(-96.0, -54.0, through), 0, 0) * v)
		_add(pose, "LegR", Vector3(lerpf(-24.0, 70.0, through), 0, lerpf(8.0, 30.0, through)) * v)
		_add(pose, "KneeR", Vector3(lerpf(-70.0, -34.0, through), 0, 0) * v)
		_add(pose, "Spine", Vector3(-20, 8, -14) * v)
		_add(pose, "Neck", Vector3(12, -6, -10) * v)
	var s := swim * w
	if s > 0.0:
		var kick_by := 16.0 * sin(_time * 6.0)
		_add(pose, "LegL", Vector3(kick_by - 14.0, 0, -5) * s)
		_add(pose, "LegR", Vector3(-kick_by - 14.0, 0, 5) * s)
		_add(pose, "KneeL", Vector3(-24.0 - kick_by, 0, 0) * s)
		_add(pose, "KneeR", Vector3(-24.0 + kick_by, 0, 0) * s)
		_add(pose, "Spine", Vector3(-10, 0, 3.0 * sin(_time * 3.0)) * s)
		_add(pose, "Neck", Vector3(10, 0, 0) * s)


## Treading water: the arms sweep out and back in front of the chest.
func _swim_arms() -> void:
	var c := sin(_time * 3.0)
	for side: String in ["L", "R"]:
		var x := -1.0 if side == "L" else 1.0
		var hand := _neck() + Vector3(x * (0.4 + 0.2 * c), -0.16 - 0.05 * cos(_time * 3.0), -0.42 + 0.1 * c)
		var hanging := (_joints["Elbow" + side] as Node3D).global_transform * Vector3(0, -REACH, 0)
		_reach(side, hanging.lerp(model.global_transform * hand, swim), model.global_basis * Vector3(x, -0.6, 0.3))


## How the body moves with what the hands do (0.40.73).
func _act_body(pose: Dictionary) -> void:
	var w := _act_w * (1.0 - dead) * (1.0 - downed)
	if w <= 0.0:
		return
	var stand := 1.0 - prone
	match _doing:
		"drink", "pills":
			_add(pose, "Neck", Vector3(16.0 * _at_mouth() * w * stand, 0, 0))
		"bandage", "kit", "reload", "shells":
			_add(pose, "Neck", Vector3(-14, 8 if _doing == "bandage" else 0, 0) * w * stand)
		"search":
			_add(pose, "Spine", Vector3(-16, 0, 0) * w * stand)
			_add(pose, "Neck", Vector3(-8, 0, 0) * w * stand)
		"revive":
			# (0.40.94) Bent over them, a foot forward and both knees giving with each push. No lower than this standing: the
			# head and chest stay in their hitboxes. Crouched they kneel, as always.
			var push := 0.5 + 0.5 * sin(_time * 8.0)
			var up := w * stand * (1.0 - crouch)
			_add(pose, "Spine", Vector3(-24.0 - 5.0 * push, 0, 0) * w * stand)
			_add(pose, "Neck", Vector3(-6, 0, 0) * w * stand)
			_add(pose, "LegL", Vector3(34.0 + 4.0 * push, 0, -4) * up)
			_add(pose, "KneeL", Vector3(-46.0 - 8.0 * push, 0, 0) * up)
			_add(pose, "LegR", Vector3(-10.0 + 4.0 * push, 0, 5) * up)
			_add(pose, "KneeR", Vector3(-34.0 - 8.0 * push, 0, 0) * up)
			_shift(pose, Vector3(0, -0.055 - 0.02 * push, 0.06) * up)
		"windup":
			_add(pose, "Spine", Vector3(7, -16, 0) * w * stand)
		"throw":
			var follow := sin(PI * clampf(act_t, 0.0, 1.0))
			_add(pose, "Spine", Vector3(-12.0 * follow, 18.0 * follow, 0) * w * stand)
		"knife":
			var cut := _track([[0.0, Vector3(0, -14, 0)], [0.25, Vector3(0, -14, 0)], [0.5, Vector3(-8, 20, 0)], [1.0, Vector3.ZERO]], act_t)
			_add(pose, "Spine", cut * w * stand)


## How much the hand is at the mouth, drinking or taking pills.
func _at_mouth() -> float:
	if _doing == "pills":
		return maxf(sin(act_t * TAU * 1.5), 0.0)
	return smoothstep(0.1, 0.3, act_t) * (1.0 - smoothstep(0.8, 0.95, act_t))


## Where the hands go for the action, in the model's frame: {"R": ..., "L": ...} (a side left out stays on the gun).
func _act_targets(gun: Node3D) -> Dictionary:
	var n := _neck()
	var to_model := model.global_transform.affine_inverse()
	match _doing:
		"reload", "shells":
			if gun == null:
				return {}
			var mag := gun.get_node_or_null("Art/Mag") as Node3D
			var well := Vector3(0, -0.06, -0.16)
			if mag != null and _doing == "reload":
				well = gun.global_transform.affine_inverse() * (mag.get_parent() as Node3D).to_global(_mag_rest if _mag_rest != Vector3.INF else mag.position) + Vector3(0, -0.08, 0)
			var at := to_model * (gun.global_transform * well)
			var belt := n + Vector3(-0.24, -0.66, -0.27)
			if _doing == "shells":
				return {"L": _track([[0.0, at], [0.45, belt], [0.85, at], [1.0, at]], act_t)}
			var bolt := to_model * (gun.global_transform * Vector3(-0.05, 0.1, -0.05))
			return {"L": _track([[0.0, at], [0.14, at], [0.36, belt], [0.42, belt], [0.62, at], [0.7, at], [0.82, bolt],
				[0.9, bolt + Vector3(0, 0, 0.08)], [1.0, at]], act_t)}
		"bandage":
			var wrap := _time * 7.0
			return {"L": n + Vector3(0.06, -0.36, -0.44), "R": n + Vector3(0.0, -0.32 + 0.12 * sin(wrap), -0.42 + 0.12 * cos(wrap))}
		"kit":
			var take := 0.5 + 0.5 * sin(_time * 4.0)
			return {"L": n + Vector3(-0.1, -0.46, -0.42), "R": (n + Vector3(0.0, -0.36, -0.42)).lerp(n + Vector3(0.24, -0.6, -0.28), take)}
		"drink", "pills":
			return {"R": (n + Vector3(0.22, -0.34, -0.36)).lerp(n + Vector3(0.05, 0.06, -0.36), _at_mouth())}
		"nade":
			return {"R": n + Vector3(0.24, -0.16, -0.34)}
		"windup":
			return {"R": n + Vector3(0.42, 0.24, 0.2)}
		"throw":
			return {"R": _track([[0.0, n + Vector3(0.4, 0.3, 0.05)], [0.35, n + Vector3(0.22, 0.2, -0.45)],
				[0.8, n + Vector3(0.02, -0.25, -0.5)], [1.0, n + Vector3(0.1, -0.3, -0.4)]], act_t)}
		"knife":
			return {"R": _track([[0.0, n + Vector3(0.44, 0.02, -0.12)], [0.2, n + Vector3(0.46, 0.06, -0.18)],
				[0.45, n + Vector3(0.0, -0.06, -0.58)], [0.65, n + Vector3(-0.14, -0.18, -0.46)], [1.0, n + Vector3(0.2, -0.3, -0.36)]], act_t)}
		"vault":
			return {"L": n + Vector3(-0.42, -0.68, -0.22)}
		"revive":
			# (0.40.94: arms straight down, one hand on the other, pressing)
			var press := 0.07 * sin(_time * 8.0)
			return {"L": n + Vector3(-0.03, -0.72 - press, -0.3), "R": n + Vector3(0.05, -0.66 - press, -0.32)}
		"search":
			var dig := sin(_time * 5.0)
			return {"L": n + Vector3(-0.16, -0.42 + 0.07 * dig, -0.5), "R": n + Vector3(0.16, -0.42 - 0.07 * dig, -0.5)}
	return {}


## Both arms for the action: from where the gun has them (`held`: side -> world position) to where it wants them.
func _act_hands(gun: Node3D, held: Dictionary) -> void:
	var targets := _act_targets(gun)
	var x := model.global_basis.x
	var below := -model.global_basis.y
	var step := 1.0 - exp(-_frame * 16.0)
	for side: String in ["R", "L"]:
		if not targets.has(side):
			_hands.erase(side)
			continue
		var want: Vector3 = targets[side]
		# (smoothed, so going from one thing to the next doesn't jump)
		_hands[side] = want if not _hands.has(side) else (_hands[side] as Vector3).lerp(want, step)
		var from: Vector3 = held.get(side, (_joints["Elbow" + side] as Node3D).global_transform * Vector3(0, -REACH, 0))
		_reach(side, from.lerp(model.global_transform * (_hands[side] as Vector3), smoothstep(0.0, 1.0, _act_w)),
			x * (0.8 if side == "R" else -0.8) + below)
	_move_mag(gun)


## The magazine leaves the gun with the left hand and comes back with it (looks only).
func _move_mag(gun: Node3D) -> void:
	var mag := gun.get_node_or_null("Art/Mag") as Node3D if gun != null else null
	if mag == null:
		_mag_rest = Vector3.INF
		return
	if _doing != "reload" or act_t < 0.16 or act_t > 0.6 or act == "":
		_put_mag_back(mag)
		return
	if _mag_rest == Vector3.INF:
		_mag_rest = mag.position
		mag.set_meta(&"rest", _mag_rest)
	var hand := (_joints["ElbowL"] as Node3D).global_transform * Vector3(0, -REACH, 0)
	mag.global_position = hand + gun.global_basis.y * 0.08
	mag.visible = act_t < 0.34 or act_t > 0.42   # (the old one goes away, a full one comes out)


func _put_mag_back(mag: Node3D) -> void:
	if mag.has_meta(&"rest"):
		mag.position = mag.get_meta(&"rest")
		mag.remove_meta(&"rest")
		mag.visible = true
	_mag_rest = Vector3.INF


## The thing in the hand (a model in hands.glb), or none. Not drawn on the server.
func _show_prop() -> void:
	var spec: Array = ACTS.get(_doing, ["", "", ""])
	var wanted: String = spec[1] if _act_w > 0.35 and downed < 0.5 and dead < 0.5 else ""
	if wanted == "" or DisplayServer.get_name() == "headless":
		if _prop != null and is_instance_valid(_prop):
			_prop.visible = false
		return
	if _prop == null or not is_instance_valid(_prop):
		_prop = MeshInstance3D.new()
		_prop.name = "HandProp"
		model.add_child(_prop)
	if _prop.get_meta(&"shows", "") != wanted:
		_prop.mesh = _prop_mesh(wanted)
		_prop.set_meta(&"shows", wanted)
	_prop.visible = true
	var hand := in_model(_joints["Elbow" + String(spec[2])]) * Vector3(0, -REACH - (0.12 if wanted == "item_grenade" else 0.03), 0)
	var turn := Vector3.ZERO
	match _doing:
		"drink", "pills":
			turn.x = deg_to_rad(70.0) * _at_mouth()
		"knife":
			turn = Vector3(deg_to_rad(-75), deg_to_rad(20), 0)
	_prop.transform = Transform3D(Basis.from_euler(turn).scaled(Vector3.ONE * (NADE_SCALE if wanted == "item_grenade" else PROP_SCALE)), hand)


static var _prop_meshes := {}

static func _prop_mesh(name: String) -> Mesh:
	if not _prop_meshes.has(name):
		var root := (load("res://assets/models/hands/hands.glb") as PackedScene).instantiate()
		PixelModel.make_crisp(root)
		var node := root.find_child(name, true, false) as MeshInstance3D
		_prop_meshes[name] = node.mesh if node != null else null
		root.free()
	return _prop_meshes[name]


## The neck joint in the model's frame: what the hands and the gun are placed from.
func _neck() -> Vector3:
	return in_model(_joints["Neck"]).origin


## The value at `t` along keys [[t, Vector3], ...], eased between them.
static func _track(keys: Array, t: float) -> Vector3:
	for i in range(1, keys.size()):
		if t <= keys[i][0]:
			var from: float = keys[i - 1][0]
			return (keys[i - 1][1] as Vector3).lerp(keys[i][1], smoothstep(0.0, 1.0, (t - from) / maxf(float(keys[i][0]) - from, 0.001)))
	return keys[-1][1]


func _flinch_spring(delta: float) -> void:
	if delta <= 0.0 or (_flinch == Vector2.ZERO and _flinch_vel == Vector2.ZERO):
		return
	var step := minf(delta, 1.0 / 30.0)
	_flinch_vel += (-320.0 * _flinch - 24.0 * _flinch_vel) * step
	_flinch += _flinch_vel * step
	if _flinch.length() < 0.002 and _flinch_vel.length() < 0.02:
		_flinch = Vector2.ZERO
		_flinch_vel = Vector2.ZERO


## Feet never go through the ground (0.25.22, owner: going prone the legs vanished, then popped back): a leg whose
## sole would be under the floor bends at the knee to keep it on top, as when someone drops to their knees.
func _ground_feet() -> void:
	if not model.is_inside_tree():   # (the server and tools measure unparented: nothing to stand on there)
		return
	var to_model := model.global_transform.affine_inverse()
	for side: String in ["L", "R"]:
		var leg := _joints["Leg" + side] as Node3D
		var knee := _joints["Knee" + side] as Node3D
		var sole := to_model * (knee.global_transform * Vector3(0, -SHIN, 0))
		if sole.y >= -0.01:
			continue
		sole.y = 0.0
		_two_bone(leg, knee, THIGH, SHIN, model.global_transform * sole, model.global_basis * Vector3(0, -0.3, -1.0),
			leg.global_position)


## The crouched pose's hips and lean (see KNEEL_HIPS): the chest leans by the angle that brings the head down to
## crouch_head, the neck leans back as far so the head stays upright, the hips sit back so the head is over the feet.
func _crouched() -> Dictionary:
	var waist: Vector3 = _rest["Spine"]
	var chest: float = (_rest["Neck"] as Vector3).y
	var lean := acos(clampf((crouch_head - HEAD_MID.y - waist.y - KNEEL_HIPS) / chest, -1.0, 1.0))
	return {"hips_pos": Vector3(0, KNEEL_HIPS, chest * sin(lean)), "Spine": Vector3(-rad_to_deg(lean), 0, 0),
		"Neck": Vector3(rad_to_deg(lean), 0, 0)}


## Crouched legs reach the ground: still, the right knee down with that foot under the seat and the left foot planted
## ahead; moving, both feet step under the hips. Eased from standing feet by `amount`.
func _legs(amount: float, step: float) -> void:
	var hips := _joints["Hips"] as Node3D
	var at := hips.position
	for side: String in ["L", "R"]:
		var leg := _joints["Leg" + side] as Node3D
		var x: float = (_rest["Leg" + side] as Vector3).x
		var stand := Vector3(x, at.y - THIGH - SHIN, at.z)
		var kneel := Vector3(x, 0.0, at.z - 0.38) if side == "L" else Vector3(x, 0.05, at.z + 0.05)
		var s := step if side == "L" else -step
		var way := _swing_dir.rotated(-_hip_yaw)   # (the way they're going, or going backward the way they came from)
		var lift := maxf(cos(_walk) if side == "L" else -cos(_walk), 0.0) * minf(absf(step) * 4.0 + _move, 1.0)
		var walk := Vector3(x + way.x * s * 0.26, lift * 0.12, at.z - 0.22 - way.y * s * 0.3)
		var foot := stand.lerp(kneel.lerp(walk, _move), amount)
		var pole := Vector3(0, 0.6, -1.0)
		_two_bone(leg, _joints["Knee" + side], THIGH, SHIN, model.global_transform * foot,
			model.global_basis * pole, leg.global_position)


## Puts the gun in the hands' place for this pose (level, ahead; lowered while sprinting; on the ground ahead when
## prone) and reaches both arms to it. Returns where the hands are ({"R": ..., "L": ...}, world).
func _hold(gun: Node3D, lying: float, crawl: float, step := 0.0) -> Dictionary:
	var neck := model.to_local((_joints["Neck"] as Node3D).global_position)
	var up := neck + Vector3(0.17, -0.24, -0.26).lerp(Vector3(0.13, -0.15, -0.2), aim)
	up += Vector3(-0.02, -0.12, 0.08) * sprint * (1.0 - aim)
	var tip := gun.get_node_or_null("Muzzle") as Node3D
	if tip != null:
		up.z -= clampf(LONG_GUN + tip.position.z, 0.0, SHORT_OUT) * (1.0 - 0.5 * sprint * (1.0 - aim))
	# The gun sways a little with each step (less aiming).
	up += Vector3(step * 0.025, absf(step) * 0.015, 0) * (1.0 - aim * 0.7)
	# Prone (0.25.22: it lay hidden under the chin): out ahead by the head, the stock at the shoulder, both elbows down.
	var down := Vector3(0.17, 0.27, neck.z - 0.2 + crawl * 0.08)
	var grip := up.lerp(down, lying)
	var raise := -0.45 * sprint * (1.0 - aim)
	var tucked := tuck * (1.0 - lying)
	if tucked > 0.0:
		grip = grip.lerp(neck + TUCK_GRIP, tucked)
		raise = lerpf(raise, TUCK_RAISE, tucked)
	# (0.40.73) At ease it points a little down, it kicks when fired, comes up from below when just taken out, dips on landing,
	# and an AI's bash pulls it back and drives it forward.
	var level_look := (1.0 - sprint * (1.0 - aim)) * (1.0 - tucked) * (1.0 - lying)
	var level := (1.0 - sprint) * (1.0 - tucked) * (1.0 - lying)
	var tilt := clampf(gun_pitch, -lerpf(GUN_TILT, CROUCH_DOWN, crouch), GUN_TILT) * level_look
	var easy := _ease * level * (1.0 - smoothstep(0.1, 0.4, absf(tilt)))   # (looking up or down they point it there)
	raise -= 0.24 * easy
	grip += Vector3(0, -0.05, 0.02) * easy
	raise += 0.09 * _kick - 0.7 * sin(PI * 0.5 * _swap) + 0.25 * air * level - 0.15 * _land * level
	grip += Vector3(0, -0.24 * _swap, 0.065 * _kick)
	grip += Vector3(0, 0.02, -0.2 if thrust > 0.0 else -0.1) * absf(thrust) * signf(thrust)
	if tilt != 0.0:
		var hinge := neck + SHOULDER
		grip = hinge + Basis(Vector3.RIGHT, tilt) * (grip - hinge) + Vector3(0, 0, -TILT_OUT * (1.0 - cos(tilt)))
	var place := Transform3D(Basis(Vector3.RIGHT, raise * (1.0 - lying) + tilt
		+ clampf(gun_pitch - slope, PRONE_DOWN, PRONE_UP) * lying), grip)
	if _act_w > 0.0 and ACTS.has(_doing):
		var stow: Array = STOWS[ACTS[_doing][0]]
		var turn: Vector3 = stow[1]
		var by := Transform3D(Basis.from_euler(Vector3(deg_to_rad(turn.x), deg_to_rad(turn.y), deg_to_rad(turn.z))), neck + (stow[0] as Vector3))
		if lying > 0.5:   # (prone: the gun lies on the ground beside the hands)
			by = Transform3D(Basis(Vector3.UP, 0.5), Vector3(0.3, 0.08, neck.z - 0.25))
		var soon := 1.0 if _hands.is_empty() else 1.0 - exp(-_frame * 14.0)
		_stowed_at = _stowed_at.lerp(by.origin, soon)
		_stowed_turn = _stowed_turn.slerp(by.basis.get_rotation_quaternion(), soon)
		place = place.interpolate_with(Transform3D(Basis(_stowed_turn), _stowed_at), smoothstep(0.0, 1.0, _act_w))
	gun.transform = place
	var side := model.global_basis.x
	var below := -model.global_basis.y
	var hand := gun.global_transform * Vector3(0, 0.03, 0)
	_reach("R", hand, side * 0.7 + below)
	var fore := gun.get_node_or_null("Art/Fore") as Node3D
	var support := fore.global_position if fore != null else gun.global_transform * Vector3(-0.05, -0.01, 0.02)
	_reach("L", support, -side * 0.9 + below)
	return {"R": hand, "L": support}


## The arm of `side` turns at the shoulder and elbow so the hand is at `target` (as near as it gets),
## the elbow toward `pole`.
func _reach(side: String, target: Vector3, pole: Vector3) -> void:
	var shoulder := _joints["Arm" + side] as Node3D
	_two_bone(shoulder, _joints["Elbow" + side], UPPER, REACH, target, pole, shoulder.global_position)


## Turns `upper` (at `from`) and `lower` (lengths a and b) so the end of `lower` is at `target`, as near as it gets,
## the middle joint toward `pole`.
func _two_bone(upper: Node3D, lower: Node3D, a: float, b: float, target: Vector3, pole: Vector3, from: Vector3) -> void:
	var to := target - from
	if to.length_squared() < 0.0001:
		return
	var d := clampf(to.length(), absf(a - b) + 0.01, a + b - 0.001)
	var dir := to.normalized()
	var cos_a := (a * a + d * d - b * b) / (2.0 * a * d)
	var out := pole - dir * pole.dot(dir)
	out = out.normalized() if out.length_squared() > 0.0001 else model.global_basis.y
	var middle := from + dir * a * cos_a + out * a * sqrt(maxf(1.0 - cos_a * cos_a, 0.0))
	upper.global_basis = _limb(middle - from)
	lower.global_basis = _limb(from + dir * d - middle)


## A limb's frame for one pointing along `along` (its -Y), its front kept toward the body's front. (0.25.22: it used to
## come out turned half round about the limb, so a leg that had been bent by _legs, e.g. after crouching, showed
## its boots backward; owner: "my legs turned backwards".)
func _limb(along: Vector3) -> Basis:
	var y := -along.normalized()
	var back := model.global_basis.z
	if absf(y.dot(back.normalized())) > 0.95:
		back = -model.global_basis.y
	var x := y.cross(back).normalized()
	return Basis(x, y, x.cross(y)).scaled(model.global_basis.get_scale())


func _apply(pose: Dictionary) -> void:
	for name: String in JOINTS:
		var node := _joints[name] as Node3D
		var angles: Vector3 = pose.get(name, Vector3.ZERO)
		# (0.40.81: back at its own place first: aiming the arms and legs in the world leaves a hair of rounding in it each
		# frame, and over a long raid the elbows crept centimetres out of place)
		if name != "Hips":
			node.position = _rest[name]
		node.rotation = Vector3(deg_to_rad(angles.x), deg_to_rad(angles.y), deg_to_rad(angles.z))
	var hips := _joints["Hips"] as Node3D
	hips.position = pose.get("hips_pos", _rest["Hips"])
	var turn: Vector3 = pose.get("hips_rot", Vector3.ZERO)
	hips.rotation = Vector3(deg_to_rad(turn.x), deg_to_rad(turn.y), deg_to_rad(turn.z))


## `a` eased toward `b` by t (keys missing from either are standing: zero angles, the hips at rest).
func _mix(a: Dictionary, b: Dictionary, t: float) -> Dictionary:
	if t <= 0.0:
		return a
	var out := {}
	for key: String in JOINTS + ["hips_pos", "hips_rot"]:
		var zero: Vector3 = _rest["Hips"] if key == "hips_pos" else Vector3.ZERO
		var from: Vector3 = a.get(key, zero)
		var to: Vector3 = b.get(key, zero)
		out[key] = from.lerp(to, t)
	return out


## Moves the hips by `offset` (from where the pose has them).
func _shift(pose: Dictionary, offset: Vector3) -> void:
	pose["hips_pos"] = (pose.get("hips_pos", _rest["Hips"]) as Vector3) + offset


func _add(pose: Dictionary, key: String, angles: Vector3) -> void:
	pose[key] = (pose.get(key, Vector3.ZERO) as Vector3) + angles


## How far to tuck the gun for what's in front of the body right now (0.25.19 for players, 0.41.63 for the AI, whose guns
## stuck out through walls): two rays at gun height, down the middle and down the gun's side, so a thin pillar is seen
## too. `body` is the body's own collision, left out. `mask`: RemotePlayer.WALL_MASK (handed in: the autoloads load this
## script, so it can't name Door or BoxMap, or a fresh import breaks).
func tuck_for_wall(body: RID, mask: int) -> float:
	if not model.is_inside_tree():
		return 0.0
	var space := model.get_world_3d().direct_space_state
	var forward := -model.global_basis.z.normalized()
	var reach := GUN_REACH * model.scale.y   # (Bon's model is scaled up)
	var room := reach
	for x: float in [0.0, 0.15]:
		var from := model.global_transform * Vector3(x, lerpf(1.15, 0.65, crouch), 0.0)
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + forward * reach, mask, [body]))
		if not hit.is_empty():
			room = minf(room, from.distance_to(hit.position))
	return clampf((reach * cos(clampf(gun_pitch, -GUN_TILT, GUN_TILT)) - room) / (TUCK_SPAN * model.scale.y), 0.0, 1.0)


## The hit boxes that fit this model in a pose (`settings`: crouch, prone, downed as 0 or 1), standing still and
## looking ahead: [[center, size, headshot, pitch], ...] for the head (and headgear), the chest and the hips and legs,
## relative to the feet, each box turned `pitch` radians about X (the chest's lean). Every outfit option counts, so
## a box fits any outfit. Leaves the model as it was. Hitbox's numbers come from here (the smoke test checks they
## still match); scavs measure themselves.
func measure(settings: Dictionary) -> Array:
	var saved := [crouch, prone, downed, dead, speed, pitch, _move, turn, _time, _flinch, _flinch_vel, tuck, air, vault, swim, _land, _act_w, _walk]
	turn = 0.0
	_time = 0.0
	_flinch = Vector2.ZERO
	_flinch_vel = Vector2.ZERO
	tuck = 0.0
	air = 0.0
	vault = 0.0
	swim = 0.0
	_land = 0.0
	_act_w = 0.0
	crouch = settings.get("crouch", 0.0)
	prone = settings.get("prone", 0.0)
	downed = settings.get("downed", 0.0)
	dead = 0.0
	speed = 0.0
	pitch = 0.0
	_move = 0.0
	update(0.0)
	var parts := []
	for group: Array in [[["Neck"], true], [["Spine"], false], [["Hips", "LegL", "KneeL", "LegR", "KneeR"], false]]:
		var frame := in_model(_joints[group[0][0]])
		# A box turned like the joint when the joint only leans about X; else upright, around everything.
		var leans_only: bool = frame.basis.x.is_equal_approx(Vector3.RIGHT) and group[0][0] != "Hips"
		var into := Transform3D(frame.basis, Vector3.ZERO) if leans_only else Transform3D.IDENTITY
		var box := AABB()
		var first := true
		for name: String in group[0]:
			var joint_frame := into.affine_inverse() * in_model(_joints[name])
			for child in (_joints[name] as Node3D).get_children():
				var part := child as MeshInstance3D
				if part == null or part.mesh == null or not String(part.name).contains("__"):
					continue
				var bounds := (joint_frame * part.transform) * part.mesh.get_aabb()
				box = bounds if first else box.merge(bounds)
				first = false
		var pitch_angle: float = atan2(frame.basis.y.z, frame.basis.y.y) if leans_only else 0.0
		parts.append([into.basis * box.get_center(), box.size, group[1], pitch_angle])
	crouch = saved[0]
	prone = saved[1]
	downed = saved[2]
	dead = saved[3]
	speed = saved[4]
	pitch = saved[5]
	_move = saved[6]
	turn = saved[7]
	_time = saved[8]
	_flinch = saved[9]
	_flinch_vel = saved[10]
	tuck = saved[11]
	air = saved[12]
	vault = saved[13]
	swim = saved[14]
	_land = saved[15]
	_act_w = saved[16]
	_walk = saved[17]
	update(0.0)
	return parts


## A node's transform in the model's own frame (works off the tree too: the server and tools measure unparented).
func in_model(node: Node3D) -> Transform3D:
	var t := node.transform
	var up := node.get_parent() as Node3D
	while up != null and up != model:
		t = up.transform * t
		up = up.get_parent() as Node3D
	return t
