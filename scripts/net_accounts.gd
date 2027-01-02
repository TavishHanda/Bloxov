class_name NetAccounts
extends RefCounted
## The server's side of PvP accounts and the online stash (Stash update, 0.31; docs/archive/STASH_UPDATE_PLAN.md §5, §7).
## Net (net.gd) owns the RPCs and passes them here. A signed-in player's online profile lives in memory on the
## server (the source of truth while they're connected) and is written through to the Stash API after every change,
## one write at a time per account. The connection is the session: one per account (owner), TAKE OVER HERE moves it.
##
## Raids (plan §7.3-7.4): as a raid starts the server issues the kit from the saved loadout (the client's own kit
## list is ignored) and saves the profile as in the raid with the kit at risk; dying, leaving or dropping out keeps
## only the secure pocket; extracting (checked by the server) keeps what they came out with, which may not hold more
## than the server counted them carrying. A raid from before a server restart is put back as it was ("crash").
##
## The hideout (plan Phase 3, 0.31.3): the game still runs it and sends the whole profile after each change, and the
## server only takes a profile the last one could have become there (OnlineProfile.audit: nothing bought without
## paying a trader's price, no money from nowhere, no free repairs, marks or stash rows). One it can't is refused and
## the game gets the server's copy back. Ming's boxes are rolled here.

const IN_RAID := "in_raid"
const IDLE := "idle"
## Dying or leaving online: how long the server waits for the game's last word on the secure pocket (0.39.33).
## The game sends it as the raid ends; when it doesn't come (a crash, a lost connection), the pocket they came in
## with comes home, as before.
const DEATH_GRACE := 5.0

var net: Node
var api: StashClient
## This server run's id: raid ids are "<boot>-<n>", so a raid from an earlier run is known to be gone.
var boot := ""
## peer -> record: {account_id, username, profile, revision, raid: {state, id, snapshot}, results: [], busy, dirty,
## kit, final, extracted, ending, until, carried, display_name}
var by_peer := {}
## account id -> peer.
var by_account := {}
## account id -> times kicked for cheating since the server started (it restarts daily). KICKS_TO_BAN of them is a
## ban: 24 hours, then 7 days, then for good (the Stash API counts the bans).
var kicks := {}
const KICKS_TO_BAN := 2
## The wallet (0.40.0, WalletRules): usernames (lower case) that may give themselves test gems, from the host's
## BLOXOV_TEST_WALLET setting ("name1,name2"). Empty on a normal server.
var test_wallet: Array[String] = []
var _wallet_n := 0
## Username -> server time we last sent them on to the server their account is on (ServerRing). Not again for this long.
var _sent_on := {}
const SENT_ON_WAIT := 12.0


func _init(owner: Node, stash_api: StashClient) -> void:
	net = owner
	api = stash_api
	# (0.41.83: with the seat, so servers that start in the same second don't share one)
	boot = "%x%s" % [int(Time.get_unix_time_from_system()) % 0xFFFFFF, OS.get_environment("BLOXOV_SEAT").strip_edges().left(3)]
	for who in OS.get_environment("BLOXOV_TEST_WALLET").split(",", false):
		test_wallet.append(who.strip_edges().to_lower())


func signed_in(peer: int) -> bool:
	return by_peer.has(peer)


## Signed in and in a raid the server is counting for them.
func in_raid(peer: int) -> bool:
	return by_peer.has(peer) and by_peer[peer]["raid"]["state"] == IN_RAID


