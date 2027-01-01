class_name MenuTour
extends CanvasLayer
## A quick tour of the hideout menu (0.41.69, owner: new players "just don't know what each button does"): everything
## goes dark except one part of the screen, with its name and one line on what it's for. A click anywhere (or Space)
## goes on to the next. It's part of the tutorial (Tutorial, step "tour"), and MENU > BUTTON GUIDE plays it any time.
## The last stop shows what a tip looks like, with a button to turn tips off (Tips; owner, 2026-12-29).
## A stop whose buttons aren't on screen (phones have tabs instead, FREE KIT comes and goes) is left out, so a new
## button on the bar needs a line in `_stops` and nothing else.

signal finished

const CARD_WIDTH := 430.0
const GAP := 14.0

var menu: Node
## [{"title", "text", "parts": the controls lit up, "open": the MENU list is opened for it}]
var _tour: Array[Dictionary] = []
var _at := 0
var _shade: Control
var _card: PanelContainer
var _count: Label
var _title: Label
var _text: Label
var _next: Button
var _sample: TipCard
var _tips_switch: Button


func _init(owner_menu: Node) -> void:
	menu = owner_menu
	name = "MenuTour"
	layer = 7   # (over the tutorial's card)


func _ready() -> void:
	_sample = TipCard.new()
	_sample.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_sample.position = Vector2(-TipCard.WIDTH * 0.5, 110)
	add_child(_sample)
	_sample.show_tip(Tips.words("low", {"med": ItemDB.display_name("bandage")}), Tips.caps("low"), "", HudStyle.BLOOD)
	_tour = _stops().filter(func(stop: Dictionary) -> bool: return not _shown(stop).is_empty())
	_sample.visible = false
	_shade = Control.new()
	_shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_shade.mouse_filter = Control.MOUSE_FILTER_STOP
	_shade.draw.connect(_draw_shade)
	_shade.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			next())
	add_child(_shade)
	_card = PanelContainer.new()
	_card.custom_minimum_size = Vector2(CARD_WIDTH, 0)
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.add_theme_stylebox_override("panel", UiKit.box(HudStyle.DEEP, HudStyle.HAZARD, 3, 3, 14))
	_shade.add_child(_card)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.add_child(box)
	_title = UiKit.heading("", 30, HudStyle.HAZARD)
	box.add_child(_title)
	_text = UiKit.heading("", 20)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_text)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(row)
	_count = UiKit.heading("", 20, HudStyle.INK_DIM)
	_count.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_count)
	_tips_switch = _button("TipsSwitch", "", HudStyle.FACE, func() -> void:
		Tips.set_on(not Tips.on())
		_say_tips())
	row.add_child(_tips_switch)
	row.add_child(_button("SkipTour", "SKIP", HudStyle.FACE, finish))
	_next = _button("NextTour", "NEXT", HudStyle.HAZARD, next)
	row.add_child(_next)
	_show()


func _button(id: String, text: String, face: Color, act: Callable) -> Button:
	var button := Button.new()
	button.name = id
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(100, 44)
	LootUI.style_button(button, 20, face)
	button.pressed.connect(act)
	return button


## Every part of the menu, in the order you'd read the screen: your things, then the bar left to right.
func _stops() -> Array[Dictionary]:
	var bag: LootUI = menu.screen
	var nav: Dictionary = menu._nav_buttons
	var touch := TouchInput.active or GameSettings.is_phone()
	return [
		{"title": "EQUIPMENT", "parts": [_plate(bag._player_box)], "text": "What you wear, and your guns. Die in a raid and it's gone."},
		{"title": "INVENTORY", "parts": [bag._carried_panel], "text": "Your pockets and backpack. Also gone if you die."},
		{"title": "SECURE POCKET", "parts": func() -> Array: return bag._views.filter(func(v: Control) -> bool: return v is GridView and (v as GridView).grid == menu.inventory.secure),
			"text": "Whatever is in here comes home even if you die."},
		{"title": "STASH", "parts": [bag._other_panel], "text": "Your storage. Always safe. Drag things to and from it."},
		{"title": "TRADER", "parts": [menu.trader_column], "text": "Press a price to buy. %s your own things to sell them. QUESTS are jobs that pay." % ("Hold" if touch else "Right-click")},
		{"title": "MENU", "parts": [menu._menu_button, menu._menu_panel], "open": true,
			"text": "OPTIONS: sound, mouse, controls.%s LOADOUTS: save a set of gear." % ("" if GameSettings.is_phone() else " CRAFT: make things from loot.")},
		{"title": "MONEY", "parts": [menu._money_label], "text": "Sell loot and finish quests to get more."},
		{"title": "SHOP", "parts": [menu._shop_button, nav.get("shop")], "text": "Skins, pets and the battle pass. You don't need any of it to play."},
		{"title": "TRADERS", "parts": [menu._traders_button, nav.get("traders")], "text": "The same traders, bigger. Repair worn gear here."},
		{"title": "YOUR CHARACTER", "parts": [menu.character_button, nav.get("characters")], "text": "Pick who you play as, and spend skill points."},
		{"title": "CRAFT", "parts": [nav.get("craft")], "text": "Make things from your loot."},
		{"title": "RECORD", "parts": [nav.get("record")], "text": "Your quests and past raids."},
		{"title": "FREE KIT", "parts": [menu._free_kit_button], "text": "Lost everything? A basic set of gear for nothing."},
		{"title": "ACCOUNT", "parts": [menu.online_badge, menu._online_button, menu._account_button], "text": "Offline is you against the computer. Sign in to play with real players."},
		{"title": "MAP", "parts": [menu._map_button], "text": "Pick where your next raid is."},
		{"title": "START RAID", "parts": [menu._raid_button], "text": "Go in with what you're wearing."},
		{"title": "BACK TO THE HIDEOUT", "parts": [menu.back_button], "text": "Closes this, so you can walk around."},
		{"title": "TIPS", "parts": [_sample], "sample": true,
			"text": "Tips like this one come up as you play. Turn them off any time: MENU, OPTIONS, Show tips."},
	]


