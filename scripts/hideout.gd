extends Control
## Between raids: your stash, your loadout, and the trader. START RAID loads the raid.
## Everything here is saved to the Profile as soon as it changes.

const RAID_SCENE := "res://scenes/main.tscn"
## Selling (0.15.18; softer and quieter in 0.15.24, owner): two quiet low notes.
const SELL_SOUND := preload("res://audio/sell.wav")
## The traders (0.16.0): stock, prices and levels are in Traders.
const FREE_KIT_HINT := "A free pistol, 30 rounds, a bandage and a small backpack, only when you carry nothing at all. It goes on you, then you pick your map on the war table."

## REPLAY TUTORIAL in the OPTIONS window (the walkable hideout starts it there and then).
signal replay_tutorial

var inventory: Inventory
var screen: LootUI

var _money_label: Label
var _top_row: HBoxContainer
var trader_screen: TraderScreen
var wardrobe: WardrobeScreen
## Your record and jobs (0.21.10), and the phone's way round the menu's screens: phones open on the menu, so
## everything you'd walk to in the 3D hideout has a tab there (GEAR, TRADERS, WARDROBE, RECORD).
var record: RecordScreen
## The workbench (0.32.0): crafting.
var craft_screen: CraftScreen
## Expeditions (0.38.0): the truck and leaving.
var expedition_screen: ExpeditionScreen
var locker_screen: LockerScreen
## Set while leaving on an expedition: the old stash must not be saved over the new one.
var _leaving := false
## Ming's box being opened (0.40.87): over everything, and no other box can be bought until it's taken.
var box_opening: BoxOpening
## Where in the stash the item from the box on screen is (NO_CELL = not known, or not there yet).
var _box_cell := NO_CELL
const NO_CELL := Vector2i(-1, -1)
## The server rolled it (PvP), so the server has to hear about the sale too.
var _box_online := false
## The shared pool's expedition points and who went, as we left (the cutscene says what was earned).
var _points_before := 0
var _who := ""
## The characters (0.37.0): pick, unlock, upgrade.
var character_screen: CharacterScreen
## The SHOP (0.40.0): tokens, gems, the battle pass.
var shop_screen: ShopScreen
var phone_nav: HBoxContainer
var _nav_buttons := {}
var _version_label: Label
## OPTIONS (0.24.1): the main screen's settings, in a window over the menu.
var options_window: PanelContainer
var _options_scroll: ScrollContainer
## The loading plate over the screen while the raid loads, and the map being warmed up before that.
var _loading: Control
var _warming := ""  # the map being warmed in the background, if any
## Messages (bought, sold, no room...) show under the top bar so long ones aren't cut off, then fade.
var _message_label: Label
## The quest hand-in window (made the first time it's needed).
var hand_in_window: HandInWindow
var _message_tween: Tween
const MESSAGE_MAX_WIDTH := 800.0
## The SHOP button's colour: a gem purple beside the brass money tag (0.40.0).
const GEM_FACE := Color(0.42, 0.31, 0.62)
## The free kit button on the top bar (0.40.27): army green, so it stands out from the grey buttons.
const FREE_KIT_FACE := Color("3f7a35")
var _online_button: Button
## START RAID: solo in PvE; in PvP it opens the queue and party panel (owner, 2026-11-07: no separate ONLINE button).
var _raid_button: Button
var character_button: Button
## Which map a solo raid goes to (map 2, Riptide, 2026-11-09); hidden in PvP, which stays on Frontlines for now.
var _map_button: Button
## The war table's map (0.33.9): pick the raid's map on it.
var map_select: MapSelect
## Picking a map starts loading it in the background (off in the smoke test, where the load would run on under
## the sections that follow and make their waits time out).
var warm_picked_map := true
## Next to the switch in PvP: the account page (sign in, or sign out / download / delete) (owner, 2026-11-07).
var _account_button: Button
## The top bar's MENU (0.40.0, owner: the bar was "so cluttered"): OPTIONS, CRAFT and LOADOUTS drop down from it (the
## free kit moved back onto the bar in 0.40.27). `_menu_layer` covers the screen while it's open (a click outside closes
## it); `_menu_box` holds the buttons.
var _menu_layer: Control
var _menu_panel: PanelContainer
## The trader beside your stash, the way back to the 3D hideout, and the button guide while it's up (MenuTour).
var trader_column: Control
var back_button: Button
var tour: MenuTour
var _menu_box: VBoxContainer
var _menu_button: Button
var _traders_button: Button
## SHOP as a gem counter by the money (0.40.0).
var _shop_button: Button
## PvP and not signed in: covers the stash, loadout and traders (owner, 2026-11-07: no playing with a stash that
## isn't yours yet), under the top bar and the sign-in panel.
var _pvp_cover: Control
var _free_kit_button: Button
## The trader column: tabs, the open trader's name/level, and its stock.
var _trader_tab := "guns"
var _trader_tabs := {}
var _trader_title: Label
var _trader_info: Label
var _trader_level: HBoxContainer
var _trader_rows: VBoxContainer
## What the column lists under the trader (0.40.45, owner: the stock was out of sight under the quests): "buy" or
## "quests".
var _trader_view := "buy"
var _view_row: HBoxContainer
var _view_tabs := {}
var _online_panel: PanelContainer
var _offline_box: VBoxContainer
var _online_box: VBoxContainer
var _name_edit: LineEdit
var _connect_button: Button
var _party_label: Label
var _party_members: Label
var _join_row: HBoxContainer
var _party_code_edit: LineEdit
var _leave_party_button: Button
var _queue_button: Button
var _queue_info: Label
var _was_queued := false
var _start_now_button: Button
var _spectate_button: Button
var _online_status: Label
var _reload_button: Button   # web only: shown when the server says an update is out (0.35.14)
var _save_queued := false
## Saved loadouts (0.21.2): the panel, its list, the name box and the BUY NEW box.
var _loadouts_panel: PanelContainer
var _loadout_rows: VBoxContainer
var _loadout_name: LineEdit
var _loadout_save_button: Button
## Going in with nothing on you (0.21.16, owner): a warning first, GO ANYWAY to raid like that. What it would start.
var gear_warning: PanelContainer
var _gear_warning_go := Callable()
var _buy_new_box: CheckBox
## The PvE/PvP switch (Stash update, 0.31 Phase 1; only with GameSettings.pvp_stash_on) and the PvP sign-in panel.
var online_badge: OnlineBadge
var signin_panel: PanelContainer
## BUY THIS? and PURCHASE COMPLETE, over the whole menu (0.41.45).
var purchase: PurchaseCard
## "You're still in a raid" (0.40.63): after the game closed or crashed in one.
var rejoin_panel: RejoinPanel
## The menu has to be on screen for it (the walkable hideout opens it).
signal rejoin_asked
## REJOIN RAID (PvP) was pressed: signing in without the raid means it's over.
var _going_back := false
var _signin_note: Label


func _ready() -> void:
	UISounds.hook_buttons(get_tree())
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	# Back from an online raid: still online, in the same party (tell the server we're out of the raid).
	if Network.main.signed_in():
		SessionStore.note_raid(false)   # (that raid's over)
	Network.main.leave_raid()
	Profile.load_profile()
	GameSettings.load_settings()
	# PvP (0.31): back from a raid, the stash is the server's copy (its result); changes go back to the server.
	if Profile.mode == Profile.ONLINE and Network.main.signed_in() and not Network.main.online_profile.is_empty():
		Profile.use_online(Network.main.online_profile)
	# A method of the Net node, not a lambda: a lambda kept in a static var crashes Godot on quit (0.31.3).
	Profile.online_save = Network.main.save_online

	var background := ColorRect.new()
	background.color = Color(0.1, 0.11, 0.1)
	background.set_anchors_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)

	inventory = Inventory.new()
	add_child(inventory)
	Profile.apply_inventory(inventory, Profile.loadout)

	screen = LootUI.new(null, inventory)
	screen.sell_handler = sell
	screen.price_handler = sell_price
	screen.repair_handler = repair
	add_child(screen)
	screen.set_top_margin(56)
	screen.open_stash(Profile.stash)
	trader_column = _build_trader()
	screen.add_column(trader_column)
	# A trader's own screen (0.21.4, owner): what you get walking up to one in the 3D hideout. The trader column
	# beside the stash stays too.
	trader_screen = TraderScreen.new(self)
	trader_screen.visible = false
	add_child(trader_screen)
	wardrobe = WardrobeScreen.new()
	wardrobe.visible = false
	wardrobe.on_change = change_look
	add_child(wardrobe)
	record = RecordScreen.new(self)
	record.visible = false
	add_child(record)
	craft_screen = CraftScreen.new(self)
	craft_screen.visible = false
	add_child(craft_screen)
	expedition_screen = ExpeditionScreen.new(self)
	expedition_screen.visible = false
	add_child(expedition_screen)
	locker_screen = LockerScreen.new(self)
	locker_screen.visible = false
	add_child(locker_screen)
	box_opening = BoxOpening.new()
	box_opening.gave_up.connect(func() -> void: _message("Ming's not answering. Check your stash before trying again."))
	box_opening.sell_pressed.connect(sell_box_item)
	add_child(box_opening)
	character_screen = CharacterScreen.new(self)
	character_screen.visible = false
	add_child(character_screen)
	shop_screen = ShopScreen.new(self)
	shop_screen.visible = false
	add_child(shop_screen)
	wardrobe.on_characters = open_characters
	Network.main.set_look(Operators.to_text(Profile.look) + Characters.net_tag(Profile.characters))

	purchase = PurchaseCard.new()
	_build_top_bar()
	_build_phone_nav()
	_build_online_panel()
	_build_loadouts_panel()
	_build_gear_warning()
	if GameSettings.pvp_stash_on():
		_build_signin_panel()
	add_child(purchase)   # (over everything else)
	_warm_raid.call_deferred()
	var net := Network.main
	net.raid_started.connect(start_raid)
	net.connected.connect(func() -> void:
		_online_status.text = ""
		_refresh_online())
	net.connect_failed.connect(_on_connect_failed)
	net.connection_lost.connect(_on_connection_lost)
	net.party_changed.connect(_refresh_online)
	net.queue_changed.connect(_refresh_online)
	net.notice.connect(func(text: String) -> void: _online_status.text = text)
	net.account_result.connect(_on_account)
	net.profile_synced.connect(_show_online_profile)
	net.box_opened.connect(_on_box_opened)
	net.expedition_left.connect(_on_expedition_left)
	rejoin_panel = RejoinPanel.new()
	add_child(rejoin_panel)
	# Came back from an online raid: show the party/queue screen again.
	if net.is_client():
		_online_panel.visible = true
	inventory.changed.connect(_queue_save)
	Profile.stash.changed.connect(_queue_save)
	_refresh()
	_announce_quests()
	if Quests.just_finished.is_empty() and not Quests.rewards_waiting().is_empty():
		var waiting := _give_rewards()
		if waiting != "":
			_message(waiting.trim_prefix(". "))
		_queue_save()


func _process(_delta: float) -> void:
	_check_tab()
	_light_nav()
	# The online panel's status line takes no room while it has nothing to say.
	if _online_status != null:
		_online_status.visible = _online_status.text != ""
		if _reload_button != null:
			_reload_button.visible = _online_status.visible and Network.main.update_needed


## Only one tab plays (TabLock, 0.17.5): any other shows this notice over everything until the first tab closes.
var _tab_notice: Control
var _tab_ok := false


func _check_tab() -> void:
	if _tab_ok:
		return
	var tab := TabLock.state()
	_tab_ok = tab == "owner"
	if _tab_ok:
		if _tab_notice != null:
			_tab_notice.queue_free()
			_tab_notice = null   # (never keep a freed one: reading it crashes the web version)
		_offer_rejoin.call_deferred()
		return
	if _tab_notice == null:
		_tab_notice = ColorRect.new()
		(_tab_notice as ColorRect).color = Color(0.1, 0.11, 0.1)
		_tab_notice.set_anchors_preset(Control.PRESET_FULL_RECT)
		_tab_notice.mouse_filter = Control.MOUSE_FILTER_STOP
		var label := Label.new()
		label.name = "TabNotice"
		label.set_anchors_preset(Control.PRESET_FULL_RECT)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		HudStyle.style_label(label, 26)
		_tab_notice.add_child(label)
		add_child(_tab_notice)
	_tab_notice.move_to_front()
	(_tab_notice.get_node("TabNotice") as Label).text = "Loading..." if tab == "pending" else \
		"Bloxov is already open in another tab.\nClose that tab and this one starts by itself."
	if tab == "blocked" and Network.main.is_online():
		Network.main.go_offline()


# --- Trading -----------------------------------------------------------------------

func buy_price(id: String, amount: int) -> int:
	return Traders.buy_price(id, amount)


func sell_price(stack: ItemStack) -> int:
	return Traders.sell_price(stack)


## Buys `amount` of an item into the stash. Returns true if it worked.
func buy(id: String, amount: int) -> bool:
	var trader := Traders.trader_for(id)
	if trader == "" or not _unlocked(trader, id):
		_message("%s isn't for sale yet" % ItemDB.display_name(id))
		return false
	var price := buy_price(id, amount)
	if Profile.money < price:
		_message("Not enough money for %s (%s)" % [ItemDB.display_name(id), ItemDB.money(price)])
		return false
	var stash := Profile.stash
	if ItemDB.max_stack(id) == 1:
		var spot := stash.find_spot(id)
		if spot.is_empty():
			_message("No room in your stash")
			return false
		stash.place(ItemStack.new(id, 1, spot[0], spot[1], spot[2]))
	else:
		var left := stash.add(id, amount)
		if left >= amount:
			_message("No room in your stash")
			return false
		price = buy_price(id, amount - left)
	Profile.money -= price
	UISounds.play(self, UISounds.BUY, -10.0)
	var ready_before := Profile.can_level_up(trader)
	Profile.trader_spent[trader] = int(Profile.trader_spent.get(trader, 0)) + price
	if Profile.can_level_up(trader) and not ready_before:
		_message("Bought %s. %s can level up: press LEVEL UP" % [ItemDB.display_name(id), Traders.title(trader)], true)
	else:
		_message("Bought %s for %s" % [ItemDB.display_name(id), ItemDB.money(price)], true)
	_queue_save()
	_fill_trader()
	return true


## Quests the last raid finished (kills and extracts count once you're out), with their rewards.
func _announce_quests() -> void:
	if Quests.just_finished.is_empty():
		return
	var parts: Array[String] = []
	for id in Quests.just_finished:
		parts.append("%s (+%s)" % [Quests.entry(id)["name"], Quests.reward_text(id)])
	Quests.just_finished = []
	var ready: Array[String] = []
	for trader: String in Traders.LIST:
		if Profile.can_level_up(trader):
			ready.append(Traders.LIST[trader]["name"])
	_message("Quest done: " + ", ".join(parts) + (". Ready to level up: %s" % ", ".join(ready) if not ready.is_empty() else "") + _give_rewards())
	_queue_save()


## Quest reward items go in the stash when there's room (0.31.15, jobs). Returns a note for the message ("" if
## nothing waits).
func _give_rewards() -> String:
	if Quests.rewards_waiting().is_empty():
		return ""
	var result := Quests.give_rewards(Profile.stash)
	var given: Array = result[0]
	var waiting: Array = result[1]
	if not given.is_empty():
		_refresh()
	if waiting.is_empty():
		return ". Rewards are in your stash"
	return ". Make room in your stash for %s's reward" % Quests.LIST[waiting[0]]["name"]


## Hands in every found-in-raid item a quest still needs (0.16.13), from your stash first, then what you're carrying.
func hand_in(quest: String) -> int:
	var level_before := Profile.trader_level(Quests.LIST[quest]["trader"])
	return _after_hand_in(quest, Quests.hand_in(quest, _hand_in_grids()), level_before)


## The hand-in window (0.16.14, owner): pick which found items go in the trader's box, then hand them in.
func open_hand_in(quest: String) -> void:
	if hand_in_window == null:
		hand_in_window = HandInWindow.new()
		add_child(hand_in_window)
		hand_in_window.handed_in.connect(func(given: int) -> void:
			_after_hand_in(hand_in_window.quest, given, int(hand_in_window.get_meta("level_before", 1))))
	hand_in_window.set_meta("level_before", Profile.trader_level(Quests.LIST[quest]["trader"]))
	hand_in_window.open(quest, _hand_in_grids())
	hand_in_window.move_to_front()


func _hand_in_grids() -> Array:
	return [Profile.stash] + inventory.grids()


func _after_hand_in(quest: String, given: int, level_before: int) -> int:
	var trader: String = Quests.LIST[quest]["trader"]
	if given == 0:
		_message("Nothing found in raid to hand in for %s" % Quests.LIST[quest]["name"])
		return 0
	inventory.changed.emit()
	if Quests.just_finished.has(quest):
		Quests.just_finished.erase(quest)
		var text := "Quest done: %s (+%s)" % [Quests.LIST[quest]["name"], Quests.reward_text(quest)]
		text += _give_rewards()
		if Profile.can_level_up(trader):
			text += ". %s can level up: press LEVEL UP" % Traders.title(trader)
		_message(text)
	else:
		_message("Handed in %d for %s (%d/%d)" % [given, Quests.LIST[quest]["name"], Quests.progress(quest), int(Quests.LIST[quest]["count"])])
	_queue_save()
	_refresh()
	_fill_trader()
	return given


## Shows what a trader's stock item is in the details area below the screen (0.18.8), without buying it.
func _preview(id: String, amount: int) -> void:
	var stack := ItemStack.new(id, mini(amount, ItemDB.max_stack(id)))
	if ItemDB.kind(id) == "weapon":
		stack.loaded = int(ItemDB.weapon_stats(stack)["mag"])
	screen.show_info(stack)


## The trader's level is high enough for this item.
func _unlocked(trader: String, id: String) -> bool:
	for entry: Array in Traders.stock(trader):
		if entry[0] == id and entry[2] <= Profile.trader_level(trader):
			return true
	return false


