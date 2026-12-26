class_name Matchmaker
extends RefCounted
## The server's bookkeeping for parties, the queue and running raids (no networking here: Network calls it and
## sends the results, and the smoke test drives it directly).
##
## Owner rules (0.7.3): parties are duos at most and join each other with a party code. Solos and duos queue into
## the same raids. Once MIN_PLAYERS are waiting, a countdown (queue_countdown, 60 s since 0.38.13) gives others time to join;
## then everyone waiting goes into one raid (up to MAX_PLAYERS, parties never split; it starts at once when full).
## No joining a raid that's running. "Start now" puts a party in a raid of its own (testing, playing alone).
## Every player is always in a party: alone, their party is just them (with its own code to share).
##
## AI PMCs (0.36.0 piece 1, owner's rules 2026-11-13; only on the maps in `bot_maps`, or every map with `bots_on`):
## a lone player waits BOT_WAIT (60 s) and then gets a raid. Since 0.38.13 (owner 2026-11-21) AI PMCs fill the raid to
## bots_fill PMCs in all, real players counted (MAX_PLAYERS: a full lobby); bots_fill 0 is the 0.36 rule (BOTS_PER_RAID,
## 4 in about 1 raid in 4). A raid already full of real players gets none. Bots are always alone (never paired); the raid only records how many (`bots`), the AI itself is
## spawned by the raid (later pieces).

const MAX_PARTY := 2
const MIN_PLAYERS := 2
const MAX_PLAYERS := 6
## Raids at once on one server: what Heroku's 512 MB Basic dyno really holds, measured with full raids (0.41.79,
## docs/HOSTING_CAPACITY.md): 3 take up to ~490 MB and nearly a whole processor core; a 4th runs out of both. The next
## group waits in the queue. Raise it only on a bigger box, and measure again: one server process uses one core.
const MAX_RAIDS := 3
## People sent here from another server's line wait at least this long for the rest of that line (0.41.82).
const ARRIVE_WAIT := 4.0
## A raid is closed this long after its clock runs out, even if a player never said they left.
const RAID_GRACE := 120.0
## Seconds a lone player waits in the queue before AI PMCs fill the raid (owner 2026-11-21: one minute, was 90).
const BOT_WAIT := 60.0
## PMCs in a raid, real players included (owner: 3, and 4 in 1 raid in BOTS_FOUR_IN).
const BOTS_PER_RAID := 3
const BOTS_FOUR_IN := 4
const CODE_LETTERS := "ABCDEFGHJKMNPQRSTUVWXYZ23456789"

## The wait once 2+ players are queued (owner 2026-11-21: the same minute as a lone player, was 30 s). It runs from the
## first player who queued; a 6th real player starts the raid at once.
var queue_countdown := 60.0
## The AI PMC fill rule on every map (the server's --bots, for testing).
var bots_on := false
## Maps whose raids get AI PMCs (0.36.26, owner 2026-11-19: Frontlines; Riptide too since 0.36.35, owner 2026-11-19;
## the park, map 3, from its gray box: the plan has AI PMCs fill its PvP raids like the others).
var bot_maps: Array[int] = [0, 1, 2]
var bot_wait := BOT_WAIT
## PMCs a raid is filled to, real players counted (0.38.13, owner 2026-11-21: fill the lobby to MAX_PLAYERS).
## 0 = the old rule (BOTS_PER_RAID, 4 in 1 raid in BOTS_FOUR_IN).
var bots_fill := MAX_PLAYERS
var raid_time := 600.0
## Maps a raid can be on (0.33.8: 0 Frontlines, 1 Riptide, 2 the park (map 3, 0.40.2); the same order as RaidMap.MAPS,
## which this script can't name because Network is an autoload) and the ones whose raids aren't 10 minutes (owner:
## Riptide 15 minutes; the park 12, from its plan).
var map_count := 3
var map_times := {1: 900.0, 2: 720.0}

## peer -> {name, party (code), raid (id, 0 = in the hideout)}
var players := {}
## code -> {members: Array[int] (first = leader), queued: bool, queued_at: float}
var parties := {}
## id -> {players: Array[int], bots: int (AI PMCs to spawn), started: float (seconds), seed: int, teams: {peer: party code},
##        spawns: {peer: [slot, place]}} (squads spawn together, 0.9.5: see spawn_slots)
var raids := {}
## Maps whose running countdown is the lone-player wait for AI PMCs (bot_wait), not the 30 s group countdown.
var _lone := {}
## Seconds until the queue's raid starts (-1 = no countdown running).
var countdown_left := -1.0
## The same per map (0.33.8: each map has its own queue): map -> seconds left. No entry = no countdown.
var countdowns := {}
## Parties whose members need a fresh party update (Network sends them, then clears this).
var changed_parties := {}

