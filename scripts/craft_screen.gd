class_name CraftScreen
extends Control
## The workbench (0.32.0, owner): crafting from what's in your stash. Instant (owner: no timers), with a selector to
## make one or more at once. (0.40.87, owner: it looked outdated) Left: the bench's level and its next upgrade, and the
## ways to the materials locker and the truck. Middle: a tile per recipe with how many you could make now. Right: the
## picked one, big, with what it needs, - / + / MAX and CRAFT. Big buttons for touch; phones reach it from the menu's
## CRAFT tab, computers by walking to the workbench. Crafting goes through the hideout menu (`hideout`).

const SIDE_WIDTH := 290.0
const PICK_WIDTH := 330.0
const TILE_COLUMNS := 4

var hideout: Node
## The recipe on show, and how many of it the selector is set to.
var picked := ""
var times := 1
var _level: Label
var _meter: Control
var _next: VBoxContainer
var _upgrade: Button
## recipe id -> {"tile": Button, "count": Label, "body": Control}
var _tiles := {}
var _pick_glow: Control
var _pick_picture: TextureRect
var _pick_name: Label
var _pick_desc: Label
var _pick_needs: GridContainer
var _count: Label
var _minus: Button
var _plus: Button
var _most: Button
var _craft: Button
## (0.41.24, owner: store things in the workbench from the stash) the stash's materials into the bench (MaterialLocker), from here.
var _store: Button
var _store_note: Label


func _init(menu: Node) -> void:
	hideout = menu
	name = "CraftScreen"
	var columns := UiKit.menu_columns(self)
	_build_bench(UiKit.menu_panel(columns, SIDE_WIDTH))
	_build_tiles(UiKit.menu_panel(columns, 0.0))
	_build_pick(UiKit.menu_panel(columns, PICK_WIDTH))
	picked = Crafting.RECIPES.keys()[0]


func _build_bench(box: VBoxContainer) -> void:
	box.add_child(UiKit.heading("WORKBENCH", 40))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	box.add_child(row)
	var badge := PanelContainer.new()
	badge.add_theme_stylebox_override("panel", UiKit.box(HudStyle.BRASS, Color.BLACK, 3, 3, 8))
	row.add_child(badge)
	_level = UiKit.heading("", 30, HudStyle.DEEP)
	_level.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0))
	badge.add_child(_level)
	_meter = UiKit.meter(Crafting.max_level(), 1, HudStyle.BRASS, 16.0)
	_meter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_meter.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_meter)
	_next = VBoxContainer.new()
	_next.add_theme_constant_override("separation", 6)
	box.add_child(_next)
	_upgrade = UiKit.menu_button("UPGRADE", func() -> void:
		hideout.ask_bench_upgrade(refresh), HudStyle.BRASS)
	_upgrade.name = "UpgradeButton"
	box.add_child(_upgrade)
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(spacer)
	_store_note = UiKit.note("", HudStyle.INK_DIM, true)
	box.add_child(_store_note)
	_store = UiKit.menu_button("STORE MATERIALS", func() -> void:
		hideout.store_materials()
		refresh(), HudStyle.BRASS)
	_store.name = "StoreButton"
	box.add_child(_store)
	# (0.38.7) the materials locker, and (0.38.0, Expeditions) the truck: its parts are built here too.
	box.add_child(_way("LockerButton", UiKit.picture(PixelIcons.texture("crate", 3), Vector2(58, 0)), "LOCKER", "Materials, out of your stash",
		func() -> void: hideout.open_locker()))
	box.add_child(_way("TruckButton", UiKit.picture(load(ExpeditionScreen.PART_PICTURES % "frame"), Vector2(58, 0)), "THE TRUCK", "Your way out of the war",
		func() -> void: hideout.open_expedition()))


