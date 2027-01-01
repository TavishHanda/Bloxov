class_name BoxOpening
extends Control
## Opening one of Ming's boxes (0.40.87, owner: time between buys "to prevent spam and make it more natural"). Over the
## whole menu: the box drops in and rattles, the light inside climbs from grey to the rarity of what's in there (a note
## higher each step, so a rarer item takes longer and you hear it coming), then the lid flies open and it rises out,
## then TAKE IT. (0.41.9, owner: "more dopamine rewarding": the drop, the climbing light, and a burst that gets bigger
## with the rarity.) About 2.6 s for a grey item and 3.8 s for a gold one, and no other box can be bought
## until it's taken (a press skips to the prize since 0.41.24). It only shows what already happened: the item is paid for and in your stash before the lid moves,
## so closing the game loses nothing. SELL (0.43, owner: "take and then also sell") sells that very item from the stash, for what
## the trader who buys it pays; the hideout does it (sell_box_item) and says when it can (can_sell).
## No spinning reel and no "almost won" (STORE_RULES.md section 5): the light never goes past what's really inside. The boxes and their two clips are made in Blender
## (art_source/scripts/make_ming_boxes.py). Online the box rattles until the server says what was in it.

const BOX_MODELS := "res://assets/models/props/ming_boxes/%s.glb"
## The box falls in, rattles, then its light takes this long per rarity step and holds a moment before the lid goes.
const DROP := 0.3
const RATTLE := 1.1
const STEP := 0.3
const HOLD := 0.25
const FOV := 46.8
## Then when the item starts to rise and when TAKE IT comes up (seconds after the lid).
const RISE_AT := 0.24
const TAKE_AT := 0.95
## The worth counts up over this long (you can take it meanwhile).
const COUNT_UP := 0.6
## No answer from the server by then: give up (if it still comes, it's shown).
const ANSWER_WAIT := 5.0
## (0.41.24, owner: "skip it when you press or click it again") A press this long after the box came up goes straight to
## the lid flying open with the item, its burst and TAKE IT. Not sooner: the second half of a double click on BUY would
## skip it by accident.
const SKIP_FROM := 0.25
## What Ming says, by rarity (grey to gold).
const QUIPS := [["IT HAPPENS.", "NEXT TIME!"], ["NOT BAD!", "USEFUL!"], ["OOH! NICE!", "HA! LOOK AT THAT!"],
	["WAH! LUCKY!", "NOW WE'RE TALKING!"], ["JACKPOT!", "I SHOULD HAVE KEPT THAT ONE!"]]
## SELL only takes a press this long after it comes up, so skipping with a few fast clicks can't sell by accident.
const SELL_FROM := 0.5
const RARITIES := ["common", "uncommon", "rare", "epic", "legendary"]

signal gave_up
signal sell_pressed

var box := ""
## What came out ("" = not known yet: online, the server is rolling it).
var item := ""
## What came out is in the stash and can be sold (online: once the server's stash with it in has arrived).
var can_sell := false
var _time := 0.0
## Seconds since the lid went (-1 = still shut).
var _open_time := -1.0
## Seconds since the light started to climb (-1 = still rattling), and the rarity step it's on (0 = none yet).
var _charge_time := -1.0
var _step := 0
## When the light last went up a step, or the box landed (they make it jump).
var _bump := 0.0
var _landed := false
var _skipped := false
## Seconds since TAKE IT and SELL came up.
var _shown_time := 0.0
var _stage: CharacterPreview
var _model: Node3D
var _player: AnimationPlayer
var _light: OmniLight3D
var _rays: Control
var _picture: TextureRect
var _title: Label
var _name: Label
var _worth: Label
var _tag: PanelContainer
var _tag_text: Label
var _seam: TextureRect
var _flash: ColorRect
var _take: Button
var _sell: Button
var _words: VBoxContainer
## The burst when the lid goes: [direction, speed, size, spin] per bit, and what flutters down after for a purple or
## gold item: [x 0-1, delay, fall speed, size, sway].
var _quip := ""
var _bits := []
var _confetti := []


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
	# The light getting out round the lid.
	_seam = UiKit.glow(Color.WHITE, 0.75)
	(_seam.texture as GradientTexture2D).fill_to = Vector2(1.0, 0.5)   # (gone before its picture's edge)
	add_child(_seam)
	# The box, in the CHARACTERS screen's little showroom.
	_stage = CharacterPreview.new()
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.tooltip_text = ""
	_stage.set_anchors_preset(Control.PRESET_FULL_RECT)
	_stage.offset_top = -28   # (taller than it needs, so the box's shadow fades out before the edge)
	_stage.offset_bottom = -20
	add_child(_stage)
	var eye := Vector3(0, 2.3, 4.2)
	_stage.camera.fov = FOV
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
	_words.offset_top = -222
	_words.offset_bottom = -20
	_words.add_theme_constant_override("separation", 6)
	_words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_words)
	_tag = PanelContainer.new()
	_tag.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_words.add_child(_tag)
	_tag_text = UiKit.heading("", 20, HudStyle.DEEP)
	_tag_text.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0))
	_tag.add_child(_tag_text)
	_name = UiKit.heading("", 50)
	_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_words.add_child(_name)
	_worth = UiKit.note("", HudStyle.INK)
	_worth.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_words.add_child(_worth)
	var buttons := HBoxContainer.new()
	buttons.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	buttons.add_theme_constant_override("separation", 16)
	buttons.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_words.add_child(buttons)
	_take = UiKit.menu_button("TAKE IT", close, HudStyle.BRASS, 30, 56)
	_take.name = "TakeButton"
	_take.custom_minimum_size.x = 260
	buttons.add_child(_take)
	_sell = UiKit.menu_button("SELL", _press_sell, UiKit.CASH_GREEN, 30, 56)
	_sell.name = "SellButton"
	_sell.custom_minimum_size.x = 260
	buttons.add_child(_sell)
	_flash = ColorRect.new()
	_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_flash)


