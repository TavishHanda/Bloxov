class_name TrophyList
## The trophies (0.41.47): what there is, how each is earned and how far you are. Data and rules only (the server
## counts PvP raids with it, so no scenes, player or gun scripts); the case that shows them is hideout_trophies.gd.
##
## Trophies are kept for good. What an expedition wipes (trader levels, jobs, the bench) leaves its best in the
## profile's stats (`keep`, called by Expedition.wiped), and boss kills, extracts by map and daily quests are counted
## there as raids end (`count_raid`). The server keeps its own copy of a PvP profile's stats, so they can't be made up.

## The counters in Profile.stats that are only for trophies (OnlineProfile.STATS has them too).
const STATS: Array[String] = ["k_bon", "k_volt", "k_raijin", "k_ace", "k_orbit", "k_bloxov", "x_frontlines", "x_riptide",
	"x_park", "dailies", "best_guns", "best_supplies", "best_meds", "best_jobs", "best_bench"]
## A kill's target (the AI's scene name) -> its counter.
const KILLS := {"boss": "k_bon", "boss_volt": "k_volt", "boss_raijin": "k_raijin", "boss_ace": "k_ace",
	"boss_orbit": "k_orbit", "bloxov_ai": "k_bloxov"}
## The tag on a PvP kill of Bloxov (there he counts as a player like any AI PMC, so the target doesn't say).
const BLOXOV_TAG := "bloxov"
## RaidMap.MAPS' order -> its counter.
const MAPS: Array[String] = ["x_frontlines", "x_riptide", "x_park"]
## Quests from before the counters that prove a boss was beaten.
const PROOF := {"big_game": "k_bon", "storm_warning": "k_volt", "thunderstruck": "k_raijin"}

const METALS: Array[String] = ["bronze", "silver", "gold"]

## id -> its name, how to earn it, the count each step needs, the plate under it ("" = none). `tiers`: what the steps
## are called. The shelves are lists of ids, left to right.
const LIST := {
	"boss_ace": {"name": "Ace's cap", "how": "Kill Ace, then extract", "steps": [1], "plate": "ACE"},
	"boss_volt": {"name": "Volt's cap", "how": "Kill Volt, then extract", "steps": [1], "plate": "VOLT"},
	"boss_bloxov": {"name": "Bloxov's gold helmet", "how": "Kill Bloxov, the rare AI PMC, then extract", "steps": [1], "plate": "BLOXOV"},
	"boss_raijin": {"name": "Raijin's helmet", "how": "Kill Raijin, then extract", "steps": [1], "plate": "RAIJIN"},
	"boss_orbit": {"name": "Orbit's headset", "how": "Kill Orbit, then extract", "steps": [1], "plate": "ORBIT"},
	"boss_bon": {"name": "Bon's hood", "how": "Kill Bon, then extract", "steps": [1], "plate": "BON"},
	"map_frontlines": {"name": "Frontlines model", "how": "Extract from Frontlines", "steps": [1, 10, 25], "tiers": METALS, "plate": "FRONTLINES"},
	"map_riptide": {"name": "Riptide model", "how": "Extract from Riptide", "steps": [1, 10, 25], "tiers": METALS, "plate": "RIPTIDE"},
	"truck": {"name": "The way out", "how": "Leave on an expedition", "steps": [1, 2, 3, 4, 5], "plate": "THE WAY OUT"},
	"map_park": {"name": "Park model", "how": "Extract from the Park", "steps": [1, 10, 25], "tiers": METALS, "plate": "THE PARK"},
	"dailies": {"name": "Daily calendar", "how": "Finish daily quests", "steps": [5, 25, 100], "tiers": METALS, "plate": "DAILIES"},
	"soldier_vega": {"name": "Toy VEGA", "how": "Unlock VEGA", "steps": [1, 20], "plate": "VEGA"},
	"soldier_voss": {"name": "Toy VOSS", "how": "Unlock VOSS", "steps": [1, 20], "plate": "VOSS"},
	"soldier_sable": {"name": "Toy SABLE", "how": "Unlock SABLE", "steps": [1, 20], "plate": "SABLE"},
	"soldier_patch": {"name": "Toy PATCH", "how": "Unlock PATCH", "steps": [1, 20], "plate": "PATCH"},
	"soldier_nine": {"name": "Toy NINE", "how": "Unlock NINE", "steps": [1, 20], "plate": "NINE"},
	"soldier_korr": {"name": "Toy KORR", "how": "Unlock KORR", "steps": [1, 20], "plate": "KORR"},
	"medal_0": {"name": "First extract medal", "how": "Extract once", "steps": [1]},
	"medal_1": {"name": "10 extracts medal", "how": "Extract 10 times", "steps": [10]},
	"medal_2": {"name": "25 extracts medal", "how": "Extract 25 times", "steps": [25]},
	"medal_3": {"name": "50 extracts medal", "how": "Extract 50 times", "steps": [50]},
	"medal_4": {"name": "100 extracts medal", "how": "Extract 100 times", "steps": [100]},
	"token_guns": {"name": "Ponta's gold rounds", "how": "Level up Ponta", "trader": "guns"},
	"token_supplies": {"name": "Big Don's crate", "how": "Level up Big Don", "trader": "supplies"},
	"token_meds": {"name": "The Medic's case", "how": "Level up the Medic", "trader": "meds"},
	"jar": {"name": "Casings jar", "how": "Go on raids", "steps": [1, 10, 20, 30, 40, 50, 60, 70, 80, 100]},
	"folders": {"name": "Job folders", "how": "Finish jobs and quests", "steps": [3, 6, 9, 12, 15, 18, 21, 24, 27]},
	"wrench": {"name": "Gold wrench", "how": "Take the workbench to its top level", "steps": [1]},
	"cash": {"name": "Cash pile", "how": "Make money selling loot", "steps": [5000, 25000, 100000, 250000, 500000, 1000000]},
}
const SHELVES := [
	["boss_ace", "boss_volt", "boss_bloxov", "boss_raijin", "boss_orbit", "boss_bon"],
	["map_frontlines", "map_riptide", "truck", "map_park", "dailies"],
	["soldier_vega", "soldier_voss", "soldier_sable", "soldier_patch", "soldier_nine", "soldier_korr"],
	["medal_0", "medal_1", "medal_2", "medal_3", "medal_4", "token_guns", "token_supplies", "token_meds"],
	["jar", "folders", "wrench", "cash"],
]


