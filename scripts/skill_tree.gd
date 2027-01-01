class_name SkillTree
extends Control
## The upgrade points as a skill tree in its own menu (owner 2026-11-20: "the traits screen to kinda be like a skill
## tree in its own menu"), opened from the CHARACTERS screen (CharacterScreen.open_tree). Remade in 0.41.66 (owner:
## "looks so bad", more modern): the character stands at the bottom and three glowing branches grow out of them, each in
## its own colour. Left and right are the two upsides (12 small steps of +1%, or +0.5% for Move Speed, leading up to the
## skill's picture), the middle is the passive (three big ranks: 1 free, 2 and 3 for 3 points each). Pressing any of it picks that skill, and
## the panel on the right says what it does, what you have now and what the next step gives, with the UPGRADE button.
## Its downsides only grow with level (0.39.16, owner 2026-11-22), listed in red on the panel. A branch is bought from
## the bottom up (Characters.spend, through CharacterScreen.spend so the pockets and the save follow).
## Only the look lives here: the rules, costs and numbers are Characters'.

const BRANCHES: Array[String] = ["u0", "p", "u1"]
const COLORS := {"u0": Color("5aa9f0"), "p": Color("f0b443"), "u1": Color("8fd14f")}
const BACK := Color("111417")
const LINE_OFF := Color("343b43")
const NODE_OFF := Color("1c2025")
const PANEL_WIDTH := 320.0
## Half the width of the diamonds: an upside's steps, the passive's ranks, the picture at an upside's end.
const STEP_R := 10.0
const RANK_R := 46.0
const EMBLEM_R := 60.0
## What you can press on a step, bigger than it looks (thumbs).
const TOUCH := 44.0

## The skill's short name on the tree, and what it does in plain words.
const SKILLS := {
	"move": ["MOVE SPEED", "You walk, crouch and sprint faster."],
	"reload": ["RELOADING", "Reloading takes less time."],
	"stamina_max": ["STAMINA", "You can sprint and jump for longer before you're out of breath."],
	"recoil": ["RECOIL", "Your guns kick less when you shoot."],
	"ads": ["AIMING", "You bring your gun up to aim in less time."],
	"hearing": ["HEARING", "You hear other people's footsteps from further away."],
	"heal_time": ["HEALING", "Bandages and other meds take less time to use."],
	"swap": ["GUN SWAP", "Changing guns takes less time."],
	"stamina_regen": ["RECOVERY", "Your stamina comes back faster."],
	"jump": ["JUMPING", "You jump higher."],
	"search": ["LOOTING", "Searching containers takes less time."],
	"hip_spread": ["HIP FIRE", "Shots without aiming land closer together."],
}

var screen: Node
## The branch the panel shows.
var picked := "u0"
var _area: Control
## branch key -> Array[Button], bottom first ("p" starts with rank 1, which every character has). See-through: the tree
## itself is drawn by _draw_tree.
var _nodes := {}
## Upside key -> the see-through button over the picture at its end.
var _emblems := {}
var _heads := {}
var _values := {}
var _title: Label
var _role: Label
var _level: Label
var _face: TextureRect
var _points: Label
var _points_big: Label
var _points_bar: Control
var _card: PanelContainer
var _card_box: VBoxContainer
var _upgrade: Button
var _why: Label
var _downsides: VBoxContainer
var _reset: Button
## branch key -> the line from the character through its steps, and how far along it each step is (0-1).
var _paths := {}
var _stops := {}
var _time := 0.0
## The step just bought, for its burst: [branch, step, when].
var _burst := []


func _init(owner_screen: Node) -> void:
	screen = owner_screen
	name = "SkillTree"
	visible = false
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var background := ColorRect.new()
	background.color = BACK
	background.set_anchors_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)
	var columns := HBoxContainer.new()
	columns.set_anchors_preset(Control.PRESET_FULL_RECT)
	columns.add_theme_constant_override("separation", 0)
	add_child(columns)
	_area = Control.new()
	_area.name = "Tree"
	_area.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_area.clip_contents = true
	_area.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_area.draw.connect(_draw_tree)
	_area.resized.connect(_layout)
	columns.add_child(_area)
	_build_tree()
	_build_panel(columns)
	set_process(false)


