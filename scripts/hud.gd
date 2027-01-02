extends CanvasLayer
## Everything on screen: crosshair, hit markers, health, ammo, raid timer, loot prompts, extract status, the map (M),
## the pause menu, the backpack/loot screen and the end-of-raid screen.
## The game pauses only while the pause menu is open (solo only: an online raid keeps going, like any online game).
## This node keeps running while paused.
## F3 toggles a debug overlay. F4 toggles raw mouse input (web only; press Esc and click to re-lock).
## Recording tools (0.31.12, owner): the hide-HUD key (F1) takes everything off the screen for clean clips, and the
## free camera (F2, solo raids, FreeCam) flies round the raid; both are in the pause menu too, for touch screens.

@export var player: Player
@export var raid: Raid

@onready var vignette: ColorRect = $Vignette
@onready var damage_indicator: Control = $DamageIndicator
@onready var debug_label: Label = $Debug
@onready var corner_version: Label = $VersionCorner

## The Escape menu, and its button that plays on.
var menu: PauseMenu
var play_button: Button
var loot_ui: LootUI
var end_screen: RaidEndScreen
var death_cause: DeathCause
## The raid HUD's widgets (0.8.4+ "Ammo Can" look, see HudStyle): health + stamina, ammo, hotbar, crosshair,
## raid timer, the [F] prompt, extract list/status.
var hotbar: HotbarHUD
var health_hud: HealthHUD
var ammo_hud: AmmoHUD
var crosshair: CrosshairHUD
var timer_hud: TimerHUD
var kill_feed: KillFeedHUD
var teammate_alert: TeammateAlertHUD
var prompt_hud: PromptHUD
var extract_hud: ExtractHUD
var map_hud: MapHUD
var world_labels: WorldLabelsHUD
var pings: PingHUD
var downed_hud: DownedHUD
var spectator: Spectator
## On-screen controls for touch screens (0.29.9; hidden until the screen is touched, always on phones).
var touch: TouchControls

var _indicator_time := 0.0
## Playing, as soon as we have the mouse (the raid just started, or Escape closed the inventory): no pause menu meanwhile.
## MouseGrab takes it: at once on desktop, in a browser sometimes only with the next key or click (then a hint says so).
var resume_pending := false
## The same from the start of the raid or the pause menu: offline the game stays paused until we have the mouse.
var _resume_from_menu := false
var _resume_hint: Label
var mouse_grab: MouseGrab
## PLAY/click-to-resume keeps asking for the mouse until this time (msec, 0.15.13): a browser refuses it for about a
## second after Escape let it go, so one quick click used to do nothing (owner: PLAY felt unresponsive).
var _capture_until := 0
var _capture_retry_at := 0
## Tips for new players (Tips).
var tips: RaidTips
## Recording (0.31.12): the HUD is hidden (hide-HUD key or the pause menu), and the free camera.
var hud_hidden := false
var free_cam: FreeCam
## A short note that fades (what a recording key just did), and the free camera's status line.
var _note: Label
var _note_until := 0
var _cam_status: Label
var _hit_from := Vector3.ZERO
var _max_delta_timer := 0.0
## F3 overlay (0.39.1): the slowest frame and the longest wait between server updates in the last second, so a
## tester can say whether a hitch was their machine (frame) or the connection / server (updates).
var _worst_frame := 0.0
var _shown_worst_frame := 0.0
var _last_update_msec := -1
var _worst_update_gap := 0
var _shown_update_gap := 0


