class_name PmcRoutes
extends RefCounted
## AI PMC routes (0.39.29, owner 2026-11-23: "having a bunch of paths then randomizing between them"): per map, a few
## hand-drawn ways from a spawn area through 2-3 loot places to an extract, kept to the map's edges and cover and
## clear of the scav camps' middles, the snipers' perches and the boss's area. Each point is [x, z] (a turn on the way)
## or [x, z, "Place"] (loot there: the PmcAI place of that name nearest the point). "extract" is the extract's node name.
## The map's height is looked up.
## 0.43.1 (owner 2026-12-29: "Can you randomize the AI loop path? ... the loot in the waterfall is taken"): a bot no longer
## walks one of these from end to end. With 5 AI PMCs on 8 starts, and one route from some starts, the same places were
## emptied in the same order every raid. `mixed` makes it a way of its own out of the legs drawn here: at every point it
## goes on along any leg from there, either way round, and it walks past some places. So it still only walks where these go.

const ROUTES := {
	"Bloxov Frontlines": [
		{"name": "West edge", "points": [[-167, -30], [-160, 0], [-165, 40, "Waterfall"], [-160, 0], [-149, -43, "Shops"], [-150, -80],
			[-155, -112, "School"]], "extract": "TownRoad"},
		{"name": "Big houses", "points": [[-161, -161], [-136, -147, "BigHouse1"], [-118, -150], [-99, -133, "BigHouse2"],
			[-80, -150], [-64, -136, "BigHouse3"]], "extract": "MillLane"},
		{"name": "School run", "points": [[-161, -161], [-160, -130], [-155, -112, "School"], [-149, -43, "Shops"]], "extract": "TownRoad"},
		{"name": "Church", "points": [[29, -157], [24, -128, "Crypt"], [5, -155], [-8, -146, "Church"], [-15, -125],
			[-36, -108, "Grocery"], [-45, -140]], "extract": "MillLane"},
		{"name": "Motel", "points": [[29, -157], [43, -147, "Motel"], [43, -131, "Motel"], [76, -108, "Shed"]], "extract": "FarmRoad"},
		{"name": "Farm", "points": [[161, -161], [144, -143, "Farmhouse"], [120, -160], [93, -139, "Barn"], [43, -147, "Motel"]], "extract": "FarmRoad"},
		{"name": "East edge", "points": [[169, 5], [140, -5, "Cabin3"], [160, 40], [147, 67, "OldHouse3"], [160, 90],
			[153, 104, "Junkyard"], [132, 90, "JunkOffice"]], "extract": "Highway"},
		{"name": "Depot", "points": [[169, 5], [140, -5, "Cabin3"], [120, 40], [103, 66, "Depot"], [87, 111, "Checkpoint"],
			[120, 110]], "extract": "Highway"},
		{"name": "Diner", "points": [[95, 167], [116, 151, "Diner"], [124, 152, "GasStation"], [150, 156, "GasStation"],
			[170, 158, "Garage"]], "extract": "Highway"},
		{"name": "Old houses", "points": [[-7, 93], [27, 94, "OldHouse1"], [10, 110], [-10, 107, "OldHouse6"],
			[-21, 142, "OldHouse7"], [40, 149, "OldHouse8"]], "extract": "SouthRoad"},
		{"name": "Woods", "points": [[-105, 169], [-77, 121, "Cabin1"], [-109, 88, "Campsite"], [-135, 135, "Cabin2"],
			[-133, 149, "Field"]], "extract": "CreekTrail"},
		{"name": "Creek", "points": [[-105, 169], [-135, 135, "Cabin2"], [-150, 100], [-165, 40, "Waterfall"], [-160, 120]], "extract": "CreekTrail"},
	],
	# (0.41.1) The shore, and the ship's upper decks from the two boats: never the lab (Raijin's) or an extract that has to
	# be switched on.
	"Riptide": [
		{"name": "North depot", "points": [[-172, -150], [-138, -142, "Offices"], [-141, -166, "Depot"],
			[-104, -130, "Workshop"], [-103, -119, "Clinic"], [-58, -125, "Shed"]], "extract": "Cove"},
		{"name": "Containers", "points": [[-172, -150], [-150, -119, "Shed"], [-133, -102, "Depot"],
			[-105, -70, "Depot"], [-80, -84, "Depot"], [-60, -111, "Depot"]], "extract": "Cove"},
		{"name": "Harbor Tower", "points": [[-172, -48], [-140, -56, "Depot"], [-111, -25, "Offices"],
			[-96, -11, "Offices"], [-123, 24, "Diner"]], "extract": "RoadOut"},
		{"name": "Terminal", "points": [[-172, -48], [-140, -56, "Depot"], [-133, -102, "Depot"],
			[-103, -119, "Clinic"], [-138, -142, "Offices"]], "extract": "Cove"},
		{"name": "Rail yard", "points": [[-172, 56], [-152, 55, "Railyard"], [-150, 83, "Railyard"],
			[-128, 101, "Shed"], [-111, 92, "Depot"], [-96, 64, "Railyard"]], "extract": "Boathouse"},
		{"name": "Plaza", "points": [[-172, 56], [-152, 55, "Railyard"], [-95, 30, "Garage"],
			[-49, 16, "Offices"], [-75, 14, "Offices"], [-123, 24, "Diner"]], "extract": "RoadOut"},
		{"name": "Fuel depot", "points": [[-62, -137], [-58, -125, "Shed"], [-60, -111, "Depot"],
			[-80, -84, "Depot"], [-103, -119, "Clinic"], [-104, -130, "Workshop"]], "extract": "Cove"},
		{"name": "Quay sheds", "points": [[-62, -137], [-60, -111, "Depot"], [-51, -68, "Depot"],
			[-42, -25, "Depot"], [-49, 16, "Offices"], [-75, 14, "Offices"]], "extract": "RoadOut"},
		{"name": "Fab shed", "points": [[-150, 172], [-152, 127, "Workshop"], [-128, 101, "Shed"],
			[-111, 92, "Depot"], [-103, 106, "Shed"], [-104, 149, "Workshop"]], "extract": "Boathouse"},
		{"name": "South rail", "points": [[-150, 172], [-152, 127, "Workshop"], [-150, 83, "Railyard"],
			[-152, 55, "Railyard"], [-123, 24, "Diner"]], "extract": "RoadOut"},
		{"name": "Barges", "points": [[-20, 124], [7, 121, "Barges"], [-45, 104, "Depot"],
			[-58, 111, "Offices"], [-80, 127, "Garage"]], "extract": "Boathouse"},
		{"name": "Headhouse", "points": [[-20, 124], [-45, 104, "Depot"], [-67, 64, "Depot"],
			[-96, 64, "Railyard"], [-95, 30, "Garage"], [-123, 24, "Diner"]], "extract": "RoadOut"},
		{"name": "Bow", "points": [[71, -92], [47, -91, "BowStore"], [51, -74, "Deck"], [-51, -68, "Depot"],
			[-60, -111, "Depot"]], "extract": "Cove"},
		{"name": "Bow to quay", "points": [[71, -92], [47, -91, "BowStore"], [-42, -25, "Depot"],
			[-49, 16, "Offices"], [-75, 14, "Offices"]], "extract": "RoadOut"},
		{"name": "Crew decks", "points": [[73, 44], [47, 46, "Deck"], [49, 77, "SickBay"],
			[49, 89, "Galley"], [39, 102, "Crew"]], "extract": "Boathouse"},
		{"name": "Stern to quay", "points": [[73, 44], [47, 46, "Deck"], [51, 13, "Workshop"],
			[-45, 104, "Depot"], [-58, 111, "Offices"]], "extract": "Boathouse"},
	],
	# (0.41.1, owner 2026-12-22) Round the park's edge, clear of Volt's tower, the coaster and the lift hill. Never the
	# flume extract: the AI can't swim to it.
	"The Park": [
		{"name": "Hotel south", "points": [[-165, 117], [-165, 68, "Hotel"], [-139, 38, "Haunted"], [-123, 66, "Haunted"],
			[-143, 105, "MiniGolf"]], "extract": "BusLot"},
		{"name": "Frontier Street", "points": [[-165, 117], [-143, 105, "MiniGolf"], [-84, 67, "Arcade"], [-75, 74, "Police"],
			[-46, 73, "Saloon"], [-34, 134, "Tickets"]], "extract": "MainGate"},
		{"name": "Front gate", "points": [[-30, 165], [26, 132, "Tickets"], [19, 91, "Midway"], [-15, 126, "GiftShop"],
			[-34, 134, "Tickets"]], "extract": "BusLot"},
		{"name": "Main street", "points": [[-30, 165], [-15, 126, "GiftShop"], [-15, 61, "Grocery"], [-29, 72, "Diner"],
			[-46, 73, "Saloon"], [-75, 74, "Police"]], "extract": "BusLot"},
		{"name": "Pool", "points": [[80, 165], [106, 118, "Pharmacy"], [124, 114, "Changing"], [75, 92, "Midway"],
			[26, 132, "Tickets"]], "extract": "MainGate"},
		{"name": "Midway", "points": [[80, 165], [93, 16, "Bank"], [76, 23, "PrizeShop"], [55, 66, "Midway"],
			[75, 92, "Midway"]], "extract": "MainGate"},
		{"name": "Splash", "points": [[150, 90], [124, 114, "Changing"], [106, 118, "Pharmacy"], [75, 92, "Midway"],
			[26, 132, "Tickets"]], "extract": "MainGate"},
		{"name": "Wheel", "points": [[150, 90], [150, 50], [125, 12, "Offices"], [107, 12, "SkyWheel"], [93, 16, "Bank"],
			[76, 23, "PrizeShop"]], "extract": "MainGate"},
		{"name": "Lake", "points": [[166, -75], [107, 12, "SkyWheel"], [125, 12, "Offices"], [145, -14, "Boathouse"],
			[134, -46, "Gallery"]], "extract": "ServiceGate"},
		{"name": "Studio offices", "points": [[166, -75], [135, -83, "Offices"], [133, -103, "Offices"],
			[131, -144, "Warehouse"]], "extract": "ServiceGate"},
		{"name": "Backlot", "points": [[50, -154], [48, -171, "Yard"], [80, -125, "Checkpoint"], [96, -119, "Offices"],
			[103, -137, "Checkpoint"], [131, -144, "Warehouse"]], "extract": "ServiceGate"},
		{"name": "Back lane", "points": [[50, -154], [102, -168], [112, -118, "Warehouse"], [98, -105, "Workshop"],
			[133, -103, "Offices"]], "extract": "ServiceGate"},
		{"name": "The Works", "points": [[-74, -158], [-58, -167], [-31, -156, "Tunnel"], [-12, -125, "ControlRoom"],
			[-20, -110, "Tunnel"]], "extract": "StaffTunnel"},
		{"name": "North fence", "points": [[-74, -158], [-126, -172, "Yard"], [-165, -74, "Hotel"], [-156, -25, "Hotel"],
			[-145, -34, "Snacks"]], "extract": "BusLot"},
		{"name": "Hotel north", "points": [[-174, -153], [-165, -74, "Hotel"], [-156, -25, "Hotel"], [-167, -38, "Hotel"],
			[-117, -2, "Garage"]], "extract": "BusLot"},
		{"name": "Fence to tunnel", "points": [[-174, -153], [-126, -172, "Yard"], [-58, -167], [-31, -156, "Tunnel"],
			[-12, -125, "ControlRoom"]], "extract": "StaffTunnel"},
	],
}