## A sign-in screen action from `peer`. Answers with Net._account_result.
func handle(peer: int, action: String, fields: Dictionary) -> void:
	var text := func(key: String, longest: int) -> String:
		var value: Variant = fields.get(key, "")
		return (value as String).left(longest) if value is String else ""
	var take_over: bool = fields.get("take_over") == true
	var reply: Dictionary
	match action:
		"sign_up":
			var username: String = text.call("username", 20)
			# (AI PMC names, 0.36.2: no account ever shares one with a bot)
			if NameFilter.is_blocked(username) or BotNames.is_bot_name(username):
				_answer(peer, action, {"error": "bad_username"})
				return
			reply = await api.request("signup", {"username": username, "password": text.call("password", 128),
				"display_name": _name(peer), "profile": OnlineProfile.fresh()})
		"sign_in":
			reply = await api.request("login", {"username": text.call("username", 20), "password": text.call("password", 128),
				"cancel_delete": fields.get("cancel_delete") == true})
		"resume":
			reply = await api.request("resume", {"token": text.call("token", 100)})
		"steam_sign_in":
			# SIGN IN WITH STEAM (0.39.43): the Stash API checks the ticket with Steam and finds the linked account.
			reply = await api.request("steam_login", {"ticket": text.call("ticket", 4096),
				"cancel_delete": fields.get("cancel_delete") == true})
		"steam_sign_up":
			var steam_name: String = text.call("username", 20)
			if NameFilter.is_blocked(steam_name) or BotNames.is_bot_name(steam_name):
				_answer(peer, action, {"error": "bad_username"})
				return
			reply = await api.request("steam_signup", {"ticket": text.call("ticket", 4096), "username": steam_name,
				"display_name": _name(peer), "profile": OnlineProfile.fresh()})
		"steam_link", "steam_unlink":
			# LINK STEAM / UNLINK STEAM on the account page: signed in; Steam then signs in to this account.
			var record: Dictionary = by_peer.get(peer, {})
			if record.is_empty():
				return
			var body := {"account_id": record["account_id"]}
			if action == "steam_link":
				body["ticket"] = text.call("ticket", 4096)
			reply = await api.request("steam_link" if action == "steam_link" else "steam_unlink", body)
			_answer(peer, action, reply)
			return
		"recover":
			reply = await api.request("recover", {"username": text.call("username", 20),
				"recovery_code": text.call("code", 20), "new_password": text.call("password", 128)})
		"rename":
			# CHANGE USERNAME (0.36.27): signed in, not in a raid, with their password; the API checks the rest
			# (same rules as signing up, not taken, once every 30 days). The connection stays signed in.
			var record: Dictionary = by_peer.get(peer, {})
			if record.is_empty():
				return
			var new_name: String = text.call("username", 20)
			if record["raid"]["state"] == IN_RAID:
				_answer(peer, action, {"error": "in_raid"})
				return
			if NameFilter.is_blocked(new_name) or BotNames.is_bot_name(new_name):
				_answer(peer, action, {"error": "bad_username"})
				return
			reply = await api.request("rename", {"account_id": record["account_id"], "username": new_name,
				"password": text.call("password", 128)})
			if not reply.has("error") and by_peer.get(peer) == record:
				net._log("%s is now %s" % [record["username"], reply["username"]])
				record["username"] = reply["username"]
			_answer(peer, action, reply if reply.has("error") else {"renamed": reply["username"],
				"next_change": reply.get("next_change", "")})
			return
		"export":
			# "Download my PvP data" (privacy): what the database keeps about them, read-only.
			var record: Dictionary = by_peer.get(peer, {})
			if not record.is_empty():
				_answer(peer, action, await api.request("export", {"account_id": record["account_id"]}))
			return
		"sign_out", "delete":
			var record: Dictionary = by_peer.get(peer, {})
			if record.is_empty():
				return
			if record["raid"]["state"] == IN_RAID:
				_answer(peer, action, {"error": "in_raid"})
				return
			sign_out(peer)
			reply = await api.request("logout" if action == "sign_out" else "delete", {"account_id": record["account_id"]})
			_answer(peer, action, reply if reply.has("error") else {"done": true, "delete_on": reply.get("delete_on", "")})
			return
		"wallet", "pass_buy", "pass_claim", "shop_buy", "stash_gems", "test_gems":
			_wallet_action(peer, action, fields)
			return
		"gems_buy":
			_gems_buy(peer, fields)
			return
		"gems_start":
			_gems_start(peer, fields)
			return
		_:
			return
	# Sent there a moment ago and back here: that server has just gone down. Its raid is lost once it's back or given up
	# on (a few seconds), so ask again until then instead of sending them round in circles.
	while action == "resume" and reply.has("elsewhere") and net._now() - float(_sent_on.get(reply["username"], -INF)) < SENT_ON_WAIT:
		await net.get_tree().create_timer(1.5).timeout
		if not net.matchmaker.players.has(peer):
			return
		reply = await api.request("resume", {"token": reply["token"]})
	if not net.matchmaker.players.has(peer) or (net.ring != null and net.ring.leaving.has(peer)):
		if net.ring != null and reply.has("account_id") and not by_account.has(reply["account_id"]):
			api.request("release", {"account_id": reply["account_id"]})
		return   # (gone while the API answered)
	if reply.has("error"):
		_answer(peer, action, reply)
		return
	if reply.has("elsewhere"):
		# (0.41.83) The account is on another of the host's servers: their game carries on signing in there (that server
		# asks about the raid it's in, or whether to take over).
		_sent_on[reply["username"]] = net._now()
		net.send_to_seat(peer, int(reply["elsewhere"]), str(reply["token"]))
		return
	var other: int = by_account.get(reply["account_id"], 0)
	if other != 0 and other != peer and in_raid(other) and net.can_rejoin(other):
		if fields.get("rejoin") != true and not take_over:
			# (0.40.63) Their character is still in a raid and this game isn't in it (it was closed or crashed): it asks
			# whether to go back. Their answer is "resume" with `rejoin` and `fresh`, or with `take_over` (give it up).
			_answer(peer, action, {"error": "raid_waiting", "token": reply["token"], "username": reply["username"],
				"left": net.rejoin_left(other)})
			return
		if by_peer.has(peer):
			sign_out(peer)
		# Back after a dropped connection (Net.RECONNECT_TIME): the server's copy of them and their raid carry on.
		# Their old connection may not have closed yet as far as the server knows: it goes now, place kept.
		if not net._away.has(other):
			if net._peer_open(other):   # (a game that's still running there stays out: it would take the place back)
				net._account_result.rpc_id(other, "signed_out", false, {"error": "taken_over"})
			var open: bool = net._peer_open(other)
			net._on_peer_left(other)
			if open:
				net.multiplayer.multiplayer_peer.disconnect_peer(other)
		var back: Dictionary = by_peer[other]
		var fresh: bool = fields.get("fresh") == true
		if fields.get("rejoin") == true:
			by_peer.erase(other)
			by_peer[peer] = back
			by_account[back["account_id"]] = peer
			back["display_name"] = _name(peer)
			var answer := {"username": back["username"], "token": reply["token"], "profile": back["profile"],
				"rejoin": true, "fresh": fresh, "steam_linked": reply.get("steam_linked") == true,
				"spectator": back.get("spectator") == true}
			if fresh:   # (the raid it loads next is played with this profile's character)
				_answer(peer, action, answer)
				net.rejoin(other, peer, true)
				_load_wallet(peer)
			else:
				net.rejoin(other, peer)
				_answer(peer, action, answer)
			return
		# Given up: lost as if they'd left the raid. The server's copy (just settled) carries on here.
		net.lose_raid(other, "left")
		by_peer[peer] = back
		by_account[back["account_id"]] = peer
		back["display_name"] = _name(peer)
		net.recheck_look(peer)
		_load_wallet(peer)
		_answer(peer, action, {"username": back["username"], "token": reply["token"], "profile": back["profile"],
			"steam_linked": reply.get("steam_linked") == true, "spectator": back.get("spectator") == true, "gave_up": true})
		return
	if other != 0 and other != peer:
		if not take_over:
			_answer(peer, action, {"error": "in_use"})
			return
		net._log("%s took over their account from peer %d" % [reply["username"], other])
		sign_out(other)
		if net._peer_open(other):
			net._account_result.rpc_id(other, "signed_out", false, {"error": "taken_over"})
	if by_peer.has(peer):
		sign_out(peer)
	_bind(peer, reply)
	_load_wallet(peer)
	var record: Dictionary = by_peer[peer]
	var out := {"username": reply["username"], "token": reply["token"], "profile": record["profile"],
		"steam_linked": reply.get("steam_linked") == true, "spectator": record["spectator"]}
	if reply.has("recovery_code"):
		out["recovery_code"] = reply["recovery_code"]
	_answer(peer, action, out)