## Opens one of Ming's mystery boxes (0.16.2, owner): pay, and a random item from the box goes to your stash.
## Nothing is charged if there's no room for what came out. Returns the item id, or "" if it didn't happen.
func open_box(box: String) -> String:
	if box_opening.busy():
		return ""
	var info: Dictionary = Traders.BOXES[box]
	var price := int(info["price"])
	if Profile.money < price:
		_message("Not enough money for a %s (%s)" % [info["name"], ItemDB.money(price)])
		return ""
	if Profile.mode == Profile.ONLINE and Network.main.signed_in():
		# PvP (0.31.3): the server rolls it (_on_box_opened says what was inside, the box rattles until then; the stash comes back from the server).
		save_now()
		_box_cell = NO_CELL
		_box_online = true
		Network.main.open_box(box)
		box_opening.start(box)
		return ""
	var id := Traders.open_box(box)
	if not _give_box_item(box, id):
		_message("No room in your stash")
		return ""
	Profile.money -= price
	Effects.sound(self, SELL_SOUND, -16.0)
	_queue_save()
	return id


## Puts what came out of a box in the stash, remembers where, and shows the box opening. False if there's no room.
func _give_box_item(box: String, id: String) -> bool:
	var had := {}
	for stack in Profile.stash.stacks:
		had[stack] = stack.count
	if Profile.stash.add(id, 1) > 0:
		return false
	box_opening.start(box, id)
	_box_online = false
	for stack in Profile.stash.stacks:   # (a new stack, or one it was added to)
		if stack.count != int(had.get(stack, 0)):
			_box_cell = Vector2i(stack.x, stack.y)
	box_opening.can_sell = _box_stack() != null
	return true


## PvP: the server opened a box for us.
func _on_box_opened(box: String, id: String) -> void:
	if id == "":
		box_opening.close()
		_message("No room in your stash" if Profile.money >= int(Traders.BOXES[box]["price"]) else "Not enough money")
		return
	Effects.sound(self, SELL_SOUND, -16.0)
	_box_online = true
	_box_cell = NO_CELL   # (the stash with it in comes right behind: _find_box_item)
	if box_opening.busy() and box_opening.box == box and box_opening.item == "":
		box_opening.reveal(id)
	else:   # (the answer came after we'd stopped waiting for it)
		box_opening.start(box, id)


## PvP: the server's stash with the box's item in it has arrived. It puts the item last (OnlineProfile.open_box), new and bare.
func _find_box_item() -> void:
	if not _box_online:   # (a box from before signing in: this stash never had its item)
		box_opening.can_sell = false
		return
	if not box_opening.busy() or box_opening.item == "" or _box_cell != NO_CELL:
		return
	var stash: Variant = Network.main.online_profile.get("stash")
	if stash is Array and not stash.is_empty() and stash[-1] is Dictionary and stash[-1].get("id") == box_opening.item:
		_box_cell = Vector2i(int(stash[-1].get("x", -1)), int(stash[-1].get("y", -1)))
	box_opening.can_sell = _box_stack() != null


## The stash stack the box's item is in, or null.
func _box_stack() -> ItemStack:
	for stack in Profile.stash.stacks:
		if stack.id == box_opening.item and Vector2i(stack.x, stack.y) == _box_cell:
			return stack
	return null


## SELL on the box screen: the item that came out, and only that one, goes to the trader who buys it.
func sell_box_item() -> void:
	if not box_opening.busy() or not box_opening.can_sell:
		return
	var stack := _box_stack()
	var net := Network.main
	box_opening.close()
	_box_cell = NO_CELL
	if stack == null or _box_online and (not net.signed_in() or net.in_raid):
		_message("Couldn't sell it now. It's in your stash.")
		return
	if stack.count > 1:   # (scrap and bolts pile up: one of them is the box's)
		stack.count -= 1
		Profile.stash.changed.emit()
		_sold(ItemStack.new(stack.id))
	else:
		sell(Profile.stash, stack)
	_fill_trader()
	if trader_screen.visible:
		trader_screen.refresh()


## A stash upgrade (0.16.0, owner): more rows, bought with money. Returns true if it worked.
func upgrade_stash() -> bool:
	var cost := Profile.next_stash_cost()
	if cost == 0:
		_message("Your stash is as big as it gets")
		return false
	if Profile.money < cost:
		_message("Not enough money for the stash upgrade (%s)" % ItemDB.money(cost))
		return false
	var was := Profile.stash.height
	Profile.money -= cost
	Profile.stash.height = maxi(Profile.stash.height, Profile.STASH_ROWS[Profile.stash_level()])
	Profile.stash.changed.emit()
	screen.open_stash(Profile.stash)
	_queue_save()
	_fill_trader()
	purchase.done(Profile.money, {"name": "Stash upgrade", "icon": "crate", "price": cost, "detail": "%d rows > %d rows" % [was, Profile.stash.height]})
	return true


## The stash upgrade's button: asks first (0.41.45: the button turns into the next, dearer upgrade as soon as one is
## bought, so a double click could buy two). `after` = what to redraw once it's bought.
func ask_stash_upgrade(after := Callable()) -> void:
	var cost := Profile.next_stash_cost()
	if cost == 0:
		return
	var rows := Profile.stash.height
	purchase.ask({"name": "Stash upgrade", "icon": "crate", "price": cost, "have": Profile.money,
		"detail": "%d rows > %d rows" % [rows, maxi(rows, Profile.STASH_ROWS[Profile.stash_level()])]}, func() -> void:
			upgrade_stash()
			if after.is_valid():
				after.call())


# --- Crafting (0.32.0, owner) ------------------------------------------------------
## At the workbench: instant, any number at once, parts from the stash (see Crafting).

## Crafts `recipe` `times` over into the stash. True if it worked.
func craft(recipe: String, times: int) -> bool:
	var why := Crafting.craft(Profile.stash, recipe, times, Profile.bench_level, Profile.locker)
	if why != "":
		_message(why)
		return false
	Profile.crafted[recipe] = int(Profile.crafted.get(recipe, 0)) + times
	var info: Dictionary = Crafting.RECIPES[recipe]
	UISounds.play(self, UISounds.BUY, -10.0)
	_message("Crafted %s" % ItemDB.label(info["makes"], int(info["amount"]) * times))
	_queue_save()
	_fill_trader()
	return true


## The workbench's next level: money and parts. True if it worked.
func upgrade_bench() -> bool:
	var level := Profile.bench_level + 1
	var cost := Crafting.bench_cost(level)
	if cost.is_empty():
		_message("The workbench is as good as it gets")
		return false
	if Profile.money < int(cost["money"]):
		_message("Not enough money for the workbench upgrade (%s)" % ItemDB.money(int(cost["money"])))
		return false
	var why := Crafting.use_bench_parts(Profile.stash, level, Profile.locker)
	if why != "":
		_message(why)
		return false
	Profile.money -= int(cost["money"])
	Profile.bench_level = level
	UISounds.play(self, UISounds.BUY, -10.0)
	_queue_save()
	_fill_trader()
	purchase.done(Profile.money, {"name": "Workbench upgrade", "texture": ItemIcons.get_icon("bolts"), "price": int(cost["money"]), "detail": "Now level %d" % level})
	return true


## The workbench's screen.
func open_craft() -> void:
	close_trader_screen()
	craft_screen.open()


# --- The materials locker (0.38.7, owner 2026-11-21) ---------------------------------
## Bought once at the workbench; holds crafting materials outside the stash (see MaterialLocker).

## The locker's screen.
func open_locker() -> void:
	close_trader_screen()
	locker_screen.open()


## Buys the locker. True if it worked.
func buy_locker() -> bool:
	if Profile.locker.owned:
		return false
	if Profile.money < MaterialLocker.PRICE:
		_message("Not enough money for the materials locker (%s)" % ItemDB.money(MaterialLocker.PRICE))
		return false
	Profile.money -= MaterialLocker.PRICE
	Profile.locker.owned = true
	UISounds.play(self, UISounds.BUY, -10.0)
	_queue_save()
	_fill_trader()
	purchase.done(Profile.money, {"name": "Materials locker", "icon": "crate", "price": MaterialLocker.PRICE, "detail": "Holds %d of each material" % MaterialLocker.MAX_EACH})
	return true


## The locker's and the workbench's buttons: ask first, like the stash upgrade.
func ask_locker(after: Callable) -> void:
	purchase.ask({"name": "Materials locker", "icon": "crate", "price": MaterialLocker.PRICE, "have": Profile.money,
		"detail": "Holds %d of each material" % MaterialLocker.MAX_EACH}, func() -> void:
			buy_locker()
			after.call())


func ask_bench_upgrade(after: Callable) -> void:
	var cost := Crafting.bench_cost(Profile.bench_level + 1)
	if cost.is_empty():
		return
	purchase.ask({"name": "Workbench upgrade", "texture": ItemIcons.get_icon("bolts"), "price": int(cost["money"]), "have": Profile.money,
		"detail": "Level %d > level %d" % [Profile.bench_level, Profile.bench_level + 1], "extra": "It uses up the parts shown on the workbench too"}, func() -> void:
			upgrade_bench()
			after.call())


## Moves the stash's materials into the locker (only `id`, or all of them). How many went in.
func store_materials(id := "") -> int:
	var moved := Profile.locker.store(Profile.stash, id)
	if moved > 0:
		_message("Stored %d in the locker" % moved)
		_queue_save()
		_fill_trader()
	else:
		_message("Nothing to store (it holds %d of each%s)" % [Profile.locker.most(), "" if Profile.locker.owned else ", %d with the locker" % MaterialLocker.MAX_EACH])
	return moved


## Moves up to `n` of `id` back to the stash. How many fit.
func take_material(id: String, n: int) -> int:
	var moved := Profile.locker.take(Profile.stash, id, n)
	if moved > 0:
		_message("Took %s" % ItemDB.label(id, moved))
		_queue_save()
		_fill_trader()
	elif Profile.locker.count(id) > 0:
		_message("No room in your stash")
	return moved


# --- Expeditions (0.38.0, owner 2026-11-20) ------------------------------------------
## The truck: five parts from loot and money, then the haven's entry and LEAVE (see Expedition). Solo wipes here;
## PvP asks the server, which checks its own copy and wipes the PvP stash.

## The truck's screen.
func open_expedition() -> void:
	close_trader_screen()
	expedition_screen.open()


## Builds a truck part. True if it worked.
func build_truck_part(part: String) -> bool:
	var why := Profile.build_truck_part(part)
	if why != "":
		_message(why)
		return false
	UISounds.play(self, UISounds.BUY, -10.0)
	_message("%s built and on the truck" % Expedition.PARTS[part]["name"])
	_queue_save()
	_fill_trader()
	return true


## Leaves on an expedition (the screen asked for LEAVE first).
func leave_expedition() -> void:
	if _leaving or not Expedition.can_leave(Profile.truck, Profile.money):
		return
	save_now()
	var state := Characters.clean(Profile.characters)
	_points_before = Characters.points_earned(state)
	_who = str(state["selected"])
	if Profile.mode == Profile.ONLINE:
		if not Network.main.signed_in():
			_message("Sign in to leave with your PvP stash")
			return
		_leaving = true
		_message("Talking to the haven...")
		Network.main.leave_expedition()
		return
	_leaving = true
	if not Profile.leave_solo():
		_leaving = false
		_message("The truck isn't ready")
		return
	_drive_off()


## PvP: the server answered. The new stash arrives with profile_synced, then we drive off.
func _on_expedition_left(ok: bool) -> void:
	if not ok:
		_leaving = false
		_message("The haven turned you away: the server's stash isn't ready to leave")
		return
	var net := Network.main
	net.profile_synced.connect(func() -> void: _drive_off(), CONNECT_ONE_SHOT)


## The leaving cutscene, then back to the (new) hideout.
func _drive_off() -> void:
	ExpeditionCutscene.trips = Profile.expeditions
	ExpeditionCutscene.points = Characters.points_earned(Characters.clean(Profile.characters)) - _points_before
	ExpeditionCutscene.who = str(Characters.LIST[_who]["name"]) if Characters.LIST.has(_who) else ""
	ExpeditionCutscene.who_id = _who
	ExpeditionCutscene.who_skin = Characters.skin_of(Characters.clean(Profile.characters), _who)
	get_tree().change_scene_to_file(ExpeditionCutscene.SCENE)
## The characters (0.37.0): pick who you play, unlock more, spend points.
func open_characters() -> void:
	close_trader_screen()
	character_screen.open()


# --- Saved loadouts (0.21.2, owner) -------------------------------------------------
## Save what you carry as a named loadout; EQUIP one later: what you carry goes to the stash, the loadout comes from
## the stash first and only what's missing is bought (or all of it new with BUY NEW). Earned money only.

## Saves what you're carrying as a new loadout. False if there's nothing on you or the list is full.
func save_loadout(loadout_name: String) -> bool:
	if inventory.all_stacks().is_empty():
		_message("Put some gear on first: a loadout is what you carry")
		return false
	if Profile.loadout_presets.size() >= Loadouts.MAX:
		_message("You can keep %d loadouts: delete one first" % Loadouts.MAX)
		return false
	var title := Loadouts.clean_name(loadout_name if loadout_name.strip_edges() != "" else "Loadout %d" % (Profile.loadout_presets.size() + 1))
	Profile.loadout_presets.append({"name": title, "kit": Loadouts.from_inventory(inventory)})
	_message("Saved loadout %s" % title)
	_queue_save()
	_fill_loadouts()
	return true


func delete_loadout(index: int) -> void:
	if index < 0 or index >= Profile.loadout_presets.size():
		return
	var title: String = Profile.loadout_presets[index]["name"]
	Profile.loadout_presets.remove_at(index)
	_message("Deleted loadout %s" % title)
	_queue_save()
	_fill_loadouts()


## What equipping loadout `index` would do, tried on copies of your stash and gear: Loadouts.equip's result plus
## "cost" (what the bought items come to).
func loadout_plan(index: int, buy_all := Loadouts.buy_new) -> Dictionary:
	var stash_copy := GridInventory.new(Profile.stash.title, Profile.stash.width, Profile.stash.height)
	Profile._read_grid(Profile._write_grid(Profile.stash), stash_copy)
	var carried := Inventory.new()
	carried._ready()
	Profile.apply_inventory(carried, Profile.capture_inventory(inventory))
	var plan := Loadouts.equip(Profile.loadout_presets[index]["kit"], stash_copy, carried, buy_all, _can_buy)
	carried.free()
	plan["cost"] = _loadout_cost(plan["bought"])
	return plan


func _loadout_cost(bought: Dictionary) -> int:
	var cost := 0
	for id: String in bought:
		cost += buy_price(id, bought[id])
	return cost


## The traders sell this to you at your level.
func _can_buy(id: String) -> bool:
	var trader := Traders.trader_for(id)
	return trader != "" and _unlocked(trader, id)


## EQUIP: builds loadout `index` on you, paying for what's bought. Nothing changes if the money or the stash space
## isn't there. Returns true if it was equipped.
func equip_loadout(index: int, buy_all := Loadouts.buy_new) -> bool:
	if index < 0 or index >= Profile.loadout_presets.size():
		return false
	var preset: Dictionary = Profile.loadout_presets[index]
	var plan := loadout_plan(index, buy_all)
	if plan["error"] == "stash_full":
		_message("No room in your stash for what you're carrying: make some room first")
		return false
	if int(plan["cost"]) > Profile.money:
		_message("Not enough money for %s (%s)" % [preset["name"], ItemDB.money(int(plan["cost"]))])
		return false
	var stash_before := Profile._write_grid(Profile.stash)
	var carried_before := Profile.capture_inventory(inventory)
	var done := Loadouts.equip(preset["kit"], Profile.stash, inventory, buy_all, _can_buy)
	var cost := _loadout_cost(done["bought"])
	if not done["ok"] or cost > Profile.money:
		# (shouldn't happen: the plan said it works) Put everything back as it was.
		Profile.stash.stacks.clear()
		Profile._read_grid(stash_before, Profile.stash)
		Profile.stash.changed.emit()
		Profile.apply_inventory(inventory, carried_before)
		_message("Couldn't equip %s" % preset["name"])
		return false
	Profile.money -= cost
	var ready_before := {}
	for trader: String in Traders.LIST:
		ready_before[trader] = Profile.can_level_up(trader)
	for id: String in done["bought"]:
		var trader := Traders.trader_for(id)
		Profile.trader_spent[trader] = int(Profile.trader_spent.get(trader, 0)) + buy_price(id, done["bought"][id])
	var text := "Equipped %s" % preset["name"]
	text += " (bought %s)" % ItemDB.money(cost) if cost > 0 else " from your stash"
	if not (done["missing"] as Array).is_empty():
		text += ". Not sold to you, left out: " + ", ".join((done["missing"] as Array).map(func(id: String) -> String: return ItemDB.display_name(id)))
	for trader: String in Traders.LIST:
		if Profile.can_level_up(trader) and not ready_before[trader]:
			text += ". %s can level up" % Traders.title(trader)
	if cost > 0:
		UISounds.play(self, UISounds.BUY, -10.0)
	_message(text)
	_queue_save()
	_fill_trader()
	_fill_loadouts()
	return true


func open_loadouts() -> void:
	_online_panel.visible = false
	_loadouts_panel.visible = true
	_loadouts_panel.move_to_front()
	_fill_loadouts()