## Raids at once on this server (the host can set its own, BLOXOV_MAX_RAIDS).
var max_raids := MAX_RAIDS
## No new raids here: the server is being emptied for an update (ServerRing).
var closed := false
## Maps whose raid should have started but every raid here is taken -> the parties who'd be in it (after tick).
var no_room := {}
## With several servers on the host, every party code starts with its server's letter, so no two are the same.
var code_letter := ""

var _clock := 0.0
var _next_raid_id := 1

## Counts for the owner's player-count line in the server log (0.25.13; Network logs stats_line() every few
## minutes). Counts only: no names, no addresses. They start over when the server restarts (Heroku: daily).
var stats_joins := 0
var stats_raids := 0
var stats_peak := 0


func add_player(peer: int, player_name: String) -> void:
	# Store rules: only clean names reach other players (docs/STORE_RULES.md).
	player_name = NameFilter.clean(player_name, "Player %d" % (peer % 1000))
	players[peer] = {"name": player_name, "party": "", "raid": 0}
	_new_party(peer)
	stats_joins += 1
	stats_peak = maxi(stats_peak, players.size())


## The player-count line for the server log: who's online now, and totals since the server started.
func stats_line() -> String:
	var d := stats_data()
	return "stats: %d online (%d in the hideout, %d in %d raids) | since start: peak %d, %d joins, %d raids" % [
		d["online"], d["hideout"], d["in_raids"], d["raids"], stats_peak, stats_joins, stats_raids]


## The same counts as numbers, for the owner's player history (0.30.7, Network posts them to STATS_URL).
func stats_data() -> Dictionary:
	var in_raids := 0
	for id in raids:
		in_raids += raids[id]["players"].size()
	return {"online": players.size(), "hideout": players.size() - in_raids, "in_raids": in_raids, "raids": raids.size()}


func remove_player(peer: int) -> void:
	if not players.has(peer):
		return
	leave_raid(peer)
	_leave_party_of(peer)
	players.erase(peer)


## A player in a raid came back on a new connection (`new`, just added by add_player): `new` takes `old`'s place in
## their party and raid, and `old` is gone (the 2-minute reconnect, 0.31.5).
func rebind(old: int, new: int) -> void:
	if not players.has(old) or not players.has(new):
		return
	_leave_party_of(new)
	players[new] = players[old]
	players.erase(old)
	var party: Dictionary = parties.get(players[new]["party"], {})
	if not party.is_empty() and party["members"].has(old):
		party["members"][party["members"].find(old)] = new
		changed_parties[players[new]["party"]] = true
	var raid: Dictionary = raids.get(players[new]["raid"], {})
	if not raid.is_empty() and raid["players"].has(old):
		raid["players"][raid["players"].find(old)] = new
		for key in ["teams", "spawns", "signs"]:
			if raid.has(key) and raid[key].has(old):
				raid[key][new] = raid[key][old]
				raid[key].erase(old)


func party_of(peer: int) -> Dictionary:
	return parties.get(players[peer]["party"], {}) if players.has(peer) else {}


func is_leader(peer: int) -> bool:
	var party := party_of(peer)
	return not party.is_empty() and party["members"][0] == peer


## Joins a friend's party by its code. Returns "" or why not.
func join_party(peer: int, code: String) -> String:
	code = code.strip_edges().to_upper()
	if not players.has(peer):
		return "Not connected."
	if players[peer]["raid"] != 0:
		return "You're in a raid."
	if code == players[peer]["party"]:
		return "That's your own party code."
	if not parties.has(code):
		return "No party with code %s." % code
	var party: Dictionary = parties[code]
	if party["members"].size() >= MAX_PARTY:
		return "That party is full (duos max)."
	_leave_party_of(peer)
	party["members"].append(peer)
	players[peer]["party"] = code
	# The party changed, so it leaves the queue; the leader queues again when ready.
	party["queued"] = false
	changed_parties[code] = true
	return ""


## Leaves your party for a party of your own.
func leave_party(peer: int) -> void:
	if players.has(peer) and players[peer]["raid"] == 0 and party_of(peer)["members"].size() > 1:
		_leave_party_of(peer)
		_new_party(peer)


## Puts your party in (or takes it out of) the queue. Only the leader can. Returns "" or why not.
func set_queued(peer: int, on: bool) -> String:
	var problem := _leader_problem(peer)
	if problem != "":
		return problem
	var party := party_of(peer)
	party["queued"] = on
	party["queued_at"] = _clock
	changed_parties[players[peer]["party"]] = true
	return ""