func _ready() -> void:
	UISounds.hook_buttons(get_tree())
	if Network.main.spectating:   # (a raid we only watch: RaidCamera has the screen)
		visible = false
		set_process(false)
		set_process_input(false)
		set_process_unhandled_input(false)
		return
	var version := "v%s" % ProjectSettings.get_setting("application/config/version", "?")
	corner_version.text = version

	GameSettings.load_settings()
	menu = PauseMenu.new()
	play_button = menu.play_button
	add_child(menu)
	menu.resume_asked.connect(_capture_mouse)
	menu.leave_asked.connect(raid.leave)
	menu.hide_hud_asked.connect(func() -> void:
		toggle_hud()
		_capture_mouse())
	menu.free_cam_asked.connect(func() -> void:
		toggle_free_cam()
		_capture_mouse())
	_build_recording()

	hotbar = HotbarHUD.new(player)
	add_child(hotbar)
	health_hud = HealthHUD.new(player)
	add_child(health_hud)
	ammo_hud = AmmoHUD.new(player)
	add_child(ammo_hud)
	crosshair = CrosshairHUD.new()
	add_child(crosshair)
	timer_hud = TimerHUD.new(raid)
	add_child(timer_hud)
	kill_feed = KillFeedHUD.new()
	add_child(kill_feed)
	for at_edge: Control in [debug_label, corner_version, health_hud, ammo_hud, kill_feed]:
		SafeArea.fit(at_edge)
	prompt_hud = PromptHUD.new(player)
	add_child(prompt_hud)
	extract_hud = ExtractHUD.new(player, raid)
	add_child(extract_hud)
	downed_hud = DownedHUD.new(player)
	add_child(downed_hud)
	teammate_alert = TeammateAlertHUD.new()
	add_child(teammate_alert)
	tips = RaidTips.new(player, extract_hud)
	add_child(tips)
	damage_indicator.add_child(DamageArrowHUD.new())
	world_labels = WorldLabelsHUD.new()
	add_child(world_labels)
	pings = PingHUD.new(player, raid)
	add_child(pings)
	map_hud = MapHUD.new(player, raid)
	map_hud.pings = pings
	tips.map_hud = map_hud
	add_child(map_hud)
	move_child(teammate_alert, -1)   # (over the map)
	loot_ui = LootUI.new(player)
	tips.loot_ui = loot_ui
	add_child(loot_ui)
	spectator = Spectator.new()
	add_child(spectator)
	end_screen = RaidEndScreen.new(raid)
	add_child(end_screen)
	end_screen.spectate_pressed.connect(spectate)
	spectator.finished.connect(func() -> void: end_screen.show_result(player.kills))
	free_cam = FreeCam.new(player)
	add_child(free_cam)
	touch = TouchControls.new(player, self)
	add_child(touch)
	move_child(touch, loot_ui.get_index())   # (under the inventory and end screens)
	menu.touch_layout_asked.connect(touch.start_edit)
	move_child(menu, -1)   # (on top of everything)

	player.health.damaged.connect(_on_player_damaged)
	player.gun.hit_confirmed.connect(_on_hit_confirmed)
	player.knife.hit_confirmed.connect(_on_hit_confirmed)
	player.interactor.opened.connect(_on_container_opened)
	# The kill feed (0.18.9): our kills, and online every player death in the raid.
	player.killed.connect(func(what: String) -> void:
		kill_feed.add_kill("You", KillFeedHUD.display_name(what), true))
	Network.main.kill_feed.connect(func(killer: String, victim: String, mine: bool, ours: bool) -> void:
		kill_feed.add_kill(KillFeedHUD.display_name(killer, true) if killer != "" else "",
			KillFeedHUD.display_name(victim, true), mine, ours))
	death_cause = DeathCause.new(player)
	raid.ended.connect(_on_raid_ended)
	for panel: Node in [hotbar, health_hud, ammo_hud, timer_hud, tips]:
		panel.set_process(false)   # (_run_panels)
	mouse_grab = MouseGrab.new(wants_mouse)
	add_child(mouse_grab)
	if MouseGrab.can_take():   # (straight into the raid once the loading screen is gone, no PLAY to press)
		resume_pending = true
		_resume_from_menu = true