func _build_loadouts_panel() -> void:
	_loadouts_panel = PanelContainer.new()
	_loadouts_panel.name = "LoadoutsPanel"
	_loadouts_panel.visible = false
	_loadouts_panel.set_anchors_preset(Control.PRESET_CENTER)
	_loadouts_panel.custom_minimum_size = Vector2(600, 0)
	_loadouts_panel.position = Vector2(-300, -260)
	LootUI.skin_panel(_loadouts_panel)
	add_child(_loadouts_panel)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 16)
	_loadouts_panel.add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	margin.add_child(column)
	var title := Label.new()
	title.text = "LOADOUTS"
	HudStyle.style_label(title, 30)
	column.add_child(title)
	var hint := Label.new()
	hint.text = "Save what you're carrying, then EQUIP it again in one tap. What you carry goes to your stash; the loadout is taken from your stash first, and only what's missing is bought."
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.modulate = Color(1, 1, 1, 0.7)
	column.add_child(hint)
	# BUY NEW (owner: "a checkmark"): the whole row is the tap target, tall enough for a finger.
	_buy_new_box = CheckBox.new()
	_buy_new_box.name = "BuyNew"
	_buy_new_box.text = "Buy everything new, even what's in my stash"
	_buy_new_box.focus_mode = Control.FOCUS_NONE
	_buy_new_box.custom_minimum_size = Vector2(0, 44)
	_buy_new_box.button_pressed = Loadouts.buy_new
	_buy_new_box.add_theme_font_override("font", HudStyle.spaced_font(20))
	_buy_new_box.add_theme_font_size_override("font_size", 20)
	_buy_new_box.add_theme_icon_override("unchecked", _tick_box(false))
	_buy_new_box.add_theme_icon_override("checked", _tick_box(true))
	_buy_new_box.add_theme_constant_override("h_separation", 10)
	_buy_new_box.toggled.connect(func(on: bool) -> void:
		Loadouts.buy_new = on
		_fill_loadouts())
	column.add_child(_buy_new_box)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = Vector2(0, 300)
	scroll.scroll_deadzone = 8
	column.add_child(scroll)
	_loadout_rows = VBoxContainer.new()
	_loadout_rows.add_theme_constant_override("separation", 8)
	_loadout_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_loadout_rows)
	var save_row := HBoxContainer.new()
	save_row.add_theme_constant_override("separation", 8)
	column.add_child(save_row)
	_loadout_name = LineEdit.new()
	_loadout_name.placeholder_text = "Name this loadout"
	_loadout_name.max_length = Loadouts.NAME_MAX
	_loadout_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_loadout_name.custom_minimum_size = Vector2(0, 44)
	_style_edit(_loadout_name)
	_loadout_name.text_submitted.connect(func(_text: String) -> void: _loadout_save_button.pressed.emit())
	save_row.add_child(_loadout_name)
	_loadout_save_button = Button.new()
	_loadout_save_button.text = "SAVE WHAT I CARRY"
	_loadout_save_button.focus_mode = Control.FOCUS_NONE
	_loadout_save_button.custom_minimum_size = Vector2(0, 44)
	LootUI.style_button(_loadout_save_button, 20, HudStyle.HAZARD)
	_loadout_save_button.pressed.connect(func() -> void:
		if save_loadout(_loadout_name.text):
			_loadout_name.text = "")
	save_row.add_child(_loadout_save_button)
	var close := Button.new()
	close.text = "CLOSE"
	close.focus_mode = Control.FOCUS_NONE
	close.custom_minimum_size = Vector2(0, 44)
	LootUI.style_button(close)
	close.pressed.connect(func() -> void: _loadouts_panel.visible = false)
	column.add_child(close)


## A 28 px tick box in the HUD look (the default one is too small to tap): sunk-in dark, hazard yellow when ticked.
func _tick_box(on: bool) -> Texture2D:
	var size := 28
	var image := Image.create(size, size, false, Image.FORMAT_RGBA8)
	image.fill(Color.BLACK)
	image.fill_rect(Rect2i(2, 2, size - 4, size - 4), HudStyle.DEEP)
	if on:
		image.fill_rect(Rect2i(6, 6, size - 12, size - 12), HudStyle.HAZARD)
	return ImageTexture.create_from_image(image)


## One row per saved loadout: its name, what equipping it takes (from the stash, bought, and the price), EQUIP and
## DELETE (tap twice, like SORT).
func _fill_loadouts() -> void:
	if _loadout_rows == null or not _loadouts_panel.visible:
		return
	for child in _loadout_rows.get_children():
		_loadout_rows.remove_child(child)
		child.queue_free()
	_loadout_save_button.disabled = Profile.loadout_presets.size() >= Loadouts.MAX
	if Profile.loadout_presets.is_empty():
		var empty := Label.new()
		empty.text = "No saved loadouts yet. Put your gear on, name it below and save it."
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		HudStyle.style_label(empty, 20, HudStyle.INK_DIM)
		empty.add_theme_font_override("font", HudStyle.spaced_font(20))
		_loadout_rows.add_child(empty)
		return
	for i in Profile.loadout_presets.size():
		var preset: Dictionary = Profile.loadout_presets[i]
		var plan := loadout_plan(i)
		var cost := int(plan["cost"])
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		_loadout_rows.add_child(row)
		var text := VBoxContainer.new()
		text.add_theme_constant_override("separation", 0)
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(text)
		var name_label := Label.new()
		name_label.text = preset["name"]
		HudStyle.style_label(name_label, 20)
		name_label.add_theme_font_override("font", HudStyle.spaced_font(20))
		UiKit.two_lines(name_label)
		text.add_child(name_label)
		var about := Label.new()
		var parts: Array[String] = ["%d items" % Loadouts.item_count(preset["kit"])]
		parts.append("buy %s" % ItemDB.money(cost) if cost > 0 else "you have it all, nothing to buy")
		if plan["error"] == "stash_full":
			parts.append("no room in your stash for what you carry")
		if not (plan["missing"] as Array).is_empty():
			parts.append("not sold to you: " + ", ".join((plan["missing"] as Array).map(func(id: String) -> String: return ItemDB.display_name(id))))
		about.text = " · ".join(parts)
		about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		about.modulate = Color(1, 1, 1, 0.65)
		about.add_theme_font_size_override("font_size", 12)
		text.add_child(about)
		var equip := Button.new()
		equip.name = "Equip%d" % i
		equip.text = "EQUIP" if cost == 0 else "EQUIP %s" % ItemDB.money(cost)
		equip.focus_mode = Control.FOCUS_NONE
		equip.custom_minimum_size = Vector2(150, 44)
		equip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		equip.disabled = cost > Profile.money or plan["error"] == "stash_full"
		LootUI.style_button(equip, 20, HudStyle.HAZARD if not equip.disabled else HudStyle.FACE)
		equip.pressed.connect(equip_loadout.bind(i))
		row.add_child(equip)
		var delete := Button.new()
		delete.text = "DELETE"
		delete.focus_mode = Control.FOCUS_NONE
		delete.custom_minimum_size = Vector2(96, 44)
		delete.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		LootUI.style_button(delete)
		delete.pressed.connect(func() -> void:
			if delete.text == "DELETE":
				delete.text = "SURE?"
				LootUI.style_button(delete, 20, HudStyle.BRASS)
				return
			delete_loadout(i))
		row.add_child(delete)


## Repairs a worn gun (Ponta) or armor/helmet (Big Don) back to new (0.27.0, owner: trader repairs). `grid` is
## where it sits, or null for one equipped. The money counts as spent with that trader. Returns true if it worked.
func repair(grid: GridInventory, stack: ItemStack) -> bool:
	if not Traders.can_repair(stack):
		return false
	var price := Traders.repair_price(stack)
	var trader := Traders.repairer_for(stack.id)
	if Profile.money < price:
		_message("Not enough money to repair %s (%s)" % [stack.title(), ItemDB.money(price)])
		return false
	Profile.money -= price
	Profile.trader_spent[trader] = int(Profile.trader_spent.get(trader, 0)) + price
	stack.durability = ItemDB.max_durability(stack.id)
	UISounds.play(self, UISounds.BUY, -10.0)
	UISounds.play(self, UISounds.REPAIR, -10.0)
	_message("%s repaired %s for %s" % [Traders.title(trader), stack.title(), ItemDB.money(price)])
	if grid != null:
		grid.changed.emit()
	else:
		inventory.changed.emit()
	_queue_save()
	_fill_trader()
	return true


func sell(grid: GridInventory, stack: ItemStack) -> void:
	if ItemDB.item(stack.id).get("quest", false):   # (NINE's files: nobody buys them, they unlock NINE)
		_message("Traders won't touch %s. Keep it for NINE." % stack.title())
		return
	grid.remove(stack)
	_sold(stack)


## The trader pays for something that's just left your stash or your kit.
func _sold(stack: ItemStack) -> void:
	var price := sell_price(stack)   # (free kit items go for $0, 0.16.7: a way to clear them out)
	Profile.money += price
	Profile.stats["earned"] += price
	_message("Sold %s to %s for %s" % [stack.title() + (" x%d" % stack.count if stack.count > 1 else ""),
		Traders.title(Traders.buyer_for(stack.id)), ItemDB.money(price)])
	Effects.sound(self, SELL_SOUND, -16.0)
	_queue_save()


## The free kit (0.15.28, owner): only when your loadout is empty (nothing equipped, nothing in your pockets or
## backpack). Your stash and money don't matter, and since 0.25.30 neither does the secure pocket (owner: it survives
## death, so anyone keeping something in it never got the kit back).
## Once per raid (0.16.4): after taking it you have to go on a raid before the next one, so it can't be sold for money
## over and over.
func can_take_free_kit() -> bool:
	return _no_gear() and Profile.free_kit_raid != int(Profile.stats["raids"])


func take_free_kit() -> bool:
	if not can_take_free_kit():
		return false
	var pistol := ItemStack.new("pistol")
	pistol.free = true
	pistol.loaded = int(ItemDB.item("pistol")["mag"])
	if not inventory.equip("secondary", pistol):
		var spot := Profile.stash.find_spot("pistol")
		if spot.is_empty():
			return false
		pistol.set_spot(Vector2i(spot[0], spot[1]), spot[2])
		Profile.stash.place(pistol)
	# The small backpack (0.17.5, owner): the same one scavs wear.
	var pack := ItemStack.new("backpack_small")
	pack.free = true
	if not inventory.equip("backpack", pack):
		var pack_spot := Profile.stash.find_spot("backpack_small")
		if not pack_spot.is_empty():
			pack.set_spot(Vector2i(pack_spot[0], pack_spot[1]), pack_spot[2])
			Profile.stash.place(pack)
	for kit_item in [["pistol_ammo", 30], ["bandage", 1]]:
		var left := inventory.add(kit_item[0], kit_item[1], ItemStack.FREE)
		if left > 0:
			Profile.stash.add(kit_item[0], left, ItemStack.FREE)
	Profile.free_kit_raid = int(Profile.stats["raids"])
	_message("Took the free kit. Good luck out there.")
	_queue_save()
	return true


## RAID WITH FREE KIT: the kit goes on you and the war table's map comes up, so you pick where you go before the raid
## starts (0.41.65, owner). Its own button then starts it (solo) or queues (online, 0.16.3: you couldn't go online with
## the free kit). The free kit's place in the NO GEAR warning does the same.
func start_with_free_kit() -> void:
	var online := Network.main.is_client()
	if not online:
		var pvp := GameSettings.pvp_stash_on() and Profile.mode == Profile.ONLINE
		if not raid_allowed(pvp):   # (PvP: sign in first)
			return
	if take_free_kit():
		open_map_select()


## START RAID (0.18.10, owner: "lag when going into raid?"): the raid scene and the map take a couple of seconds to
## load, and the game can't draw while it does, so the screen used to sit there looking dead. Now a loading plate
## goes up first and the load waits two frames, so it's on screen before the game stops drawing. Where the machine
## has threads (not the web build, which is exported without them) the map is already warmed in the background
## (`_warm_raid`), so there's much less to wait for.
func start_raid() -> void:
	if _loading != null:   # (already on its way in: the web build can wait here for the map download, 0.36.30)
		return
	var online := Network.main.in_online_raid()
	save_now()
	# PvP (0.31): the raid takes the kit the server issued from the stash it keeps.
	if Profile.mode == Profile.ONLINE or Network.main.is_client():
		# (0.33.8) online raids are on the map the server put this raid on
		if Network.main.raid_map != 0 or RaidMap.scene_path != "":   # ("" = the smoke test's built-in map)
			RaidMap.scene_path = RaidMap.MAPS[clampi(Network.main.raid_map, 0, RaidMap.MAPS.size() - 1)][1]
	if Profile.mode == Profile.ONLINE and not Network.main.issued_kit.is_empty():
		Profile.loadout = Network.main.issued_kit
		Network.main.issued_kit = {}
	elif not SoloRaid.returning.is_empty():
		Profile.loadout = SoloRaid.returning["loadout"]   # (0.40.63: back in with what we had on us)
	UISounds.play(self, UISounds.START, -8.0)
	Music.stop()   # (the raid starts with its sting; no music in raids)
	if online and Network.main.signed_in() and not Network.main.spectating:
		SessionStore.note_raid(true)
	_show_loading()
	LoadingScreen.started_usec = Time.get_ticks_usec()
	await get_tree().process_frame
	await get_tree().process_frame
	await (_loading as LoadingScreen).wait_for_map()   # (0.36.30: the web build may still be downloading the map models)
	if RaidPrep.wanted():   # (0.36.35: the big pieces a step at a time, with the loading screen counting up)
		await RaidPrep.prepare(get_tree(), RaidMap.scene_path, (_loading as LoadingScreen).show_progress)
		await ShaderWarm.finish(get_tree(), (_loading as LoadingScreen).show_graphics)   # (Firefox only)
		await (_loading as LoadingScreen).entering_now()
		if await _raid_still_on(online):
			get_tree().change_scene_to_packed(RaidPrep.raid_scene())
		return
	if await _raid_still_on(online):
		get_tree().change_scene_to_file(RAID_SCENE)


## What the practice yard uses of the web build's background downloads (WebPacks groups; they come first).
const TRAINING_PACKS: Array[String] = ["pictures", "raid", "raidsound"]


## The tutorial's practice raid (0.41.68, Training). In a browser it waits only for TRAINING_PACKS, never for the maps, and
## its pieces load a step at a time with the loading screen counting up, as a raid's do (owner, 2027-01-02: it froze).
func start_training() -> void:
	if _loading != null:
		return
	save_now()
	RaidMap.training = true
	UISounds.play(self, UISounds.START, -8.0)
	Music.stop()
	_loading = LoadingScreen.make()
	var over := CanvasLayer.new()   # (you may be walking round, with this menu hidden)
	over.layer = 100
	add_child(over)
	over.add_child(_loading)
	await get_tree().process_frame
	await get_tree().process_frame
	await (_loading as LoadingScreen).wait_for_map(TRAINING_PACKS)
	if RaidPrep.wanted():
		await RaidPrep.prepare(get_tree(), RaidMap.TRAINING, (_loading as LoadingScreen).show_progress)
		await (_loading as LoadingScreen).entering_now()
	get_tree().change_scene_to_packed(RaidPrep.raid_scene())


## The connection dropped while an online raid was loading: waits until we're back in it (going in without it would
## start an offline raid with the online kit). False = it's lost: back to the hideout.
func _raid_still_on(online: bool) -> bool:
	while online and Network.main.rejoining():
		await get_tree().process_frame
	if not online or Network.main.in_online_raid():
		return true
	_loading.queue_free()
	_loading = null
	Music.play(&"hideout")
	if Network.main.spectating:
		Network.main.spectating = false
		_message("That raid is over.")
		return false
	if not Network.main.is_client():
		_on_connection_lost()
	else:   # (back online, but the raid ended meanwhile)
		_show_online_profile()
		_message("You lost the connection, and the raid ended without you.")
	return false


## The loading screen (LoadingScreen, 0.19.3) over everything while the raid loads.
func _show_loading() -> void:
	if _loading != null:
		return
	_loading = LoadingScreen.make()
	add_child(_loading)


## Warms the raid's map in the background while you're in the hideout, so START RAID has less to load. Only where
## the machine has threads: without them the load would happen here on the main thread and hitch the hideout.
func _warm_raid() -> void:
	if not OS.has_feature("threads") or RaidMap.scene_path == "":
		return
	# Godot's own background loader, not a Thread of ours: waiting on our own thread when you left the hideout
	# before the map had loaded (START RAID in the first second or two, or quitting) could lock the game up.
	_warming = RaidMap.scene_path
	ResourceLoader.load_threaded_request(_warming)


# --- Raiding with nothing on you (0.21.16, owner: "you should get a warning but allow them to continue") ----
# (0.41.65, owner) and with a kit that's missing the bare essentials: a gun, ammo for it, healing, a backpack.

## Runs `go` (what starts the raid or the queue), or, with something essential missing, asks first.
func check_gear(go: Callable) -> void:
	if _no_gear():
		_ask_before(go, "NO GEAR", "You're not carrying anything: no gun, no meds, no backpack. Go into the raid anyway?",
			"GO ANYWAY", can_take_free_kit())
		return
	var missing := missing_essentials()
	if missing.is_empty():
		go.call()
		return
	_ask_before(go, "MISSING GEAR", "• %s\n\nGo into the raid anyway?" % "\n• ".join(missing), "GO ANYWAY", false)


## START RAID (solo) asks "are you sure?" first (0.25.20, owner: in case of a misclick). With something missing, that
## warning asks instead (one question, not two).
func confirm_raid(go: Callable) -> void:
	if _no_gear() or not missing_essentials().is_empty():
		check_gear(go)
		return
	_ask_before(go, "START RAID?", "Head out as %s on a solo raid against the AI with this loadout?" % Characters.LIST[str(Profile.characters.get("selected", "vega"))]["name"], "START RAID", false)


## What the kit lacks of the bare essentials, a line each ([] = nothing). Spare rounds count wherever they're carried
## (a reload takes them from the secure pocket too); rounds already in the gun aren't spares.
func missing_essentials() -> PackedStringArray:
	var missing := PackedStringArray()
	var guns: Array[ItemStack] = []
	for slot in ["primary", "secondary"]:
		if inventory.equipped(slot) != null:
			guns.append(inventory.equipped(slot))
	if guns.is_empty():
		missing.append("No gun")
	var by_ammo := {}   # ammo id -> the guns that take it
	for gun in guns:
		var ammo := str(ItemDB.item(gun.id)["ammo"])
		by_ammo[ammo] = by_ammo.get(ammo, []) + [gun]
	for ammo: String in by_ammo:
		if inventory.count_of(ammo) > 0:
			continue
		var names := PackedStringArray()
		var loaded := 0
		for gun: ItemStack in by_ammo[ammo]:
			names.append(ItemDB.display_name(gun.id))
			loaded += gun.loaded
		var which := " and ".join(names)
		if loaded == 0:
			missing.append("No ammo for your %s" % which)
		else:
			missing.append("No spare ammo for your %s (only %d loaded)" % [which, loaded])
	var meds := false
	for grid in inventory.grids():
		meds = meds or grid.stacks.any(func(stack: ItemStack) -> bool: return ItemDB.kind(stack.id) == "heal")
	if not meds:
		missing.append("Nothing to heal with")
	if inventory.equipped("backpack") == null:
		missing.append("No backpack")
	return missing


## Nothing on you but what's in the secure pocket (if anything).
func _no_gear() -> bool:
	return inventory.all_stacks().size() == inventory.secure.stacks.size()


## Shows the ask-first panel: `go` runs only if they press the hazard button.
func _ask_before(go: Callable, title: String, text: String, go_text: String, free_kit: bool) -> void:
	_gear_warning_go = go
	var column := gear_warning.get_node("Margin/Column")
	(column.get_node("Title") as Label).text = title
	(column.get_node("Text") as Label).text = text
	(column.get_node("Buttons/Go") as Button).text = go_text
	column.get_node("Buttons/FreeKit").visible = free_kit
	gear_warning.visible = true
	gear_warning.move_to_front()   # (OPTIONS or LOADOUTS left open would hide it: START RAID looked dead)


