class_name NetWatch
extends RefCounted
## The server's side of the dev spectator (owner, 2027-01-02: filming the playtesters' raids): who watches which raid.
## Online a camera that flies anywhere would be a cheat, so the game on someone's computer never decides this: only an
## account marked in the database may (`accounts.spectator`, set by hand with `admin.js spectator <username>`), and it is
## looked up here for every request. The game only shows or hides a button.
##
## A spectator is not in the raid: they aren't in its list of players, take no place, have no body in the RaidWorld (the AI
## can't see or hear them), and nobody is told about them. Their `matchmaker.players[peer]["raid"]` stays 0, so everything a
## player can do in a raid (shoot, loot, open doors) is refused as it is for anyone in the hideout. They only listen.
## Raids on the host's other servers are in the list too (ServerRing), and picking one takes them there.
## (Part of net.gd, an autoload: it must not name player or gun scripts.)

var net: Node
## peer -> {"raid": id, "ready": their game has loaded the raid and listens}.
var by_peer := {}


func _init(owner: Node) -> void:
	net = owner


func allowed(peer: int) -> bool:
	return net.accounts != null and net.accounts.by_peer.has(peer) and net.accounts.by_peer[peer].get("spectator", false) == true


func has(peer: int) -> bool:
	return by_peer.has(peer)


func is_ready(peer: int) -> bool:
	return by_peer.has(peer) and by_peer[peer]["ready"]


## The spectators of raid `id` whose game is in it and can be sent to.
func peers_of(id: int) -> Array:
	return by_peer.keys().filter(func(peer: int) -> bool:
		return by_peer[peer]["raid"] == id and by_peer[peer]["ready"] and net._peer_open(peer))


## The raids on this server, for the list: [{id, map, left (s), players (names), bots}].
func raids_here() -> Array:
	var mm: Matchmaker = net.matchmaker
	var out := []
	for id: int in mm.raids:
		if mm.raid_time_left(id) > 0.0:
			out.append({"id": id, "map": int(mm.raids[id].get("map", 0)), "left": int(mm.raid_time_left(id)),
				"bots": int(mm.raids[id].get("bots", 0)),
				"players": mm.raids[id]["players"].map(func(peer: int) -> String: return str(mm.players[peer]["name"]))})
	return out


## A request from `peer`: "list", "watch" (raid `raid` on server `seat`), "ready" (their game has loaded it) or "stop".
func handle(peer: int, what: String, seat: int, raid: int) -> void:
	if what == "stop":
		stop(peer, false)
		return
	if not allowed(peer):
		net._log("peer %d asked to spectate and may not" % peer)
		return
	match what:
		"list":
			net._spectate_list.rpc_id(peer, _all_raids())
		"watch":
			if int(net.matchmaker.players[peer]["raid"]) != 0:
				return
			if net.ring != null and seat != net.ring.seat:
				if not net.ring.send_to_watch(peer, seat, raid):
					net._notice.rpc_id(peer, "That raid is over.")
			else:
				start(peer, raid)
		"ready":
			if by_peer.has(peer) and not by_peer[peer]["ready"]:
				_ready_now(peer)


func _all_raids() -> Array:
	var mine: int = net.ring.seat if net.ring != null else 0
	var out := raids_here()
	for raid: Dictionary in out:
		raid["seat"] = mine
	if net.ring != null:
		for other: Dictionary in net.ring.others:
			if not net.ring._usable(other) or not other["status"].get("watch") is Array:
				continue
			for raid: Dictionary in other["status"]["watch"]:
				# (numbers come back from the database as floats)
				out.append({"id": int(raid["id"]), "map": int(raid["map"]), "left": int(raid["left"]), "bots": int(raid["bots"]),
					"players": raid["players"], "seat": int(other["seat"])})
	return out


## `peer` watches raid `id`: out of their party and the queue, and their game loads the map.
func start(peer: int, id: int) -> void:
	var mm: Matchmaker = net.matchmaker
	if not allowed(peer) or int(mm.players[peer]["raid"]) != 0:
		return
	stop(peer, false)
	if not mm.raids.has(id) or not net._worlds.has(id) or mm.raid_time_left(id) <= 0.0:
		net._notice.rpc_id(peer, "That raid is over.")
		return
	mm.leave_party(peer)
	if mm.party_of(peer).get("queued", false):
		mm.set_queued(peer, false)
	net._forget_raid(peer)
	by_peer[peer] = {"raid": id, "ready": false}
	var raid: Dictionary = mm.raids[id]
	net._log("%s watches raid %d" % [mm.players[peer]["name"], id])
	net._watch_start.rpc_id(peer, raid["seed"], mm.raid_time_left(id), net._names_for(raid, peer), looks_of(raid), int(raid.get("map", 0)))


## Their game has the raid loaded: everything that has changed in it so far, and from now on all that happens.
func _ready_now(peer: int) -> void:
	by_peer[peer]["ready"] = true
	net._catch_up(peer, net._worlds.get(by_peer[peer]["raid"]))
	roster(peer)


## Who's in the raid, what they hold and wear (as it's loaded, and when a player came back on a new connection).
func roster(peer: int) -> void:
	var raid: Dictionary = net.matchmaker.raids.get(by_peer[peer]["raid"], {})
	if raid.is_empty():
		return
	var team: Array[int] = []
	net._raid_roster.rpc_id(peer, net._names_for(raid, peer), team, looks_of(raid))
	for other: int in raid["players"]:
		if net._fitted.has(other):
			net._player_parts.rpc_id(peer, other, net._fitted[other][0], net._fitted[other][1])
		if net._worn.has(other):
			net._player_gear.rpc_id(peer, other, net._worn[other])


func looks_of(raid: Dictionary) -> Dictionary:
	var out := {}
	for peer: int in raid["players"]:
		out[peer] = net.matchmaker.players[peer].get("look", "")
	return out


func stop(peer: int, tell: bool) -> void:
	if not by_peer.erase(peer):
		return
	net._forget_raid(peer)
	if tell and net._peer_open(peer):
		net._watch_over.rpc_id(peer)


## Raids that have closed (everyone left), and accounts that signed out meanwhile.
func tick() -> void:
	for peer: int in by_peer.keys():
		if not allowed(peer) or not net.matchmaker.raids.has(by_peer[peer]["raid"]):
			stop(peer, true)
