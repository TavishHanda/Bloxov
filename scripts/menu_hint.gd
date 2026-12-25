class_name MenuHint
extends Button
## The way to the menu, in the walkable hideout's top right corner (0.41.45, owner: the grey MENU (Tab) box "bothers me",
## "it should be more obvious or like show in a different way"): the key as a key cap, MENU, and what's in it, straight
## on the room with no box, like the game's other key prompts. The cap nudges until you've opened the menu once since
## starting the game. Clicking it works too. On touch it's a plain MENU button, since there is no key.

const SIZE := Vector2(300, 64)
const UNDER := "STASH, TRADERS, SHOP, RAIDS"

static var opened := false

var key := ""
var _touch := false
var _time := 0.0


func _init() -> void:
	name = "MenuButton"
	focus_mode = Control.FOCUS_NONE
	set_anchors_preset(Control.PRESET_TOP_RIGHT)
	pressed.connect(func() -> void: opened = true)
	_dress()


## `new_key` is the menu key's name as it's bound now; `touch` = playing with the touch controls.
func show_key(new_key: String, touch: bool) -> void:
	if new_key != key or touch != _touch:
		key = new_key
		_touch = touch
		_dress()


func _dress() -> void:
	text = "MENU" if _touch else ""
	custom_minimum_size = Vector2(170, 56) if _touch else SIZE
	offset_left = -custom_minimum_size.x - 12
	offset_right = -12
	offset_top = 12
	offset_bottom = 12 + custom_minimum_size.y
	if _touch:
		LootUI.style_button(self, 30, HudStyle.HAZARD)
	else:
		for state in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
			add_theme_stylebox_override(state, StyleBoxEmpty.new())
	queue_redraw()


func _process(delta: float) -> void:
	if not _touch and is_visible_in_tree():
		_time += delta
		if not opened or is_hovered():
			queue_redraw()


func _draw() -> void:
	if _touch:
		return
	# A soft shade behind it, strongest at the edge of the screen, so it reads over a bright wall.
	var clear := Color(0, 0, 0, 0)
	var dark := Color(0, 0, 0, 0.6)
	var r := Rect2(Vector2.ZERO, size)
	draw_polygon(PackedVector2Array([r.position, Vector2(r.end.x + 12, 0), r.end + Vector2(12, 0), Vector2(0, r.end.y)]),
		PackedColorArray([clear, dark, dark, clear]))
	var right := size.x - 10.0
	var title := "MENU"
	var title_w := HudStyle.text_width(title, 40)
	HudStyle.draw_text(self, title, Vector2(right - title_w, 34), 40, HudStyle.HAZARD if is_hovered() else HudStyle.INK)
	var small := HudStyle.spaced_font(20)
	HudStyle.draw_text(self, UNDER, Vector2(right - HudStyle.text_width(UNDER, 20, small), 56), 20, Color(HudStyle.INK, 0.85), -1, 0, small)
	var cap_w := maxf(HudStyle.text_width(key.to_upper(), 20) + 18.0, 34.0)
	var down := 3.0 if not opened and fmod(_time, 1.6) < 0.18 else 0.0
	var cap := Rect2(right - title_w - cap_w - 12, 5 + down, cap_w, 32)
	HudStyle.draw_block(self, cap, HudStyle.HAZARD, HudStyle.HAZARD.lightened(0.5), HudStyle.HAZARD.darkened(0.45), 3.0)
	HudStyle.draw_centered(self, key.to_upper(), cap, 20, HudStyle.DEEP, null, false)