## Waiting for the mouse to play on. (PLAY and clicks outside the pause menu ask for it themselves: _capture_mouse.)
func wants_mouse() -> bool:
	return resume_pending and _capture_until == 0 and get_parent().get_node_or_null("LoadingCover") == null


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_ESCAPE:
		# Escape: out of the inventory back to playing; otherwise (and again while the hint shows) the pause menu.
		if loot_ui.visible:
			# Don't ask for the mouse here (0.15.2): a browser that grabbed it right after an Escape could let go
			# again (Escape still down or repeating), dropping you in the pause menu. Wait for the click instead.
			loot_ui.close(false)
			resume_pending = true
			get_viewport().set_input_as_handled()
		elif menu.visible:
			# Escape in the pause menu closes it (0.17.5, owner: it did nothing, only a click got you out).
			# LEAVE RAID's question goes back to the menu first.
			if menu.leave_confirm.visible:
				menu.cancel_leave()
			elif OS.has_feature("web"):
				# A browser never gives the mouse back on an Escape press, only on another key or a click: hide the menu
				# and say so (still paused offline until then).
				resume_pending = true
				_resume_from_menu = true
			else:
				_capture_mouse()
			get_viewport().set_input_as_handled()
		elif resume_pending:
			resume_pending = false
			get_viewport().set_input_as_handled()
		return
	# Handled here (before the GUI) so Tab doesn't move button focus around.
	if event.is_action_pressed("inventory"):
		if loot_ui.visible:
			loot_ui.close()
		elif TouchInput.playing() and not player.out_of_fight() and not player.camera_away:
			loot_ui.open_for(null)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("interact") and loot_ui.visible:
		loot_ui.close()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("map") and not loot_ui.visible and not end_screen.visible:
		map_hud.toggle()
	elif event.is_action_pressed("extracts"):
		extract_hud.toggle_list()
	elif event.is_action_pressed("ping") and TouchInput.playing() and not loot_ui.visible and not end_screen.visible \
			and not player.controls_locked() and not player.camera_away:
		if PingHUD.available():
			pings.press()
		else:
			show_note("Pings are for teammates in an online raid")
	elif event.is_action_pressed("hide_hud"):
		toggle_hud()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("free_cam") and not loot_ui.visible and not end_screen.visible:
		toggle_free_cam()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("cam_time") and free_cam.active and FreeCam.time_allowed():
		free_cam.cycle_time()
		show_note(["Normal speed", "Slow motion", "Time stopped"][free_cam.time_mode])
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	# (the Escape menu takes the clicks on it; the rest resume)
	if (menu.visible or resume_pending) and Keybinds.is_click(event):
		_capture_mouse()
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_F3:
			debug_label.visible = not debug_label.visible
		elif event.physical_keycode == KEY_F4 and OS.has_feature("web"):
			JavaScriptBridge.eval("window.bloxovRaw && (window.bloxovRaw.want = !window.bloxovRaw.want)", true)


## The plates that only show numbers are brought up to date PANEL_RATE times a second, not every frame: at 200 FPS redrawing them
## each time cost more than the map's drawing. What follows the view (crosshair, pings, name labels) still moves every frame.
const PANEL_RATE := 60.0
static var panels_rest := true   # (off: to measure without it)
var _panels_owed := 0.0


func _run_panels(delta: float) -> void:
	_panels_owed += delta
	if panels_rest and _panels_owed < 1.0 / PANEL_RATE - 0.001:
		return
	for panel: Node in [hotbar, health_hud, ammo_hud, timer_hud, tips]:
		if panel.can_process():
			panel._process(_panels_owed)
	_panels_owed = 0.0


