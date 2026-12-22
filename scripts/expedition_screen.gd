class_name ExpeditionScreen
extends Control
## The truck (0.38.0, Expeditions; owner 2026-11-20): build the amphibious armoured truck's five parts from your
## stash and money, then pay the safe haven and leave. (0.40.85, owner: it looked outdated) Left: the truck itself, with
## the parts still missing as an outline, the haven's price filling up, what leaving resets and what stays, and LEAVE ON
## EXPEDITION (type LEAVE to confirm: it wipes this stash). Right: a card per part with its picture, what it needs and
## BUILD with its price. Opened from the workbench's THE TRUCK button (phones: the CRAFT tab, then THE TRUCK);
## everything goes through the hideout menu (`hideout`).

const SIDE_WIDTH := 390.0
const ROW_HEIGHT := 108.0
## The parts' pictures (tools/gen_truck_part_icons.gd).
const PART_PICTURES := "res://assets/textures/truck_parts/%s.png"

var hideout: Node
var preview: TruckPreview
var _status: Label
var _meter: Control
var _haven: Label
var _haven_bar: Control
var _leave: Button
var _confirm_box: VBoxContainer
var _confirm_edit: LineEdit
var _go: Button
## part id -> {"needs": HBoxContainer, "build": Button, "buy": VBoxContainer, "price": Label, "face": StyleBoxFlat}
var _rows := {}


func _init(menu: Node) -> void:
	hideout = menu
	name = "ExpeditionScreen"
	var columns := UiKit.menu_columns(self)
	_build_side(UiKit.menu_panel(columns, SIDE_WIDTH))
	_build_parts(UiKit.menu_panel(columns, 0.0))


func _build_side(box: VBoxContainer) -> void:
	var top := HBoxContainer.new()
	box.add_child(top)
	var title := UiKit.heading("THE TRUCK", 40)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	var back := UiKit.menu_button("WORKBENCH", func() -> void: hideout.open_craft(), HudStyle.FACE_HI, 20, 40)
	back.name = "BackButton"
	top.add_child(back)
	var stage := PanelContainer.new()
	stage.add_theme_stylebox_override("panel", UiKit.box(Color("15171a"), Color.BLACK, 3, 3))
	stage.add_child(UiKit.glow(HudStyle.BRASS, 0.3, Vector2(0.5, 0.6)))
	stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(stage)
	preview = TruckPreview.new()
	preview.custom_minimum_size = Vector2(0, 150)
	stage.add_child(preview)
	_status = UiKit.note("", HudStyle.BRASS)
	box.add_child(_status)
	_meter = UiKit.meter(Expedition.PARTS.size(), 0, HudStyle.BRASS, 14.0)
	box.add_child(_meter)
	# The haven's entry: what you have towards it.
	var haven := PanelContainer.new()
	haven.add_theme_stylebox_override("panel", UiKit.box(HudStyle.DEEP, Color.BLACK, 2, 2, 10))
	box.add_child(haven)
	var haven_box := VBoxContainer.new()
	haven_box.add_theme_constant_override("separation", 4)
	haven.add_child(haven_box)
	var haven_line := HBoxContainer.new()
	haven_line.add_theme_constant_override("separation", 8)
	haven_box.add_child(haven_line)
	haven_line.add_child(PixelIcons.rect("cash", 2))
	var haven_title := UiKit.note("SAFE HAVEN ENTRY", HudStyle.INK)
	haven_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	haven_line.add_child(haven_title)
	_haven = UiKit.note("", HudStyle.INK)
	haven_line.add_child(_haven)
	_haven_bar = UiKit.bar(0.0, UiKit.CASH_GREEN, 12.0)
	haven_box.add_child(_haven_bar)
	# What leaving does, side by side.
	var rules := HBoxContainer.new()
	rules.add_theme_constant_override("separation", 8)
	box.add_child(rules)
	rules.add_child(_rule_card("STARTS OVER", HudStyle.BLOOD, ["Stash and money", "Materials locker", "Loadouts and bench", "Traders and jobs", "Level: back to 1"]))
	rules.add_child(_rule_card("YOU KEEP", UiKit.CLAIM_GREEN, ["Settings and looks", "Hideout and record", "Unlocked characters", "Upgrade points",
		"+%d points (%d at most)" % [Expedition.POINTS, Characters.MAX_EXPEDITION_POINTS]]))
	_leave = UiKit.menu_button("LEAVE ON EXPEDITION", _ask_leave, HudStyle.HAZARD, 30, 52)
	_leave.name = "LeaveButton"
	box.add_child(_leave)
	_confirm_box = VBoxContainer.new()
	_confirm_box.add_theme_constant_override("separation", 6)
	_confirm_box.visible = false
	box.add_child(_confirm_box)
	_confirm_box.add_child(UiKit.note("This can't be undone. Type LEAVE to go.", HudStyle.BLOOD, true))
	_confirm_edit = LineEdit.new()
	_confirm_edit.placeholder_text = "LEAVE"
	_confirm_edit.max_length = 5
	_confirm_edit.custom_minimum_size = Vector2(0, 44)
	_confirm_box.add_child(_confirm_edit)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 6)
	_confirm_box.add_child(line)
	var stay := UiKit.menu_button("BACK", func() -> void: _show_confirm(false))
	stay.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(stay)
	_go = UiKit.menu_button("GO", func() -> void:
		if _confirm_edit.text.strip_edges().to_upper() == "LEAVE":
			hideout.leave_expedition(), HudStyle.HAZARD)
	_go.name = "GoButton"
	_go.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_go.disabled = true
	line.add_child(_go)
	_confirm_edit.text_changed.connect(func(text: String) -> void: _go.disabled = text.strip_edges().to_upper() != "LEAVE")


