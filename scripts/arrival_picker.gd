class_name ArrivalPicker
extends RefCounted
## Where a raid's later enemies come in on a map with `arrivals` set (0.43.1, Riptide; owner, 2026-12-30: "make sure they
## spawn like near players still when they do (but still spread across the map to an extent...)" and "careful ... theres
## like vertical distance on the boat too"; "please research the best system for this"). It works the way Left 4 Dead's
## Director, Warframe and Helldivers 2 do it: hidden places in a ring round the players, not a random spot on the map.
## 1. For whom: the players who've had the fewest so far (ones close together count as one), nobody in a fight.
## 2. Never: in sight of a player or of where they could be in a moment (views), near one (too_close: walking distance across decks), or where one just was (FRESH).
## 3. The rest are scored: at most WALK_BEST m to walk from that player, ahead of them, away from other enemies, in a zone and at a
##    spot that hasn't had many. One of the BEST_OF best is drawn, the better the likelier.
## The places are the map's own (EnemySpawner.arrivals, found by tools/arrival_spots.gd). Walking distances are the slow
## part (1 to 4 ms), so step() looks up one a frame, LOOKS at most.

## A walk of up to this many meters to the player it's for scores best; past WALK_FAR it hardly counts as near.
const WALK_BEST := 85.0
const WALK_FAR := 160.0
## What a spot WALK_FAR away still scores; one further off less, one with no way to walk there nothing.
const FAR_SCORE := 0.03
## Within this height it's the same floor (the ship's decks are 4 m apart, the quay and the deck 1.5 m).
const SAME_FLOOR := 3.0
## On another floor an enemy may come in this near (m, straight), if it's min_distance_from_player or more to walk.
const OTHER_FLOOR := 25.0
## Not within FRESH_RANGE m of where a player was in the last FRESH seconds: a room you just cleared stays clear.
const FRESH := 60.0
const FRESH_RANGE := 20.0
## Players within this many meters of each other share their arrivals.
const TOGETHER := 50.0
const BEST_OF := 5
const LOOKS := 24
## It waits this long (s) for a place within WALK_NEAR m, or with everybody in a fight for a calmer moment; then anywhere
## hidden will do. Raiders wait longer: they only come aboard the ship, so it may take you a while to be near one.
const WALK_NEAR := 120.0
const PATIENCE := {"scavs": 20.0, "raiders": 60.0}

var spawner: EnemySpawner
## Player -> how many came in for them.
var _sent_for := {}
## Every place: [Vector3, its zone]. Its number in this list -> how many came in there.
var _places: Array[Array] = []
var _used := {}
## Player -> where they were, once a second: [seconds into the raid, place], oldest first.
var _trails := {}
var _next_note := 0.0
## The search under way.
var _for: Node3D = null
var _todo: Array[int] = []   # (numbers in _places)
var _scored: Array[Array] = []   # [score, number in _places, meters to walk]
var _looked := 0
var _looking := false
## The players this arrival found nothing near yet.
var _tried: Array[Node3D] = []
var _kind := ""
## Kind -> since when an arrival of it has been waiting for a good place.
var _due_since := {}


func _init(its_spawner: EnemySpawner) -> void:
	spawner = its_spawner
	for zone: Dictionary in spawner.zones:
		for at: Vector3 in spawner.arrivals.get(zone.get("name", ""), []):
			_places.append([at, zone])


## Remembers where the players are (call it every tick).
func note(now: float) -> void:
	if now < _next_note:
		return
	_next_note = now + 1.0
	for player in living():
		var trail: Array = _trails.get_or_add(player, [])
		trail.append([now, player.global_position])
		while float(trail[0][0]) < now - FRESH:
			trail.pop_front()


## The players still in the raid.
func living() -> Array[Node3D]:
	var out: Array[Node3D] = []
	for player in RaidScope.nodes(spawner, &"player"):
		if player is Player and not (player as Player).out_of_fight():
			out.append(player as Node3D)
	return out