func _process(delta: float) -> void:
	# Playing: the mouse is captured, or with touch controls, the pause button wasn't pressed.
	var captured := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or (TouchInput.active and not TouchInput.paused)
	if _capture_until != 0:
		_retry_capture(captured)
	var other_screen_open := loot_ui.visible or end_screen.visible
	if captured or other_screen_open or player.controls_locked():
		resume_pending = false
	if _resume_hint == null:
		_resume_hint = Label.new()
		_resume_hint.text = "Click or press any key to play"
		_resume_hint.add_theme_font_size_override("font_size", 22)
		_resume_hint.add_theme_color_override("font_outline_color", Color.BLACK)
		_resume_hint.add_theme_constant_override("outline_size", 6)
		_resume_hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
		_resume_hint.grow_horizontal = Control.GROW_DIRECTION_BOTH
		_resume_hint.grow_vertical = Control.GROW_DIRECTION_BOTH
		_resume_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_resume_hint)
	_resume_hint.visible = resume_pending and mouse_grab.hint_due
	TouchInput.screen_free = captured and not other_screen_open and not player.controls_locked() and not touch.editing
	menu.visible = not captured and not other_screen_open and not player.controls_locked() and not resume_pending and not touch.editing
	if menu.visible:
		menu.refresh(timer_hud.text(), timer_hud.seconds_left() <= 60, Network.main.in_online_raid())
	if not resume_pending:
		_resume_from_menu = false
	get_tree().paused = ((menu.visible or _resume_from_menu or touch.editing) and not Network.main.in_online_raid()) \
		or free_cam.frozen()
	# Aiming down sights uses the gun's own sight instead of the crosshair (the hit marker still shows).
	crosshair.show_crosshair = captured and not player.out_of_fight() and not player.gun.is_aiming()
	crosshair.gun = player.gun
	crosshair.reticle = player.gun.reticle() if captured and not player.out_of_fight() else ""
	var hp := player.health.current

	# The inventory screen gets the whole view: only the raid timer stays (owner, 0.8.2).
	# The end-of-raid screen hides all of it (the raid is over, 0.8.10).
	for element: CanvasItem in [health_hud, ammo_hud, hotbar, crosshair, prompt_hud, extract_hud, world_labels, pings, downed_hud, tips]:
		element.visible = not loot_ui.visible and not end_screen.visible and not spectator.visible and not free_cam.active
	tips.visible = tips.visible and not touch.editing and Tips.on()   # (off in the pause menu: gone while still paused)
	teammate_alert.visible = not end_screen.visible and not free_cam.active
	# (under a tip, or the SPECTATING plate and its buttons, not on top of them)
	teammate_alert.top = maxf(TeammateAlertHUD.TOP, maxf(tips.card_bottom(), spectator.plate_bottom()) + 10.0)
	_scale_for_phone()
	# Spectating a teammate: their name tag and pings stay.
	world_labels.visible = world_labels.visible or spectator.visible
	pings.visible = pings.visible or spectator.visible
	timer_hud.visible = not end_screen.visible
	timer_hud.set_aside(loot_ui.visible)
	_update_recording()
	if map_hud.visible and (loot_ui.visible or end_screen.visible or spectator.visible):
		map_hud.visible = false

	if not get_tree().paused:
		# Red flash when hit; a faint red edge stays while health is low.
		# Downed: a heavier red edge.
		var low_health_alpha := 0.18 if hp <= 30 and not player.controls_locked() else 0.0
		if player.downed:
			low_health_alpha = 0.32
		vignette.color.a = maxf(vignette.color.a - delta * 1.5, low_health_alpha)
		_indicator_time -= delta
	damage_indicator.modulate.a = clampf(_indicator_time, 0.0, 1.0)
	if _indicator_time > 0.0 and player != null:
		_point_indicator()

	_run_panels(delta)
	_update_debug(delta)


## Big buttons (touch-friendly). The confirm's LEAVE is red and never has focus, so a stray Enter/Space can't press it.
## Graphics: LOW / MEDIUM / HIGH as three big buttons under mouse sens. (Look update 0.19; buttons, not a drop-down,
## so it's easy on a touch screen).
## The sound mix (0.20.7): MIX next to Volume opens a slider each for effects, voices, ambience and menus (hidden
## until asked for, so the menu stays short on phones).
## Hide HUD / free camera (0.31.12).
func toggle_hud() -> void:
	hud_hidden = not hud_hidden
	if hud_hidden:
		show_note("HUD hidden: %s brings it back" % ("the pause menu" if TouchInput.active else Keybinds.name_of("hide_hud")))
	else:
		_note_until = 0


func toggle_free_cam() -> void:
	if free_cam.active:
		free_cam.stop()
	elif not FreeCam.allowed():
		show_note("The free camera is offline (PvE) only")
	elif TouchInput.playing() or menu.visible:
		if free_cam.start():
			if TouchInput.active:
				show_note("Free camera: stick to fly, drag to look, UP / DOWN, SLOW, CAM to come back", 5.0)
			else:
				show_note("Free camera: %s to fly, %s / %s up and down, %s faster, wheel = speed, %s zoom, %s slow-mo, %s back" % [
					"/".join([Keybinds.cap("move_forward"), Keybinds.cap("move_left"), Keybinds.cap("move_back"), Keybinds.cap("move_right")]),
					Keybinds.cap("jump"), Keybinds.cap("crouch"), Keybinds.cap("sprint"), Keybinds.cap("aim"),
					Keybinds.cap("cam_time"), Keybinds.cap("free_cam")], 6.0)


## A line in the middle of the screen that fades after `seconds` (hidden with the rest of the HUD, after a moment).
func show_note(text: String, seconds := 2.5) -> void:
	_note.text = text
	_note_until = Time.get_ticks_msec() + int(seconds * 1000.0)