## Tells a player the starter kit gift (Profile.GIFT_KEY) is in their stash. Once.
func show_gift() -> void:
	Profile.gift_waiting = false
	_reload_stash()
	_ask_before(func() -> void: pass, "A STARTER KIT FOR YOU",
		"New gear is in your PvE stash: guns, armor, a helmet, a backpack, ammo and meds. Equip it before your next raid.",
		"OK", false)


func _build_gear_warning() -> void:
	gear_warning = PanelContainer.new()
	gear_warning.name = "GearWarning"
	gear_warning.visible = false
	gear_warning.set_anchors_preset(Control.PRESET_CENTER)
	gear_warning.grow_horizontal = Control.GROW_DIRECTION_BOTH
	gear_warning.grow_vertical = Control.GROW_DIRECTION_BOTH
	gear_warning.custom_minimum_size = Vector2(560, 0)
	LootUI.skin_panel(gear_warning)
	add_child(gear_warning)
	var margin := MarginContainer.new()
	margin.name = "Margin"
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 18)
	gear_warning.add_child(margin)
	var column := VBoxContainer.new()
	column.name = "Column"
	column.add_theme_constant_override("separation", 12)
	margin.add_child(column)
	var title := Label.new()
	title.name = "Title"
	title.text = "NO GEAR"
	HudStyle.style_label(title, 30, HudStyle.HAZARD)
	column.add_child(title)
	var text := Label.new()
	text.name = "Text"
	text.text = "You're not carrying anything: no gun, no meds, no backpack. Go into the raid anyway?"
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	HudStyle.style_label(text, 20)
	text.add_theme_font_override("font", HudStyle.spaced_font(20))
	column.add_child(text)
	var buttons := HBoxContainer.new()
	buttons.name = "Buttons"
	buttons.alignment = BoxContainer.ALIGNMENT_END
	buttons.add_theme_constant_override("separation", 10)
	column.add_child(buttons)
	var back := Button.new()
	back.name = "Back"
	back.text = "BACK"
	back.custom_minimum_size = Vector2(0, 48)   # (tall enough to tap)
	back.focus_mode = Control.FOCUS_NONE
	LootUI.style_button(back)
	back.pressed.connect(close_gear_warning)
	buttons.add_child(back)
	var kit := Button.new()
	kit.name = "FreeKit"
	kit.text = "TAKE FREE KIT"
	kit.tooltip_text = FREE_KIT_HINT
	kit.custom_minimum_size = Vector2(0, 48)
	kit.focus_mode = Control.FOCUS_NONE
	LootUI.style_button(kit)
	kit.pressed.connect(func() -> void:
		close_gear_warning()
		start_with_free_kit())
	buttons.add_child(kit)
	var go := Button.new()
	go.name = "Go"
	go.text = "GO ANYWAY"
	go.custom_minimum_size = Vector2(0, 48)
	go.focus_mode = Control.FOCUS_NONE
	LootUI.style_button(go, 20, HudStyle.HAZARD)
	go.pressed.connect(func() -> void:
		var start := _gear_warning_go
		close_gear_warning()
		start.call())
	buttons.add_child(go)


func close_gear_warning() -> void:
	gear_warning.visible = false
	_gear_warning_go = Callable()


# --- Saving / UI -------------------------------------------------------------------

func _exit_tree() -> void:
	# Done: let it go (as before, nothing holds on to it). Still loading: leave it be, never wait here; the raid's
	# own load of the same map picks it up.
	if _warming != "" and ResourceLoader.load_threaded_get_status(_warming) == ResourceLoader.THREAD_LOAD_LOADED:
		ResourceLoader.load_threaded_get(_warming)


func _queue_save() -> void:
	if not _save_queued:
		_save_queued = true
		save_now.call_deferred()


func save_now() -> void:
	_save_queued = false
	if _leaving:
		return
	# (a job's reward that had no room goes in as soon as you've made some, not only after the next raid)
	if not Quests.rewards_waiting().is_empty():
		var given: Array = Quests.give_rewards(Profile.stash)[0]
		if not given.is_empty():
			_message("%s's reward is in your stash: %s" % [Quests.LIST[given[0]]["name"], Quests.reward_text(given[0])])
	Profile.loadout = Profile.capture_inventory(inventory)
	Profile.save_profile()
	_refresh()


func _refresh() -> void:
	if _money_label == null:
		return
	_money_label.text = ItemDB.money(Profile.money)
	_money_label.tooltip_text = "Raids %d · Extracts %d · Deaths %d · Stash worth %s" % [
		int(Profile.stats["raids"]), int(Profile.stats["extracts"]), int(Profile.stats["deaths"]),
		ItemDB.money(Profile.stash.total_value())]
	_free_kit_button.visible = can_take_free_kit()
	_free_kit_button.text = "TAKE FREE KIT" if Network.main.is_client() or (GameSettings.pvp_stash_on() and Profile.mode == Profile.ONLINE) else "FREE KIT RAID" if GameSettings.is_phone() else "RAID WITH FREE KIT"


## A message under the top bar (the walkable hideout uses it when you use a station).
func show_message(text: String, good := false) -> void:
	_message(text, good)


## `good` = something you bought went through: a green tape with a tick's worth of colour, not the plain one.
func _message(text: String, good := false) -> void:
	if _message_label == null:
		return
	(_message_label.get_theme_stylebox("normal") as StyleBoxFlat).bg_color = HudStyle.LIFE if good else HudStyle.TAPE
	_message_label.text = text
	# Fit the tape to the text (up to 800 px; longer messages wrap), centered under the bar.
	var width := minf(HudStyle.spaced_font(20).get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x + 30.0, MESSAGE_MAX_WIDTH)
	_message_label.custom_minimum_size = Vector2(width, 0)
	_message_label.offset_left = -width * 0.5
	_message_label.offset_right = width * 0.5
	_message_label.modulate.a = 1.0
	if _message_tween != null:
		_message_tween.kill()
	_message_tween = create_tween()
	_message_tween.tween_interval(3.5)
	_message_tween.tween_property(_message_label, "modulate:a", 0.0, 0.6)


## A button at the start of the top bar, before the title (0.21.4: the walkable hideout's way back, owner: the old
## one in the bottom corner covered the equipment).
func add_back_button(text: String, tip: String, on_press: Callable) -> Button:
	var back := Button.new()
	back.name = "BackToHideout"
	back.text = text
	back.tooltip_text = tip
	back.focus_mode = Control.FOCUS_NONE
	LootUI.style_button(back)   # (the other buttons' size: 0.21.16, owner: it was big and awkward)
	back.pressed.connect(on_press)
	_slim(back)
	_top_row.add_child(back)
	_top_row.move_child(back, 0)
	back_button = back
	return back


func _build_top_bar() -> void:
	# Look (0.8.11, "Ammo Can"): a gunmetal strip, the pixel font, money on a brass tag, a hazard-yellow START RAID.
	var bar := PanelContainer.new()
	bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	bar.offset_bottom = 50
	LootUI.skin_panel(bar, 3.0)
	add_child(bar)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 16)
	margin.add_theme_constant_override("margin_right", 16)
	# The buttons sit inside the plate's bevel (its light top edge is 3 px), not over it (0.25.11, owner).
	margin.add_theme_constant_override("margin_top", 4)
	margin.add_theme_constant_override("margin_bottom", 4)
	bar.add_child(margin)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)   # (0.40.44: 18 until TRADERS; it has to fit 1280 wide)
	margin.add_child(row)
	_top_row = row
	_build_menu_dropdown()

	# 0.21.8 (owner: the bar got "too busy"): just the way back and your money on the left, the raid buttons on the
	# right ending in START RAID. Your record is on the money tag's tooltip (and the stats board in the 3D hideout),
	# the stash's worth over the stash, the version small in the bottom corner.
	_version_label = Label.new()
	_version_label.name = "Version"
	_version_label.text = "v%s" % ProjectSettings.get_setting("application/config/version", "?")
	HudStyle.style_label(_version_label, 16, Color(HudStyle.INK, 0.35))
	_version_label.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_version_label.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_version_label.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_version_label.offset_right = -10
	_version_label.offset_bottom = -6
	_version_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_version_label)
	# Money on a brass tag.
	_money_label = Label.new()
	_money_label.name = "Money"
	HudStyle.style_label(_money_label, 30, HudStyle.DEEP)
	_money_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0))
	var tag := StyleBoxFlat.new()
	tag.bg_color = HudStyle.BRASS
	tag.border_color = HudStyle.BRASS_DK
	tag.set_border_width_all(2)
	tag.border_width_bottom = 4
	tag.content_margin_left = 10
	tag.content_margin_right = 10
	_money_label.add_theme_stylebox_override("normal", tag)
	_money_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_money_label.mouse_filter = Control.MOUSE_FILTER_STOP   # (for its tooltip: your record)
	row.add_child(_money_label)
	# OPTIONS with the money, away from the raid buttons (0.24.1, owner: no way back to the settings once in the
	# hideout). Settings, not an action, so it sits on the quiet left side.
	var options_button := Button.new()
	options_button.name = "OptionsButton"
	options_button.text = "OPTIONS"
	options_button.tooltip_text = "Sound, mouse, graphics, tips, replay the tutorial"
	options_button.focus_mode = Control.FOCUS_NONE
	LootUI.style_button(options_button)
	options_button.pressed.connect(func() -> void:
		if options_window.visible:
			close_options()
		else:
			open_options())
	_menu_box.add_child(options_button)
	_build_options_window()
	# CRAFT (0.38.8, owner: "more accessible"): the workbench from the menu, not only by walking to it. Phones have
	# their own CRAFT tab in the nav.
	var craft_button := Button.new()
	craft_button.name = "CraftMenuButton"
	craft_button.text = "CRAFT"
	craft_button.tooltip_text = "The workbench: make things from what's in your stash"
	craft_button.focus_mode = Control.FOCUS_NONE
	craft_button.visible = not GameSettings.is_phone()
	LootUI.style_button(craft_button)
	craft_button.pressed.connect(func() -> void:
		if craft_screen.visible:
			close_trader_screen()
		else:
			open_craft())
	_menu_box.add_child(craft_button)
	# SHOP (0.40.0): your gems beside your money; pressing it opens the battle pass and the shop (account-wide, so it
	# needs the PvP account).
	_shop_button = Button.new()
	_shop_button.name = "ShopButton"
	_shop_button.text = "SHOP"
	_shop_button.tooltip_text = "The battle pass, skins, tokens and gems"
	_shop_button.focus_mode = Control.FOCUS_NONE
	_shop_button.visible = not GameSettings.is_phone()
	_shop_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	LootUI.style_button(_shop_button, 20, GEM_FACE)
	_shop_button.pressed.connect(func() -> void:
		if shop_screen.visible:
			close_trader_screen()
		else:
			show_screen("shop"))
	row.add_child(_shop_button)
	Network.main.account_result.connect(func(_a: String, _ok: bool, _d: Dictionary) -> void: update_shop_button())
	update_shop_button()
	# The SHOP stays on the left with your money; every button that's about playing is past this gap (0.40.69, owner:
	# "the actual game buttons in one spot and then like the shop button in another spot").
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(gap)
	if GameSettings.pvp_stash_on():
		# (0.41.45, owner: the PvE / PvP button was "just weird") Words say which you're in; the button signs you in.
		online_badge = OnlineBadge.new()
		row.add_child(online_badge)
		_account_button = Button.new()
		_account_button.name = "AccountButton"
		_account_button.focus_mode = Control.FOCUS_NONE
		_account_button.pressed.connect(func() -> void:
			if Profile.mode != Profile.ONLINE:
				switch_mode(Profile.ONLINE)   # (signs a remembered account in, else asks)
			elif signin_panel != null and signin_panel.visible:
				signin_panel.visible = false
			else:
				open_signin())
		row.add_child(_account_button)
	# TRADERS (0.40.44, owner: no quick way to them from the menu): their full screen, on the last trader you looked
	# at. Phones have their own TRADERS tab.
	_traders_button = Button.new()
	_traders_button.name = "TradersButton"
	_traders_button.text = "TRADERS"
	_traders_button.tooltip_text = "Buy, sell, repair and quests"
	_traders_button.focus_mode = Control.FOCUS_NONE
	_traders_button.visible = not GameSettings.is_phone()
	_traders_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	LootUI.style_button(_traders_button)
	_traders_button.pressed.connect(func() -> void:
		if trader_screen.visible:
			close_trader_screen()
		else:
			show_screen("traders"))
	row.add_child(_traders_button)
	# Messages are written on a strip of masking tape stuck under the bar (sized to the text, centered; see _message).
	_message_label = Label.new()
	_message_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_message_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_message_label.offset_top = 46
	_message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART  # (long ones wrap, never cut off)
	_message_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# (the HUD's pixel font, spaced for mixed case: the tape font's letters came out unevenly spaced, owner 0.14.13)
	_message_label.add_theme_font_override("font", HudStyle.spaced_font(20))
	_message_label.add_theme_font_size_override("font_size", 20)
	_message_label.add_theme_color_override("font_color", HudStyle.TAPE_INK)
	var tape := StyleBoxFlat.new()
	tape.bg_color = HudStyle.TAPE
	tape.shadow_color = Color(0, 0, 0, 0.45)
	tape.shadow_offset = Vector2(2, 3)
	tape.shadow_size = 1
	tape.content_margin_left = 14
	tape.content_margin_right = 14
	tape.content_margin_top = 3
	tape.content_margin_bottom = 3
	_message_label.add_theme_stylebox_override("normal", tape)
	_message_label.modulate.a = 0.0  # (no message yet: hide the empty tape)
	add_child(_message_label)
	_online_button = Button.new()
	_online_button.text = "ONLINE"
	_online_button.tooltip_text = "Queue into raids with other players, or party up with a friend"
	_online_button.focus_mode = Control.FOCUS_NONE
	LootUI.style_button(_online_button)
	_online_button.pressed.connect(func() -> void:
		if _online_panel.visible:
			_online_panel.visible = false
		elif raid_allowed(true):
			show_online())
	_online_button.visible = not GameSettings.pvp_stash_on()   # (SIGN IN and START RAID do its job)
	row.add_child(_online_button)
	var loadouts_button := Button.new()
	loadouts_button.name = "LoadoutsButton"
	loadouts_button.text = "LOADOUTS"
	loadouts_button.tooltip_text = "Save what you carry as a loadout, and equip a saved one: from your stash first, the rest bought"
	loadouts_button.focus_mode = Control.FOCUS_NONE
	LootUI.style_button(loadouts_button)
	loadouts_button.pressed.connect(func() -> void:
		if _loadouts_panel.visible:
			_loadouts_panel.visible = false
		else:
			open_loadouts())
	_menu_box.add_child(loadouts_button)
	# BUTTON GUIDE (0.41.69): the tutorial's quick look at what everything here is, any time.
	var guide_button := Button.new()
	guide_button.name = "ButtonGuide"
	guide_button.text = "BUTTON GUIDE"
	guide_button.tooltip_text = "What everything on this screen does, one thing at a time"
	guide_button.focus_mode = Control.FOCUS_NONE
	LootUI.style_button(guide_button)
	guide_button.pressed.connect(func() -> void: start_tour.call_deferred())
	_menu_box.add_child(guide_button)
	if AppTest.on():
		var test_button := UiKit.menu_button("HELP TEST THE APP", func() -> void: AppTest.open(self), HudStyle.EXTRACT)
		test_button.name = "AppTestButton"
		_menu_box.add_child(test_button)
	for item: Node in _menu_box.get_children():
		(item as Button).pressed.connect(close_menu_dropdown)
	# The free kit on the bar itself, in green, by MENU (0.40.27, owner: "a really big button that's hidden"). Only
	# there while you can take it (nothing on you).
	_free_kit_button = Button.new()
	_free_kit_button.name = "FreeKitButton"
	_free_kit_button.text = "RAID WITH FREE KIT"
	_free_kit_button.tooltip_text = FREE_KIT_HINT
	_free_kit_button.focus_mode = Control.FOCUS_NONE
	_free_kit_button.pressed.connect(start_with_free_kit)
	LootUI.style_button(_free_kit_button, 20, FREE_KIT_FACE)
	row.add_child(_free_kit_button)
	_menu_button = Button.new()
	_menu_button.name = "MenuButton"
	_menu_button.text = "MENU"
	_menu_button.tooltip_text = "Options, the workbench and saved loadouts"
	_menu_button.focus_mode = Control.FOCUS_NONE
	LootUI.style_button(_menu_button)
	_menu_button.pressed.connect(func() -> void:
		if _menu_layer.visible:
			close_menu_dropdown()
		else:
			open_menu_dropdown())
	row.add_child(_menu_button)
	# Who you raid as (0.39, owner: pick your character before the raid, like an agent): a button by START RAID.
	character_button = Button.new()
	character_button.name = "CharacterButton"
	character_button.tooltip_text = "The character you raid as: pick another, unlock more, spend points"
	character_button.focus_mode = Control.FOCUS_NONE
	LootUI.style_button(character_button)
	character_button.pressed.connect(func() -> void: show_screen("characters"))
	row.add_child(character_button)
	update_character_button()
	_map_button = Button.new()
	_map_button.name = "MapButton"
	_map_button.tooltip_text = "Open the war table's map and pick where you raid"
	_map_button.focus_mode = Control.FOCUS_NONE
	LootUI.style_button(_map_button)
	_map_button.pressed.connect(open_map_select)
	row.add_child(_map_button)
	map_select = MapSelect.new()
	map_select.name = "MapSelect"
	map_select.visible = false
	map_select.picked.connect(pick_map)
	map_select.go.connect(press_map_go)
	add_child(map_select)
	_raid_button = Button.new()
	_raid_button.name = "RaidButton"
	_raid_button.text = "START RAID"
	_raid_button.custom_minimum_size = Vector2(150, 0)
	_raid_button.focus_mode = Control.FOCUS_NONE
	LootUI.style_button(_raid_button, 30, HudStyle.HAZARD)
	_raid_button.pressed.connect(press_start_raid)
	row.add_child(_raid_button)
	_order_top_bar(row)
	for item: Node in row.get_children():
		if item is Button:
			_slim(item)
	_update_raid_button()


