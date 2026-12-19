class_name CharacterScreen
extends Control
## The characters (0.37.0, see Characters): pick who you play, unlock more (in-game money and a trader level), and
## spend upgrade points. Left: the six, middle: the picked one's level, traits and passive, right: their points and
## the button to the skill tree (SkillTree, 0.39.3: the points get their own menu).
## Online the server checks every change (OnlineProfile.audit); this screen only offers what it would allow.

const SIDE_WIDTH := 300.0

var hideout: Node
## The character being looked at (not always the one picked).
var showing := "vega"
var _list := {}
var _name: Label
var _role: Label
var _level: Label
var _bio: Label
var _traits: GridContainer
var _passive: Label
var _action: Button
var _status: Label
var _points: Label
var _points_big: Label
var _level_badge: Label
var _xp_bar: Control
var _spend: VBoxContainer
var _reset: Button
var _banner: Label
var _view: SubViewport
var _skins: HFlowContainer
var _skins_title: Label
## A shop skin being tried on (not owned), or "".
var _preview_skin := ""
var _needs: VBoxContainer
## The upgrade points' own menu (SkillTree), over this screen.
var tree: SkillTree


func _init(menu: Node) -> void:
	hideout = menu
	name = "CharacterScreen"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	offset_top = 56
	mouse_filter = Control.MOUSE_FILTER_STOP
	var background := ColorRect.new()
	background.color = Color(0.08, 0.09, 0.1)
	background.set_anchors_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "bottom", "top"]:
		margin.add_theme_constant_override("margin_" + side, 10)
	add_child(margin)
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 10)
	margin.add_child(columns)

	# (0.40.32, the SHOP's look) Left: a card per character with their picture and a PLAYING / LOCKED tag.
	var left := _panel(columns, SIDE_WIDTH)
	left.add_child(_heading("CHARACTERS"))
	for id: String in Characters.ORDER:
		var button := Button.new()
		button.name = id
		button.toggle_mode = true
		button.custom_minimum_size = Vector2(0, 72)
		UiKit.card_style(button, Color.BLACK)
		button.pressed.connect(func() -> void: look_at_character(id))
		var row := HBoxContainer.new()
		row.set_anchors_preset(Control.PRESET_FULL_RECT)
		row.offset_left = 8
		row.offset_right = -8
		row.add_theme_constant_override("separation", 10)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button.add_child(row)
		var face := UiKit.portrait(id, Characters.SKINS[id][0])
		face.name = "Face"
		face.custom_minimum_size = Vector2(46, 0)
		row.add_child(face)
		var words := VBoxContainer.new()
		words.alignment = BoxContainer.ALIGNMENT_CENTER
		words.add_theme_constant_override("separation", 2)
		words.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(words)
		var title := UiKit.heading(str(Characters.LIST[id]["name"]), 30)
		title.name = "Title"
		words.add_child(title)
		var state_tag := UiKit.tag("", HudStyle.FACE_HI)
		state_tag.name = "State"
		words.add_child(state_tag)
		left.add_child(button)
		_list[id] = button

	var middle := _panel(columns, 0.0)
	middle.get_parent().get_parent().size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# The first pick (0.38.3, 0.39: make it obvious): a banner over everything until VEGA or VOSS is chosen.
	_banner = UiKit.tag("CHOOSE YOUR FIRST CHARACTER: VEGA (NOVA) OR VOSS (EXION)", HudStyle.BRASS)
	_banner.size_flags_horizontal = Control.SIZE_FILL
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	middle.add_child(_banner)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 14)
	middle.add_child(top)
	var stage := PanelContainer.new()
	stage.add_theme_stylebox_override("panel", UiKit.box(Color("15171a"), Color.BLACK, 3, 3))
	stage.add_child(UiKit.glow(HudStyle.BRASS, 0.3, Vector2(0.5, 0.6)))
	stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stage.add_child(_build_preview())
	# (0.40.33) the left column: the character big, then their skins (or what unlocking them needs) under it.
	var showroom := VBoxContainer.new()
	showroom.custom_minimum_size = Vector2(270, 0)
	showroom.add_theme_constant_override("separation", 8)
	showroom.add_child(stage)
	top.add_child(showroom)
	var titles := VBoxContainer.new()
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titles.add_theme_constant_override("separation", 6)
	top.add_child(titles)
	_name = UiKit.heading("", 50)
	titles.add_child(_name)
	_role = UiKit.note("", HudStyle.BRASS)
	titles.add_child(_role)
	var level_row := HBoxContainer.new()
	level_row.add_theme_constant_override("separation", 10)
	titles.add_child(level_row)
	var badge := PanelContainer.new()
	badge.add_theme_stylebox_override("panel", UiKit.box(HudStyle.BRASS, Color.BLACK, 3, 3, 8))
	level_row.add_child(badge)
	_level_badge = UiKit.heading("", 30, HudStyle.DEEP)
	_level_badge.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0))
	badge.add_child(_level_badge)
	var level_words := VBoxContainer.new()
	level_words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	level_words.alignment = BoxContainer.ALIGNMENT_CENTER
	level_row.add_child(level_words)
	_level = UiKit.note("", HudStyle.INK)
	level_words.add_child(_level)
	_xp_bar = UiKit.bar(0.0)
	level_words.add_child(_xp_bar)
	_skins_title = UiKit.note("SKINS", HudStyle.INK_DIM)
	showroom.add_child(_skins_title)
	_skins = HFlowContainer.new()
	_skins.add_theme_constant_override("h_separation", 6)
	_skins.add_theme_constant_override("v_separation", 6)
	showroom.add_child(_skins)
	_needs = VBoxContainer.new()
	_needs.add_theme_constant_override("separation", 6)
	showroom.add_child(_needs)
	_bio = UiKit.note("", HudStyle.INK_DIM, true)
	titles.add_child(_bio)
	_traits = GridContainer.new()
	_traits.columns = 1
	_traits.add_theme_constant_override("h_separation", 6)
	_traits.add_theme_constant_override("v_separation", 6)
	titles.add_child(_traits)
	var passive_box := PanelContainer.new()
	passive_box.add_theme_stylebox_override("panel", UiKit.box(HudStyle.DEEP, Color.BLACK, 2, 2, 10))
	titles.add_child(passive_box)
	var passive_row := HBoxContainer.new()
	passive_row.add_theme_constant_override("separation", 10)
	passive_box.add_child(passive_row)
	passive_row.add_child(PixelIcons.rect("star", 3))
	_passive = UiKit.note("", HudStyle.INK, true)
	_passive.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	passive_row.add_child(_passive)
	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	middle.add_child(gap)
	_action = Button.new()
	_action.name = "Action"
	_action.focus_mode = Control.FOCUS_NONE
	_action.custom_minimum_size = Vector2(0, 52)
	LootUI.style_button(_action, 30, HudStyle.HAZARD)
	_action.pressed.connect(_on_action)
	middle.add_child(_action)
	_status = UiKit.note("", HudStyle.INK_DIM, true)
	middle.add_child(_status)
	var note := UiKit.note("Traits grow from level 1 to 20, the good and the bad. Level by playing raids as them. Upgrade points are shared: any character earns them (2 at level 10, 3 at level 20, 2 for each expedition escape, up to 10 per character) and you spend them on whoever you like.", Color(HudStyle.INK, 0.45), true)

	var right := _panel(columns, SIDE_WIDTH)
	right.add_child(_heading("UPGRADES"))
	var points_row := HBoxContainer.new()
	points_row.add_theme_constant_override("separation", 10)
	right.add_child(points_row)
	_points_big = UiKit.heading("0", 50, HudStyle.BRASS)
	points_row.add_child(_points_big)
	var points_words := VBoxContainer.new()
	points_words.alignment = BoxContainer.ALIGNMENT_CENTER
	points_row.add_child(points_words)
	points_words.add_child(UiKit.note("POINTS TO SPEND", HudStyle.INK))
	_points = UiKit.note("", HudStyle.INK_DIM)
	points_words.add_child(_points)
	_reset = Button.new()
	_reset.name = "SkillTreeButton"
	_reset.text = "OPEN SKILL TREE"
	_reset.focus_mode = Control.FOCUS_NONE
	_reset.custom_minimum_size = Vector2(0, 56)
	LootUI.style_button(_reset, 30, HudStyle.FACE_HI)
	_reset.pressed.connect(open_tree)
	right.add_child(_reset)
	_spend = VBoxContainer.new()
	_spend.add_theme_constant_override("separation", 8)
	right.add_child(_spend)
	right.add_child(note)   # (how points work: under the upgrades, out of the middle's way)
	tree = SkillTree.new(self)
	add_child(tree)


