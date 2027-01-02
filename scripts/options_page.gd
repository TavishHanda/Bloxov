class_name OptionsPage
extends RefCounted
## The game's settings (0.24.1; in cards, two to a row, since 2027-01-02): the main screen's OPTIONS page, the hideout menu's
## OPTIONS window and the Escape menus all fill theirs from here. Saved as they change (GameSettings).

## Fills `body` with everything. `on_replay`: what REPLAY TUTORIAL does after resetting it (none: it starts on the
## next PLAY).
static func build(body: VBoxContainer, on_replay := Callable()) -> void:
	build_settings(body)
	if not GameSettings.is_phone():
		build_keys(body)
	_heading(body, "More")
	# The new-player tutorial (0.24.0), the whole thing again from the start.
	var tutorial_row := _row(body, "Tutorial")
	var replay := _small_button(tutorial_row, "ReplayTutorial", "REPLAY TUTORIAL")
	replay.pressed.connect(func() -> void:
		Profile.replay_tutorial()
		replay.text = "ON NEXT PLAY"
		replay.disabled = true
		if on_replay.is_valid():
			on_replay.call())
	_backup_rows(body)
	_about_rows(body)
	var reset_defaults := _small_button(_row(body, "All settings"), "ResetDefaults", "RESET TO DEFAULTS")
	reset_defaults.pressed.connect(func() -> void:
		GameSettings.reset_defaults()
		# The rows start over, showing the defaults.
		UiKit.clear(body)
		build(body, on_replay))


## The settings themselves (all a raid's Escape menu shows; its CONTROLS page has the keys).
static func build_settings(body: VBoxContainer) -> void:
	Profile.load_profile()
	var grid := _grid(body, "Playing")
	# First, so a new player finds it: every tip on or off (Tips).
	_toggle(grid, "Show tips", Tips.on(), func(on: bool) -> void: Tips.set_on(on)).name = "ShowTips"
	_toggle(grid, "Damage numbers", GameSettings.damage_numbers, func(on: bool) -> void: GameSettings.set_damage_numbers(on)).name = "DamageNumbers"
	_slider(grid, "Mouse speed", GameSettings.sensitivity, 0.1, 3.0, func(v: float) -> void: GameSettings.set_sensitivity(v), "%.2fx", 1.0).name = "Sensitivity"
	_slider(grid, "Aim speed", GameSettings.aim_sensitivity, 0.1, 3.0, func(v: float) -> void: GameSettings.set_aim_sensitivity(v), "%.2fx", 1.0)
	_toggle(grid, "Invert up and down", GameSettings.invert_y, func(on: bool) -> void: GameSettings.set_invert_y(on))
	if not GameSettings.is_phone():   # (hold or tap is for keys: touch has its own, build_touch)
		_toggle(grid, "Lean: tap, not hold", GameSettings.lean_toggle, func(on: bool) -> void: GameSettings.set_lean_toggle(on)).name = "LeanToggle"
		_toggle(grid, "Aim: tap, not hold", GameSettings.aim_toggle, func(on: bool) -> void: GameSettings.set_aim_toggle(on)).name = "AimToggle"
		_toggle(grid, "Sprint: tap, not hold", GameSettings.sprint_toggle, func(on: bool) -> void: GameSettings.set_sprint_toggle(on)).name = "SprintToggle"
	grid = _grid(body, "Sound")
	_slider(grid, "Volume", GameSettings.volume, 0.0, 1.0, func(v: float) -> void: GameSettings.set_volume(v), "%d%%", 100.0).name = "Volume"
	for key: String in GameSettings.MIX_NAMES:
		_slider(grid, GameSettings.MIX_NAMES[key], float(GameSettings.mix[key]), 0.0, 1.0,
			func(v: float) -> void: GameSettings.set_mix(key, v), "%d%%", 100.0).name = "Mix_" + key
	grid = _grid(body, "Picture")
	_graphics(grid)
	_slider(grid, "Field of view", GameSettings.fov, GameSettings.FOV_MIN, GameSettings.FOV_MAX, func(v: float) -> void: GameSettings.set_fov(v), "%.0f°", 1.0)
	if GameSettings.has_window():
		var full := _toggle(grid, "Full screen (F11)", GameSettings.fullscreen, GameSettings.set_fullscreen)
		full.name = "Fullscreen"
		full.add_to_group("fullscreen_toggle")
		_toggle(grid, "Vsync (no tearing)", GameSettings.vsync, func(on: bool) -> void: GameSettings.set_vsync(on))
		var limit := _small_button(_row(grid, "FPS limit"), "MaxFps", _fps_text())
		limit.pressed.connect(func() -> void:
			var at := GameSettings.MAX_FPS_CHOICES.find(GameSettings.max_fps)
			GameSettings.set_max_fps(GameSettings.MAX_FPS_CHOICES[(at + 1) % GameSettings.MAX_FPS_CHOICES.size()])
			limit.text = _fps_text())
	_toggle(grid, "Arm bob", GameSettings.arm_bob, func(on: bool) -> void: GameSettings.set_arm_bob(on))
	_toggle(grid, "Camera shake and bob", GameSettings.camera_motion, func(on: bool) -> void: GameSettings.set_camera_motion(on)).name = "CameraMotion"


