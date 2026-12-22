class_name RejoinPanel
extends ColorRect
## "You're still in a raid": asked in the hideout when the game closed or crashed mid-raid (0.40.62, owner). Covers the
## whole menu until it's answered, so nothing can be changed in the stash meanwhile. GIVE UP asks once more first.

var _go := Callable()
var _give_up := Callable()
var _text: Label
var _give_up_button: Button
var _lead := ""
## PvP: when the server gives the place away (msec; 0 = no time limit, solo).
var _until := 0


func _init() -> void:
	name = "Rejoin"
	visible = false
	color = Color(0.05, 0.05, 0.05, 0.85)
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	panel.custom_minimum_size = Vector2(600, 0)
	LootUI.skin_panel(panel)
	add_child(panel)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 18)
	panel.add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	margin.add_child(column)
	var title := Label.new()
	title.text = "YOU'RE STILL IN A RAID"
	HudStyle.style_label(title, 30, HudStyle.HAZARD)
	column.add_child(title)
	_text = Label.new()
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	HudStyle.style_label(_text, 20)
	_text.add_theme_font_override("font", HudStyle.spaced_font(20))
	column.add_child(_text)
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_END
	buttons.add_theme_constant_override("separation", 10)
	column.add_child(buttons)
	_give_up_button = Button.new()
	_give_up_button.name = "GiveUp"
	_give_up_button.custom_minimum_size = Vector2(0, 48)   # (tall enough to tap)
	_give_up_button.focus_mode = Control.FOCUS_NONE
	LootUI.style_button(_give_up_button)
	_give_up_button.pressed.connect(press_give_up)
	buttons.add_child(_give_up_button)
	var go := Button.new()
	go.name = "Go"
	go.text = "REJOIN RAID"
	go.custom_minimum_size = Vector2(0, 48)
	go.focus_mode = Control.FOCUS_NONE
	LootUI.style_button(go, 24, HudStyle.HAZARD)
	go.pressed.connect(press_rejoin)
	buttons.add_child(go)


## Asks: `lead` says what happened; `seconds` > 0 counts down to when the place is gone.
func ask(lead: String, seconds: float, go: Callable, give_up: Callable) -> void:
	_lead = lead
	_go = go
	_give_up = give_up
	_until = Time.get_ticks_msec() + int(seconds * 1000.0) if seconds > 0.0 else 0
	_give_up_button.text = "GIVE UP"
	visible = true
	move_to_front()
	_process(0.0)


func _process(_delta: float) -> void:
	if not visible:
		return
	if _until == 0:
		_text.text = _lead
		return
	var left := maxi(ceili((_until - Time.get_ticks_msec()) / 1000.0), 0)
	_text.text = _lead + "\n\nTime left to get back: %d:%02d" % [left / 60, left % 60]
	if left == 0:   # (too late: the answer is the same as going back, and the server says how it ended)
		press_rejoin()


func press_rejoin() -> void:
	visible = false
	if _go.is_valid():
		_go.call()


func press_give_up() -> void:
	if _give_up_button.text == "GIVE UP":
		_give_up_button.text = "SURE? YOU LOSE YOUR GEAR"
		return
	visible = false
	if _give_up.is_valid():
		_give_up.call()
