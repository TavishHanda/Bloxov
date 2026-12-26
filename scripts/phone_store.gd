class_name PhoneStore
extends Node
## Buying gems in the phone apps, through the App Store or Google Play (docs/context/WALLET.md, "Phone purchases").
## Lives on the root from the start: a store can hand over a purchase at any time, also one the game was closed on.
##
## A purchase is the store's proof (Apple's signed transaction, Google's purchase token). It goes to our server, which
## checks it with the store and adds the gems; only then is it finished, so it comes back until the server has it. It
## carries the account it was bought for, and waits if another account is signed in.
##
## The stores' plugins are put in by tools/build_phone.sh (aab, ios) only, so nothing here may name their classes.

## Off until both stores have the products and the server its settings (server/src/purchases.js).
const ON := false
## Seconds before asking the server again about a purchase it couldn't check.
const RETRY := 30.0
const ANSWER_WAIT := 40.0
## What these answers mean for a purchase: the store is told it's dealt with, or it's kept for another account.
const SETTLED := ["bad_purchase", "refunded"]
const KEEP := ["other_account"]

## The packs with the store's own prices are here (or changed).
signal packs_changed
## A buy ended: `gems` added, or `error` says why not ("" = fine, "cancelled" = they closed the store's sheet).
signal finished(gems: int, error: String)

static var instance: PhoneStore

## Product id -> the price as this player's store writes it, in their money.
var prices := {}
var _android: Object
var _apple: Object
var _buyer := ""
## Purchases the server hasn't taken yet: proof -> Callable that finishes it at the store.
var _waiting := {}
var _sent := ""
var _sent_for := 0.0
var _retry_in := 0.0
## Purchases of another account on this phone: asked about again when the account changes.
var _others := {}


## Sets it up in a store build of the phone app (GameSettings.load_settings, through PhoneApp.start).
static func start(tree: SceneTree) -> void:
	if not ON or instance != null:
		return
	var store := PhoneStore.new()
	if Engine.has_singleton("GodotGooglePlayBilling"):
		store._start_android(Engine.get_singleton("GodotGooglePlayBilling"))
	elif ClassDB.class_exists("BloxovStoreKit"):
		store._start_apple(ClassDB.instantiate("BloxovStoreKit"))
	else:
		store.free()
		return
	store.name = "PhoneStore"
	instance = store
	tree.root.add_child.call_deferred(store)


## "gems_1100" for a pack of WalletRules.GEM_PACKS (the same id in both stores and in server/src/purchases.js).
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
	if _apple != null:
		_hear_apple()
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


## The packs can be bought: signed in, and the store has answered with its prices.
func ready_to_buy() -> bool:
	return _buyer != "" and Network.main.signed_in() and not prices.is_empty()


## Opens the store's own sheet for a pack. `finished` says how it went.
func buy(product: String) -> void:
	if not ready_to_buy() or not prices.has(product):
		finished.emit(0, "unavailable")
	elif _android != null:
		_android.setObfuscatedAccountId(_buyer)
		var reply: Dictionary = _android.purchase(product, "", "", false)
		if int(reply.get("response_code", 0)) != 0:
			finished.emit(0, "unavailable")
	else:
		_ask_apple({"do": "buy", "product": product, "account": _buyer})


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
	Network.main.account("gems_buy", {"store": "google" if _android != null else "apple", "proof": proof})


func _take(proof: String, finish: Callable) -> void:
	if proof == "" or _waiting.has(proof) or _others.has(proof):
		return
	_waiting[proof] = finish
	_retry_in = 0.0


## Purchases the store still holds: paid for, but never finished here.
func _look_again() -> void:
	if _android != null and _android.isReady():
		_android.queryPurchases("inapp", false)
	elif _apple != null:
		_ask_apple({"do": "again"})


# --- Google Play (github.com/godot-sdk-integrations/godot-google-play-billing) ---------------------------------------

func _start_android(plugin: Object) -> void:
	_android = plugin
	_android.initPlugin()
	_android.connect("connected", func() -> void:
		_android.queryProductDetails(_products(), "inapp")
		_look_again())
	_android.connect("disconnected", _reconnect)
	_android.connect("connect_error", func(_code: int, _text: String) -> void: _reconnect())
	_android.connect("query_product_details_response", _on_google_products)
	_android.connect("query_purchases_response", _on_google_purchases)
	_android.connect("on_purchase_updated", func(reply: Dictionary) -> void:
		var code := int(reply.get("response_code", 0))
		if code == 0:
			_on_google_purchases(reply)
		elif code == 7:   # (bought before and not finished yet)
			_look_again()
		else:
			finished.emit(0, "cancelled" if code == 1 else "unavailable"))
	_android.startConnection()


func _reconnect() -> void:
	if is_inside_tree():
		get_tree().create_timer(RETRY).timeout.connect(func() -> void:
			if not _android.isReady():
				_android.startConnection())


func _on_google_products(reply: Dictionary) -> void:
	for product: Dictionary in reply.get("product_details", []):
		var offers: Variant = product.get("one_time_purchase_offer_details_list")
		if offers != null and not offers.is_empty():
			prices[str(product["product_id"])] = str(offers[0]["formatted_price"])
	packs_changed.emit()


func _on_google_purchases(reply: Dictionary) -> void:
	for purchase: Dictionary in reply.get("purchases", []):
		if int(purchase.get("purchase_state", 0)) == 1:   # (paid; 2 = waiting for a cash or parent's payment)
			_take(str(purchase.get("purchase_token", "")), func() -> void: pass)   # (the server uses it up)
		else:
			finished.emit(0, "purchase_pending")


# --- App Store (our own bridge to StoreKit: tools/ios_store/) --------------------------------------------------------
# To the store:  {"do": "start", "products": [ids]}   {"do": "buy", "product": id, "account": uuid}
#                {"do": "again"} (hand over what's still open)   {"do": "finish", "id": transaction}
# From it:       {"is": "products", "prices": {id: price}}   {"is": "no_products"}
#                {"is": "paid", "id": transaction, "proof": Apple's signed text}   {"is": "ended", "why": an error}

func _start_apple(bridge: Object) -> void:
	_apple = bridge
	_ask_apple({"do": "start", "products": _products()})


func _ask_apple(message: Dictionary) -> void:
	_apple.ask(JSON.stringify(message))


func _hear_apple() -> void:
	var text: String = _apple.answer()
	while text != "":
		var message: Dictionary = JSON.parse_string(text)
		match message["is"]:
			"products":
				prices.merge(message["prices"], true)
				packs_changed.emit()
			"no_products":   # (no connection, say)
				get_tree().create_timer(RETRY).timeout.connect(_start_apple.bind(_apple))
			"paid":
				_take(message["proof"], _ask_apple.bind({"do": "finish", "id": message["id"]}))
			"ended":
				finished.emit(0, message["why"])
		text = _apple.answer()


func _exit_tree() -> void:
	if _apple != null:
		_apple.free()
		_apple = null
