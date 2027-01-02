class_name NetGuard
extends RefCounted
## The server's anti-cheat bookkeeping (0.25.0, the security update). Pure logic, no nodes: `Network` asks it
## before acting on anything a player sends. Nothing here changes how the game plays for an honest player:
##   - Rate limits: every kind of request has a refilling allowance (well above what the game sends); requests
##     over it are dropped.
##   - Movement: how far a player may move between updates (a speed allowance that refills, with room for lag
##     spikes, falls, shoves and vaults) and whether they walked through a wall. A move that fails is not
##     taken: the server keeps the player where they were and tells their game to put them back.
##   - What each player carries (0.25.1): their kit as the raid starts, plus what they take from containers, minus
##     what they put in, drop, fire or throw. Firing a gun or throwing a grenade they don't have, or putting in or
##     dropping items they never had, is refused. (What they bring in is still on trust until the online stash
##     moves to the server in the Stash update.)
##   - Strikes: each thing caught adds points that fade over time; a player who keeps cheating gets kicked
##     (owner's call: undo + log, kick on repeats). Bans are not decided here: they are an account matter (the account server's admin tools).
## Kept free of player/gun scripts (Network is an autoload, see net.gd's top).

## Kind -> [allowance refilled per second, most saved up]. The game sends states 20 times a second, a gun at most
## ~15 shots a second (each shot is checked against its gun's rate too), and the rest only on a key press.
const RATES := {
	"state": [40.0, 60.0],
	"shot": [25.0, 30.0],
	"knife": [6.0, 6.0],
	"loot": [20.0, 40.0],
	"world": [10.0, 20.0],
	"grenade": [2.0, 4.0],
	"drop": [6.0, 12.0],
	"revive": [6.0, 12.0],
	"ping": [2.0, 5.0],
	"mark": [3.0, 10.0],   # (pinging something for teammates)
	"lobby": [5.0, 15.0],
	"report": [80.0, 100.0],
	"kit": [1.0, 3.0],
	"carry": [6.0, 20.0],   # (health and loadout, for coming back after a crash, 0.40.63)
	"gear": [6.0, 20.0],   # (what they have on, for the others to see, 0.40.73)
	"use": [4.0, 8.0],
	"hideout": [15.0, 30.0],   # (hideout visits, 0.39.0: 10 a second)
	"hideout_act": [15.0, 30.0],   # (range shots and bag punches seen by party mates, 0.39.0)
	"account": [0.5, 4.0],
	"save": [3.0, 10.0],
	"spectate": [2.0, 8.0],   # (the dev spectator: the raid list, watching one)
}

## Strike points: each fades at STRIKE_FADE a second; KICK_AT kicks.
const KICK_AT := 20.0
const STRIKE_FADE := 0.1
const STRIKES := {
	"flood": 0.25,      # a request over its rate limit
	"bad_data": 1.0,    # a request that couldn't come from the real game (malformed, made-up items)
	"speed": 2.0,       # moved further than they could have
	"teleport": 6.0,    # moved much further than they could have
	"wall": 3.0,        # walked through a wall
	"item": 3.0,        # used, fired or dropped something they don't carry
	"god": 4.0,         # stayed up with no health left
	"extract": 4.0,     # said they extracted away from an open extract
}

## Strike kinds a bad connection can cause on its own (a lag spike bunches up moves, shots and timers). A kick for
## only these says "connection problem" and never counts toward an auto-ban (0.40.16). Only the rest are clear cheats.
const LAG_KINDS := ["flood", "speed", "teleport", "wall", "god", "extract"]
## Said to a player kicked for lag-type strikes only.
const LAG_KICK_TEXT := "Connection problem: you were disconnected to keep the raid fair. Check your connection and try again."
const CONTACT := "contact@bloxov.com"
## Added to a ban message so a player knows how to appeal.
const APPEAL_TEXT := "If you think this is a mistake, email " + CONTACT + " with your username."

