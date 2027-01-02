class_name PauseMenuStyle
extends RefCounted
## The settings' pieces in the "Ammo Can" look (0.8.14): sliders with a brass fill and a gunmetal handle, on/off switches,
## and checkboxes as small sunk-in boxes with a yellow block when ticked. The Escape menu itself is SideMenu / PauseMenu.


## A slider: a sunk-in track that fills with brass up to the handle, and a small gunmetal handle with a brass line.
## The mouse wheel doesn't drag it: it scrolls the page the slider is on.
static func style_slider(slider: HSlider) -> void:
	slider.scrollable = false
	var track := StyleBoxFlat.new()
	track.bg_color = HudStyle.DEEP
	track.border_color = Color.BLACK
	track.set_border_width_all(2)
	track.content_margin_top = 4
	track.content_margin_bottom = 4
	slider.add_theme_stylebox_override("slider", track)
	var fill := StyleBoxFlat.new()
	fill.bg_color = HudStyle.BRASS
	fill.border_color = Color.BLACK
	fill.set_border_width_all(2)
	fill.border_width_right = 0
	slider.add_theme_stylebox_override("grabber_area", fill)
	var fill_hover := fill.duplicate() as StyleBoxFlat
	fill_hover.bg_color = HudStyle.BRASS_HI
	slider.add_theme_stylebox_override("grabber_area_highlight", fill_hover)
	slider.add_theme_icon_override("grabber", _handle(HudStyle.FACE_HI))
	slider.add_theme_icon_override("grabber_highlight", _handle(HudStyle.FACE_HI.lightened(0.2)))


## A checkbox: the label in the pixel font, and a small sunk-in box (yellow block inside when ticked).
static func style_check(check: Button) -> void:
	check.add_theme_font_override("font", HudStyle.spaced_font(20))
	check.add_theme_font_size_override("font_size", 20)
	for color_name in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		check.add_theme_color_override(color_name, HudStyle.INK)
	check.add_theme_constant_override("h_separation", 10)
	check.add_theme_icon_override("unchecked", _box(false))
	check.add_theme_icon_override("checked", _box(true))
	for state in ["normal", "hover", "pressed", "focus", "hover_pressed"]:
		check.add_theme_stylebox_override(state, StyleBoxEmpty.new())


## A setting's on/off switch on its card `card`: the name on the left, and on the right a green track with the block over to
## the right when it's on, a dark one with the block on the left when it's off.
static func style_switch(check: CheckButton, card: StyleBoxFlat) -> void:
	style_check(check)
	check.add_theme_icon_override("unchecked", _switch(false))
	check.add_theme_icon_override("checked", _switch(true))
	for state in ["normal", "hover", "pressed", "focus", "hover_pressed"]:
		var face := card.duplicate() as StyleBoxFlat
		face.content_margin_right = 12
		if state.begins_with("hover"):
			face.bg_color = face.bg_color.lightened(0.08)
		check.add_theme_stylebox_override(state, face)


static func _switch(on: bool) -> ImageTexture:
	var image := Image.create(56, 26, false, Image.FORMAT_RGBA8)
	image.fill(Color.BLACK)
	image.fill_rect(Rect2i(2, 2, 52, 22), UiKit.CASH_GREEN if on else HudStyle.DEEP)
	var block := HudStyle.INK if on else HudStyle.FACE_HI
	var x := 30 if on else 2
	image.fill_rect(Rect2i(x - 2, 2, 28, 22), Color.BLACK)
	image.fill_rect(Rect2i(x, 2, 24, 22), block)
	image.fill_rect(Rect2i(x, 2, 24, 2), block.lightened(0.3))
	image.fill_rect(Rect2i(x, 21, 24, 3), block.darkened(0.35))
	return ImageTexture.create_from_image(image)


## A bigger one that can't be missed (the sign-in page, 0.43.1): a light-edged box, all yellow with a black tick when on.
## The whole row, tall enough for a finger, turns it on and off.
static func style_big_check(check: CheckBox) -> void:
	style_check(check)
	check.custom_minimum_size.y = 44
	check.add_theme_constant_override("h_separation", 12)
	for state in ["unchecked", "checked"]:
		check.add_theme_icon_override(state, _big_box(state == "checked"))
	var focus := StyleBoxFlat.new()   # (for the Tab key)
	focus.draw_center = false
	focus.border_color = Color(HudStyle.INK, 0.35)
	focus.set_border_width_all(2)
	focus.set_expand_margin(SIDE_LEFT, 6)
	check.add_theme_stylebox_override("focus", focus)


## The slider handle: a 12x22 gunmetal block (black outline, lit top edge) with a brass line down the middle.
static func _handle(face: Color) -> ImageTexture:
	var image := Image.create(12, 22, false, Image.FORMAT_RGBA8)
	image.fill(Color.BLACK)
	image.fill_rect(Rect2i(2, 2, 8, 18), face)
	image.fill_rect(Rect2i(2, 2, 8, 2), face.lightened(0.25))
	image.fill_rect(Rect2i(2, 18, 8, 2), face.darkened(0.35))
	image.fill_rect(Rect2i(5, 6, 2, 10), HudStyle.BRASS)
	return ImageTexture.create_from_image(image)


## The checkbox: an 18x18 sunk-in box; ticked = a hazard-yellow block inside.
static func _box(ticked: bool) -> ImageTexture:
	var image := Image.create(18, 18, false, Image.FORMAT_RGBA8)
	image.fill(Color.BLACK)
	image.fill_rect(Rect2i(2, 2, 14, 14), HudStyle.DEEP)
	image.fill_rect(Rect2i(2, 2, 14, 2), Color(0, 0, 0, 1))
	if ticked:
		image.fill_rect(Rect2i(5, 5, 8, 8), HudStyle.HAZARD)
		image.fill_rect(Rect2i(5, 5, 8, 2), HudStyle.HAZARD.lightened(0.35))
	return ImageTexture.create_from_image(image)


## The bigger checkbox, 28x28: a light edge round a dark hole, or a yellow block with a black tick.
static func _big_box(ticked: bool) -> ImageTexture:
	var image := Image.create(28, 28, false, Image.FORMAT_RGBA8)
	image.fill(Color.BLACK)
	image.fill_rect(Rect2i(2, 2, 24, 24), HudStyle.HAZARD if ticked else HudStyle.INK)
	if not ticked:
		image.fill_rect(Rect2i(4, 4, 20, 20), HudStyle.DEEP)
		return ImageTexture.create_from_image(image)
	image.fill_rect(Rect2i(2, 2, 24, 2), HudStyle.HAZARD.lightened(0.35))
	for step in [[6, 12], [8, 14], [10, 16], [12, 14], [14, 12], [16, 10], [18, 8], [20, 6]]:   # (the tick, in 2-pixel steps)
		image.fill_rect(Rect2i(step[0], step[1], 2, 6), Color.BLACK)
	return ImageTexture.create_from_image(image)
