class_name Tutorial
extends CanvasLayer
## The new-player tutorial in the hideout (0.24.0; 0.41.68, owner: "not enough for someone who doesn't play extraction
## shooters or games at all"). First an offer: the practice raid (Training), where you do everything a raid asks of you
## once, or straight on for someone who knows shooters. Then a walk round what the hideout is for: what every
## button in the menu does (MenuTour), and the war table with what a first raid should be. One step at a time on a card
## at the top of the screen (CoachCard); a marker shows where to go. SKIP TUTORIAL ends it any time;
## OPTIONS on the main screen has REPLAY TUTORIAL and the "Show tips" switch.
## After it, short tips (Tips) come up as you play; the button guide's last stop shows one and how to turn them off.
## Someone who has already played (a raid, money, stash, quests: Profile.has_played) never gets it (owner).
## On touch screens (phones, and computers after a touch: TouchInput.active) the steps name the on-screen buttons
## instead of keys (TOUCH_STEPS, 0.31.11), and the card switches wording the moment the controls do.
## Nothing here is sent anywhere: it's saved with the profile on your own device.

const DONE := Profile.TUTORIAL_DONE
## "at": the station the marker points to; "caps": what to press (CoachCard); keys are filled in (keys()).
## (Step 1 is where Training.mark_done puts you.)
const STEPS: Array[Dictionary] = [
	{"id": "offer", "title": "NEW HERE?", "text": "Learn a raid in a practice yard, one thing at a time."},
	{"id": "gear", "at": "stash", "title": "THIS IS HOME", "caps": ["inventory"],
		"text": "Nobody can hurt you here. Press {tab} to see what you own.",
		"hint": "{move} to walk, the mouse to look, just like in a raid."},
	{"id": "tour", "title": "WHAT'S WHAT", "caps": ["inventory"], "text": "Press {tab} for a quick look at what every button does."},
	{"id": "raid", "at": "war_table", "title": "YOUR FIRST RAID", "caps": ["interact"],
		"text": "Grab a little loot, then leave early: getting out is the win. Press {use} at the war table, then START RAID."},
]
## The same steps worded for the touch controls (0.29.9 raid, 0.29.10 hideout), where they differ.
const TOUCH_STEPS := {
	"gear": "Nobody can hurt you here. Tap MENU (top right) to see what you own.",
	"tour": "Tap MENU (top right) for a quick look at what every button does.",
	"raid": "Grab a little loot, then leave early: getting out is the win. Tap USE at the war table, then START RAID.",
}
const TOUCH_HINTS := {"gear": "Left thumb to walk, right thumb to look, just like in a raid."}

var world: HideoutWorld
var _card: CoachCard
var _skip: Button
var _marker: Control
var _marker_seen := []   # what it was last drawn for
## The offer: a dark screen under the card, so a click anywhere else doesn't start the walking.
var _offer: Control
var _at := 0
## The button guide was started.
var _saw := false
## The wording on the card is for the touch controls.
var _touch := false


## Should the hideout walk run (not finished, and not online, where the hideout opens on its menu)?
static func wants_hideout() -> bool:
	return int(Profile.tutorial["step"]) < DONE and not Network.main.is_client()


## REPLAY TUTORIAL: the walk and the tips again from the start.
static func replay() -> void:
	Profile.tutorial = Profile.fresh_tutorial()
	Profile.save_profile()


## The key an action is on, as shown to the player ("F", "Shift", "Right mouse"; rebindable since 0.26.0).
static func key(action: String) -> String:
	return Keybinds.name_of(action)


