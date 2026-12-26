class_name SteamStore
extends GemStore
## Buying gems in the Steam version, with the Steam Wallet (docs/context/WALLET.md, "Steam purchases"). Our server opens
## an order for the Steam account this game runs on (it gets a fresh ticket as proof of who that is), Steam asks the player
## in its overlay, and the order's number then goes to the server, which has Steam take the money and adds the gems. An
## order the player agreed to is finished by the server even if the game closes right after.
##
## Off while SteamBuild.APP_ID is Valve's test app. After that the server decides, per account (its STEAM_GEMS setting):
## it says with the wallet whether gems are on sale, so sales go on and off without a new version of the game.

const SIGNAL := "microtransaction_auth_response"
## Seconds they have for Steam's window (adding money to the wallet takes a while) before the shop stops waiting. An
## order they still agree to after that counts all the same.
const DECIDE_WAIT := 900.0

## Coroutine that gives a ticket, and whether Steam's overlay can open (stand-ins in the tests).
var ask_ticket: Callable = SteamBuild.web_ticket
var overlay_on: Callable = SteamBuild.overlay_on
var _selling := false
## A buy under way: "" none, "asking" the server is opening the order, "deciding" Steam is asking the player.
var _step := ""
var _step_for := 0.0


## Sets it up in the Steam version (the title screen, once Steam has started).
static func start(tree: SceneTree) -> void:
	if instance != null or SteamBuild.APP_ID == SteamBuild.TEST_APP or not SteamBuild.running():
		return
	var steam := Engine.get_singleton("Steam")
	if not steam.has_signal(SIGNAL):
		push_warning("GodotSteam has no %s: gems can't be sold" % SIGNAL)
		return
	var store := SteamStore.new()
	store.name = "SteamStore"
	store.listen(steam)
	instance = store
	tree.root.add_child.call_deferred(store)


func listen(steam: Object) -> void:
	steam.connect(SIGNAL, _on_decided)
	for pack: Array in WalletRules.GEM_PACKS:
		# (the order is in US dollars, and Steam turns it into the player's own money as it's paid)
		prices[product_id(int(pack[0]))] = "US" + WalletRules.price_text(int(pack[1]))


func _store_id() -> String:
	return "steam"


func on_sale() -> bool:
	return _selling


func buy(product: String) -> void:
	if _step != "":
		finished.emit(0, "steam_open_order")
		return
	if not ready_to_buy() or not prices.has(product):
		finished.emit(0, "unavailable")
		return
	if not overlay_on.call():
		finished.emit(0, "no_overlay")
		return
	_go("asking")
	var ticket: String = await ask_ticket.call()
	if ticket == "" or not Network.main.signed_in():
		_go("")
		finished.emit(0, "no_steam")
		return
	_step_for = 0.0
	Network.main.account("gems_start", {"store": _store_id(), "product": product, "ticket": ticket})


func _go(step: String) -> void:
	_step = step
	_step_for = 0.0


func _process(delta: float) -> void:
	super(delta)
	if _step == "":
		return
	_step_for += delta
	if _step == "asking" and (_step_for > ANSWER_WAIT or not Network.main.signed_in()):
		_go("")
		finished.emit(0, "unavailable")
	elif _step == "deciding" and _step_for > DECIDE_WAIT:
		_go("")
		finished.emit(0, "cancelled")


func _on_account(action: String, ok: bool, data: Dictionary) -> void:
	super(action, ok, data)
	if data.get("selling") is Array and data["selling"].has(_store_id()) != _selling:
		_selling = not _selling
		packs_changed.emit()
	if action == "gems_start" and _step == "asking":
		if ok and not data.has("error"):
			_go("deciding")
		else:
			_go("")
			finished.emit(0, str(data.get("error", "unavailable")))


## What they answered in Steam's window.
func _on_decided(_app_id: int, order: int, agreed: Variant) -> void:
	var asked := _step != ""
	_go("")
	if bool(agreed):
		_take(str(order), func() -> void: pass)   # (the server has finished it with Steam)
	elif asked:
		finished.emit(0, "cancelled")
