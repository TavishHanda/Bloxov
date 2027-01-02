class_name HideoutCrew
extends Node3D
## The crew (lively hideout, owner 2026-11-09: "YESSSSSS OMG YES"): other PMCs living in the hideout, each at one
## thing: asleep in a bunk, cooking at the stove, two playing cards in the mess, one fixing the generator, one with a
## coffee by the range. The ones awake look round at you when you come close. Looks only: nobody collides, nothing is
## sent online, and a headless run (the server, the tests) shows none of them unless `force_reacts` is set.
## Since 0.41.16 they have names (CrewTalk), shown over their heads when you're close, and you can talk to the crew:
## they stop, turn to you if they're on their feet, and say a line.
## Since 0.41.46 they wander like the cat (owner: "make sure" they all "have randomized pathing"): most walks go round by
## a place or two picked at random, where they stop and look about, and the hideout's doors open for them.
## Where they are comes from the hideout level: its seats, its Life node's metadata (make_hideout.py) and the range.

const CHARACTER_MODEL := preload("res://assets/models/characters/trader.glb")   # (its own clean model, 2026-11-09)
const PIXEL_MODEL_SCRIPT := preload("res://scripts/pixel_model.gd")
const SNORE := preload("res://audio/world/snore.wav")
const WRENCH := preload("res://audio/world/wrench.wav")
const LOOK_REACH := 4.5      # metres: the ones awake turn their heads to you nearer than this
const SNORE_EVERY := 4.2     # seconds a breath, asleep
const NEAR_SNORE := 6.0
const NEAR_WRENCH := 11.0
## They don't stay put (owner, 0.34.2: "they should move too", "everyone can sleep but not at the same time", "they
## walk too slow"): the hideout has things to do (the bunk, the stove, cards, a meal, the TV, the den's booth and bar, the war
## table, the generator, a coffee by the range), one person each. Everyone has a favourite they go back
## to most and stay longest at; when they're done they pick something free and walk there over the walkable area
## (assets/hideout/nav.res, baked by tools/hideout_nav_bake.gd: re-run it after make_hideout.py changes the cave).
const NAV := preload("res://assets/hideout/nav.res")
const WALK_SPEED := 2.4
const LIKES := 4.0           # how much more often they pick their favourite
const TALK_REACH := 2.3      # metres: how close you have to be to talk to one
const SEATED_REACH := 3.0    # the same from a seat: you can't step closer, and the table's between you
const TALK_WIDE := 0.45      # radians: how far beside them you can be looking and still talk
const SEATED_WIDE := 0.12    # from a seat you look right at them (looking anywhere else, USE gets you up)
const RIGHT_BY := 0.7        # metres: see _in_sight
const TALK_TIME := 7.0       # seconds they stay with you after a line
const TALK_AWAY := 3.5       # walk this far off and they get back to it
const NAME_REACH := 4.5      # metres: their name shows over their head nearer than this
const STUCK_AFTER := 3.0     # seconds walking without getting closer: give up and pick something else
const ROUNDABOUT := 0.7      # how often a walk goes round by somewhere else first
const DETOUR_MOST := 60.0    # metres further than the straight way that's allowed to be
const HALT := Vector2(2.0, 6.0)   # seconds they stop and look about there
const SAT := ["sleep", "cards", "eat", "tv", "bar", "lounge"]   # (sat or lying down at these)
const SETTLE := 0.6          # seconds to step into place once there
## Who lives here: their look (TraderLooks.CREW) and their favourite thing to do.
const CREW := [["sleeper", "sleep"], ["cook", "cook"], ["cards_a", "cards_a"], ["cards_b", "cards_b"],
	["mechanic", "fix"], ["coffee", "coffee"], ["roam_a", "war"], ["roam_b", "den"], ["boxer", "gym"]]

var walker: Node3D
## Each one: {"id", "model", "pose", "phase", "look" (radians the head's turned), "next" (seconds to their next sound)};
## the crew also have "act" (what they're doing or walking to), "path", "wait" (seconds left at it), "props".
var members: Array[Dictionary] = []
var _time := 0.0
var _dice := RandomNumberGenerator.new()
## The things to do: {"name", "kind" (the pose), "at" (where they stand, hideout coordinates), "turn" (their yaw there),
## "time" (seconds, from-to), "seat" (a Seats marker or null), "by" (who's on it, or {})}.
var acts: Array[Dictionary] = []
var _nav_map := RID()
var _by := PackedVector3Array()   # places a walk may go round by (the stations and the things to do)
## The one you're talking to ({} nobody) and how long they'll stay.
var talking := {}
var _talk_left := 0.0
var _said := {}              # id -> the next line's number
## The TV in the mess corner (Life metadata "tv": its screen), where the console goes; INF if there's none.
var _tv := Vector3.INF
## What each thing to do puts in their hands (_show_props).
const HELD := {"cook": "spoon", "eat": "spoon", "fix": "wrench", "coffee": "mug", "tv": "pad", "bar": "mug",
	"lounge": "mug", "cards": "cards"}
## Hands go where they're put (0.40.17, owner: "their arms are just moving weird", "not even holding controllers"):
## how fast they get there, and how far a head turns at most (owner: "the character's necks turned so far"): the
## neck takes up to NECK_MOST degrees and the chest turns with it for the rest, up to LOOK_MOST in all.
const HAND_EASE := 6.0
const HAND_REACH := 0.6      # metres from the shoulder a hand is ever put (the arm is 0.63 long)
const NECK_MOST := 50.0
const LOOK_MOST := 75.0
## They step round you rather than through you (owner: "a guy walking past me where I can see through his arms":
## walking into the camera cut the arm open): how close they let you be, and how far off their path they'll go.
const ROOM := 0.85
const DODGE_MOST := 0.35
## Arms kept out of the chest (0.40.25, owner: "their arms are going through their model"): the chest's box in the
## Spine joint's own space (make_character.py's torso, a vest's thickness on the front), and half an arm's thickness.
## A hand put closer in front than that is moved out to the front of the box, and the elbow swings round the line
## from shoulder to hand (as little as it takes) till neither the upper arm nor the forearm cuts into the chest.
const CHEST := AABB(Vector3(-0.39, -0.04, -0.25), Vector3(0.78, 0.88, 0.48))
const ARM_HALF := 0.1
const PUSHES := [0.0, 0.06, 0.12, 0.2]
const SEARCH_EVERY := 20
const SWINGS := [0.0, 30.0, -30.0, 60.0, -60.0, 95.0, -95.0, 135.0, -135.0]


func setup(level: Node3D, who: Node3D) -> void:
	walker = who
	if not Reacts.wanted(self):
		return
	_dice.randomize()
	# The traders behind their counters (owner's picks, TraderLooks.PICKED), each busy with their own thing.
	var spots := level.get_node_or_null("Traders") as Node3D
	if spots != null:
		for spot_node: Node in spots.get_children():
			var stand := spot_node as Node3D
			_add("trader_" + String(stand.name), stand.position, stand.basis.z, TraderLooks.look(String(stand.name)))
	_crew(level)
	_props()