## `text` with {move}, {use} and the like swapped for the keys they're on.
static func keys(text: String) -> String:
	return text.format({
		"move": key("move_forward") + key("move_left") + key("move_back") + key("move_right"),
		"sprint": key("sprint"), "use": key("interact"), "aim": key("aim"), "reload": key("reload"),
		"tab": key("inventory"), "heal": key("heal"), "map": key("map"), "extracts": key("extracts"),
		"jump": key("jump"), "crouch": key("crouch"), "prone": key("prone"), "shoot": key("shoot"),
		"ping": key("ping"), "forward": key("move_forward"), "melee": key("melee"),
		"meds": key("hotbar_3"), "nade": key("hotbar_4"), "drink": key("hotbar_5"),
		"fire": "click" if Keybinds.code("shoot") == "mouse:%d" % MOUSE_BUTTON_LEFT else "press " + key("shoot"),
		"aim_low": "the right mouse button" if Keybinds.code("aim") == "mouse:%d" % MOUSE_BUTTON_RIGHT else key("aim"),
	})


func _init(owner_world: HideoutWorld) -> void:
	world = owner_world
	layer = 6   # (over the hideout menu, so the steps that happen in it show)


func _ready() -> void:
	_at = clampi(int(Profile.tutorial["step"]), 0, STEPS.size() - 1)
	_card = CoachCard.new()
	add_child(_card)
	_skip = Button.new()
	_skip.name = "Skip"
	_skip.text = "SKIP TUTORIAL"
	_skip.focus_mode = Control.FOCUS_NONE
	_skip.custom_minimum_size = Vector2(190, 44)
	LootUI.style_button(_skip, 20)
	_skip.pressed.connect(skip)
	_card.corner.add_child(_skip)
	world.touch.blockers.append(_skip)   # (a tap on it isn't a look drag too)
	_marker = Control.new()
	_marker.name = "Marker"
	_marker.set_anchors_preset(Control.PRESET_FULL_RECT)
	_marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_marker.draw.connect(_draw_marker)
	add_child(_marker)
	if step_id() == "offer":
		_build_offer()
	_show()


## The first card: the practice raid, or not. In the middle of the screen, with the hideout dimmed behind it.
func _build_offer() -> void:
	_offer = ColorRect.new()
	_offer.name = "Offer"
	(_offer as ColorRect).color = Color(HudStyle.DEEP, 0.6)
	_offer.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_offer)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_offer.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(780, 0)
	panel.add_theme_stylebox_override("panel", UiKit.box(HudStyle.FACE_DK, HudStyle.BRASS, 3, 3, 24))
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 16)
	panel.add_child(box)
	var heading := UiKit.heading("NEW HERE?", 50, HudStyle.BRASS)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(heading)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	box.add_child(row)
	row.add_child(_choice("Training", "PRACTICE RAID", "loading_training", "Never played a shooter, or not one like this? Learn it all in a safe yard, one thing at a time. A few minutes.",
		"START TRAINING", HudStyle.HAZARD, start_training))
	row.add_child(_choice("Know", "I KNOW SHOOTERS", "title_dusk", "You've done this before. A quick look round your hideout, then your first raid.",
		"SHOW ME THE HIDEOUT", HudStyle.FACE_HI, know_shooters))
	var skip_row := CenterContainer.new()
	box.add_child(skip_row)
	var no := Button.new()
	no.name = "OfferSkip"
	no.text = "SKIP TUTORIAL"
	no.focus_mode = Control.FOCUS_NONE
	no.custom_minimum_size = Vector2(230, 44)
	LootUI.style_button(no, 20)
	no.pressed.connect(skip)
	skip_row.add_child(no)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	world.walker.locked = true


func _choice(id: String, heading: String, picture: String, text: String, press: String, face: Color, act: Callable) -> Control:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", UiKit.box(HudStyle.FACE, HudStyle.FACE_HI, 2, 2, 12))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)
	var shot := TextureRect.new()
	shot.texture = load("res://assets/textures/%s.jpg" % picture)
	shot.custom_minimum_size = Vector2(330, 150)
	shot.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shot.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	box.add_child(shot)
	box.add_child(UiKit.heading(heading, 30))
	var words := UiKit.heading(text, 20, HudStyle.INK_DIM)
	words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	words.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(words)
	var button := Button.new()
	button.name = id
	button.text = press
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(0, 58)
	LootUI.style_button(button, 20, face)
	button.pressed.connect(act)
	box.add_child(button)
	return panel


