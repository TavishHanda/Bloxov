class_name FakeStash
extends StashClient
## The Stash API in memory, for the smoke test (plan §12.2): the same calls and answers as server/src/api.js, without
## Postgres. Passwords are kept as given (test data only); everything goes through JSON both ways, like the real one.
## `down` makes every call fail, as when the database is unreachable.

var down := false
var accounts := {}   # lower-case username -> {id, username, password, recovery, display_name, banned, deleted, fails}
var profiles := {}   # id -> {data, revision, raid}
var sessions := {}   # token -> id
var results: Array = []
var saves := 0
var _next := 0
## Several servers (0.41.83): which server's run has each account, and every server's last beat (boot -> {seat, status,
## drain}). `share` makes this one the same database as another FakeStash.
var live_on := {}
var servers := {}
var steam_ids := {}   # Steam ID -> account id (0.39.43). A test ticket is hex; its last 4 digits make the Steam ID.


func request(action: String, body: Dictionary) -> Dictionary:
	if down:
		return {"error": "unavailable"}
	if server != "":
		body["server"] = server
	body = JSON.parse_string(JSON.stringify(body))
	var reply: Dictionary = call("_" + action, body)
	return JSON.parse_string(JSON.stringify(reply))


func share(with: FakeStash) -> void:
	for key: String in ["accounts", "profiles", "sessions", "results", "steam_ids", "live_on", "servers", "wallets", "wallet_refs"]:
		set(key, with.get(key))
	_next = with._next + 1000


## The seat of the other live server that has this account (0 = none): else it's now the asking server's.
func _claim(id: String) -> int:
	if server == "":
		return 0
	var owner: String = live_on.get(id, "")
	if owner != "" and owner != server and servers.has(owner):
		return int(servers[owner]["seat"])
	live_on[id] = server
	return 0


func _release(body: Dictionary) -> Dictionary:
	if live_on.get(body.get("account_id")) == server:
		live_on.erase(body["account_id"])
	return {"ok": true}


func _beat(body: Dictionary) -> Dictionary:
	servers[server] = {"seat": body["seat"], "boot": server, "status": body["status"], "drain": servers.get(server, {}).get("drain", false)}
	return {"drain": servers[server]["drain"], "servers": servers.values()}


func _signup(body: Dictionary) -> Dictionary:
	var username := str(body.get("username", ""))
	if not RegEx.create_from_string("^[A-Za-z0-9_.-]{3,20}$").search(username):
		return {"error": "bad_username"}
	if str(body.get("password", "")).length() < 10:
		return {"error": "weak_password"}
	if accounts.has(username.to_lower()):
		return {"error": "username_taken"}
	_next += 1
	var id := "acct-%d" % _next
	var code := "CODE-%04d-TEST" % _next
	accounts[username.to_lower()] = {"id": id, "username": username, "password": body["password"], "recovery": code,
		"display_name": str(body.get("display_name", "")), "banned": "", "deleted": false, "fails": 0}
	profiles[id] = {"data": body["profile"], "revision": 1, "raid": {"state": "idle", "id": null, "snapshot": null}}
	var out := _signed_in(accounts[username.to_lower()])
	out["recovery_code"] = code
	return out


func _signed_in(account: Dictionary) -> Dictionary:
	for token: String in sessions.keys():
		if sessions[token] == account["id"]:
			sessions.erase(token)
	_next += 1
	var token := "token-%d-xxxxxxxxxxxxxxxxxxxx" % _next
	sessions[token] = account["id"]
	var seat := _claim(account["id"])
	if seat != 0:
		return {"elsewhere": seat, "token": token, "username": account["username"]}
	var profile: Dictionary = profiles[account["id"]]
	return {"account_id": account["id"], "username": account["username"], "display_name": account["display_name"],
		"token": token, "profile": profile["data"], "revision": profile["revision"], "raid": profile["raid"],
		"steam_linked": steam_ids.values().has(account["id"]), "spectator": account.get("spectator", false)}


func _login(body: Dictionary) -> Dictionary:
	var account: Dictionary = accounts.get(str(body.get("username", "")).to_lower(), {})
	if account.is_empty() or account["password"] != body.get("password"):
		return {"error": "bad_login"}
	if account["deleted"]:
		if body.get("cancel_delete") != true:
			return {"error": "deleted", "delete_on": "2099-01-01T00:00:00Z"}
		account["deleted"] = false
	if account["banned"] != "":
		return {"error": "banned", "until": account["banned"], "reason": "test"}
	return _signed_in(account)


func _resume(body: Dictionary) -> Dictionary:
	var id: String = sessions.get(str(body.get("token", "")), "")
	for account: Dictionary in accounts.values():
		if account["id"] == id and not account["deleted"]:
			var token := str(body["token"])
			var out := _signed_in(account)
			sessions.erase(out["token"])
			sessions[token] = id
			out["token"] = token
			return out
	return {"error": "bad_session"}