func _answer(peer: int, action: String, data: Dictionary) -> void:
	if net._peer_open(peer):
		net._account_result.rpc_id(peer, action, not data.has("error"), data)


func _name(peer: int) -> String:
	return str(net.matchmaker.players[peer]["name"]) if net.matchmaker.players.has(peer) else ""


func _bind(peer: int, reply: Dictionary) -> void:
	var profile := OnlineProfile.clean(reply.get("profile"))
	if profile.is_empty():
		profile = OnlineProfile.fresh()
	var raid: Dictionary = reply.get("raid", {}) if reply.get("raid") is Dictionary else {}
	var record := {"account_id": reply["account_id"], "username": reply["username"], "profile": profile,
		"revision": int(reply.get("revision", 1)), "raid": {"state": IDLE, "id": null, "snapshot": null},
		"results": [], "busy": false, "dirty": false, "kit": {}, "final": null, "extracted": false,
		"ending": "", "until": 0.0, "carried": null, "display_name": _name(peer), "kills": [],
		"wallet": WalletRules.clean({}), "wallet_ready": false, "wallet_busy": false, "pass_xp_due": 0,
		"spectator": reply.get("spectator") == true}   # (may watch raids: NetWatch)
	by_peer[peer] = record
	by_account[record["account_id"]] = peer
	net._log("%s signed in (peer %d)" % [record["username"], peer])
	if raid.get("state") == IN_RAID:
		# A raid the server never finished: from an earlier run (a restart or crash: the gear comes back, owner
		# 2026-11-04), or from this run (they dropped out before it was saved: lost, as when leaving).
		var raid_id := str(raid.get("id", ""))
		var snapshot: Variant = raid.get("snapshot")
		var crashed := not raid_id.begins_with(boot + "-")
		if crashed and snapshot is Dictionary and OnlineProfile.loadout_ok(snapshot):
			profile["loadout"] = snapshot
		record["raid"] = {"state": IN_RAID, "id": raid_id, "snapshot": snapshot}
		_finish(record, "crash" if crashed else "left", 0)
		net._log("%s: raid %s put right as %s" % [record["username"], raid_id, "crash" if crashed else "left"])
	elif record["display_name"] != str(reply.get("display_name", "")):
		_persist(record)   # (the name they play under: what others see, never the username)


