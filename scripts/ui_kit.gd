class_name UiKit
extends RefCounted
## Pieces for the hideout's menu screens in the SHOP's look (0.40.27 SHOP, shared since 0.40.32 with the character
## and trader screens): buttons with a pixel icon, flat boxes, soft glows, pixel-font text, skin pictures.

const PORTRAITS := "res://assets/textures/skins/%s_%s.png"
## A tab or quiet button's face, and the purple of everything gems.
const PANEL_DARK := Color("262a2f")
const GEM_FACE := Color(0.42, 0.31, 0.62)
const GEM_BRIGHT := Color("8e6be0")
const CLAIM_GREEN := Color("8fd14f")
const TOKEN_TEAL := Color("2f6f69")
const CASH_GREEN := Color("3f7a35")


## A button with an optional pixel icon before its words (the words are a child Label, so _set_text changes them).
static func icon_button(text: String, icon: String, face: Color, size := 20, scale := 2) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	LootUI.style_button(b, size, face)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	row.offset_bottom = -3
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(row)
	if icon != "":
		row.add_child(PixelIcons.rect(icon, scale))
	var words := Label.new()
	words.text = text
	var dark := face.get_luminance() > 0.5
	HudStyle.style_label(words, size, HudStyle.DEEP if dark else HudStyle.INK)
	words.add_theme_font_override("font", HudStyle.spaced_font(size))
	if dark:
		words.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0))
	words.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(words)
	b.set_meta("words", words)
	b.set_meta("face", face)
	var fit := func() -> void: b.custom_minimum_size = row.get_combined_minimum_size() + Vector2(28, 12)
	row.minimum_size_changed.connect(fit)
	fit.call()
	return b


static func set_text(b: Button, text: String) -> void:
	if b.has_meta("words"):
		(b.get_meta("words") as Label).text = text
	else:
		b.text = text


static func text_of(b: Button) -> String:
	return (b.get_meta("words") as Label).text if b.has_meta("words") else b.text


## Greys out a disabled icon button's words and icon (the plain button draw does this for its own text).
static func dim(b: Button) -> void:
	if b.get_child_count() > 0:
		(b.get_child(0) as Control).modulate = Color(1, 1, 1, 0.55) if b.disabled else Color.WHITE


## Repaints a tab (its face colour) without adding another text drawer.
static func restyle(b: Button, face: Color) -> void:
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		var box := StyleBoxFlat.new()
		box.bg_color = {"normal": face, "hover": face.lightened(0.15), "pressed": face.darkened(0.3), "disabled": HudStyle.DEEP, "focus": face}[state]
		box.border_color = Color.BLACK
		box.set_border_width_all(3)
		box.border_width_bottom = 0
		box.content_margin_left = 16
		box.content_margin_right = 16
		b.add_theme_stylebox_override(state, box)
	var words := b.get_meta("words") as Label
	words.add_theme_color_override("font_color", HudStyle.INK if face != PANEL_DARK else HudStyle.INK_DIM)


## A soft round glow of `color` behind a card's picture.
static func glow(color: Color, strength: float, center := Vector2(0.5, 0.5)) -> TextureRect:
	var g := Gradient.new()
	g.set_color(0, Color(color, strength))
	g.set_color(1, Color(color, 0.0))
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = center
	tex.fill_to = center + Vector2(0.55, 0.0)
	tex.width = 64
	tex.height = 64
	var r := TextureRect.new()
	r.texture = tex
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_SCALE
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