func _logout(body: Dictionary) -> Dictionary:
	for token: String in sessions.keys():
		if sessions[token] == body.get("account_id"):
			sessions.erase(token)
	return {"ok": true}


func _recover(body: Dictionary) -> Dictionary:
	var account: Dictionary = accounts.get(str(body.get("username", "")).to_lower(), {})
	if account.is_empty() or account["recovery"] != str(body.get("recovery_code", "")).to_upper():
		return {"error": "bad_recovery"}
	account["password"] = body["new_password"]
	account["recovery"] = "CODE-NEW-%d" % _next
	var out := _signed_in(account)
	out["recovery_code"] = account["recovery"]
	return out


func _rename(body: Dictionary) -> Dictionary:
	var username := str(body.get("username", ""))
	if not RegEx.create_from_string("^[A-Za-z0-9_.-]{3,20}$").search(username):
		return {"error": "bad_username"}
	for key: String in accounts.keys():
		var account: Dictionary = accounts[key]
		if account["id"] != body.get("account_id"):
			continue
		if account["password"] != body.get("password"):
			return {"error": "bad_password"}
		if account["username"] == username:
			return {"error": "same_username"}
		if account.get("renamed", false):
			return {"error": "rename_wait", "next_change": "2099-01-01T00:00:00Z"}
		if accounts.has(username.to_lower()) and username.to_lower() != key:
			return {"error": "username_taken"}
		accounts.erase(key)
		account["username"] = username
		account["renamed"] = true
		accounts[username.to_lower()] = account
		return {"username": username, "next_change": "2099-01-01T00:00:00Z"}
	return {"error": "no_account"}


func _save(body: Dictionary) -> Dictionary:
	var profile: Dictionary = profiles.get(body.get("account_id"), {})
	if profile.is_empty():
		return {"error": "no_account"}
	if _claim(body["account_id"]) != 0:
		return {"error": "not_owner"}
	if int(profile["revision"]) != int(body.get("revision", -1)):
		return {"error": "conflict", "revision": profile["revision"]}
	saves += 1
	profile["data"] = body["profile"]
	profile["revision"] = int(profile["revision"]) + 1
	if body.get("raid") is Dictionary:
		profile["raid"] = {"state": body["raid"].get("state", "idle"), "id": body["raid"].get("id"),
			"snapshot": body["raid"].get("snapshot")}
	if body.get("result") is Dictionary:
		results.append(body["result"])
	return {"revision": profile["revision"]}


func _delete(body: Dictionary) -> Dictionary:
	for account: Dictionary in accounts.values():
		if account["id"] == body.get("account_id"):
			account["deleted"] = true
	_logout(body)
	return {"delete_on": "2099-01-01T00:00:00Z"}


func _export(body: Dictionary) -> Dictionary:
	for account: Dictionary in accounts.values():
		if account["id"] == body.get("account_id"):
			return {"format": "bloxov-pvp-data", "account": {"username": account["username"]},
				"profile": {"data": profiles[account["id"]]["data"]}, "raid_results": results}
	return {"error": "no_account"}


func _ban(body: Dictionary) -> Dictionary:
	for account: Dictionary in accounts.values():
		if account["id"] == body.get("account_id"):
			account["banned"] = "2099-01-01T00:00:00Z"
	_logout(body)
	return {"until": "2099-01-01T00:00:00Z", "permanent": false}


## Steam's check, faked: hex tickets pass ("ff..." ones are refused) and stand for Steam ID 7656119800000 + last 4.
func _steam_id(ticket: Variant) -> String:
	var text := str(ticket)
	if text.length() < 20 or not text.is_valid_hex_number() or text.begins_with("ff"):
		return ""
	return "7656119800000" + text.right(4)


func _account_by_id(id: String) -> Dictionary:
	for account: Dictionary in accounts.values():
		if account["id"] == id:
			return account
	return {}


func _steam_login(body: Dictionary) -> Dictionary:
	var steam_id := _steam_id(body.get("ticket"))
	if steam_id == "":
		return {"error": "bad_steam"}
	var account := _account_by_id(steam_ids.get(steam_id, ""))
	if account.is_empty():
		return {"error": "steam_not_linked"}
	if account["banned"] != "":
		return {"error": "banned", "until": account["banned"], "reason": "test"}
	return _signed_in(account)


func _steam_signup(body: Dictionary) -> Dictionary:
	var steam_id := _steam_id(body.get("ticket"))
	if steam_id == "":
		return {"error": "bad_steam"}
	if steam_ids.has(steam_id):
		return {"error": "steam_taken"}
	body["password"] = "steam-%d-unknown" % randi()
	var made := _signup(body)
	if not made.has("error"):
		steam_ids[steam_id] = made["account_id"]
		made["steam_linked"] = true
	return made


func _steam_link(body: Dictionary) -> Dictionary:
	var steam_id := _steam_id(body.get("ticket"))
	if steam_id == "":
		return {"error": "bad_steam"}
	if steam_ids.has(steam_id) and steam_ids[steam_id] != body.get("account_id"):
		return {"error": "steam_taken"}
	for key: String in steam_ids.keys():
		if steam_ids[key] == body.get("account_id"):
			steam_ids.erase(key)
	steam_ids[steam_id] = body.get("account_id")
	return {"steam_linked": true}


