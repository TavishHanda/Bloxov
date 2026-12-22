class_name LockerScreen
extends Control
## The materials locker (0.38.7, owner 2026-11-21; see MaterialLocker): bought once for $150,000, it keeps up to 50 of
## each crafting material out of the stash. (0.40.87, in the workbench's new look) Left: what it is, BUY (until bought),
## STORE ALL and WORKBENCH. Right: a tile per material with how full it is, how many are in the stash, STORE, TAKE 1
## and TAKE ALL. Opened from the workbench's LOCKER button (phones: the CRAFT tab, then LOCKER); everything goes through the
## hideout menu (`hideout`).

const SIDE_WIDTH := 290.0
const TILE_COLUMNS := 4

var hideout: Node
var _status: Label
var _buy: Button
var _store_all: Button
## item id -> {"count": Label, "bar": Control, "stash": Label, "store": Button, "one": Button, "all": Button, "tile": Control}
var _tiles := {}


func _init(menu: Node) -> void:
	hideout = menu
	name = "LockerScreen"
	var columns := UiKit.menu_columns(self)
	_build_side(UiKit.menu_panel(columns, SIDE_WIDTH))
	_build_items(UiKit.menu_panel(columns, 0.0))


func _build_side(box: VBoxContainer) -> void:
	box.add_child(UiKit.heading("LOCKER", 40))
	_status = UiKit.note("", HudStyle.BRASS)
	box.add_child(_status)
	box.add_child(UiKit.note("Keeps crafting materials out of your stash, up to %d of each. The workbench and the truck take parts straight from it." % MaterialLocker.MAX_EACH, HudStyle.INK_DIM, true))
	box.add_child(UiKit.note("Found-in-raid marks stay. Take things out to sell them or hand them in for jobs.", HudStyle.INK_DIM, true))
	_buy = UiKit.menu_button("BUY  %s" % ItemDB.money(MaterialLocker.PRICE), func() -> void:
		hideout.buy_locker()
		refresh(), HudStyle.BRASS, 30, 56)
	_buy.name = "BuyButton"
	box.add_child(_buy)
	_store_all = UiKit.menu_button("STORE ALL", func() -> void:
		hideout.store_materials()
		refresh(), HudStyle.BRASS, 30, 56)
	_store_all.name = "StoreAllButton"
	box.add_child(_store_all)
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(spacer)
	var back := UiKit.menu_button("WORKBENCH", func() -> void: hideout.open_craft())
	back.name = "BackButton"
	box.add_child(back)


func _build_items(box: VBoxContainer) -> void:
	box.add_child(UiKit.note("MATERIALS", HudStyle.BRASS))
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.scroll_deadzone = 8
	box.add_child(scroll)
	var grid := GridContainer.new()
	grid.columns = TILE_COLUMNS
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	scroll.add_child(grid)
	for id: String in MaterialLocker.ITEMS:
		grid.add_child(_build_tile(id))


func _build_tile(id: String) -> Control:
	var tile := PanelContainer.new()
	tile.name = id
	tile.custom_minimum_size = Vector2(190, 250)
	tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tile.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tile.add_theme_stylebox_override("panel", UiKit.box(UiKit.PANEL_DARK, ItemDB.color(id).darkened(0.45), 2, 4))
	tile.add_child(UiKit.glow(ItemDB.color(id), 0.2, Vector2(0.5, 0.3)))
	var body := UiKit.margin(tile, 8)
	body.add_theme_constant_override("separation", 4)
	var picture := UiKit.item_picture(id, Vector2(0, 70))
	picture.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(picture)
	var title := UiKit.note(ItemDB.display_name(id), ItemDB.color(id))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(title)
	var count := UiKit.heading("", 30)
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(count)
	var fill := UiKit.bar(0.0, HudStyle.BRASS, 10.0)
	body.add_child(fill)
	var stash := UiKit.note("")
	stash.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(stash)
	var store := UiKit.menu_button("STORE", func() -> void:
		hideout.store_materials(id)
		refresh(), HudStyle.BRASS, 20, 42)
	store.name = "StoreButton"
	body.add_child(store)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 6)
	body.add_child(line)
	var one := UiKit.menu_button("TAKE 1", func() -> void:
		hideout.take_material(id, 1)
		refresh(), HudStyle.FACE_HI, 20, 42)
	one.name = "TakeOneButton"
	one.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(one)
	var all := UiKit.menu_button("TAKE ALL", func() -> void:
		hideout.take_material(id, MaterialLocker.MAX_EACH)
		refresh(), HudStyle.FACE_HI, 20, 42)
	all.name = "TakeAllButton"
	all.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(all)
	_tiles[id] = {"count": count, "bar": fill, "stash": stash, "store": store, "one": one, "all": all, "tile": tile}
	return tile


func open() -> void:
	visible = true
	refresh()


func refresh() -> void:
	var locker := Profile.locker
	_buy.visible = not locker.owned
	_buy.modulate.a = 1.0 if Profile.money >= MaterialLocker.PRICE else 0.5
	_store_all.visible = locker.owned
	_status.text = "%d STORED" % locker.total() if locker.owned else "NOT BOUGHT YET"
	for id: String in MaterialLocker.ITEMS:
		var tile: Dictionary = _tiles[id]
		var held := locker.count(id)
		var in_stash := Crafting.have(Profile.stash, id)
		(tile["count"] as Label).text = "%d/%d" % [held, MaterialLocker.MAX_EACH]
		(tile["bar"] as Control).set_meta("fraction", float(held) / MaterialLocker.MAX_EACH)
		(tile["bar"] as Control).queue_redraw()
		(tile["stash"] as Label).text = "In your stash: %d" % in_stash
		(tile["store"] as Button).disabled = not locker.owned or in_stash == 0 or held >= MaterialLocker.MAX_EACH
		(tile["one"] as Button).disabled = held == 0
		(tile["all"] as Button).disabled = held == 0
		(tile["tile"] as Control).modulate.a = 1.0 if locker.owned else 0.6