func _update_recording() -> void:
	var clean := hud_hidden or free_cam.active
	var hide := hud_hidden
	# (0.41.24, owner) Looking through a scope, only the scope (and where you're being shot from, and touch buttons).
	# (0.43.17, playtest) ...and your damage numbers, if they're on: long shots are where you want them.
	var scoped := crosshair.reticle == "scope"
	# Hidden: nothing of ours on screen but the first-person view (the menus and inventory still open when asked for).
	for element: CanvasItem in [health_hud, ammo_hud, hotbar, crosshair, prompt_hud, extract_hud, world_labels, pings,
			downed_hud, tips, timer_hud, kill_feed, corner_version]:
		if hide or (scoped and element != crosshair and element != world_labels):
			element.visible = false
	world_labels.damage_only = scoped
	# (nothing else turns these back on)
	kill_feed.visible = not hide and not scoped
	corner_version.visible = not hide and not scoped
	teammate_alert.visible = teammate_alert.visible and not scoped
	damage_indicator.visible = not clean
	if clean:
		timer_hud.visible = timer_hud.visible and not free_cam.active
	# Spectating with the HUD hidden: the plate goes too (a key brings it back; touch keeps it, it has the button).
	spectator.modulate.a = 0.0 if hide and not TouchInput.active else 1.0
	# (real time: slow motion doesn't hold it up)
	var left := (_note_until - Time.get_ticks_msec()) / 1000.0
	_note.visible = left > 0.0 and not menu.visible and not loot_ui.visible
	_note.modulate.a = clampf(left / 0.6, 0.0, 1.0)
	_cam_status.visible = free_cam.active and not hide and not menu.visible
	if _cam_status.visible:
		var parts := ["FREE CAMERA", "%s m/s" % str(free_cam.speed())]
		if free_cam.time_mode == FreeCam.TimeMode.SLOW:
			parts.append("SLOW MOTION")
		elif free_cam.time_mode == FreeCam.TimeMode.FROZEN:
			parts.append("TIME STOPPED")
		_cam_status.text = "  ·  ".join(parts)
	if menu.visible:
		menu.hide_button.text = "SHOW HUD" if hud_hidden else "HIDE HUD"
		menu.cam_button.text = "CAMERA BACK" if free_cam.active else "FREE CAMERA"
		menu.cam_button.visible = FreeCam.allowed() and (free_cam.active or not player.controls_locked())


## The note and status lines of the recording tools.
func _build_recording() -> void:
	_note = Label.new()
	_note.name = "RecordingNote"
	_cam_status = Label.new()
	_cam_status.name = "FreeCamStatus"
	for label: Label in [_note, _cam_status]:
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.visible = false
		HudStyle.style_label(label, 20)
		label.add_theme_color_override("font_outline_color", Color.BLACK)
		label.add_theme_constant_override("outline_size", 6)
		add_child(label)
	_note.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_note.offset_left = -360
	_note.offset_right = 360
	_note.offset_top = 120
	_note.offset_bottom = 180
	_cam_status.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_cam_status.offset_left = -300
	_cam_status.offset_right = 300
	_cam_status.offset_top = -44
	_cam_status.offset_bottom = -16
	HudStyle.style_label(_cam_status, 18, HudStyle.INK_DIM)


## The practice raid (Training): the pause menu leaves it without losing anything, and it starts on one click instead
## of in the pause menu.
func start_training() -> void:
	menu.set_training()
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and not TouchInput.active:
		resume_pending = true


## Small phone screens shrink the whole HUD (it's laid out for a 720-high screen): the hotbar, health and ammo grow
## back by the touch buttons' amount (TouchControls.size_boost, 1 on computers), each from its own corner.
func _scale_for_phone() -> void:
	var boost := TouchControls.size_boost()
	for element: Control in [hotbar, health_hud, ammo_hud]:
		if not is_equal_approx(element.scale.x, boost):
			element.scale = Vector2(boost, boost)
		var corner := Vector2(element.size.x * 0.5, element.size.y)
		if element == health_hud:
			corner.x = 0.0
		elif element == ammo_hud:
			corner.x = element.size.x
		element.pivot_offset = corner


func _capture_mouse() -> void:
	if TouchInput.active:
		# Touch: no mouse to take, just play on.
		if not touch.editing:
			TouchInput.paused = false
			resume_pending = false
		return
	if not player.controls_locked():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		_capture_until = Time.get_ticks_msec() + 2000
		_capture_retry_at = Time.get_ticks_msec() + 150


