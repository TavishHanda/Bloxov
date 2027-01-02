class_name PauseMenu
extends SideMenu
## The raid's Escape menu (a SideMenu since 2027-01-02; the owner picks what's on it): the map and the time left, RESUME, and the
## pages QUESTS (QuestTracker), SETTINGS and CONTROLS (OptionsPage), then HIDE HUD, FREE CAMERA and LEAVE RAID, which
## asks first. The HUD makes it, shows it and does what its buttons ask; this only builds and fills it.

signal resume_asked
signal hide_hud_asked
signal free_cam_asked
signal leave_asked
## TOUCH LAYOUT on the CONTROLS page (touch screens).
signal touch_layout_asked

var play_button: Button
var quests_button: Button
var hide_button: Button
var cam_button: Button
var leave_button: Button
## "Are you sure?", in LEAVE RAID's place once it's pressed.
var leave_confirm: VBoxContainer


func _init() -> void:
	var at := RaidMap.map_index()
	var screen: Array = LoadingScreen.MAP_SCREENS.get(RaidMap.path(), [LoadingScreen.PICTURE])
	super(load(screen[0]), "TRAINING" if RaidMap.training else String(RaidMap.MAPS[at][0]) if at >= 0 else "RAID")
	name = "Menu"
	visible = false
	fill_page = _fill
	play_button = add_button("PlayButton", "RESUME", resume_asked.emit, HudStyle.HAZARD, 64.0)
	play_button.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS   # (the moment you click, not when you let go)
	quests_button = add_page("quests", "QuestsButton", "QUESTS")
	quests_button.visible = not RaidMap.training
	add_page("settings", "SettingsButton", "SETTINGS")
	add_page("controls", "KeysButton", "CONTROLS")
	var row := HBoxContainer.new()
	row.name = "RecordingRow"
	row.add_theme_constant_override("separation", 10)
	rail.add_child(row)
	hide_button = add_button("HideHudButton", "HIDE HUD", hide_hud_asked.emit, HudStyle.FACE, 44.0, 20, row)
	cam_button = add_button("FreeCamButton", "FREE CAMERA", free_cam_asked.emit, HudStyle.FACE, 44.0, 20, row)
	add_space()
	leave_button = add_button("LeaveButton", "LEAVE RAID", ask_leave, QUIT_RED)
	_build_confirm()
	add_version()
	visibility_changed.connect(_on_shown)


func _build_confirm() -> void:
	leave_confirm = VBoxContainer.new()
	leave_confirm.name = "LeaveConfirm"
	leave_confirm.add_theme_constant_override("separation", 8)
	leave_confirm.visible = false
	leave_confirm.add_child(UiKit.note("Leave the raid? It counts as dying: everything you carried is lost (your secure pocket comes home).", HudStyle.INK, true))
	rail.add_child(leave_confirm)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	leave_confirm.add_child(row)
	add_button("Stay", "STAY", cancel_leave, HudStyle.FACE, 50.0, 30, row)
	add_button("Leave", "LEAVE", _confirm_leave, HudStyle.BLOOD, 50.0, 30, row)


## The practice raid: it can be left without losing anything.
func set_training() -> void:
	leave_button.text = "LEAVE TRAINING"
	(leave_confirm.get_child(0) as Label).text = "Leave the practice raid? You can play it again from OPTIONS, REPLAY TUTORIAL."


## It opens on the quests (the practice raid has none), and leaves no page waiting for a key behind it.
func _on_shown() -> void:
	cancel_leave()
	if visible:
		show_page("settings" if RaidMap.training else "quests")
	elif page == "controls":
		show_page("")


## LEAVE RAID pressed: ask first, in case it was a misclick.
func ask_leave() -> void:
	leave_button.visible = false
	leave_confirm.visible = true


func cancel_leave() -> void:
	leave_confirm.visible = false
	leave_button.visible = true


func _confirm_leave() -> void:
	cancel_leave()
	leave_asked.emit()


## Every frame while it's open: the time left, and whether the raid waits for you (an online one goes on).
func refresh(time_left: String, last_minute: bool, online: bool) -> void:
	side_note.text = time_left
	side_note.add_theme_color_override("font_color", HudStyle.BLOOD.lightened(0.2) if last_minute else HudStyle.BRASS)
	tag.visible = true
	tag.text = "NOT PAUSED" if online else "PAUSED"


func _fill(id: String, body: VBoxContainer) -> void:
	match id:
		"quests":
			var quests := QuestTracker.new()
			body.add_child(quests)
			quests.refresh()
		"settings":
			OptionsPage.build_settings(body)
		"controls":
			if TouchInput.active:
				OptionsPage.build_touch(body, touch_layout_asked.emit)
			else:
				OptionsPage.build_keys(body)
