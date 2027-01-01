class_name RaidEndScreen
extends Control
## Shown when the raid ends: extracted, killed, or missing in action.
## Look (0.8.10, "Ammo Can"): a gunmetal plate with the result as a big ink stamp (green EXTRACTED, amber MISSING IN
## ACTION, red KILLED IN ACTION), how you got there, the loot, what it was worth on a brass tag ("KEPT", or "LOST" on
## a red one), your kills and profile stats as stenciled chips, and a gunmetal BACK TO HIDEOUT button.
## Out of an online raid (dead 0.9.5, extracted 0.16.11) with a teammate still in it: a SPECTATE <NAME> button too
## (see Spectator).
## The moment (0.40.7, owner: the extract was "barebone"): the screen doesn't just appear. The world fades out (to
## black when you got out, to a dark red when you didn't, slower so the fall shows), the panel comes up, the stamp
## thumps down from big, the loot's value counts up with ticks, and the stats chips come in one by one. Any key or
## click skips to the end. The loot shows as item pictures (with "+N more" past a row's worth), and online a squad
## line says how each teammate is doing.

## The player chose to watch a teammate (peer id).
signal spectate_pressed(peer: int)

const WIDTH := 680.0
const AMBER := Color("f0a03a")
## The moment's timing (seconds): the fade, the stamp's drop, the value's count, a chip's delay after the one before.
const FADE_OUT := 0.9
const FADE_OUT_DEAD := 1.4
const STAMP_DROP := 0.22
const COUNT_TIME := 0.9
const CHIP_STEP := 0.08
## How dark the world gets behind the panel.
const DIM := 0.86
## Loot pictures: tile size, and the most shown before "+N more".
const TILE := 54.0
const MOST_TILES := 10   # (0.40.39: one row, so the panel never outgrows a 720 px screen)

var raid: Raid

## What killed you (DeathCause.text), set before show_result.
var death_text := ""

var _panel: PanelContainer
var _stamp: Control
var _subtitle: Label
var _loot_title: Label
var _loot: Label
var _tag: Control
var _kept: Label
var _hero: PanelContainer
var _chips: HBoxContainer
var _spectate: Button
var _spectate_peer := 0

var _stamp_text := ""
var _stamp_color := HudStyle.EXTRACT
var _tag_text := ""
var _extracted := false
var _dim: ColorRect
var _loot_tiles: HFlowContainer
var _squad: Label
var _goals: Label
## Where the moment is (seconds since it started; -1 = not playing), and the fade it uses this time.
var _anim_t := -1.0
var _fade := FADE_OUT
var _played := false
var _stamp_scale := 1.0
var _stamp_landed := false
var _value_shown := -1
var _next_tick := 0.0
var _squad_check := 0.0


func _init(owner_raid: Raid) -> void:
	raid = owner_raid
	visible = false
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build()