## Movement allowance: refills at MOVE_SPEED m/s up to MOVE_SLACK m (sprint is 5.15 m/s; the slack covers a
## lag spike of ~1.5 s, a shove, a vault). Upward the same with CLIMB_* (jumps, ladders, stairs, hills); falling
## is free. A move over TELEPORT m is a bigger strike.
const MOVE_SPEED := 8.0
const MOVE_SLACK := 12.0
const CLIMB_SPEED := 5.0
const CLIMB_SLACK := 6.0
const TELEPORT := 30.0
## After putting a player back, their game's moves sent before it heard are ignored (no strikes) until one
## arrives this close to where they were put.
const FIX_NEAR := 2.5
## A move back to where they spawned (this close to their first position) is always allowed.
const SPAWN_NEAR := 3.0

## Off in tests that move players around freely.
var check_moves := true
## Set by Network: called as log_func.call(text).
var log_func := Callable()

var _buckets := {}   # peer -> {kind: [left, time]}
var _strikes := {}   # peer -> [points, time]
var _hard := {}      # peer -> true once they've earned a strike that lag can't cause
var _moves := {}     # peer -> {pos, time, flat, up, fixing}


## True if `peer` may make one more request of `kind` now (else it's dropped, and counts a little toward a kick).
func allow(peer: int, kind: String, now: float) -> bool:
	var rate: Array = RATES.get(kind, [10.0, 20.0])
	var peer_buckets: Dictionary = _buckets.get_or_add(peer, {})
	var bucket: Array = peer_buckets.get(kind, [rate[1], now])
	var left := minf(float(bucket[0]) + (now - float(bucket[1])) * float(rate[0]), float(rate[1]))
	if left < 1.0:
		peer_buckets[kind] = [left, now]
		return false
	peer_buckets[kind] = [left - 1.0, now]
	return true


## Adds a strike to `peer` (a STRIKES kind) and logs it. True when they've now earned a kick.
func strike(peer: int, kind: String, detail: String, now: float) -> bool:
	var old: Array = _strikes.get(peer, [0.0, now])
	var points := maxf(float(old[0]) - (now - float(old[1])) * STRIKE_FADE, 0.0) + float(STRIKES.get(kind, 1.0))
	_strikes[peer] = [points, now]
	if not kind in LAG_KINDS:
		_hard[peer] = true
	if kind != "flood" and log_func.is_valid():
		log_func.call("peer %d: %s (%s), %.1f strike points" % [peer, kind, detail, points])
	return points >= KICK_AT


## True if `peer` has earned any strike that a bad connection can't explain (so a kick is for cheating, not lag).
func is_clear_cheat(peer: int) -> bool:
	return _hard.has(peer)


## Current strike points (after fading).
func strike_points(peer: int, now: float) -> float:
	var old: Array = _strikes.get(peer, [0.0, now])
	return maxf(float(old[0]) - (now - float(old[1])) * STRIKE_FADE, 0.0)


## Checks a move to `pos`. Returns "" if it's fine (it becomes their position), else what was wrong ("speed",
## "teleport", "wall", or "fixing": still waiting for their game to take the last put-back) and they stay at
## position_of(peer). `blocked`: called as blocked.call(from, to) -> bool, true if a wall is in the way.
func check_move(peer: int, pos: Vector3, now: float, blocked := Callable()) -> String:
	var m: Dictionary = _moves.get(peer, {})
	if m.is_empty() or not check_moves:
		_moves[peer] = {"pos": pos, "time": now, "flat": MOVE_SLACK, "up": CLIMB_SLACK, "fixing": false,
			"spawn": pos if m.is_empty() else m["spawn"]}
		return ""
	# Fell out of the world: the game puts you back where you spawned (Player.kill_height). Always allowed.
	if pos.distance_to(m["spawn"]) < SPAWN_NEAR:
		m["pos"] = pos
		m["time"] = now
		m["fixing"] = false
		return ""
	var dt := clampf(now - float(m["time"]), 0.0, 2.0)
	m["time"] = now
	m["flat"] = minf(float(m["flat"]) + dt * MOVE_SPEED, MOVE_SLACK)
	m["up"] = minf(float(m["up"]) + dt * CLIMB_SPEED, CLIMB_SLACK)
	var from: Vector3 = m["pos"]
	if m["fixing"]:
		if pos.distance_to(from) > FIX_NEAR:
			return "fixing"
		m["fixing"] = false
	var step := pos - from
	var flat := Vector2(step.x, step.z).length()
	var up := maxf(step.y, 0.0)
	var problem := ""
	if flat > TELEPORT or up > TELEPORT:
		problem = "teleport"
	elif flat > float(m["flat"]) or up > float(m["up"]):
		problem = "speed"
	elif flat > 0.3 and blocked.is_valid() and blocked.call(from, pos):
		problem = "wall"
	if problem != "":
		m["fixing"] = true
		return problem
	m["flat"] = float(m["flat"]) - flat
	m["up"] = float(m["up"]) - up
	m["pos"] = pos
	return ""