## The character, drawn by its own little camera in its own world (like the stash screen's). (0.40.33, owner: the
## model "seems like a placeholder") lit like a showroom: a warm key light with shadows, a cool rim light from behind
## to pick the outline out of the dark, a soft spot on the floor, smoothed edges, and the character breathes.
## (0.40.36, owner: the arms were "the wrong way", they faced sideways, and "people want to see one spot") they face
## the front, arms hanging as in a raid, and stay put; drag to turn them all the way round, and they stay where left.
const DRAG_TURN := 0.012       # radians per pixel dragged
var _stance: BodyPose
var _time := 0.0
var _turn := 0.0


func _build_preview() -> TextureRect:
	# A picture of the little world rather than a SubViewportContainer, whose size would follow the world's and
	# push the column wider each time a character's words are longer.
	var holder := TextureRect.new()
	holder.custom_minimum_size = Vector2(240, 280)
	holder.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	holder.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	holder.mouse_filter = Control.MOUSE_FILTER_STOP
	holder.mouse_default_cursor_shape = Control.CURSOR_DRAG
	holder.tooltip_text = "Drag to turn"
	holder.gui_input.connect(_drag_model)
	_view = SubViewport.new()
	_view.own_world_3d = true
	_view.transparent_bg = true
	_view.msaa_3d = Viewport.MSAA_4X
	_view.size = Vector2i(300, 400)
	_view.render_target_update_mode = SubViewport.UPDATE_WHEN_PARENT_VISIBLE
	holder.add_child(_view)
	holder.texture = _view.get_texture()
	holder.resized.connect(func() -> void: _view.size = Vector2i(maxi(int(holder.size.x), 8), maxi(int(holder.size.y), 8)))
	var camera := Camera3D.new()
	camera.fov = 30.0
	var eye := Vector3(0, 1.15, 5.6)
	camera.transform = Transform3D(Basis.looking_at(Vector3(0, 0.93, 0) - eye), eye)
	_view.add_child(camera)
	var key := DirectionalLight3D.new()
	key.rotation = Vector3(deg_to_rad(-35), deg_to_rad(-50), 0)
	key.light_color = Color(1.0, 0.94, 0.84)
	key.light_energy = 0.95
	key.shadow_enabled = true
	key.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	key.directional_shadow_max_distance = 8.0
	_view.add_child(key)
	var rim := DirectionalLight3D.new()
	rim.rotation = Vector3(deg_to_rad(-15), deg_to_rad(135), 0)
	rim.light_color = Color(0.62, 0.74, 1.0)
	rim.light_energy = 1.6
	_view.add_child(rim)
	var environment := WorldEnvironment.new()
	environment.environment = Environment.new()
	environment.environment.background_mode = Environment.BG_CLEAR_COLOR
	environment.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.environment.ambient_light_color = Color(0.55, 0.57, 0.66)
	environment.environment.ambient_light_energy = 0.6
	_view.add_child(environment)
	# The floor: a round dark spot that fades out, and a plain floor that only takes the shadow.
	var spot := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(2.2, 2.2)
	quad.orientation = PlaneMesh.FACE_Y
	spot.mesh = quad
	var g := Gradient.new()
	g.set_color(0, Color(0, 0, 0, 0.75))
	g.set_color(1, Color(0, 0, 0, 0))
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	var spot_look := StandardMaterial3D.new()
	spot_look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	spot_look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	spot_look.albedo_texture = tex
	spot.material_override = spot_look
	spot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	spot.position.y = 0.005
	_view.add_child(spot)
	var floor := MeshInstance3D.new()
	var plane := QuadMesh.new()
	plane.size = Vector2(6, 6)
	plane.orientation = PlaneMesh.FACE_Y
	floor.mesh = plane
	var floor_look := StandardMaterial3D.new()
	floor_look.shadow_to_opacity = true   # see-through, except where the character's shadow falls
	floor_look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	floor_look.albedo_color = Color(0, 0, 0, 1)
	floor.material_override = floor_look
	floor.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_view.add_child(floor)
	return holder