func show_result(kills: int) -> void:
	_extracted = raid.result == "extracted"
	if not _played:   # (not again when you come back from spectating)
		UISounds.play(self, UISounds.EXTRACTED if _extracted else UISounds.DIED, -6.0)
		if raid.result != "left":
			Music.sting(&"extract" if _extracted else &"death")
	match raid.result:
		"extracted":
			_stamp_text = "EXTRACTED"
			_stamp_color = HudStyle.EXTRACT
			_subtitle.text = "You made it out via %s." % raid.extract_used
		"mia":
			_stamp_text = "MISSING IN ACTION"
			_stamp_color = AMBER
			_subtitle.text = "The raid timer ran out. Everything you carried is gone."
		"left":
			_stamp_text = "LEFT THE RAID"
			_stamp_color = AMBER
			_subtitle.text = "You left the raid. Everything you carried is gone."
		_:
			_stamp_text = "KILLED IN ACTION"
			_stamp_color = HudStyle.BLOOD
			_subtitle.text = death_text if death_text != "" else "Everything you carried is gone."

	_loot.text = "nothing" if raid.loot_items.is_empty() else ""
	_loot.visible = raid.loot_items.is_empty()
	_fill_loot_tiles()
	_set_value(raid.loot_value)
	_kept.text = "Your gear is waiting in the hideout." if _extracted else "Only your secure pocket made it back."
	# (0.41.33) the first death or two: what to do now, in place of only what was lost.
	if raid.result != "extracted" and int(Profile.stats["extracts"]) == 0 and int(Profile.stats["deaths"]) <= 2:
		_kept.text = "Your stash is safe at home. Broke? There's a free kit for every raid."
	elif _extracted and Tips.on() and int(Profile.stats["extracts"]) <= 2:
		_kept.text = "It's all yours. At home, put it in your stash or sell it."
	_loot_title.text = best_find() if _extracted else "LOOT"
	_goals.text = goals_text()
	_goals.visible = _goals.text != ""
	var outcome: Dictionary = Characters.last_raid
	_fill_hero(outcome)
	for chip in _chips.get_children():
		chip.queue_free()
	for entry in [["KILLS", str(kills)], ["MONEY", ItemDB.money(Profile.money)], ["RAIDS", str(int(Profile.stats["raids"]))],
			["EXTRACTS", str(int(Profile.stats["extracts"]))], ["DEATHS", str(int(Profile.stats["deaths"]))]]:
		_chips.add_child(_chip(entry[0], entry[1]))
	_show_squad()
	_stamp.queue_redraw()
	_tag.queue_redraw()
	visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	# The moment plays the first time only (coming back from spectating shows the screen as it ends).
	if _played:
		_finish_moment()
	else:
		_played = true
		_start_moment()


## "LOOT  ·  BEST FIND: GOLD WATCH, $4,000": the thing worth most you found in the raid.
func best_find() -> String:
	var best: Array = []
	for item: Array in raid.loot_items:
		if item.size() > 3 and item[3] and (best.is_empty() or ItemDB.value(item[0]) > ItemDB.value(best[0])):
			best = item
	if best.is_empty() or ItemDB.value(best[0]) < 1000:
		return "LOOT"
	return "LOOT  ·  BEST FIND: %s, %s" % [String(best[2]).to_upper(), ItemDB.money(ItemDB.value(best[0]))]


## Quests this raid finished, or the open one you're nearest to finishing: "NEXT  Zeroing In 3/5".
static func goals_text() -> String:
	if not Quests.just_finished.is_empty():
		return "DONE  " + "  ·  ".join(Quests.just_finished.slice(0, 2).map(func(id: String) -> String:
			return "%s, %s" % [Quests.entry(id)["name"], Quests.reward_text(id)]))
	var best := ""
	var most := -1.0
	for id in Quests.daily_of(Quests.today()).filter(func(d: String) -> bool: return not Quests.daily_done(d)) + Quests.open_quests():
		var part := float(Quests.progress(id)) / int(Quests.entry(id)["count"])
		if part > most:
			most = part
			best = id
	return "NEXT  %s  %d/%d" % [Quests.entry(best)["name"], Quests.progress(best), int(Quests.entry(best)["count"])] if best != "" else ""


## The squad line and the SPECTATE button, as the squad is now. Extracted or dead, you can watch a teammate who's still
## in (extracted too since 0.16.11, owner asked).
func _show_squad() -> void:
	_squad.text = squad_line()
	_squad.visible = _squad.text != ""
	_spectate_peer = Spectator.watchable_teammate()
	_spectate.visible = _spectate_peer != 0
	_goals.visible = _goals.text != "" and not _spectate.visible   # (the panel has to fit a 720 px screen)
	_spectate.text = "SPECTATE %s" % NameFilter.clean(String(Network.main.names.get(_spectate_peer, "")), "Teammate").to_upper()