## (0.43.1) More legs, drawn the same way, that join the routes above to each other, so a way can go on into the next
## part of the map and every start has more than one way out.
const LINKS := {
	"Bloxov Frontlines": [
		# the west: past the creek without the waterfall, and the shops straight from the start
		[[-160, 0], [-150, 100]],
		[[-167, -30], [-149, -43, "Shops"]],
		[[-160, 0], [-116, 52, "Field"], [-109, 88, "Campsite"]],
		# the north: the big houses to the church, the shed to the barn, and past the farmhouse
		[[-64, -136, "BigHouse3"], [-45, -140]],
		[[76, -108, "Shed"], [93, -139, "Barn"]],
		[[161, -161], [120, -160]],
		# the south and east: old houses to the woods and the diner, the garage to the junkyard
		[[-7, 93], [-10, 107, "OldHouse6"]],
		[[-7, 93], [-52, 80, "Field"], [-77, 121, "Cabin1"]],
		[[-21, 142, "OldHouse7"], [11, 165, "Field"], [40, 149, "OldHouse8"]],
		[[40, 149, "OldHouse8"], [70, 165], [95, 167]],
		[[95, 167], [87, 111, "Checkpoint"]],
		[[170, 158, "Garage"], [172, 130], [153, 104, "Junkyard"]],
		[[169, 5], [160, 40]],
	],
	"Riptide": [
		[[-172, -48], [-111, -25, "Offices"]],
		[[-172, -48], [-133, -102, "Depot"]],
		[[-172, 56], [-123, 24, "Diner"]],
		[[-150, 172], [-100, 175, "Shed"], [-104, 149, "Workshop"], [-80, 127, "Garage"]],
		[[-20, 124], [-58, 111, "Offices"]],
	],
	"The Park": [
		[[-30, 165], [-34, 134, "Tickets"]],
		[[80, 165], [26, 132, "Tickets"]],
		[[166, -75], [134, -46, "Gallery"]],
		[[50, -154], [80, -125, "Checkpoint"]],
		[[-117, -2, "Garage"], [-139, 38, "Haunted"]],
	],
}