func _drag_model(event: InputEvent) -> void:
	if event is InputEventMouseMotion and (event as InputEventMouseMotion).button_mask & MOUSE_BUTTON_MASK_LEFT:
		_turn = wrapf(_turn + (event as InputEventMouseMotion).relative.x * DRAG_TURN, -PI, PI)
	elif event is InputEventScreenDrag:
		_turn = wrapf(_turn + (event as InputEventScreenDrag).relative.x * DRAG_TURN, -PI, PI)


func _process(delta: float) -> void:
	if not is_visible_in_tree() or _view == null:
		return
	var model := _view.get_node_or_null("Character") as Node3D
	if model == null:
		return
	_time += delta
	model.rotation.y = PI + _turn
	if _stance != null:
		_stance.update(delta)
		_relax(model)


## Breathing on top of the plain stand (the arms stay as BodyPose hangs them).
func _relax(model: Node3D) -> void:
	var breath := sin(_time * 1.7)
	var nudge := {"Spine": Vector3(1.5 * breath, 0, 0), "Neck": Vector3(-1.5 * breath, 0, 0)}
	for joint: String in nudge:
		var node := model.find_child(joint, true, false) as Node3D
		if node != null:
			node.rotation += (nudge[joint] as Vector3) * (PI / 180.0)


