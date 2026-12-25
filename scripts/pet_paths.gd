class_name PetPaths
extends RefCounted
## Where the hideout's pet goes (0.41.16, owner: more places and a bunch of different paths, picked at random). Any pet
## can use it: the cat today (HideoutCat). Places are found from the hideout level's own markers (stations, seats, the
## den, the Life node), never fixed coordinates, so moving furniture moves the paths with it. A round is a few places in
## order (that's what makes the paths differ; the way between two places is the walkable area's) and what it does at
## the end. Some end up on top of something (a perch): a free seat, the war table, the foot of the bunk.

## A round isn't picked again while it's one of the last this many.
const NOT_AGAIN := 5
## name -> [places it goes through, what it does there, seconds from-to]. "perch:x" at the end: it hops up on x.
const ROUNDS := {
	"stove nap": [["stove"], "sleep", Vector2(25, 70)],
	"war table": [["war_table"], "groom", Vector2(5, 10)],
	"up on the war table": [["perch:war_table"], "loaf", Vector2(15, 35)],
	"trader inspection": [["meds", "guns", "supplies", "valuables", "ming"], "sit", Vector2(6, 14)],
	"pester Ming": [["war_table", "ming"], "loaf", Vector2(10, 25)],
	"see the medic": [["wardrobe", "meds"], "sit", Vector2(8, 18)],
	"the long way home": [["stash", "war_table", "den", "stove"], "sleep", Vector2(25, 60)],
	"check the stash": [["stash"], "groom", Vector2(5, 10)],
	"workshop": [["workbench", "stash"], "loaf", Vector2(10, 20)],
	"watch the range": [["war_table", "range"], "sit", Vector2(10, 25)],
	"garage": [["workbench", "garage"], "groom", Vector2(6, 12)],
	"the den": [["den"], "loaf", Vector2(15, 40)],
	"gym": [["den", "bag"], "sit", Vector2(8, 16)],
	"by the generator": [["stash", "generator"], "sleep", Vector2(20, 45)],
	"notice boards": [["quests", "stats"], "sit", Vector2(5, 10)],
	"bunk nap": [["perch:bunk"], "sleep", Vector2(30, 80)],
	"couch nap": [["perch:couch"], "sleep", Vector2(25, 70)],
	"booth": [["den", "perch:booth"], "loaf", Vector2(20, 45)],
	"lounge rug": [["lounge"], "loaf", Vector2(20, 50)],
	"lounge sofa": [["war_table", "perch:sofa"], "sleep", Vector2(30, 80)],
	"mess bench": [["perch:bench"], "loaf", Vector2(12, 30)],
}
## Which seats count as what (the level's Seats markers).
const SEATS := {"couch": ["Seat12", "Seat13"], "booth": ["Seat19"], "sofa": ["Seat27", "Seat28", "Seat29", "Seat30", "Seat31", "Seat32"],
	"bench": ["Seat1", "Seat3", "Seat4", "Seat6", "Seat7", "Seat8", "Seat9", "Seat10"]}


## The places on the floor: name -> spot. `walkable` gives the nearest spot it can stand, or INF.
static func spots(level: Node3D, walkable: Callable) -> Dictionary:
	var raw := {}
	var stations := level.get_node_or_null("Stations")
	if stations != null:
		for node: Node in stations.get_children():
			raw[String(node.name)] = (node as Node3D).position
	var den := level.get_node_or_null("Hangout") as Node3D
	if den != null:
		raw["den"] = den.position
	var life := level.get_node_or_null("Life") as Node3D
	if life != null:
		if life.has_meta(&"fire"):
			var fire: Vector3 = life.get_meta(&"fire")
			var out: Vector3 = life.get_meta(&"fire_dir", Vector3.LEFT)
			raw["stove"] = Vector3(fire.x, 0.0, fire.z) + out * 1.0 + out.cross(Vector3.UP) * 0.9
		if life.has_meta(&"generator"):
			var gen: Vector3 = life.get_meta(&"generator")
			raw["generator"] = Vector3(gen.x, 0.0, gen.z)
	var glow := level.get_node_or_null("Glow")   # (0.41.26: the hall's lounge, by its low table)
	if glow != null and not (glow.get(&"stay_lit") as PackedVector3Array).is_empty():
		var table: Vector3 = (glow.get(&"stay_lit") as PackedVector3Array)[0]
		raw["lounge"] = Vector3(table.x + 1.7, 0.0, table.z - 0.9)
	var found := {}
	for key: String in raw:
		var at: Vector3 = walkable.call(raw[key])
		if at != Vector3.INF:
			found[key] = at
	return found