## The gunmetal plate a column of the inventory is on.
static func _plate(box: Node) -> Control:
	while box != null and not box is PanelContainer:
		box = box.get_parent()
	return box as Control


## The stop's parts that are on screen now. (The MENU list only opens as its stop comes up.)
func _shown(stop: Dictionary) -> Array[Control]:
	var out: Array[Control] = []
	var parts: Array = stop["parts"].call() if stop["parts"] is Callable else stop["parts"]
	for part: Variant in parts:
		if is_instance_valid(part) and (part as Control).is_visible_in_tree():
			out.append(part)
	return out


func title() -> String:
	return _title.text


func count() -> int:
	return _tour.size()


func next() -> void:
	_at += 1
	UISounds.play(self, UISounds.CLICK, -12.0)
	if _at >= _tour.size():
		finish()
	else:
		_show()


func finish() -> void:
	if is_queued_for_deletion():
		return
	menu.close_menu_dropdown()
	queue_free()
	finished.emit()


func _show() -> void:
	if _tour.is_empty():
		finish.call_deferred()
		return
	var stop := _tour[_at]
	if stop.get("open", false):
		menu.open_menu_dropdown()
	else:
		menu.close_menu_dropdown()
	_sample.visible = stop.get("sample", false)
	_tips_switch.visible = _sample.visible
	_say_tips()
	_title.text = stop["title"]
	_text.text = stop["text"]
	_count.text = "%d / %d" % [_at + 1, _tour.size()]
	_next.text = "NEXT" if _at < _tour.size() - 1 else "DONE"
	_card.reset_size()


func _say_tips() -> void:
	_tips_switch.text = "TURN TIPS OFF" if Tips.on() else "TURN TIPS ON"


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		finish()
	elif event.is_action_pressed("ui_accept"):
		next()
	else:
		return
	get_viewport().set_input_as_handled()


func _process(_delta: float) -> void:
	if _tour.is_empty() or _at >= _tour.size():
		return
	if _card.size.y > _card.get_combined_minimum_size().y + 0.5:   # (fewer lines than the last one)
		_card.reset_size()
	_card.position = card_spot(lit(), _card.size, _shade.size)
	_shade.queue_redraw()


## What's lit up now, on screen.
func lit() -> Rect2:
	var rect := Rect2()
	for part in _shown(_tour[_at]):
		var own := part.get_global_rect()
		if part is GridView:   # (as wide as its column: only its squares)
			own.size.x = minf(own.size.x, (part as GridView).grid.width * (part as GridView).cell * part.get_global_transform().get_scale().x)
		rect = own if rect.size == Vector2.ZERO else rect.merge(own)
	return rect.grow(5.0).intersection(Rect2(Vector2.ZERO, _shade.size))


## Where a card this big goes: under the lit part, else beside it, else over its foot. Always all on screen.
static func card_spot(rect: Rect2, card: Vector2, screen: Vector2) -> Vector2:
	var at := Vector2(rect.get_center().x - card.x * 0.5, rect.end.y + GAP)
	if at.y + card.y > screen.y - 8.0:
		at.y = rect.get_center().y - card.y * 0.5
		if rect.end.x + GAP + card.x <= screen.x - 8.0:
			at.x = rect.end.x + GAP
		elif rect.position.x - GAP - card.x >= 8.0:
			at.x = rect.position.x - GAP - card.x
		else:
			at = Vector2(rect.get_center().x - card.x * 0.5, screen.y - card.y - 8.0)
	return at.clamp(Vector2(8, 8), (screen - card - Vector2(8, 8)).max(Vector2(8, 8))).round()


func _draw_shade() -> void:
	var rect := lit()
	var all := _shade.size
	var dark := Color(0.02, 0.02, 0.03, 0.78)
	_shade.draw_rect(Rect2(0, 0, all.x, rect.position.y), dark)
	_shade.draw_rect(Rect2(0, rect.end.y, all.x, all.y - rect.end.y), dark)
	_shade.draw_rect(Rect2(0, rect.position.y, rect.position.x, rect.size.y), dark)
	_shade.draw_rect(Rect2(rect.end.x, rect.position.y, all.x - rect.end.x, rect.size.y), dark)
	_shade.draw_rect(rect, HudStyle.HAZARD, false, 3.0)