## One of them at `at` (on the floor), facing away from `back` (the model faces its -z).
func _add(id: String, at: Vector3, back: Vector3, look := {}) -> void:
	var model := CHARACTER_MODEL.instantiate()
	model.set_script(PIXEL_MODEL_SCRIPT)
	(model as PixelModel).randomize_outfit = false
	model.name = id.capitalize().replace(" ", "")
	add_child(model)
	(model as PixelModel).pick_outfit(look if not look.is_empty() else TraderLooks.CREW[id])
	model.position = at
	model.rotation.y = atan2(back.x, back.z)
	model.add_to_group(HideoutDoors.PEOPLE)   # (doors open for them)
	var gun := model.get_node_or_null("Gun") as Node3D
	if gun != null:
		gun.visible = false
	var pose := BodyPose.new(model)
	pose.armed = false
	members.append({"id": id, "model": model, "pose": pose, "phase": _dice.randf() * TAU, "look": 0.0,
		"next": _dice.randf_range(1.0, 6.0), "nod": 0.0, "near": false})
	if id.begins_with("trader_"):   # (0.36.40: their own idles, hands placed where they really are)
		members[-1]["idle"] = TraderIdle.new(id.trim_prefix("trader_"), model, pose, _dice)
	var tag := Marker3D.new()
	tag.name = "NameTag"
	tag.add_to_group(Effects.WORLD_LABELS)
	tag.set_meta("label_kind", "crew")
	tag.set_meta("label_text", "")
	model.add_child(tag)
	members[-1]["tag"] = tag


## The hideout's walkable area (one, shared with the pet), made the first time it's asked for.
static func walkable(world: Node) -> NavigationRegion3D:
	var region := world.get_node_or_null("Walkable") as NavigationRegion3D
	if region == null:
		region = NavigationRegion3D.new()
		region.name = "Walkable"
		region.navigation_mesh = NAV
		world.add_child(region)
	return region


## The things to do (from the hideout level: its Life metadata, its seats, the stations, the range and the den), then
## the crew, each starting at their favourite.
func _crew(level: Node3D) -> void:
	var life := level.get_node_or_null("Life") as Node3D
	var seats := level.get_node_or_null("Seats") as Node3D
	if life != null and life.has_meta(&"bed"):
		var head: Vector3 = life.get_meta(&"bed_head")
		_act("sleep", "sleep", (life.get_meta(&"bed") as Vector3) - head * 0.75, head, Vector2(50, 120))   # (lying: +z to the pillow)
	if life != null and life.has_meta(&"tv"):
		_tv = life.get_meta(&"tv")
	if life != null and life.has_meta(&"steam"):
		var stove: Vector3 = life.get_meta(&"steam")
		var out: Vector3 = life.get_meta(&"fire_dir", Vector3.LEFT)
		_act("cook", "cook", Vector3(stove.x, 0.0, stove.z) + out * 0.85, out, Vector2(30, 70))
	if seats != null:   # (a seat's marker looks the way you face; they sit 0.46 m under it)
		for row: Array in [["cards_a", "cards", "Seat0"], ["cards_b", "cards", "Seat2"], ["eat_a", "eat", "Seat5"],
				["eat_b", "eat", "Seat11"], ["tv_a", "tv", "Seat12"], ["tv_b", "tv", "Seat13"], ["booth", "lounge", "Seat19"],
				["bar_a", "bar", "Seat15"], ["bar_b", "bar", "Seat17"], ["sofa_a", "lounge", "Seat28"], ["sofa_b", "lounge", "Seat31"]]:
			var seat := seats.get_node_or_null(row[2] as String) as Node3D
			if seat != null:
				_act(row[0], row[1], seat.position - Vector3.UP * 0.46, seat.basis.z, Vector2(35, 90))
				acts[acts.size() - 1]["seat"] = seat
	if life != null and life.has_meta(&"generator"):
		var gen: Vector3 = life.get_meta(&"generator")
		# (0.40.29: on the generator's +z side whichever way it's turned; `generator_dir` is its +x)
		var back: Vector3 = (life.get_meta(&"generator_dir", Vector3.RIGHT) as Vector3).cross(Vector3.UP)
		_act("fix", "fix", Vector3(gen.x, 0.0, gen.z) + back * 0.95, back, Vector2(30, 70))
	if life != null and life.has_meta(&"bag_bottom"):   # (0.36.39: working the gym's bag)
		var bag: Vector3 = life.get_meta(&"bag_bottom")
		_act("gym", "punch", Vector3(bag.x + 0.85, 0.0, bag.z), Vector3.RIGHT, Vector2(30, 80))
	var spot := level.get_node_or_null("Range/Spot") as Node3D
	if spot != null:
		_act("coffee", "coffee", spot.position + Vector3(3.1, 0.0, 1.6), Vector3(0.5, 0.0, 0.8).normalized(), Vector2(25, 60))
	var table := level.get_node_or_null("Stations/war_table") as Node3D
	if table != null:
		_act("war", "war", table.position + Vector3(0.0, 0.0, 2.6), Vector3.BACK, Vector2(25, 60))
	var den := level.get_node_or_null("Hangout") as Node3D
	if den != null:
		_act("den", "stand", den.position, Vector3.BACK, Vector2(30, 70))
	if acts.is_empty():
		return
	_nav_map = walkable(get_parent()).get_navigation_map()
	for a: Dictionary in acts:
		_by.append(a["at"])
	var stations := level.get_node_or_null("Stations")
	if stations != null:
		for station: Node in stations.get_children():
			_by.append((station as Node3D).position)
	for row: Array in CREW:
		var home := act_named(row[1])
		if home.is_empty() or not home["by"].is_empty():
			continue
		_add(row[0], home["at"], Vector3.BACK)
		var m: Dictionary = members[members.size() - 1]
		m["likes"] = row[1]
		m["path"] = PackedVector3Array()
		m["props"] = {}
		m["chill"] = _dice.randi() % 2
		_arrive(m, home)
		m["settle"] = 1.0
		(m["model"] as Node3D).rotation.y = home["turn"]
		m["wait"] = _dice.randf_range(8.0, (home["time"] as Vector2).y)   # (so they don't all get up at once)


func _act(id: String, kind: String, at: Vector3, back: Vector3, time: Vector2) -> void:
	acts.append({"name": id, "kind": kind, "at": at, "turn": atan2(back.x, back.z), "time": time, "seat": null, "by": {}})


## The thing to do called `id`, or {}.
func act_named(id: String) -> Dictionary:
	for a: Dictionary in acts:
		if a["name"] == id:
			return a
	return {}


## What `m` is doing now ({} on the way somewhere).
func doing(m: Dictionary) -> Dictionary:
	if not m.has("act") or not (m["path"] as PackedVector3Array).is_empty() or float(m.get("settle", 1.0)) < 1.0:
		return {}
	return m["act"]


## Done here: somewhere free to go next (their favourite more often), and the walk there.
func _next(m: Dictionary) -> void:
	if not _nav_map.is_valid() or NavigationServer3D.map_get_iteration_id(_nav_map) == 0:
		m["wait"] = 1.0   # (the map isn't ready for the first frame or two)
		return
	var model: Node3D = m["model"]
	var here: Dictionary = m["act"]
	var total := 0.0
	var free: Array[Dictionary] = []
	for a: Dictionary in acts:
		if a != here and a["by"].is_empty() and not _seat_in_use(a):   # (nor the cat's seat)
			free.append(a)
			total += LIKES if a["name"] == m["likes"] else 1.0
	var roll := _dice.randf() * total
	for a: Dictionary in free:
		roll -= LIKES if a["name"] == m["likes"] else 1.0
		if roll > 0.0:
			continue
		var path := route(model.position, a["at"])
		if path.size() < 2 or path[path.size() - 1].distance_to(a["at"]) > 1.6:
			break   # (can't get there from here: try again in a bit)
		m["halts"] = []
		if _dice.randf() < ROUNDABOUT:
			path = _round_by(m, path)
		_leave(m)
		a["by"] = m
		m["act"] = a
		m["path"] = path
		m["stuck"] = 0.0
		m["tries"] = 0
		m["best"] = INF
		if a["seat"] != null:
			(a["seat"] as Node3D).set_meta(&"taken", true)   # (HideoutToys won't sit you on someone)
		_show_props(m, "")
		return
	m["wait"] = _dice.randf_range(3.0, 8.0)