## A box is being opened: no other can be bought.
func busy() -> bool:
	return visible


## How rare what's inside is: 1 grey, 2 green, 3 blue, 4 purple, 5 gold (0 = not known yet).
func tier() -> int:
	return RARITIES.find(ItemDB.item(item)["rarity"]) + 1 if item != "" else 0


## From the end of the rattle to the lid going: longer the rarer it is.
func charge_length() -> float:
	return STEP * tier() + HOLD


## Starts it. `won` = what's inside, or "" to rattle until reveal() says.
func start(which: String, won := "") -> void:
	box = which
	item = won
	_time = 0.0
	_open_time = -1.0
	_charge_time = -1.0
	_step = 0
	_bump = 0.0
	_landed = false
	_skipped = false
	can_sell = false
	_shown_time = 0.0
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
	_player.speed_scale = 0.0
	_picture.visible = false
	_words.visible = false
	_light.light_energy = 0.0
	_seam.modulate.a = 0.0
	_flash.color.a = 0.0
	visible = true
	move_to_front()
	_place()
	_rays.queue_redraw()


## Online: the server said what was inside.
func reveal(won: String) -> void:
	item = won


func close() -> void:
	visible = false


## What SELL pays: the trader's price for it, new and bare as it came out of the box (0 = nobody buys it).
static func sell_price(id: String) -> int:
	return 0 if ItemDB.item(id).get("quest", false) else Traders.sell_price(ItemStack.new(id))


func _press_sell() -> void:
	if visible and _words.visible and not _sell.disabled:
		sell_pressed.emit()


## Straight to the prize. Online, before the server has said what's inside, it opens the moment it does.
func skip() -> void:
	if not visible or _time < SKIP_FROM or _words.visible:
		return
	_skipped = true
	if _open_time < 0.0 and item != "":
		_open_now()


func _open_now() -> void:
	_time = maxf(_time, RATTLE)
	_landed = true
	_bump = 0.0
	_step = tier()
	_seam.size = Vector2(620, 340) * (1.0 + 0.12 * _step)
	_seam.position = Vector2(size.x * 0.5, size.y * 0.567) - _seam.size * 0.5
	_seam.modulate = Color(ItemDB.color(item), 0.8)
	_open()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT] \
			or event is InputEventScreenTouch and event.pressed:
		accept_event()
		skip()


func _process(delta: float) -> void:
	if not visible:
		return
	_time += delta
	_bump = maxf(_bump - delta * 5.0, 0.0)
	if _skipped and _open_time < 0.0 and item != "":
		_open_now()
	if _open_time >= 0.0:
		_open_time += delta
		_rise(delta)
	elif _charge_time >= 0.0:
		_charge_time += delta
		_charge()
	elif _time >= DROP:
		if not _landed:
			_landed = true
			_bump = 1.0
			UISounds.play(self, UISounds.BOX_DROP, -7.0)
		# Rattling, harder and harder.
		_player.speed_scale = lerpf(0.6, 1.6, clampf((_time - DROP) / (RATTLE - DROP), 0.0, 1.0))
		if item != "" and _time >= RATTLE:
			_charge_time = 0.0
			_charge()
		elif item == "" and _time >= ANSWER_WAIT:
			close()
			gave_up.emit()
	_place()
	_rays.queue_redraw()


