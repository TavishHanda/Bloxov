class_name ServerRing
extends Node
## Several game servers on one host (0.41.83; docs/context/ONLINE.md, "Several game servers"). One game server uses one
## processor core and holds a few raids, so a bigger machine runs several, each a whole server with its own players,
## parties, queue and raids. This node is one server's line to the others: it checks in with the Stash API every second
## ("beat": how full it is, and how full they are) and sends players over when the other one is where they belong:
##   - a friend's party code from another server (`find_party`),
##   - a queue with no raid free here and one free there (`place`), or people already waiting for that map there,
##   - an account whose character stands in a raid there (the Stash API answers "elsewhere", NetAccounts.handle),
##   - everyone in the hideout, when this server is being emptied for an update (`draining`).
## A move: the server settles and lets go of the account, then tells the game which server and gives it a ticket
## (Network._move); the game connects there, signs in with its token and hands the ticket in (Network._arrive), and the
## party is put together again and queued as it was. Tickets are signed with the host's own secret, so nobody can write one.
## Only made when BLOXOV_SEAT is set (deploy/); a server alone (Heroku) has none and does everything as before.
## (Part of net.gd, an autoload: it must not name player or gun scripts.)

const BEAT_EVERY := 1.0
## Others not heard about for this long (the Stash API is down): act as if alone.
const FORGET_AFTER := 5.0
const TICKET_LIFE := 40.0
## A party that has just been sent here isn't sent on again for this long.
const SETTLE := 10.0
## The rest of a party has this long to arrive before those who have carry on without them.
const PARTY_WAIT := 15.0
## A group on its way to another server counts as queued there for this long (until that server's own numbers show it).
const ON_THE_WAY := 5.0

var net: Node
var api: StashClient
var seat := 1
## The other servers as they last said: [{seat, boot, status}], this one and emptying ones left out.
var others: Array = []
## This server is to empty itself (deploy/update.sh): no new raids; its raids play out.
var draining := false
## Peers on their way out -> server time they were told: whatever they still send is ignored.
var leaving := {}
## Groups sent to queue elsewhere: [{seat, map, count, until}].
var _sent := []
## Groups arriving: ticket key -> {ticket, peers: {index: peer}, until}.
var _arriving := {}
var _beat_left := 0.0
var _beating := false
var _heard := -FORGET_AFTER
var _look_left := 0.0
var _secret: PackedByteArray


static func from_environment(owner_net: Node, stash: StashClient) -> ServerRing:
	var text := OS.get_environment("BLOXOV_SEAT").strip_edges()
	return make(owner_net, stash, text.to_int()) if text.is_valid_int() and text.to_int() > 0 and stash != null else null


static func make(owner_net: Node, stash: StashClient, at_seat: int) -> ServerRing:
	var ring := ServerRing.new()
	ring.name = "ServerRing"
	ring.net = owner_net
	ring.api = stash
	ring.seat = at_seat
	ring._secret = ("bloxov-ticket:" + stash.token).to_utf8_buffer()
	return ring


func _process(delta: float) -> void:
	_beat_left -= delta
	if _beat_left <= 0.0 and not _beating:
		_beat_left = BEAT_EVERY
		_beat()
	_look_left -= delta
	if _look_left > 0.0:
		return
	_look_left = 0.25
	var now: float = net._now()
	if now - _heard > FORGET_AFTER:
		others = []
	for peer: int in leaving.keys():
		if now - float(leaving[peer]) > 8.0:   # (told to go and still here)
			leaving.erase(peer)
			if net._peer_open(peer):
				net.multiplayer.multiplayer_peer.disconnect_peer(peer)
	_finish_arrivals(now)
	_sent = _sent.filter(func(group: Dictionary) -> bool: return group["until"] > now)
	for map: int in net.matchmaker.no_room.keys():
		var to := best_seat(map)
		if to != 0:
			_send_parties(net.matchmaker.no_room[map].filter(_can_send), to, "queue")
	if draining:
		_send_everyone()