func _steam_unlink(body: Dictionary) -> Dictionary:
	for key: String in steam_ids.keys():
		if steam_ids[key] == body.get("account_id"):
			steam_ids.erase(key)
	return {"steam_linked": false}


## The wallet (0.40.0), as server/src/api.js keeps it: account id -> {tokens, gems, owned, pass}; refs seen once.
var wallets := {}
var wallet_refs := {}


func _wallet_of(id: String) -> Dictionary:
	if not wallets.has(id):
		wallets[id] = {"tokens": 0, "gems": 0, "owned": [], "pass": {}, "owed": 0}
	return wallets[id]


## A wallet as the API sends it: what a debt locks is the newest things bought with gems, as few as cover it.
func _wallet_out(wallet: Dictionary) -> Dictionary:
	var out := wallet.duplicate(true)
	var bought: Array = out.get("gem_buys", [])
	out.erase("gem_buys")
	out["locked"] = []
	var left := int(wallet["owed"])
	for i in range(bought.size() - 1, -1, -1):
		if left <= 0:
			break
		out["locked"].append(bought[i][0])
		left -= int(bought[i][1])
	return out


## A store refunded `gems` of this account's: what's left is taken, the rest is owed.
func refund(id: String, gems: int) -> void:
	var wallet := _wallet_of(id)
	var taken := mini(int(wallet["gems"]), gems)
	wallet["gems"] = int(wallet["gems"]) - taken
	wallet["owed"] = int(wallet["owed"]) + gems - taken


## Adds gems, paying off what's owed first. Answers how many paid that off.
func _add_gems(wallet: Dictionary, gems: int) -> int:
	var paid := mini(int(wallet["owed"]), maxi(gems, 0))
	wallet["owed"] = int(wallet["owed"]) - paid
	wallet["gems"] = int(wallet["gems"]) + gems - paid
	return paid


func _wallet(body: Dictionary) -> Dictionary:
	return {"wallet": _wallet_out(_wallet_of(str(body.get("account_id", "")))), "selling": selling.duplicate()}


## Stores orders can be opened in (["steam"]), and the orders: number -> gems. Paid = the player has agreed.
var selling: Array = []
var orders := {}
var paid_orders: Array = []


func _purchase_start(body: Dictionary) -> Dictionary:
	if not selling.has(body.get("store")):
		return {"error": "store_off"}
	if _steam_id(body.get("ticket")) == "":
		return {"error": "bad_steam"}
	var order := str(4503599627370000 + orders.size())
	orders[order] = int(str(body.get("product", "")).trim_prefix("gems_"))
	return {"order": order}


## A purchase in a store (server/src/purchases.js). A test proof is "<gems>:<anything>"; "bad" is one the store denies.
func _purchase(body: Dictionary) -> Dictionary:
	var proof := str(body.get("proof", ""))
	if body.get("store") == "steam":
		if not orders.has(proof) or not paid_orders.has(proof):
			return {"error": "bad_purchase"}
		proof = "%d:%s" % [orders[proof], proof]
	elif not body.get("store") in ["apple", "google"]:
		return {"error": "store_off"}
	if not proof.contains(":"):
		return {"error": "bad_purchase"}
	var wallet := _wallet_of(str(body.get("account_id", "")))
	var repeat := wallet_refs.has("buy:" + proof)
	var gems := 0 if repeat else int(proof.get_slice(":", 0))
	wallet_refs["buy:" + proof] = true
	var paid := _add_gems(wallet, gems)
	return {"wallet": _wallet_out(wallet), "gems": gems - paid, "owed_paid": paid, "repeat": repeat}


func _wallet_apply(body: Dictionary) -> Dictionary:
	var wallet := _wallet_of(str(body.get("account_id", "")))
	var ref := str(body.get("ref", ""))
	if ref == "":
		return {"error": "bad_wallet"}
	if wallet_refs.has(ref):
		return {"wallet": _wallet_out(wallet), "repeat": true}
	var tokens := int(wallet["tokens"]) + int(body.get("tokens", 0))
	var gems := int(wallet["gems"]) + int(body.get("gems", 0))
	if tokens < 0 or gems < 0:
		return {"error": "not_enough", "wallet": _wallet_out(wallet)}
	wallet_refs[ref] = true
	wallet["tokens"] = tokens
	_add_gems(wallet, int(body.get("gems", 0)))
	if body.get("reason") == "shop_buy" and int(body.get("gems", 0)) < 0:
		wallet.get_or_add("gem_buys", []).append([body["own"][0], -int(body["gems"])])
	for id: Variant in body.get("own", []):
		if not wallet["owned"].has(id):
			wallet["owned"].append(id)
	if body.get("pass") is Dictionary:
		wallet["pass"] = body["pass"]
	return {"wallet": _wallet_out(wallet)}