## `path` going round by a place or two picked at random (or as it was, if that's too far). m["halts"] gets how many
## points are left to walk at each of them: that's where they stop for a moment.
func _round_by(m: Dictionary, path: PackedVector3Array) -> PackedVector3Array:
	var from := path[0]
	var to := path[path.size() - 1]
	var legs: Array[PackedVector3Array] = []
	var length := 0.0
	for k in _dice.randi_range(1, 2):
		var aside := Vector3.FORWARD.rotated(Vector3.UP, _dice.randf() * TAU) * _dice.randf_range(0.6, 1.8)
		var leg := route(from, _by[_dice.randi() % _by.size()] + aside)
		if leg.size() < 2:
			continue
		legs.append(leg)
		length += _left(leg[0], leg)
		from = leg[leg.size() - 1]
	var last := route(from, to)
	if legs.is_empty() or last.size() < 2 or last[last.size() - 1].distance_to(to) > 0.3 \
			or length + _left(last[0], last) > _left(path[0], path) + DETOUR_MOST:
		return path
	legs.append(last)
	var whole := PackedVector3Array()
	var ends: Array[int] = []
	for leg in legs:
		whole.append_array(leg)
		ends.append(whole.size())
	ends.pop_back()   # (the end of the last leg is where they're going)
	m["halts"] = ends.map(func(n: int) -> int: return whole.size() - n)
	return whole


## True if you're sat on this one's seat.
func _seat_in_use(a: Dictionary) -> bool:
	var toys := get_parent().get_node_or_null("Toys") as HideoutToys
	var seat: Node3D = a["seat"]
	return seat != null and (seat.has_meta(&"cat") or (toys != null and toys.seat == seat))


func _leave(m: Dictionary) -> void:
	var a: Dictionary = m.get("act", {})
	if a.is_empty():
		return
	a["by"] = {}
	if a["seat"] != null:
		(a["seat"] as Node3D).remove_meta(&"taken")


## There: steps into place, holds what goes with it, and stays a while (longer at their favourite).
func _arrive(m: Dictionary, a: Dictionary) -> void:
	a["by"] = m
	m["act"] = a
	if a["seat"] != null:
		(a["seat"] as Node3D).set_meta(&"taken", true)
	var model: Node3D = m["model"]
	m["from"] = model.position
	m["from_turn"] = model.rotation.y
	m["settle"] = 0.0
	var time: Vector2 = a["time"]
	m["wait"] = _dice.randf_range(time.x, time.y) * (1.5 if a["name"] == m["likes"] else 1.0)
	m["chill"] = _dice.randi() % 2
	_show_props(m, a["kind"])


## A walkable route from `a` to `b` (both in the hideout's coordinates, like the path it gives back).
func route(a: Vector3, b: Vector3) -> PackedVector3Array:
	var xf := global_transform
	var from := NavigationServer3D.map_get_closest_point(_nav_map, xf * a)
	var to := NavigationServer3D.map_get_closest_point(_nav_map, xf * b)
	var path := NavigationServer3D.map_get_path(_nav_map, from, to, true)
	var back := xf.affine_inverse()
	for k in path.size():
		path[k] = back * path[k]
	return path


## One of the crew this frame: walking, stepping into place, or at it until it's time to move on.
func _live(m: Dictionary, delta: float) -> void:
	var pose: BodyPose = m["pose"]
	var model: Node3D = m["model"]
	var a: Dictionary = m["act"]
	pose.speed = 0.0
	if is_same(m, talking):   # (stood still for you, facing you if they're on their feet)
		if walker != null and (not (m["path"] as PackedVector3Array).is_empty() or not _sat(a)):
			var to := walker.global_position - model.global_position
			model.global_rotation.y = lerp_angle(model.global_rotation.y, atan2(-to.x, -to.z), minf(1.0, delta * 6.0))
		return
	if float(m.get("halt", 0.0)) > 0.0:   # (stopped on the way: a look about)
		m["halt"] = float(m["halt"]) - delta
		model.rotation.y = lerp_angle(model.rotation.y, float(m["halt_turn"]), minf(1.0, delta * 3.0))
		return
	if not (m["path"] as PackedVector3Array).is_empty():
		pose.speed = _walk(m, delta)
		var left := _left(model.position, m["path"])   # (stuck somewhere: give up and pick something else)
		if left < float(m["best"]) - 0.2:
			m["best"] = left
			m["stuck"] = 0.0
		else:
			m["stuck"] = float(m["stuck"]) + delta
		if float(m["stuck"]) > STUCK_AFTER:   # (held up somewhere: find the way again, then just step on over)
			m["stuck"] = 0.0
			m["tries"] = int(m.get("tries", 0)) + 1
			m["halts"] = []
			var again := route(model.position, a["at"]) if int(m["tries"]) < 2 else PackedVector3Array()
			m["path"] = again
			if again.is_empty():
				_arrive(m, a)
		return
	if float(m["settle"]) < 1.0:
		m["settle"] = minf(1.0, float(m["settle"]) + delta / SETTLE)
		var t := smoothstep(0.0, 1.0, float(m["settle"]))
		model.position = (m["from"] as Vector3).lerp(a["at"], t)
		model.rotation.y = lerp_angle(float(m["from_turn"]), float(a["turn"]), t)
		return
	model.rotation.y = lerp_angle(model.rotation.y, float(a["turn"]), minf(1.0, delta * 6.0))   # (back round after a chat)
	m["wait"] = float(m["wait"]) - delta
	if float(m["wait"]) <= 0.0:
		_next(m)


## Sat or lying down at it (they stay as they are to talk).
func _sat(a: Dictionary) -> bool:
	return SAT.has(a["kind"])


## Where `m`'s body is right now, however they're sat, stood or lying: a line from low to the top of the head (world).
## (0.41.55: it used to be the spot under them, which missed the ones sat down and lying in a bunk.)
func body(m: Dictionary) -> PackedVector3Array:
	var pose: BodyPose = m["pose"]
	var neck := pose.joint("Neck")
	var low := pose.joint("Spine").global_position
	if not m.has("act") or not SAT.has(doing(m).get("kind", "")):
		low = (m["model"] as Node3D).global_position + Vector3.UP * 0.4
	return PackedVector3Array([low, neck.global_position + neck.global_basis.y.normalized() * 0.4])


## How far `m` is from you across the floor (to the nearest part of them).
func _away(m: Dictionary) -> float:
	var line := body(m)
	var at := walker.global_position
	var near := Geometry3D.get_closest_point_to_segment(Vector3(at.x, line[0].y, at.z), line[0], line[1])
	return Vector2(near.x - at.x, near.z - at.z).length()