func _build_tree() -> void:
	# Soft light in each branch's colour, and the character's in the middle.
	for key: String in BRANCHES:
		var light := UiKit.glow(COLORS[key], 0.13 if key != "p" else 0.16, Vector2(0.5, 0.5))
		light.name = "Light_" + key
		light.anchor_left = {"u0": -0.2, "p": 0.1, "u1": 0.5}[key]
		light.anchor_right = {"u0": 0.5, "p": 0.9, "u1": 1.2}[key]
		light.anchor_top = -0.35 if key != "p" else 0.35
		light.anchor_bottom = 0.85 if key != "p" else 1.35
		light.show_behind_parent = true
		_area.add_child(light)
	_title = _label("", 50, HudStyle.INK)
	_title.position = Vector2(24, 12)
	_area.add_child(_title)
	_role = _label("SKILL TREE", 20, HudStyle.INK_DIM)
	_role.position = Vector2(26, 62)
	_area.add_child(_role)
	_face = TextureRect.new()
	_face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_face.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_area.add_child(_face)
	_level = UiKit.tag("", HudStyle.BRASS)
	_area.add_child(_level)
	for key: String in BRANCHES:
		var list: Array[Button] = []
		for i in _count(key):
			var node := _hit_button("%s_%d" % [key, i])
			node.pressed.connect(func() -> void: pick(key))
			list.append(node)
		_nodes[key] = list
		if key != "p":
			var emblem := _hit_button(key + "_emblem")
			emblem.pressed.connect(func() -> void: pick(key))
			_emblems[key] = emblem
		_heads[key] = _label("", 30, HudStyle.INK)
		_values[key] = _label("", 20, COLORS[key])
		for label: Label in [_heads[key], _values[key]]:
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			label.size = Vector2(300, 0)
			_area.add_child(label)


## A button that draws nothing: the tree's drawing shows it.
func _hit_button(id: String) -> Button:
	var b := Button.new()
	b.name = id
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		b.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	_area.add_child(b)
	return b


func _build_panel(columns: Control) -> void:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(PANEL_WIDTH, 0)
	var face := UiKit.box(Color("1b1f24"), Color("2c323a"), 0, 0)
	face.border_width_left = 2
	panel.add_theme_stylebox_override("panel", face)
	columns.add_child(panel)
	var box := UiKit.margin(panel, 16)
	box.add_theme_constant_override("separation", 10)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	box.add_child(top)
	_points_big = _label("0", 50, HudStyle.HAZARD)
	top.add_child(_points_big)
	var words := VBoxContainer.new()
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.add_theme_constant_override("separation", 0)
	top.add_child(words)
	words.add_child(_label("POINTS", 20, HudStyle.INK))
	words.add_child(_label("TO SPEND", 20, HudStyle.INK))
	var back := UiKit.menu_button("BACK", close, HudStyle.FACE, 20, 48.0)
	back.name = "Back"
	back.custom_minimum_size.x = 96
	top.add_child(back)
	_points_bar = UiKit.bar(0.0, HudStyle.HAZARD, 10.0)
	box.add_child(_points_bar)
	_points = _label("", 20, HudStyle.INK_DIM)
	box.add_child(_points)
	_card = PanelContainer.new()
	_card.name = "Skill"
	_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(_card)
	_card_box = UiKit.margin(_card, 14)
	_why = UiKit.note("", HudStyle.INK_DIM, true)
	_why.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_upgrade = UiKit.menu_button("", func() -> void: buy(picked, _owned(_character(), picked)), HudStyle.HAZARD, 30, 58.0)
	_upgrade.name = "Upgrade"
	box.add_child(_upgrade)
	box.add_child(_why)
	_downsides = VBoxContainer.new()
	_downsides.name = "Downsides"
	_downsides.add_theme_constant_override("separation", 2)
	box.add_child(_downsides)
	_reset = UiKit.menu_button("", func() -> void:
		screen.reset_points()
		refresh(), HudStyle.FACE, 20, 44.0)
	_reset.name = "Reset"
	box.add_child(_reset)