static func margin(parent: Control, m: int) -> VBoxContainer:
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, m)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(margin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	margin.add_child(box)
	return box


static func box(bg: Color, border: Color, width := 2, bottom := 2, pad := 0) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = bg
	box.border_color = border
	box.set_border_width_all(width)
	box.border_width_bottom = bottom
	box.content_margin_left = pad
	box.content_margin_right = pad
	box.content_margin_top = pad / 2.0
	box.content_margin_bottom = pad / 2.0
	return box


static func heading(text: String, size := 30, color := HudStyle.INK) -> Label:
	var label := Label.new()
	label.text = text
	HudStyle.style_label(label, size, color)
	return label


## A note in the pixel font (spaced, dimmed by its colour).
static func note(text: String, color := HudStyle.INK_DIM, wrap := false) -> Label:
	var label := Label.new()
	label.text = text
	HudStyle.style_label(label, 20, color)
	label.add_theme_font_override("font", HudStyle.spaced_font(20))
	if wrap:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label


## Small stenciled words (Silkscreen): tags and labels under numbers.
static func small(text: String, color := HudStyle.INK_DIM, wrap := false) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_override("font", HudStyle.label_font())
	label.add_theme_font_size_override("font_size", 8)
	label.add_theme_color_override("font_color", color)
	if wrap:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label


## A skin's picture as a texture (null if it has none).
static func portrait_texture(who: String, skin: String) -> Texture2D:
	var path := PORTRAITS % [who, skin]
	return load(path) as Texture2D if ResourceLoader.exists(path) else null


## A skin's picture (tools/gen_skin_portraits.gd), fitted into its space.
static func portrait(who: String, skin: String) -> TextureRect:
	var r := TextureRect.new()
	r.texture = portrait_texture(who, skin)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.custom_minimum_size = Vector2(0, 60)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


## A tag: a few words in the pixel font on a solid colour (POPULAR, LEGENDARY, PLAYING).
static func tag(text: String, bg: Color, ink := HudStyle.DEEP) -> Label:
	var label := Label.new()
	label.text = text
	HudStyle.style_label(label, 20, ink)
	label.add_theme_font_override("font", HudStyle.spaced_font(20))
	label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0))
	label.add_theme_stylebox_override("normal", box(bg, Color.BLACK, 2, 2, 8))
	label.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


## A row of `count` blocks with the first `filled` lit (levels, ranks, points spent).
static func meter(count: int, filled: int, color := HudStyle.BRASS, height := 12.0) -> Control:
	var m := Control.new()
	m.custom_minimum_size = Vector2(0, height)
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.set_meta("count", count)
	m.set_meta("filled", filled)
	m.draw.connect(func() -> void:
		var n := maxi(int(m.get_meta("count")), 1)
		var gap := 3.0 if n <= 12 else 2.0
		var w := (m.size.x - gap * (n - 1)) / n
		for i in n:
			var r := Rect2(i * (w + gap), 0, w, m.size.y)
			m.draw_rect(r, Color.BLACK)
			var inside := r.grow(-2)
			m.draw_rect(inside, color if i < int(m.get_meta("filled")) else HudStyle.DEEP)
			if i < int(m.get_meta("filled")):
				m.draw_rect(Rect2(inside.position, Vector2(inside.size.x, 2)), color.lightened(0.35)))
	return m


## A bar that fills `fraction` of the way (XP to the next level).
static func bar(fraction: float, color := HudStyle.BRASS, height := 14.0) -> Control:
	var m := Control.new()
	m.custom_minimum_size = Vector2(0, height)
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.set_meta("fraction", fraction)
	m.draw.connect(func() -> void:
		var r := Rect2(Vector2.ZERO, m.size)
		m.draw_rect(r, Color.BLACK)
		var inside := r.grow(-2)
		m.draw_rect(inside, HudStyle.DEEP)
		var f := clampf(float(m.get_meta("fraction")), 0.0, 1.0)
		if f > 0.0:
			m.draw_rect(Rect2(inside.position, Vector2(inside.size.x * f, inside.size.y)), color)
			m.draw_rect(Rect2(inside.position, Vector2(inside.size.x * f, 2)), color.lightened(0.35)))
	return m


## A selectable card button's look: dark face, a coloured edge, a thick brass edge while picked (toggle on).
static func card_style(b: Button, edge: Color, face := PANEL_DARK) -> void:
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		var s := StyleBoxFlat.new()
		s.bg_color = face.lightened(0.1) if state in ["hover", "hover_pressed"] else face
		var picked: bool = state in ["pressed", "hover_pressed"]
		if picked:
			s.bg_color = face.lerp(HudStyle.BRASS, 0.18)
		s.border_color = HudStyle.BRASS if picked else edge
		s.set_border_width_all(3 if picked else 2)
		s.border_width_bottom = 4
		b.add_theme_stylebox_override(state, s)
	b.text = ""
	b.focus_mode = Control.FOCUS_NONE


## A name too long for its space wraps onto a second line instead of being cut off (0.40.82, playtest: "Stash upgrade
## (+10 rows)" read "ash upgrade (+10 ..."). Chosen over scrolling text: readable at a glance, and phones have no hover.
## Only something longer than two lines still ends in "...".
static func two_lines(label: Label) -> void:
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.max_lines_visible = 2
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