## LOW / MEDIUM / HIGH, the one it's on in yellow.
static func _graphics(grid: Container) -> void:
	var row := _row(grid, "Graphics")
	row.name = "Graphics"
	var show := func() -> void:
		for quality in GameSettings.GRAPHICS_NAMES.size():
			var button := row.get_node(String(GameSettings.GRAPHICS_NAMES[quality])) as Button
			LootUI.style_button(button, 20, HudStyle.HAZARD if quality == GameSettings.graphics else HudStyle.FACE)
			button.queue_redraw()
	for quality in GameSettings.GRAPHICS_NAMES.size():
		var button := _small_button(row, String(GameSettings.GRAPHICS_NAMES[quality]), String(GameSettings.GRAPHICS_NAMES[quality]).to_upper())
		button.custom_minimum_size.x = 0
		button.pressed.connect(func() -> void:
			GameSettings.set_graphics(quality)
			show.call())
	show.call()


## The raid's touch settings: aim while FIRE is held, the lean buttons, and TOUCH LAYOUT (move, resize and hide the
## buttons: `on_layout`).
static func build_touch(body: VBoxContainer, on_layout: Callable) -> void:
	_toggle(body, "Aim while holding FIRE", TouchInput.auto_ads, func(on: bool) -> void:
		TouchInput.auto_ads = on
		GameSettings.save()).name = "TouchAutoAim"
	var row := _row(body, "Lean buttons")
	row.name = "TouchLean"
	var buttons: Array[Button] = []
	var show := func() -> void:
		for i in buttons.size():
			LootUI.style_button(buttons[i], 20, HudStyle.HAZARD if int(TouchInput.lean) == i else HudStyle.FACE)
			buttons[i].queue_redraw()
	for i in 3:
		var button := _small_button(row, "Lean%d" % i, ["OFF", "NEAR COVER", "ALWAYS"][i])
		button.custom_minimum_size.x = 0
		buttons.append(button)
		button.pressed.connect(func() -> void:
			TouchInput.lean = i as TouchInput.Lean
			GameSettings.save()
			show.call())
	show.call()
	_small_button(_row(body, "Move, resize or hide the buttons"), "TouchLayout", "TOUCH LAYOUT").pressed.connect(on_layout)


## (0.41.25) PRIVACY and CREDITS: web players skip the main screen, and the stores want the privacy page reachable in
## the game (docs/STORE_RULES.md). Each opens its words under the row; pressing it again closes them.
static func _about_rows(body: VBoxContainer) -> void:
	var row := _row(body, "About")
	row.name = "AboutRow"
	var pages := {"Privacy": TitleScreen.page_text(TitleScreen.PRIVACY), "Credits": TitleScreen.page_text(TitleScreen.CREDITS)}
	for page: String in pages:
		var words: Label = pages[page]
		words.name = page + "Text"
		words.visible = false
		body.add_child(words)
		_small_button(row, page, page.to_upper()).pressed.connect(func() -> void:
			var opening := not words.visible
			for other: Label in pages.values():
				other.visible = other == words and opening)


static func _fps_text() -> String:
	return "NO LIMIT" if GameSettings.max_fps <= 0 else "%d FPS" % GameSettings.max_fps