func _beat() -> void:
	_beating = true
	var reply: Dictionary = await api.request("beat", {"server": net.accounts.boot, "seat": seat, "status": status()})
	_beating = false
	if reply.has("error") or not reply.get("servers") is Array:
		return
	_heard = net._now()
	others = (reply["servers"] as Array).filter(func(s: Variant) -> bool:
		return s is Dictionary and int(s["seat"]) != seat and s.get("drain") != true and s.get("status") is Dictionary)
	set_draining(reply.get("drain") == true)


func set_draining(on: bool) -> void:
	if on == draining:
		return
	draining = on
	net.matchmaker.closed = on
	net._log("emptying this server: no new raids here" if on else "open again")


## What the others and the front door (server/src/door.js) hear about this server.
func status() -> Dictionary:
	var mm: Matchmaker = net.matchmaker
	var queues := {}
	for map in mm.map_count:
		queues[str(map)] = mm.queued_count(map)
	var out := mm.stats_data()
	out.merge({"max_online": net.max_online, "max_raids": mm.max_raids, "queues": queues, "parties": mm.open_parties(),
		"watch": net.watch.raids_here(),
		"version": net.version(), "net_version": net.net_version()})
	return out


## The player counts of every server together (the owner's player history: one line, not one per server).
func totals() -> Dictionary:
	var out: Dictionary = net.matchmaker.stats_data()
	for other: Dictionary in others:
		for key: String in out:
			out[key] = int(out[key]) + int(other["status"].get(key, 0))
	return out


func _usable(other: Dictionary) -> bool:
	return int(other["status"].get("net_version", -1)) == net.net_version()


func _raids_free(other: Dictionary) -> int:
	return int(other["status"].get("max_raids", 0)) - int(other["status"].get("raids", 0))


## How many wait for `map` there, those on their way from here included.
func _queued_there(other: Dictionary, map: int) -> int:
	var count := int((other["status"].get("queues", {}) as Dictionary).get(str(map), 0))
	for group: Dictionary in _sent:
		if group["seat"] == int(other["seat"]) and group["map"] == map and group["until"] > net._now():
			count += int(group["count"])
	return count


## The server to queue for `map` on, when it isn't this one (0 = stay): one where people already wait for that map and
## there's a place with them, else the one with the most raids free. A free raid that the people waiting there will fill
## is not free: sending a whole line after one raid would only move the line.
func best_seat(map: int) -> int:
	var best := 0
	var best_score := 0
	for other: Dictionary in others:
		var free := _raids_free(other)
		if not _usable(other) or free <= 0:
			continue
		for m: int in net.matchmaker.map_count:
			free -= ceili(_queued_there(other, m) / float(Matchmaker.MAX_PLAYERS))
		var place_left := free >= 0 and _queued_there(other, map) % Matchmaker.MAX_PLAYERS > 0
		var score := maxi(free, 0) + (100 if place_left else 0)
		if score > best_score:
			best = int(other["seat"])
			best_score = score
	return best


## Whether every raid on every server is taken (the queue then says how many are ahead).
func all_full() -> bool:
	return others.all(func(o: Dictionary) -> bool: return not _usable(o) or _raids_free(o) <= 0)


## `peer`'s party has just queued: sends it on if this server has no raid free and another has, or if nobody waits for
## their map here and somebody does there.
func place(peer: int) -> void:
	var mm: Matchmaker = net.matchmaker
	var party := mm.party_of(peer)
	var map := int(party.get("map", 0))
	var to := best_seat(map)
	if to == 0 or not _can_send(mm.players[peer]["party"]):
		return
	var alone: bool = mm.queued_count(map) <= party["members"].size()
	var there: Dictionary = others.filter(func(o: Dictionary) -> bool: return int(o["seat"]) == to)[0]
	var company := _queued_there(there, map) > 0
	if not mm.has_room() or (alone and company):
		_send_parties([mm.players[peer]["party"]], to, "queue")