## Hidden places: only this share of AI PMCs know about each; the rest walk past, by the other legs.
const SECRET := {"Waterfall": 0.2}
## The chance it walks past a loot place on its way, and how many it means to loot before it plans on.
const WALK_BY := 0.12
const STOPS_MIN := 3
const STOPS_MAX := 5
## Points this close, with the same place (or none), are one.
const SAME_POINT := 5.0


## Tests: routes to use on every map instead (empty = the real ones), and how often places are walked past.
static var test_routes: Array = []
static var walk_by := WALK_BY
static var _nets := {}


## The routes for the map named `map_name` (its `map_name` meta; none = the bot plans as before).
static func for_map(map_name: String) -> Array:
	return test_routes if not test_routes.is_empty() else ROUTES.get(map_name, [])


## The map's legs as a net: {points: [[x, z] or [x, z, place]], legs: [the points each one leads to], ends: [the extracts
## of the routes through it]}. Built once per map.
static func net(map_name: String) -> Dictionary:
	if test_routes.is_empty() and _nets.has(map_name):
		return _nets[map_name]
	var points: Array = []
	var legs: Array = []
	var ends: Array = []
	var ways: Array = for_map(map_name).map(func(r: Dictionary) -> Array: return [r["points"], r["extract"]])
	if test_routes.is_empty():
		for link: Array in LINKS.get(map_name, []):
			ways.append([link, ""])
	for way: Array in ways:
		var last := -1
		for pt: Array in way[0]:
			var at := -1
			for i in points.size():
				if _place_at(points[i]) == _place_at(pt) and _gap(points[i], pt) < SAME_POINT:
					at = i
					break
			if at < 0:
				at = points.size()
				points.append(pt)
				legs.append([])
				ends.append([])
			if way[1] != "" and not (ends[at] as Array).has(way[1]):
				ends[at].append(way[1])
			if last >= 0 and last != at and not (legs[last] as Array).has(at):
				legs[last].append(at)
				legs[at].append(last)
			last = at
	var made := {"points": points, "legs": legs, "ends": ends}
	if test_routes.is_empty():
		_nets[map_name] = made
	return made


