class_name BoxOpening
extends Control
## Opening one of Ming's boxes (0.40.87, owner: time between buys "to prevent spam and make it more natural"). Over the
## whole menu: the box rattles, its lid flies open and what was inside rises out, lit in its rarity colour, then TAKE IT.
## About two and a half seconds a box, and no other box can be bought until it's taken. It only shows what already
## happened: the item is paid for and in your stash before the lid moves, so closing the game loses nothing.
## No spinning reel and no "almost won" (STORE_RULES.md section 5). The boxes and their two clips are made in Blender
## (art_source/scripts/make_ming_boxes.py). Online the box rattles until the server says what was in it.

const BOX_MODELS := "res://assets/models/props/ming_boxes/%s.glb"
## The rattle before the lid goes, then when the item starts to rise and when TAKE IT comes up (seconds after the lid).
const RATTLE := 1.15
const RISE_AT := 0.24
const TAKE_AT := 0.95
## No answer from the server by then: give up (if it still comes, it's shown).
const ANSWER_WAIT := 5.0
const QUIPS := ["LUCKY!", "HA!", "OOH!", "NOT BAD!"]

signal gave_up

var box := ""
## What came out ("" = not known yet: online, the server is rolling it).
var item := ""
var _time := 0.0
## Seconds since the lid went (-1 = still shut).
var _open_time := -1.0
var _stage: CharacterPreview
var _model: Node3D
var _player: AnimationPlayer
var _light: OmniLight3D
var _rays: Control
var _picture: TextureRect
var _title: Label
var _name: Label
var _worth: Label
var _take: Button
var _words: VBoxContainer
## The burst when the lid goes: [direction, speed, size] per bit.
var _bits := []


func _init() -> void:
	name = "BoxOpening"
	visible = false
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 50
	var dark := ColorRect.new()
	dark.color = Color(0.03, 0.035, 0.04, 0.94)
	dark.set_anchors_preset(Control.PRESET_FULL_RECT)
	dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dark)
	var glow := UiKit.glow(HudStyle.BRASS, 0.22, Vector2(0.5, 0.58))
	glow.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(glow)
	_title = UiKit.heading("", 50, HudStyle.BRASS)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_title.offset_top = 56
	_title.offset_bottom = 110
	add_child(_title)
	_rays = Control.new()
	_rays.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rays.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rays.draw.connect(_draw_rays)
	add_child(_rays)
	# The box, in the CHARACTERS screen's little showroom.
	_stage = CharacterPreview.new()
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.tooltip_text = ""
	_stage.set_anchors_preset(Control.PRESET_FULL_RECT)
	_stage.offset_top = 130
	_stage.offset_bottom = -130
	add_child(_stage)
	var eye := Vector3(0, 2.3, 4.2)
	_stage.camera.fov = 33.0
	_stage.camera.transform = Transform3D(Basis.looking_at(Vector3(0, 0.8, 0) - eye), eye)
	_light = OmniLight3D.new()
	_light.position = Vector3(0, 0.55, 0.1)
	_light.omni_range = 1.6
	_light.light_specular = 0.0
	_light.light_energy = 0.0
	_stage.view.add_child(_light)
	_picture = UiKit.picture(null, Vector2(260, 200))
	add_child(_picture)
	_words = VBoxContainer.new()
	_words.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_words.offset_top = -176
	_words.offset_bottom = -20
	_words.add_theme_constant_override("separation", 6)
	_words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_words)
	_name = UiKit.heading("", 50)
	_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_words.add_child(_name)
	_worth = UiKit.note("", HudStyle.INK)
	_worth.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_words.add_child(_worth)
	_take = UiKit.menu_button("TAKE IT", close, HudStyle.BRASS, 30, 56)
	_take.name = "TakeButton"
	_take.custom_minimum_size.x = 260
	_take.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_words.add_child(_take)


## A box is being opened: no other can be bought.
func busy() -> bool:
	return visible


## Starts the rattle. `won` = what's inside, or "" to rattle until reveal() says.
func start(which: String, won := "") -> void:
	box = which
	item = won
	_time = 0.0
	_open_time = -1.0
	_title.text = str(Traders.BOXES[box]["name"]).to_upper()
	if _model != null:
		_stage.view.remove_child(_model)
		_model.queue_free()
	_model = (load(BOX_MODELS % box) as PackedScene).instantiate() as Node3D
	_stage.view.add_child(_model)
	for m: GeometryInstance3D in _model.find_children("*", "GeometryInstance3D", true, false):
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_player = _model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	_player.get_animation("shake").loop_mode = Animation.LOOP_LINEAR
	_player.play("shake")
	_picture.visible = false
	_words.visible = false
	_light.light_energy = 0.0
	visible = true
	move_to_front()
	_rays.queue_redraw()