## Words in the pixel font, at its sizes (20, 30, 50).
func _label(text: String, size: int, color: Color) -> Label:
	var label := UiKit.heading(text, size, color)
	label.add_theme_font_override("font", HudStyle.spaced_font(size))
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


## How many nodes a branch has (the passive's first is rank 1, always owned).
static func _count(key: String) -> int:
	return 3 if key == "p" else Characters.UPSIDE_MAX


func open() -> void:
	visible = true
	_burst = []
	# Start on the first skill a point can go on.
	picked = "u0"
	for key: String in ["u0", "u1", "p"]:
		if Characters.can_spend(_character(), key):
			picked = key
			break
	refresh()
	_layout.call_deferred()
	set_process(true)


func close() -> void:
	visible = false
	set_process(false)
	screen.refresh()


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_time += delta
	_area.queue_redraw()


func _id() -> String:
	return str(screen.showing)


func _character() -> Dictionary:
	return Characters.char_of(Profile.characters, _id())


func _unlocked() -> bool:
	return screen._unlocked(_id())


## How many nodes of `key` are bought (the passive's rank 1 counts).
func _owned(c: Dictionary, key: String) -> int:
	return Characters.passive_rank(c) if key == "p" else int(c["spent"].get(key, 0))


## The stat an upside changes.
func _stat(key: String) -> String:
	return str(Characters.LIST[_id()]["traits"][0 if key == "u0" else 1][0])


func _passive() -> Dictionary:
	return Characters.PASSIVES[Characters.LIST[_id()]["passive"]]


func _icon(key: String) -> Texture2D:
	return SkillIcons.texture(str(Characters.LIST[_id()]["passive"]) if key == "p" else _stat(key))


static func _percent(value: float) -> String:
	return "%s%.1f%%" % ["+" if value >= 0.0 else "", value * 100.0]


## An upside's value with `steps` points on it, at the level the character is now.
func _value(key: String, steps: int) -> float:
	var trial := _character().duplicate(true)
	trial["spent"][key] = steps
	return Characters.trait_value(_id(), trial, 0 if key == "u0" else 1)


func refresh() -> void:
	var state := Profile.characters
	var id := _id()
	var c := _character()
	var earned := Characters.char_earned(c)
	_title.text = str(Characters.LIST[id]["name"]).to_upper()
	_points_big.text = str(Characters.points_left(state, id))
	_points.text = "%d OF %d EARNED" % [earned, Characters.MAX_POINTS]
	_points_bar.set_meta("fraction", float(earned) / Characters.MAX_POINTS)
	_points_bar.queue_redraw()
	_points.tooltip_text = "1 per level, 2 per expedition escape"
	_face.texture = UiKit.portrait_texture(id, Characters.skin_of(state, id))
	_face.modulate = Color.WHITE if _unlocked() else Color(0.45, 0.45, 0.5)
	_level.text = "LEVEL %d" % Characters.level(state, id)
	for key: String in BRANCHES:
		var owned := _owned(c, key)
		var open_to_buy := _unlocked() and Characters.can_spend(c, key)
		if key == "p":
			_heads[key].text = str(_passive()["name"]).to_upper()
			_values[key].text = "RANK %d OF 3" % owned
		else:
			_heads[key].text = str(SKILLS[_stat(key)][0])
			_values[key].text = _percent(_value(key, owned))
		var list: Array = _nodes[key]
		for i in list.size():
			var node: Button = list[i]
			node.set_meta("state", "owned" if i < owned else ("next" if i == owned and open_to_buy else "locked"))
			node.tooltip_text = "Rank %d: %s" % [i + 1, _passive()["rank_text"][i]] if key == "p" \
				else "Step %d: %s" % [i + 1, _percent(_value(key, i + 1))]
	_fill_card(c)
	UiKit.clear(_downsides)
	_downsides.add_child(_label("DOWNSIDES (GROW WITH LEVEL)", 20, HudStyle.BLOOD.lightened(0.15)))
	for index in [2, 3]:
		var row := HBoxContainer.new()
		var what := _label(str(Characters.STAT_NAMES[str(Characters.LIST[id]["traits"][index][0])]), 20, HudStyle.INK_DIM)
		what.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(what)
		row.add_child(_label(_percent(Characters.trait_value(id, c, index)), 20, HudStyle.BLOOD.lightened(0.15)))
		_downsides.add_child(row)
	_reset.text = "RESET POINTS  %s" % ItemDB.money(Characters.RESET_COST)
	_reset.disabled = not _unlocked() or Characters.char_spent(c) == 0 or Profile.money < Characters.RESET_COST
	_area.queue_redraw()


