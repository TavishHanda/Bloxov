class_name FistHands
extends Node3D
## Your bare fists, up in front of you while you have no gun (0.40.70, owner). Looks only: there is no punching (V is
## still the knife). Lives under the player's camera; they drop out of view whenever the hands are doing something else
## (knife, heal, grenade, ladder, water, downed...). Hands from hands.glb (HandItem.load_hands: bare_R/L, ArmR/L).

## Where each fist rests and how it's turned, in the camera's frame.
const REST_R := Vector3(0.18, -0.18, -0.4)
## The fists are drawn a bit bigger than a hand on a gun, so they read on their own.
const SIZE := 1.25
const TURN_R := Vector3(0.2, 0.3, 1.0)
const ELBOW_R := Vector3(0.3, -0.52, 0.02)
## Sprinting, the arms pump: how far each fist goes forward and back and up and down (m), turn and turn about.
const PUMP := Vector3(0.0, 0.05, 0.09)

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
	var bob: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
	var pump := Vector3.ZERO
	if GameSettings.arm_bob:
		var phase := player.step_phase()
		bob = ArmBob.offset(phase, player.arm_swing, player.arm_sprint)
		pump = PUMP * cos(phase - ArmBob.LAG) * player.arm_swing * player.arm_sprint
	else:
		var speed := player.horizontal_speed() if player.is_on_floor() else 0.0
		_flat_time += delta * speed * 2.6
		bob[0] = ArmBob.flat(_flat_time, minf(speed / player.walk_speed, 1.0))
	var low := Vector3(0.0, -0.4, 0.08) * (1.0 - smoothstep(0.0, 1.0, _up))
	for side: float in [1.0, -1.0]:
		var at := Vector3(REST_R.x * side, REST_R.y, REST_R.z) + bob[0] + low
		at += Vector3(0.0, pump.y, -pump.z) * side
		var turn := Vector3(TURN_R.x, TURN_R.y * side, TURN_R.z * side) + bob[1]
		var elbow := Vector3(ELBOW_R.x * side, ELBOW_R.y, ELBOW_R.z) + bob[0] * 0.5 + low
		var part := "bare_R" if side > 0.0 else "bare_L"
		HandItem.place(_hands, part, HandItem.grip_at(at, turn), elbow)
		(_hands.get_node(part) as Node3D).scale = Vector3.ONE * SIZE