## The anti-cheat kicked them (Net.kick). Kicked again on the same day: banned.
## `counts` false (a connection-problem kick): logged only, never toward a ban.
func kicked(peer: int, reason: String, counts := true) -> void:
	var record: Dictionary = by_peer.get(peer, {})
	if record.is_empty():
		return
	if not counts:
		net._log("%s kicked (connection problem, not counted): %s" % [record["username"], reason])
		return
	var account: String = record["account_id"]
	kicks[account] = int(kicks.get(account, 0)) + 1
	net._log("%s kicked (%d today): %s" % [record["username"], kicks[account], reason])
	if int(kicks[account]) < KICKS_TO_BAN:
		return
	kicks.erase(account)
	var reply: Dictionary = await api.request("ban", {"account_id": account, "reason": "kicked for cheating %d times" % KICKS_TO_BAN})
	if reply.has("error"):
		net._log("%s: the ban didn't save (%s)" % [record["username"], reply["error"]])
	else:
		net._log("BANNED %s %s" % [record["username"], "for good" if reply.get("permanent") == true else "until " + str(reply.get("until", ""))])


## The shop skins `peer`'s account may wear: what it owns, but not what a refund locked ([] when not signed in or not loaded yet).
func owned_skins(peer: int) -> Array:
	var record: Dictionary = by_peer.get(peer, {})
	return WalletRules.usable(record["wallet"]) if not record.is_empty() and record.get("wallet_ready", false) else []


## Signed out, taken over, or gone: a raid they're in counts as left (gear lost).
func sign_out(peer: int) -> void:
	var record: Dictionary = by_peer.get(peer, {})
	if record.is_empty():
		return
	if record["raid"]["state"] == IN_RAID:
		# (gone for good: no last word on the secure pocket is coming, so settle it now)
		_settle(peer, record, record["ending"] if record["ending"] != "" else "left")
	by_peer.erase(peer)
	if by_account.get(record["account_id"]) == peer:
		by_account.erase(record["account_id"])
	net.recheck_look(peer)
	if net.ring != null:
		let_go(record)


## (0.41.83, several servers) Once the last of a player who left is saved, any server may have the account. Waits for that
## (at most 20 s: a database that's down). Nothing is let go if they've signed in here again meanwhile.
func let_go(record: Dictionary) -> void:
	if record.get("let_go", false):
		while not record.get("gone", false):
			await net.get_tree().process_frame
		return
	record["let_go"] = true
	var until: float = net._now() + 20.0
	while net._now() < until and (record["busy"] or record["wallet_busy"]):
		await net.get_tree().process_frame
	if not by_account.has(record["account_id"]):
		await api.request("release", {"account_id": record["account_id"]})
	record["gone"] = true


## (0.41.83) Another server has this account now (this one had been out of reach): our copy is old. The player goes.
func _lost_to_other(record: Dictionary) -> void:
	record["results"].clear()
	record["dirty"] = false
	var peer: int = by_account.get(record["account_id"], 0)
	if peer == 0 or by_peer.get(peer) != record:
		return
	net._log("%s: another server has this account now" % record["username"])
	by_peer.erase(peer)
	by_account.erase(record["account_id"])
	if net._peer_open(peer):
		net._account_result.rpc_id(peer, "signed_out", false, {"error": "taken_over"})
		net.multiplayer.multiplayer_peer.disconnect_peer(peer)


## The hideout's whole PvP profile from the client (until the server runs the hideout, plan Phase 3). Not during a
## raid. The server keeps its own stats.
func save(peer: int, data: Variant) -> bool:
	var record: Dictionary = by_peer.get(peer, {})
	if record.is_empty() or record["raid"]["state"] == IN_RAID or int(net.matchmaker.players[peer]["raid"]) != 0:
		return true
	var clean := OnlineProfile.clean(data)
	if clean.is_empty():
		return false
	clean["stats"] = record["profile"]["stats"]
	var why := OnlineProfile.audit(record["profile"], clean)
	if why != "":
		# Refused: their game shows the server's copy again. Not a strike (a lag-crossed save can land here too).
		net._log("%s: hideout change refused (%s)" % [record["username"], why])
		if net._peer_open(peer):
			net._profile_sync.rpc_id(peer, record["profile"])
			net._notice.rpc_id(peer, "The server didn't accept that change, so your PvP stash is back as it was.")
		return true
	record["profile"] = clean
	_persist(record)
	return true


## One of Ming's boxes, rolled here (PvP): their game is told what came out and gets the stash with it in.
func open_box(peer: int, box: String) -> void:
	var record: Dictionary = by_peer.get(peer, {})
	if record.is_empty() or record["raid"]["state"] == IN_RAID:
		return
	var id := OnlineProfile.open_box(record["profile"], box)
	if id != "":
		_persist(record)
	if net._peer_open(peer):
		net._box_result.rpc_id(peer, box, id)
		net._profile_sync.rpc_id(peer, record["profile"])


## Expeditions (0.38.0, PvP): leave. The server checks the truck and the entry money on its own copy and starts the
## PvP stash over (OnlineProfile.leave_expedition); their game gets the result and the new stash.
func leave_expedition(peer: int) -> void:
	var record: Dictionary = by_peer.get(peer, {})
	if record.is_empty() or record["raid"]["state"] == IN_RAID:
		return
	var fresh := OnlineProfile.leave_expedition(record["profile"])
	if not fresh.is_empty():
		record["profile"] = fresh
		_persist(record)
		net._log("%s: left on an expedition (%d trips)" % [record["username"], int(fresh["expeditions"])])
	if net._peer_open(peer):
		net._expedition_result.rpc_id(peer, not fresh.is_empty())
		net._profile_sync.rpc_id(peer, record["profile"])


