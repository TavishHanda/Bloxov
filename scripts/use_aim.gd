class_name UseAim
extends RefCounted
## What USE picks in the hideout when several things are close together (0.41.52, owner: talking to people "versus sitting
## down, like the hitboxes on those"): the thing you look at most directly. Each thing in reach is a line with a
## thickness (a person from low to head, a seat, a station), and the one your view passes closest to wins.

const BODY := 0.3            # metres: a person's half width
const SEAT := 0.3
const SEAT_BACK := 0.35      # how high over the seat still counts as looking at it
const STATION := 0.8         # the big ones: tables, shelves, counters
const NEARER := 0.06         # radians a metre: looking at two at once (one behind the other), the nearer one
const STAY := 0.05           # radians the one already picked is ahead by, so the prompt doesn't flick between two


## How far off `camera`'s view the line from `a` to `b` (as thick as `radius`) is, in radians; 0 = looking right at it.
static func off(camera: Camera3D, a: Vector3, b: Vector3, radius: float) -> float:
	var eye := camera.global_position
	var ahead := -camera.global_basis.z
	var near := Geometry3D.get_closest_points_between_segments(eye, eye + ahead * 8.0, a, b)
	var miss := maxf(0.0, near[0].distance_to(near[1]) - radius)
	if miss == 0.0:
		return 0.0
	var along := (near[1] - eye).dot(ahead)
	return atan2(miss, along)   # (over a quarter turn: it's behind you)


## What a candidate scores: the lowest is what USE does.
static func score(off_view: float, metres: float, picked: bool) -> float:
	return off_view + metres * NEARER - (STAY if picked else 0.0)
