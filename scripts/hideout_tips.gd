class_name HideoutTips
extends CanvasLayer
## The hideout's tips for new players (Tips.HOME): what to do after a raid, on foot, and in the menus what each screen is
## for and what you could do there right now (sell, repair, hand in, a point to spend). One at a time, never over the
## tutorial, a window or a question. In the menus the card has an X, and the first few also TURN TIPS OFF. Doing what a tip
## says ends it for good (Tips).

const WALK_TIME := 11.0
const MENU_TIME := 16.0
## A screen has to have been up this long before its tip, and this long between two tips.
const SETTLE := 0.8
const REST := 5.0
## The menus' moments cost a look through the stash, so not every frame.
const LOOK_EVERY := 0.5
## "New here?" on the map stops after this many raids; the range and LOADOUTS come after a few.
const NEW_RAIDS := 5
const RANGE_AFTER := 2
const LOADOUTS_AFTER := 3
const WORN := 0.5
const GAP := 10.0

## How the raid you just came out of ended ("" = none since the game started), set by RaidTips.
static var last_raid := ""

var world: HideoutWorld
var menu: Control
var _card: TipCard
var _off: Button
var _showing := ""
var _left := 0.0
var _rest := 1.5
var _clock := 0.0
var _place := ""
var _place_for := 0.0
var _look_wait := 0.0
var _last_up := {}
## Money ever earned when the selling tip came up: more now = you sold something.
var _earned := 0


func _init(owner_world: HideoutWorld) -> void:
	world = owner_world
	menu = world.menu
	name = "HideoutTips"
	layer = 6   # (over the menu, like the tutorial's card; under the Escape menu)


func _ready() -> void:
	_card = TipCard.new(true)
	_card.closed.connect(func() -> void: _drop())
	add_child(_card)
	_off = Button.new()
	_off.name = "TipsOff"
	_off.text = "TURN TIPS OFF"
	_off.focus_mode = Control.FOCUS_NONE
	_off.custom_minimum_size = Vector2(0, 44)
	_off.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	LootUI.style_button(_off, 20)
	_off.pressed.connect(func() -> void:
		Tips.set_on(false)
		_drop()
		menu.show_message("Tips are off. MENU, OPTIONS, Show tips turns them back on."))
	_card.get_child(0).add_child(_off)
	_card.get_child(0).move_child(_off, _card._close.get_index())


func showing() -> String:
	return _showing


## Where you are: "walk", one of the menu's screens, "map", or "" (somewhere a tip would be in the way).
func place() -> String:
	if is_instance_valid(world.tutorial) and not world.tutorial.is_queued_for_deletion():
		return ""
	if world.game_menu.visible or world.decorating() or world.in_range() or world.free_cam.active or world.toys.busy() \
			or world.get_node_or_null("Curtain") != null or is_instance_valid(world._test_card):
		return ""
	if not world.menu_open():
		return "walk"
	if menu.tour != null or menu._loading != null or menu.box_opening.visible or menu.purchase.visible:
		return ""
	# (not `window: Control`: that makes a typed list, and a freed one in it is an engine error every frame)
	for window in [menu.options_window, menu._loadouts_panel, menu.gear_warning, menu.hand_in_window, menu._menu_layer,
			menu._online_panel, menu.signin_panel, menu._pvp_cover, menu._tab_notice, menu.rejoin_panel]:
		if is_instance_valid(window) and window.visible:
			return ""
	if menu.map_select.visible:
		return "map"
	return menu.current_screen()


func _process(delta: float) -> void:
	if not Tips.on():
		_drop()
		return
	_clock += delta
	var now := place()
	_place_for = _place_for + delta if now == _place else 0.0
	_place = now
	if _card.finished(delta):
		_drop()
	if _card.cheering():
		return
	if _showing != "" and now != "" and now != Tips.HOME[_showing]["at"]:
		if _showing in ["loot_home", "died_home"] and now == "gear":   # (that's what it asked for)
			Tips.retire(_showing)
		_drop()
	_look_wait -= delta
	var look := _look_wait <= 0.0
	if look:
		_look_wait = LOOK_EVERY
	if _showing != "":
		_card.visible = now != "" and not _pointing()
		if _card.visible:
			_left -= delta
		_lay()
		if look and _did_it(_showing):
			Tips.retire(_showing)
			_card.visible = true
			_card.cheer()
		elif _left <= 0.0:
			_drop()
		return
	_rest -= delta
	if look and now != "" and _rest <= 0.0 and _place_for >= SETTLE:
		for id: String in Tips.HOME:
			if Tips.HOME[id]["at"] == now and not Tips.seen(id) \
					and _clock - float(_last_up.get(id, -99999.0)) >= float(Tips.HOME[id].get("gap", 0.0)) and _its_time(id):
				_put_up(id)
				return


func _put_up(id: String) -> void:
	_showing = id
	_last_up[id] = _clock
	_earned = int(Profile.stats["earned"])
	Tips.note_shown(id)
	if id in ["loot_home", "died_home"]:
		last_raid = ""
	var on_foot := _place == "walk"
	_left = WALK_TIME if on_foot else MENU_TIME
	var footer := Tips.footer(id)
	_card._close.visible = not on_foot   # (no mouse on foot)
	_off.visible = not on_foot and footer != ""
	_card.show_tip(Tips.words(id, _names(id)), Tips.caps(id), footer if on_foot else "")
	_lay()