## (0.40.37, owner: the unlock list was "a red blob") one dark card per thing needed: an icon for what kind of thing
## it is, the thing in plain words, what you have under it in grey, a bar for money and trader levels, and a green
## tick and edge once it's done (a lock until then).
func _need_card(text: String, done: bool) -> PanelContainer:
	var card := PanelContainer.new()
	var face := UiKit.box(Color(HudStyle.LIFE, 0.12) if done else HudStyle.DEEP, Color.BLACK, 2, 2, 8)
	face.border_width_left = 5
	face.border_color = HudStyle.LIFE if done else Color.BLACK
	card.add_theme_stylebox_override("panel", face)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	card.add_child(row)
	var kind := "cash" if text.begins_with("$") else "star" if text.contains(" level ") else "crate" if text.contains("(Site Zero") \
		else "shirt"
	var icon := PixelIcons.rect(kind, 2)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon.custom_minimum_size.x = 34   # (icons differ in width: keep the words lined up)
	icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	row.add_child(icon)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.add_theme_constant_override("separation", 2)
	row.add_child(words)
	# "Ponta level 3 (you have 1)": the thing, then what you have, smaller and grey.
	var main := text
	var have := ""
	var cut := text.find(" (")
	if cut > 0:
		main = text.substr(0, cut)
		have = text.substr(cut + 2).trim_suffix(")")
	words.add_child(UiKit.note(main, HudStyle.INK if not done else HudStyle.LIFE, true))
	if have != "":
		words.add_child(UiKit.small(have.to_upper(), HudStyle.INK_DIM, true))
	var info: Dictionary = Characters.LIST[showing]
	var fraction := -1.0
	if kind == "cash" and int(info.get("price", 0)) > 0:
		fraction = clampf(float(Profile.money) / float(info["price"]), 0.0, 1.0)
	elif kind == "star" and int(info.get("trader_level", 0)) > 0:
		fraction = clampf(float(Profile.trader_levels.get(str(info.get("trader", "")), 1)) / float(info["trader_level"]), 0.0, 1.0)
	if fraction >= 0.0 and not done:
		words.add_child(UiKit.bar(fraction, HudStyle.BRASS, 8.0))
	var mark := PixelIcons.rect("check" if done else "lock", 2)
	mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(mark)
	return card