## A raid is starting with `peer` in it: issue their kit (the loadout saved on the server) and put it at risk.
## Returns the kit, or {} when they aren't signed in (then their game's own kit list counts, as before accounts).
func raid_starting(peer: int, raid: int) -> Dictionary:
	var record: Dictionary = by_peer.get(peer, {})
	if record.is_empty():
		return {}
	if record["raid"]["state"] == IN_RAID:
		_settle(peer, record, record["ending"] if record["ending"] != "" else "left")
	var kit: Dictionary = record["profile"].get("loadout", {})
	record["kit"] = kit
	record["final"] = null
	record["extracted"] = false
	record["kills"] = []
	record["marks"] = []
	record["at"] = ""
	record["day"] = Quests.today()   # (whose daily quests it counts for)
	record["raid"] = {"state": IN_RAID, "id": "%s-%d" % [boot, raid], "snapshot": kit}
	record["profile"]["loadout"] = OnlineProfile.death_loadout(kit)
	record["profile"]["free_kit_raid"] = -1
	_persist(record)
	return kit


## They killed an AI in their raid (net.gd's _damage): counted here for their PvP quests, which move when they
## extract (as Quests.raid_ended does offline). `weapon` is the gun's item id ("" for the knife), `tags` what the
## server saw of the kill ("quiet", "far", "grenade"; Quests.kill_tags).
func raid_kill(peer: int, target: String, weapon: String, tags: Array = []) -> void:
	var record: Dictionary = by_peer.get(peer, {})
	if not record.is_empty() and record["raid"]["state"] == IN_RAID:
		record["kills"].append([target, weapon, tags])


## They searched a container the server let them open: its places count for their visit quests (Quests.marks_of).
func raid_marks(peer: int, marks: Array) -> void:
	var record: Dictionary = by_peer.get(peer, {})
	if record.is_empty() or record["raid"]["state"] != IN_RAID:
		return
	for mark: Variant in marks:
		if not record.get_or_add("marks", []).has(mark):
			record["marks"].append(mark)


## The server accepted their extract (at `at`, the extract's node name, on `map`, RaidMap.MAPS' index). Saved once their game has sent what they
## came out with.
func extracted(peer: int, at := "", map := -1) -> void:
	var record: Dictionary = by_peer.get(peer, {})
	if record.is_empty() or record["raid"]["state"] != IN_RAID:
		return
	record["extracted"] = true
	record["at"] = at
	record["map"] = map
	if record["final"] != null:
		raid_over(peer, "extracted")


## What their game says they came out with (extracting), or what it says is left in the secure pocket (dying or
## leaving, 0.39.33). More of anything than the server counted them carrying is a strike.
func final_kit(peer: int, loadout: Variant, carried: Dictionary) -> bool:
	var record: Dictionary = by_peer.get(peer, {})
	if record.is_empty() or record["raid"]["state"] != IN_RAID:
		return true
	if not OnlineProfile.loadout_ok(loadout):
		return false
	# (a death or leave may have been settled by the server before this arrived: check against what it counted then)
	var allowed: Dictionary = record["carried"] if record.get("carried") is Dictionary else carried
	var extra := OnlineProfile.more_than(loadout, allowed)
	if not extra.is_empty():
		net._caught(peer, "item", "came out with more than they carry: %s" % extra)
	record["final"] = loadout
	if record["extracted"]:
		raid_over(peer, "extracted")
	elif record["ending"] != "":
		_settle(peer, record, record["ending"])
	return true


## Their raid is over: "extracted", "killed" or "left". Saved, and their game gets the profile as the server has it.
## Dying or leaving waits DEATH_GRACE for the game's last word on the secure pocket, so what they had in it at the
## end comes home rather than what they came in with.
func raid_over(peer: int, result: String) -> void:
	var record: Dictionary = by_peer.get(peer, {})
	if record.is_empty() or record["raid"]["state"] != IN_RAID:
		return
	if result == "extracted":
		_settle(peer, record, "extracted" if record["final"] is Dictionary else "left")
		return
	var ending := "killed" if result == "killed" else "left"
	if record["final"] is Dictionary:
		_settle(peer, record, ending)
	elif record["ending"] == "":
		record["ending"] = ending
		record["until"] = net._now() + DEATH_GRACE
		record["carried"] = net._carried.get(peer, {}).duplicate()
	# (already waiting: keep waiting for the game's last word; sign_out settles it at once)


## Their raid was lost while they were away from it (Net.lose_raid): settled now, with the secure pocket as it was in
## `loadout`, the last their game said ({} = as they came in).
func lost_away(peer: int, how: String, loadout: Dictionary) -> void:
	if not in_raid(peer):
		return
	if not loadout.is_empty():
		by_peer[peer]["final"] = loadout
	_settle(peer, by_peer[peer], how)