## The map your party plays (0.33.8): the leader picks it, out of the queue. Returns "" or why not.
func set_map(peer: int, map: int) -> String:
	var problem := _leader_problem(peer)
	if problem != "":
		return problem
	var party := party_of(peer)
	if party["queued"]:
		return "Leave the queue to change the map."
	if map < 0 or map >= map_count:
		return "No such map."
	party["map"] = map
	changed_parties[players[peer]["party"]] = true
	return ""


## Starts a raid right away with just your party (no queue). Returns the raid id, or 0 with `why` filled in.
func start_now(peer: int, why: Array = []) -> int:
	var problem := _leader_problem(peer)
	if problem == "" and not has_room():
		problem = "The server is full right now. Try again in a minute."
	if problem != "":
		why.append(problem)
		return 0
	return _start_raid([players[peer]["party"]])


## Back to the hideout (raid over, or quit). The raid closes once everyone has left.
func leave_raid(peer: int) -> void:
	if not players.has(peer) or players[peer]["raid"] == 0:
		return
	var id: int = players[peer]["raid"]
	players[peer]["raid"] = 0
	changed_parties[players[peer]["party"]] = true
	if raids.has(id):
		raids[id]["players"].erase(peer)
		if raids[id]["players"].is_empty():
			raids.erase(id)


func raid_time_left(id: int) -> float:
	return float(raids[id].get("time", raid_time)) - (_clock - raids[id]["started"]) if raids.has(id) else 0.0


## Players waiting in the queue right now.
func queued_count(map := -1) -> int:
	var count := 0
	for code in _queued_parties(map):
		count += parties[code]["members"].size()
	return count


## Seconds until `map`'s queue starts its raid (-1 = no countdown running).
func countdown_for(map: int) -> float:
	return float(countdowns.get(map, -1.0))


## Advances the clock; starts the queue's raid when it's due. Returns the ids of raids that started.
func tick(delta: float) -> Array[int]:
	_clock += delta
	var started: Array[int] = []
	for id in raids.keys():
		if raid_time_left(id) < -RAID_GRACE:
			for peer in raids[id]["players"].duplicate():
				leave_raid(peer)
			raids.erase(id)
	# Each map has its own queue (0.33.8): a raid needs MIN_PLAYERS waiting for the same map, or (AI PMCs on) one
	# player who has waited bot_wait.
	# (0.41.82) Whoever has waited longest is looked at first: with every raid taken, the next free one is theirs.
	no_room.clear()
	for map: int in _maps_by_wait():
		var waiting := queued_count(map)
		var lone := waiting < MIN_PLAYERS
		var bots := bots_for_map(map)
		if waiting < 1 or (lone and not bots):
			countdowns.erase(map)
			_lone.erase(map)
			continue
		var length := bot_wait if lone else queue_countdown
		if not countdowns.has(map) or (lone and not _lone.get(map, false)):
			countdowns[map] = length   # a new countdown, or the group left and one player is waiting again
		elif not lone:
			countdowns[map] = minf(countdowns[map], length)   # a second player joined the lone wait: the short one
		_lone[map] = lone
		countdowns[map] -= delta
		if countdowns[map] <= 0.0 or waiting >= MAX_PLAYERS:
			# Everyone who fits, first come first served, without splitting a party.
			var picked: Array = []
			var count := 0
			for code in _queued_parties(map):
				var size: int = parties[code]["members"].size()
				if count + size <= MAX_PLAYERS:
					picked.append(code)
					count += size
			if not has_room():
				no_room[map] = picked
				continue
			started.append(_start_raid(picked, bots))
			countdowns.erase(map)
			_lone.erase(map)
	countdown_left = -1.0
	for map in countdowns:
		countdown_left = countdowns[map] if countdown_left < 0.0 else minf(countdown_left, countdowns[map])
	return started


## Whether another raid can start on this server.
func has_room() -> bool:
	return not closed and raids.size() < max_raids


## Every map, the one with the longest-waiting party first (maps nobody waits for last, in order).
func _maps_by_wait() -> Array:
	var since := {}
	for map in map_count:
		var waiting := _queued_parties(map)
		since[map] = float(parties[waiting[0]]["queued_at"]) if not waiting.is_empty() else INF
	var maps := range(map_count)
	maps.sort_custom(func(a: int, b: int) -> bool: return since[a] < since[b] or (since[a] == since[b] and a < b))
	return maps


## How many players waiting (on any map) are ahead of `peer`'s party: with every raid taken, the queue says this.
func ahead_of(peer: int) -> int:
	var ahead := 0
	for code: String in _queued_parties():
		if code == players[peer]["party"]:
			break
		ahead += parties[code]["members"].size()
	return ahead


## Codes of the parties a friend can still join (ServerRing tells the other servers).
func open_parties() -> Array:
	return parties.keys().filter(func(code: String) -> bool: return parties[code]["members"].size() < MAX_PARTY)