## A step of the search for a place for an arrival of `kind` ("scavs", "raiders"), now `now` seconds into the raid.
## [Vector3, zone] once there is one, else []: call it again next frame.
func step(kind: String, now: float) -> Array:
	_due_since.get_or_add(kind, now)
	if not _looking:
		_start(kind, now)
		return []
	if not is_instance_valid(_for):
		_looking = false
		return []
	var players := RaidScope.nodes(spawner, &"player")
	var bots := spawner._living_bots()
	var eyes := views()
	for i in 6:   # (most of those that fall away do so before the slow part)
		if _todo.is_empty() or _looked >= LOOKS:
			_looking = false
			return _draw_one(players, bots, eyes, WALK_NEAR if _patient(now) else INF)
		var number: int = _todo.pop_back()
		if _fine(_places[number][0], players, bots, eyes):
			_look_at(number)
			_looked += 1
			break
	return []


func looking() -> bool:
	return _looking


func _start(kind: String, now: float) -> void:
	_kind = kind
	_for = _who(now)
	if _for == null:
		return
	_scored.clear()
	_todo.clear()
	_looked = 0
	var reach := WALK_NEAR if _patient(now) else INF
	for number in _places.size():
		var zone: Dictionary = _places[number][1]
		if spawner._gets(zone, kind) and (_places[number][0] as Vector3).distance_to(_for.global_position) < reach:
			_todo.append(number)
	_todo.shuffle()
	if reach == INF:   # (nothing near: the nearest there are; it takes them from the end)
		var from := _for.global_position
		_todo.sort_custom(func(a: int, b: int) -> bool:
			return (_places[a][0] as Vector3).distance_to(from) > (_places[b][0] as Vector3).distance_to(from))
	_looking = true


func _patient(now: float) -> bool:
	return now - float(_due_since[_kind]) < float(PATIENCE[_kind])


## Whose turn it is: the fewest arrivals so far, leaving out anyone in a fight. With everybody in one it's null (wait),
## as long as it's patient.
func _who(now: float) -> Node3D:
	var players := living()
	var calm := players.filter(func(p: Node3D) -> bool: return not _in_a_fight(p))
	if calm.is_empty() and _patient(now):
		return null
	var pool := calm if not calm.is_empty() else players
	if pool.all(func(p: Node3D) -> bool: return _tried.has(p)):
		_tried.clear()
	pool = pool.filter(func(p: Node3D) -> bool: return not _tried.has(p))
	pool.shuffle()
	var best: Node3D = null
	for player: Node3D in pool:
		if best == null or int(_sent_for.get(player, 0)) < int(_sent_for.get(best, 0)):
			best = player
	return best


func _in_a_fight(player: Node3D) -> bool:
	return RaidScope.nodes(spawner, &"enemies").any(func(e: Node) -> bool:
		return e is Scav and (e as Scav).state == Scav.State.ENGAGE and (e as Scav).global_position.distance_to(player.global_position) < TOGETHER)


## Hidden, not too near anyone (all but the walk, see _look_at), nobody just there, nobody standing on it.
func _fine(at: Vector3, players: Array[Node], bots: Array[Node], eyes: Array[Vector3]) -> bool:
	for player: Node3D in players:
		if near(at, player.global_position, spawner.min_distance_from_player):
			return false
	for bot: Node3D in bots:
		if near(at, bot.global_position, EnemySpawner.BOT_CLEAR):
			return false
	for trail: Array in _trails.values():
		for was: Array in trail:
			if at.distance_to(was[1]) < FRESH_RANGE:
				return false
	return spawner._room_round(at) > 2.5 and not seen(at, eyes) and spawner._out_of_bots_sight(at, bots)


## Is `at` too near `other` whatever the walk? `least` m on the same floor, OTHER_FLOOR on another.
static func near(at: Vector3, other: Vector3, least: float) -> bool:
	return at.distance_to(other) < (least if absf(at.y - other.y) < SAME_FLOOR else minf(OTHER_FLOOR, least))


## Where players see from, and could in a moment: their eyes, SIDESTEP m to each side and AHEAD m on the way they're going.
const SIDESTEP := 3.0
const AHEAD := 10.0
func views() -> Array[Vector3]:
	var space := spawner.get_world_3d().direct_space_state
	var out: Array[Vector3] = []
	for player in RaidScope.nodes(spawner, &"player"):
		if not player is Player:
			continue
		var eyes := (player as Player).camera.global_position
		out.append(eyes)
		for step: Vector3 in [Vector3(SIDESTEP, 0, 0), Vector3(-SIDESTEP, 0, 0), Vector3(0, 0, SIDESTEP), Vector3(0, 0, -SIDESTEP),
				_heading(player as Node3D, 3) * AHEAD]:
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(eyes, eyes + step, 1)) if step != Vector3.ZERO else {}
			if not hit.is_empty():   # (a wall in the way: as far as it)
				step = step.limit_length(maxf(0.0, eyes.distance_to(hit.position) - 0.3))
			if step.length() > 0.5:
				out.append(eyes + step)
	return out