## Save backup (0.25.5): SAVE TO FILE downloads the whole save; LOAD FROM FILE reads one, says what's in it and asks
## before replacing this one. Once loaded the screen starts over, showing the loaded save.
static func _backup_rows(body: VBoxContainer) -> void:
	var row := _row(body, "Save backup")
	row.name = "BackupRow"
	var note := Label.new()
	note.name = "BackupNote"
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size.x = 520
	HudStyle.style_label(note, 20, HudStyle.BRASS)
	note.visible = false
	var confirm := HBoxContainer.new()
	confirm.name = "BackupConfirm"
	confirm.add_theme_constant_override("separation", 10)
	confirm.visible = false
	var show_note := func(text: String) -> void:
		note.text = text
		note.visible = text != ""
		# The page scrolls: bring the note (and LOAD IT under it, the last rows) into view once they're laid out.
		var scroll := _scroll_of(body)
		if scroll != null and note.visible:
			body.get_tree().create_timer(0.05).timeout.connect(func() -> void:
				scroll.ensure_control_visible(confirm if confirm.visible else note))
	var package := {}
	var save_button := _small_button(row, "SaveBackup", "SAVE TO FILE")
	save_button.pressed.connect(func() -> void:
		confirm.visible = false
		SaveBackup.export_file(body, show_note))
	var load_button := _small_button(row, "LoadBackup", "LOAD FROM FILE")
	load_button.pressed.connect(func() -> void:
		confirm.visible = false
		SaveBackup.pick_file(body, func(text: String) -> void:
			var read := SaveBackup.read(text)
			if read.has("error"):
				show_note.call(read["error"])
				return
			package.clear()
			package.merge(read)
			confirm.visible = true
			show_note.call("Load this save (%s)? It replaces the progress you have now." % read["summary"])))
	body.add_child(note)
	body.add_child(confirm)
	var yes := _small_button(confirm, "Yes", "LOAD IT")
	yes.pressed.connect(func() -> void:
		SaveBackup.apply(package)
		body.get_tree().reload_current_scene())
	var no := _small_button(confirm, "No", "CANCEL")
	no.pressed.connect(func() -> void:
		confirm.visible = false
		show_note.call(""))


## Controls (0.26.0, Keybinds update): a button per action showing its key; click it, then press the new key or mouse
## button (Escape cancels). A key another action had swaps over. Not on phones (touch controls have their own layout).
static func build_keys(body: VBoxContainer) -> void:
	var heading := _row(body, "Click a key to change it")
	heading.name = "KeysHeading"
	var grid: GridContainer = null
	var reset := _small_button(heading, "ResetKeys", "RESET KEYS")
	var note := Label.new()
	note.name = "KeysNote"
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size.x = 520
	HudStyle.style_label(note, 20, HudStyle.BRASS)
	note.visible = false
	var buttons := {}
	var refresh := func() -> void:
		for action: String in buttons:
			(buttons[action] as Button).text = Keybinds.key_of(action).to_upper()
	var catcher := KeyCatcher.new()
	body.tree_exiting.connect(catcher.queue_free)
	for row: Array in Keybinds.ACTIONS:
		var action: String = row[0]
		if action == "":
			grid = _grid(body, String(row[1]))
			continue
		var line := _row(grid, String(row[1]))
		line.name = "Key_" + action
		var button := _small_button(line, "Bind", "")
		button.custom_minimum_size.x = 150
		buttons[action] = button
		button.pressed.connect(func() -> void:
			refresh.call()
			button.text = "PRESS A KEY..."
			note.visible = false
			catcher.listen(button, func(event: InputEvent) -> void:
				if event != null:
					var result := Keybinds.bind(action, event)
					note.text = result["note"]
					note.visible = note.text != ""
					# Right under the group that was changed, where the eyes are (the list is long).
					body.move_child(note, line.get_parent().get_parent().get_index() + 1)
				refresh.call()))
	body.add_child(note)
	reset.pressed.connect(func() -> void:
		catcher.stop()
		Keybinds.reset_all()
		note.text = "Every key is back to the default."
		note.visible = true
		body.move_child(note, heading.get_parent().get_index() + 1)
		refresh.call())
	refresh.call()