## Shows a branch's skill on the panel.
func pick(key: String) -> void:
	picked = key
	refresh()


## The picked skill: its picture and name, what it does, and what you have now against what the next step gives.
func _fill_card(c: Dictionary) -> void:
	var key := picked
	var color: Color = COLORS[key]
	var owned := _owned(c, key)
	var most := _count(key)
	var maxed := owned >= most
	var face := UiKit.box(Color("14171b"), color.darkened(0.45), 2, 2)
	face.border_width_top = 5
	face.border_color = color
	_card.add_theme_stylebox_override("panel", face)
	UiKit.clear(_card_box)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	_card_box.add_child(head)
	var icon := UiKit.picture(_icon(key), Vector2(48, 48))
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.modulate = color
	head.add_child(icon)
	var words := VBoxContainer.new()
	words.add_theme_constant_override("separation", 0)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(words)
	words.add_child(_label(_heads[key].text, 30, HudStyle.INK))
	words.add_child(_label("MAXED" if maxed else ("RANK %d OF %d" if key == "p" else "STEP %d OF %d") % [owned, most], 20, color))
	var about := str(_passive()["about"]) if key == "p" else str(SKILLS[_stat(key)][1])
	_card_box.add_child(UiKit.note(about, HudStyle.INK_DIM, true))
	if key == "p":
		for i in most:
			_card_box.add_child(_rank_row(i, owned, color))
	else:
		_card_box.add_child(UiKit.meter(most, owned, color, 14.0))
		_card_box.add_child(_now_next(key, owned, maxed, color))
		# Where that number comes from, and where the branch ends.
		for line: Array in [["From your level", _value(key, 0)], ["From points", _value(key, owned) - _value(key, 0)],
				["With all %d steps" % most, _value(key, most)]]:
			var row := HBoxContainer.new()
			var what := _label(line[0], 20, HudStyle.INK_DIM)
			what.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(what)
			row.add_child(_label(_percent(line[1]) if absf(line[1]) > 0.0001 else "0%", 20, HudStyle.INK))
			_card_box.add_child(row)
	var cost := Characters.PASSIVE_RANK_COST if key == "p" else 1
	_upgrade.disabled = maxed or not _unlocked() or not Characters.can_spend(c, key)
	_upgrade.text = "MAXED" if maxed else "UPGRADE  ·  %d PT%s" % [cost, "" if cost == 1 else "S"]
	if maxed:
		_why.text = ""
	elif not _unlocked():
		_why.text = "Unlock %s first." % Characters.LIST[_id()]["name"]
	elif _upgrade.disabled:
		_why.text = "Not enough points. You get 1 per level and 2 per expedition escape."
	else:
		_why.text = ""
	_why.visible = _why.text != ""


## NOW  +7.5%  >  NEXT  +8.5%
func _now_next(key: String, owned: int, maxed: bool, color: Color) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var parts := [["NOW", _percent(_value(key, owned)), HudStyle.INK]]
	if not maxed:
		parts.append(["NEXT", _percent(_value(key, owned + 1)), color])
	for part: Array in parts:
		var box := PanelContainer.new()
		box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		box.add_theme_stylebox_override("panel", UiKit.box(Color("20252b"), Color("20252b"), 0, 0, 10))
		var rows := VBoxContainer.new()
		rows.add_theme_constant_override("separation", 0)
		box.add_child(rows)
		rows.add_child(_label(part[0], 20, HudStyle.INK_DIM))
		rows.add_child(_label(part[1], 30, part[2]))
		row.add_child(box)
	return row


