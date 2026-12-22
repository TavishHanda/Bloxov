class_name Hitbox
extends RefCounted
## Where a player's hitboxes are for a given state (RemotePlayer.capture: [position, yaw, pitch, lean, flags]).
## Shared by RemotePlayer (the boxes you see and shoot at) and the server's hit checks (RaidWorld), so both agree.
## No dependencies on purpose: the server's autoload uses it (see the note in net.gd).

const FLAG_CROUCH := 1
const FLAG_AIM := 2
const FLAG_SPRINT := 4
const FLAG_DEAD := 8
const FLAG_EXTRACTED := 16
## Holding a gun (other players only show the gun on their model when they are).
const FLAG_ARMED := 32
## Knocked down (0.9.2): lying face down, crawling. Still hittable (hits drain the downed bar).
const FLAG_DOWNED := 64
## Lying prone (0.13.6): the same lying-down boxes as downed (the crouch flag is set too).
const FLAG_PRONE := 128
## Under 40% health (0.15.18): the server's AI push a hurt player (Scav.LOW_HEALTH).
const FLAG_LOW := 256
## Just hit (0.25.22): set for a moment after taking damage, so everyone sees the body flinch.
const FLAG_HIT := 512
## Which gun they hold (0.18.1, AILoadouts.NET_GUNS index), in the bits from here up, so their model shows it.
const GUN_SHIFT := 10
const GUN_MASK := 0xFF
## What their hands are doing (0.40.72, ACT_*), in the 4 bits from here up. Looks only: the others see them reload, heal,
## drink, throw, stab, vault, swim or revive.
const ACT_SHIFT := 18
const ACT_MASK := 0xF
const ACT_RELOAD := 1
const ACT_BANDAGE := 2
const ACT_KIT := 3
const ACT_DRINK := 4
const ACT_PILLS := 5
const ACT_NADE := 6
const ACT_WINDUP := 7
const ACT_THROW := 8
const ACT_KNIFE := 9
const ACT_VAULT := 10
const ACT_SWIM := 11
const ACT_REVIVE := 12
## Off the ground (jumping or falling; 0.40.72). Looks only.
const FLAG_AIR := 1 << 22

const BODY_SIZE := Vector3(0.8, 1.35, 0.6)
## The head and headgear, standing (0.25.22: smaller with the heads, owner: "heads are kinda too big"; was 0.62 x 0.72
## at 1.71 m).
const HEAD_SIZE := Vector3(0.53, 0.61, 0.53)
const HEAD_HEIGHT := 1.66
## Crouched, the middle of the head box is this high (owner: keep the old head height, 1.71 x 0.67).
const CROUCH_HEAD := 1.146
## Same as the local player (player.gd: lean_distance 0.35 m at head height): the angle the body tips by.
const LEAN_ANGLE := 0.21
## Lying on a slope (ground_tilt): the ground is measured this far ahead and behind the middle, and this far to each
## side; tilted no more than this (radians, about 26 degrees; sideways 60% of it).
const TILT_REACH := 0.8
const TILT_SIDE := 0.3
const MAX_TILT := 0.45
## Where a teammate reaches to revive a downed player (their middle: lying bodies are centred on where the player
## is, 0.25.22).
const DOWNED_BODY_CENTER := Vector3(0, 0.22, 0.27)

## Crouched, prone and downed (0.23, owner: "the hitboxes need to be precise"): boxes fitted to the jointed model in
## that pose (BodyPose.measure on the PMC model, every outfit; the smoke test checks they still fit). Each part is
## [center, size, headshot, pitch]: relative to the feet before turning by yaw, the box turned `pitch` radians about X
## (a leaning chest). Head, chest, then hips and legs. The neck is where the head nods from (nod()).
const CROUCH_PARTS := [
	[Vector3(0.000, 1.146, -0.032), Vector3(0.544, 0.527, 0.565), true, 0.000],
	[Vector3(0.000, 0.526, 0.158), Vector3(0.760, 0.830, 0.630), false, -0.449],
	[Vector3(0.000, 0.160, 0.149), Vector3(0.780, 0.547, 0.814), false, 0.000]
]
const CROUCH_NECK := Vector3(0.000, 0.865, 0.000)
const PRONE_PARTS := [
	[Vector3(0.000, 0.461, -0.587), Vector3(0.544, 0.527, 0.565), true, -0.436],
	[Vector3(0.000, 0.215, -0.065), Vector3(0.760, 0.830, 0.630), false, -1.571],
	[Vector3(0.000, 0.220, 0.600), Vector3(0.943, 0.460, 0.700), false, 0.000]
]
const PRONE_NECK := Vector3(0.000, 0.220, -0.440)
const DOWNED_PARTS := [
	[Vector3(-0.053, 0.255, -0.719), Vector3(0.788, 0.830, 0.633), true, 0.000],
	[Vector3(-0.026, 0.215, -0.064), Vector3(0.816, 0.630, 0.881), false, 0.000],
	[Vector3(-0.081, 0.184, 0.633), Vector3(1.066, 0.531, 0.767), false, 0.000]
]


## Which gun a state's flags say they hold (AILoadouts.NET_GUNS index), and what their hands are doing (ACT_*, 0 = nothing).
static func gun_of(flags: int) -> int:
	return flags >> GUN_SHIFT & GUN_MASK


static func act_of(flags: int) -> int:
	return flags >> ACT_SHIFT & ACT_MASK


## How far the head nods for a look `pitch` (BodyPose turns the model's neck by the same): half as far lying prone.
static func nod(pitch: float, prone: float) -> float:
	return clampf(pitch, -0.7, 0.7) * lerpf(1.0, 0.5, prone)