## START NOW with no raid free here: true if the party was sent to a server that has one.
func start_elsewhere(peer: int) -> bool:
	var mm: Matchmaker = net.matchmaker
	var code: String = mm.players[peer]["party"]
	var to := best_seat(int(mm.party_of(peer).get("map", 0)))
	if to == 0 or mm.has_room() or not mm.is_leader(peer) or not _can_send(code):
		return false
	_send_parties([code], to, "start")
	return true


## A party code nobody has here: true if it's on another server, and `peer` is on the way there.
func find_party(peer: int, code: String) -> bool:
	code = code.strip_edges().to_upper()
	var mm: Matchmaker = net.matchmaker
	if mm.parties.has(code) or not mm.players.has(peer) or int(mm.players[peer]["raid"]) != 0 or net._not_back.has(peer):
		return false
	for other: Dictionary in others:
		if _usable(other) and (other["status"].get("parties", []) as Array).has(code):
			mm.leave_party(peer)
			_send(peer, int(other["seat"]), {"go": "join", "code": code, "size": 1, "index": 0})
			return true
	return false


## The dev spectator (NetWatch) picked a raid on another server: true if they're on the way there. That server looks up
## for itself whether the account may watch.
func send_to_watch(peer: int, to: int, raid: int) -> bool:
	if leaving.has(peer) or not others.any(func(o: Dictionary) -> bool: return int(o["seat"]) == to and _usable(o)):
		return false
	var mm: Matchmaker = net.matchmaker
	net.watch.stop(peer, false)
	mm.leave_party(peer)
	_send(peer, to, {"go": "watch", "raid": raid, "code": mm.players[peer]["party"], "size": 1, "index": 0})
	return true


## All of them in the hideout and back from their last raid, and not only just sent here themselves.
func _can_send(code: String) -> bool:
	var mm: Matchmaker = net.matchmaker
	var party: Dictionary = mm.parties.get(code, {})
	return not party.is_empty() and not party.get("moving", false) \
		and (draining or mm._clock - float(party.get("came", -SETTLE)) >= SETTLE) \
		and party["members"].all(func(p: int) -> bool:
			return int(mm.players[p]["raid"]) == 0 and not net._not_back.has(p) and not leaving.has(p) and not net.watch.has(p) and net._peer_open(p))


func _send_everyone() -> void:
	var mm: Matchmaker = net.matchmaker
	for code: String in mm.parties.keys():
		var party: Dictionary = mm.parties[code]
		if not _can_send(code):
			continue
		var to := best_seat(int(party.get("map", 0)))
		if to == 0:   # (no raid free anywhere: any server will do for the hideout)
			var up := others.filter(_usable)
			to = int(up[0]["seat"]) if not up.is_empty() else 0
		if to != 0:
			_send_parties([code], to, "queue" if party["queued"] else "")


func _send_parties(codes: Array, to: int, go: String) -> void:
	var mm: Matchmaker = net.matchmaker
	if codes.is_empty():
		return
	for code: String in codes:
		var party: Dictionary = mm.parties[code]
		party["moving"] = true
		var members: Array = party["members"].duplicate()
		if go != "":
			_sent.append({"seat": to, "map": int(party.get("map", 0)), "count": members.size(), "until": net._now() + ON_THE_WAY})
		for i in members.size():
			_send(members[i], to, {"go": go, "code": code, "size": members.size(), "index": i,
				"map": int(party.get("map", 0)), "waited": mm._clock - float(party["queued_at"]) if party["queued"] else 0.0})


## One player goes: what they did here is saved and their account let go first, so the other server reads it whole.
func _send(peer: int, to: int, ticket: Dictionary) -> void:
	leaving[peer] = net._now()
	var signed: bool = net.accounts.signed_in(peer)
	ticket["signed"] = signed
	if signed:
		var record: Dictionary = net.accounts.by_peer[peer]
		net.accounts.sign_out(peer)
		await net.accounts.let_go(record)
	leaving[peer] = net._now()
	if net._peer_open(peer):
		net._log("%s goes to server %d (%s)" % [net.matchmaker.players[peer]["name"], to, ticket["go"] if ticket["go"] != "" else "hideout"])
		net._move.rpc_id(peer, to, write_ticket(ticket, to), "")


