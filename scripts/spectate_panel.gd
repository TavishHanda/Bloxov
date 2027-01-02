class_name SpectatePanel
extends PanelContainer
## The raids going on right now, to watch one with the dev spectator (RaidCamera). Opened from the ONLINE panel, by accounts
## the server lets spectate (Network.can_spectate); the server checks that again for every request (NetWatch).

const ASK_EVERY := 2.0

var _list: VBoxContainer
var _ask_left := 0.0


func _init() -> void:
	name = "SpectatePanel"
	visible = false
	set_anchors_preset(Control.PRESET_CENTER)
	custom_minimum_size = Vector2(620, 0)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BOTH
	LootUI.skin_panel(self)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 16)
	add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	margin.add_child(column)
	var title := Label.new()
	title.text = "SPECTATE A RAID"
	HudStyle.style_label(title, 30)
	column.add_child(title)
	_list = VBoxContainer.new()
	_list.name = "Raids"
	_list.add_theme_constant_override("separation", 8)
	column.add_child(_list)
	var close := Button.new()
	close.text = "CLOSE"
	LootUI.style_button(close)
	close.pressed.connect(func() -> void: visible = false)
	column.add_child(close)


func _ready() -> void:
	Network.main.spectate_list.connect(show_raids)


func open() -> void:
	show_raids([])
	visible = true
	move_to_front()
	_ask_left = 0.0


func _process(delta: float) -> void:
	if not visible:
		return
	if not Network.main.can_spectate:
		visible = false
		return
	_ask_left -= delta
	if _ask_left <= 0.0:
		_ask_left = ASK_EVERY
		Network.main.ask_raids()


func show_raids(raids: Array) -> void:
	for old in _list.get_children():
		_list.remove_child(old)
		old.queue_free()
	if raids.is_empty():
		_list.add_child(_text("No raids right now. New ones show up here by themselves."))
	for raid: Dictionary in raids:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		var map := String(RaidMap.MAPS[clampi(int(raid["map"]), 0, RaidMap.MAPS.size() - 1)][0])
		var names := PackedStringArray()
		for who: Variant in raid["players"]:
			names.append(NameFilter.clean(str(who), "Player"))
		var left := int(raid["left"])
		var label := _text("%s, %d:%02d left\n%s" % [map, left / 60, left % 60, ", ".join(names)])
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(label)
		var button := Button.new()
		button.text = "WATCH"
		button.custom_minimum_size = Vector2(140, 48)
		button.focus_mode = Control.FOCUS_NONE
		LootUI.style_button(button, 24, HudStyle.HAZARD)
		button.pressed.connect(func() -> void: Network.main.watch_raid(int(raid["seat"]), int(raid["id"])))
		row.add_child(button)
		_list.add_child(row)


func _text(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	HudStyle.style_label(label, 20, HudStyle.INK)
	label.add_theme_font_override("font", HudStyle.spaced_font(20))
	return label