## The bar's order (0.41.24, owner: it "doesn't make sense where they are"). Three groups with a gap between them, read
## left to right: where you can go and what you own (MENU, money, SHOP), getting ready (TRADERS, who you raid as), then
## the raid (the free kit, PvE or PvP and its account, the map, START RAID last).
func _order_top_bar(row: HBoxContainer) -> void:
	var second := Control.new()
	second.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	second.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(second)
	var gap: Control = null
	for child: Node in row.get_children():
		if not child is Button and not child is Label and child != second:
			gap = child
	var order: Array = [_menu_button, _money_label, _shop_button, gap, _traders_button, character_button, second, _free_kit_button,
		online_badge, _account_button, _online_button, _map_button, _raid_button]
	var at := 0
	for item: Control in order:
		if item != null:
			row.move_child(item, at)
			at += 1
			if item is Button:
				item.size_flags_vertical = Control.SIZE_FILL   # (all as tall as each other)


## Less padding on a top bar button, so the whole bar fits 1280 wide with TRADERS on it (0.40.44).
static func _slim(button: Button) -> void:
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		if button.has_theme_stylebox_override(state):
			var box := button.get_theme_stylebox(state)
			box.content_margin_left = 9
			box.content_margin_right = 9


## The top bar's MENU list: built empty, filled by _build_top_bar, shown under the MENU button.
func _build_menu_dropdown() -> void:
	_menu_layer = Control.new()
	_menu_layer.name = "MenuDropdown"
	_menu_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_menu_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	_menu_layer.visible = false
	_menu_layer.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed:
			close_menu_dropdown())
	_menu_panel = PanelContainer.new()
	LootUI.skin_panel(_menu_panel, 3.0)
	_menu_layer.add_child(_menu_panel)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 8)
	_menu_panel.add_child(margin)
	_menu_box = VBoxContainer.new()
	_menu_box.add_theme_constant_override("separation", 6)
	margin.add_child(_menu_box)
	add_child.call_deferred(_menu_layer)   # (after the bar and the screens, so it draws over them)


## The button guide (MenuTour), over your gear screen.
func start_tour() -> void:
	end_tour()
	close_windows()
	show_screen("gear")
	tour = MenuTour.new(self)
	tour.finished.connect(func() -> void: tour = null)
	add_child(tour)


func end_tour() -> void:
	if tour != null:
		tour.finish()


func open_menu_dropdown() -> void:
	_refresh()
	_menu_layer.visible = true
	_menu_layer.move_to_front()   # (over any window that's open)
	_menu_panel.reset_size()
	var x := minf(_menu_button.global_position.x, get_viewport_rect().size.x - _menu_panel.size.x - 4.0)
	_menu_panel.position = Vector2(maxf(x, 4.0), _menu_button.global_position.y + _menu_button.size.y + 6.0)


func close_menu_dropdown() -> void:
	if _menu_layer != null:
		_menu_layer.visible = false


## The gem counter by the money: your gems when signed in to PvP, else SHOP.
func update_shop_button() -> void:
	if _shop_button == null:
		return
	var wallet: Dictionary = Network.main.wallet
	_shop_button.text = "%d GEMS" % int(wallet.get("gems", 0)) if Network.main.signed_in() and not wallet.is_empty() else "SHOP"


## The character button's text: who you raid as.
func update_character_button() -> void:
	if character_button != null:
		character_button.text = "AS " + str(Characters.LIST[str(Profile.characters.get("selected", "vega"))]["name"])


## START RAID: a solo raid from the PvE stash; from the PvP stash, the queue and party panel (signing in first).
func press_start_raid() -> void:
	if GameSettings.pvp_stash_on() and Profile.mode == Profile.ONLINE:
		if _online_panel.visible:
			_online_panel.visible = false
		elif raid_allowed(true):
			show_online()
		return
	if not raid_allowed(false):
		return
	confirm_raid(func() -> void:
		Network.main.go_offline()  # START RAID is always solo (against the AI), so leave online play.
		start_raid())


## The map we'd raid on now (an index into RaidMap.MAPS): in a party online, the leader's choice; else our own.
func map_index() -> int:
	var net := Network.main
	if net.is_client() and not net.is_leader:
		return clampi(net.party_map, 0, RaidMap.MAPS.size() - 1)
	for k in RaidMap.MAPS.size():
		if RaidMap.MAPS[k][1] == RaidMap.scene_path:
			return k
	return 0


## The MAP button (0.33.9, owner): the war table's big map, to pick the raid's map on.
func open_map_select() -> void:
	UISounds.play(self, UISounds.CLICK, -12.0)
	var note := _map_note()
	map_select.open(map_index(), note == "", note)
	_update_map_go()


## What the war table's big button does right now: START RAID solo, the queue online.
func _update_map_go() -> void:
	if map_select == null or not map_select.visible:
		return
	var net := Network.main
	var pvp := GameSettings.pvp_stash_on() and Profile.mode == Profile.ONLINE
	if not pvp and not net.is_client():
		map_select.set_go("START RAID", "Solo, against the AI", true)
	elif not net.is_client() or (pvp and not net.signed_in()):
		map_select.set_go("SIGN IN TO QUEUE", "PvP raids need your account", true)
	elif not net.is_leader:
		map_select.set_go("IN QUEUE" if net.queued else "WAITING", "Your party's leader starts the queue.", false)
	elif net.queued:
		map_select.set_go("LEAVE QUEUE", _queue_line(), true, true)
	else:
		map_select.set_go("QUEUE", "%d player%s in the queue right now" % [net.queue_waiting, "" if net.queue_waiting == 1 else "s"], true)


## The war table's big button (0.41.24, owner: "queue straight from there"). The map stays up while you're in the queue.
func press_map_go() -> void:
	var net := Network.main
	if not net.is_client() or (GameSettings.pvp_stash_on() and not net.signed_in()):
		press_start_raid()   # (solo: "are you sure?" first; PvP: the sign-in panel)
		if signin_panel != null and signin_panel.visible:
			map_select.close()
			signin_panel.move_to_front()
	elif not net.is_leader:
		return
	elif net.queued:
		net.set_queued(false)
	else:
		_send_map()
		check_gear(net.set_queued.bind(true))


## Why the map can't be changed right now ("" = it can).
func _map_note() -> String:
	var net := Network.main
	if net.is_client() and not net.is_leader:
		return "Your party's leader picks the map."
	if net.is_client() and net.queued:
		return "Leave the queue to change the map."
	return ""


## A map picked on the war table: it's ours for solo raids, and our party's online (we're its leader).
func pick_map(index: int) -> void:
	RaidMap.scene_path = RaidMap.MAPS[clampi(index, 0, RaidMap.MAPS.size() - 1)][1]
	_send_map()
	_update_raid_button()
	if warm_picked_map:
		_warm_raid()


## Online: tells the server our map if we lead the party and it has another (also after connecting or a new party).
func _send_map() -> void:
	var net := Network.main
	if net.is_client() and net.is_leader and not net.queued and RaidMap.scene_path != "" and net.party_map != map_index():
		net.set_map(map_index())


## What START RAID says: in PvP, where you are in the queue.
func _update_raid_button() -> void:
	if _map_button != null:
		var online := GameSettings.pvp_stash_on() and Profile.mode == Profile.ONLINE
		_map_button.visible = true
		_map_button.text = "MAP"
	if _pvp_cover != null:
		_pvp_cover.visible = Profile.mode == Profile.ONLINE and not Network.main.signed_in()
	if _account_button != null:
		_update_account_button()
	if _raid_button == null:
		return
	var queue := GameSettings.pvp_stash_on() and Profile.mode == Profile.ONLINE and Network.main.is_client() and Network.main.queued
	_raid_button.text = online_status() if queue else "START RAID"
	# (0.33.9, owner) the button says which map you're on (not on the smoke test's built-in map, which has no name)
	if RaidMap.scene_path != "":
		_raid_button.text += ": " + String(RaidMap.MAPS[map_index()][0])
	_raid_button.tooltip_text = ("Queue into a raid with other players, or party up with a friend"
		if GameSettings.pvp_stash_on() and Profile.mode == Profile.ONLINE else "Head out on a solo raid against the AI")


## SIGN IN (or GO ONLINE when this device remembers you) stands out; signed in it's a quiet ACCOUNT, where PLAY OFFLINE is.
func _update_account_button() -> void:
	var signed: bool = Profile.mode == Profile.ONLINE and Network.main.signed_in()
	var text := "ACCOUNT" if signed else "GO ONLINE" if Profile.mode != Profile.ONLINE and not SessionStore.read().is_empty() else "SIGN IN"
	if text == _account_button.text:
		return
	_account_button.text = text
	_account_button.tooltip_text = "Play offline, sign out, download your data or delete your account" if signed \
		else "Play online with others (PvP). It has its own stash, saved on the server."
	LootUI.style_button(_account_button, 20, HudStyle.FACE if signed else UiKit.TOKEN_TEAL)
	_slim(_account_button)


func _build_options_window() -> void:
	options_window = PanelContainer.new()
	options_window.name = "Options"
	LootUI.skin_panel(options_window)
	options_window.set_anchors_preset(Control.PRESET_CENTER)
	options_window.custom_minimum_size = Vector2(960, 600)
	options_window.position = Vector2(-480, -280)
	options_window.visible = false
	add_child(options_window)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 20)
	options_window.add_child(margin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	margin.add_child(box)
	var head := HBoxContainer.new()
	box.add_child(head)
	var title := Label.new()
	title.text = "OPTIONS"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	HudStyle.style_label(title, 40)
	head.add_child(title)
	var close := Button.new()
	close.text = "CLOSE"
	close.focus_mode = Control.FOCUS_NONE
	close.custom_minimum_size = Vector2(120, 44)
	LootUI.style_button(close, 20)
	close.pressed.connect(close_options)
	head.add_child(close)
	_options_scroll = ScrollContainer.new()
	_options_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_options_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(_options_scroll)


## Opens OPTIONS, its rows filled fresh (so they show the settings as they are now).
func open_options() -> void:
	var scroll := _options_scroll
	for child in scroll.get_children():
		scroll.remove_child(child)
		child.queue_free()
	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 14)
	UiKit.scroll_inset(scroll).add_child(body)
	OptionsPage.build(body, func() -> void:
		close_options()
		replay_tutorial.emit())
	options_window.visible = true
	options_window.move_to_front()


func close_options() -> void:
	options_window.visible = false


## START RAID was pressed and the raid is on its way in.
func raid_loading() -> bool:
	return _loading != null


## Out to the main screen, or out of the game: everything saved, and PvP signed out of for now (the main screen's PLAY signs
## back in; the mode played last stays picked).
func leave_for_title() -> void:
	save_now()
	Network.main.go_offline()
	if Profile.mode == Profile.ONLINE:
		Profile.use_solo()
		Profile.save_profile()
	_leaving = true   # (the stash on screen isn't Profile's any more: never save it over the other one)


## Closes the small windows over the menu: OPTIONS, LOADOUTS, the ask before a raid, the hand-in, the war table's map
## and the MENU list (sign-in and the party panel stay: one can be showing a recovery code, the other your queue).
## False if none was open.
func close_windows() -> bool:
	if purchase.escape():
		return true
	var closed := false
	for window: Control in [options_window, _loadouts_panel, gear_warning, hand_in_window, map_select, _menu_layer]:
		if window != null and window.visible:
			window.visible = false
			closed = true
	_gear_warning_go = Callable()
	return closed


## Escape closes whatever window is open, as on the main screen.
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and is_visible_in_tree() and close_windows():
		get_viewport().set_input_as_handled()


# --- PvE / PvP (Stash update, 0.31) --------------------------------------------------

## A solo raid only from the PvE stash, an online one only from the PvP stash (plan §4.4): gear from one stash
## must never go into the other's raids. With the switch hidden (until accounts are live) both share today's one stash.
## PvP raids need a signed-in account.
func raid_allowed(online: bool) -> bool:
	if not GameSettings.pvp_stash_on():
		return true
	if online and Profile.mode != Profile.ONLINE:
		# ONLINE from the PvE stash (owner, 2026-11-06): go to PvP, sign in, then the PvP stash and the queue.
		_open_online_after_signin = true
		switch_mode(Profile.ONLINE)
		return false
	if not online and Profile.mode == Profile.ONLINE:
		_message("Solo raids are played offline: press ACCOUNT, then PLAY OFFLINE.")
		return false
	if online and not Network.main.signed_in():
		_open_online_after_signin = true
		open_signin()
		return false
	return true


## The game closed or crashed in a raid (0.40.63): a PvP one means signing in, where the server asks (_ask_pvp_rejoin); a
## solo one is asked here.
func _offer_rejoin() -> void:
	if _loading != null or rejoin_panel.visible or Profile.mode != Profile.SOLO or Network.main.is_client():
		return
	if GameSettings.pvp_stash_on() and SessionStore.raid_noted():
		SessionStore.note_raid(false)
		switch_mode(Profile.ONLINE)
		rejoin_asked.emit()
		return
	var saved := SoloRaid.read()
	if saved.is_empty():
		return
	var map := ""
	for m: Array in RaidMap.MAPS:
		if m[1] == saved["map"]:
			map = String(m[0]).capitalize()
	var left := ceili(saved["time_left"])
	rejoin_panel.ask("The game closed during your solo raid on %s, with %d:%02d left on the clock. Go back in where you were, with everything you had on you. If you give up, you lose it, as if you'd left the raid." % [map, left / 60, left % 60],
		0.0, func() -> void:
			RaidMap.scene_path = saved["map"]
			SoloRaid.returning = saved
			start_raid(),
		func() -> void:
			SoloRaid.clear()
			Profile.loadout = Profile.death_loadout(saved["loadout"])
			Profile.save_profile()
			_reload_stash()
			_message("You gave up the raid: what you carried is lost."))
	rejoin_asked.emit()


## The server still has our character in a PvP raid (0.40.63).
func _ask_pvp_rejoin(data: Dictionary) -> void:
	var token := str(data.get("token", ""))
	signin_panel.visible = false
	rejoin_panel.ask("Your character is still in your PvP raid, and can be shot while you're gone. Go back in where you were, with everything you had on you. If you give up, you lose it, as if you'd left the raid.",
		maxf(float(data.get("left", 0.0)), 1.0),
		func() -> void:
			_going_back = true
			_message("Getting you back in...")
			_account_action("resume", {"token": token, "rejoin": true, "fresh": true, "take_over": true}),
		func() -> void: _account_action("resume", {"token": token, "take_over": true}))
	rejoin_asked.emit()


## Changes stash. Never mid-queue: switching leaves online play (plan §4.4). PvP shows the stash the server keeps
## once signed in (a remembered session signs in by itself); until then a preview of the PvP starter stash, never
## saved, under the sign-in panel.
func switch_mode(to: String) -> void:
	if to == Profile.mode:
		return
	GameSettings.set_play_mode(to)   # (the main screen opens on the mode played last)
	Profile.loadout = Profile.capture_inventory(inventory)
	Profile.save_profile()   # (PvP and signed in: the last change goes to the server)
	if to == Profile.ONLINE:
		Profile.use_online(Profile.pvp_start_data())
	else:
		Network.main.go_offline()
		Profile.use_solo()
	Profile.save_profile()
	_reload_stash()
	if to == Profile.ONLINE:
		_message("Online (PvP): this stash is saved on the server")
		var session := SessionStore.read()
		if not session.is_empty():
			_account_action("resume", {"token": session["token"]})
		else:
			open_signin()
	else:
		if signin_panel != null:
			signin_panel.visible = false
		_message("Offline (PvE): this stash is saved on this device")
		_offer_rejoin()


## Shows whichever stash Profile now holds: the loadout on you, the stash grid, the money and the switch.
func _reload_stash() -> void:
	# (the loadout going on fires `changed`: not a change to save)
	inventory.changed.disconnect(_queue_save)
	Profile.apply_inventory(inventory, Profile.loadout)
	inventory.changed.connect(_queue_save)
	screen.open_stash(Profile.stash)
	screen.show_look()          # (each stash has its own characters, 0.39)
	update_character_button()
	if not Profile.stash.changed.is_connected(_queue_save):
		Profile.stash.changed.connect(_queue_save)
	if online_badge != null:
		online_badge.refresh()
	_update_raid_button()
	_fill_trader()
	_refresh()


## The server sent our PvP profile (signed in, or a raid's result): show it.
func _show_online_profile() -> void:
	var net := Network.main
	if Profile.mode != Profile.ONLINE or not net.signed_in() or net.online_profile.is_empty():
		return
	Profile.use_online(net.online_profile)
	_reload_stash()
	_find_box_item()


# --- PvP sign-in (plan §8, §10) --------------------------------------------------------

const ACCOUNT_ERRORS := {
	"bad_login": "Wrong username or password.",
	"locked": "Too many tries. Try again in 15 minutes.",
	"in_use": "This account is playing in another tab or on another device.",
	"bad_username": "Usernames are 3 to 20 letters, numbers, dots, dashes or underscores.",
	"username_taken": "That username is taken.",
	"weak_password": "Passwords need at least 10 characters.",
	"common_password": "That password is too easy to guess.",
	"bad_recovery": "That username and recovery code don't match.",
	"no_accounts": "PvP accounts aren't on yet on this server.",
	"unavailable": "PvP is unavailable right now. PvE still works.",
	"taken_over": "You signed in somewhere else, so you were signed out here.",
	"in_raid": "Not during a raid.",
	"bad_session": "Please sign in again.",
	"bad_password": "Wrong password.",
	"same_username": "That's already your username.",
	"steam_off": "Steam sign-in isn't switched on yet. Use your username and password.",
	"bad_steam": "Steam couldn't confirm who you are. Try again.",
	"no_steam": "Steam isn't answering. Is Steam running?",
	"steam_taken": "That Steam account is already linked to another Bloxov account.",
	"bad_wallet": "Your wallet couldn't be read. Please sign in again. If it keeps happening, tell us.",
	"bad_profile": "Your PvP save couldn't be read. Please sign in again. If it keeps happening, tell us.",
	"conflict": "Your PvP save changed somewhere else (another tab or device). Sign in again to load the latest.",
	"not_enough": "Not enough for that.",
	"no_account": "That account doesn't exist any more. Please sign in again.",
	"rename_wait": "You changed your username recently. Try again later.",
	"steam_not_linked": "No Bloxov account is linked to this Steam account yet.",
	"banned": "This account is banned.",
	"deleted": "This account is waiting to be deleted.",
	"bad_item": "That item isn't available.",
	"not_tester": "That's for test accounts only.",
	"busy": "One moment, still working on the last thing.",
}
const GENERIC_ACCOUNT_ERROR := "Something went wrong. Please try again in a moment."

