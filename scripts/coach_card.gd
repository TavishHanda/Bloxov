class_name CoachCard
extends PanelContainer
## The tutorial's card (0.41.68), in the practice raid (Training) and on the walk round the hideout (Tutorial): which
## part you're in, what to do now in two or three big words, a picture of the key or mouse button to press, and one
## short line. A hint is added only for someone who has been on the same step a while (STUCK_AFTER), so nobody else
## has to read it. A finished step flashes green before the next one comes up.
## With touch controls there are no keys to show: the words name the on-screen buttons.

const WIDTH := 660.0
const STUCK_AFTER := 14.0
const CHEER_TIME := 0.7
const CAP_HEIGHT := 40.0

var _part: Label
var _pips: Control
var _keys: Control
var _title: Label
var _text: Label
var _hint: Label
## Buttons go here (SKIP).
var corner: HBoxContainer
var _parts := 1
var _part_at := 0
var _caps: Array = []
var _hint_text := ""
var _shown_for := 0.0
var _cheer := 0.0
var _style: StyleBoxFlat


func _init() -> void:
	name = "Card"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(WIDTH, 0)
	set_anchors_preset(Control.PRESET_CENTER_TOP)
	position = Vector2(-WIDTH * 0.5, 12)
	_style = StyleBoxFlat.new()
	_style.bg_color = Color(HudStyle.DEEP, 0.93)
	_style.border_color = HudStyle.BRASS
	_style.border_width_top = 5
	_style.set_content_margin_all(14)
	_style.content_margin_top = 12
	add_theme_stylebox_override("panel", _style)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(box)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 14)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(top)
	_part = Label.new()
	HudStyle.style_label(_part, 20, HudStyle.BRASS)
	top.add_child(_part)
	_pips = Control.new()
	_pips.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pips.custom_minimum_size = Vector2(0, 20)
	_pips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pips.draw.connect(_draw_pips)
	top.add_child(_pips)
	corner = HBoxContainer.new()
	corner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(corner)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(row)
	_keys = Control.new()
	_keys.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_keys.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_keys.draw.connect(func() -> void: draw_caps(_keys, _caps))
	row.add_child(_keys)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.add_theme_constant_override("separation", 2)
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(words)
	_title = Label.new()
	HudStyle.style_label(_title, 30)
	words.add_child(_title)
	_text = _wrapped(words, HudStyle.INK)
	_hint = _wrapped(box, HudStyle.HAZARD)
	_hint.visible = false


func _wrapped(parent: Control, color: Color) -> Label:
	var label := Label.new()
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	HudStyle.style_label(label, 20, color)
	parent.add_child(label)
	return label


## Puts a step up. `caps`: what to press, each an input action ("jump"), or "look" (moving the mouse) or "drag".
func show_step(part: String, part_at: int, parts: int, title: String, text: String, caps: Array = [], hint := "") -> void:
	_part.text = part
	_part_at = part_at
	_parts = parts
	_title.text = title
	_text.text = text
	_caps = caps if not TouchInput.active else []
	_hint_text = hint
	_hint.visible = false
	_shown_for = 0.0
	var wide := caps_width(_caps)
	_keys.visible = wide > 0.0
	_keys.custom_minimum_size = Vector2(wide, CAP_HEIGHT + 8.0)
	_keys.queue_redraw()
	_pips.queue_redraw()
	reset_size()


func title() -> String:
	return _title.text


func text() -> String:
	return _text.text


func hint_showing() -> bool:
	return _hint.visible


## The step is done: a green flash and a sound.
func cheer() -> void:
	_cheer = CHEER_TIME
	UISounds.play(self, UISounds.EQUIP, -10.0, 1.25)


func _process(delta: float) -> void:
	if get_tree().paused:
		return
	_shown_for += delta
	if _hint_text != "" and not _hint.visible and _shown_for > STUCK_AFTER:
		_hint.text = "TIP: " + _hint_text
		_hint.visible = true
	_cheer = maxf(_cheer - delta, 0.0)
	_style.border_color = HudStyle.BRASS.lerp(HudStyle.LIFE, _cheer / CHEER_TIME)
	_style.bg_color = Color(HudStyle.DEEP.lerp(HudStyle.LIFE.darkened(0.45), _cheer / CHEER_TIME), 0.93)
	# (a label that wraps to fewer lines leaves the card too tall)
	if size.y > get_combined_minimum_size().y + 0.5:
		reset_size()