## The boxes for a state's flags, lean and look pitch: [[center, size, headshot, basis], ...], relative to the feet
## before turning by yaw. Standing is the two boxes of old (head, body); crouched, prone and downed the fitted parts.
static func parts(flags: int, lean: float, pitch: float) -> Array:
	var out := []
	if flags & FLAG_DOWNED:
		for part: Array in DOWNED_PARTS:
			out.append([part[0], part[1], part[2], Basis(Vector3.RIGHT, part[3])])
		return out
	if flags & FLAG_PRONE:
		# Leaning (prone, 0.13.7) shifts the head sideways, like the local player's head (lean_distance 0.35 m).
		var turn := Basis(Vector3.RIGHT, nod(pitch, 1.0))
		for part: Array in PRONE_PARTS:
			var center: Vector3 = part[0]
			var basis := Basis(Vector3.RIGHT, part[3])
			if part[2]:
				center = PRONE_NECK + turn * (center - PRONE_NECK) + Vector3(lean * 0.35, 0, 0)
				basis = turn * basis
			out.append([center, part[1], part[2], basis])
		return out
	# Leaning tips the whole body around the feet (0.13.8: the body box too, so a shoulder that shows round a corner
	# can be hit).
	var tilt := lean_basis(lean)
	if flags & FLAG_CROUCH:
		var turn := Basis(Vector3.RIGHT, nod(pitch, 0.0))
		for part: Array in CROUCH_PARTS:
			var center: Vector3 = part[0]
			var basis := Basis(Vector3.RIGHT, part[3])
			if part[2]:
				center = CROUCH_NECK + turn * (center - CROUCH_NECK)
				basis = turn * basis
			out.append([tilt * center, part[1], part[2], tilt * basis])
		return out
	out.append([tilt * Vector3(0, HEAD_HEIGHT, 0), HEAD_SIZE, true, tilt])
	out.append([tilt * Vector3(0, BODY_SIZE.y * 0.5, 0), BODY_SIZE, false, tilt])
	return out


## How a lying (prone or downed) body tilts to lie on the ground under it (0.25.31, owner: prone legs were "gone": on
## a slope the level body sank into the hill). Measured from the map (layer 1) under the head end, the feet end and
## both sides, in the body's own frame (before turning by yaw), about the player's spot. The model and the hitboxes
## (other players' games and the server alike) both tilt by it, so they still match. Identity when not lying.
static func ground_tilt(space: PhysicsDirectSpaceState3D, state: Array) -> Basis:
	var flags: int = state[4]
	if space == null or flags & (FLAG_PRONE | FLAG_DOWNED) == 0 or flags & (FLAG_DEAD | FLAG_EXTRACTED):
		return Basis.IDENTITY
	var at: Vector3 = state[0]
	var turn := Basis(Vector3.UP, state[1])
	var front := _ground_at(space, at, turn, Vector3(0, 0, -TILT_REACH))
	var back := _ground_at(space, at, turn, Vector3(0, 0, TILT_REACH))
	var right := _ground_at(space, at, turn, Vector3(TILT_SIDE, 0, 0))
	var left := _ground_at(space, at, turn, Vector3(-TILT_SIDE, 0, 0))
	var pitch := clampf(atan2(front - back, TILT_REACH * 2.0), -MAX_TILT, MAX_TILT)
	var roll := clampf(atan2(right - left, TILT_SIDE * 2.0), -MAX_TILT * 0.6, MAX_TILT * 0.6)
	return Basis(Vector3.RIGHT, pitch) * Basis(Vector3.BACK, roll)


## How high the ground is (relative to the player's spot) at `offset` in the body's frame; 0 where there's none or
## where what's there is too high to be ground (a wall or a crate beside them).
static func _ground_at(space: PhysicsDirectSpaceState3D, at: Vector3, turn: Basis, offset: Vector3) -> float:
	var spot := at + turn * offset
	var query := PhysicsRayQueryParameters3D.create(spot + Vector3.UP * 0.6, spot + Vector3.DOWN * 1.2, 1)
	var hit := space.intersect_ray(query)
	if hit.is_empty() or (hit.position as Vector3).y - at.y > 0.55:
		return 0.0
	return (hit.position as Vector3).y - at.y


## The tilt of a leaning body (around the feet, sideways), same as the model's.
static func lean_basis(lean: float) -> Basis:
	return Basis(Vector3.BACK, -lean * LEAN_ANGLE)


## Where the segment from..to first enters this player's boxes: {} for a miss, else {distance, headshot}.
## `tilt`: ground_tilt() for a lying player (the server works it out from its own copy of the map).
static func trace(state: Array, from: Vector3, to: Vector3, tilt := Basis.IDENTITY) -> Dictionary:
	var flags: int = state[4]
	if flags & (FLAG_DEAD | FLAG_EXTRACTED):
		return {}
	var feet := Transform3D(Basis(Vector3.UP, state[1]) * tilt, state[0])
	var local_from := feet.affine_inverse() * from
	var local_to := feet.affine_inverse() * to
	var best := {}
	for part: Array in parts(flags, state[3], state[2]):
		var into := Transform3D(part[3], part[0]).affine_inverse()
		var size: Vector3 = part[1]
		var box := AABB(-size * 0.5, size)
		var hit: Variant = box.intersects_segment(into * local_from, into * local_to)
		if hit != null:
			var distance := local_from.distance_to(Transform3D(part[3], part[0]) * (hit as Vector3))
			if best.is_empty() or distance < best["distance"]:
				best = {"distance": distance, "headshot": part[2]}
	return best