## Waits for the next key or mouse button press on `button`'s behalf and hands it over (null = cancelled). Sits last
## under the window's root so it hears the press before the screens do (Tab would open the bag otherwise). Escape
## cancels; so does a left click anywhere but the waiting button (that click still goes through), so clicking
## another row or RESET doesn't bind the left mouse button by accident. Left-click the waiting button to bind it.
class KeyCatcher extends Node:
	var _done := Callable()
	var _button: Control

	func listen(button: Control, done: Callable) -> void:
		stop()
		_done = done
		_button = button
		if not is_inside_tree():
			button.get_tree().root.add_child(self)
		else:
			get_parent().move_child(self, -1)

	func stop() -> void:
		if _done.is_valid():
			var done := _done
			_done = Callable()
			done.call(null)

	func _input(event: InputEvent) -> void:
		if not _done.is_valid() or event.is_echo() or not event.is_pressed():
			return
		if not (event is InputEventKey or event is InputEventMouseButton):
			return
		var mouse := event as InputEventMouseButton
		if mouse != null and mouse.button_index == MOUSE_BUTTON_LEFT and not (is_instance_valid(_button)
				and _button.get_global_rect().has_point(_button.get_global_mouse_position())):
			stop()
			return
		get_viewport().set_input_as_handled()
		var done := _done
		_done = Callable()
		if event is InputEventKey and (event as InputEventKey).physical_keycode == KEY_ESCAPE:
			done.call(null)
		else:
			done.call(event)


static func _small_button(row: Control, node_name: String, text: String) -> Button:
	var button := Button.new()
	button.name = node_name
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(200, 44)
	LootUI.style_button(button, 20)
	row.add_child(button)
	return button


static func _scroll_of(node: Node) -> ScrollContainer:
	while node != null and not node is ScrollContainer:
		node = node.get_parent()
	return node as ScrollContainer


static func _heading(body: VBoxContainer, title: String) -> void:
	body.add_child(UiKit.note(title.to_upper(), HudStyle.BRASS))


## A named group of settings, two to a row.
static func _grid(body: VBoxContainer, title: String) -> GridContainer:
	_heading(body, title)
	var grid := GridContainer.new()
	grid.name = title
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 8)
	grid.mouse_filter = Control.MOUSE_FILTER_PASS
	body.add_child(grid)
	return grid


static func _card() -> StyleBoxFlat:
	var face := UiKit.box(UiKit.PANEL_DARK, Color.BLACK, 2, 2, 0)
	face.content_margin_left = 14
	face.content_margin_right = 12
	return face


## A setting's card: its name, and what's added to the row it returns on the right.
static func _row(into: Container, title: String) -> HBoxContainer:
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(0, 52)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.mouse_filter = Control.MOUSE_FILTER_PASS   # (a finger on it still scrolls the page)
	card.add_theme_stylebox_override("panel", _card())
	into.add_child(card)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	var label := UiKit.note(title, HudStyle.INK)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	card.add_child(row)
	return row


static func _slider(into: Container, title: String, value: float, low: float, high: float, on_change: Callable, shown: String, show_scale: float) -> HBoxContainer:
	var row := _row(into, title)
	var slider := HSlider.new()
	slider.name = "Slider"
	slider.min_value = low
	slider.max_value = high
	slider.step = 0.01
	slider.value = value
	slider.focus_mode = Control.FOCUS_NONE
	slider.custom_minimum_size = Vector2(170, 44)
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	PauseMenuStyle.style_slider(slider)
	row.add_child(slider)
	var readout := UiKit.note(shown % (value * show_scale), HudStyle.INK)
	readout.name = "Value"
	readout.custom_minimum_size.x = 56
	readout.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(readout)
	slider.value_changed.connect(func(v: float) -> void:
		on_change.call(v)
		readout.text = shown % (v * show_scale))
	return row


## On or off: the whole card is the switch.
static func _toggle(into: Container, title: String, on: bool, on_change: Callable) -> CheckButton:
	var box := CheckButton.new()
	box.text = title
	box.button_pressed = on
	box.focus_mode = Control.FOCUS_NONE
	box.custom_minimum_size = Vector2(0, 52)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.mouse_filter = Control.MOUSE_FILTER_PASS
	PauseMenuStyle.style_switch(box, _card())
	box.toggled.connect(on_change)
	into.add_child(box)
	return box
