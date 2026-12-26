class_name ArmBob
extends RefCounted
## How your first-person arms move as you walk and sprint (0.40.74, owner: it looked "so flat"): the gun and its
## hands, the bare fists (fist_hands.gd) and a held item (HandItem) swing with each step, in time with the camera's
## own step dip. OPTIONS / pause menu "Arm bob" turns it off (GameSettings.arm_bob), back to the small old wobble.
## Looks only: aim, spread and recoil never see it. (The owner did not want any more head bob.)

## [walking, sprinting]: side to side and up and down (m), roll and nod (radians), push forward and back (m).
const SIDE := [0.022, 0.050]
const DROP := [0.034, 0.064]
const ROLL := [0.040, 0.085]
const NOD := [0.018, 0.055]
const PUSH := [0.006, 0.030]
## The arms trail the head by this much of a step (radians).
const LAG := 0.35


## [position, rotation] to add for step phase `phase` (one step per PI), `strength` (0 standing to 1 moving) and
## `sprint` (0 walking to 1 sprinting).
static func offset(phase: float, strength: float, sprint: float) -> Array[Vector3]:
	var p := phase - LAG
	var side := lerpf(SIDE[0], SIDE[1], sprint)
	var drop := lerpf(DROP[0], DROP[1], sprint)
	var step := absf(sin(p))
	var sway := cos(p)
	var at := Vector3(sway * side, (0.5 - step) * drop, step * lerpf(PUSH[0], PUSH[1], sprint)) * strength
	var turn := Vector3((0.5 - step) * lerpf(NOD[0], NOD[1], sprint), sway * lerpf(ROLL[0], ROLL[1], sprint) * 0.5,
		-sway * lerpf(ROLL[0], ROLL[1], sprint)) * strength
	return [at, turn]


## The old, small wobble, used with "Arm bob" off: `time` is the step phase less LAG, so it is lowest on each footfall.
static func flat(time: float, scale: float) -> Vector3:
	return Vector3(sin(time) * 0.012, absf(cos(time)) * 0.014, 0.0) * scale