## The counts each step of `id` needs (a trader's token: levels 2 and up; Supreme and Ming have only one level, so no token).
static func steps(id: String) -> Array:
	if LIST[id].has("trader"):
		return range(2, Traders.max_level(LIST[id]["trader"]) + 1)
	return LIST[id]["steps"]


## How many of its steps `count` has reached: 0 = not earned yet.
static func tier(id: String, count: int) -> int:
	return steps(id).filter(func(need: int) -> bool: return count >= need).size()


## A raid you got out of, added to a profile's `stats`: the bosses in `kills` ([[target, weapon, tags], ...]), the map
## (RaidMap.MAPS' index, -1 = none of them) and the daily quests it finished.
static func count_raid(stats: Dictionary, kills: Array, map: int, dailies: int) -> void:
	for kill: Variant in kills:
		if not kill is Array or kill.is_empty():
			continue
		var key := str(KILLS.get(kill[0], ""))
		if kill.size() > 2 and kill[2] is Array and kill[2].has(BLOXOV_TAG):
			key = "k_bloxov"
		if key != "":
			stats[key] = int(stats.get(key, 0)) + 1
	if map >= 0 and map < MAPS.size():
		stats[MAPS[map]] = int(stats.get(MAPS[map], 0)) + 1
	if dailies > 0:
		stats["dailies"] = int(stats.get("dailies", 0)) + dailies


## `profile`'s stats (the saved shape) with the best of everything an expedition is about to wipe.
static func keep(profile: Dictionary) -> Dictionary:
	var stats: Dictionary = (profile["stats"] as Dictionary).duplicate() if profile.get("stats") is Dictionary else {}
	var now := counts(profile)
	for id: String in LIST:
		if LIST[id].has("trader"):
			stats["best_" + str(LIST[id]["trader"])] = now[id]
	stats["best_jobs"] = now["folders"]
	stats["best_bench"] = now["wrench"]
	for who: String in ["bon", "volt", "raijin"]:
		stats["k_" + who] = now["boss_" + who]
	return stats