func _drop() -> void:
	if _showing != "":
		_rest = REST
	_showing = ""
	_card._done = 0.0
	_card.visible = false
	_hint(true)


## The stash's details area and the traders' foot have room; the other screens have their buttons down there, so the card
## goes under the top bar.
func _lay() -> void:
	var screen := _card.get_viewport_rect().size
	var y := 12.0
	if _place in ["gear", "traders"]:
		y = screen.y - _card.size.y - GAP
	elif _place != "walk":
		y = 58.0
	var x := roundf((screen.x - _card.size.x) * 0.5)
	if _place == "map":   # (clear of the war table's side panel and its title)
		x = screen.x - MapSelect.FILE_WIDTH - _card.size.x - GAP
		y = 74.0
	_card.position = Vector2(x, y)
	_hint(_place != "gear" or not _card.visible)


## The stash's line on how to move things is where the card goes: away while it's up.
func _hint(on: bool) -> void:
	(menu.screen._info_desc as Control).modulate.a = 1.0 if on else 0.0


## Pointing at a thing in the stash: its details go where the card is.
func _pointing() -> bool:
	if _place != "gear" or TouchInput.active:
		return false
	var over := _card.get_viewport().gui_get_hovered_control()
	return over is ItemTile or over is EquipSlotView


## Is it tip `id`'s moment? (`place` already fits.)
func _its_time(id: String) -> bool:
	var raids := int(Profile.stats["raids"])
	var bag: Inventory = menu.inventory
	match id:
		"loot_home":
			return last_raid == "extracted"
		"died_home":
			return last_raid in ["killed", "mia", "left"]
		"range":
			return raids >= RANGE_AFTER
		"free_kit":
			return menu._free_kit_button.is_visible_in_tree() and _gun_in_stash() == null
		"no_gun":
			return bag.equipped("primary") == null and bag.equipped("secondary") == null and _gun_in_stash() != null
		"to_stash":
			return _loot_on_you()
		"sell":
			return raids > 0 and not _loot_on_you() and Profile.stash.stacks.any(func(s: ItemStack) -> bool: return ItemDB.kind(s.id) == "valuable")
		"repair":
			return _worn() != null
		"hand_in":
			return _hand_in_trader() != ""
		"level_up":
			return _level_up_trader() != ""
		"secure":
			return int(Profile.stats["deaths"]) > 0 and bag.secure.stacks.is_empty()
		"points":
			return raids > 0 and Profile.characters.get("picked", true) and _points() > 0
		"craft_ready":
			return _can_make() != ""
		"loadouts":
			return raids >= LOADOUTS_AFTER and Profile.loadout_presets.is_empty()
		"at_characters":
			return Profile.characters.get("picked", true)
		"at_map":
			return raids < NEW_RAIDS
	return true


## You did what the tip on the card says.
func _did_it(id: String) -> bool:
	match id:
		"free_kit", "no_gun", "to_stash", "repair", "secure", "points", "loadouts":
			return not _its_time(id)
		"sell":
			return int(Profile.stats["earned"]) > _earned
	return false


## The names a tip's words need.
func _names(id: String) -> Dictionary:
	match id:
		"free_kit":
			return {"free_kit": menu._free_kit_button.text}
		"repair":
			return {"item": _worn().title()}
		"hand_in":
			return {"trader": Traders.title(_hand_in_trader())}
		"level_up":
			return {"trader": Traders.title(_level_up_trader())}
		"craft_ready":
			return {"item": ItemDB.display_name(_can_make())}
		"points":
			var who := str(Profile.characters.get("selected", "vega"))
			return {"who": Characters.LIST[who]["name"], "button": "CHARS" if GameSettings.is_phone() else menu.character_button.text}
	return {}


func _gun_in_stash() -> ItemStack:
	for stack in Profile.stash.stacks:
		if ItemDB.kind(stack.id) == "weapon":
			return stack
	return null


## Loot to put away: something to sell, still in your pockets or backpack.
func _loot_on_you() -> bool:
	var bag: Inventory = menu.inventory
	for grid: GridInventory in [bag.pockets, bag.backpack]:
		if grid != null and grid.stacks.any(func(s: ItemStack) -> bool: return ItemDB.kind(s.id) == "valuable"):
			return true
	return false


## Something you wear that's half gone or worse, that a trader can repair and you can pay for.
func _worn() -> ItemStack:
	for slot: String in ["primary", "armor", "helmet", "secondary"]:
		var stack: ItemStack = menu.inventory.equipped(slot)
		if stack != null and stack.condition() < WORN and Traders.can_repair(stack) and Profile.money >= Traders.repair_price(stack):
			return stack
	return null


func _hand_in_trader() -> String:
	for trader: String in Traders.LIST:
		if not Profile.can_level_up(trader) and menu._quests_ready(trader):
			return trader
	return ""


func _level_up_trader() -> String:
	for trader: String in Traders.LIST:
		if Profile.can_level_up(trader):
			return trader
	return ""


func _points() -> int:
	return Characters.points_left(Profile.characters, str(Profile.characters.get("selected", "vega")))


## The first recipe you have every part for ("" = none).
func _can_make() -> String:
	for recipe: String in Crafting.RECIPES:
		if int(Crafting.RECIPES[recipe]["level"]) <= Profile.bench_level and Crafting.times_possible(Profile.stash, recipe, Profile.locker) > 0:
			return recipe
	return ""