func start_training() -> void:
	world.menu.start_training()


func know_shooters() -> void:
	_go_to(1)


## The step on the card. Profile's step is DONE once the last card shows (it stays up for this visit).
func step_id() -> String:
	return String(STEPS[_at]["id"])


func skip() -> void:
	Profile.tutorial["step"] = DONE
	Profile.save_profile()
	_close_offer()
	queue_free()


func _close_offer() -> void:
	if _offer != null:
		_offer.queue_free()
		_offer = null
		world.walker.locked = world.menu_open()


func _go_to(step: int) -> void:
	_close_offer()
	_at = step
	_saw = false
	if step_id() == "tour" and _on_gear():
		_saw = true
		world.menu.start_tour()
	Profile.tutorial["step"] = _at if _at < STEPS.size() - 1 else DONE
	Profile.save_profile()
	_show()


func _process(_delta: float) -> void:
	if _offer != null and world.menu_open():   # (a station's screen came up some other way: ask again after it)
		_offer.visible = false
	elif _offer != null and not _offer.visible:
		_offer.visible = true
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		world.walker.locked = true
	if step_id() == "tour" and not _saw and _on_gear():   # (left off here last time)
		_go_to(_at)
	if _at < STEPS.size() - 1 and _is_done(step_id()):
		if step_id() == "tour":
			if world.menu_open():
				world.close_menu()   # (on to the war table, on foot)
		_go_to(_at + 1)
		_card.cheer()
	elif TouchInput.active != _touch:
		_show()
	if step_id() == "tour":   # (the button guide has a card of its own)
		_card.visible = not world.menu_open()
	# At the range, under the range's own top line; over the menu, at the bottom (its top bar and headings stay clear).
	_card.position.y = 52.0 if world.in_range() else 12.0
	if world.menu_open():
		_card.position.y = _marker.size.y - _card.size.y - 40.0
	_marker.visible = _offer == null and not world.menu_open() and not world.in_range()
	# (only when you've moved or turned, or the card changed: as in MenuHint)
	var seen := [world.walker.camera.global_transform, _at, _card.position.y, _card.size.y, _marker.size]
	if seen != _marker_seen:
		_marker_seen = seen
		_marker.queue_redraw()


func _is_done(id: String) -> bool:
	match id:
		"gear":
			return _on_gear()
		"tour":   # (closing the menu ends the button guide too)
			return _saw and world.menu.tour == null
	return false


## The menu is open on your own gear. (Someone who walks up to a trader first gets the trader, not the button guide.)
func _on_gear() -> bool:
	return world.menu_open() and world.menu.current_screen() == "gear"


func _show() -> void:
	var step := STEPS[_at]
	var words := step_text(step_id())
	var hint := String(TOUCH_HINTS.get(step_id(), "") if _touch else keys(String(step.get("hint", ""))))
	_card.visible = _offer == null
	_card.show_step("YOUR HIDEOUT", maxi(_at - 1, 0), STEPS.size() - 1, step["title"], words, step.get("caps", []), hint)
	_skip.visible = _at < STEPS.size() - 1


## A step's words: keys filled in, or the touch buttons when those are in use.
func step_text(id: String) -> String:
	_touch = TouchInput.active
	if _touch and TOUCH_STEPS.has(id):
		return String(TOUCH_STEPS[id])
	for entry: Dictionary in STEPS:
		if entry["id"] == id:
			return keys(String(entry["text"]))
	return ""


## The station the marker points to (its Marker3D), or null.
func target() -> Node3D:
	var at := String(STEPS[_at].get("at", ""))
	return world.get_node_or_null("Level/Stations/" + at) as Node3D if at != "" else null


func _draw_marker() -> void:
	var spot := target()
	if spot != null:
		CoachCard.draw_marker(_marker, world.walker.camera, spot.global_position + Vector3.UP * 2.2,
			world.station_name(spot.name).to_upper(), _card.position.y + _card.size.y + 40.0)
