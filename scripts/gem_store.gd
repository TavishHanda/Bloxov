class_name GemStore
extends Node
## Buying gems with real money (docs/context/WALLET.md): what every store has in common. PhoneStore (App Store, Google
## Play) and SteamStore are the stores; a game has one at most, on the root, because a store can hand over a purchase at
## any time, also one the game was closed on.
##
## A purchase is the store's proof. It goes to our server, which checks it with the store and adds the gems
## (server/src/purchases.js). It is kept and sent again until the server has dealt with it, and waits if another account
## than the one it was bought for is signed in.

## Seconds before asking the server again about a purchase it couldn't check.
const RETRY := 30.0
const ANSWER_WAIT := 40.0
## What these answers mean for a purchase: the store is told it's dealt with, or it's kept for another account.
const SETTLED := ["bad_purchase", "refunded", "not_paid"]
const KEEP := ["other_account"]

## The packs with the store's own prices are here (or changed), or went on or off sale.
signal packs_changed
## A buy ended: `gems` added, or `error` says why not ("" = fine, "cancelled" = they closed the store's sheet).
signal finished(gems: int, error: String)

static var instance: GemStore

## Product id -> the price as this player's store writes it.
var prices := {}
var _buyer := ""
## Purchases the server hasn't taken yet: proof -> Callable that finishes it at the store.
var _waiting := {}
var _sent := ""
var _sent_for := 0.0
var _retry_in := 0.0
## Purchases of another account in this game: asked about again when the account changes.
var _others := {}


## "gems_1100" for a pack of WalletRules.GEM_PACKS (the same id in every store and in server/src/purchases.js).
static func product_id(gems: int) -> String:
	return "gems_%d" % gems


static func _products() -> PackedStringArray:
	var ids := PackedStringArray()
	for pack: Array in WalletRules.GEM_PACKS:
		ids.append(product_id(int(pack[0])))
	return ids


func _ready() -> void:
	Network.main.account_result.connect(_on_account)


func _process(delta: float) -> void:
	if _sent != "":
		_sent_for += delta
		if _sent_for > ANSWER_WAIT or not Network.main.signed_in():
			_sent = ""
			_retry_in = RETRY
			finished.emit(0, "waiting")
	elif not _waiting.is_empty() and Network.main.signed_in() and _buyer != "":
		_retry_in -= delta
		if _retry_in <= 0.0:
			_send(_waiting.keys()[0])


# --- Each store's own part ------------------------------------------------------------------------------------------

## The store's name for the server.
func _store_id() -> String:
	return ""


## Gems are sold here at all (else GET GEMS says they aren't on sale yet).
func on_sale() -> bool:
	return true


## Opens the store's own sheet for a pack. `finished` says how it went.
func buy(_product: String) -> void:
	pass


## Purchases the store still holds: paid for, but never finished here.
func _look_again() -> void:
	pass


# --- From the store to our server -----------------------------------------------------------------------------------

## The packs can be bought: signed in, and the store has answered with its prices.
func ready_to_buy() -> bool:
	return on_sale() and _buyer != "" and Network.main.signed_in() and not prices.is_empty()


## The server's answers: who's signed in (it sends the account's id with the wallet), and what came of a purchase.
func _on_account(action: String, ok: bool, data: Dictionary) -> void:
	if data.get("buyer") is String and data["buyer"] != _buyer:
		_buyer = data["buyer"]
		_waiting.merge(_others)
		_others = {}
		_retry_in = 0.0
		_look_again()
	if action in ["sign_out", "signed_out", "delete"]:
		_buyer = ""
	if action != "gems_buy" or _sent == "":
		return
	var proof := _sent
	var error := str(data.get("error", "")) if not ok or data.has("error") else ""
	_sent = ""
	if error == "" or error in SETTLED:
		var finish: Callable = _waiting[proof]
		_waiting.erase(proof)
		finish.call()
	elif error in KEEP:
		_others[proof] = _waiting[proof]
		_waiting.erase(proof)
	else:
		_retry_in = RETRY
		error = "waiting"   # (paid, and asked again until the server has it)
	finished.emit(int(data.get("gems", 0)), error)


func _send(proof: String) -> void:
	_sent = proof
	_sent_for = 0.0
	Network.main.account("gems_buy", {"store": _store_id(), "proof": proof})


func _take(proof: String, finish: Callable) -> void:
	if proof == "" or _waiting.has(proof) or _others.has(proof):
		return
	_waiting[proof] = finish
	_retry_in = 0.0