## A card button to another screen: a picture, its name and what it's for.
func _way(id: String, picture: TextureRect, title: String, about: String, on_press: Callable) -> Button:
	var button := Button.new()
	button.name = id
	button.custom_minimum_size = Vector2(0, 70)
	UiKit.card_style(button, Color.BLACK)
	button.pressed.connect(on_press)
	var row := HBoxContainer.new()
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 8
	row.offset_right = -8
	row.offset_bottom = -4
	row.add_theme_constant_override("separation", 10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(row)
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST if id == "LockerButton" else CanvasItem.TEXTURE_FILTER_PARENT_NODE
	row.add_child(picture)
	var words := VBoxContainer.new()
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(words)
	words.add_child(UiKit.heading(title, 30))
	words.add_child(UiKit.tiny(about))
	return button


func _build_tiles(box: VBoxContainer) -> void:
	box.add_child(UiKit.note("RECIPES", HudStyle.BRASS))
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
	for recipe: String in Crafting.RECIPES:
		grid.add_child(_build_tile(recipe))


func _build_tile(recipe: String) -> Button:
	var info: Dictionary = Crafting.RECIPES[recipe]
	var id: String = info["makes"]
	var tile := Button.new()
	tile.name = recipe
	tile.toggle_mode = true
	tile.custom_minimum_size = Vector2(118, 150)
	tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tile.size_flags_vertical = Control.SIZE_EXPAND_FILL
	UiKit.card_style(tile, Color(ItemDB.color(id), 1.0).darkened(0.45))
	tile.pressed.connect(func() -> void: pick(recipe))
	var glow := UiKit.glow(ItemDB.color(id), 0.22, Vector2(0.5, 0.4))
	glow.set_anchors_preset(Control.PRESET_FULL_RECT)
	glow.offset_left = 3
	glow.offset_top = 3
	glow.offset_right = -3
	glow.offset_bottom = -5
	tile.add_child(glow)
	var body := VBoxContainer.new()
	body.set_anchors_preset(Control.PRESET_FULL_RECT)
	body.offset_left = 7
	body.offset_top = 7
	body.offset_right = -7
	body.offset_bottom = -9
	body.add_theme_constant_override("separation", 3)
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile.add_child(body)
	var picture := UiKit.item_picture(id, Vector2(0, 60))
	picture.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(picture)
	var title := UiKit.note(ItemDB.display_name(id), ItemDB.color(id))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiKit.two_lines(title)
	body.add_child(title)
	var count := UiKit.note("")
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(count)
	tile.add_child(RarityMark.node(RarityMark.of_item(id), CORNER_TOP_LEFT, 7.0))
	_tiles[recipe] = {"tile": tile, "count": count, "body": body}
	return tile


func _build_pick(box: VBoxContainer) -> void:
	var stage := PanelContainer.new()
	stage.add_theme_stylebox_override("panel", UiKit.box(Color("15171a"), Color.BLACK, 3, 3))
	stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(stage)
	_pick_glow = PanelContainer.new()
	_pick_glow.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	_pick_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(_pick_glow)
	_pick_picture = UiKit.picture(null, Vector2(0, 110))
	stage.add_child(_pick_picture)
	_pick_name = UiKit.heading("", 30)
	UiKit.two_lines(_pick_name)
	box.add_child(_pick_name)
	_pick_desc = UiKit.note("", HudStyle.INK_DIM, true)
	box.add_child(_pick_desc)
	box.add_child(UiKit.note("NEEDS", HudStyle.BRASS))
	_pick_needs = GridContainer.new()
	_pick_needs.columns = 2
	_pick_needs.add_theme_constant_override("h_separation", 6)
	_pick_needs.add_theme_constant_override("v_separation", 6)
	box.add_child(_pick_needs)
	# The selector: - count + MAX, then CRAFT.
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 6)
	box.add_child(line)
	_minus = UiKit.menu_button("-", func() -> void: set_times(times - 1), HudStyle.FACE_HI, 30)
	_minus.custom_minimum_size.x = 52
	line.add_child(_minus)
	_count = UiKit.heading("1", 40)
	_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_count.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(_count)
	_plus = UiKit.menu_button("+", func() -> void: set_times(times + 1), HudStyle.FACE_HI, 30)
	_plus.custom_minimum_size.x = 52
	line.add_child(_plus)
	_most = UiKit.menu_button("MAX", func() -> void: set_times(Crafting.times_possible(Profile.stash, picked, Profile.locker)))
	_most.custom_minimum_size.x = 70
	line.add_child(_most)
	_craft = UiKit.menu_button("CRAFT", func() -> void:
		if hideout.craft(picked, times):
			times = 1
			_pop()
		refresh(), HudStyle.BRASS, 30, 56)
	_craft.name = "CraftButton"
	box.add_child(_craft)
	box.add_child(UiKit.tiny("From your stash and locker, not the free kit. Crafted things aren't found in raid, so they can't be handed in for jobs.", HudStyle.INK_DIM, true))