## Where the box is: falling in, hopping when it lands and with each step of the light, a little nearer all the while.
func _place() -> void:
	var fall := 1.0 - clampf(_time / DROP, 0.0, 1.0)
	_model.position.y = 2.6 * (1.0 - pow(1.0 - fall, 2.0)) if fall > 0.0 else 0.0
	_model.scale = Vector3(1.0 + 0.07 * _bump, 1.0 - 0.1 * _bump, 1.0 + 0.07 * _bump)
	var near := 0.0
	if _charge_time >= 0.0 and _open_time < 0.0:
		near = clampf(_charge_time / charge_length(), 0.0, 1.0)
	elif _open_time >= 0.0:
		near = 1.0 - clampf(_open_time / 0.3, 0.0, 1.0)
	_stage.camera.fov = FOV - near * (1.4 + 1.1 * tier())


## The light inside climbs a rarity at a time and stops at the one that's really in there; then the lid goes.
func _charge() -> void:
	var step := mini(int(_charge_time / STEP) + 1, tier())
	if step > _step:
		_step = step
		_bump = 0.6
		UISounds.play(self, UISounds.BOX_STEP, -11.0 + step, pow(2.0, [0, 2, 4, 7, 12][step - 1] / 12.0))
	var color: Color = ItemDB.RARITY_COLORS[RARITIES[_step - 1]]
	_player.speed_scale = 1.4 + 0.25 * _step
	_seam.size = Vector2(620, 340) * (1.0 + 0.12 * _step + 0.1 * _bump)
	_seam.position = Vector2(size.x * 0.5, size.y * 0.567) - _seam.size * 0.5
	_seam.modulate = Color(color, 0.35 + 0.1 * _step + 0.2 * _bump)
	_light.light_color = color
	_light.light_energy = 0.5 + 0.35 * _step
	if _charge_time >= charge_length():
		_open()


func _open() -> void:
	_open_time = 0.0
	_player.speed_scale = 1.0
	_player.play("open", 0.05)
	var rank := tier()
	var color := ItemDB.color(item)
	_light.light_color = color
	_picture.texture = ItemIcons.get_icon(item)
	_picture.custom_minimum_size = Vector2(260, 200) * (1.0 + 0.05 * (rank - 1))
	_name.text = ItemDB.display_name(item)
	_name.add_theme_color_override("font_color", color)
	var price := sell_price(item)
	_sell.text = "SELL %s" % ItemDB.money(price)
	_sell.visible = price > 0
	_tag_text.text = str(ItemDB.item(item)["rarity"]).to_upper()
	var plate := UiKit.box(color, Color.BLACK, 3, 3, 4)
	plate.content_margin_left = 16
	plate.content_margin_right = 16
	_tag.add_theme_stylebox_override("panel", plate)
	_quip = (QUIPS[rank - 1] as Array).pick_random()
	_bits.clear()
	for i in 14 + 16 * rank:
		_bits.append([Vector2.from_angle(randf_range(-PI * 0.97, -PI * 0.03)), randf_range(180.0, 460.0 + 90.0 * rank),
			randf_range(4.0, 8.0 + rank), randf_range(-9.0, 9.0)])
	_confetti.clear()
	if rank >= 4:
		for i in (45 if rank == 4 else 110):
			_confetti.append([randf(), randf_range(0.1, 1.6), randf_range(130.0, 260.0), randf_range(5.0, 10.0), randf_range(0.0, TAU)])
	UISounds.play(self, UISounds.BOX_WINS[[0, 0, 1, 1, 2][rank - 1]], [-10.0, -8.0, -7.0, -5.0, -4.0][rank - 1])