## How each teammate is doing, online ("BRAVO: EXTRACTED · CHARLIE: KILLED"); "" offline or alone.
static func squad_line() -> String:
	if not Network.main.in_online_raid():
		return ""
	var parts: PackedStringArray = []
	for peer in Network.main.teammates:
		var name := NameFilter.clean(String(Network.main.names.get(peer, "")), "Teammate").to_upper()
		var state: Array = Network.main.states.get(peer, [])
		var how := "LEFT"
		if not state.is_empty():
			var flags := int(state[4])
			if flags & Hitbox.FLAG_EXTRACTED:
				how = "EXTRACTED"
			elif flags & Hitbox.FLAG_DEAD:
				how = "KILLED"
			elif flags & Hitbox.FLAG_DOWNED:
				how = "DOWN"
			else:
				how = "STILL IN"
		parts.append("%s: %s" % [name, how])
	return "SQUAD  " + "  ·  ".join(parts) if not parts.is_empty() else ""


## The tag's words with the value shown at `value`.
func _set_value(value: int) -> void:
	_value_shown = value
	_tag_text = ("KEPT  %s" if _extracted else "LOST  %s") % ItemDB.money(value)
	_tag.queue_redraw()


## The loot as item pictures, up to MOST_TILES, then a "+N" tile.
func _fill_loot_tiles() -> void:
	for tile in _loot_tiles.get_children():
		tile.queue_free()
	var items: Array = raid.loot_items
	var shown := items.size() if items.size() <= MOST_TILES else MOST_TILES - 1
	for i in shown:
		_loot_tiles.add_child(_loot_tile(String(items[i][0]), int(items[i][1]), String(items[i][2])))
	if shown < items.size():
		_loot_tiles.add_child(_loot_tile("", 0, "+%d" % (items.size() - shown)))


## One loot picture: a sunk-in square with the item's icon (or its name when it has none) and its count.
func _loot_tile(id: String, count: int, title: String) -> Control:
	var tile := Control.new()
	tile.custom_minimum_size = Vector2(TILE, TILE)
	tile.tooltip_text = title if id != "" else ""
	tile.mouse_filter = Control.MOUSE_FILTER_PASS
	var icon: Texture2D = ItemIcons.get_icon(id) if id != "" else null
	tile.draw.connect(func() -> void:
		var rect := Rect2(Vector2.ZERO, tile.size)
		HudStyle.draw_well(tile, rect)
		if icon != null:
			tile.draw_texture_rect(icon, ItemIcons.fit(icon, rect.grow(-4)), false)
		else:
			HudStyle.draw_centered(tile, title.left(6), rect, 10 if id != "" else 16, HudStyle.INK, HudStyle.label_font() if id != "" else null)
		if count > 1:
			HudStyle.draw_text(tile, "x%d" % count, Vector2(4, TILE - 4), 12, HudStyle.INK, TILE - 8, 2))
	return tile


## Starts the moment: everything hidden, the world fading out.
func _start_moment() -> void:
	_fade = FADE_OUT if _extracted else FADE_OUT_DEAD
	_anim_t = 0.0
	_stamp_landed = false
	_stamp_scale = 2.4
	_next_tick = 0.0
	_dim.color = Color(_dim_color(), 0.0)
	_panel.modulate.a = 0.0
	_panel.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED   # (clicks skip the moment instead)
	for chip in _chips.get_children():
		chip.modulate.a = 0.0
	_set_value(0)


## Jumps to the end of the moment.
func _finish_moment() -> void:
	_anim_t = -1.0
	_stamp_scale = 1.0
	_dim.color = Color(_dim_color(), DIM)
	_panel.modulate.a = 1.0
	_panel.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_INHERITED
	for chip in _chips.get_children():
		chip.modulate.a = 1.0
	_set_value(raid.loot_value)
	_stamp.queue_redraw()


## Black when you got out, a dark red when you didn't.
func _dim_color() -> Color:
	return Color.BLACK if _extracted else Color(0.1, 0.0, 0.0)