## What it can get up on: {"name", "floor" (where it jumps from), "top", "marker" (the seat, or null)}. `surface` gives
## the height of what's under a point, looking down from so far above it.
static func perches(level: Node3D, walkable: Callable, surface: Callable) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var seats := level.get_node_or_null("Seats")
	if seats != null:
		for kind: String in SEATS:
			for id: String in SEATS[kind]:
				var seat := seats.get_node_or_null(id) as Node3D
				if seat != null:   # (a seat's marker is at its top; the floor's 0.46 under it)
					_perch(out, kind, seat.position, seat.position.y - 0.46, 0.15, seat, walkable, surface)
	var table := level.get_node_or_null("Stations/war_table") as Node3D
	if table != null:   # (in from the near edge, from where one of the crew stands at it)
		var from: Vector3 = walkable.call(table.position + Vector3(0.7, 0.0, 2.6))
		if from != Vector3.INF:
			for k in range(1, 30):
				var at := from + Vector3.FORWARD * (k * 0.1)
				var height: float = surface.call(Vector3(at.x, from.y + 1.0, at.z), 0.6)
				if not is_inf(height) and height - from.y > 0.7:
					at += Vector3.FORWARD * 0.35
					out.append({"name": "war_table", "floor": from, "top": Vector3(at.x, height, at.z), "marker": null})
					break
	var life := level.get_node_or_null("Life") as Node3D
	if life != null and life.has_meta(&"bed"):
		var head: Vector3 = life.get_meta(&"bed_head")
		var bed: Vector3 = (life.get_meta(&"bed") as Vector3) - head * 0.85
		_perch(out, "bunk", bed, 0.0, 0.4, null, walkable, surface)
	return out


static func _perch(out: Array[Dictionary], kind: String, at: Vector3, floor_y: float, above: float, marker: Node3D,
		walkable: Callable, surface: Callable) -> void:
	var height: float = surface.call(at, above)
	var from: Vector3 = walkable.call(Vector3(at.x, floor_y, at.z))
	if is_inf(height) or from == Vector3.INF or height - from.y < 0.2 or height - from.y > 1.3:
		return
	out.append({"name": kind, "floor": from, "top": Vector3(at.x, height, at.z), "marker": marker})


## A round to go on: {"name", "stops" (keys of `places`), "then", "time", "perch" (if it ends on one)}, or {} if
## there's none. `which` asks for that one; otherwise any it hasn't done lately.
static func pick(dice: RandomNumberGenerator, places: Dictionary, on: Array[Dictionary], recent: Array[String],
		which := "") -> Dictionary:
	var open: Array[Dictionary] = []
	for id: String in ROUNDS:
		if (which != "" and id != which) or (which == "" and id in recent):
			continue
		var spec: Array = ROUNDS[id]
		var round_ := {"name": id, "stops": [], "then": spec[1], "time": spec[2]}
		var ok := true
		for stop: String in spec[0]:
			if stop.begins_with("perch:"):
				var choices := on.filter(func(p: Dictionary) -> bool: return p["name"] == stop.trim_prefix("perch:"))
				if choices.is_empty():
					ok = false
					break
				var k := dice.randi() % choices.size()
				var key := "%s %d" % [stop, k]
				places[key] = choices[k]["floor"]
				round_["stops"].append(key)
				round_["perch"] = choices[k]
			elif places.has(stop):
				round_["stops"].append(stop)
		if ok and not (round_["stops"] as Array).is_empty():
			open.append(round_)
	return {} if open.is_empty() else open[dice.randi() % open.size()]