## What a game coming back to its raid needs to know of it: the kit they came in with, their kills and places so far.
func raid_notes(peer: int) -> Dictionary:
	var record: Dictionary = by_peer.get(peer, {})
	return {"kit": record.get("kit", {}), "kills": record.get("kills", []), "marks": record.get("marks", [])}


## Settles a finished raid on the server's copy: extracting keeps what came out; dying or leaving keeps the secure
## pocket as it was at the end (or, with no last word, the one they came in with).
func _settle(peer: int, record: Dictionary, result: String) -> void:
	if record["raid"]["state"] != IN_RAID:
		return
	var value := 0
	if result == "extracted" and record["final"] is Dictionary:
		record["profile"]["loadout"] = record["final"]
		value = maxi(OnlineProfile.worth(record["final"]) - OnlineProfile.worth(record["kit"]), 0)
		OnlineProfile.raid_quests(record["profile"], record["kills"], value, record.get("marks", []), str(record.get("at", "")), int(record.get("day", -1)), int(record.get("map", -1)))
	else:
		if record["final"] is Dictionary:
			record["profile"]["loadout"] = OnlineProfile.death_loadout(record["final"])
		OnlineProfile.raid_lost(record["profile"])
		result = "killed" if result == "killed" else "left"
	_finish(record, result, value)
	if net._peer_open(peer):
		net._profile_sync.rpc_id(peer, record["profile"])


## A death or leave whose last word never came: settle it with the secure pocket they came in with.
func tick(now: float) -> void:
	for peer: int in by_peer.keys():
		var record: Dictionary = by_peer[peer]
		if record["ending"] != "" and now >= float(record["until"]):
			_settle(peer, record, record["ending"])


func _finish(record: Dictionary, result: String, value: int) -> void:
	record["pass_xp_due"] = int(record.get("pass_xp_due", 0)) + WalletRules.raid_xp(result, record.get("kills", []))
	_flush_pass_xp(record)
	var stats: Dictionary = record["profile"]["stats"]
	stats["raids"] = int(stats.get("raids", 0)) + 1
	if result == "extracted":
		stats["extracts"] = int(stats.get("extracts", 0)) + 1
		stats["earned"] = int(stats.get("earned", 0)) + value
	elif result != "crash":
		stats["deaths"] = int(stats.get("deaths", 0)) + 1
	record["results"].append({"raid_id": record["raid"]["id"], "result": result, "loot_value": value})
	record["raid"] = {"state": IDLE, "id": null, "snapshot": null}
	record["kit"] = {}
	record["final"] = null
	record["ending"] = ""
	record["until"] = 0.0
	record["carried"] = null
	record["kills"] = []
	record["marks"] = []
	record["at"] = ""
	_persist(record)


## Writes the record to the API, one write at a time; changes made meanwhile go in the next one. The server's copy
## wins a revision clash (it is the only writer for a signed-in account). A failing API is retried a few times.
func _persist(record: Dictionary) -> void:
	if record["busy"]:
		record["dirty"] = true
		return
	record["busy"] = true
	var tries := 0
	while true:
		record["dirty"] = false
		var body := {"account_id": record["account_id"], "revision": record["revision"], "profile": record["profile"],
			"raid": record["raid"], "display_name": record["display_name"]}
		var sent_result := false
		if not record["results"].is_empty():
			body["result"] = record["results"][0]
			sent_result = true
		var reply: Dictionary = await api.request("save", body)
		if reply.has("revision") and not reply.has("error"):
			record["revision"] = int(reply["revision"])
			if sent_result:
				record["results"].pop_front()
			tries = 0
		elif reply.get("error") == "conflict":
			record["revision"] = int(reply.get("revision", record["revision"]))
			record["dirty"] = true
		elif reply.get("error") == "not_owner":
			_lost_to_other(record)
			break
		else:
			tries += 1
			net._log("saving %s's stash failed (%s), try %d" % [record["username"], reply.get("error", "?"), tries])
			if tries >= 5:
				break
			await net.get_tree().create_timer(2.0 * tries).timeout
			record["dirty"] = true
		if not record["dirty"] and record["results"].is_empty():
			break
	record["busy"] = false


# --- The wallet (0.40.0, WalletRules) -------------------------------------------------------------------------------
## Tokens, gems, owned cosmetics and the battle pass live in the Stash API's wallet, apart from the PvP stash. The
## server loads it as they sign in and makes every change: one at a time per account, each with its own ref, so a
## retried call never counts twice. Players only ask (Net.account with these actions); answers come back as
## Net._account_result(action, ok, {"wallet": ...}).

## Loads their wallet and sends it to their game.
func _load_wallet(peer: int) -> void:
	var record: Dictionary = by_peer.get(peer, {})
	if record.is_empty():
		return
	var reply: Dictionary = await api.request("wallet", {"account_id": record["account_id"]})
	if reply.has("error") or by_peer.get(peer) != record:
		return
	record["wallet"] = WalletRules.clean(reply.get("wallet"))
	record["selling"] = reply["selling"] if reply.get("selling") is Array else []
	record["wallet_ready"] = true
	net.recheck_look(peer)   # (shop skins they own can be worn now)
	_send_wallet(record, "wallet")
	_flush_pass_xp(record)