## The one of the crew within `reach` metres you're looking at, give or take `wide` radians (or {}): of several, the one
## you look at most directly. Not through walls. The traders are talked to at their counters instead.
func in_reach(reach := TALK_REACH, wide := TALK_WIDE) -> Dictionary:
	var camera := walker.get(&"camera") as Camera3D if walker != null else null
	if camera == null:
		return {}
	var best := {}
	var best_off := wide
	for m: Dictionary in members:
		if not m.has("act") or absf((m["model"] as Node3D).global_position.y - walker.global_position.y) > 1.2:
			continue
		if _away(m) > reach:
			continue
		var line := body(m)
		var off := UseAim.off(camera, line[0], line[1], UseAim.BODY)
		if off < best_off and _in_sight(camera, line[1], (m["model"] as Node3D).global_position):
			best = m
			best_off = off
	return best


## No wall between you and `at` (their head; `feet` the other end). What they're lying on or stood right up against (the bunk, the stove) doesn't count.
func _in_sight(camera: Camera3D, at: Vector3, feet: Vector3) -> bool:
	var query := PhysicsRayQueryParameters3D.create(camera.global_position, at, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return true
	var by: Vector3 = hit["position"]
	return by.distance_to(Geometry3D.get_closest_point_to_segment(by, feet, at)) < RIGHT_BY


## Are you looking at `id` (0.41.46, owner: the talk boxes "only show up when u look at them")? Your view passes within
## `wide` metres of their body.
func looked_at(id: String, camera: Camera3D, wide := 0.6) -> bool:
	for m: Dictionary in members:
		if m["id"] != id:
			continue
		var line := body(m)
		var eye := camera.global_position
		var near := Geometry3D.get_closest_points_between_segments(eye, eye - camera.global_basis.z * 6.0, line[0], line[1])
		return near[0].distance_to(near[1]) < wide
	return false


## Talks to `m`: they stop and say their next line. Returns [name, line].
func talk(m: Dictionary) -> Array:
	if not is_same(m, talking):
		stop_talking()
		talking = m
		if String((m["act"] as Dictionary)["kind"]) not in ["coffee", "cards", "eat", "tv", "bar", "lounge"]:
			_show_props(m, "")
	_talk_left = TALK_TIME
	return line_of(String(m["id"]))


## [name, the next of their lines] (each in turn, from a random start).
func line_of(id: String) -> Array:
	var lines := CrewTalk.lines(id)
	var k: int = _said.get(id, 0 if id == "roam_a" else _dice.randi() % lines.size())
	_said[id] = k + 1
	return [CrewTalk.name_of(id), lines[k % lines.size()]]


## Back to what they were doing.
func stop_talking() -> void:
	if talking.is_empty():
		return
	var m := talking
	talking = {}
	m.erase("hands")
	m["wait"] = maxf(float(m.get("wait", 0.0)), 2.0)
	if (m["path"] as PackedVector3Array).is_empty() and float(m.get("settle", 1.0)) >= 1.0:
		_show_props(m, (m["act"] as Dictionary)["kind"])


## Names over heads: only close by, and not through walls.
func _name_tags() -> void:
	var space := get_world_3d().direct_space_state if is_inside_tree() else null
	var camera := get_viewport().get_camera_3d() if is_inside_tree() else null
	for m: Dictionary in members:
		var tag: Marker3D = m["tag"]
		var at := (m["pose"] as BodyPose).joint("Neck").global_position + Vector3.UP * 0.55
		tag.global_position = at
		var text := ""
		if camera != null and space != null and camera.global_position.distance_to(at) < NAME_REACH:
			var query := PhysicsRayQueryParameters3D.create(camera.global_position, at, 1)
			if space.intersect_ray(query).is_empty():
				text = CrewTalk.name_of(String(m["id"]))
		tag.set_meta("label_text", text)


## How far they still have to walk along `path` from `at` (0.40.25: it was the straight line to the end, so a path
## round a wall that took 3 s without getting nearer counted as stuck, and the second time they slid to their spot
## through the wall).
static func _left(at: Vector3, path: PackedVector3Array) -> float:
	if path.is_empty():
		return 0.0
	var total := Vector2(path[0].x - at.x, path[0].z - at.z).length()
	for k in range(1, path.size()):
		total += path[k - 1].distance_to(path[k])
	return total


## Walking along their path (the feet on the walkable area: it sits a cell above the floor).
func _walk(m: Dictionary, delta: float) -> float:
	var path: PackedVector3Array = m["path"]
	var model: Node3D = m["model"]
	var step := WALK_SPEED * delta
	var dodge: Vector3 = m.get("dodge", Vector3.ZERO)   # (off their path to give you room: taken off, walked, put back)
	model.position -= dodge
	while path.size() > 0 and step > 0.0:
		var goal := path[0] - Vector3.UP * 0.12
		var to := goal - model.position
		var flat := Vector2(to.x, to.z).length()
		if flat <= step:
			model.position = goal
			step -= flat
			path.remove_at(0)
			var halts: Array = m.get("halts", [])
			if not halts.is_empty() and path.size() <= int(halts[0]):
				halts.pop_front()
				m["halt"] = _dice.randf_range(HALT.x, HALT.y)
				m["halt_turn"] = model.rotation.y + _dice.randf_range(-1.6, 1.6)
				break
			continue
		model.position += to / maxf(to.length(), 0.001) * step
		step = 0.0
		var want := atan2(-to.x, -to.z)   # (the model faces its -z: its back to where it came from)
		model.rotation.y = lerp_angle(model.rotation.y, want, minf(1.0, delta * 10.0))
	m["path"] = path
	if path.is_empty():
		m["dodge"] = Vector3.ZERO
		_arrive(m, m["act"])
		return 0.0
	m["dodge"] = dodge.move_toward(_room(model.position, path[0]), delta * 1.5)
	model.position += m["dodge"]
	return WALK_SPEED


## How far off their path someone at `at` walking toward `goal` steps to keep ROOM from you (sideways only, at most
## DODGE_MOST; to their right if you're dead ahead).
func _room(at: Vector3, goal: Vector3) -> Vector3:
	if walker == null:
		return Vector3.ZERO
	var you := walker.global_position - global_position
	var off := Vector3(at.x - you.x, 0.0, at.z - you.z)
	if off.length() > ROOM + 1.0:
		return Vector3.ZERO
	var ahead := Vector3(goal.x - at.x, 0.0, goal.z - at.z).normalized()
	var side := ahead.cross(Vector3.UP)
	var aside := off.dot(side)
	var dir := side if aside > 0.0 or (absf(aside) < 0.05) else -side
	if off.dot(ahead) > 0.6:   # (already past you)
		return Vector3.ZERO
	return dir * clampf(ROOM - absf(aside), 0.0, DODGE_MOST)


## Only what goes with `kind` shows in their hands (a spoon eating or cooking, the wrench, a mug, their cards, a pad).
func _show_props(m: Dictionary, kind: String) -> void:
	var want: String = HELD.get(kind, "")
	var props: Dictionary = m["props"]
	for key: String in props:
		for box: Node3D in props[key]:
			box.visible = key == want


## What they hold or have in front of them: the cook's ladle, the mechanic's wrench, a mug, a hand of cards, a game pad,
## a spoon; the pile of cards on the mess table and the games console under the TV. The held ones follow the hands
## (where the arm really got to, see _carry).
func _props() -> void:
	for m: Dictionary in members:
		if m.has("props"):   # (the crew: everything they might hold, shown by what they're doing)
			var model: Node3D = m["model"]
			var props: Dictionary = m["props"]
			var spoon := _part(model, Vector3(0.022, 0.022, 0.26), Color(0.5, 0.5, 0.52))
			_part(spoon, Vector3(0.06, 0.02, 0.06), Color(0.5, 0.5, 0.52)).position = Vector3(0, 0, -0.14)
			props["spoon"] = [_held(spoon, "R", Vector3(0, 0.01, -0.09), Vector3(-25, 0, 0))]
			var wrench := _part(model, Vector3(0.03, 0.025, 0.26), Color(0.55, 0.56, 0.58))
			_part(wrench, Vector3(0.07, 0.03, 0.04), Color(0.55, 0.56, 0.58)).position = Vector3(0, 0, -0.13)
			props["wrench"] = [_held(wrench, "R", Vector3(0, 0.0, -0.1), Vector3(-10, 0, 0))]
			var mug := _part(model, Vector3(0.1, 0.12, 0.1), Color(0.85, 0.85, 0.8))   # (the hands are big blocks: so is the mug)
			_part(mug, Vector3(0.025, 0.06, 0.04), Color(0.85, 0.85, 0.8)).position = Vector3(0.06, 0, 0)
			_part(mug, Vector3(0.084, 0.004, 0.084), Color(0.3, 0.2, 0.12)).position = Vector3(0, 0.059, 0)
			props["mug"] = [_held(mug, "R", Vector3(-0.1, 0.04, -0.04))]
			props["cards"] = []
			for sx: float in [-1.0, 1.0]:   # (a fan of cards up out of each fist, faces to them)
				var fan := _part(model, Vector3(0.16, 0.16, 0.012), Color(0.92, 0.9, 0.84))
				_part(fan, Vector3(0.03, 0.03, 0.004), Color(0.75, 0.15, 0.15)).position = Vector3(-0.05, 0.05, 0.007)
				props["cards"].append(_held(fan, "L" if sx < 0 else "R", Vector3(sx * -0.03, 0.12, -0.02), Vector3(25, 0, sx * -12.0)))
			var pad := _part(model, Vector3(0.3, 0.045, 0.12), Color(0.16, 0.16, 0.18))   # (the pad: grips, a d-pad, buttons)
			for sx: float in [-1.0, 1.0]:
				_part(pad, Vector3(0.07, 0.05, 0.1), Color(0.16, 0.16, 0.18)).position = Vector3(sx * 0.13, -0.008, 0.05)
			_part(pad, Vector3(0.05, 0.012, 0.016), Color(0.4, 0.4, 0.43)).position = Vector3(-0.07, 0.025, -0.01)
			_part(pad, Vector3(0.016, 0.012, 0.05), Color(0.4, 0.4, 0.43)).position = Vector3(-0.07, 0.025, -0.01)
			for k in 3:
				_part(pad, Vector3(0.022, 0.012, 0.022), [Color(0.85, 0.2, 0.2), Color(0.25, 0.65, 0.3), Color(0.25, 0.45, 0.85)][k]).position = Vector3(0.05 + 0.028 * k, 0.025, -0.015 * (k % 2))
			props["pad"] = [_held(pad, "", Vector3(0, 0.05, -0.07), Vector3(30, 0, 0))]
			_show_props(m, (m["act"] as Dictionary)["kind"])
	var a := act_named("cards_a")
	var b := act_named("cards_b")
	if not a.is_empty() and not b.is_empty():   # (the pile between them, and a few cards played)
		var mid: Vector3 = ((a["at"] as Vector3) + (b["at"] as Vector3)) / 2.0
		var table := Vector3(mid.x, 0.78, mid.z)
		_box(self, Vector3(0.09, 0.04, 0.12), table, Color(0.75, 0.2, 0.18))
		for k in 4:
			_box(self, Vector3(0.09, 0.006, 0.12), table + Vector3(0.18 + k * 0.05, -0.017, 0.02 * (k % 2)), Color(0.93, 0.91, 0.86),
				Vector3(0, 20.0 * k - 30.0, 0))
	if _tv != Vector3.INF:   # (owner, 2026-12-13: on the couch "they're not even holding controllers": a console to go with them)
		var console := _box(self, Vector3(0.3, 0.07, 0.22), Vector3(_tv.x + 0.42, 0.035, _tv.z - 0.1), Color(0.13, 0.13, 0.15), Vector3(0, 6, 0))
		_part(console, Vector3(0.012, 0.012, 0.012), Color(0.3, 0.9, 0.4)).position = Vector3(0.155, 0.02, 0.08)
		_part(console, Vector3(0.006, 0.03, 0.12), Color(0.25, 0.25, 0.28)).position = Vector3(0.152, 0.0, -0.03)


## `node` is carried in the `side` hand ("" for both: between them), at `offset` from the hand and turned `turn`
## (degrees, the body's way).
func _held(node: Node3D, side: String, offset: Vector3, turn := Vector3.ZERO) -> Node3D:
	node.set_meta(&"hand", [side, offset, turn])
	return node


## Where the `side` hand really is (the end of its forearm), in the body's space.
static func hand_at(m: Dictionary, side: String) -> Vector3:
	var pose: BodyPose = m["pose"]
	return (m["model"] as Node3D).to_local(pose.joint("Elbow" + side).global_transform * Vector3(0, -BodyPose.REACH, 0))


## The held things go to the hands, wherever the arms got to.
func _carry(m: Dictionary) -> void:
	var props: Dictionary = m["props"]
	for key: String in props:
		for node: Node3D in props[key]:
			if not node.visible:
				continue
			var spec: Array = node.get_meta(&"hand")
			var at: Vector3 = (hand_at(m, "L") + hand_at(m, "R")) / 2.0 if spec[0] == "" else hand_at(m, spec[0])
			node.position = at + spec[1]
			node.rotation_degrees = spec[2]


func _part(parent: Node3D, size: Vector3, colour: Color) -> MeshInstance3D:
	return _box(parent, size, Vector3.ZERO, colour)


func _box(parent: Node3D, size: Vector3, at: Vector3, colour: Color, turn := Vector3.ZERO) -> MeshInstance3D:
	var box := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	var material := StandardMaterial3D.new()
	material.albedo_color = colour
	material.roughness = 1.0
	mesh.material = material
	box.mesh = mesh
	box.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(box)
	box.position = at
	box.rotation_degrees = turn
	return box


## The poses here were written with elbows bending the wrong way (owner, 0.34.1: "that guy's arm is backwards"): on
## the character models a positive elbow bend brings the forearm forward, so their elbow angles are flipped here.
static func _elbows(p: Dictionary) -> Dictionary:
	for key: String in ["ElbowL", "ElbowR"]:
		if p.has(key):
			var a: Vector3 = p[key]
			p[key] = Vector3(-a.x, a.y, a.z)
	return p


func _process(delta: float) -> void:
	_time += delta
	if not talking.is_empty():
		_talk_left -= delta
		if _talk_left <= 0.0 or (walker != null and _away(talking) > TALK_AWAY):
			stop_talking()
	_name_tags()
	for m: Dictionary in members:
		if m.has("act"):
			_live(m, delta)
		_pose(m, delta)
		m["next"] = float(m["next"]) - delta
		if float(m["next"]) <= 0.0:
			_sound(m)


## Their sounds, heard only close by: snoring, the wrench on the generator.
func _sound(m: Dictionary) -> void:
	var model: Node3D = m["model"]
	match doing(m).get("kind", ""):
		"sleep":
			m["next"] = SNORE_EVERY
			WorldSounds.at_soft(self, SNORE, model.global_position + Vector3.UP * 0.3, -14.0, NEAR_SNORE, _dice.randf_range(0.95, 1.05))
		"fix":
			m["next"] = _dice.randf_range(3.0, 9.0)
			WorldSounds.at_soft(self, WRENCH, model.global_position + Vector3(0, 0.6, -0.5), -12.0, NEAR_WRENCH, _dice.randf_range(0.9, 1.1))
		_:
			m["next"] = 2.0


func _pose(m: Dictionary, delta: float) -> void:
	var pose: BodyPose = m["pose"]
	var t := _time + float(m["phase"])
	var kind := String(m["id"])   # (the traders: their own thing; the crew: what they're doing, or walking)
	if m.has("act"):
		kind = doing(m).get("kind", "walk")
		if is_same(m, talking) and not _sat(m["act"]) and kind != "coffee":
			kind = "talk"   # (up off their knee, guard down, one hand going)
	match kind:
		"sleep":   # on their back, one arm across the chest, head to one side, breathing slow
			var breath := sin(t * TAU / SNORE_EVERY)
			var p := {"hips_pos": Vector3(0, 0.12, 0.62), "hips_rot": Vector3(90, 0, 0), "Spine": Vector3(2.0 * breath, 0, 0),
				"Neck": Vector3(0, 28, 0), "ArmL": Vector3(35, 0, 30), "ElbowL": Vector3(-95, 0, 0),
				"ArmR": Vector3(0, 0, 10), "ElbowR": Vector3(-10, 0, 0), "LegL": Vector3(0, 0, -6),
				"LegR": Vector3(4, 0, 8), "KneeR": Vector3(-14, 0, 0)}
			pose._apply(_elbows(p))
			var chest := pose.joint("Spine").global_transform   # (the hand resting on the chest, not sunk into it)
			reach_clear(pose, "L", chest * Vector3(-0.14, 0.42, -0.36), chest.basis * Vector3(-1, 0, -0.4),
				m.get_or_add("clear", {}))
			_carry(m)
			return
		"cards", "eat", "tv", "bar", "lounge":   # sat down: the legs, then the hands go where they're put
			pose._apply({"hips_pos": Vector3(0, 0.52, 0.02), "LegL": Vector3(78, 0, -4), "KneeL": Vector3(-82, 0, 0),
				"LegR": Vector3(78, 0, 4), "KneeR": Vector3(-82, 0, 0)})
		_:   # the rest stand or kneel: BodyPose does the legs, the breathing and the feet
			pose.crouch = 1.0 if kind == "fix" else 0.0
			pose.update(delta)
	if m.has("idle"):   # the traders (TraderIdle): hands put where they are, the head on top
		var head := {"Neck": (m["idle"] as TraderIdle).update(delta, bool(m["near"]))}
		_look(m, head, delta, 0.8)
		_turn(pose, "Neck", head["Neck"])
		return
	match kind:
		"walk":   # the arms swing as BodyPose has them, a little out from the body so they don't sink into it
			pose.joint("ArmL").rotation.z += deg_to_rad(-7.0)
			pose.joint("ArmR").rotation.z += deg_to_rad(7.0)
		"punch":   # (0.36.39) guard up, jabs left and right in bursts, a breather between; the bag takes each one
			var burst := 1.0 if sin(t * 0.5) > -0.4 else 0.0
			var jl := burst * maxf(0.0, sin(t * 7.0)) ** 6.0
			var jr := burst * maxf(0.0, -sin(t * 7.0)) ** 6.0
			var arms := _elbows({"ArmL": Vector3(50 + 38.0 * jl, 0, -14 + 10.0 * jl), "ElbowL": Vector3(-120 + 112.0 * jl, 0, 0),
				"ArmR": Vector3(50 + 38.0 * jr, 0, 14 - 10.0 * jr), "ElbowR": Vector3(-120 + 112.0 * jr, 0, 0)})
			for key: String in arms:
				_turn(pose, key, arms[key])
			pose.joint("Spine").rotation += Vector3(deg_to_rad(6.0), deg_to_rad(8.0 * (jl - jr)), 0)
			_jab(m, maxf(jl, jr))
	if kind == "walk" or kind == "punch":
		m.erase("hands")
		var neck := {"Neck": Vector3(-6, 0, 0) if kind == "punch" else Vector3.ZERO}
		_look(m, neck, delta, 0.6 if kind == "walk" else 1.0)
		_turn(pose, "Neck", neck["Neck"])
		_carry(m)
		return
	_hands(m, kind, t, delta)
	_carry(m)


## Where `m`'s hands, elbows, chest and head want to be doing `kind` (hands and elbows in the body's space: x right,
## y up from the floor, -z ahead), worked out from where their shoulders and neck are now.
func _want(m: Dictionary, kind: String, t: float) -> Dictionary:
	var pose: BodyPose = m["pose"]
	var model: Node3D = m["model"]
	var sl := model.to_local(pose.joint("ArmL").global_position)
	var sr := model.to_local(pose.joint("ArmR").global_position)
	var mouth := model.to_local(pose.joint("Neck").global_position) + Vector3(0, 0.12, -0.27)
	var hips := model.to_local(pose.joint("Hips").global_position)
	var chest := (sl + sr) / 2.0
	var hang_l := sl + Vector3(0.03, -0.6, 0.02)
	var hang_r := sr + Vector3(-0.03, -0.6, 0.02)
	var w := {"l": hang_l, "r": hang_r, "pole_l": Vector3(-0.4, -0.6, 1), "pole_r": Vector3(0.4, -0.6, 1),
		"spine": Vector3.ZERO, "neck": Vector3.ZERO}
	match kind:
		"tv":   # playing on the console: the pad held in the lap, thumbs going, leaning in when it gets tense
			var tense := smoothstep(0.3, 0.9, sin(t * 0.23))
			var thumb := 0.008 * sin(t * 13.0) * (0.4 + tense)
			var pad := Vector3(0.0, hips.y + 0.22 + 0.04 * tense, chest.z - 0.32 - 0.03 * tense)
			w["l"] = pad + Vector3(-0.15, thumb, 0)
			w["r"] = pad + Vector3(0.15, -thumb, 0)
			w["pole_l"] = Vector3(-1, -0.6, 0.6)
			w["pole_r"] = Vector3(1, -0.6, 0.6)
			w["spine"] = Vector3(4.0 - 14.0 * tense, 3.0 * sin(t * 0.9) * tense, 0)
			w["neck"] = Vector3(4.0 * tense, 0, 0)
		"cards":   # a hand of cards held up in front, now and then one played down on the table
			var play := maxf(0.0, sin(t * 0.7)) ** 8.0
			w["l"] = chest + Vector3(-0.17, -0.3, -0.36)
			w["r"] = chest + Vector3(0.17, -0.3, -0.36).lerp(Vector3(0.24, -0.4, -0.4), play)
			w["pole_l"] = Vector3(-1, -1, 0.3)
			w["pole_r"] = Vector3(1, -1, 0.3)
			w["spine"] = Vector3(-6.0 - 6.0 * play, 0, 0)
			w["neck"] = Vector3(-14, 0, 0)
		"eat":   # the other hand on the table, a spoonful from the bowl now and then
			var bite := smoothstep(0.2, 0.8, sin(t * 0.9))
			var bowl := Vector3(0.12, 0.86, chest.z - 0.45)
			w["l"] = Vector3(-0.24, 0.82, chest.z - 0.4)
			w["r"] = bowl.lerp(mouth + Vector3(0.05, -0.06, -0.12), bite)
			w["pole_l"] = Vector3(-1, -0.4, 0.5)
			w["pole_r"] = Vector3(1, -1, 0.2)
			w["spine"] = Vector3(-12.0 + 4.0 * bite, 0, 0)
			w["neck"] = Vector3(-14.0 + 10.0 * bite, 0, 0)
		"bar", "lounge", "coffee":   # a mug: held low (on the knee sat down, at the chest stood), a sip now and then
			var sip := smoothstep(0.55, 0.85, sin(t * 0.4 + float(m["phase"])))
			var rest := Vector3(0.2, hips.y + 0.22, chest.z - 0.32) if kind != "coffee" else chest + Vector3(0.12, -0.3, -0.3)
			w["r"] = rest.lerp(mouth + Vector3(0.04, -0.05, -0.1), sip)
			w["pole_r"] = Vector3(1, -1, 0.3)
			if kind == "coffee":   # (the other hand warming on the mug till it goes up)
				w["l"] = (chest + Vector3(-0.02, -0.32, -0.32)).lerp(hang_l, sip)
				w["pole_l"] = Vector3(-1, -1, 0.3)
			else:   # (the other hand on the thigh)
				w["l"] = Vector3(-0.22, hips.y + 0.2, chest.z - 0.28)
				w["pole_l"] = Vector3(-1, -0.5, 0.5)
			w["spine"] = Vector3(8 if kind == "lounge" else 0, 0, 0)
			w["neck"] = Vector3(10.0 * sip, 0, 0)
		"cook":   # stirring the pot on the stove, the other hand on the hip
			w["r"] = Vector3(0.12 + 0.05 * cos(t * 3.0), 1.02, chest.z - 0.42 + 0.05 * sin(t * 3.0))
			w["pole_r"] = Vector3(1, -0.6, 0.4)
			w["l"] = Vector3(-0.36, hips.y + 0.36, 0.0)
			w["pole_l"] = Vector3(-1, 0, 0.5)
			w["spine"] = Vector3(-14, 0, 0)
			w["neck"] = Vector3(-24, 0, 0)
		"fix":   # down at the generator, one hand steadying, the wrench turning
			var turn := sin(t * 4.0)
			w["l"] = chest + Vector3(-0.12, -0.12, -0.45)
			w["r"] = chest + Vector3(0.2 + 0.04 * turn, -0.05 + 0.05 * turn, -0.48)
			w["pole_l"] = Vector3(-1, -0.6, 0.2)
			w["pole_r"] = Vector3(1, -0.6, 0.2)
			w["neck"] = Vector3(-14, 0, 0)
		"war":   # leant on the war table with both hands over the map, now and then pointing something out
			var point := smoothstep(0.4, 0.9, sin(t * 0.3))
			w["l"] = Vector3(-0.3, 0.98, chest.z - 0.42)
			w["r"] = Vector3(0.28, 0.98, chest.z - 0.42).lerp(Vector3(0.14, 1.04, chest.z - 0.5), point)
			w["pole_l"] = Vector3(-1, -0.4, 0.6)
			w["pole_r"] = Vector3(1, -0.4, 0.6)
			w["spine"] = Vector3(-20.0 - 4.0 * point, 0, 0)
			w["neck"] = Vector3(-22, 20.0 * sin(t * 0.2), 0)
		"talk":   # talking to you: one hand going
			var chat := sin(t * 3.1)
			w["r"] = chest + Vector3(0.22 + 0.05 * chat, -0.34 + 0.07 * chat, -0.34)
			w["pole_r"] = Vector3(1, -1, 0.4)
			w["neck"] = Vector3(5.0 * sin(t * 2.0), 0, 0)
		"stand":   # stood about: arms folded or hands on hips; talking with a hand if someone's there to talk to
			if _company(m):
				var talk := sin(t * 1.7)
				w["r"] = chest + Vector3(0.2 + 0.05 * talk, -0.36 + 0.06 * talk, -0.32)
				w["pole_r"] = Vector3(1, -1, 0.4)
				w["neck"] = Vector3(6.0 * sin(t * 0.9), 0, 0)
			elif int(m["chill"]) == 0:
				w["l"] = chest + Vector3(0.02, -0.2, -0.3)
				w["r"] = chest + Vector3(-0.02, -0.16, -0.33)
				w["pole_l"] = Vector3(-1, -0.4, -0.3)
				w["pole_r"] = Vector3(1, -0.4, -0.3)
				w["neck"] = Vector3(0, 15.0 * sin(t * 0.35), 0)
			else:
				w["l"] = Vector3(-0.35, hips.y + 0.36, 0.0)
				w["r"] = Vector3(0.35, hips.y + 0.36, 0.0)
				w["pole_l"] = Vector3(-1, 0, 0.5)
				w["pole_r"] = Vector3(1, 0, 0.5)
				w["neck"] = Vector3(-4, 18.0 * sin(t * 0.25), 0)
	return w


## The hands (and the chest and head with them) eased toward where they want to be, then the arms reach there.
func _hands(m: Dictionary, kind: String, t: float, delta: float) -> void:
	var pose: BodyPose = m["pose"]
	var model: Node3D = m["model"]
	var now: Dictionary = m.get("hands", {})
	if not now.is_empty():   # (lean and turn first, so the shoulders the hands are worked out from are where they'll be)
		pose.joint("Spine").rotation += _rad(now["spine"])
	var want := _want(m, kind, t)
	if now.is_empty():
		now = want.duplicate()
		m["hands"] = now
	var k := 1.0 - exp(-HAND_EASE * delta) if delta > 0.0 else 1.0
	for key: String in want:
		now[key] = (now[key] as Vector3).lerp(want[key], k)
	var head := {"Neck": now["neck"]}
	var twist := _look(m, head, delta, 1.0 if kind != "fix" else 0.6, kind != "fix")
	pose.joint("Spine").rotation.y += deg_to_rad(twist)
	for side: String in ["L", "R"]:   # (never past arm's length from where the shoulder ended up: 0.40.18, a hand
		var key := side.to_lower()   # put out of reach left the arm straight and the hand short of its prop)
		var shoulder := model.to_local(pose.joint("Arm" + side).global_position)
		var out := (now[key] as Vector3) - shoulder
		now[key] = shoulder + out.limit_length(HAND_REACH)
	var to := model.global_transform
	var b := model.global_basis
	var clear: Dictionary = m.get_or_add("clear", {})
	reach_clear(pose, "L", to * (now["l"] as Vector3), b * (now["pole_l"] as Vector3), clear)
	reach_clear(pose, "R", to * (now["r"] as Vector3), b * (now["pole_r"] as Vector3), clear)
	_turn(pose, "Neck", head["Neck"])


## BodyPose._reach, with the arm kept out of the chest (see CHEST). `memo` keeps each arm's last swing between frames
## (the full search runs only when that one cuts in, or now and then to ease back toward the pole asked for).
static func reach_clear(pose: BodyPose, side: String, target: Vector3, pole: Vector3, memo: Dictionary) -> void:
	var spine := pose.joint("Spine")
	var chest := spine.global_transform
	var into := chest.affine_inverse()
	var shoulder := into * pose.joint("Arm" + side).global_position
	var hand := into * target
	var pole_in := (into.basis * pole).normalized()
	var box := CHEST.grow(ARM_HALF)
	var sx := -1.0 if side == "L" else 1.0
	if box.has_point(hand) and hand.y < CHEST.end.y:   # (a hand in the chest: out the shorter way, to its front or its
		# own side, e.g. on a hip; one up at the chin or collar is left where it is)
		var to_front := hand.z - (box.position.z - 0.01)
		var to_side := (box.end.x + 0.01 - hand.x) if sx > 0.0 else (hand.x - box.position.x + 0.01)
		if to_side < to_front:
			hand.x += sx * to_side
		else:
			hand.z -= to_front
	var last: Vector2 = memo.get(side, Vector2.ZERO)   # (x: the elbow's swing, degrees; y: how far the hand went out)
	var tick := int(memo.get(side + "_t", memo.size() * 3)) + 1
	memo[side + "_t"] = tick
	var pick := last
	var cut := _cut(shoulder, _out(hand, last.y, sx), pole_in, last.x, box)
	var was: float = memo.get(side + "_cut", 0.0)   # (searched again every SEARCH_EVERY frames, or at once if it got worse)
	if (cut > was + 0.02) or (tick % SEARCH_EVERY == 0 and (cut > 0.0 or last != Vector2.ZERO)):
		var best := cut + _cost(last)
		for push: float in PUSHES:
			if _cost(Vector2(0.0, push)) >= best:
				break
			for a: float in SWINGS:
				var at := Vector2(a, push)
				var score := _cost(at)
				if score >= best:
					continue
				score += _cut(shoulder, _out(hand, push, sx), pole_in, a, box)
				if score < best - 0.0001:
					best = score
					pick = at
		cut = best - _cost(pick)
	memo[side] = pick
	memo[side + "_cut"] = cut
	hand = _out(hand, pick.y, sx)
	hand = shoulder + (hand - shoulder).limit_length(HAND_REACH)
	memo[side + "_at"] = chest * hand   # (where the hand really went, for the smoke test)
	var dir := (hand - shoulder).normalized()
	var turned := pole_in.rotated(dir, deg_to_rad(pick.x)) if dir.length_squared() > 0.5 else pole_in
	pose._reach(side, chest * hand, chest.basis * turned)


## A hand moved `push` metres further out in front of the chest, and half that toward its own side (`side` -1 for the
## left, +1 for the right): a hand across the body is what pulls an arm through the chest.
static func _out(hand: Vector3, push: float, side := 0.0) -> Vector3:
	return hand + Vector3(side * push * 0.5, 0.0, -push)


## What a way out of the chest costs, as metres of arm cut in: a swing of the elbow, then moving the hand out.
static func _cost(at: Vector2) -> float:
	return absf(at.x) * 0.0004 + at.y * 0.5


## How deep (summed over points along it, metres) an arm from `shoulder` to `hand`, its elbow toward `pole` swung
## `swing` degrees round the shoulder-to-hand line, cuts into `box` (all in the chest's space).
static func _cut(shoulder: Vector3, hand: Vector3, pole: Vector3, swing: float, box: AABB) -> float:
	var to := hand - shoulder
	if to.length_squared() < 0.0001:
		return 0.0
	var a := BodyPose.UPPER
	var b := BodyPose.REACH
	var d := clampf(to.length(), absf(a - b) + 0.01, a + b - 0.001)
	var dir := to.normalized()
	var p := pole.rotated(dir, deg_to_rad(swing))
	var out := p - dir * p.dot(dir)
	if out.length_squared() < 0.0001:
		return 0.0
	out = out.normalized()
	var cos_a := (a * a + d * d - b * b) / (2.0 * a * d)
	var elbow := shoulder + dir * a * cos_a + out * a * sqrt(maxf(1.0 - cos_a * cos_a, 0.0))
	var end := shoulder + dir * d
	var total := 0.0
	for i in 6:   # (the upper arm from a little out of the shoulder, which sits into the chest's side anyway)
		total += _depth(box, shoulder.lerp(elbow, 0.45 + 0.11 * i))
	for i in 6:
		total += _depth(box, elbow.lerp(end, 0.2 * i))
	return total


static func _depth(box: AABB, p: Vector3) -> float:
	if not box.has_point(p):
		return 0.0
	var e := box.end   # (a few centimetres in does not show: the arm sits that far into the shoulder anyway)
	return maxf(0.0, -0.035 + minf(minf(minf(p.x - box.position.x, e.x - p.x), minf(p.y - box.position.y, e.y - p.y)),
		minf(p.z - box.position.z, e.z - p.z)))


static func _rad(a: Vector3) -> Vector3:
	return Vector3(deg_to_rad(a.x), deg_to_rad(a.y), deg_to_rad(a.z))


func _turn(pose: BodyPose, joint: String, degrees: Vector3) -> void:
	var node := pose.joint(joint)
	if node != null:
		node.rotation = _rad(degrees)


## The boxer's fist reaching the bag (0.36.39): one hit per jab, as it lands.
func _jab(m: Dictionary, reach: float) -> void:
	if reach > 0.95 and not m.get("jabbed", false):
		m["jabbed"] = true
		for node: Node in RaidScope.nodes(self, &"punching_bag"):
			(node as PunchingBag).punch((m["model"] as Node3D).global_position + Vector3.UP * 1.3, 0.35)
	elif reach < 0.3:
		m["jabbed"] = false


## True if one of the others is doing something close by (someone to talk to).
func _company(m: Dictionary) -> bool:
	var at := (m["model"] as Node3D).position
	for other: Dictionary in members:
		if other != m and other.has("act") and not doing(other).is_empty() and (other["model"] as Node3D).position.distance_to(at) < 3.0:
			return true
	return false


## Turns `p`'s head toward you when you're near and in front of them (at most `most` of LOOK_MOST, easing there and
## back). The neck takes up to NECK_MOST of it; with `chest`, what's left over is given back (degrees) for the chest
## to turn, else the head stops at NECK_MOST (owner: "the character's necks turned so far").
func _look(m: Dictionary, p: Dictionary, delta: float, most: float, chest := false) -> float:
	var model: Node3D = m["model"]
	var reach := deg_to_rad(LOOK_MOST if chest else NECK_MOST) * most
	# (nobody near: they glance about now and then, owner 0.34.1: "everyone seems still")
	var want := sin(_time * 0.31 + float(m["phase"]) * 3.0) ** 3 * 0.5 * reach
	var close := false
	if walker != null:
		var to := model.to_local(walker.global_position)
		to.y = 0.0
		var angle := atan2(-to.x, -to.z)
		if to.length() < LOOK_REACH and to.length() > 0.3 and absf(angle) < deg_to_rad(120.0):   # (not behind them)
			want = clampf(angle, -reach, reach)
			close = true
	m["look"] = move_toward(float(m["look"]), want, delta * 2.0)
	# The traders nod to you when you come up to the counter.
	var near := close and String(m["id"]).begins_with("trader_")
	if near and not bool(m["near"]):
		m["nod"] = 1.0
	m["near"] = near
	m["nod"] = maxf(0.0, float(m["nod"]) - delta * 1.6)
	if float(m["nod"]) > 0.0:
		var nd: Vector3 = p.get("Neck", Vector3.ZERO)
		p["Neck"] = nd + Vector3(-16.0 * sin(PI * (1.0 - float(m["nod"]))), 0, 0)
	var neck: Vector3 = p.get("Neck", Vector3.ZERO)
	var look := rad_to_deg(float(m["look"]))
	var yaw := clampf(neck.y + look, -NECK_MOST, NECK_MOST)
	p["Neck"] = Vector3(neck.x * (1.0 - absf(yaw) / 90.0), yaw, neck.z)
	return clampf(neck.y + look - yaw, -(LOOK_MOST - NECK_MOST), LOOK_MOST - NECK_MOST) if chest else 0.0