## The item comes up out of the box and hangs over it; then its name, its worth counting up, and TAKE IT and SELL.
func _rise(delta: float) -> void:
	var t := clampf((_open_time - RISE_AT) / 0.45, 0.0, 1.0)
	_light.light_energy = (1.3 + 0.25 * tier()) * clampf((_open_time - 0.12) / 0.2, 0.0, 1.0)
	_seam.modulate.a = maxf(0.8 - _open_time * 1.6, 0.0)
	# One soft flash in its colour, never repeated (nothing in here strobes); none to speak of for a grey item.
	_flash.color = Color(ItemDB.color(item).lightened(0.4), 0.09 * tier() * clampf(1.0 - _open_time / 0.35, 0.0, 1.0))
	_picture.visible = _open_time >= RISE_AT
	var pop := 1.0 + 2.70158 * pow(t - 1.0, 3.0) + 1.70158 * pow(t - 1.0, 2.0)   # (ease out, a little past and back)
	_picture.size = _picture.custom_minimum_size
	_picture.pivot_offset = _picture.size * 0.5
	_picture.scale = Vector2.ONE * maxf(pop, 0.01)
	_picture.position = _from().lerp(_to(), pop) - _picture.size * 0.5 + Vector2(0, sin(_open_time * 2.2) * 5.0 * t)
	var shown := _open_time >= TAKE_AT or _skipped and _open_time >= RISE_AT
	if shown and not _words.visible:
		UISounds.play(self, UISounds.EQUIP, -10.0)
	_shown_time = _shown_time + delta if shown else 0.0
	_words.visible = shown
	_sell.disabled = not can_sell or _shown_time < SELL_FROM
	var counted := ease(clampf((_open_time - (RISE_AT if _skipped else TAKE_AT)) / COUNT_UP, 0.0, 1.0), 0.4)
	_worth.text = "MING: %s   ·   WORTH %s" % [_quip, ItemDB.money(roundi(ItemDB.value(item) * counted))]


## Where the item starts (in the box) and where it ends up (over it).
func _from() -> Vector2:
	return Vector2(size.x * 0.5, size.y * 0.567)


func _to() -> Vector2:
	return Vector2(size.x * 0.5, size.y * 0.275)


## Slow beams behind the item, a ring and a burst of square bits, in its colour, and confetti for the best: all of it
## bigger the rarer it is.
func _draw_rays() -> void:
	if _open_time < 0.0:
		return
	var rank := tier()
	var color := ItemDB.color(item)
	var middle := _to()
	var on := clampf((_open_time - RISE_AT) / 0.4, 0.0, 1.0)
	var reach := size.y * (0.26 + 0.07 * rank) * on
	var strength := (0.14 + 0.06 * rank) * on
	for layer in (2 if rank >= 4 else 1):   # (the best get a second set, turning the other way)
		for i in 12:
			var a := TAU * i / 12.0 + _open_time * (0.25 if layer == 0 else -0.18) + layer * 0.26
			_rays.draw_polygon([middle, middle + Vector2.from_angle(a - 0.11) * reach, middle + Vector2.from_angle(a + 0.11) * reach],
				[Color(color, strength), Color(color, 0.0), Color(color, 0.0)])
	var t := _open_time - 0.1
	if t > 0.0 and t < 0.6 and rank >= 2:
		var spread := 1.0 - pow(1.0 - t / 0.6, 3.0)
		_rays.draw_arc(_from(), spread * (160.0 + 90.0 * rank), 0.0, TAU, 64, Color(color, 0.7 * (1.0 - t / 0.6)), 4.0 + 2.0 * rank)
	var life := 0.8 + 0.12 * rank
	if t > 0.0 and t < life:
		for bit: Array in _bits:
			var p: Vector2 = _from() + (bit[0] as Vector2) * float(bit[1]) * t + Vector2(0, 520.0 * t * t)
			_square(p, float(bit[2]), float(bit[3]) * t, Color(color.lightened(0.2), 1.0 - t / life))
	for bit: Array in _confetti:
		var fallen := _open_time - float(bit[1])
		var y := fallen * float(bit[2]) - 20.0
		if fallen > 0.0 and y < size.y:
			var p := Vector2(float(bit[0]) * size.x + sin(fallen * 2.4 + float(bit[4])) * 26.0, y)
			_square(p, float(bit[3]), fallen * 3.0 + float(bit[4]), Color(color.lerp(Color.WHITE, 0.35 * absf(sin(float(bit[4])))), 0.9 * (1.0 - y / size.y)))


func _square(at: Vector2, side: float, turn: float, color: Color) -> void:
	_rays.draw_set_transform(at, turn)
	_rays.draw_rect(Rect2(-side * 0.5, -side * 0.5, side, side), color)
	_rays.draw_set_transform(Vector2.ZERO)


## Escape, Enter and Space skip ahead, then take the item once it's out.
func _input(event: InputEvent) -> void:
	if is_visible_in_tree() and (event.is_action_pressed("ui_cancel") or event.is_action_pressed("ui_accept")):
		get_viewport().set_input_as_handled()
		if event.is_echo():
			return
		if _words.visible:
			close()
		else:
			skip()