func _show_model(id: String, skin: String) -> void:
	var old := _view.get_node_or_null("Character")
	if old != null and old.get_meta("who", "") == id + "/" + skin:
		return
	if old != null:
		_view.remove_child(old)
		old.queue_free()
	var model := PlayableModels.make(id, skin)
	model.name = "Character"
	model.set_meta("who", id + "/" + skin)
	model.rotation.y = PI + _turn
	_view.add_child(model)
	for m: GeometryInstance3D in model.find_children("*", "GeometryInstance3D", true, false):
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_stance = BodyPose.new(model)
	_stance.armed = false
	_stance.update(0.0)
	_relax(model)


func _panel(parent: Control, width: float) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(width, 0)
	LootUI.skin_panel(panel)
	parent.add_child(panel)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 14)
	panel.add_child(margin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	margin.add_child(box)
	return box


func _heading(text: String) -> Label:
	return UiKit.heading(text, 30)


func open() -> void:
	_preview_skin = ""
	showing = str(Profile.characters.get("selected", "vega"))
	visible = true
	tree.visible = false
	refresh()


func look_at_character(id: String) -> void:
	_preview_skin = ""
	showing = id
	refresh()


func _unlocked(id: String) -> bool:
	return Profile.characters.get("picked", true) and (Profile.characters["unlocked"] as Array).has(id)


func refresh() -> void:
	var state := Profile.characters
	for id: String in _list:
		var button: Button = _list[id]
		var tag := "PLAYING" if state["selected"] == id and state.get("picked", true) else ("READY" if _unlocked(id) and state.get("picked", true) else "LOCKED")
		if not state.get("picked", true) and Characters.STARTERS.has(id):
			tag = "CHOOSE"
		var chip := button.find_child("State", true, false) as Label
		chip.text = tag
		chip.add_theme_stylebox_override("normal", UiKit.box({"PLAYING": UiKit.CLAIM_GREEN, "CHOOSE": HudStyle.BRASS, "READY": HudStyle.FACE_HI}.get(tag, Color("4a4f55")), Color.BLACK, 2, 2, 8))
		chip.add_theme_color_override("font_color", HudStyle.DEEP if tag in ["PLAYING", "CHOOSE"] else HudStyle.INK)
		var face := button.find_child("Face", true, false) as TextureRect
		face.texture = UiKit.portrait_texture(id, Characters.skin_of(state, id))
		face.modulate = Color(1, 1, 1, 1) if tag != "LOCKED" else Color(0.55, 0.55, 0.6, 0.8)
		button.tooltip_text = "%s (%s)" % [Characters.LIST[id]["name"], tag.to_lower()]
		button.button_pressed = id == showing
	var info: Dictionary = Characters.LIST[showing]
	var c := Characters.char_of(state, showing)
	_name.text = str(info["name"])
	var side := str(info.get("side", ""))
	_role.text = str(info["role"]) + (" · %s" % side.to_upper() if side != "" else "")
	var lv := Characters.level(state, showing)
	var bar := Characters.level_progress(int(c["xp"]))
	_level_badge.text = "LV %d" % lv
	_level.text = "LEVEL %d OF %d" % [lv, Characters.MAX_LEVEL] + ("  ·  %d / %d XP" % [bar[0], bar[1]] if int(bar[1]) > 0 else "  ·  TOP LEVEL")
	_xp_bar.set_meta("fraction", float(bar[0]) / float(bar[1]) if int(bar[1]) > 0 else 1.0)
	_xp_bar.queue_redraw()
	_bio.text = str(info["bio"])
	var picked: bool = state.get("picked", true)
	_banner.visible = not picked
	var skin := Characters.skin_of(state, showing)
	_show_model(showing, _preview_skin if _preview_skin != "" else skin)
	for child in _skins.get_children():
		child.queue_free()
	for option: String in Characters.SKINS[showing]:
		# (0.40.32) A tile with the skin's picture, edged and tinted in its rarity's colour (the owner liked the
		# colours), a lock on shop skins you don't own. Pressing a locked one tries it on.
		var b := Button.new()
		b.name = "Skin_" + option
		var locked := WalletRules.skin_locked(showing, option, Characters.owned_skins())
		var shop_item: Dictionary = WalletRules.SHOP.get(WalletRules.skin_id(showing, option), {})
		var color: Color = WalletRules.RARITY[shop_item["rarity"]]["color"] if not shop_item.is_empty() else HudStyle.FACE_HI
		b.toggle_mode = true
		b.custom_minimum_size = Vector2(62, 84)
		UiKit.card_style(b, color, color.darkened(0.7) if not shop_item.is_empty() else UiKit.PANEL_DARK)
		b.button_pressed = option == (_preview_skin if _preview_skin != "" else skin)
		b.tooltip_text = option.to_upper() + (" (%s, in the SHOP)" % WalletRules.RARITY[shop_item["rarity"]]["name"] if locked else "")
		var pic := UiKit.portrait(showing, option)
		pic.set_anchors_preset(Control.PRESET_FULL_RECT)
		pic.offset_left = 3
		pic.offset_top = 3
		pic.offset_right = -3
		pic.offset_bottom = -5
		b.add_child(pic)
		if locked:
			var lock := PixelIcons.rect("lock", 2)
			lock.position = Vector2(4, 4)
			b.add_child(lock)
		b.disabled = not _unlocked(showing)
		b.pressed.connect(func() -> void: pick_skin(option))
		_skins.add_child(b)
	_skins.visible = _unlocked(showing)
	_skins_title.visible = _skins.visible
	for child in _needs.get_children():
		child.queue_free()
	if not _unlocked(showing) and not (not picked and Characters.STARTERS.has(showing)):
		var head := UiKit.note("TO UNLOCK", HudStyle.BRASS)
		_needs.add_child(head)
		for need: Array in Characters.requirements(state, showing, Profile.money, Profile.trader_levels, _held()):
			_needs.add_child(_need_card(str(need[0]), bool(need[1])))
	for child in _traits.get_children():
		child.queue_free()
	for i in 4:
		var stat := str(info["traits"][i][0])
		var value := Characters.trait_value(showing, c, i)
		# A chip per trait: the number big, in green (good) or red (the downside), what it changes under it.
		var good := i < 2
		var chip := PanelContainer.new()
		chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var edge := UiKit.box(Color(HudStyle.LIFE if good else HudStyle.BLOOD, 0.12), Color.BLACK, 2, 2, 10)
		edge.border_width_left = 5
		edge.border_color = Color.BLACK
		chip.add_theme_stylebox_override("panel", edge)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		chip.add_child(row)
		var number := UiKit.heading("%s%.1f%%" % ["+" if value >= 0.0 else "", value * 100.0], 30, HudStyle.LIFE if good else HudStyle.BLOOD)
		number.custom_minimum_size.x = 96
		row.add_child(number)
		var what := UiKit.note(str(Characters.STAT_NAMES[stat]).to_upper(), HudStyle.INK, true)
		what.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		what.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row.add_child(what)
		_traits.add_child(chip)
	var passive: Dictionary = Characters.PASSIVES[info["passive"]]
	var rank := Characters.passive_rank(c)
	_passive.text = "%s  ·  RANK %d / 3\n%s %s" % [str(passive["name"]).to_upper(), rank, passive["about"], passive["rank_text"][rank - 1]]
	if state["selected"] == showing and state.get("picked", true):
		_action.text = "PLAYING"
		_action.disabled = true
		_status.text = ""
	elif _unlocked(showing):
		_action.text = "PLAY AS %s" % info["name"]
		_action.disabled = false
		_status.text = ""
	elif not state.get("picked", true) and Characters.STARTERS.has(showing):
		_action.text = "CHOOSE %s (FREE)" % info["name"]
		_action.disabled = false
		_status.text = "VEGA or VOSS. The one you don't choose costs %s to unlock later." % ItemDB.money(Characters.STARTER_PRICE)
	else:
		var problem := Characters.unlock_problem(state, showing, Profile.money, Profile.trader_levels, _held())
		_action.text = "UNLOCK  %s" % ItemDB.money(int(info["price"])) if int(info["price"]) > 0 else ("UNLOCK WITH THE FILES" if info.get("files", false) else "LOCKED")
		_action.disabled = problem != ""
		_status.text = problem
	_fill_points(c, _unlocked(showing))


## The right panel: points left, the button to the skill tree, and what this character has bought.
func _fill_points(c: Dictionary, unlocked: bool) -> void:
	for child in _spend.get_children():
		child.queue_free()
	var state := Profile.characters
	_points_big.text = str(Characters.points_left(state, showing))
	_points.text = "%d OF %d EARNED" % [Characters.char_earned(c), Characters.MAX_POINTS]
	var info: Dictionary = Characters.LIST[showing]
	for key: String in ["u0", "u1", "p"]:
		var spent := int(c["spent"].get(key, 0))
		var words: String
		var meter: Control
		if key == "p":
			words = "%s  %d / 3" % [str(Characters.PASSIVES[info["passive"]]["name"]).to_upper(), Characters.passive_rank(c)]
			meter = UiKit.meter(3, Characters.passive_rank(c), HudStyle.BRASS)
		else:
			var index := 0 if key == "u0" else 1
			words = "BOOST %s  %d / %d" % [str(Characters.STAT_NAMES[str(info["traits"][index][0])]).to_upper(), spent, Characters.UPSIDE_MAX]
			meter = UiKit.meter(Characters.UPSIDE_MAX, spent, HudStyle.LIFE)
		_spend.add_child(UiKit.note(words, HudStyle.INK if spent > 0 or key == "p" else HudStyle.INK_DIM, true))
		_spend.add_child(meter)
	_reset.disabled = false
	_reset.tooltip_text = "" if unlocked else "Look around the tree; unlock %s to spend points." % info["name"]


## The skill tree for the character being looked at (owner 2026-11-20: its own menu).
func open_tree() -> void:
	tree.open()


func _on_action() -> void:
	var state := Profile.characters
	if not state.get("picked", true):
		var keep: Dictionary = state.duplicate(true)
		if not Characters.pick_starter(state, showing):
			return
		if not _fit_pockets():
			Profile.characters = keep
			hideout.show_message("Make room in your stash first: your pockets get smaller.")
			refresh()
			return
		hideout.show_message("You play as %s. The other starter unlocks for %s." % [Characters.LIST[showing]["name"], ItemDB.money(Characters.STARTER_PRICE)])
	elif _unlocked(showing):
		var before := str(state["selected"])
		state["selected"] = showing
		if not _fit_pockets():
			state["selected"] = before
			hideout.show_message("Make room in your stash first: your pockets get smaller.")
			refresh()
			return
	elif Characters.unlock_problem(state, showing, Profile.money, Profile.trader_levels, _held()) == "":
		Profile.money -= int(Characters.LIST[showing]["price"])
		if Characters.LIST[showing].get("files", false):
			for file: String in Characters.FILES:   # (NINE: the unlock uses the three files up)
				if Profile.stash.take(file, 1) == 0:
					(hideout.inventory as Inventory).take(file, 1)
		(state["unlocked"] as Array).append(showing)
		hideout.show_message("%s unlocked." % Characters.LIST[showing]["name"])
	_changed()


## NINE's files you have: in the stash or your loadout (id -> count).
func _held() -> Dictionary:
	var out := {}
	for file: String in Characters.FILES:
		var inventory: Inventory = hideout.get("inventory")
		out[file] = Profile.stash.count_of(file) + (inventory.count_of(file) if inventory != null else 0)
	return out


## Looks only (0.39): the skin `showing` wears.
func pick_skin(skin: String) -> void:
	if not _unlocked(showing):
		return
	var id := WalletRules.skin_id(showing, skin)
	if WalletRules.skin_locked(showing, skin, Characters.owned_skins()):
		# A shop skin not owned: shown on the model to try on, with where to get it.
		_preview_skin = skin
		refresh()
		var item: Dictionary = WalletRules.SHOP[id]
		var price := WalletRules.price_of(id)
		_status.text = "%s %s: %s in the SHOP" % [WalletRules.RARITY[item["rarity"]]["name"], item["name"],
			"%d tokens" % int(price["tokens"]) if price.has("tokens") else "%d gems" % int(price["gems"])]
		return
	_preview_skin = ""
	Profile.characters.get_or_add("skins", {})[showing] = skin
	_changed()


func spend(key: String) -> void:
	if not Characters.spend(Profile.characters, showing, key):
		return
	_fit_pockets()   # (Pack Rat only grows the pockets)
	_changed()


## Every point on this character back to the pool, for RESET_COST (from the skill tree).
func reset_points() -> void:
	if Profile.money < Characters.RESET_COST:
		return
	var state := Profile.characters
	var keep: Dictionary = Characters.char_of(state, showing)["spent"].duplicate()
	Characters.reset_points(state, showing)
	if not _fit_pockets():
		Characters.char_of(state, showing)["spent"] = keep
		hideout.show_message("Make room in your stash first: your pockets get smaller.")
		refresh()
		return
	Profile.money -= Characters.RESET_COST
	_changed()


## The pockets take the picked character's width (KORR's Pack Rat); what no longer fits goes to the stash. False
## (and nothing moved) when the stash has no room for it.
func _fit_pockets() -> bool:
	var inventory: Inventory = hideout.inventory
	var width := Characters.pocket_width(Profile.characters)
	if inventory.pockets.width == width:
		return true
	var spots := []
	var trial := GridInventory.new("Stash", Profile.stash.width, Profile.stash.height)
	for stack: ItemStack in Profile.stash.stacks:
		trial.stacks.append(stack)
	for stack: ItemStack in inventory.pockets.stacks:
		if stack.x + ItemDB.rotated_size(stack.id, stack.rotated).x > width:
			var spot := trial.find_spot(stack.id)
			if spot.is_empty():
				return false
			var ghost := ItemStack.new(stack.id, stack.count, spot[0], spot[1], spot[2])
			trial.stacks.append(ghost)
			spots.append([stack, spot])
	for entry: Array in spots:
		var stack: ItemStack = entry[0]
		inventory.pockets.stacks.erase(stack)
		stack.x = entry[1][0]
		stack.y = entry[1][1]
		stack.rotated = entry[1][2]
		Profile.stash.place(stack)
	inventory.set_pocket_width(width)
	inventory.equipment_changed.emit()
	return true


func _changed() -> void:
	Network.main.set_look(Operators.to_text(Profile.look) + Characters.net_tag(Profile.characters))
	hideout.save_now()
	if hideout.get("screen") != null:
		hideout.screen.show_look()   # (the stash screen's character, 0.39)
	if hideout.has_method("update_character_button"):
		hideout.update_character_button()
	refresh()
