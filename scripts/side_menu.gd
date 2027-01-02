class_name SideMenu
extends Control
## The Escape menus' shared look (owner, 2027-01-02: the old one was "super outdated now compared to everything else"): a
## gunmetal panel down the left with a picture on top and the buttons under it, like the war table's, and a big page
## beside it for what a button opens. The raid's is PauseMenu, the hideout's GameMenu fills one too.
## Whoever makes it gives `fill_page` (page id, the box to fill); show_page opens a page and lights its button.

const RAIL := 340.0
const GAP := 16.0
## The button of the page that's open.
const PICKED := Color("5a4b2b")
const QUIT_RED := Color("7c2a22")

var fill_page := Callable()
## Which page is open ("" = none).
var page := ""
var rail: VBoxContainer
var tag: Label
var heading: Label
var side_note: Label
var page_body: VBoxContainer
var _page_panel: PanelContainer
var _page_title: Label
var _page_scroll: ScrollContainer
var _pages := {}


func _init(picture: Texture2D, title: String) -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shade := ColorRect.new()   # (it stops clicks reaching what's behind)
	shade.color = Color(HudStyle.DEEP, 0.6)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var panel := PanelContainer.new()
	panel.name = "Rail"
	LootUI.skin_panel(panel)
	panel.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	panel.offset_right = RAIL
	add_child(panel)
	SafeArea.fit(panel)
	rail = UiKit.margin(panel, 16)
	rail.add_theme_constant_override("separation", 10)
	rail.add_child(_header(picture, title))
	_page_panel = PanelContainer.new()
	_page_panel.name = "Page"
	LootUI.skin_panel(_page_panel)
	_page_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_page_panel.offset_left = RAIL + GAP
	_page_panel.offset_top = GAP
	_page_panel.offset_right = -GAP
	_page_panel.offset_bottom = -GAP
	_page_panel.visible = false
	add_child(_page_panel)
	SafeArea.fit(_page_panel)
	var box := UiKit.margin(_page_panel, 18)
	box.add_theme_constant_override("separation", 10)
	_page_title = UiKit.heading("", 40)
	box.add_child(_page_title)
	_page_scroll = ScrollContainer.new()
	_page_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_page_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(_page_scroll)
	page_body = VBoxContainer.new()
	page_body.add_theme_constant_override("separation", 10)
	page_body.mouse_filter = Control.MOUSE_FILTER_PASS
	UiKit.scroll_inset(_page_scroll).add_child(page_body)


## The picture with the name over its dark lower edge, a tag in its corner and a short note (the time left) on the right.
func _header(picture: Texture2D, title: String) -> Control:
	var frame := PanelContainer.new()
	frame.custom_minimum_size = Vector2(0, 150)
	frame.clip_contents = true
	frame.add_theme_stylebox_override("panel", UiKit.box(HudStyle.DEEP, Color.BLACK))
	var photo := UiKit.picture(picture, Vector2.ZERO)
	photo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	frame.add_child(photo)
	var dark := Gradient.new()
	dark.set_color(0, Color(0, 0, 0, 0))
	dark.set_color(1, Color(0, 0, 0, 0.85))
	var fade := GradientTexture2D.new()
	fade.gradient = dark
	fade.fill_from = Vector2(0, 0.35)
	fade.fill_to = Vector2(0, 1)
	var lower := UiKit.picture(fade, Vector2.ZERO)
	lower.stretch_mode = TextureRect.STRETCH_SCALE
	frame.add_child(lower)
	tag = UiKit.tag("", HudStyle.BRASS)
	tag.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	tag.visible = false
	frame.add_child(tag)
	var words := MarginContainer.new()
	words.add_theme_constant_override("margin_left", 12)
	words.add_theme_constant_override("margin_right", 12)
	words.add_theme_constant_override("margin_bottom", 4)
	words.size_flags_vertical = Control.SIZE_SHRINK_END
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(words)
	var row := HBoxContainer.new()
	words.add_child(row)
	heading = UiKit.heading(title, 40)
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.clip_text = true
	row.add_child(heading)
	side_note = UiKit.heading("", 30, HudStyle.BRASS)
	row.add_child(side_note)
	return frame


func add_button(id: String, text: String, act: Callable, face := HudStyle.FACE, height := 54.0, size := 30, into: Control = null) -> Button:
	var button := UiKit.menu_button(text, act, face, size, height)
	button.name = id
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	(rail if into == null else into).add_child(button)
	return button


## A button that opens the page `id` beside the menu, headed by the button's words.
func add_page(id: String, button_name: String, text: String) -> Button:
	var button := add_button(button_name, text, show_page.bind(id))
	_pages[id] = button
	return button


## Pushes what's added next to the bottom.
func add_space() -> void:
	var space := Control.new()
	space.size_flags_vertical = Control.SIZE_EXPAND_FILL
	space.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rail.add_child(space)


func add_version() -> void:
	var words := UiKit.note("BLOXOV v%s" % ProjectSettings.get_setting("application/config/version", "?"), Color(HudStyle.INK, 0.45))
	words.name = "Version"
	words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rail.add_child(words)


## Opens page `id` ("" closes it), filled fresh so it shows things as they are now.
func show_page(id: String) -> void:
	UiKit.clear(page_body)
	page = id
	_page_panel.visible = id != ""
	for other: String in _pages:
		LootUI.style_button(_pages[other], 30, PICKED if other == id else HudStyle.FACE)
		if other == id:
			for state in ["normal", "hover", "pressed", "focus"]:
				((_pages[other] as Button).get_theme_stylebox(state) as StyleBoxFlat).border_color = HudStyle.BRASS
		(_pages[other] as Button).queue_redraw()
	if id == "":
		return
	_page_title.text = (_pages[id] as Button).text
	_page_scroll.scroll_vertical = 0
	fill_page.call(id, page_body)