## Where the server has `peer` (their last move that passed), or null if it hasn't seen one.
func position_of(peer: int) -> Variant:
	return _moves[peer]["pos"] if _moves.has(peer) else null


## Forgets a player's movement (a new raid starts them fresh wherever they spawn).
func reset_moves(peer: int) -> void:
	_moves.erase(peer)


## A player came back on a new connection (the 2-minute reconnect, 0.31.5): their strikes come with them.
func rebind(old: int, new: int) -> void:
	if _strikes.has(old):
		_strikes[new] = _strikes[old]
	if _hard.has(old):
		_hard[new] = true
	forget(old)
	_moves.erase(new)


func forget(peer: int) -> void:
	_buckets.erase(peer)
	_strikes.erase(peer)
	_hard.erase(peer)
	_moves.erase(peer)


# --- What a player carries (0.25.1) ---------------------------------------------------

## Adds up the items in stack entries (GridInventory.stack_data) into `counts` (item id -> how many): each
## stack's count, the attachments on a gun, and the rounds loaded in it (as its ammo). Malformed entries count
## for nothing.
static func count_stacks(entries: Array, counts: Dictionary) -> Dictionary:
	for entry: Variant in entries:
		var stack := GridInventory.data_stack(entry)
		if stack == null:
			continue
		counts[stack.id] = int(counts.get(stack.id, 0)) + stack.count
		for part: Variant in stack.attachments.values():
			counts[part] = int(counts.get(part, 0)) + 1
		var ammo := String(ItemDB.item(stack.id).get("ammo", ""))
		if stack.loaded > 0 and ammo != "":
			counts[ammo] = int(counts.get(ammo, 0)) + stack.loaded
	return counts


## Everything in a container's net_data() (LootContainer: its grid, and a body's gear slots), counted.
static func count_container(data: Array) -> Dictionary:
	var counts := {}
	if data.size() >= 3 and data[2] is Array:
		count_stacks(data[2], counts)
	if data.size() == 4 and data[3] is Array:
		for slot: Variant in data[3]:
			if slot is Array and slot.size() >= 3 and slot[2] is Array:
				count_stacks(slot[2], counts)
	return counts


## A player changed a container from `before` to `after` (counted): what they took is now carried, and what they
## put in must have been. Returns the first item they put in without carrying it ("" = fine; only then is
## `carried` updated).
static func move_items(carried: Dictionary, before: Dictionary, after: Dictionary) -> String:
	var ids := before.keys()
	for id: Variant in after:
		if not before.has(id):
			ids.append(id)
	for id: Variant in ids:
		if int(after.get(id, 0)) - int(before.get(id, 0)) > int(carried.get(id, 0)):
			return id
	for id: Variant in ids:
		carried[id] = int(carried.get(id, 0)) - (int(after.get(id, 0)) - int(before.get(id, 0)))
	return ""


## Stack entries a player dropped (or their body), cut down to what they carry: entries they can't cover are left
## out. What's kept comes out of `carried`. Returns [kept entries, how many were left out].
static func take_entries(carried: Dictionary, entries: Array) -> Array:
	var kept := []
	var refused := 0
	for entry: Variant in entries:
		var counts := count_stacks([entry], {})
		if counts.is_empty():
			continue
		var covered := true
		for id: Variant in counts:
			covered = covered and int(counts[id]) <= int(carried.get(id, 0))
		if not covered:
			refused += 1
			continue
		for id: Variant in counts:
			carried[id] = int(carried[id]) - int(counts[id])
		kept.append(entry)
	return [kept, refused]


## Takes `amount` of `id` out of `carried` (a round fired, a grenade thrown). False (and nothing taken) if they
## don't have that many.
static func use_item(carried: Dictionary, id: String, amount := 1) -> bool:
	if int(carried.get(id, 0)) < amount:
		return false
	carried[id] = int(carried[id]) - amount
	return true