## A way of its own for a bot at `from`, like one of ROUTES: STOPS_MIN-STOPS_MAX loot stops, joined by drawn legs only.
## `done` holds the points (by number) it has had as stops; this way's are added. `secrets`: the hidden places it knows.
## {} when there is nowhere new left to go.
static func mixed(map_name: String, from: Vector2, dice: RandomNumberGenerator, done: Dictionary, secrets := {}) -> Dictionary:
	var web := net(map_name)
	var points: Array = web["points"]
	var shut := {}
	for i in points.size():
		if SECRET.has(_place_at(points[i])) and not secrets.has(_place_at(points[i])):
			shut[i] = true
	var at := -1
	for i in points.size():
		if not shut.has(i) and (at < 0 or _gap(points[i], [from.x, from.y]) < _gap(points[at], [from.x, from.y])):
			at = i
	if at < 0:
		return {}
	var way: Array = [_turn(points[at])]
	var names: PackedStringArray = []
	var walked := {at: true}
	var want := dice.randi_range(STOPS_MIN, STOPS_MAX)
	var last := at
	while names.size() < want:
		var loot := false
		var on: Array = (web["legs"][at] as Array).filter(func(i: int) -> bool: return not walked.has(i) and not shut.has(i))
		if on.is_empty():
			# (the end of the line: back along the legs to the nearest place it hasn't had yet)
			var back := _to_new(web, at, done, shut)
			if back.is_empty():
				break
			for i: int in back.slice(0, -1):
				way.append(_turn(points[i]))
			at = back[-1]
			loot = true
		else:
			at = on[dice.randi_range(0, on.size() - 1)]
			loot = _place_at(points[at]) != "" and not done.has(at) and dice.randf() >= walk_by
		walked[at] = true
		way.append(points[at] if loot else _turn(points[at]))
		if loot:
			done[at] = true
			names.append(_place_at(points[at]))
			last = at
	if names.is_empty():
		# (nothing new the legs lead to: the nearest places anywhere, as when the routes were walked whole)
		var left := range(points.size()).filter(func(i: int) -> bool:
			return _place_at(points[i]) != "" and not done.has(i) and not shut.has(i))
		if left.is_empty():
			return {}
		left.sort_custom(func(a: int, b: int) -> bool:
			return _gap(points[a], [from.x, from.y]) < _gap(points[b], [from.x, from.y]))
		last = left[dice.randi_range(0, mini(left.size(), 3) - 1)]
		done[last] = true
		names.append(_place_at(points[last]))
		way = [_turn(points[at]), points[last]]
	var out := _ends_near(web, last)
	return {"name": " > ".join(names), "points": way, "extract": out[dice.randi_range(0, out.size() - 1)] if not out.is_empty() else ""}