## Online: the server said what was inside.
func reveal(won: String) -> void:
	item = won


func close() -> void:
	visible = false


func _process(delta: float) -> void:
	if not visible:
		return
	_time += delta
	if _open_time < 0.0:
		# Rattling, harder and harder.
		_player.speed_scale = lerpf(0.7, 1.7, clampf(_time / RATTLE, 0.0, 1.0))
		if item != "" and _time >= RATTLE:
			_open()
		elif item == "" and _time >= ANSWER_WAIT:
			close()
			gave_up.emit()
		return
	_open_time += delta
	_rise()
	_rays.queue_redraw()


func _open() -> void:
	_open_time = 0.0
	_player.speed_scale = 1.0
	_player.play("open", 0.05)
	var color := ItemDB.color(item)
	_light.light_color = color
	_picture.texture = ItemIcons.get_icon(item)
	_name.text = ItemDB.display_name(item)
	_name.add_theme_color_override("font_color", color)
	_worth.text = "MING: %s   ·   %s   ·   WORTH %s" % [QUIPS.pick_random(), str(ItemDB.item(item)["rarity"]).to_upper(), ItemDB.money(ItemDB.value(item))]
	_bits.clear()
	for i in 26:
		_bits.append([Vector2.from_angle(randf_range(-PI * 0.95, -PI * 0.05)), randf_range(180.0, 520.0), randf_range(4.0, 9.0)])
	UISounds.play(self, UISounds.BOX, -4.0)


## The item comes up out of the box and hangs over it; then its name and TAKE IT.
func _rise() -> void:
	var t := clampf((_open_time - RISE_AT) / 0.45, 0.0, 1.0)
	_light.light_energy = 1.5 * clampf((_open_time - 0.12) / 0.2, 0.0, 1.0)
	_picture.visible = _open_time >= RISE_AT
	var pop := 1.0 + 2.70158 * pow(t - 1.0, 3.0) + 1.70158 * pow(t - 1.0, 2.0)   # (ease out, a little past and back)
	_picture.size = _picture.custom_minimum_size
	_picture.pivot_offset = _picture.size * 0.5
	_picture.scale = Vector2.ONE * maxf(pop, 0.01)
	_picture.position = _from().lerp(_to(), pop) - _picture.size * 0.5 + Vector2(0, sin(_open_time * 2.2) * 5.0 * t)
	var shown := _open_time >= TAKE_AT
	if shown and not _words.visible:
		UISounds.play(self, UISounds.EQUIP, -10.0)
	_words.visible = shown


## Where the item starts (in the box) and where it ends up (over it).
func _from() -> Vector2:
	return Vector2(size.x * 0.5, size.y * 0.6)


func _to() -> Vector2:
	return Vector2(size.x * 0.5, size.y * 0.275)


## Slow beams behind the item and a burst of square bits, in its colour.
func _draw_rays() -> void:
	if _open_time < 0.0:
		return
	var color := ItemDB.color(item)
	var middle := _to()
	var on := clampf((_open_time - RISE_AT) / 0.4, 0.0, 1.0)
	var reach := size.y * 0.42 * on
	for i in 12:
		var a := TAU * i / 12.0 + _open_time * 0.25
		_rays.draw_polygon([middle, middle + Vector2.from_angle(a - 0.11) * reach, middle + Vector2.from_angle(a + 0.11) * reach],
			[Color(color, 0.3 * on), Color(color, 0.0), Color(color, 0.0)])
	var t := _open_time - 0.1
	if t > 0.0 and t < 0.9:
		for bit: Array in _bits:
			var p: Vector2 = _from() + (bit[0] as Vector2) * float(bit[1]) * t + Vector2(0, 620.0 * t * t)
			var s: float = float(bit[2])
			_rays.draw_rect(Rect2(p - Vector2(s, s) * 0.5, Vector2(s, s)), Color(color.lightened(0.2), 1.0 - t / 0.9))


## Escape (and Enter) take the item once it's out; before that they do nothing.
func _input(event: InputEvent) -> void:
	if is_visible_in_tree() and (event.is_action_pressed("ui_cancel") or event.is_action_pressed("ui_accept")):
		get_viewport().set_input_as_handled()
		if _words.visible:
			close()
