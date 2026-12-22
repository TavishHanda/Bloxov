class_name PmcRoutes
extends RefCounted
## AI PMC routes (0.39.29, owner 2026-11-23: "having a bunch of paths then randomizing between them"): per map, a few
## hand-drawn ways from a spawn area through 2-3 loot places to an extract, kept to the map's edges and cover and
## clear of the scav camps' middles, the snipers' perches and the boss's area. A bot takes one that starts near where
## it spawned, at random (PmcAI). Each point is [x, z] (a turn on the way) or [x, z, "Place"] (loot there: the
## PmcAI place of that name nearest the point). "extract" is the extract's node name. The map's height is looked up.

const ROUTES := {
	"Bloxov Frontlines": [
		{"name": "West edge", "points": [[-161, 15], [-165, 40, "Waterfall"], [-160, 0], [-149, -43, "Shops"], [-150, -80],
			[-155, -112, "School"]], "extract": "TownRoad"},
		{"name": "Big houses", "points": [[-161, -161], [-136, -147, "BigHouse1"], [-118, -150], [-99, -133, "BigHouse2"],
			[-80, -150], [-64, -136, "BigHouse3"]], "extract": "MillLane"},
		{"name": "School run", "points": [[-161, -161], [-160, -130], [-155, -112, "School"], [-149, -43, "Shops"]], "extract": "TownRoad"},
		{"name": "Church", "points": [[29, -157], [24, -128, "Crypt"], [5, -155], [-8, -146, "Church"], [-15, -125],
			[-36, -108, "Grocery"], [-45, -140]], "extract": "MillLane"},
		{"name": "Motel", "points": [[29, -157], [41, -147, "Motel"], [41, -131, "Motel"], [76, -108, "Shed"]], "extract": "FarmRoad"},
		{"name": "Farm", "points": [[161, -161], [144, -143, "Farmhouse"], [120, -160], [93, -139, "Barn"], [41, -147, "Motel"]], "extract": "FarmRoad"},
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
	# (0.40.96) The shore, and the ship's upper decks from the two boats: never the lab (Raijin's) or an extract that has to
	# be switched on.
	"Riptide": [
		{"name": "North depot", "points": [[-172, -150], [-138, -142, "Offices"], [-141, -166, "Depot"],
			[-104, -130, "Workshop"], [-103, -119, "Clinic"], [-58, -125, "Shed"]], "extract": "Cove"},
		{"name": "Containers", "points": [[-172, -150], [-150, -119, "Shed"], [-133, -102, "Depot"],
			[-105, -68, "Depot"], [-80, -82, "Depot"], [-60, -111, "Depot"]], "extract": "Cove"},
		{"name": "Harbor Tower", "points": [[-172, -48], [-140, -54, "Depot"], [-111, -25, "Offices"],
			[-96, -11, "Offices"], [-123, 24, "Diner"]], "extract": "RoadOut"},
		{"name": "Terminal", "points": [[-172, -48], [-140, -54, "Depot"], [-133, -102, "Depot"],
			[-103, -119, "Clinic"], [-138, -142, "Offices"]], "extract": "Cove"},
		{"name": "Rail yard", "points": [[-172, 56], [-152, 55, "Railyard"], [-150, 83, "Railyard"],
			[-128, 101, "Shed"], [-111, 92, "Depot"], [-96, 64, "Railyard"]], "extract": "Boathouse"},
		{"name": "Plaza", "points": [[-172, 56], [-152, 55, "Railyard"], [-95, 30, "Garage"],
			[-49, 16, "Offices"], [-75, 14, "Offices"], [-123, 24, "Diner"]], "extract": "RoadOut"},
		{"name": "Fuel depot", "points": [[-62, -137], [-58, -125, "Shed"], [-60, -111, "Depot"],
			[-80, -82, "Depot"], [-103, -119, "Clinic"], [-104, -130, "Workshop"]], "extract": "Cove"},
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
		{"name": "Crew decks", "points": [[73, 44], [47, 46, "Deck"], [49, 77, "ShipArmory"],
			[49, 89, "Galley"], [39, 102, "Crew"]], "extract": "Boathouse"},
		{"name": "Stern to quay", "points": [[73, 44], [47, 46, "Deck"], [51, 13, "Workshop"],
			[-45, 104, "Depot"], [-58, 111, "Offices"]], "extract": "Boathouse"},
	],
	# (0.40.96, owner 2026-12-22) Round the park's edge, clear of Volt's tower, the coaster and the lift hill. Never the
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
		{"name": "Back lane", "points": [[50, -154], [102, -168, "Yard"], [112, -118, "Warehouse"], [98, -105, "Workshop"],
			[133, -103, "Offices"]], "extract": "ServiceGate"},
		{"name": "The Works", "points": [[-74, -158], [-58, -167, "Yard"], [-31, -156, "Tunnel"], [-12, -125, "ControlRoom"],
			[-20, -110, "Tunnel"]], "extract": "StaffTunnel"},
		{"name": "North fence", "points": [[-74, -158], [-126, -172, "Yard"], [-165, -74, "Hotel"], [-156, -25, "Hotel"],
			[-145, -34, "Snacks"]], "extract": "BusLot"},
		{"name": "Hotel north", "points": [[-174, -153], [-165, -74, "Hotel"], [-156, -25, "Hotel"], [-167, -38, "Hotel"],
			[-117, -2, "Garage"]], "extract": "BusLot"},
		{"name": "Fence to tunnel", "points": [[-174, -153], [-126, -172, "Yard"], [-58, -167, "Yard"], [-31, -156, "Tunnel"],
			[-12, -125, "ControlRoom"]], "extract": "StaffTunnel"},
	],
}


## Tests: routes to use on every map instead (empty = the real ones).
static var test_routes: Array = []


## The routes for the map named `map_name` (its `map_name` meta; none = the bot plans as before).
static func for_map(map_name: String) -> Array:
	return test_routes if not test_routes.is_empty() else ROUTES.get(map_name, [])