func _rule_card(title: String, color: Color, lines: Array) -> PanelContainer:
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var face := UiKit.box(HudStyle.DEEP.lerp(color, 0.1), Color.BLACK, 2, 2, 8)
	face.border_width_top = 4
	face.border_color = color.darkened(0.25)
	card.add_theme_stylebox_override("panel", face)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 0)
	card.add_child(box)
	box.add_child(UiKit.note(title, color))
	for line: String in lines:
		box.add_child(UiKit.note(line, HudStyle.INK))
	return card


func _build_parts(box: VBoxContainer) -> void:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.scroll_deadzone = 8
	box.add_child(scroll)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 8)
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.add_child(rows)
	for part: String in Expedition.PARTS:
		rows.add_child(_build_row(part))


func _build_row(part: String) -> Control:
	var info: Dictionary = Expedition.PARTS[part]
	var row := PanelContainer.new()
	row.name = part
	row.custom_minimum_size = Vector2(0, ROW_HEIGHT)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var face := UiKit.box(UiKit.PANEL_DARK, Color.BLACK, 2, 4, 10)
	face.border_width_left = 5
	row.add_theme_stylebox_override("panel", face)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 12)
	row.add_child(line)
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", UiKit.box(Color("15171a"), Color.BLACK, 2, 2))
	frame.add_child(UiKit.glow(HudStyle.BRASS, 0.35))
	frame.add_child(UiKit.picture(load(PART_PICTURES % part), Vector2(96, 0)))
	line.add_child(frame)
	var text := VBoxContainer.new()
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.alignment = BoxContainer.ALIGNMENT_CENTER
	text.add_theme_constant_override("separation", 4)
	line.add_child(text)
	text.add_child(UiKit.note(str(info["name"]).to_upper(), HudStyle.INK))
	text.add_child(UiKit.note(info["about"], HudStyle.INK_DIM, true))
	var needs := HBoxContainer.new()
	needs.add_theme_constant_override("separation", 5)
	text.add_child(needs)
	# The money it takes, and BUILD.
	var buy := VBoxContainer.new()
	buy.custom_minimum_size = Vector2(112, 0)
	buy.alignment = BoxContainer.ALIGNMENT_CENTER
	line.add_child(buy)
	var price := UiKit.note(ItemDB.money(int(info["money"])), HudStyle.INK)
	price.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	buy.add_child(price)
	var build := UiKit.menu_button("BUILD", func() -> void:
		hideout.build_truck_part(part)
		refresh(), HudStyle.BRASS, 30, 52)
	build.name = "BuildButton"
	buy.add_child(build)
	_rows[part] = {"needs": needs, "build": build, "buy": buy, "price": price, "face": face}
	return row


func open() -> void:
	visible = true
	_show_confirm(false)
	refresh()


func refresh() -> void:
	var truck := Profile.truck
	preview.show_parts(truck)
	_meter.set_meta("filled", truck.size())
	_meter.queue_redraw()
	_status.text = "%d OF %d PARTS BUILT" % [truck.size(), Expedition.PARTS.size()]
	if Profile.expeditions > 0:
		_status.text += "   ·   TRIPS %d" % Profile.expeditions
	var money_ok := Profile.money >= Expedition.HAVEN_PRICE
	_haven.text = ItemDB.money(Expedition.HAVEN_PRICE)
	_haven.add_theme_color_override("font_color", UiKit.CLAIM_GREEN if money_ok else HudStyle.INK)
	_haven_bar.set_meta("fraction", float(Profile.money) / Expedition.HAVEN_PRICE)
	_haven_bar.queue_redraw()
	var ready := Expedition.can_leave(truck, Profile.money)
	_leave.disabled = not ready
	if not ready:
		_show_confirm(false)
	for part: String in Expedition.PARTS:
		_fill_row(part)


func _fill_row(part: String) -> void:
	var info: Dictionary = Expedition.PARTS[part]
	var row: Dictionary = _rows[part]
	var needs: HBoxContainer = row["needs"]
	UiKit.clear(needs)
	var built := Profile.truck.has(part)
	var build: Button = row["build"]
	build.disabled = built
	(row["buy"] as Control).visible = not built
	var face: StyleBoxFlat = row["face"]
	face.bg_color = UiKit.PANEL_DARK.lerp(HudStyle.LIFE, 0.1) if built else UiKit.PANEL_DARK
	if built:
		face.border_color = HudStyle.LIFE.darkened(0.2)
		needs.add_child(PixelIcons.rect("check", 2))
		needs.add_child(UiKit.note("ON THE TRUCK", UiKit.CLAIM_GREEN))
		return
	for id: String in info["needs"]:
		needs.add_child(UiKit.need_chip(id, Crafting.have(Profile.stash, id, Profile.locker), int(info["needs"][id])))
	var ready := Expedition.cant_build(Profile.stash, Profile.money, Profile.truck, part, Profile.locker) == ""
	face.border_color = HudStyle.BRASS if ready else Color.BLACK
	build.modulate.a = 1.0 if ready else 0.5   # (still pressable: it says what's missing)
	(row["price"] as Label).add_theme_color_override("font_color", UiKit.CLAIM_GREEN if Profile.money >= int(info["money"]) else HudStyle.INK)


func _ask_leave() -> void:
	if Expedition.can_leave(Profile.truck, Profile.money):
		_show_confirm(true)


## The LEAVE question takes the button's place; the truck's picture gives up the room.
func _show_confirm(on: bool) -> void:
	_confirm_box.visible = on
	_leave.visible = not on
	_confirm_edit.text = ""
	_go.disabled = true