var _signin_page := "sign_in"
## ONLINE was pressed before signing in: open the ONLINE panel once signed in.
var _open_online_after_signin := false
var _signin_fields := {}
var _signin_title: Label
var _signin_box: VBoxContainer
## The last sign-in sent (for TAKE OVER HERE / CANCEL DELETION, which send it again with a flag).
var _last_account := []
## The signed-in PvP account has a Steam account linked (0.39.43: LINK STEAM or UNLINK STEAM on the account page).
var _steam_linked := false


## PLAY PvP on the main screen: over to PvP, which signs a remembered account in by itself and otherwise shows the
## sign-in panel ("steam": asks Steam straight away).
func sign_in_from_title(how: String) -> void:
	if not GameSettings.pvp_stash_on():
		return
	var session := SessionStore.read()
	if Profile.mode != Profile.ONLINE:
		switch_mode(Profile.ONLINE)
	elif not Network.main.signed_in():
		if not session.is_empty():
			_account_action("resume", {"token": session["token"]})
		else:
			open_signin()
	if how == "steam" and session.is_empty() and not Network.main.signed_in():
		_press_steam("steam_sign_in")


## The sign-in panel: signed in, it's the account page (sign out, delete).
func open_signin() -> void:
	if signin_panel == null:
		return
	_signin_note.text = ""
	_show_signin_page("account" if Network.main.signed_in() else "sign_in")
	signin_panel.visible = true
	signin_panel.move_to_front()


## Sends a sign-in action, connecting first if need be (the name in the ONLINE panel is the name others see).
func _account_action(action: String, fields: Dictionary) -> void:
	var net := Network.main
	if action in ["sign_in", "sign_up", "resume", "recover", "steam_sign_in", "steam_sign_up"]:
		_last_account = [action, fields]
	if signin_panel != null and action != "resume":
		_signin_note.text = "Connecting..." if not net.is_client() else "..."
	if not net.is_client():
		net.go_online(ServerAddress.current(), _name_edit.text if _name_edit != null else "")
	net.account(action, fields)


func _on_account(action: String, ok: bool, data: Dictionary) -> void:
	if signin_panel == null or (data.get("rejoin") == true and data.get("fresh") != true):   # (back in the raid we're loading: the kit we have stays)
		return
	_update_raid_button.call_deferred()   # (ACCOUNT / SIGN IN on the bar)
	if action in ["wallet", "pass_buy", "pass_claim", "shop_buy", "stash_gems", "test_gems"]:
		return   # (the SHOP's own, ShopScreen)
	if ok and action == "export":
		var name := "bloxov-pvp-data-%s.json" % Network.main.account_name
		SaveBackup.save_text(self, JSON.stringify(data, "  "), name, func(line: String) -> void: _signin_note.text = line)
		return
	if ok and data.has("steam_linked"):
		_steam_linked = data["steam_linked"] == true
	if action in ["steam_link", "steam_unlink"]:
		_show_signin_page("account")
		_signin_note.text = str(ACCOUNT_ERRORS.get(str(data.get("error", "")), GENERIC_ACCOUNT_ERROR)) \
			if not ok else ("Steam is linked: SIGN IN WITH STEAM now opens this account." if _steam_linked else "Steam is unlinked.")
		return
	if not ok and data.get("error") == "steam_not_linked":
		_show_signin_page("steam_new")
		return
	if not ok and data.get("error") == "raid_waiting":
		if SessionStore.wants_remember():
			SessionStore.save(str(data.get("token", "")), str(data.get("username", "")))
		_ask_pvp_rejoin(data)
		return
	if ok and data.get("token") is String and SessionStore.wants_remember():
		SessionStore.save(data["token"], str(data.get("username", "")))
	if ok and data.has("profile"):
		_show_online_profile()
		if data.get("recovery_code") is String:
			_show_recovery_code(data["recovery_code"])
		else:
			signin_panel.visible = false
			if not data.get("moved", false):   # (0.41.83: sent on to another of our servers: nothing to say)
				_message("Signed in as %s" % data.get("username", "") if not data.get("gave_up", false) else "You gave up the raid: what you carried is lost.")
			if _going_back and data.get("rejoin") != true:
				_message("The raid ended without you: what you carried is lost.")
			_going_back = false
			if _open_online_after_signin:
				show_online()
		_open_online_after_signin = false
		_refresh_online()
		return
	if action == "rename":
		_on_renamed(ok, data)
		return
	if ok and action in ["sign_out", "delete"]:
		_steam_linked = false
	if ok and action == "sign_out":
		SessionStore.clear()
		_show_signin_page("sign_in")
		_signin_note.text = "Signed out."
		return
	if ok and action == "delete":
		SessionStore.clear()
		_show_signin_page("sign_in")
		_signin_note.text = "Your PvP account will be deleted on %s. Sign in before then to cancel. Your PvE stash is safe." % str(data.get("delete_on", "")).left(10)
		return
	var error := str(data.get("error", ""))
	if error == "bad_session":
		SessionStore.clear()
	if action == "resume" and error == "bad_session":
		open_signin()
		return
	if action == "signed_out":
		SessionStore.clear()
		open_signin()
	if not signin_panel.visible:
		open_signin()
	var text: String = ACCOUNT_ERRORS.get(error, GENERIC_ACCOUNT_ERROR)
	if error == "banned":
		var until := str(data.get("until", ""))
		text = "This account is banned %s." % ("for good" if until.begins_with("9999") else "until " + until.left(10))
		text += " " + NetGuard.APPEAL_TEXT
	elif error == "deleted":
		text = "This account will be deleted on %s." % str(data.get("delete_on", "")).left(10)
	_signin_note.text = text
	var again := _signin_box.get_node_or_null("Again") as Button   # (only on the sign-in page)
	if again != null:
		again.visible = error in ["in_use", "deleted"]
		again.text = "CANCEL DELETION" if error == "deleted" else "TAKE OVER HERE"


## CHANGE USERNAME's answer (0.36.27): stays on the account page either way.
func _on_renamed(ok: bool, data: Dictionary) -> void:
	if ok:
		var kept := SessionStore.read()
		if not kept.is_empty():
			SessionStore.save(str(kept["token"]), Network.main.account_name)
		_show_signin_page("account")
		_signin_note.text = "Your username is now %s. Sign in with it from now on." % Network.main.account_name
		return
	var error := str(data.get("error", ""))
	_signin_note.text = ACCOUNT_ERRORS.get(error, GENERIC_ACCOUNT_ERROR)
	if error == "rename_wait":
		_signin_note.text = "You can change your username again on %s." % str(data.get("next_change", "")).left(10)


func _show_recovery_code(code: String) -> void:
	_show_signin_page("code")
	_signin_fields["code_label"].text = code
	_signin_note.text = ""


## Lays out one page of the sign-in panel: "sign_in", "recover", "code" (the recovery code, once), "account",
## "rename" (CHANGE USERNAME), "steam_new" (the Steam version: a Steam account with no PvP account linked yet).
func _show_signin_page(page: String) -> void:
	_signin_page = page
	for child in _signin_box.get_children():
		child.queue_free()
		_signin_box.remove_child(child)
	_signin_fields.clear()
	var hint := func(text: String) -> void:
		var label := Label.new()
		label.text = text
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.modulate = Color(1, 1, 1, 0.7)
		_signin_box.add_child(label)
	var edit := func(id: String, placeholder: String, secret: bool, longest: int) -> LineEdit:
		var box := LineEdit.new()
		box.name = id
		box.placeholder_text = placeholder
		box.secret = secret
		box.max_length = longest
		_style_edit(box, func(line: String) -> void: _signin_note.text = line)
		_signin_fields[id] = box
		if not TouchInput.active or id == "Confirm" and page == "account":   # (that one is typed on purpose)
			_signin_box.add_child(box)
			return box
		var row := HBoxContainer.new()   # (touch screens: a PASTE button beside it)
		row.add_theme_constant_override("separation", 8)
		_signin_box.add_child(row)
		box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(box)
		row.add_child(TextPaste.button(box))
		return box
	var tick := func(id: String, text: String, on: bool) -> CheckBox:
		var check := CheckBox.new()
		check.name = id
		check.text = text
		check.button_pressed = on
		PauseMenuStyle.style_big_check(check)
		_signin_box.add_child(check)
		return check
	var button := func(id: String, text: String, hazard: bool, on_press: Callable) -> Button:
		var b := Button.new()
		b.name = id
		b.text = text
		b.custom_minimum_size = Vector2(0, 44)   # (a finger-sized target on phones)
		LootUI.style_button(b, 24 if hazard else 20, HudStyle.HAZARD if hazard else HudStyle.FACE)
		b.pressed.connect(on_press)
		_signin_box.add_child(b)
		return b
	match page:
		"sign_in":
			_signin_title.text = "PvP · SIGN IN"
			hint.call("PvP is online and uses a separate stash saved on the server. Your current stash is now your PvE stash. PvP starts fresh with a starter kit.")
			if SteamBuild.running():   # (the Steam version, 0.39.43)
				button.call("Steam", "SIGN IN WITH STEAM", true, _press_steam.bind("steam_sign_in"))
			var user: LineEdit = edit.call("Username", "Username", false, 20)
			user.text = str(SessionStore.read().get("username", ""))
			var password: LineEdit = edit.call("Password", "Password (10+ characters)", true, 128)
			password.text_submitted.connect(func(_t: String) -> void: _press_sign_in("sign_in", false))
			var remember: CheckBox = tick.call("Remember", "Remember me on this device", SessionStore.wants_remember())
			remember.toggled.connect(SessionStore.set_remember)
			button.call("SignIn", "SIGN IN", true, _press_sign_in.bind("sign_in", false))
			button.call("Again", "TAKE OVER HERE", false, func() -> void:
				if _last_account.is_empty():
					return
				var fields: Dictionary = _last_account[1].duplicate()
				fields["take_over"] = true
				fields["cancel_delete"] = true
				_account_action(_last_account[0], fields))
			_signin_box.get_node("Again").visible = false
			button.call("SignUp", "CREATE ACCOUNT", false, func() -> void:
				_signin_note.text = ""
				_show_signin_page("sign_up"))
			button.call("Forgot", "FORGOT PASSWORD?", false, func() -> void:
				_signin_note.text = ""
				_show_signin_page("recover"))
			button.call("Offline", "PLAY OFFLINE (PvE)", false, switch_mode.bind(Profile.SOLO))
		"sign_up":
			_signin_title.text = "PvP · CREATE ACCOUNT"
			if PhoneApp.separate_note() != "":
				hint.call(PhoneApp.separate_note())
			hint.call("No email needed. Pick a username and a password of 10 or more characters; you'll get a recovery code to keep.")
			edit.call("Username", "Username (3-20 letters, numbers, _ . -)", false, 20)
			edit.call("Password", "Password (10+ characters)", true, 128)
			var confirm: LineEdit = edit.call("Confirm", "Confirm password", true, 128)
			confirm.text_submitted.connect(func(_t: String) -> void: _press_sign_in("sign_up", false))
			var remember: CheckBox = tick.call("Remember", "Remember me on this device", SessionStore.wants_remember())
			remember.toggled.connect(SessionStore.set_remember)
			button.call("Create", "CREATE ACCOUNT", true, _press_sign_in.bind("sign_up", false))
			button.call("Back", "BACK", false, func() -> void:
				_signin_note.text = ""
				_show_signin_page("sign_in"))
		"steam_new":
			# SIGN IN WITH STEAM found no account for this Steam account (0.39.43).
			_signin_title.text = "PvP · STEAM"
			hint.call("This Steam account isn't linked to a Bloxov PvP account yet. Pick a username to make a new one. You'll get a recovery code: with it you can set a password and play on the website too.")
			var steam_user: LineEdit = edit.call("Username", "Username (3-20 letters, numbers, _ . -)", false, 20)
			steam_user.text_submitted.connect(func(_t: String) -> void: _press_steam("steam_sign_up"))
			button.call("Create", "CREATE ACCOUNT WITH STEAM", true, _press_steam.bind("steam_sign_up"))
			hint.call("Already have a PvP account? Sign in with your username and password, then press LINK STEAM on your account page.")
			button.call("Back", "BACK", false, func() -> void:
				_signin_note.text = ""
				_show_signin_page("sign_in"))
		"recover":
			_signin_title.text = "PvP · NEW PASSWORD"
			hint.call("Your recovery code was shown once when you made your account. With it you can set a new password. Without it (and with no email added), the PvP account can't be got back. Your PvE stash is never affected.")
			hint.call("Use the username you signed up with, not the name other players see in the game.")
			edit.call("Username", "Username", false, 20)
			edit.call("Code", "Recovery code (XXXX-XXXX-XXXX)", false, 20)
			edit.call("Password", "New password (10+ characters)", true, 128)
			edit.call("Confirm", "Confirm new password", true, 128)
			button.call("Reset", "SET NEW PASSWORD", true, _press_sign_in.bind("recover", false))
			button.call("Back", "BACK", false, func() -> void: _show_signin_page("sign_in"))
		"code":
			_signin_title.text = "YOUR RECOVERY CODE"
			hint.call("Write this down somewhere safe. It's the only way back into your PvP account if you forget your password, and it won't be shown again.")
			var code := Label.new()
			HudStyle.style_label(code, 30, HudStyle.HAZARD)
			code.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			_signin_box.add_child(code)
			_signin_fields["code_label"] = code
			var saved: CheckBox = tick.call("Saved", "I saved it", false)
			var done: Button = button.call("Done", "DONE", true, func() -> void:
				signin_panel.visible = false
				show_online()   # (a new account: straight on to the queue)
				_message("Signed in as %s" % Network.main.account_name))
			done.disabled = true
			saved.toggled.connect(func(on: bool) -> void: done.disabled = not on)
		"rename":
			_signin_title.text = "PvP · CHANGE USERNAME"
			hint.call("Change the username you sign in with. You can do this once every 30 days. Your stash and everything else stay, and others never see your username.")
			edit.call("NewName", "New username (3-20 letters, numbers, _ . -)", false, 20)
			var rename_password: LineEdit = edit.call("RenamePassword", "Your password", true, 128)
			rename_password.text_submitted.connect(func(_t: String) -> void: _press_rename())
			button.call("Rename", "CHANGE USERNAME", true, _press_rename)
			button.call("Back", "BACK", false, func() -> void:
				_signin_note.text = ""
				_show_signin_page("account"))
		"account":
			_signin_title.text = "PvP ACCOUNT"
			hint.call("Signed in as %s. Others see the name in the ONLINE panel, never your username." % Network.main.account_name)
			button.call("Offline", "PLAY OFFLINE (PvE)", false, switch_mode.bind(Profile.SOLO))
			button.call("SignOut", "SIGN OUT", false, func() -> void: _account_action("sign_out", {}))
			button.call("Export", "DOWNLOAD MY PvP DATA", false, func() -> void: _account_action("export", {}))
			button.call("ChangeName", "CHANGE USERNAME", false, func() -> void:
				_signin_note.text = ""
				_show_signin_page("rename"))
			if SteamBuild.running():
				if _steam_linked:
					button.call("SteamLink", "UNLINK STEAM", false, func() -> void: _account_action("steam_unlink", {}))
				else:
					button.call("SteamLink", "LINK STEAM", false, _press_steam.bind("steam_link"))
			hint.call("Deleting your PvP account removes its stash, money, loadout, stats, traders and quests after 30 days (sign in before then to cancel). Your PvE stash stays. Type DELETE to confirm.")
			var confirm: LineEdit = edit.call("Confirm", "DELETE", false, 6)
			var delete: Button = button.call("Delete", "DELETE PvP ACCOUNT", false, func() -> void:
				_account_action("delete", {}))
			delete.disabled = true
			confirm.text_changed.connect(func(text: String) -> void: delete.disabled = text != "DELETE")


## SIGN IN WITH STEAM, CREATE ACCOUNT WITH STEAM, LINK STEAM (0.39.43): asks Steam for a ticket the server checks.
func _press_steam(action: String) -> void:
	var fields := {}
	if action == "steam_sign_up":
		fields["username"] = (_signin_fields["Username"] as LineEdit).text.strip_edges() if _signin_fields.has("Username") else ""
		if fields["username"] == "":
			_signin_note.text = "Pick a username."
			return
	_signin_note.text = "Asking Steam..."
	var ticket: String = await SteamBuild.web_ticket()
	if not is_inside_tree():
		return
	if ticket == "":
		_signin_note.text = ACCOUNT_ERRORS["no_steam"]
		return
	fields["ticket"] = ticket
	_account_action(action, fields)


## SIGN IN / CREATE ACCOUNT / SET NEW PASSWORD with what's in the boxes.
func _press_sign_in(action: String, _again: bool) -> void:
	var get_text := func(id: String) -> String:
		return (_signin_fields[id] as LineEdit).text.strip_edges() if _signin_fields.has(id) else ""
	var fields := {"username": get_text.call("Username"), "password": (_signin_fields["Password"] as LineEdit).text}
	if action == "recover":
		fields["code"] = get_text.call("Code")
	if fields["username"] == "" or fields["password"] == "":
		_signin_note.text = "Enter a username and a password."
		return
	if _signin_fields.has("Confirm") and (_signin_fields["Confirm"] as LineEdit).text != fields["password"]:
		_signin_note.text = "The passwords don't match."
		(_signin_fields["Confirm"] as LineEdit).text = ""
		return
	(_signin_fields["Password"] as LineEdit).text = ""   # (never kept around)
	if _signin_fields.has("Confirm"):
		(_signin_fields["Confirm"] as LineEdit).text = ""
	_account_action(action, fields)


## CHANGE USERNAME with what's in the boxes (the server checks the rules, the password and the 30 days).
func _press_rename() -> void:
	var new_name := (_signin_fields["NewName"] as LineEdit).text.strip_edges()
	var password := (_signin_fields["RenamePassword"] as LineEdit).text
	if new_name == "" or password == "":
		_signin_note.text = "Enter a new username and your password."
		return
	(_signin_fields["RenamePassword"] as LineEdit).text = ""   # (never kept around)
	_account_action("rename", {"username": new_name, "password": password})