func _process(delta: float) -> void:
	# The rest of the squad plays on while this is up: keep how they're doing, and who you can watch, right.
	_squad_check -= delta
	if visible and _squad_check <= 0.0 and Network.main.in_online_raid():
		_squad_check = 0.5
		_show_squad()
	if _anim_t < 0.0:
		return
	_anim_t += delta
	var t := _anim_t
	_dim.color = Color(_dim_color(), DIM * smoothstep(0.0, 1.0, t / _fade))
	var shown := t - _fade   # time since the panel started to come up
	if shown < 0.0:
		return
	_panel.modulate.a = clampf(shown / 0.18, 0.0, 1.0)
	# The stamp drops from big and lands with a thump.
	var k := clampf(shown / STAMP_DROP, 0.0, 1.0)
	_stamp_scale = 1.0 + 1.4 * (1.0 - k) * (1.0 - k)
	_stamp.queue_redraw()
	if k >= 1.0 and not _stamp_landed:
		_stamp_landed = true
		UISounds.play(self, UISounds.BOX, -4.0)
	# The value counts up, ticking.
	var counted := shown - STAMP_DROP - 0.15
	if counted >= 0.0:
		var c := clampf(counted / COUNT_TIME, 0.0, 1.0)
		var value := roundi(raid.loot_value * (1.0 - pow(1.0 - c, 3.0)))
		if value != _value_shown:
			_set_value(value)
			if counted >= _next_tick and c < 1.0:
				_next_tick = counted + 0.07
				UISounds.play(self, UISounds.CLICK, -16.0)
		if c >= 1.0 and _extracted and raid.loot_value > 0 and _next_tick >= 0.0:
			_next_tick = -1.0
			UISounds.play(self, UISounds.BUY, -8.0)
	# The chips, one by one.
	var chips := _chips.get_children()
	for i in chips.size():
		chips[i].modulate.a = clampf((shown - STAMP_DROP - i * CHIP_STEP) / 0.15, 0.0, 1.0)
	if counted >= COUNT_TIME and shown - STAMP_DROP - chips.size() * CHIP_STEP > 0.2:
		_finish_moment()


func _gui_input(event: InputEvent) -> void:
	# Any click or tap while the moment plays skips it (and doesn't press a button underneath).
	if _anim_t >= 0.0 and (event is InputEventMouseButton or event is InputEventScreenTouch) and event.pressed:
		_finish_moment()
		accept_event()


func _unhandled_key_input(event: InputEvent) -> void:
	if visible and _anim_t >= 0.0 and event.pressed:
		_finish_moment()
		get_viewport().set_input_as_handled()


## True while the moment is still playing (for the tests).
func playing() -> bool:
	return _anim_t >= 0.0


## What the screen says, for the tests: {stamp, value, spectate (the button's text, "" when hidden)}.
func summary() -> Dictionary:
	return {"stamp": _stamp_text, "value": _tag_text, "spectate": _spectate.text if _spectate.visible else ""}