# --- Tickets --------------------------------------------------------------------------

func write_ticket(data: Dictionary, to: int) -> String:
	data = data.duplicate()
	data["to"] = to
	data["until"] = Time.get_unix_time_from_system() + TICKET_LIFE
	var body := Marshalls.utf8_to_base64(JSON.stringify(data))
	return body + "." + _sign(body)


## The ticket's fields, or {} for one that isn't ours, is for another server or is too old.
func read_ticket(text: String) -> Dictionary:
	if text.length() > 1000 or text.get_slice_count(".") != 2 or not _same(text.get_slice(".", 1), _sign(text.get_slice(".", 0))):
		return {}
	var data: Variant = JSON.parse_string(Marshalls.base64_to_utf8(text.get_slice(".", 0)))
	if not data is Dictionary or int(data["to"]) != seat or float(data["until"]) < Time.get_unix_time_from_system():
		return {}
	return data


func _sign(body: String) -> String:
	return Crypto.new().hmac_digest(HashingContext.HASH_SHA256, _secret, body.to_utf8_buffer()).hex_encode()


func _same(a: String, b: String) -> bool:
	return Crypto.new().constant_time_compare(b.to_utf8_buffer(), a.to_utf8_buffer())


## `peer` came from another server with a ticket. The party goes on when all of it is here and signed in.
func arrive(peer: int, text: String) -> void:
	var ticket := read_ticket(text)
	if ticket.is_empty():
		return
	var key := "%s:%s" % [ticket["code"], ticket["go"]]
	if not _arriving.has(key):
		_arriving[key] = {"ticket": ticket, "peers": {}, "until": net._now() + PARTY_WAIT}
	_arriving[key]["peers"][int(ticket["index"])] = peer


func _finish_arrivals(now: float) -> void:
	var mm: Matchmaker = net.matchmaker
	for key: String in _arriving.keys():
		var group: Dictionary = _arriving[key]
		var ticket: Dictionary = group["ticket"]
		var here := []
		var order: Array = group["peers"].keys()
		order.sort()   # (0 = the leader)
		for index: int in order:
			var peer: int = group["peers"][index]
			if mm.players.has(peer) and int(mm.players[peer]["raid"]) == 0:
				here.append(peer)
		var ready: bool = here.size() >= int(ticket["size"]) and here.all(func(p: int) -> bool:
			return not ticket["signed"] or net.accounts.signed_in(p))
		if not ready and now < float(group["until"]):
			continue
		_arriving.erase(key)
		if here.is_empty():
			continue
		var leader: int = here[0]
		if ticket["go"] == "join":
			var why := mm.join_party(leader, ticket["code"])
			if why != "":
				net._notice.rpc_id(leader, why)
			continue
		if ticket["go"] == "watch":
			net.watch.start(leader, int(ticket["raid"]))
			continue
		mm.take_code(leader, ticket["code"])
		var party := mm.party_of(leader)
		party["map"] = clampi(int(ticket["map"]), 0, mm.map_count - 1)
		party["came"] = mm._clock
		for i in range(1, here.size()):
			mm.join_party(here[i], mm.players[leader]["party"])
		var able: bool = here.all(func(p: int) -> bool: return not ticket["signed"] or net.accounts.signed_in(p))
		if ticket["go"] == "queue" and able:
			mm.set_queued(leader, true)
			party["queued_at"] = mm._clock - float(ticket["waited"])
			mm.already_waited(party["map"], float(ticket["waited"]))
		elif ticket["go"] == "start" and able and mm.has_room():
			net._send_raid_start(mm.start_now(leader))