## The PvP sign-in panel (plan §10.1): a page at a time (_show_signin_page).
func _build_signin_panel() -> void:
	_pvp_cover = ColorRect.new()
	_pvp_cover.name = "PvPCover"
	(_pvp_cover as ColorRect).color = Color(0.05, 0.055, 0.05, 0.94)
	_pvp_cover.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pvp_cover.offset_top = 50   # (below the top bar: SIGN IN stays usable)
	_pvp_cover.mouse_filter = Control.MOUSE_FILTER_STOP
	_pvp_cover.visible = false
	add_child(_pvp_cover)
	var cover_box := VBoxContainer.new()
	cover_box.set_anchors_preset(Control.PRESET_CENTER)
	cover_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	cover_box.grow_vertical = Control.GROW_DIRECTION_BOTH
	cover_box.add_theme_constant_override("separation", 16)
	_pvp_cover.add_child(cover_box)
	var cover_label := Label.new()
	cover_label.text = "Sign in to use your PvP stash"
	cover_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	HudStyle.style_label(cover_label, 26, HudStyle.INK)
	cover_box.add_child(cover_label)
	var cover_button := Button.new()
	cover_button.text = "SIGN IN"
	cover_button.custom_minimum_size = Vector2(220, 48)
	cover_button.focus_mode = Control.FOCUS_NONE
	LootUI.style_button(cover_button, 24, HudStyle.HAZARD)
	cover_button.pressed.connect(open_signin)
	cover_box.add_child(cover_button)
	cover_box.add_child(UiKit.menu_button("PLAY OFFLINE (PvE)", switch_mode.bind(Profile.SOLO)))
	move_child(_message_label, -1)   # (messages on their tape stay readable over the cover)
	signin_panel = PanelContainer.new()
	signin_panel.name = "SignIn"
	signin_panel.visible = false
	signin_panel.set_anchors_preset(Control.PRESET_CENTER)
	signin_panel.custom_minimum_size = Vector2(460, 0)
	signin_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH   # (centred whatever page it shows: the account page is tall)
	signin_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	LootUI.skin_panel(signin_panel)
	add_child(signin_panel)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 16)
	signin_panel.add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	margin.add_child(column)
	_signin_title = Label.new()
	HudStyle.style_label(_signin_title, 30)
	column.add_child(_signin_title)
	_signin_box = VBoxContainer.new()
	_signin_box.name = "Page"
	_signin_box.add_theme_constant_override("separation", 8)
	column.add_child(_signin_box)
	_signin_note = Label.new()
	_signin_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	HudStyle.style_label(_signin_note, 20, HudStyle.HAZARD)
	_signin_note.add_theme_font_override("font", HudStyle.spaced_font(20))
	column.add_child(_signin_note)
	var close := Button.new()
	close.text = "CLOSE"
	LootUI.style_button(close)
	close.pressed.connect(func() -> void: signin_panel.visible = false)
	column.add_child(close)
	_show_signin_page("sign_in")


# --- Online --------------------------------------------------------------------------
## The online panel (JOIN ONLINE): go online, party up with a friend's code, queue, or start a raid right away.
## Raids start when the server says so (Network.raid_started).

## Connects to the server with the address and name in the panel.
func go_online(address: String, player_name: String) -> void:
	if address.strip_edges() == "":
		_online_status.text = "Enter the server address."
		return
	GameSettings.set_online(address.strip_edges(), player_name.strip_edges())
	save_now()
	_online_status.text = "Connecting... (a sleeping server can take a few seconds to wake up)"
	_connect_button.disabled = true
	Network.main.go_online(address, player_name)


## Opens the party and queue panel, over any other window.
func show_online() -> void:
	_online_panel.visible = true
	_online_panel.move_to_front()


func _on_connect_failed(reason: String) -> void:
	_online_status.text = reason
	# Signing in: that panel would sit on "Connecting..." for good (its own note is the only thing you see there).
	if signin_panel != null and signin_panel.visible:
		_signin_note.text = reason
	elif Profile.mode == Profile.ONLINE and not _online_panel.visible:
		_message(reason)
	_refresh_online()


func _on_connection_lost() -> void:
	_online_status.text = "Lost the connection to the server."
	_leaving = false   # (an expedition the server never answered: without this nothing would save any more)
	_refresh_online()
	if _loading != null and Network.main.rejoining():
		return   # (on the way into a raid: Network gets us back into it by itself, start_raid waits for that)
	if Profile.mode == Profile.ONLINE and signin_panel != null:
		var session := SessionStore.read()
		if not session.is_empty():
			_message("Lost the connection: signing back in...")
			_account_action("resume", {"token": session["token"]})   # (remember me: no password needed)
			return
		open_signin()
		_signin_note.text = "Lost the connection to the server. Sign in again to keep playing PvP."


## What the queue says while you wait: normally the time, and with every raid taken (0.41.83) your place in line.
func _queue_line() -> String:
	var time := Network.main.queue_time()
	var ahead := Network.main.queue_ahead
	if ahead < 0:
		return "Finding a raid... " + time
	if ahead == 0:
		return "All raids are full. You're next in line. " + time
	return "All raids are full. %d player%s ahead of you. %s" % [ahead, "" if ahead == 1 else "s", time]


## The ONLINE button says where you are, so you know even with the panel closed.
func online_status() -> String:
	var net := Network.main
	if not net.is_client():
		return "ONLINE"
	if net.queued:   # (0.38.13, owner: it just says IN QUEUE while it looks for players, no countdown)
		if net.queue_ahead >= 0:
			return "IN LINE (%d AHEAD)" % net.queue_ahead
		return "IN QUEUE (%d/%d)" % [net.queue_waiting, Matchmaker.MAX_PLAYERS]
	return "ONLINE ●"


## Redraws the online panel from what the server last told us.
func _refresh_online() -> void:
	if _online_panel == null:
		return
	var net := Network.main
	var online := net.is_client()
	_online_button.text = online_status()
	_send_map()
	_update_raid_button()
	if map_select != null and map_select.visible:   # (offline too: dropped from a party, the map is yours again)
		map_select.open(map_index(), _map_note() == "", _map_note())
	_refresh()   # (the free kit button reads TAKE FREE KIT while online)
	# (0.41.65) only the leader presses QUEUE, so the rest of a party hear what they're missing as it starts
	if net.queued and not _was_queued and online and not net.is_leader and not missing_essentials().is_empty():
		_message("Before this raid: " + ", ".join(missing_essentials()).to_lower())
	_was_queued = net.queued
	_update_map_go()
	_offline_box.visible = not online
	_online_box.visible = online
	_connect_button.disabled = net.is_online() and not online
	if not online:
		return
	_party_label.text = "Your party code: %s" % net.party_code
	var who := PackedStringArray()
	for i in net.party_names.size():
		who.append(net.party_names[i] + (" (leader)" if i == 0 and net.party_names.size() > 1 else ""))
	_party_members.text = "In your party: " + ", ".join(who)
	var in_party := net.party_names.size() > 1
	_join_row.visible = not in_party
	_leave_party_button.visible = in_party
	_queue_button.visible = net.is_leader
	# PvP (owner, 2026-11-06): no raids alone, queue into other players.
	_start_now_button.visible = net.is_leader and not net.signed_in()
	_spectate_button.visible = net.can_spectate
	_queue_button.text = "CANCEL QUEUE" if net.queued else "QUEUE"
	if not net.is_leader:
		_queue_info.text = "Your party leader starts the queue." + (" Queued..." if net.queued else "")
	elif net.queued:
		# Honest wording (0.36.3): no promise of other players; the raid may be filled with AI PMCs.
		_queue_info.text = _queue_line()
	else:
		_queue_info.text = "%d player%s in the queue right now" % [net.queue_waiting, "" if net.queue_waiting == 1 else "s"]


func _build_online_panel() -> void:
	_online_panel = PanelContainer.new()
	_online_panel.visible = false
	_online_panel.set_anchors_preset(Control.PRESET_CENTER)
	_online_panel.custom_minimum_size = Vector2(460, 0)
	_online_panel.position = Vector2(-230, -170)
	# Look (0.8.15, "Ammo Can"): gunmetal plate, pixel font, sunk-in text boxes, gunmetal buttons, yellow QUEUE.
	LootUI.skin_panel(_online_panel)
	add_child(_online_panel)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 16)
	_online_panel.add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	margin.add_child(column)
	var title := Label.new()
	title.text = "ONLINE"
	HudStyle.style_label(title, 30)
	column.add_child(title)

	# Not connected: name + server, Go online.
	_offline_box = VBoxContainer.new()
	_offline_box.add_theme_constant_override("separation", 8)
	column.add_child(_offline_box)
	var hint := Label.new()
	hint.text = "Queue into raids with other players (solos and duos, up to %d per raid). Party up with a friend using your party code." % Matchmaker.MAX_PLAYERS
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.modulate = Color(1, 1, 1, 0.7)
	_offline_box.add_child(hint)
	_name_edit = LineEdit.new()
	_name_edit.placeholder_text = "Your name"
	_name_edit.max_length = 16
	_name_edit.text = GameSettings.player_name if GameSettings.player_name != "" else "Player %d" % randi_range(100, 999)
	_style_edit(_name_edit)
	_offline_box.add_child(_name_edit)
	# Always the game's own server (owner: no address box).
	_connect_button = Button.new()
	_connect_button.text = "GO ONLINE"
	LootUI.style_button(_connect_button, 30, HudStyle.HAZARD)
	_connect_button.pressed.connect(func() -> void: go_online(ServerAddress.current(), _name_edit.text))
	_offline_box.add_child(_connect_button)

	# Connected: party, queue, start now.
	_online_box = VBoxContainer.new()
	_online_box.add_theme_constant_override("separation", 8)
	column.add_child(_online_box)
	_party_label = Label.new()
	HudStyle.style_label(_party_label, 20)
	_party_label.add_theme_font_override("font", HudStyle.spaced_font(20))
	var code_row := HBoxContainer.new()
	code_row.add_theme_constant_override("separation", 8)
	_online_box.add_child(code_row)
	_party_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	code_row.add_child(_party_label)
	var copy := Button.new()   # (0.41.33)
	copy.name = "CopyCode"
	copy.text = "COPY"
	copy.focus_mode = Control.FOCUS_NONE
	copy.custom_minimum_size = Vector2(110, 44)
	LootUI.style_button(copy, 20)
	copy.pressed.connect(func() -> void:
		DisplayServer.clipboard_set(Network.main.party_code)
		_message("Party code %s copied: send it to a friend" % Network.main.party_code))
	code_row.add_child(copy)
	_party_members = Label.new()
	HudStyle.style_label(_party_members, 20, HudStyle.INK_DIM)
	_party_members.add_theme_font_override("font", HudStyle.spaced_font(20))
	_party_members.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_online_box.add_child(_party_members)
	_join_row = HBoxContainer.new()
	_online_box.add_child(_join_row)
	_party_code_edit = LineEdit.new()
	_party_code_edit.placeholder_text = "Friend's party code"
	_party_code_edit.max_length = 4
	_party_code_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_edit(_party_code_edit)
	_join_row.add_theme_constant_override("separation", 8)
	_join_row.add_child(_party_code_edit)
	var join_button := Button.new()
	join_button.text = "JOIN PARTY"
	LootUI.style_button(join_button)
	join_button.pressed.connect(func() -> void: Network.main.join_party(_party_code_edit.text))
	_join_row.add_child(join_button)
	_leave_party_button = Button.new()
	_leave_party_button.text = "LEAVE PARTY"
	LootUI.style_button(_leave_party_button)
	_leave_party_button.pressed.connect(func() -> void: Network.main.leave_party())
	_online_box.add_child(_leave_party_button)
	_queue_button = Button.new()
	_queue_button.custom_minimum_size = Vector2(0, 44)
	LootUI.style_button(_queue_button, 30, HudStyle.HAZARD)
	_queue_button.pressed.connect(func() -> void:
		if Network.main.queued:
			Network.main.set_queued(false)
		else:
			check_gear(Network.main.set_queued.bind(true)))
	_online_box.add_child(_queue_button)
	# Ticks the "Finding a raid... 0:42" elapsed time while queued.
	var queue_tick := Timer.new()
	queue_tick.wait_time = 1.0
	queue_tick.autostart = true
	queue_tick.timeout.connect(func() -> void:
		if Network.main.queued:
			_refresh_online())
	add_child(queue_tick)
	_queue_info = Label.new()
	_queue_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	HudStyle.style_label(_queue_info, 20, HudStyle.INK_DIM)
	_queue_info.add_theme_font_override("font", HudStyle.spaced_font(20))
	_online_box.add_child(_queue_info)
	_start_now_button = Button.new()
	_start_now_button.text = "START NOW: JUST MY PARTY, NO QUEUE"
	LootUI.style_button(_start_now_button)
	_start_now_button.tooltip_text = "An online raid with only you (and your party). For testing."
	_start_now_button.pressed.connect(func() -> void: check_gear(Network.main.start_now))
	_online_box.add_child(_start_now_button)
	_spectate_button = Button.new()   # (only for accounts the server lets watch raids: NetWatch)
	_spectate_button.name = "SpectateButton"
	_spectate_button.text = "SPECTATE A RAID"
	LootUI.style_button(_spectate_button)
	var raids := SpectatePanel.new()
	add_child(raids)
	_spectate_button.pressed.connect(raids.open)
	_online_box.add_child(_spectate_button)
	var offline_button := Button.new()
	offline_button.text = "GO OFFLINE"
	LootUI.style_button(offline_button)
	offline_button.pressed.connect(func() -> void:
		Network.main.go_offline()
		_online_status.text = ""
		_refresh_online())
	_online_box.add_child(offline_button)

	_online_status = Label.new()
	_online_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	HudStyle.style_label(_online_status, 20, HudStyle.HAZARD)
	_online_status.add_theme_font_override("font", HudStyle.spaced_font(20))
	column.add_child(_online_status)
	if OS.has_feature("web"):
		_reload_button = Button.new()
		_reload_button.text = "RELOAD"
		LootUI.style_button(_reload_button)
		_reload_button.visible = false
		_reload_button.pressed.connect(func() -> void: JavaScriptBridge.eval("location.reload()"))
		column.add_child(_reload_button)
	if GameSettings.pvp_stash_on():
		var account_button := Button.new()
		account_button.name = "AccountButton"
		account_button.text = "PvP ACCOUNT"
		LootUI.style_button(account_button)
		account_button.pressed.connect(open_signin)
		column.add_child(account_button)
	var close := Button.new()
	close.text = "CLOSE"
	LootUI.style_button(close)
	close.pressed.connect(func() -> void: _online_panel.visible = false)
	column.add_child(close)
	_refresh_online()


## A text box in the HUD look: sunk in (dark, black edge), yellow edge while typing, the pixel font.
## Pasting works in it too (TextPaste); `say` tells the player when a paste doesn't fit (on the message tape if not given).
func _style_edit(edit: LineEdit, say := Callable()) -> void:
	TextPaste.watch(edit, say if say.is_valid() else func(line: String) -> void:
		if line != "":
			_message(line))
	for state in ["normal", "focus", "read_only"]:
		var box := StyleBoxFlat.new()
		box.bg_color = HudStyle.DEEP
		box.border_color = HudStyle.HAZARD if state == "focus" else Color.BLACK
		box.set_border_width_all(2)
		box.content_margin_left = 10
		box.content_margin_right = 10
		box.content_margin_top = 6
		box.content_margin_bottom = 6
		edit.add_theme_stylebox_override(state, box)
	edit.add_theme_font_override("font", HudStyle.spaced_font(20))
	edit.add_theme_font_size_override("font_size", 20)
	edit.add_theme_color_override("font_color", HudStyle.INK)
	edit.add_theme_color_override("font_placeholder_color", Color(HudStyle.INK, 0.35))
	edit.add_theme_color_override("caret_color", HudStyle.HAZARD)
	edit.add_theme_color_override("selection_color", Color(HudStyle.HAZARD, 0.35))


func _build_trader() -> Control:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(300, 0)
	LootUI.skin_panel(panel)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 14)
	panel.add_child(margin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	margin.add_child(box)
	# One tab per trader (0.16.0). Short labels so they fit one row.
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 4)
	box.add_child(tabs)
	for trader: String in Traders.LIST:
		var tab := Button.new()
		tab.text = Traders.LIST[trader]["tab"]
		tab.toggle_mode = true
		tab.focus_mode = Control.FOCUS_NONE
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab.custom_minimum_size = Vector2(0, 40)   # (tall enough to tap)
		tab.clip_text = true
		LootUI.style_button(tab, 16, UiKit.PANEL_DARK)
		# (0.40.38, the SHOP's look) the open trader's tab is lit, with a brass edge, as on the traders screen.
		for state in ["pressed", "hover_pressed"]:
			var lit := UiKit.box(HudStyle.FACE_HI, HudStyle.BRASS, 2, 4)
			lit.content_margin_left = 6
			lit.content_margin_right = 6
			tab.add_theme_stylebox_override(state, lit)
		tab.pressed.connect(open_trader.bind(trader))
		tabs.add_child(tab)
		_trader_tabs[trader] = tab
	_trader_title = Label.new()
	HudStyle.style_label(_trader_title, 30)
	box.add_child(_trader_title)
	# (0.40.38) the trader's level as a brass badge and a row of blocks, then the words in the pixel font.
	_trader_level = HBoxContainer.new()
	_trader_level.add_theme_constant_override("separation", 8)
	box.add_child(_trader_level)
	_trader_info = UiKit.note("", HudStyle.INK_DIM, true)
	box.add_child(_trader_info)
	# BUY and QUESTS (0.40.45): the stock opens first, quests are one tap away.
	_view_row = HBoxContainer.new()
	_view_row.add_theme_constant_override("separation", 4)
	box.add_child(_view_row)
	for view: String in ["buy", "quests"]:
		var tab := Button.new()
		tab.name = view.capitalize() + "Tab"
		tab.text = view.to_upper()
		tab.toggle_mode = true
		tab.focus_mode = Control.FOCUS_NONE
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab.custom_minimum_size = Vector2(0, 40)
		LootUI.style_button(tab, 20, UiKit.PANEL_DARK)
		for state in ["pressed", "hover_pressed"]:
			var lit := UiKit.box(HudStyle.FACE_HI, HudStyle.BRASS, 2, 4)
			tab.add_theme_stylebox_override(state, lit)
		tab.pressed.connect(show_trader_view.bind(view))
		_view_row.add_child(tab)
		_view_tabs[view] = tab
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 4)
	box.add_child(gap)
	# The stock scrolls (0.15.8, owner: the list ran off the screen once the new guns came in). Mouse wheel, the
	# scroll bar, or a finger dragging on a phone.
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	# (0.40.44: it fills what the other columns leave, so a trader with more to say can't make the screen taller.)
	scroll.custom_minimum_size = Vector2(0, 150)
	scroll.scroll_deadzone = 8
	# (The bar always shows, so a short list doesn't make the column narrower; 0.17.2.)
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_ALWAYS
	box.add_child(scroll)
	_trader_rows = VBoxContainer.new()
	_trader_rows.add_theme_constant_override("separation", 6)
	_trader_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_trader_rows)
	_fill_trader()
	_lock_trader_width.call_deferred(panel)
	return panel