func _build() -> void:
	_dim = ColorRect.new()
	_dim.color = Color(0, 0, 0, DIM)
	_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	SafeArea.fit(center)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	_panel = PanelContainer.new()
	_panel.custom_minimum_size = Vector2(WIDTH, 0)
	_panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	_panel.draw.connect(func() -> void: HudStyle.draw_plate(_panel, Rect2(Vector2.ZERO, _panel.size), HudStyle.OUTLINE, HudStyle.FACE, 4.0))
	center.add_child(_panel)
	var margin := MarginContainer.new()
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 32)
	margin.add_theme_constant_override("margin_top", 28)
	margin.add_theme_constant_override("margin_bottom", 28)
	_panel.add_child(margin)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 9)
	margin.add_child(vbox)

	# The result, stamped.
	_stamp = Control.new()
	_stamp.custom_minimum_size = Vector2(0, 76)
	_stamp.draw.connect(_draw_stamp)
	vbox.add_child(_stamp)
	_subtitle = _text(vbox, 20, HudStyle.INK_DIM)

	vbox.add_child(_groove())
	_loot_title = _text(vbox, 20, HudStyle.INK_DIM)
	_loot_title.text = "LOOT"
	_loot = _text(vbox, 20, HudStyle.INK)
	_loot_tiles = HFlowContainer.new()
	_loot_tiles.alignment = FlowContainer.ALIGNMENT_CENTER
	_loot_tiles.add_theme_constant_override("h_separation", 6)
	_loot_tiles.add_theme_constant_override("v_separation", 6)
	_loot_tiles.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(_loot_tiles)

	# What it was worth, on a tag.
	_tag = Control.new()
	_tag.custom_minimum_size = Vector2(0, 54)
	_tag.draw.connect(_draw_tag)
	vbox.add_child(_tag)
	_kept = _text(vbox, 20, HudStyle.INK_DIM)
	# (0.40.39, the SHOP's look) who you raided as: their picture, the XP they earned and their level bar.
	_hero = PanelContainer.new()
	_hero.add_theme_stylebox_override("panel", UiKit.box(HudStyle.DEEP, Color.BLACK, 2, 2, 8))
	_hero.visible = false
	vbox.add_child(_hero)
	_goals = _text(vbox, 20, HudStyle.BRASS)
	_goals.visible = false
	_squad = _text(vbox, 16, HudStyle.INK)
	_squad.visible = false

	vbox.add_child(_groove())
	_chips = HBoxContainer.new()
	_chips.alignment = BoxContainer.ALIGNMENT_CENTER
	_chips.add_theme_constant_override("separation", 8)
	vbox.add_child(_chips)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 6)
	vbox.add_child(spacer)
	_spectate = Button.new()
	_spectate.custom_minimum_size = Vector2(0, 52)
	_spectate.focus_mode = Control.FOCUS_NONE
	_spectate.visible = false
	LootUI.style_button(_spectate, 30)
	_spectate.pressed.connect(func() -> void: spectate_pressed.emit(_spectate_peer))
	vbox.add_child(_spectate)
	var button := Button.new()
	button.text = "BACK TO HIDEOUT"
	button.custom_minimum_size = Vector2(0, 52)
	button.focus_mode = Control.FOCUS_NONE
	LootUI.style_button(button, 30, HudStyle.HAZARD)   # (0.40.39: the way on, in the big yellow like PLAY AS)
	button.pressed.connect(func() -> void: get_tree().change_scene_to_file("res://scenes/hideout_world.tscn"))
	vbox.add_child(button)


## The result as an ink stamp: a double border and the words, in the result's color, a bit worn.
func _draw_stamp() -> void:
	if _stamp_text == "":
		return
	var size := 50
	var f := HudStyle.font(size)
	var text_w := HudStyle.text_width(_stamp_text, size, f) - 1.0
	var box := Rect2(Vector2(roundf((_stamp.size.x - text_w) * 0.5) - 22, 4), Vector2(text_w + 44, 68))
	var ink := Color(_stamp_color, 0.95 * clampf(2.6 - _stamp_scale, 0.3, 1.0))
	# (0.40.7) Dropping in: drawn bigger round its centre until it lands.
	if _stamp_scale != 1.0:
		var mid := box.get_center()
		_stamp.draw_set_transform(mid * (1.0 - _stamp_scale), 0.0, Vector2.ONE * _stamp_scale)
	_stamp.draw_rect(box, Color(_stamp_color, 0.08))
	_stamp.draw_rect(box, ink, false, 4.0)
	_stamp.draw_rect(box.grow(-8), Color(ink, 0.75), false, 2.0)
	HudStyle.draw_centered(_stamp, _stamp_text, box, size, ink, f)
	# Worn ink: a few gaps punched in the border, the same every time.
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(_stamp_text)
	for i in 10:
		var on_top := i % 2 == 0
		var x := rng.randf_range(box.position.x + 10, box.end.x - 14)
		var y := box.position.y - 2 if on_top else box.end.y - 2
		_stamp.draw_rect(Rect2(Vector2(roundf(x), y), Vector2(rng.randi_range(3, 7), 4)), HudStyle.FACE)
	_stamp.draw_set_transform(Vector2.ZERO)