## One rank of the passive: its number, what it gives, lit once you have it.
func _rank_row(i: int, owned: int, color: Color) -> Control:
	var have := i < owned
	var box := PanelContainer.new()
	var face := UiKit.box(Color(color, 0.14) if have else Color("20252b"), color, 0, 0, 10)
	face.border_width_left = 4 if have or i == owned else 0
	box.add_theme_stylebox_override("panel", face)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	box.add_child(row)
	row.add_child(_label("I".repeat(i + 1), 20, color if have or i == owned else HudStyle.INK_DIM))
	(row.get_child(0) as Label).custom_minimum_size.x = 20
	var words := UiKit.note(str(_passive()["rank_text"][i]), HudStyle.INK if have else HudStyle.INK_DIM, true)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(words)
	return box


## Buys node `i` of a branch when it is the next one.
func buy(key: String, i: int) -> void:
	var c := _character()
	picked = key
	if _unlocked() and i == _owned(c, key) and Characters.can_spend(c, key):
		screen.spend(key)
		_burst = [key, i, _time]
		UISounds.play(self, UISounds.BOX_STEP, -12.0, 1.0 + 0.04 * i)
	refresh()


# --- The drawing -----------------------------------------------------------------------------------------------------

## Places the tree: the character at the bottom middle, the upsides sweeping out to both sides, the passive straight up.
func _layout() -> void:
	var w := _area.size.x
	var h := _area.size.y
	if w <= 0.0 or h <= 0.0:
		return
	var middle := w * 0.5
	var feet := h - 46.0
	_face.size = Vector2(128, 176)
	_face.position = Vector2(middle - 64.0, feet - 172.0)
	_level.reset_size()
	_level.position = Vector2(middle - _level.size.x / 2.0, feet + 6.0)
	var reach := clampf(w * 0.33, 240.0, 400.0)
	for key: String in ["u0", "u1"]:
		var side := -1.0 if key == "u0" else 1.0
		var end := Vector2(middle + side * reach, 232.0)
		var points := _even_curve(Vector2(middle + side * 70.0, feet - 14.0), Vector2(middle + side * (70.0 + reach * 0.75), feet - 14.0),
			Vector2(end.x, end.y + EMBLEM_R + (feet - end.y) * 0.55), end + Vector2(0, EMBLEM_R))
		_paths[key] = points
		var stops := []
		for i in Characters.UPSIDE_MAX:
			var along := (i + 0.6) / (Characters.UPSIDE_MAX + 0.1)
			stops.append(along)
			_place(_nodes[key][i], points[roundi(along * (points.size() - 1))], TOUCH)
		_stops[key] = stops
		_place(_emblems[key], end, EMBLEM_R * 1.6)
		_heads[key].position = Vector2(end.x - 150.0, end.y - EMBLEM_R - 66.0)
		_values[key].position = Vector2(end.x - 150.0, end.y - EMBLEM_R - 34.0)
	# The passive: three big ranks from the character's head to the top.
	var low := feet - 172.0 - RANK_R - 14.0
	var high := 82.0 + RANK_R
	for i in 3:
		_place(_nodes["p"][i], Vector2(middle, lerpf(low, high, i / 2.0)), RANK_R * 1.6)
	_paths["p"] = PackedVector2Array([Vector2(middle, feet - 150.0), Vector2(middle, high)])
	_heads["p"].position = Vector2(middle - 150.0, 10.0)
	_values["p"].position = Vector2(middle - 150.0, 42.0)
	_area.queue_redraw()


## A smooth curve from `a` to `d` as evenly spaced points (the engine's own curve class is left out of the web build).
static func _even_curve(a: Vector2, b: Vector2, c: Vector2, d: Vector2) -> PackedVector2Array:
	const FINE := 400
	const POINTS := 160
	var fine := PackedVector2Array()
	var length := 0.0
	for i in FINE + 1:
		fine.append(a.bezier_interpolate(b, c, d, float(i) / FINE))
		if i > 0:
			length += fine[i - 1].distance_to(fine[i])
	var out := PackedVector2Array([a])
	var gone := 0.0
	for i in range(1, FINE + 1):
		gone += fine[i - 1].distance_to(fine[i])
		if gone >= length * out.size() / (POINTS - 1) and out.size() < POINTS - 1:
			out.append(fine[i])
	out.append(d)
	return out