func _draw_pips() -> void:
	var gap := 5.0
	var wide := (_pips.size.x - gap * (_parts - 1)) / _parts
	for i in _parts:
		var color := HudStyle.LIFE if i < _part_at else HudStyle.BRASS if i == _part_at else HudStyle.FACE_HI
		_pips.draw_rect(Rect2(i * (wide + gap), 7.0, wide, 6.0), color)


## How the thing to press is drawn: "left"/"right" (that mouse button), "move" (the mouse itself), else a key's name.
static func kind(cap: String) -> String:
	if cap == "look":
		return "move"
	if cap == "drag":
		return "left"
	match Keybinds.code(cap):
		"mouse:%d" % MOUSE_BUTTON_LEFT:
			return "left"
		"mouse:%d" % MOUSE_BUTTON_RIGHT:
			return "right"
	return Keybinds.key_of(cap).to_upper()


static func cap_width(cap: String) -> float:
	var what := kind(cap)
	if what == "move":
		return 72.0
	return 32.0 if what in ["left", "right"] else maxf(HudStyle.text_width(what, 20) + 22.0, CAP_HEIGHT)


static func caps_width(caps: Array) -> float:
	var wide := 0.0
	for cap: String in caps:
		wide += cap_width(cap) + 6.0
	return maxf(wide - 6.0, 0.0)


## Draws `caps` in a row on `ci` (TipCard's too).
static func draw_caps(ci: Control, caps: Array) -> void:
	var x := 0.0
	for cap: String in caps:
		var what := kind(cap)
		var wide := cap_width(cap)
		if what in ["left", "right", "move"]:
			_draw_mouse(ci, Vector2(x + wide * 0.5, 4.0), what)
		else:
			HudStyle.draw_yellow_cap(ci, Rect2(x, 4.0, wide, CAP_HEIGHT), what)
		x += wide + 6.0


## A mouse, seen from above, with the button to press lit up (or arrows either side: move it).
static func _draw_mouse(ci: Control, top: Vector2, what: String) -> void:
	var body := Rect2(top.x - 14.0, top.y, 28.0, CAP_HEIGHT)
	ci.draw_rect(body.grow(2.0), HudStyle.OUTLINE)
	ci.draw_rect(body, HudStyle.INK)
	for side in 2:
		var lit: bool = what == ["left", "right"][side]
		ci.draw_rect(Rect2(body.position + Vector2(1.0 + side * 14.0, 1.0), Vector2(12.0, 16.0)),
			HudStyle.HAZARD if lit else HudStyle.INK.darkened(0.25))
		if lit:
			ci.draw_rect(Rect2(body.position + Vector2(1.0 + side * 14.0, 1.0), Vector2(12.0, 16.0)), HudStyle.DEEP, false, 2.0)
	ci.draw_rect(Rect2(top.x - 1.0, top.y + 4.0, 2.0, 9.0), HudStyle.DEEP)
	if what == "move":
		for way: float in [-1.0, 1.0]:
			var tip := top + Vector2(34.0 * way, CAP_HEIGHT * 0.5)
			ci.draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(-12.0 * way, -9.0), tip + Vector2(-12.0 * way, 9.0)]), HudStyle.HAZARD)


## The arrow over the place to go next, with its name and how far it is. It stays on the edge of the screen while the
## place is out of view.
static func draw_marker(ci: Control, camera: Camera3D, point: Vector3, title_text: String, top := 140.0) -> void:
	var distance := Vector2(point.x - camera.global_position.x, point.z - camera.global_position.z).length()
	if distance < 1.5 or not camera.current:   # (there already; and straight overhead can't be put on screen)
		return
	var screen := ci.size
	var at := camera.unproject_position(point)
	if camera.is_position_behind(point):
		at = Vector2(screen.x - at.x, screen.y - 40.0)
	at = at.clamp(Vector2(40, top), screen - Vector2(40, 60))
	var tri := PackedVector2Array([at + Vector2(-14, -10), at + Vector2(14, -10), at + Vector2(0, 10)])
	ci.draw_colored_polygon(tri, HudStyle.OUTLINE)
	ci.draw_colored_polygon(PackedVector2Array([tri[0] + Vector2(3, 2), tri[1] + Vector2(-3, 2), tri[2] + Vector2(0, -3)]), HudStyle.BRASS)
	var label := "%s  %d m" % [title_text, roundi(distance)]
	var width := HudStyle.text_width(label, 20)
	HudStyle.draw_text(ci, label, Vector2(clampf(at.x - width * 0.5, 8.0, screen.x - width - 8.0), at.y - 18), 20, HudStyle.INK)