## The loot's value on a tag: brass "KEPT" when you made it out, red "LOST" when you didn't.
func _draw_tag() -> void:
	if _tag_text == "":
		return
	var size := 40
	var text_w := HudStyle.text_width(_tag_text, size) - 1.0
	var rect := Rect2(Vector2(roundf((_tag.size.x - text_w) * 0.5) - 20, 2), Vector2(text_w + 40, 48))
	var face := HudStyle.BRASS if _extracted else HudStyle.BLOOD
	HudStyle.draw_block(_tag, rect, face, face.lightened(0.3), face.darkened(0.4), 3.0)
	HudStyle.draw_rivet(_tag, rect.position + Vector2(7, 7))
	HudStyle.draw_rivet(_tag, Vector2(rect.end.x - 10, rect.position.y + 7))
	HudStyle.draw_centered(_tag, _tag_text, rect, size, HudStyle.DEEP if _extracted else HudStyle.INK, null, not _extracted)


## A stat chip: a sunk-in box with the name over the number (0.40.39: both in the big pixel font; the name was a
## blur at size 8).
func _chip(title: String, value: String) -> Control:
	var chip := Control.new()
	var width := maxf(HudStyle.text_width(value, 30), HudStyle.text_width(title, 20)) + 20.0
	chip.custom_minimum_size = Vector2(maxf(width, 84.0), 62)
	chip.draw.connect(func() -> void:
		var rect := Rect2(Vector2.ZERO, chip.size)
		HudStyle.draw_well(chip, rect)
		HudStyle.draw_centered(chip, title, Rect2(0, 3, chip.size.x, 22), 20, HudStyle.INK_DIM)
		HudStyle.draw_centered(chip, value, Rect2(0, 24, chip.size.x, 34), 30, HudStyle.INK))
	return chip


## The character card: picture, "VEGA +115 XP", level badge and bar (hidden when there's no outcome).
func _fill_hero(outcome: Dictionary) -> void:
	for child in _hero.get_children():
		_hero.remove_child(child)
		child.queue_free()
	_hero.visible = not outcome.is_empty()
	if outcome.is_empty():
		return
	var id := str(outcome["id"])
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	_hero.add_child(row)
	var face := UiKit.portrait(id, Characters.skin_of(Profile.characters, id))
	face.custom_minimum_size = Vector2(42, 58)
	row.add_child(face)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(words)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	words.add_child(head)
	head.add_child(UiKit.heading(str(Characters.LIST[id]["name"]).to_upper(), 30))
	head.add_child(UiKit.note("+%d XP" % int(outcome["xp"]), HudStyle.BRASS))
	if int(outcome["levels_gained"]) > 0:
		head.add_child(UiKit.tag("LEVEL UP!", HudStyle.EXTRACT))
	if int(outcome["bounty"]) > 0:
		head.add_child(UiKit.note("BOUNTY +%s" % ItemDB.money(int(outcome["bounty"])), HudStyle.EXTRACT))
	var bar_row := HBoxContainer.new()
	bar_row.add_theme_constant_override("separation", 8)
	words.add_child(bar_row)
	bar_row.add_child(UiKit.tag("LV %d" % int(outcome["level"]), HudStyle.BRASS))
	var c := Characters.char_of(Profile.characters, id)
	var progress := Characters.level_progress(int(c.get("xp", 0)))
	var bar := UiKit.bar(float(progress[0]) / float(progress[1]) if int(progress[1]) > 0 else 1.0, HudStyle.BRASS, 12.0)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar_row.add_child(bar)


## A thin groove across the panel (dark line over a light one).
func _groove() -> Control:
	var groove := Control.new()
	groove.custom_minimum_size = Vector2(0, 2)
	groove.draw.connect(func() -> void:
		groove.draw_rect(Rect2(0, 0, groove.size.x, 1), HudStyle.FACE_DK)
		groove.draw_rect(Rect2(0, 1, groove.size.x, 1), HudStyle.FACE_HI))
	return groove


## A centered, wrapping line in the HUD's pixel font (letter-spaced, so mixed case reads cleanly).
func _text(parent: Control, size: int, color: Color) -> Label:
	var label := Label.new()
	HudStyle.style_label(label, size, color)
	label.add_theme_font_override("font", HudStyle.spaced_font(size))
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(label)
	return label