func _tester(record: Dictionary) -> bool:
	return test_wallet.has(str(record["username"]).to_lower())


## Sends their game the wallet, as the answer to `action` (with `extra` in it).
func _send_wallet(record: Dictionary, action: String, extra := {}) -> void:
	var peer: int = by_account.get(record["account_id"], 0)
	if peer != 0 and by_peer.get(peer) == record:
		# (`buyer`: a purchase with real money is for this account only, GemStore; `selling`: the stores it can order from)
		var data := {"wallet": record["wallet"], "test": _tester(record), "buyer": record["account_id"],
			"selling": record.get("selling", [])}
		data.merge(extra)
		_answer(peer, action, data)


## A wallet action from their game: "wallet" (send it again), "pass_buy" (the paid pass, for gems), "pass_claim"
## (every reached tier not yet claimed, both tracks), "shop_buy" {id}, "stash_gems" (the next PvP stash upgrade, for
## gems) and "test_gems" (test accounts only).
func _wallet_action(peer: int, action: String, fields: Dictionary) -> void:
	var record: Dictionary = by_peer.get(peer, {})
	if record.is_empty():
		return
	if action == "wallet":
		if record["wallet_ready"]:
			_send_wallet(record, action)
		else:
			_load_wallet(peer)
		return
	if not record["wallet_ready"] or record["wallet_busy"]:
		_answer(peer, action, {"error": "busy"})
		return
	if record["raid"]["state"] == IN_RAID:
		_answer(peer, action, {"error": "in_raid"})
		return
	var wallet: Dictionary = record["wallet"]
	var bp: Dictionary = wallet["pass"].duplicate(true)
	var change := {"tokens": 0, "gems": 0, "own": [], "pass": null, "detail": {}}
	var money := 0
	var rows := 0
	match action:
		"pass_buy":
			if bp["paid"]:
				_answer(peer, action, {"error": "owned"})
				return
			change["gems"] = -WalletRules.PASS_GEMS
			bp["paid"] = true
			change["pass"] = bp
			change["detail"] = {"season": bp["season"]}
		"pass_claim":
			var got: Array = []
			for tier in range(1, WalletRules.tier_of(int(bp["xp"])) + 1):
				for track: String in ["free", "paid"]:
					if WalletRules.claim_problem(bp, track, tier, int(wallet["owed"])) != "":
						continue
					var reward := WalletRules.reward(track, tier)
					change["tokens"] += int(reward.get("tokens", 0))
					change["gems"] += int(reward.get("gems", 0))
					money += int(reward.get("money", 0))
					if reward.has("own") and not change["own"].has(reward["own"]):
						change["own"].append(reward["own"])
					(bp["free"] if track == "free" else bp["paid_got"]).append(tier)
					got.append([track, tier])
			if got.is_empty():
				_answer(peer, action, {"error": "nothing"})
				return
			change["pass"] = bp
			change["detail"] = {"tiers": got.size(), "money": money}
		"shop_buy":
			var id := str(fields.get("id", "")).left(64)
			var item: Dictionary = WalletRules.SHOP.get(id, {})
			if item.is_empty():
				_answer(peer, action, {"error": "bad_item"})
				return
			if wallet["owned"].has(id):
				_answer(peer, action, {"error": "owned"})
				return
			var price := WalletRules.price_of(id)
			change["tokens"] = -int(price.get("tokens", 0))
			change["gems"] = -int(price.get("gems", 0))
			change["own"] = [id]
		"stash_gems":
			var now_rows := int(record["profile"]["stash_size"][1])
			var price := WalletRules.stash_gems(now_rows)
			if price <= 0:
				_answer(peer, action, {"error": "max"})
				return
			for r: int in OnlineProfile.STASH_ROWS:
				if r > now_rows:
					rows = r
					break
			change["gems"] = -price
			change["detail"] = {"rows": rows}
		"test_gems":
			if not _tester(record):
				_answer(peer, action, {"error": "not_tester"})
				return
			change["gems"] = WalletRules.TEST_GEMS
			change["tokens"] = WalletRules.TEST_TOKENS
	if int(wallet["tokens"]) + int(change["tokens"]) < 0 or int(wallet["gems"]) + int(change["gems"]) < 0:
		_answer(peer, action, {"error": "not_enough"})
		return
	var reply := await _wallet_apply(record, action, change)
	if reply.has("error"):
		_send_wallet(record, action, {"error": reply["error"]})
		return
	if (money > 0 or rows > 0) and by_peer.get(peer) == record:
		if money > 0:
			record["profile"]["money"] = int(record["profile"]["money"]) + money
		if rows > 0:
			record["profile"]["stash_size"] = [OnlineProfile.STASH_WIDTH, maxi(rows, int(record["profile"]["stash_size"][1]))]
		_persist(record)
		if net._peer_open(peer):
			net._profile_sync.rpc_id(peer, record["profile"])
	net._log("%s: %s (tokens %+d, gems %+d)" % [record["username"], action, int(change["tokens"]), int(change["gems"])])
	if not change["own"].is_empty():
		net.recheck_look(peer)   # (a skin they now own can be worn)
	_send_wallet(record, action, {"money": money})
	_flush_pass_xp(record)