## The made thing jumps a little.
func _pop() -> void:
	_pick_picture.pivot_offset = _pick_picture.size * 0.5
	var tween := create_tween()
	tween.tween_property(_pick_picture, "scale", Vector2.ONE * 1.18, 0.07)
	tween.tween_property(_pick_picture, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Shows `recipe` on the right.
func pick(recipe: String) -> void:
	if recipe != picked:
		times = 1
	picked = recipe
	refresh()


func set_times(value: int) -> void:
	times = clampi(value, 1, Crafting.MAX_TIMES)
	_fill_pick()


func open() -> void:
	visible = true
	refresh()


func refresh() -> void:
	var lv := Profile.bench_level
	_level.text = "LV %d" % lv
	_meter.set_meta("filled", lv)
	_meter.queue_redraw()
	UiKit.clear(_next)
	var cost := Crafting.bench_cost(lv + 1)
	_upgrade.visible = not cost.is_empty()
	if cost.is_empty():
		_next.add_child(UiKit.note("Top level: every recipe is open.", HudStyle.INK_DIM, true))
	else:
		_next.add_child(UiKit.note("LEVEL %d OPENS" % (lv + 1), HudStyle.BRASS))
		_next.add_child(UiKit.note(_opens(lv + 1), HudStyle.INK, true))
		var grid := GridContainer.new()
		grid.columns = 2
		grid.add_theme_constant_override("h_separation", 6)
		grid.add_theme_constant_override("v_separation", 6)
		_next.add_child(grid)
		var ready := Profile.money >= int(cost["money"])
		grid.add_child(UiKit.need_chip("money", Profile.money, int(cost["money"]), 128))
		for id: String in cost["needs"]:
			var have := Crafting.have(Profile.stash, id, Profile.locker)
			ready = ready and have >= int(cost["needs"][id])
			grid.add_child(UiKit.need_chip(id, have, int(cost["needs"][id]), 128))
		_upgrade.text = "UPGRADE TO LEVEL %d" % (lv + 1)
		_upgrade.modulate.a = 1.0 if ready else 0.5
	for recipe: String in Crafting.RECIPES:
		_fill_tile(recipe)
	_fill_store()
	_fill_pick()


## The store button: how many loose materials the stash has that would fit in the bench.
func _fill_store() -> void:
	var fits := 0
	for id: String in MaterialLocker.ITEMS:
		fits += mini(Crafting.have(Profile.stash, id), Profile.locker.room(id))
	_store.disabled = fits == 0
	_store.text = "STORE %d FROM STASH" % fits if fits > 0 else "NOTHING TO STORE"
	_store_note.text = "%d materials in the bench (up to %d of each)" % [Profile.locker.total(), Profile.locker.most()]


## What a level opens, by name ("Frag Grenade, Foregrip...").
func _opens(level: int) -> String:
	var names: Array[String] = []
	for recipe: String in Crafting.RECIPES:
		if int(Crafting.RECIPES[recipe]["level"]) == level:
			names.append(ItemDB.display_name(Crafting.RECIPES[recipe]["makes"]))
	return ", ".join(names)


func _fill_tile(recipe: String) -> void:
	var info: Dictionary = Crafting.RECIPES[recipe]
	var parts: Dictionary = _tiles[recipe]
	var locked := int(info["level"]) > Profile.bench_level
	var can := Crafting.times_possible(Profile.stash, recipe, Profile.locker)
	var count: Label = parts["count"]
	count.text = "LEVEL %d" % int(info["level"]) if locked else "CAN MAKE %d" % can if can > 0 else "MISSING PARTS"
	count.add_theme_color_override("font_color", HudStyle.HAZARD if locked else UiKit.CLAIM_GREEN if can > 0 else HudStyle.INK_DIM)
	(parts["tile"] as Button).set_pressed_no_signal(recipe == picked)
	(parts["body"] as Control).modulate.a = 0.45 if locked else 1.0 if can > 0 else 0.7


func _fill_pick() -> void:
	var info: Dictionary = Crafting.RECIPES[picked]
	var id: String = info["makes"]
	var locked := int(info["level"]) > Profile.bench_level
	UiKit.clear(_pick_glow)
	_pick_glow.add_child(UiKit.glow(ItemDB.color(id), 0.4))
	_pick_glow.add_child(RarityMark.node(RarityMark.of_item(id), CORNER_TOP_LEFT, 6.0, 2.0))
	_pick_picture.texture = ItemIcons.get_icon(id)
	_pick_name.text = ItemDB.label(id, int(info["amount"]) * times)
	_pick_name.add_theme_color_override("font_color", ItemDB.color(id))
	_pick_desc.text = ItemDB.description(id)
	UiKit.clear(_pick_needs)
	for need: String in info["needs"]:
		_pick_needs.add_child(UiKit.need_chip(need, Crafting.have(Profile.stash, need, Profile.locker), int(info["needs"][need]) * times, 146))
	var ready := not locked and Crafting.has_parts(Profile.stash, info["needs"], times, Profile.locker)
	_count.text = str(times)
	_minus.disabled = locked or times <= 1
	_plus.disabled = locked or times >= Crafting.MAX_TIMES
	_most.disabled = locked
	_craft.disabled = locked
	_craft.text = "NEEDS LEVEL %d" % int(info["level"]) if locked else "CRAFT"
	_craft.modulate.a = 1.0 if ready or locked else 0.5   # (still pressable: it says what's missing)