func _place(b: Button, center: Vector2, size: float) -> void:
	b.size = Vector2(size, size)
	b.position = center - b.size / 2.0


static func _center(b: Control) -> Vector2:
	return b.position + b.size / 2.0


static func _diamond(center: Vector2, r: float) -> PackedVector2Array:
	return PackedVector2Array([center + Vector2(0, -r), center + Vector2(r, 0), center + Vector2(0, r), center + Vector2(-r, 0)])


## A filled diamond with a smooth edge line.
func _draw_diamond(center: Vector2, r: float, fill: Color, edge: Color, width := 2.0) -> void:
	var shape := _diamond(center, r)
	_area.draw_colored_polygon(shape, fill)
	shape.append(shape[0])
	shape.append(shape[1])   # (past the corner, so it closes cleanly)
	_area.draw_polyline(shape, edge, width, true)


## A line that glows: two wide faint ones under it.
func _draw_glow_line(points: PackedVector2Array, color: Color) -> void:
	if points.size() < 2:
		return
	_area.draw_polyline(points, Color(color, 0.08), 20.0, true)
	_area.draw_polyline(points, Color(color, 0.18), 10.0, true)
	_area.draw_polyline(points, color, 4.0, true)


func _draw_tree() -> void:
	if not _paths.has("p"):
		return
	var c := _character()
	# A quiet pattern of big diamonds behind it all.
	var middle := _area.size.x * 0.5
	for ring in 6:
		var shape := _diamond(Vector2(middle, _area.size.y - 100.0), 170.0 + 130.0 * ring)
		shape.append(shape[0])
		_area.draw_polyline(shape, Color(1, 1, 1, 0.022), 2.0, true)
	for key: String in BRANCHES:
		_draw_path(key, _owned(c, key))
	# The stand under the character.
	var stand := Vector2(middle, _area.size.y - 52.0)
	for step in [[92.0, Color(HudStyle.BRASS, 0.12)], [74.0, Color("23282e")], [68.0, Color("2f363e")]]:
		_area.draw_set_transform(stand, 0.0, Vector2(1.0, 0.24))
		_area.draw_circle(Vector2.ZERO, step[0], step[1], true, -1.0, true)
	_area.draw_set_transform(Vector2.ZERO)
	for key: String in BRANCHES:
		if key == "p":
			_draw_ranks(_owned(c, key))
		else:
			_draw_steps(key, _owned(c, key))
	if not _burst.is_empty():
		_draw_burst()


## The branch's line: lit up to the last bought step, with a spark running along the lit part.
func _draw_path(key: String, owned: int) -> void:
	var points: PackedVector2Array = _paths[key]
	var color: Color = COLORS[key]
	_area.draw_polyline(points, LINE_OFF, 4.0, true)
	if not _unlocked() or owned == 0:
		return
	var lit := PackedVector2Array()
	if key == "p":
		lit = PackedVector2Array([points[0], _center(_nodes[key][owned - 1])])
	else:
		var share := 1.0 if owned >= Characters.UPSIDE_MAX else float(_stops[key][owned - 1])
		lit = points.slice(0, maxi(roundi(share * (points.size() - 1)) + 1, 2))
	_draw_glow_line(lit, color)
	var along := fposmod(_time * 0.35, 1.0) * (lit.size() - 1)
	var at := int(along)
	var spark := lit[at].lerp(lit[mini(at + 1, lit.size() - 1)], along - at)
	_area.draw_circle(spark, 9.0, Color(color.lightened(0.4), 0.25), true, -1.0, true)
	_area.draw_circle(spark, 4.0, Color.WHITE, true, -1.0, true)