## Would one of `eyes` see any of somebody standing `at`: feet, middle or head?
func seen(at: Vector3, eyes: Array[Vector3]) -> bool:
	var space := spawner.get_world_3d().direct_space_state
	for from in eyes:
		for height: float in [0.3, 1.0, 1.7]:
			if space.intersect_ray(PhysicsRayQueryParameters3D.create(from, at + Vector3(0, height, 0), 1)).is_empty():
				return true
	return false


## Meters to walk from `from` to `to` the way the AI goes (stairs and ramps, no ladders); INF if there's no way.
func walk(from: Vector3, to: Vector3) -> float:
	var path := AINav.path(spawner, from, to)
	return AINav.path_length(path) if path.size() > 1 and path[-1].distance_to(to) < 3.0 else INF


## Scores one spot, unless somebody is a short walk from it on another floor.
func _look_at(number: int) -> void:
	var at: Vector3 = _places[number][0]
	for player in living():
		if player != _for and at.distance_to(player.global_position) < spawner.min_distance_from_player \
				and walk(at, player.global_position) < spawner.min_distance_from_player:
			return
	var to := _for.global_position
	var meters := walk(at, to) if at.distance_to(to) < WALK_FAR else INF
	if meters == INF:   # (too far off to look up, or they're up somewhere the AI can't go: a guess will do)
		meters = at.distance_to(to) * 1.5
	if meters < spawner.min_distance_from_player:
		return
	var score := walk_score(meters)
	if meters < WALK_FAR:
		score *= lerpf(0.5, 1.0, (_heading(_for).dot((at - to).normalized()) + 1.0) / 2.0)   # (ahead of them)
	score *= spawner._pull(_places[number][1]) * clampf(spawner._room_round(at) / EnemySpawner.SPREAD, 0.1, 1.0)
	score /= 1.0 + float(_used.get(number, 0))
	_scored.append([score, number, meters])


static func walk_score(meters: float) -> float:
	if meters >= WALK_FAR:
		return FAR_SCORE * WALK_FAR / meters
	return lerpf(1.0, FAR_SCORE, maxf(0.0, meters - WALK_BEST) / (WALK_FAR - WALK_BEST))


## The way they've been going for the last `seconds` (zero if they stayed put).
func _heading(player: Node3D, seconds := 15) -> Vector3:
	var trail: Array = _trails.get(player, [])
	if trail.is_empty():
		return Vector3.ZERO
	var gone: Vector3 = player.global_position - (trail[maxi(0, trail.size() - seconds)][1] as Vector3)
	return gone.normalized() if gone.length() > 5.0 else Vector3.ZERO


## One of the best places ([] if there's none), checked again: the players moved on while it was looking.
func _draw_one(players: Array[Node], bots: Array[Node], eyes: Array[Vector3], farthest: float) -> Array:
	_scored = _scored.filter(func(s: Array) -> bool: return float(s[2]) < farthest)
	_scored.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	var good := _scored.slice(0, BEST_OF)
	while not good.is_empty():
		var total := 0.0
		for s: Array in good:
			total += float(s[0])
		var roll := randf() * total
		var pick := 0
		while pick < good.size() - 1 and roll > float(good[pick][0]):
			roll -= float(good[pick][0])
			pick += 1
		var number: int = good.pop_at(pick)[1]
		if _fine(_places[number][0], players, bots, eyes):
			_note_used(number)
			return _places[number]
	_tried.append(_for)
	return []


func _note_used(number: int) -> void:
	_due_since.erase(_kind)
	_tried.clear()
	_used[number] = int(_used.get(number, 0)) + 1
	for player in living():
		if player.global_position.distance_to(_for.global_position) < TOGETHER:
			_sent_for[player] = int(_sent_for.get(player, 0)) + 1
