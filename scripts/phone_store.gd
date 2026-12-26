class_name PhoneStore
extends GemStore
## Buying gems in the phone apps, through the App Store or Google Play (docs/context/WALLET.md, "Phone purchases").
## The proof of a purchase is Apple's signed transaction or Google's purchase token. The store keeps handing it over until
## it's finished, which happens only once our server has it (GemStore).
##
## The stores' plugins are put in by tools/build_phone.sh (aab, ios) only, so nothing here may name their classes.

## Off until both stores have the products and the server its settings (server/src/purchases.js).
const ON := false
## The owner's rule (2026-12-26, docs/STORE_RULES.md "The owner's store decisions"): nothing is sold on Google Play. Selling
## there shows the owner's home address, so ask them before this ever changes. No GET GEMS there either (ShopScreen).
const ANDROID_SALES := false

static var forced_android := false   # (tests and pictures)

var _android: Object
var _apple: Object


## Sets it up in a store build of the phone app (GameSettings.load_settings, through PhoneApp.start).
static func start(tree: SceneTree) -> void:
	if not ON or instance != null or not sells_here():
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


## False in the Android app: it has no purchases at all, so no way to get gems, and everything that costs them is hidden
## there (owner, 2026-12-26: "Hide them on Android"; ShopScreen, CharacterScreen).
static func sells_here() -> bool:
	return ANDROID_SALES or not (OS.has_feature("android") or forced_android)


func _store_id() -> String:
	return "google" if _android != null else "apple"


func _process(delta: float) -> void:
	if _apple != null:
		_hear_apple()
	super(delta)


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
	AgeCheck.shop_listens = true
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
			"age":
				AgeCheck.hear_apple(message["age"])
		text = _apple.answer()


func _exit_tree() -> void:
	if _apple != null:
		_apple.free()
		_apple = null
		AgeCheck.shop_listens = false