func _draw_steps(key: String, owned: int) -> void:
	var color: Color = COLORS[key] if _unlocked() else HudStyle.FACE_HI
	var beat := 0.5 + 0.5 * sin(_time * 4.0)
	for i in Characters.UPSIDE_MAX:
		var node: Button = _nodes[key][i]
		var at := _center(node)
		var over := 2.0 if node.is_hovered() else 0.0
		_area.draw_colored_polygon(_diamond(at, STEP_R + 5.0 + over), BACK)   # (a gap in the line round each step)
		match str(node.get_meta("state", "locked")):
			"owned":
				_draw_diamond(at, STEP_R + over, color, color.lightened(0.45))
			"next":
				_draw_diamond(at, STEP_R + 6.0 + 3.0 * beat, Color(color, 0.12), Color(color, 0.55 - 0.3 * beat), 2.0)
				_draw_diamond(at, STEP_R + 1.0 + over, NODE_OFF, Color.WHITE, 2.5)
			_:
				_draw_diamond(at, STEP_R - 1.0 + over, NODE_OFF, Color("56606b"))
	_draw_big(key, _center(_emblems[key]), EMBLEM_R, 4, owned > 0, owned >= Characters.UPSIDE_MAX, _emblems[key].is_hovered())


func _draw_ranks(owned: int) -> void:
	for i in 3:
		var node: Button = _nodes["p"][i]
		var at := _center(node)
		var next := str(node.get_meta("state", "locked")) == "next"
		if next:
			var beat := 0.5 + 0.5 * sin(_time * 4.0)
			_draw_diamond(at, RANK_R + 5.0 + 4.0 * beat, Color(COLORS["p"], 0.08), Color(COLORS["p"], 0.55 - 0.3 * beat), 2.0)
		_draw_big("p", at, RANK_R, 2, i < owned, i < owned, node.is_hovered(), next, i + 1)


## A big diamond with the skill's picture: dark with a grey edge, its colour once it has points, filled when full.
func _draw_big(key: String, at: Vector2, r: float, scale: int, lit: bool, full: bool, hovered: bool, next := false, rank := 0) -> void:
	var color: Color = COLORS[key]
	if not _unlocked():
		lit = false
		full = false
	if full:
		for glow in [16.0, 9.0]:
			_area.draw_colored_polygon(_diamond(at, r + glow), Color(color, 0.09))
	var fill := color.darkened(0.55) if full else NODE_OFF
	if hovered:
		fill = fill.lightened(0.1)
	_area.draw_colored_polygon(_diamond(at, r + 6.0), BACK)
	_draw_diamond(at, r, fill, color if lit else (Color.WHITE if next else Color("56606b")), 3.0)
	_draw_diamond(at, r - 8.0, Color(0, 0, 0, 0.18), Color(color if lit else Color("56606b"), 0.35), 1.5)
	# The one the panel shows has a white line round it (the passive: round the rank you'd buy next).
	if picked == key and (rank == 0 or rank == mini(_owned(_character(), key) + 1, 3)):
		var ring := _diamond(at, r + 9.0)
		ring.append(ring[0])
		ring.append(ring[1])
		_area.draw_polyline(ring, Color(1, 1, 1, 0.85), 2.0, true)
	var size := Vector2.ONE * SkillIcons.SIZE * scale
	var corner := (at - size / 2.0 - Vector2(0, 8.0 if rank > 0 else 0.0)).round()
	var tint := (color.lightened(0.25) if full else color) if lit else Color("7d8894")
	_area.draw_texture_rect(_icon(key), Rect2(corner + Vector2(0, 3), size), false, Color(0, 0, 0, 0.55))
	_area.draw_texture_rect(_icon(key), Rect2(corner, size), false, tint)
	if rank > 0:
		HudStyle.draw_text(_area, "I".repeat(rank), at + Vector2(-20, 28), 20, HudStyle.INK if lit else Color("7d8894"), 40.0, HORIZONTAL_ALIGNMENT_CENTER)


## A bought step pops: a ring that grows and fades.
func _draw_burst() -> void:
	var t: float = (_time - float(_burst[2])) / 0.5
	if t >= 1.0:
		_burst = []
		return
	var key: String = _burst[0]
	var r := (RANK_R if key == "p" else STEP_R) + 46.0 * (1.0 - pow(1.0 - t, 3.0))
	_draw_diamond(_center(_nodes[key][int(_burst[1])]), r, Color(COLORS[key], 0.25 * (1.0 - t)), Color(1, 1, 1, 1.0 - t), 3.0)
