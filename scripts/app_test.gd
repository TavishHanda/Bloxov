class_name AppTest
extends CanvasLayer
## "Help test the Android app" (0.41.88, owner OK'd 2026-12-26): Google lets a new developer release an app only after 12
## people have tested it for 14 days in a row, so players of the web game on an Android phone are asked to join in. A button
## in the hideout (under MENU) and in the menu's list opens this card with Google's two links. Only on the web game in an
## Android browser, and only once both links are filled in: until the test exists nobody sees any of it.

## The testers' Google Group, and Google's page for joining the test ("" = not open yet, all of this stays hidden).
const GROUP_URL := ""
const JOIN_URL := ""   # (https://play.google.com/apps/testing/com.bloxov.game once the closed test runs)

static var forced := false   # (tests and pictures)
static var put_away := false   # NOT NOW: the hideout's button is gone until the game is next opened


var _close_button: Button


static func on() -> bool:
	return forced or (OS.has_feature("web_android") and GROUP_URL != "" and JOIN_URL != "")


## The hideout's button: until you say not now, or have opened Google's join page.
static func button_on() -> bool:
	return on() and not put_away and not GameSettings.app_test_joined


static func make_button(press: Callable) -> Button:
	var button := UiKit.menu_button("HELP TEST THE APP", press, HudStyle.EXTRACT, 20, 56.0)
	button.name = "AppTestButton"
	button.custom_minimum_size.x = 170
	return button


## Puts the card over everything in `parent`.
static func open(parent: Node) -> AppTest:
	var card := AppTest.new()
	parent.add_child(card)
	return card


func _init() -> void:
	name = "AppTest"
	layer = 20
	var shade := ColorRect.new()
	shade.color = Color(HudStyle.DEEP, 0.7)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(760, 0)
	panel.add_theme_stylebox_override("panel", UiKit.box(HudStyle.FACE_DK, HudStyle.BRASS, 3, 3, 24))
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	panel.add_child(box)
	var heading := UiKit.heading("HELP TEST THE ANDROID APP", 40, HudStyle.BRASS)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(heading)
	box.add_child(_words("Bloxov is coming to Google Play. Before Google lets us release it, at least 12 players have to test the app for 14 days in a row. You could be one of them."))
	box.add_child(_words("It's free. Both steps open Google's pages: use the same Google account for both, then stay in the test for the 14 days and play when you like."))
	box.add_child(_words(PhoneApp.separate_note()))
	# (never offered there: docs/STORE_RULES.md, "The owner's store decisions")
	box.add_child(_words("The test isn't open in the EU, Iceland, Liechtenstein, Norway or the UK.", HudStyle.INK_DIM))
	var steps := HBoxContainer.new()
	steps.add_theme_constant_override("separation", 14)
	box.add_child(steps)
	for step: Array in [["Group", "1. JOIN THE TESTERS", GROUP_URL], ["Join", "2. GET THE APP", JOIN_URL]]:
		var button := UiKit.menu_button(step[1], _go.bind(step[0], step[2]), HudStyle.HAZARD, 30, 72.0)
		button.name = step[0]
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		steps.add_child(button)
	box.add_child(_words("Joining shows us the email address of that Google account. We use it only for this test.", HudStyle.INK_DIM))
	var row := CenterContainer.new()
	box.add_child(row)
	var no := UiKit.menu_button("NOT NOW", close)
	no.name = "NotNow"
	_close_button = no
	no.custom_minimum_size.x = 230
	row.add_child(no)


func _words(text: String, color := HudStyle.INK) -> Label:
	var words := UiKit.heading(text, 20, color)
	words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return words


func _go(step: String, url: String) -> void:
	if url != "":
		OS.shell_open(url)
	if step == "Join":
		GameSettings.set_app_test_joined()
		_close_button.text = "CLOSE"


func close() -> void:
	put_away = true
	queue_free()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()