## A gem pack on Steam: the Stash API opens the order, and Steam asks the player whose game sent the `ticket`. Their game
## sends the order's number as a "gems_buy" once they've agreed (SteamStore).
func _gems_start(peer: int, fields: Dictionary) -> void:
	var record: Dictionary = by_peer.get(peer, {})
	if record.is_empty():
		return
	var reply: Dictionary = await api.request("purchase_start", {"account_id": record["account_id"],
		"store": str(fields.get("store", "")).left(16), "product": str(fields.get("product", "")).left(32),
		"ticket": str(fields.get("ticket", "")).left(4096)})
	if by_peer.get(peer) == record:
		_answer(peer, "gems_start", {"error": reply["error"]} if reply.has("error") else {"order": str(reply.get("order", ""))})


## Gems bought in a store: `store` and its `proof` go to the Stash API, which asks the store and adds the gems once
## (server/src/purchases.js). Also during a raid: they've paid, and the store waits for the answer.
func _gems_buy(peer: int, fields: Dictionary) -> void:
	var record: Dictionary = by_peer.get(peer, {})
	if record.is_empty():
		return
	if not record["wallet_ready"] or record["wallet_busy"]:
		_answer(peer, "gems_buy", {"error": "busy"})
		return
	record["wallet_busy"] = true
	var reply: Dictionary = await api.request("purchase", {"account_id": record["account_id"],
		"store": str(fields.get("store", "")).left(16), "proof": str(fields.get("proof", "")).left(20000)})
	record["wallet_busy"] = false
	_keep_wallet(record, reply)
	if reply.has("error"):
		net._log("%s: gem purchase refused (%s)" % [record["username"], reply["error"]])
		_send_wallet(record, "gems_buy", {"error": reply["error"]})
		return
	var gems := int(reply.get("gems", 0))
	net._log("%s: bought %d gems" % [record["username"], gems])
	_send_wallet(record, "gems_buy", {"gems": gems, "owed_paid": int(reply.get("owed_paid", 0))})
	_flush_pass_xp(record)


## One change through the Stash API: {tokens, gems, own, pass, detail}. Retried with the same ref when the API can't
## be reached, so it counts once. Keeps the record's wallet as the API answered.
func _wallet_apply(record: Dictionary, reason: String, change: Dictionary) -> Dictionary:
	record["wallet_busy"] = true
	_wallet_n += 1
	var ref := "%s:%d:%d" % [record["account_id"], int(Time.get_unix_time_from_system() * 1000.0), _wallet_n]
	var body := {"account_id": record["account_id"], "ref": ref, "reason": reason, "tokens": int(change["tokens"]),
		"gems": int(change["gems"]), "own": change["own"], "pass": change["pass"], "detail": change["detail"]}
	var reply: Dictionary = {}
	for attempt in 3:
		reply = await api.request("wallet_apply", body)
		if reply.get("error") != "unavailable":
			break
		await net.get_tree().create_timer(1.0 + attempt).timeout
	_keep_wallet(record, reply)
	record["wallet_busy"] = false
	if reply.has("error"):
		net._log("%s: wallet %s refused (%s)" % [record["username"], reason, reply["error"]])
	return reply


## The wallet in the API's `reply`, if there is one. A refund found or paid off since locks or unlocks what they wear.
func _keep_wallet(record: Dictionary, reply: Dictionary) -> void:
	if not reply.get("wallet") is Dictionary:
		return
	var locked: Array = record["wallet"]["locked"]
	record["wallet"] = WalletRules.clean(reply["wallet"])
	var peer: int = by_account.get(record["account_id"], 0)
	if locked != record["wallet"]["locked"] and by_peer.get(peer) == record:
		net.recheck_look(peer)


## Pass XP their finished raids earned, added once their wallet is loaded and free.
func _flush_pass_xp(record: Dictionary) -> void:
	var due := int(record.get("pass_xp_due", 0))
	if due <= 0 or not record.get("wallet_ready", false) or record.get("wallet_busy", false):
		return
	record["pass_xp_due"] = 0
	var bp: Dictionary = record["wallet"]["pass"].duplicate(true)
	bp["xp"] = int(bp["xp"]) + due
	var reply := await _wallet_apply(record, "raid_xp", {"tokens": 0, "gems": 0, "own": [], "pass": bp, "detail": {"xp": due}})
	if reply.has("error"):
		record["pass_xp_due"] = int(record["pass_xp_due"]) + due
		return
	_send_wallet(record, "wallet", {"xp_gained": due})
	_flush_pass_xp(record)