## A party that came from another server keeps the code its leader may have given a friend (unless it's taken here).
func take_code(peer: int, code: String) -> void:
	var old: String = players[peer]["party"]
	if parties.has(code) or code.length() != 4 or parties[old]["members"].size() != 1:
		return
	parties[code] = parties[old]
	parties.erase(old)
	changed_parties.erase(old)
	players[peer]["party"] = code
	changed_parties[code] = true


## Someone queued for `map` waited `seconds` already on another server: this queue's countdown takes that off,
## down to ARRIVE_WAIT, so the rest of the same line gets here before the raid starts half full.
func already_waited(map: int, seconds: float) -> void:
	var lone := queued_count(map) < MIN_PLAYERS
	var full := bot_wait if lone else queue_countdown
	var left := maxf(full - seconds, minf(ARRIVE_WAIT, full))
	countdowns[map] = minf(float(countdowns.get(map, INF)), left)
	_lone[map] = lone


## Whether `map`'s raids get AI PMCs.
func bots_for_map(map: int) -> bool:
	return bots_on or bot_maps.has(map)


## How many AI PMCs a raid with `real` players gets (0 with the rule off): BOTS_PER_RAID PMCs in all, or one more in
## 1 raid in BOTS_FOUR_IN, picked by the raid's seed. Real players count, so a full raid has none.
static func bots_for(real: int, seed_value: int, fill := 0) -> int:
	if fill > 0:
		return maxi(0, fill - real)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var total := BOTS_PER_RAID + (1 if rng.randi() % BOTS_FOUR_IN == 0 else 0)
	return maxi(0, total - real)


func _start_raid(codes: Array, with_bots := false) -> int:
	var id := _next_raid_id
	_next_raid_id += 1
	var map := int(parties[codes[0]].get("map", 0)) if not codes.is_empty() else 0
	var raid := {"players": [], "started": _clock, "seed": randi(), "teams": {}, "map": map,
		"time": float(map_times.get(map, raid_time))}
	var teams := []
	for code in codes:
		parties[code]["queued"] = false
		changed_parties[code] = true
		teams.append(parties[code]["members"].duplicate())
		for peer in parties[code]["members"]:
			raid["players"].append(peer)
			raid["teams"][peer] = code
			players[peer]["raid"] = id
	raid["spawns"] = spawn_slots(teams, raid["seed"])
	# AI PMCs (piece 1 only counts them; each is its own team, never a pair).
	raid["bots"] = bots_for(raid["players"].size(), raid["seed"], bots_fill) if with_bots else 0
	raids[id] = raid
	stats_raids += 1
	return id


## Where everyone starts (owner, 0.9.5: squads spawn together): each squad gets its own spawn slot (shuffled by the
## raid's seed), and its members a place next to each other there. peer -> [slot, place]. The raid turns a slot into
## a spawn point (Raid.spawn_position).
static func spawn_slots(teams: Array, seed_value: int) -> Dictionary:
	var order := range(teams.size())
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	for i in range(order.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var swap: int = order[i]
		order[i] = order[j]
		order[j] = swap
	var result := {}
	for t in teams.size():
		var members: Array = teams[t]
		for place in members.size():
			result[members[place]] = [order[t], place]
	return result


func _leader_problem(peer: int) -> String:
	if not players.has(peer):
		return "Not connected."
	if not is_leader(peer):
		return "Only the party leader can do that."
	for member in party_of(peer)["members"]:
		if players[member]["raid"] != 0:
			return "Wait until everyone in your party is back from their raid."
	return ""


## Queued parties whose members are all in the hideout, oldest first (`map`: only those waiting for that map).
func _queued_parties(map := -1) -> Array:
	var list := []
	for code in parties:
		var party: Dictionary = parties[code]
		if party["queued"] and not party.get("moving", false) and (map < 0 or int(party.get("map", 0)) == map) and party["members"].all(func(p: int) -> bool: return players[p]["raid"] == 0):
			list.append(code)
	list.sort_custom(func(a: String, b: String) -> bool: return parties[a]["queued_at"] < parties[b]["queued_at"])
	return list


func _new_party(peer: int) -> void:
	var code := ""
	while code == "" or parties.has(code):
		code = code_letter
		for i in 4 - code_letter.length():
			code += CODE_LETTERS[randi() % CODE_LETTERS.length()]
	parties[code] = {"members": [peer], "queued": false, "queued_at": 0.0, "map": 0}
	players[peer]["party"] = code
	changed_parties[code] = true


func _leave_party_of(peer: int) -> void:
	var code: String = players[peer]["party"]
	if not parties.has(code):
		return
	var party: Dictionary = parties[code]
	party["members"].erase(peer)
	party["queued"] = false
	if party["members"].is_empty():
		parties.erase(code)
		changed_parties.erase(code)
	else:
		changed_parties[code] = true
