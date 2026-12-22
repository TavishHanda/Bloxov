class_name FistHands
extends Node3D
## Your bare fists, up in front of you while you have no gun (0.40.74, owner). Looks only: there is no punching (V is
## still the knife). Lives under the player's camera; they drop out of view whenever the hands are doing something else
## (knife, heal, grenade, ladder, water, downed...). Hands from hands.glb (HandItem.load_hands: bare_R/L, ArmR/L).

## Where the right wrist and elbow are on guard, in the camera's frame (the left mirrors them). The fist points along
## the forearm, so the wrist never kinks.
const GUARD := Vector3(0.2, -0.22, -0.39)
const GUARD_ELBOW := Vector3(0.33, -0.43, -0.07)
## Sprinting, the arms pump like a runner's, turn and turn about: the fist comes up, in and forward, then drops back
## out of view. These are the two ends of the swing.
const RUN_UP := Vector3(0.16, -0.21, -0.38)
const RUN_UP_ELBOW := Vector3(0.34, -0.45, -0.15)
const RUN_BACK := Vector3(0.26, -0.33, -0.31)
const RUN_BACK_ELBOW := Vector3(0.38, -0.52, 0.02)
## The thumbs tip in towards each other (radians).
const ROLL := 0.95
## The fists are drawn a bit bigger than a hand on a gun, so they read on their own.
const SIZE := 1.0

var player: Player
var _hands: Node3D
## 1 = up in view, 0 = dropped out of it.
var _up := 0.0
var _flat_time := 0.0


func _ready() -> void:
	visible = false
	_hands = HandItem.load_hands(["bare_R", "bare_L", "ArmR", "ArmL"])
	if _hands != null:
		add_child(_hands)


## Whether the fists should be up.
func wanted() -> bool:
	return player.gun.weapon == null and player.hands_free() and not player.is_throwing() and not player.knife.is_swinging()


func _process(delta: float) -> void:
	if _hands == null or player == null:
		return
	_up = move_toward(_up, 1.0 if wanted() else 0.0, delta * 6.0)
	visible = _up > 0.0 and not player.is_dead
	if not visible:
		return
	var bob := Vector3.ZERO
	var run := 0.0      # how far into the running pose
	var swing := 0.0    # -1 (right fist back) .. 1 (right fist up)
	if GameSettings.arm_bob:
		var phase := player.step_phase()
		bob = ArmBob.offset(phase, player.arm_swing, player.arm_sprint * 0.3)[0]
		run = smoothstep(0.0, 1.0, player.arm_sprint * player.arm_swing)
		swing = cos(phase - ArmBob.LAG)
	else:
		var speed := player.horizontal_speed() if player.is_on_floor() else 0.0
		_flat_time += delta * speed * 2.6
		bob = ArmBob.flat(_flat_time, minf(speed / player.walk_speed, 1.0))
	var low := Vector3(0.0, -0.4, 0.08) * (1.0 - smoothstep(0.0, 1.0, _up))
	for side: float in [1.0, -1.0]:
		var k := 0.5 + 0.5 * swing * side
		var wrist := GUARD.lerp(RUN_BACK.lerp(RUN_UP, k), run)
		var elbow := GUARD_ELBOW.lerp(RUN_BACK_ELBOW.lerp(RUN_UP_ELBOW, k), run)
		var mirror := Vector3(side, 1.0, 1.0)
		wrist = wrist * mirror + bob + low
		elbow = elbow * mirror + bob * 0.6 + low
		var grip := Transform3D(Basis.looking_at(wrist - elbow, Vector3.UP) * Basis(Vector3.BACK, ROLL * side), wrist)
		var part := "bare_R" if side > 0.0 else "bare_L"
		HandItem.place(_hands, part, grip, elbow)
		(_hands.get_node(part) as Node3D).scale = Vector3.ONE * SIZE