## id -> your count for every trophy, from a profile in the saved shape.
static func counts(profile: Dictionary) -> Dictionary:
	var stats: Dictionary = profile["stats"] if profile.get("stats") is Dictionary else {}
	var levels: Dictionary = profile["trader_levels"] if profile.get("trader_levels") is Dictionary else {}
	var done: Array = profile["quests_done"] if profile.get("quests_done") is Array else []
	var state: Dictionary = profile["characters"] if profile.get("characters") is Dictionary else {}
	var unlocked: Array = state["unlocked"] if state.get("unlocked") is Array and state.get("picked", true) == true else []
	var chars: Dictionary = state["chars"] if state.get("chars") is Dictionary else {}
	var out := {}
	for id: String in LIST:
		var kind := id.get_slice("_", 0)
		var which := id.trim_prefix(kind + "_")
		var n := 0
		match kind:
			"boss":
				n = _num(stats, "k_" + which)
				for quest: String in PROOF:
					if PROOF[quest] == "k_" + which and done.has(quest):
						n = maxi(n, 1)
			"map":
				n = _num(stats, "x_" + which)
			"soldier":     # (1 = unlocked; past that, the highest level it has reached)
				if unlocked.has(which):
					n = maxi(_num(chars[which], "lvl_points"), 1) if chars.get(which) is Dictionary else 1
			"medal":
				n = _num(stats, "extracts")
			"token":
				n = maxi(maxi(_num(levels, which), 1), _num(stats, "best_" + which))
			"truck":
				n = _num(profile, "expeditions")
			"dailies":
				n = _num(stats, "dailies")
			"jar":
				n = _num(stats, "raids")
			"folders":
				n = maxi(done.size(), _num(stats, "best_jobs"))
			"wrench":
				n = maxi(int(_num(profile, "bench_level") >= Crafting.max_level()), _num(stats, "best_bench"))
			"cash":
				n = _num(stats, "earned")
		out[id] = n
	return out


## Counts that came over the network (HostView), made safe: every trophy, a sane number.
static func clean(data: Variant) -> Dictionary:
	var out := {}
	for id: String in LIST:
		out[id] = clampi(_num(data, id), 0, 1_000_000_000) if data is Dictionary else 0
	return out


## How many trophies are earned.
static func earned(now: Dictionary) -> int:
	return LIST.keys().filter(func(id: String) -> bool: return tier(id, int(now.get(id, 0))) > 0).size()


## What the case says when you look at `id`: its name, then how it's earned or what comes next.
static func text(id: String, count: int) -> String:
	var need := steps(id)
	var got := tier(id, count)
	var entry: Dictionary = LIST[id]
	var title: String = entry["name"]
	if got == 0:
		return "%s  (not yet)\n%s%s" % [title, entry["how"], "  %s / %s" % [_n(count), _n(need[0])] if need[0] > 1 and not entry.has("trader") else ""]
	if entry.has("tiers"):
		title += ": " + String(entry["tiers"][got - 1])
	var kind := id.get_slice("_", 0)
	match kind:
		"soldier":
			return title + ("\nTop level" if got > 1 else "\nLevel 20 gives it a gold base")
		"token":
			return title + "\nLevel %d" % count + ("" if got < need.size() else ", the top")
		"boss":
			return title + "\nBeaten" + (" %d times" % count if count > 1 else "")
		"medal", "wrench":
			return title + "\n" + String(entry["how"])
		"cash":
			return title + "\n$%s made selling loot" % _n(count)
	var line := "%s: %s" % [entry["how"], _n(count)]
	if got < need.size():
		line += "  (%s at %s)" % [String(entry["tiers"][got]) if entry.has("tiers") else "more", _n(need[got])]
	return title + "\n" + line


static func _num(from: Variant, key: String) -> int:
	if not from is Dictionary:
		return 0
	var value: Variant = from.get(key)
	return maxi(int(value), 0) if value is int or value is float else 0


static func _n(amount: int) -> String:
	var s := str(amount)
	var out := ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return s + out
