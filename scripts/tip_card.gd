class_name TipCard
extends PanelContainer
## A tip on screen (Tips): a brass TIP tag, the key to press as a big yellow cap, one or two short lines, and on the
## first few how to turn tips off. In a raid and on foot it only shows (no mouse there); in the menus it has an X.

const WIDTH := 640.0
const CAP_HEIGHT := CoachCard.CAP_HEIGHT
const DONE_TIME := 0.7
const NEW_TIME := 0.5

signal closed

var _style: StyleBoxFlat
var _tag: Label
var _keys: Control
var _text: Label
var _footer: Label
var _close: Button
var _caps: Array = []
var _edge := HudStyle.BRASS
## Seconds left of the flash as it comes up, so you notice it.
var _new := 0.0
## Seconds left of the green flash for having done it.
var _done := 0.0


func _init(with_close := false) -> void:
	name = "Card"
	mouse_filter = Control.MOUSE_FILTER_STOP if with_close else Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(WIDTH, 0)
	_style = StyleBoxFlat.new()
	_style.bg_color = Color(HudStyle.DEEP, 0.93)
	_style.set_border_width_all(3)
	_style.set_content_margin_all(10)
	add_theme_stylebox_override("panel", _style)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(row)
	_tag = UiKit.tag("TIP", HudStyle.BRASS)
	_tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_tag)
	_keys = Control.new()
	_keys.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_keys.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_keys.draw.connect(func() -> void: CoachCard.draw_caps(_keys, _caps))
	row.add_child(_keys)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	words.add_theme_constant_override("separation", 2)
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(words)
	_text = _line(words, HudStyle.INK)
	_footer = _line(words, HudStyle.INK_DIM)
	if with_close:
		_close = Button.new()
		_close.name = "CloseTip"
		_close.text = "X"
		_close.focus_mode = Control.FOCUS_NONE
		_close.custom_minimum_size = Vector2(44, 44)
		_close.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		LootUI.style_button(_close, 20)
		_close.pressed.connect(closed.emit)
		row.add_child(_close)
	visible = false


func _line(parent: Control, color: Color) -> Label:
	var label := Label.new()
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	HudStyle.style_label(label, 20, color)
	parent.add_child(label)
	return label


## `edge`: the rim's colour (red when it's about staying alive).
func show_tip(words: String, caps: Array, footer := "", edge := HudStyle.BRASS) -> void:
	_done = 0.0
	_new = NEW_TIME
	_edge = edge
	_text.text = words
	_footer.text = footer
	_footer.visible = footer != ""
	_caps = caps if not TouchInput.active else []   # (no keys on a touch screen: the words name the buttons)
	var wide := CoachCard.caps_width(_caps)
	_keys.visible = wide > 0.0
	_keys.custom_minimum_size = Vector2(wide, CAP_HEIGHT + 8.0)
	_keys.queue_redraw()
	visible = true
	_paint()
	reset_size()


func text() -> String:
	return _text.text


func footer() -> String:
	return _footer.text


## You did what it said: a green flash, then it goes (`finished` says when).
func cheer() -> void:
	_done = DONE_TIME


func cheering() -> bool:
	return _done > 0.0


## Moves the flash on. True once, when it's over.
func finished(delta: float) -> bool:
	if _done <= 0.0:
		return false
	_done -= delta
	_paint()
	return _done <= 0.0


func _paint() -> void:
	var glow := clampf(_done / DONE_TIME, 0.0, 1.0)
	var fresh := clampf(_new / NEW_TIME, 0.0, 1.0)
	_style.border_color = HudStyle.LIFE if _done > 0.0 else _edge.lerp(Color.WHITE, fresh)
	_style.bg_color = Color(HudStyle.DEEP.lerp(HudStyle.LIFE.darkened(0.45), glow).lerp(HudStyle.FACE_HI, fresh), 0.93)


func _process(delta: float) -> void:
	if _new > 0.0:
		_new -= delta
		_paint()
	# (a label that wraps to fewer lines leaves the card too tall)
	if visible and size.y > get_combined_minimum_size().y + 0.5:
		reset_size()