## One width for every trader (0.17.2, owner: the column changed size when switching tabs): the widest one's.
func _lock_trader_width(panel: Control) -> void:
	var shown := _trader_tab
	var shown_view := _trader_view
	var widest := 0.0
	for trader: String in Traders.LIST:
		for view: String in ["buy", "quests"]:
			_trader_tab = trader
			_trader_view = view
			_fill_trader()
			widest = maxf(widest, panel.get_combined_minimum_size().x)
	panel.custom_minimum_size.x = widest
	_trader_tab = shown
	_trader_view = shown_view
	_fill_trader()


## The trader's quests for their next level (0.16.13), above the stock: name, what to do, progress, and a HAND IN
## button for hand-in quests. Then their current job (0.31.15) and inside jobs.
func _fill_quests(trader: String, lv: int, into: VBoxContainer = null) -> void:
	if into == null:
		into = _trader_rows
	var job := Quests.current_job(trader)
	if job != "":
		var job_header := Label.new()
		job_header.text = "JOB %d OF %d" % [Quests.for_level(trader, 0).find(job) + 1, Quests.for_level(trader, 0).size()]
		HudStyle.style_label(job_header, 20, HudStyle.BRASS)   # (0.40.38: 16 is a blur in Jersey; 20 is its size)
		into.add_child(job_header)
		_quest_row(job, into)
	_fill_inside_jobs(trader, into)
	var quests := Quests.for_level(trader, lv + 1)
	if quests.is_empty():
		return
	var header := Label.new()
	header.text = "QUESTS FOR LEVEL %d" % (lv + 1)
	HudStyle.style_label(header, 20, HudStyle.BRASS)
	into.add_child(header)
	for id in quests:
		_quest_row(id, into)
	# Every quest done (0.17.1, owner): LEVEL UP, or what's still missing.
	if quests.all(func(id: String) -> bool: return Profile.quests_done.has(id)):
		var level_button := Button.new()
		level_button.name = "LevelUp"
		level_button.focus_mode = Control.FOCUS_NONE
		level_button.custom_minimum_size = Vector2(0, 48)
		level_button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART   # (never widens the column, never cut off)
		var missing := Traders.next_level_cost(trader, lv, int(Profile.trader_spent.get(trader, 0)))
		level_button.text = "LEVEL UP TO %d" % (lv + 1) if missing <= 0 else "SPEND %s MORE TO LEVEL UP" % ItemDB.money(missing)
		level_button.disabled = not Profile.can_level_up(trader)
		LootUI.style_button(level_button, 20, HudStyle.HAZARD if not level_button.disabled else HudStyle.FACE)
		level_button.pressed.connect(level_up.bind(trader))
		into.add_child(level_button)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 6)
	into.add_child(gap)


## The trader's inside jobs (0.43.21): how many you've done and the open ones, or whose job opens their next one.
func _fill_inside_jobs(trader: String, into: VBoxContainer) -> void:
	var all := Quests.inside_jobs_from(trader)
	var left := all.filter(func(id: String) -> bool: return not Profile.quests_done.has(id))
	if left.is_empty():
		return
	var header := Label.new()
	header.text = "INSIDE JOBS: %d OF %d DONE" % [all.size() - left.size(), all.size()]
	HudStyle.style_label(header, 20, HudStyle.BRASS)
	into.add_child(header)
	var open := Quests.open_inside_jobs()
	var mine := left.filter(func(id: String) -> bool: return open.has(id))
	for id: String in mine:
		_quest_row(id, into)
	if mine.is_empty():
		var map := int(Quests.LIST[left[0]]["map"])
		var first: Dictionary = Quests.LIST[Quests.current_inside_job(map)]
		into.add_child(UiKit.note("More to come: %s. First up there: %s, from %s." % [RaidMap.MAPS[map][0], first["name"],
			Traders.title(first["trader"])], HudStyle.INK_DIM, true))


## One quest's row: name, what to do and the reward, then its progress or a HAND IN button.
func _quest_row(id: String, into: VBoxContainer) -> void:
	var quest: Dictionary = Quests.LIST[id]
	var done := Profile.quests_done.has(id)
	# (0.40.32, the SHOP's look) each quest on its own dark card, the words in the pixel font, a bar for progress.
	var card := PanelContainer.new()
	card.name = "Quest_" + id
	card.add_theme_stylebox_override("panel", UiKit.box(HudStyle.DEEP, Color.BLACK, 2, 2, 8))
	into.add_child(card)
	# (0.40.38) the words get the card's whole width: the count sits on the title's line, a HAND IN button under them.
	var text := VBoxContainer.new()
	text.add_theme_constant_override("separation", 2)
	card.add_child(text)
	var head := HBoxContainer.new()
	text.add_child(head)
	var title := Label.new()
	title.text = quest["name"]
	HudStyle.style_label(title, 20)
	title.modulate.a = 0.5 if done else 1.0
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	var count := int(quest["count"])
	if done or quest["kind"] != "hand_in":
		head.add_child(UiKit.tag("DONE" if done else "%d/%d" % [Quests.progress(id), count],
			HudStyle.EXTRACT if done else UiKit.PANEL_DARK, HudStyle.DEEP if done else HudStyle.INK))
	var about := UiKit.note(str(quest["text"]), HudStyle.INK_DIM, true)
	text.add_child(about)
	var reward := UiKit.note("REWARD %s" % Quests.reward_text(id), HudStyle.BRASS, true)
	text.add_child(reward)
	if not done and count > 1:
		var progress := UiKit.bar(float(Quests.progress(id)) / count, HudStyle.EXTRACT, 8.0)
		text.add_child(progress)
	if not done and quest["kind"] == "hand_in":
		var have := Quests.hand_in_count(id, [Profile.stash] + inventory.grids())
		var button := Button.new()
		button.text = "HAND IN %d/%d" % [Quests.progress(id), count]
		button.tooltip_text = "Found in raid: %d" % have
		button.focus_mode = Control.FOCUS_NONE
		button.custom_minimum_size = Vector2(0, 40)
		LootUI.style_button(button, 20, HudStyle.BRASS if have > 0 else HudStyle.FACE)
		button.pressed.connect(open_hand_in.bind(id))
		text.add_child(button)


## LEVEL UP pressed (0.17.1): the trader goes up a level and the new stock unlocks.
func level_up(trader: String) -> bool:
	if not Profile.level_up(trader):
		return false
	_message("%s is now level %d: new stock unlocked" % [Traders.title(trader), Profile.trader_level(trader)])
	_queue_save()
	_fill_trader()
	return true


## Shows trader `trader` in the trader column: a different one opens on what they sell.
func open_trader(trader: String) -> void:
	if trader != _trader_tab:
		_trader_view = "buy"
	_trader_tab = trader
	_fill_trader()


## The column's BUY or QUESTS list.
func show_trader_view(view: String) -> void:
	_trader_view = view
	_fill_trader()


## Something to do with this trader's quests right now: a level to take, or found items one of them wants.
func _quests_ready(trader: String) -> bool:
	if Profile.can_level_up(trader):
		return true
	return Quests.open_for(trader).any(func(id: String) -> bool:
		return Quests.LIST[id]["kind"] == "hand_in" and Quests.hand_in_count(id, [Profile.stash] + inventory.grids()) > 0)


## The trader's own full screen (0.21.4): stock as big cards, their level and quests, and what you have to sell them.
func open_trader_screen(trader: String) -> void:
	close_trader_screen()
	open_trader(trader)
	trader_screen.open(trader)


func close_trader_screen() -> void:
	trader_screen.visible = false
	wardrobe.visible = false
	record.visible = false
	craft_screen.visible = false
	expedition_screen.visible = false
	locker_screen.visible = false
	character_screen.visible = false
	shop_screen.visible = false


## The wardrobe (0.21.6) is the CHARACTERS screen since 0.39 (owner: the wardrobe has all the characters and their
## skins): every PMC is one of the six, so there are no separate operators and parts any more.
func open_wardrobe() -> void:
	open_characters()


## The old operator wardrobe (0.21.6), no longer opened: kept until its look is retired with the AI PMCs (0.39 stage 3).
func open_old_wardrobe() -> void:
	close_trader_screen()
	wardrobe.open(Profile.look)


## Your record and open jobs (0.21.10).
func open_record() -> void:
	close_trader_screen()
	record.open()


## Which of the menu's screens is showing: "gear" (stash and loadout), "traders", "wardrobe" or "record".
func current_screen() -> String:
	if trader_screen.visible:
		return "traders"
	if wardrobe.visible:
		return "wardrobe"
	if record.visible:
		return "record"
	if craft_screen.visible:
		return "craft"
	if expedition_screen.visible:
		return "truck"
	if locker_screen.visible:
		return "locker"
	if character_screen.visible:
		return "characters"
	if shop_screen.visible:
		return "shop"
	return "gear"


## The phone's tabs: one per screen, the one showing lit. Phones only (on a computer you walk to them), so the bar
## stays tidy there (owner, 0.21.8).
func _build_phone_nav() -> void:
	phone_nav = HBoxContainer.new()
	phone_nav.name = "PhoneNav"
	phone_nav.add_theme_constant_override("separation", 4)
	for spec: Array in [["gear", "GEAR"], ["traders", "TRADERS"], ["characters", "CHARS"], ["craft", "CRAFT"], ["shop", "SHOP"], ["record", "RECORD"]]:
		var id: String = spec[0]
		var button := Button.new()
		button.name = id
		button.text = spec[1]
		button.toggle_mode = true
		button.focus_mode = Control.FOCUS_NONE
		button.custom_minimum_size = Vector2(0, 44)
		LootUI.style_button(button, 20)
		button.pressed.connect(func() -> void: show_screen(id))
		phone_nav.add_child(button)
		_nav_buttons[id] = button
	_top_row.add_child(phone_nav)
	_top_row.move_child(phone_nav, _money_label.get_index() + 1)
	_show_phone_nav(GameSettings.is_phone())


## With the tabs on it the bar has no room to spare (START RAID ran off the screen): the CHARS and SHOP tabs stand in
## for those two buttons, and everything sits closer together.
func _show_phone_nav(on: bool) -> void:
	phone_nav.visible = on
	character_button.visible = not on
	_shop_button.visible = not on
	_traders_button.visible = not on
	_top_row.add_theme_constant_override("separation", 8 if on else 14)


func show_screen(id: String) -> void:
	match id:
		"traders":
			open_trader_screen(_trader_tab)
		"wardrobe":
			open_wardrobe()
		"record":
			open_record()
		"craft":
			open_craft()
		"truck":
			open_expedition()
		"locker":
			open_locker()
		"characters":
			open_characters()
		"shop":
			close_trader_screen()
			shop_screen.open()
		_:
			close_trader_screen()


func _light_nav() -> void:
	if phone_nav != null and phone_nav.visible:
		var showing := current_screen()
		for id: String in _nav_buttons:
			(_nav_buttons[id] as Button).button_pressed = id == showing


## The wardrobe changed your look: wear it, save it, and tell the server (online, the others see it next raid).
func change_look(new_look: Dictionary) -> void:
	Profile.look = new_look
	screen.show_look(new_look)
	Network.main.set_look(Operators.to_text(new_look) + Characters.net_tag(Profile.characters))
	_queue_save()


func _fill_trader() -> void:
	if _trader_rows == null:
		return
	var trader: String = _trader_tab
	var info: Dictionary = Traders.LIST[trader]
	for tab: String in _trader_tabs:
		_trader_tabs[tab].button_pressed = tab == trader
	var lv := Profile.trader_level(trader)
	_trader_title.text = Traders.title(trader).to_upper()
	# (A trader with no quests has no tabs: just what they sell.)
	var has_quests := not Quests.open_for(trader).is_empty() or Quests.inside_jobs_from(trader).any(func(id: String) -> bool: return not Profile.quests_done.has(id)) or not Quests.for_level(trader, lv + 1).is_empty()
	var quests_view := has_quests and _trader_view == "quests"
	_view_row.visible = has_quests
	if has_quests:
		var ready := _quests_ready(trader)
		(_view_tabs["quests"] as Button).text = "QUESTS !" if ready else "QUESTS"
		for view: String in _view_tabs:
			(_view_tabs[view] as Button).button_pressed = view == ("quests" if quests_view else "buy")
	var lines: Array[String] = []
	if not quests_view:
		lines.append(info["about"])
	for child in _trader_level.get_children():
		_trader_level.remove_child(child)
		child.queue_free()
	_trader_level.visible = Traders.max_level(trader) > 1
	if Traders.max_level(trader) > 1:
		var next := Traders.next_level_cost(trader, lv, int(Profile.trader_spent.get(trader, 0)))
		_trader_level.add_child(UiKit.tag("LV %d" % lv, HudStyle.BRASS))
		var meter := UiKit.meter(Traders.max_level(trader), lv, HudStyle.BRASS, 12.0)
		meter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		meter.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_trader_level.add_child(meter)
		_trader_level.add_child(UiKit.note("OF %d" % Traders.max_level(trader), HudStyle.INK_DIM))
		if lv < Traders.max_level(trader) and quests_view:
			lines.append("Level %d: the quests below" % (lv + 1) + (" and spend %s more here" % ItemDB.money(next) if next > 0 else "") + ".")
	# (0.40.38: one line for selling, so the bigger pixel words take no more room than the old small ones)
	var sell: Array[String] = []
	if trader in ["guns", "meds", "supplies"]:
		sell.append("Buys these back for %d%%" % roundi(float(info["rate"]) * 100))
	if trader != "ming":
		sell.append("hold an item to sell" if GameSettings.is_phone() else "right-click to sell")
	if quests_view:
		pass
	elif sell.size() == 2:
		lines.append(sell[0] + " · " + sell[1] + ".")
	elif trader != "ming":
		lines.append("Hold any item to sell." if GameSettings.is_phone() else "Right-click any item to sell.")
	_trader_info.text = "\n".join(lines)
	_trader_info.visible = not lines.is_empty()
	for child in _trader_rows.get_children():
		_trader_rows.remove_child(child)
		child.queue_free()
	if trader_screen != null and trader_screen.visible:
		trader_screen.refresh()
	if quests_view:
		_fill_quests(trader, lv)
		return
	for entry: Array in Traders.stock(trader):
		var id: String = entry[0]
		var amount: int = entry[1]
		var open: bool = entry[2] <= lv
		var row := HBoxContainer.new()
		_trader_rows.add_child(row)
		# What it is, before you buy it (0.18.8, owner): hovering a row, or tapping its name on a phone, puts the
		# item's details (a gun's type, damage, rate of fire, mag and stat bars) in the details area below.
		row.mouse_filter = Control.MOUSE_FILTER_STOP
		row.mouse_entered.connect(_preview.bind(id, amount))
		row.gui_input.connect(func(event: InputEvent) -> void:
			if event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed:
				_preview(id, amount))
		var picture := TextureRect.new()
		picture.texture = ItemIcons.get_icon(id)
		picture.custom_minimum_size = Vector2(56, 32)
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
		picture.modulate.a = 1.0 if open else 0.4
		row.add_child(picture)
		var item_name := Label.new()
		item_name.text = ItemDB.label(id, amount)
		HudStyle.style_label(item_name, 20, ItemDB.color(id))
		item_name.add_theme_font_override("font", HudStyle.spaced_font(20))
		item_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		item_name.modulate.a = 1.0 if open else 0.4
		row.add_child(item_name)
		var button := Button.new()
		button.text = ItemDB.money(buy_price(id, amount)) if open else "LV %d" % entry[2]
		button.disabled = not open
		button.focus_mode = Control.FOCUS_NONE
		button.custom_minimum_size = Vector2(84, 0)
		LootUI.style_button(button)
		button.pressed.connect(buy.bind(id, amount))
		row.add_child(button)
	# Ming's boxes, each with its odds under it (shown before you buy: STORE_RULES.md section 5).
	if trader == "ming":
		for box: String in Traders.BOXES:
			var row := HBoxContainer.new()
			_trader_rows.add_child(row)
			var label := Label.new()
			label.text = Traders.BOXES[box]["name"]
			row.add_child(UiKit.picture(Traders.box_picture(box), Vector2(56, 40)))
			HudStyle.style_label(label, 20, HudStyle.BRASS)
			label.add_theme_font_override("font", HudStyle.spaced_font(20))
			label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(label)
			var button := Button.new()
			button.text = ItemDB.money(int(Traders.BOXES[box]["price"]))
			button.focus_mode = Control.FOCUS_NONE
			button.custom_minimum_size = Vector2(84, 0)
			LootUI.style_button(button)
			button.pressed.connect(open_box.bind(box))
			row.add_child(button)
			var odds := Label.new()
			var parts: Array[String] = []
			for entry: Array in Traders.box_odds(box):
				parts.append("%s %s%%" % [entry[0], str(snappedf(entry[1], 0.1)).trim_suffix(".0")])
			odds.text = "Odds: " + ", ".join(parts)
			odds.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			odds.modulate = Color(1, 1, 1, 0.65)
			odds.add_theme_font_size_override("font_size", 12)
			_trader_rows.add_child(odds)
	# Stash upgrades are sold by the supplies trader.
	if trader == "supplies":
		var row := HBoxContainer.new()
		_trader_rows.add_child(row)
		var label := Label.new()
		var cost := Profile.next_stash_cost()
		label.text = "Stash upgrade (+10 rows)" if cost > 0 else "Stash: max size"
		HudStyle.style_label(label, 20)
		label.add_theme_font_override("font", HudStyle.spaced_font(20))
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(label)
		if cost > 0:
			var button := Button.new()
			button.name = "StashUpgradeButton"
			button.text = ItemDB.money(cost)
			button.focus_mode = Control.FOCUS_NONE
			button.custom_minimum_size = Vector2(84, 0)
			LootUI.style_button(button)
			button.pressed.connect(ask_stash_upgrade)
			row.add_child(button)


