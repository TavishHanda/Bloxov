class_name TalkBox
extends PanelContainer
## What someone in the hideout is saying to you (0.41.16): their name over their line, low on the screen, clear of the
## touch stick and buttons. Goes away by itself after SHOWN seconds.

const SHOWN := 7.0

var who: Label
var line: Label
var _left := 0.0


func _init() -> void:
	name = "TalkBox"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.07, 0.07, 0.06, 0.86)
	style.border_color = Color(HudStyle.BRASS, 0.8)
	style.set_border_width_all(2)
	style.set_content_margin_all(12)
	add_theme_stylebox_override("panel", style)
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(box)
	who = Label.new()
	HudStyle.style_label(who, 20, HudStyle.BRASS)
	box.add_child(who)
	line = Label.new()
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.custom_minimum_size = Vector2(520, 0)
	HudStyle.style_label(line, 20)
	box.add_child(line)
	set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BEGIN
	_place()


func _place() -> void:
	offset_left = -272.0
	offset_right = 272.0
	offset_top = -170.0
	offset_bottom = -170.0


func say(speaker: String, words: String) -> void:
	who.text = speaker
	line.text = words
	_left = SHOWN
	visible = true
	_place()


func hush() -> void:
	visible = false


func _process(delta: float) -> void:
	if not visible:
		return
	_left -= delta
	if _left <= 0.0:
		hush()