## The points from `at` (without it) to the nearest loot place not in `done`, by the fewest legs. Empty: none.
static func _to_new(web: Dictionary, at: int, done: Dictionary, shut: Dictionary) -> Array:
	var from := {at: -1}
	var line: Array = [at]
	while not line.is_empty():
		var i: int = line.pop_front()
		if i != at and _place_at(web["points"][i]) != "" and not done.has(i):
			var back: Array = []
			while i != at:
				back.push_front(i)
				i = from[i]
			return back
		for n: int in web["legs"][i]:
			if not from.has(n) and not shut.has(n):
				from[n] = i
				line.append(n)
	return []


## The extracts of the routes through `at`, or through the nearest point that has any (a LINKS point).
static func _ends_near(web: Dictionary, at: int) -> Array:
	var seen := {at: true}
	var line: Array = [at]
	while not line.is_empty():
		var i: int = line.pop_front()
		if not (web["ends"][i] as Array).is_empty():
			return web["ends"][i]
		for n: int in web["legs"][i]:
			if not seen.has(n):
				seen[n] = true
				line.append(n)
	return []


static func _turn(pt: Array) -> Array:
	return pt.slice(0, 2)


static func _place_at(pt: Array) -> String:
	return String(pt[2]) if pt.size() > 2 else ""


static func _gap(a: Array, b: Array) -> float:
	return Vector2(a[0], a[1]).distance_to(Vector2(b[0], b[1]))