## Asks again (a few times a second) while a click to resume is still fresh and the browser hasn't given the mouse.
func _retry_capture(captured: bool) -> void:
	var now := Time.get_ticks_msec()
	if captured or now > _capture_until or player.controls_locked() or loot_ui.visible or end_screen.visible:
		_capture_until = 0
	elif now >= _capture_retry_at:
		_capture_retry_at = now + 150
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## Kills get no special marker on purpose (like Tarkov): you see the body drop, or hear the kill sound.
func _on_hit_confirmed(_killed: bool, headshot: bool) -> void:
	crosshair.flash_hit(headshot)


## Online, containers are shared: the raid asks the server first (NetRaid opens the screen when it says yes).
func _on_container_opened(container: LootContainer) -> void:
	if container is GroundItem:   # (a dropped item: your inventory, with everything on the ground near you listed)
		loot_ui.open_for(null)
		return
	var job := Quests.current_inside_job(Quests.raid_map) if Quests.raid_map >= 0 else ""
	var had := job != "" and Quests.this_raid(job) > 0
	Quests.searched(container)   # (visit quests, 0.31.15; online the server notes it too, and its count is the one)
	if job != "" and not had and Quests.this_raid(job) > 0:
		show_note("INSIDE JOB DONE: %s. Now get out alive." % String(Quests.LIST[job]["name"]).to_upper(), 5.0)
	var net_raid := get_node_or_null("../NetRaid") as NetRaid
	if (Network.main.in_online_raid() or Network.main.rejoining()) and net_raid != null:
		net_raid.request_open(container)
	else:
		loot_ui.open_for(container)


func _on_player_damaged(_amount: int, source_position: Vector3) -> void:
	vignette.color.a = 0.45
	if Vector2(source_position.x - player.global_position.x, source_position.z - player.global_position.z).length() < 0.1:
		return   # from right here (a fall): no direction to show
	_hit_from = source_position
	_point_indicator()
	_indicator_time = 1.2


## Points the arrow toward whoever hit us (0 = straight ahead). Every frame while it shows, so it stays right while
## you turn (0.12.31, owner: it felt off when turning fast; it used to keep the angle from the moment of the hit).
func _point_indicator() -> void:
	var local := player.global_basis.inverse() * (_hit_from - player.global_position)
	damage_indicator.rotation = atan2(local.x, -local.z)


## Dead: watch a teammate instead of the end screen (it comes back when they're out).
func spectate(peer: int) -> void:
	if spectator.start(peer):
		end_screen.visible = false


func _on_raid_ended(_result: String) -> void:
	loot_ui.close()
	if touch.editing:
		touch.stop_edit()   # (the button editor would stay up over the end screen and take its taps)
	end_screen.death_text = death_cause.text()
	end_screen.show_result(player.kills)


func _update_debug(delta: float) -> void:
	if not debug_label.visible:
		return
	var raw := "n/a (not web)"
	if OS.has_feature("web"):
		var want = JavaScriptBridge.eval("window.bloxovRaw ? window.bloxovRaw.want : null", true)
		var active = JavaScriptBridge.eval("window.bloxovRaw ? window.bloxovRaw.active : null", true)
		raw = "wanted=%s active=%s (F4 toggles, then Esc + click)" % [want, active]
	_worst_frame = maxf(_worst_frame, delta * 1000.0)
	var online := ""
	if Network.main.in_online_raid():
		var at := Network.main.states_msec
		if at != _last_update_msec:
			if _last_update_msec >= 0:
				_worst_update_gap = maxi(_worst_update_gap, at - _last_update_msec)
			_last_update_msec = at
		online = "\nServer updates: longest gap %d ms (last 1s; ~50 is normal)\nPing: %d ms, the server's own work takes %d ms at a time" % [
			_shown_update_gap, Network.main.ping_ms, Network.main.server_frame_ms]
	debug_label.text = "FPS: %d (slowest frame %d ms, last 1s)\nDraw calls: %d\nRaw mouse: %s\nBiggest mouse move (last 1s): %d px\nSpikes dropped: %d\nRecent X moves: %s\nEnemies: %d%s" % [
		Engine.get_frames_per_second(), roundi(_shown_worst_frame),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		raw, roundi(player.debug_max_delta),
		player.debug_spikes_dropped, str(player.debug_recent_dx),
		get_tree().get_nodes_in_group("enemies").size(), online]
	_max_delta_timer += delta
	if _max_delta_timer >= 1.0:
		_max_delta_timer = 0.0
		player.debug_max_delta = 0.0
		_shown_worst_frame = _worst_frame
		_worst_frame = 0.0
		_shown_update_gap = _worst_update_gap
		_worst_update_gap = 0
