class_name GameMenu
extends CanvasLayer
## The hideout's Escape menu (owner, 2026-12-26: "a typical game sends you to that screen, like options, quit the game,
## etc.", it used to open the stash): RESUME, OPTIONS, DISCORD, MAIN MENU, QUIT GAME. The stash and traders stay on the inventory
## key. A raid has its own (the HUD's pause menu). A browser has no main screen and can't close itself: RESUME, OPTIONS and DISCORD.
## The hideout goes on behind it. HideoutWorld opens it and does what its buttons ask.

signal resumed
signal title_asked
signal quit_asked
## REPLAY TUTORIAL in OPTIONS.
signal replay_asked

var _main: PanelContainer
var _discord: Button
var _options: PanelContainer
var _options_scroll: ScrollContainer


func _init() -> void:
	name = "GameMenu"
	layer = 8   # (over the stash menu and the tutorial's cards)
	visible = false


func _ready() -> void:
	var shade := ColorRect.new()
	shade.color = Color(HudStyle.DEEP, 0.6)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(shade)   # (it stops clicks reaching what's behind)
	_main = _plate(Vector2(440, 0))
	var box := UiKit.margin(_main, 26)
	box.add_theme_constant_override("separation", 12)
	var title := UiKit.heading("BLOXOV", 50)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	_button(box, "Resume", "RESUME", resumed.emit, HudStyle.HAZARD)
	_button(box, "Options", "OPTIONS", open_options)
	_discord = _button(box, "Discord", "DISCORD", Community.open_discord)
	if not OS.has_feature("web"):
		_button(box, "MainMenu", "MAIN MENU", title_asked.emit)
		if not OS.has_feature("mobile"):   # (phones close apps themselves)
			_button(box, "Quit", "QUIT GAME", quit_asked.emit)
	_options = _plate(Vector2(780, 600))
	_options.visible = false
	var page := UiKit.margin(_options, 20)
	page.add_theme_constant_override("separation", 14)
	var head := HBoxContainer.new()
	page.add_child(head)
	var words := UiKit.heading("OPTIONS", 40)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(words)
	_button(head, "Back", "BACK", close_options, HudStyle.FACE, 20).custom_minimum_size = Vector2(120, 44)
	_options_scroll = ScrollContainer.new()
	_options_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_options_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	page.add_child(_options_scroll)


func open() -> void:
	close_options()
	_discord.visible = Community.shown()
	visible = true


## Escape: OPTIONS goes back to the menu, the menu back to the hideout.
func back() -> void:
	if _options.visible:
		close_options()
	else:
		resumed.emit()


## Its rows are filled fresh, so they show the settings as they are now.
func open_options() -> void:
	for child in _options_scroll.get_children():
		_options_scroll.remove_child(child)
		child.queue_free()
	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 14)
	_options_scroll.add_child(body)
	OptionsPage.build(body, replay_asked.emit)
	_main.visible = false
	_options.visible = true


func close_options() -> void:
	_options.visible = false
	_main.visible = true


func options_open() -> bool:
	return visible and _options.visible


func _plate(least: Vector2) -> PanelContainer:
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	SafeArea.fit(center)
	var panel := PanelContainer.new()
	LootUI.skin_panel(panel)
	panel.custom_minimum_size = least
	center.add_child(panel)
	return panel


func _button(parent: Control, id: String, text: String, act: Callable, face := HudStyle.FACE, size := 30) -> Button:
	var button := Button.new()
	button.name = id
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(0, 60)
	LootUI.style_button(button, size, face)
	button.pressed.connect(act)
	parent.add_child(button)
	return button
