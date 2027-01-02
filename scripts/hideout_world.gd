class_name HideoutWorld
extends Node3D
## The walkable hideout (0.21.0): where the game starts and where you come back to after a raid. A cave the PMCs
## dug tunnels off (art_source/scripts/make_hideout.py builds it): walk up to a trader's counter, the stash, the
## wardrobe or the war table and press the use key, F (or tap USE) to open the hideout menu there. Tab or the MENU button opens
## the menu (today's hideout screen: stash, loadout, traders, START RAID, online party) from anywhere.
## The shooting range (0.21.1): at its bench, pick your own loadout or borrow any gun Ponta (the guns trader) sells you, and
## shoot the targets at 10, 25, 50 and 100 m. Ammo is free; nothing you do there is saved.
## Touch screens walk round with a stick and look by dragging (HideoutTouch, 0.29.10; phones opened straight on the
## menu before that).
## A new player's first visit walks them round it (Tutorial, 0.24.0).
## Playtest switch (0.35.29): the raid's free camera works here too when FreeCam.playtest_anywhere is on (it is off).

## A shot hit one of the range's targets.
signal target_hit

const LEVEL := preload("res://scenes/hideout/hideout_level.tscn")
const MENU := preload("res://scenes/hideout.tscn")
const PLAYER := preload("res://scenes/player.tscn")
const DUMMY := preload("res://scenes/target_dummy.tscn")
const FLOOR_GAP := 1.5     # (0.25.37) how far over or under you a station can be and still be on your floor
## What each station is called on the USE prompt (traders take their names from Traders.LIST).
const MENU_IN := 16.0        # how quickly the menu comes up (about a fifth of a second) and goes
const MENU_OUT := 22.0
const MENU_SLIDE := 36.0     # pixels it slides up
const STATION_NAMES := {"stash": "Stash", "wardrobe": "Wardrobe", "workbench": "Workbench", "war_table": "War table",
	"quests": "Quests", "stats": "Stats", "range": "Shooting range", "darts": "Darts", "radio": "Radio",
	"lights": "Lights", "jukebox": "Jukebox", "sink": "Sink", "bag": "Punching bag", "garage": "The truck"}
## Stations with nothing of their own yet: what the menu says when you use them.
const STATION_NOTES := {"war_table": "Pick your loadout, then START RAID (or go online and queue with your party)."}

var walker: HideoutWalker
## The expedition truck in the garage (0.38.1).
var garage: HideoutGarage
## Hideout visits (0.39.0): PvP party mates walking round with you.
var visits: HideoutVisits
## The free camera, flying off the walker (only while the FreeCam.playtest_anywhere switch is on).
var free_cam: FreeCam
var _cam_label: Label
## Today's hideout screen, kept the whole time (hidden while you walk round).
var menu: Control
var _menu_layer: CanvasLayer
var _menu_shade: ColorRect
var _menu_up := true
var _menu_shown := 1.0       # 0 = gone, 1 = all there (moves between them: _move_menu)
var _hud: CanvasLayer
var _prompt: UsePrompt
var _up_prompt: UsePrompt   # (how to get up, while USE is talking to someone)
var _use_button: Button
var _menu_button: MenuHint
var _test_button: Button   # (HELP TEST THE APP: AppTest)
var _test_card: AppTest
var _crosshair: Control
var _click_hint: Label
## Touch controls for walking round, and the range's (the raid's controls, for the shooter).
var touch: HideoutTouch
var _range_touch: TouchControls
## The station in reach (its Marker3D) or null; with none, the seat in reach (or null).
var station: Node3D
var seat: Node3D
## The level's little-life node (the washroom sink's tap, 0.34.12).
var _life: Node3D
## The radio, the seats, darts and the bunks' lights (0.21.7).
var toys: HideoutToys
## At the range: you, with a gun (null while walking round), the gun picker, and the range's HUD.
var shooter: Player
var _picker: CanvasLayer
var _range_hud: CanvasLayer
## The range's borrowable guns: [button, item id, Ponta level needed].
var _range_guns: Array = []
## The range's labels that name keys: [label or button, text with the key's name to fill in, action].
var _range_keys: Array = []
var _ammo_hud: AmmoHUD
var _crosshair_hud: CrosshairHUD
var _last_hit: Label
var _range_info: Label
var _hit_damage := 0
var _hit_distance := 0.0
var _hit_head := false
## The new player's walk round (null when it isn't running).
var tutorial: Tutorial
## Tips for new players, on foot and in the menus (Tips).
var tips: HideoutTips
var war: HideoutWar
var crew: HideoutCrew
var cat: HideoutCat
## The one of the crew you could talk to (or {}), and what's being said.
var person := {}
var talk_box: TalkBox
var _greeted := ""          # the trader counter you're at: one hello each time you come up
var _hello := []            # what they said ([name, line]; [] not yet)
var _speaker := ""          # whose words are in the talk box (a crew id)
## The cat when it's close enough to pet (USE pets it).
var cat_near := false
var trophies: HideoutTrophies
var decor: HideoutDecor
## Your corner when you're by it (USE decorates it), and the picker while it's open.
var decor_near := false
## Looking at the trophy case up close (USE changes its look, 0.41.47).
var trophies_near := false
var decor_picker: DecorPicker
var _decor_layer: CanvasLayer
## (0.41.25) The browser hadn't yet said this is the only tab playing when we walked in: the menu shows its Loading
## notice until it does, then you're walking round.
var _walk_when_owner := false
## Takes the mouse while you walk round. In a browser that hasn't given it yet, moving the mouse this far (pixels) brings
## up the "press any key" line.
var mouse_grab: MouseGrab
## Escape: resume, options, main menu, quit.
var game_menu: GameMenu
var _was_locked := false
const HINT_MOVE := 250.0


func _ready() -> void:
	get_tree().paused = false
	if _in_pieces():
		for what: Callable in [set_process, set_process_input, set_process_unhandled_input]:
			what.call(false)   # (they expect everything below to be there)
		LoadingScreen.building = true
		get_viewport().disable_3d = true   # (not drawn until it is whole: nobody sees it behind the curtain)
	LoadingScreen.curtain(self)   # (0.30.8: over the first frames, until it's drawing smoothly)
	Music.play(&"hideout")
	add_child(StartupTimes.new())   # (0.40.11: the raid's progress in the corner while it gets ready)
	add_child(StartReport.new(self))   # (F3: what this browser made of the start)
	add_child(preload("res://scripts/tree_prebuild.gd").new())   # (the raid's trees, a bit each frame; 0.29.8)
	var level: Node3D = LEVEL.instantiate()
	level.name = "Level"
	add_child(level)
	_life = level.get_node_or_null("Life")
	var env := Look.hideout_environment()
	var world_env := WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)
	walker = HideoutWalker.new()
	walker.name = "Walker"
	add_child(walker)
	walker.global_position = (level.get_node("Spawn") as Node3D).global_position + Vector3.UP * 0.05
	walker.locked = true   # (until close_menu says you're walking)
	free_cam = FreeCam.new(walker)
	add_child(free_cam)
	Ambience.start_bunker(self)   # (0.30.2: the bunker's steady room tone)
	await _breathe()
	toys = HideoutToys.new()
	toys.name = "Toys"
	add_child(toys)
	toys.setup(level, walker, env)
	war = HideoutWar.new()
	war.name = "War"
	add_child(war)
	war.setup(level, walker, toys)   # (the war upstairs: a shell now and then, dust off the roof)
	await _breathe()
	crew = HideoutCrew.new()
	crew.name = "Crew"
	add_child(crew)
	crew.setup(level, walker)        # (the crew living here: asleep, cooking, playing cards, fixing, a coffee)
	await _breathe()
	cat = HideoutCat.new()
	cat.name = "Cat"
	cat.look = HostView.pet()
	add_child(cat)
	cat.setup(level, walker)         # (the hideout's cat: wanders, naps by the stove, you can pet it)
	await _breathe()
	_build_hud()
	await _breathe()
	_build_range(level)
	await _breathe()
	game_menu = GameMenu.new()
	add_child(game_menu)
	game_menu.resumed.connect(close_game_menu)
	game_menu.title_asked.connect(_to_title)
	game_menu.quit_asked.connect(_quit)
	game_menu.replay_asked.connect(func() -> void:
		close_game_menu()
		start_tutorial())
	mouse_grab = MouseGrab.new(wants_mouse)
	add_child(mouse_grab)
	_build_boards(level)
	await _breathe()
	trophies = HideoutTrophies.new()
	trophies.name = "Trophies"
	add_child(trophies)
	trophies.setup(level)            # (the trophy case at the armory's end: fills up as you play)
	decor = HideoutDecor.new()
	decor.name = "Decor"
	add_child(decor)
	decor.setup(level, walker)       # (your corner: your bunk, decorated how you like)
	await _breathe()
	garage = HideoutGarage.new()
	garage.name = "Garage"
	add_child(garage)
	garage.setup(level)              # (0.38.1: the expedition truck, showing the parts you've built)
	visits = HideoutVisits.new()
	visits.name = "Visits"
	add_child(visits)
	visits.setup(walker, self, _hud)  # (0.39.0: PvP party mates walking round the leader's hideout with you)
	await _breathe()
	_menu_layer = CanvasLayer.new()
	_menu_layer.layer = 5
	add_child(_menu_layer)
	_menu_shade = ColorRect.new()
	_menu_shade.color = Color(0.1, 0.11, 0.1)   # (the menu's own background, so the slide leaves no gap under it)
	_menu_shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_menu_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_menu_layer.add_child(_menu_shade)
	menu = MENU.instantiate()
	_menu_layer.add_child(menu)
	SafeArea.fit(menu)
	menu.add_back_button("< HIDEOUT", "Back to walking round the hideout (%s)" % menu_key(), close_menu)
	await _breathe()
	# Online (back from a raid with your party): start on the menu.
	if Network.main.is_client():
		open_menu()
	else:
		_walk_when_owner = TabLock.state() != "owner"
		close_menu()
		_menu_shown = 1.0 if _menu_up else 0.0   # (you start walking: no menu fading away first)
		_place_menu()
	menu.replay_tutorial.connect(start_tutorial)
	menu.rejoin_asked.connect(open_menu)   # (0.40.63: the game closed in a raid)
	tips = HideoutTips.new(self)
	add_child(tips)
	start_tutorial()
	_first_pick()
	_tell_gift()
	_title_sign_in()
	if LoadingScreen.building:
		LoadingScreen.building = false
		get_viewport().disable_3d = false
		for what: Callable in [set_process, set_process_input, set_process_unhandled_input]:
			what.call(true)


## In a browser the page stands still while the hideout is made, so there it's made a piece a frame, behind the curtain
## (owner, 2027-01-02: "my page went unresponsive"). Not when you come back with a party: others may be talking to it already.
static func _in_pieces() -> bool:
	return OS.has_feature("web") and not Network.main.is_client()


func _breathe() -> void:
	if LoadingScreen.building:
		await get_tree().process_frame


## A new player picks VEGA or VOSS (owner, 2026-11-20): the CHARACTERS screen opens once the walk round is done.
func _first_pick() -> void:
	if Profile.characters.get("picked", true):
		return
	if tutorial != null and not tutorial.is_queued_for_deletion():
		if not tutorial.tree_exited.is_connected(_first_pick):
			tutorial.tree_exited.connect(_first_pick, CONNECT_ONE_SHOT)
		return
	if not is_inside_tree():
		return
	open_menu()
	menu.open_characters()


## The starter kit gift card (Profile.gift_waiting), after a new player's walk round.
func _tell_gift() -> void:
	if not Profile.gift_waiting or not is_inside_tree():
		return
	if tutorial != null and not tutorial.is_queued_for_deletion():
		if not tutorial.tree_exited.is_connected(_tell_gift):
			tutorial.tree_exited.connect(_tell_gift, CONNECT_ONE_SHOT)
		return
	if Profile.mode != Profile.SOLO:
		return
	open_menu()
	menu.show_gift()


## PLAY PvP on the main screen: open the menu on it (after a new player's walk round).
func _title_sign_in() -> void:
	if TitleScreen.account_wish == "" or not is_inside_tree():
		return
	if tutorial != null and not tutorial.is_queued_for_deletion():
		if not tutorial.tree_exited.is_connected(_title_sign_in):
			tutorial.tree_exited.connect(_title_sign_in, CONNECT_ONE_SHOT)
		return
	var how := TitleScreen.account_wish
	TitleScreen.account_wish = ""
	open_menu()
	menu.sign_in_from_title(how)


## The new player's walk round, if it's due (REPLAY TUTORIAL in OPTIONS starts it again here, back to walking).
func start_tutorial() -> void:
	if not Tutorial.wants_hideout() or (tutorial != null and not tutorial.is_queued_for_deletion()):
		return
	tutorial = Tutorial.new(self)
	tutorial.name = "Tutorial"
	add_child(tutorial)
	if menu_open():
		close_menu()


func _build_hud() -> void:
	_hud = CanvasLayer.new()
	_hud.layer = 2
	add_child(_hud)
	_crosshair = ColorRect.new()
	(_crosshair as ColorRect).color = Color(1, 1, 1, 0.7)
	_crosshair.size = Vector2(4, 4)
	_crosshair.set_anchors_preset(Control.PRESET_CENTER)
	_crosshair.position = Vector2(-2, -2)
	_crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.add_child(_crosshair)
	var labels := WorldLabelsHUD.new()   # (0.39.0: party mates' name tags)
	labels.name = "WorldLabels"
	_hud.add_child(labels)
	_prompt = UsePrompt.new()
	_hud.add_child(_prompt)
	_up_prompt = UsePrompt.new()
	_up_prompt.name = "UpPrompt"
	_up_prompt.position.y += UsePrompt.HEIGHT + 12.0
	_hud.add_child(_up_prompt)
	_click_hint = Label.new()
	_click_hint.text = "Click or press any key"   # (browser only, and only if nothing was pressed yet: MouseGrab)
	_click_hint.set_anchors_preset(Control.PRESET_CENTER)
	_click_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_click_hint.position = Vector2(-200, 30)
	_click_hint.size = Vector2(400, 30)
	HudStyle.style_label(_click_hint, 20)
	_click_hint.visible = false
	_hud.add_child(_click_hint)
	talk_box = TalkBox.new()
	_hud.add_child(talk_box)
	touch = HideoutTouch.new(walker)
	touch.toys = toys
	_hud.add_child(touch)
	# MENU always (a key hint, or a button on touch); a USE button on touch only, when something is in reach.
	_menu_button = MenuHint.new()
	_menu_button.show_key(menu_key(), TouchInput.active)
	_menu_button.pressed.connect(open_menu)
	_hud.add_child(_menu_button)
	var badge := OnlineBadge.new(true)   # (online or offline, in the other corner)
	badge.position = Vector2(18, 14)
	_hud.add_child(badge)
	SafeArea.fit(badge)
	_use_button = Button.new()
	_use_button.name = "UseButton"
	_use_button.text = "USE"
	_use_button.focus_mode = Control.FOCUS_NONE
	_use_button.custom_minimum_size = Vector2(170, 72)
	_use_button.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_use_button.position = Vector2(-194, -96)
	SafeArea.fit(_use_button)
	LootUI.style_button(_use_button, 30, HudStyle.HAZARD)
	_use_button.pressed.connect(use_station)
	_hud.add_child(_use_button)
	_test_button = AppTest.make_button(func() -> void: _test_card = AppTest.open(self))
	_test_button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_test_button.position = Vector2(-182, 80)
	_test_button.visible = false
	SafeArea.fit(_test_button)
	_hud.add_child(_test_button)
	touch.blockers = [_menu_button, _use_button, _test_button]
	_cam_label = Label.new()
	_cam_label.name = "FreeCamStatus"
	_cam_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_cam_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cam_label.position = Vector2(-400, 16)
	_cam_label.size = Vector2(800, 30)
	_cam_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cam_label.visible = false
	HudStyle.style_label(_cam_label, 20)
	_hud.add_child(_cam_label)


func _process(delta: float) -> void:
	_move_menu(delta)
	if _walk_when_owner and TabLock.state() == "owner":
		_walk_when_owner = false
		close_menu()
	# Another tab already plays: the menu shows the notice (TabLock) over everything.
	if TabLock.state() != "owner" and not menu_open():
		leave_range()
		open_menu()
	# The mouse is only grabbed while you walk round (or shoot at the range): never with the menu up (0.21.10, owner:
	# on a first load the menu could show before the tab check let it close, with you still free to walk, so a click
	# on the stash grabbed the mouse).
	if menu_open() or game_menu.visible:
		walker.locked = true
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var asking := is_instance_valid(_test_card)
	touch.walking = not menu_open() and not game_menu.visible and not in_range() and not decorating() and not asking
	_test_button.visible = AppTest.button_on() and not asking and not is_instance_valid(tutorial) and not free_cam.active
	if decorating():
		walker.locked = true
		_prompt.visible = false
		_use_button.visible = false
		_click_hint.visible = false
		return
	TouchInput.screen_free = in_range() and not _picker.visible and not menu_open()
	if in_range():
		_top_up_ammo()
		_hud.visible = false
		return
	_cam_label.visible = free_cam.active
	if free_cam.active:   # (flying about: nothing to use, nothing in reach)
		station = null
		seat = null
		cat_near = false
		decor_near = false
		trophies_near = false
		person = {}
		talk_box.hush()
		_prompt.visible = false
		_use_button.visible = false
		_crosshair.visible = false
		_cam_label.text = "FREE CAMERA   %s m/s%s   %s / %s fly, %s / %s up / down, wheel = speed, %s slow-mo, %s back" % [
			str(free_cam.speed()), "   SLOW MOTION" if free_cam.time_mode == FreeCam.TimeMode.SLOW else "",
			Keybinds.cap("move_forward"), Keybinds.cap("move_back"), Keybinds.cap("jump"), Keybinds.cap("crouch"),
			Keybinds.cap("cam_time"), Keybinds.cap("free_cam")]
		return
	_crosshair.visible = true
	var free := not menu_open() and not game_menu.visible and not toys.busy()
	_pick(free)
	_greet()
	_use_button.visible = TouchInput.active and (station != null or seat != null or cat_near or decor_near or trophies_near or not person.is_empty() or toys.busy())
	_use_button.text = "TALK" if not person.is_empty() else "GET UP" if toys.seat != null else "STOP" if toys.darts else "USE"
	_menu_button.show_key(menu_key(), TouchInput.active)
	var words := ""
	var key := "" if TouchInput.active else use_key()
	if station != null:
		words = station_label(station.name)
	elif not person.is_empty():
		words = "Talk to " + CrewTalk.name_of(person["id"])
	elif cat_near:
		words = "Pet the " + PetLooks.animal(cat.look)
	elif decor_near:
		words = "Decorate your corner"
	elif seat != null:
		words = "Sit down"
	elif toys.seat != null and not menu_open():
		words = "Get up"
	elif free and trophies != null:   # (looking at a trophy: how it's earned, no key)
		words = trophies.looked_at(walker.camera.global_position, -walker.camera.global_basis.z)
		if trophies_near:
			words += ("\n" if words != "" else "") + "Change the look"
		else:
			key = ""
	_prompt.say(words, key)
	# Sitting and looking at someone: USE talks to them, so the way up is said under it (jump; touch has its own button).
	_up_prompt.say("Get up" if toys.seat != null and not person.is_empty() and not TouchInput.active else "", Keybinds.cap("jump"))
	_click_hint.visible = mouse_grab.hint_due and mouse_grab.moved > HINT_MOVE


## Walking round, sitting, flying the free camera or shooting at the range: the mouse looks round, so the game should have
## it (MouseGrab takes it). Any menu, picker or card on screen has the pointer instead.
func wants_mouse() -> bool:
	if menu_open() or game_menu.visible or decorating() or is_instance_valid(_test_card) or TabLock.state() != "owner" \
			or get_node_or_null("Curtain") != null:
		return false
	if in_range():
		return not _picker.visible
	return free_cam.active or not walker.locked


func _input(event: InputEvent) -> void:
	# At the range the keys are the range's: E (or Esc) brings up the guns, Tab leaves. The player never sees them.
	if not in_range() or _picker.visible:
		return
	if event.is_action_pressed("inventory"):
		leave_range()
	elif event.is_action_pressed("interact") or event.is_action_pressed("ui_cancel"):
		_show_picker()
	else:
		return
	get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if game_menu.visible:   # (nothing behind it hears a key)
		if event.is_action_pressed("ui_cancel"):
			game_menu.back()
			get_viewport().set_input_as_handled()
		return
	if decorating():
		return   # (the picker's keys: DecorPicker)
	if in_range():
		if _picker.visible and (event.is_action_pressed("inventory") or event.is_action_pressed("ui_cancel")):
			leave_range()
			get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("free_cam") and not menu_open() and (free_cam.active or not toys.busy()):
		if free_cam.active:
			free_cam.stop()
		elif FreeCam.allowed():
			free_cam.start()
		get_viewport().set_input_as_handled()
		return
	if free_cam.active and not event.is_action_pressed("inventory") and not event.is_action_pressed("ui_cancel"):
		if event.is_action_pressed("cam_time"):
			free_cam.cycle_time()
			get_viewport().set_input_as_handled()
		return   # (flying: no using things; the menu keys still open the menu, which ends it)
	if not menu_open() and toys.seat != null and not person.is_empty() and event.is_action_pressed("interact"):
		use_station()   # (sat with someone: talk; jump, Esc or walking off gets you up)
		get_viewport().set_input_as_handled()
		return
	if not menu_open() and toys.handle_input(event):
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("inventory"):
		if menu_open():
			close_menu()
		else:
			open_menu()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_cancel"):
		# (the stash menu's own windows closed first, if any was open: Hideout. And not with a raid already loading.)
		if not menu_open():
			open_game_menu()
		elif not menu.raid_loading():
			close_menu()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("interact") and (station != null or seat != null or cat_near or decor_near or trophies_near or not person.is_empty()):
		use_station()
		get_viewport().set_input_as_handled()


## What USE would do now: of everything in reach, the one thing you're looking at most directly (UseAim). Sitting, only
## the people round you.
func _pick(free: bool) -> void:
	var was_station := station
	var was_person: String = person.get("id", "")
	var was_seat := seat
	station = _station_in_reach() if free else null
	cat_near = free and cat.in_reach()
	decor_near = free and not HostView.active() and decor.in_reach()   # (visiting: not your corner)
	seat = toys.seat_in_reach() if free else null
	trophies_near = free and not HostView.active() and trophies.in_reach(walker.camera.global_position, -walker.camera.global_basis.z)
	if toys.seat != null and not menu_open():
		person = crew.in_reach(HideoutCrew.SEATED_REACH, HideoutCrew.SEATED_WIDE)
		return
	person = crew.in_reach() if free else {}
	var best := ""
	var best_score := INF
	var scores := {}
	if station != null:
		scores["station"] = _use_score(station.global_position, 1.8, UseAim.STATION, station == was_station) \
			if not station.has_meta("aim") else UseAim.score(0.0, aim_distance(station), station == was_station)
	if not person.is_empty():
		var line := crew.body(person)
		scores["person"] = _use_score(line[0], line[1].y - line[0].y, UseAim.BODY, person["id"] == was_person, line[1])
	if cat_near:
		scores["cat"] = _use_score(cat.global_position, 0.3, 0.25, false)
	if decor_near:
		scores["decor"] = _use_score(decor.to_global(HideoutDecor.AIM), 0.5, UseAim.STATION, false)
	if seat != null:
		scores["seat"] = _use_score(seat.global_position, UseAim.SEAT_BACK, UseAim.SEAT, seat == was_seat)
	if trophies_near:
		scores["trophies"] = UseAim.score(0.0, trophies.global_position.distance_to(walker.global_position), false)
	for id: String in scores:
		if float(scores[id]) < best_score:
			best = id
			best_score = scores[id]
	if best != "station":
		station = null
	if best != "person":
		person = {}
	if best != "seat":
		seat = null
	cat_near = best == "cat"
	decor_near = best == "decor"
	trophies_near = best == "trophies"


## UseAim's score of something standing `tall` metres up from `low` (or reaching to `top`).
func _use_score(low: Vector3, tall: float, radius: float, picked: bool, top := Vector3.INF) -> float:
	var to := low - walker.global_position
	return UseAim.score(UseAim.off(walker.camera, low, top if top != Vector3.INF else low + Vector3.UP * tall, radius),
		Vector2(to.x, to.z).length(), picked)


## A trader says hello when you come up to their counter and look at them (USE still opens their screen). What anyone
## says shows only while you're looking at them (0.41.46, owner: "make sure they only show up when u look at them"):
## look away and it's gone, look back and a trader's line is there again. A new line only after you've left the counter.
func _greet() -> void:
	var at := String(station.name) if station != null and Traders.LIST.has(String(station.name)) else ""
	if at != "" and at != _greeted:
		_greeted = at
		_hello = []
	elif _greeted != "" and at == "":
		var counter := $Level/Stations.get_node(_greeted) as Node3D
		if counter.global_position.distance_to(walker.global_position) > float(counter.get_meta("reach", 2.5)) + 0.8:
			_greeted = ""
	if _speaker != "" and not crew.looked_at(_speaker, walker.camera, 0.9):   # (a bit more room to stay than to start)
		talk_box.hush()
		_speaker = ""
	if at == "" or _speaker != "" or not crew.looked_at("trader_" + at, walker.camera):
		return
	if _hello.is_empty():
		_hello = crew.line_of("trader_" + at)
	_speaker = "trader_" + at
	talk_box.say(_hello[0], _hello[1])


## True while you're decorating your corner.
func decorating() -> bool:
	return decor_picker != null and decor_picker.visible


## Opens the picker for your corner (USE by your bunk).
func open_decor(spot := "") -> void:
	if _decor_layer == null:
		_decor_layer = CanvasLayer.new()
		_decor_layer.layer = 3
		add_child(_decor_layer)
		decor_picker = DecorPicker.new(decor)
		decor_picker.closed.connect(close_decor)
		decor_picker.picked.connect(trophies.refresh)
		_decor_layer.add_child(decor_picker)
	decor_picker.visible = true
	decor_picker.show_spot(spot if spot != "" else decor_picker.spot)
	walker.locked = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func close_decor() -> void:
	if decor_picker != null:
		decor_picker.visible = false
	if not menu_open():
		walker.locked = false


## Escape while walking round.
func open_game_menu() -> void:
	free_cam.stop()
	_was_locked = walker.locked   # (a new player's first card may be up behind it)
	walker.locked = true
	_hud.visible = false
	game_menu.open()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func close_game_menu() -> void:
	if not game_menu.visible:
		return
	game_menu.visible = false
	walker.locked = _was_locked
	_hud.visible = not menu_open()


func _to_title() -> void:
	menu.leave_for_title()
	get_tree().change_scene_to_file("res://scenes/title.tscn")


func _quit() -> void:
	menu.leave_for_title()
	get_tree().quit()


## Open as far as anything else is concerned (it may still be fading out after it closed).
func menu_open() -> bool:
	return _menu_up


## The menu coming up over the hideout and going away again (0.41.55, owner): fades in while it slides up, and back.
## Looks only: it takes clicks from the first frame, and closing it you walk at once. Never in a raid (its bag is
## LootUI alone).
func _move_menu(delta: float) -> void:
	var goal := 1.0 if _menu_up else 0.0
	if _menu_shown == goal:
		return
	# (a slow frame counts as a short one: building the screens takes a moment, and the move would be over unseen)
	_menu_shown = lerpf(_menu_shown, goal, 1.0 - exp(-minf(delta, 1.0 / 30.0) * (MENU_IN if _menu_up else MENU_OUT)))
	if absf(_menu_shown - goal) < 0.01:
		_menu_shown = goal
	_place_menu()


func _place_menu() -> void:
	_menu_layer.visible = _menu_shown > 0.0
	_menu_shade.color.a = _menu_shown
	menu.modulate.a = _menu_shown
	menu.position.y = (1.0 - _menu_shown) * MENU_SLIDE if GameSettings.camera_motion else 0.0


## Opens the hideout menu, on `at`'s tab if it's a trader.
func open_menu(at := "") -> void:
	if game_menu != null:
		close_game_menu()   # (something else asked for it: a party invite, a rejoin)
	MenuHint.opened = true
	_walk_when_owner = false
	if free_cam != null:
		free_cam.stop()
	toys.stand_up()
	crew.stop_talking()
	talk_box.hush()
	_menu_up = true
	_menu_layer.visible = true
	menu.visible = true
	menu.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_INHERITED
	_hud.visible = false
	walker.locked = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if Traders.LIST.has(at):
		menu.open_trader_screen(at)   # (walking up to a trader: their own screen, 0.21.4)
	else:
		menu.close_trader_screen()
	if at == "wardrobe":
		menu.open_wardrobe()          # (character select, 0.21.6)
	if at == "workbench":
		menu.open_craft()             # (crafting, 0.32.0)
	if at == "garage":
		menu.open_expedition()        # (the truck, 0.38.1)
	if STATION_NOTES.has(at):
		menu.show_message(STATION_NOTES[at])


## Back to walking round.
func close_menu() -> void:
	if TabLock.state() != "owner":
		return
	_menu_up = false
	menu.end_tour()
	menu.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED   # (fading out: nothing on it takes a click)
	_hud.visible = true
	walker.locked = false
	menu.close_windows()   # (or they'd be over the next station's screen)
	menu.save_now()
	fill_boards()
	garage.refresh()
	cat.refresh()


func use_station() -> void:
	if toys.busy() and person.is_empty():
		toys.stand_up()
		return
	if station == null:
		if not person.is_empty():
			var said := crew.talk(person)
			talk_box.say(said[0], said[1])
			_speaker = person["id"]
		elif cat_near:
			cat.pet()
		elif decor_near:
			open_decor()
		elif trophies_near:
			open_decor("trophies")
		elif seat != null:
			toys.sit(seat)
		return
	if toys.use(station.name):
		return
	if station.name == "sink":
		if _life != null:
			_life.set_tap(not _life.tap_on)   # (0.34.12: the washroom sink runs while you're at it)
		return
	if station.name == "range":
		enter_range()
	elif station.name == "quests":
		open_menu(quest_trader())   # (the trader whose quests you're on: their screen has them, with HAND IN)
	else:
		open_menu(station.name)


## The prompt for a station: its name, or what using it does.
func station_label(id: String) -> String:
	match id:
		"radio":
			return "Turn the radio " + ("off" if HideoutToys.radio_on else "on")
		"lights":
			return "Lights " + ("off" if HideoutToys.lights_on else "on")
		"jukebox":
			return "Turn the jukebox " + ("off" if HideoutToys.jukebox_on else "on")
		"darts":
			return "Play darts"
		"bag":
			return "Hit the bag"
		"sink":
			return "Turn the tap off" if _life != null and _life.tap_on else "Run the tap"
	return station_name(id)


func station_name(id: String) -> String:
	if Traders.LIST.has(id):
		return String(Traders.LIST[id]["name"])
	return String(STATION_NAMES.get(id, id.capitalize()))


## The nearest station you're within reach of and roughly facing. The small ones (radio, darts, light switch: they have
## an "aim" point) only when you look at the thing itself (0.21.16, owner: their reach didn't match the models).
func _station_in_reach() -> Node3D:
	var best: Node3D = null
	var best_d := INF
	var at := walker.global_position
	for node: Node in $Level/Stations.get_children():
		var marker := node as Node3D
		if marker.has_meta("aim"):
			var d_aim := aim_distance(marker)
			if d_aim < best_d:
				best = marker
				best_d = d_aim
			continue
		var to := marker.global_position - at
		if absf(to.y) > FLOOR_GAP:
			continue                       # (0.25.37: another floor, over or under you)
		to.y = 0.0
		var d := to.length()
		if d > float(marker.get_meta("reach", 2.5)) or d >= best_d:
			continue
		if d > 0.8 and walker.facing().dot(to / d) < 0.2:
			continue
		best = marker
		best_d = d
	return best


## How far your eyes are from a small station's thing while you look at it, or INF (not looking at it, or too far).
func aim_distance(marker: Node3D) -> float:
	var point: Vector3 = ($Level as Node3D).to_global(marker.get_meta("aim"))
	var eye := walker.camera.global_position
	var to := point - eye
	var d := to.length()
	var along := to.dot(-walker.camera.global_basis.z)
	if d > float(marker.get_meta("aim_reach", 2.5)) or along <= 0.0:
		return INF
	return d if sqrt(maxf(d * d - along * along, 0.0)) <= float(marker.get_meta("aim_radius", 0.3)) else INF


# --- The shooting range ------------------------------------------------------------------------

func in_range() -> bool:
	return _picker.visible or shooter != null


func _build_range(level: Node3D) -> void:
	for marker: Node in level.get_node("Range").get_children():
		if not String(marker.name).begins_with("Target"):
			continue
		var dummy: Node3D = DUMMY.instantiate()
		dummy.name = "Dummy" + String(marker.name).trim_prefix("Target")
		add_child(dummy)
		# (turned to face the bench, like the raid's test dummy)
		dummy.global_transform = Transform3D(Basis(Vector3.UP, PI), (marker as Node3D).global_position)
		dummy.get_node("Health").damaged.connect(_on_target_hit.bind(dummy))
	_picker = CanvasLayer.new()
	_picker.layer = 4
	_picker.visible = false
	add_child(_picker)
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.55)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_picker.add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_picker.add_child(center)
	var panel := PanelContainer.new()
	panel.name = "Panel"
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.name = "Guns"
	box.add_theme_constant_override("separation", 8)
	panel.add_child(box)
	var title := Label.new()
	title.text = "SHOOTING RANGE"
	HudStyle.style_label(title, 30, HudStyle.BRASS)
	box.add_child(title)
	var about := Label.new()
	about.text = "Free ammo. Borrowed guns stay at the range; nothing here changes your stash.\nTargets at 10, 25, 50 and 100 m."
	HudStyle.style_label(about, 20)
	box.add_child(about)
	_range_button(box, "YOUR LOADOUT", "loadout", true)
	for entry: Array in Traders.stock("guns"):
		var id: String = entry[0]
		if ItemDB.kind(id) != "weapon":
			continue
		_range_guns.append([_range_button(box, "", id, false), id, int(entry[2])])
	_refresh_range_guns()
	var leave := _range_button(box, "LEAVE THE RANGE", "", true)
	_range_keys.append([leave, "LEAVE THE RANGE  (%s)", "inventory"])
	leave.name = "LeaveRange"
	_range_hud = CanvasLayer.new()
	_range_hud.layer = 3
	_range_hud.visible = false
	add_child(_range_hud)
	var info := Label.new()
	_range_info = info
	info.set_anchors_preset(Control.PRESET_CENTER_TOP)
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	info.position = Vector2(-300, 14)
	info.size = Vector2(600, 30)
	HudStyle.style_label(info, 20)
	_range_hud.add_child(info)
	_last_hit = Label.new()
	_last_hit.name = "LastHit"
	_last_hit.set_anchors_preset(Control.PRESET_CENTER)
	_last_hit.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_last_hit.position = Vector2(-250, 40)
	_last_hit.size = Vector2(500, 30)
	HudStyle.style_label(_last_hit, 20)
	_range_hud.add_child(_last_hit)
	# Big buttons for touch screens: change gun, leave.
	for spec: Array in [["GUNS  (%s)", Vector2(-194, 12), _show_picker, "interact"], ["LEAVE  (%s)", Vector2(-194, 80), leave_range, "inventory"]]:
		var button := Button.new()
		_range_keys.append([button, spec[0], spec[3]])
		button.focus_mode = Control.FOCUS_NONE
		button.custom_minimum_size = Vector2(170, 56)
		button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		button.position = spec[1]
		SafeArea.fit(button)
		LootUI.style_button(button)
		button.pressed.connect(spec[2])
		_range_hud.add_child(button)


## The range's key names as they are now (they can be changed in OPTIONS; with touch the buttons need none).
func _show_range_keys() -> void:
	for entry: Array in _range_keys:
		(entry[0] as Button).text = String(entry[1]).get_slice("  (", 0) if TouchInput.active else String(entry[1]) % Keybinds.name_of(entry[2])
	_range_info.text = "SHOOTING RANGE" if TouchInput.active else "SHOOTING RANGE    %s: change gun    %s: leave" % [use_key(), menu_key()]


## Opens the guns Ponta's level allows. Checked each time the picker comes up (0.25.22): the list used to be made
## once, when the hideout opened, so a level claimed afterwards (LEVEL UP in the menu) left the Hound and Lancer
## locked at the range until you went on a raid and back (owner).
func _refresh_range_guns() -> void:
	var lv := Profile.trader_level("guns")
	for gun: Array in _range_guns:
		var button: Button = gun[0]
		var open: bool = gun[2] <= lv
		button.disabled = not open
		button.text = ItemDB.label(gun[1], 1) if open else "%s  (%s level %d)" % [ItemDB.label(gun[1], 1), Traders.LIST["guns"]["name"], gun[2]]


func _range_button(box: Container, text: String, gun: String, open: bool) -> Button:
	var button := Button.new()
	button.text = text
	button.disabled = not open
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(420, 50)
	LootUI.style_button(button)
	if gun == "":
		button.pressed.connect(leave_range)
	else:
		button.name = gun
		button.pressed.connect(pick_gun.bind(gun))
	box.add_child(button)
	return button


## At the range's bench: pick a gun.
func enter_range() -> void:
	walker.locked = true
	_hud.visible = false
	_show_picker()


func _show_picker() -> void:
	_refresh_range_guns()
	_show_range_keys()
	_picker.visible = true
	_range_hud.visible = false
	if shooter != null:
		shooter.process_mode = Node.PROCESS_MODE_DISABLED
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


## Shoot with `gun` ("loadout": a copy of your own loadout, attachments and all). Ammo for it is topped up for free.
func pick_gun(gun: String) -> void:
	if shooter == null:
		var spot := get_node("Level/Range/Spot") as Node3D
		Player.practice = true
		shooter = PLAYER.instantiate()
		shooter.name = "RangeShooter"
		shooter.transform = global_transform.affine_inverse() * Transform3D(spot.global_basis, spot.global_position + Vector3.UP * 0.1)
		add_child(shooter)
		walker.visible = false
		walker.process_mode = Node.PROCESS_MODE_DISABLED
		(walker.get_node("CollisionShape3D") as CollisionShape3D).disabled = true
		_ammo_hud = AmmoHUD.new(shooter)
		_range_hud.add_child(_ammo_hud)
		_crosshair_hud = CrosshairHUD.new()
		_range_hud.add_child(_crosshair_hud)
		_crosshair_hud.gun = shooter.gun   # (the ticks open with its spread, as in a raid)
		_range_touch = TouchControls.new(shooter, null)
		_range_touch.on_pause = _show_picker
		_range_hud.add_child(_range_touch)
		shooter.gun.hit_confirmed.connect(_on_hit_confirmed)
		shooter.health.died.connect(_on_shooter_died, CONNECT_DEFERRED)
	shooter.process_mode = Node.PROCESS_MODE_INHERIT
	shooter.camera.current = true
	var inv := shooter.inventory
	if gun == "loadout":
		Profile.apply_inventory(inv, Profile.loadout)
	else:
		Profile.apply_inventory(inv, {})
		var stack := ItemStack.new(gun)
		stack.loaded = int(ItemDB.ITEMS[gun].get("mag", 0))
		inv.equip("secondary" if inv.slot_accepts("secondary", gun) and not inv.slot_accepts("primary", gun) else "primary", stack)
	_top_up_ammo()
	_picker.visible = false
	_range_hud.visible = true
	_show_range_keys()
	_last_hit.text = ""
	if not GameSettings.is_phone() and not TouchInput.active:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## Your own grenade (or a fall) got you: you drop, then you're back at the bench picking a gun, good as new.
func _on_shooter_died() -> void:
	var dead := shooter
	await get_tree().create_timer(1.5).timeout
	if is_instance_valid(dead) and shooter == dead:   # (or you left meanwhile)
		leave_range()
		if not menu_open():
			enter_range()


## Back to walking round, from where the range's bench is.
func leave_range() -> void:
	if shooter != null:
		shooter.queue_free()
		shooter = null
		_ammo_hud.queue_free()
		_crosshair_hud.queue_free()
		_range_touch.queue_free()
	_picker.visible = false
	_range_hud.visible = false
	walker.visible = true
	walker.process_mode = Node.PROCESS_MODE_INHERIT
	(walker.get_node("CollisionShape3D") as CollisionShape3D).disabled = false
	walker.camera.current = true
	walker.locked = menu_open()
	_hud.visible = not menu_open()


## Free ammo: at least four magazines' worth for each gun you hold.
func _top_up_ammo() -> void:
	if shooter == null:
		return
	var inv := shooter.inventory
	for slot: String in ["primary", "secondary"]:
		var held := inv.equipped(slot)
		if held == null or not ItemDB.ITEMS.has(held.id):
			continue
		var info: Dictionary = ItemDB.ITEMS[held.id]
		var ammo := String(info.get("ammo", ""))
		var want := int(info.get("mag_ext", info.get("mag", 10))) * 4
		var have := inv.count_of(ammo)
		if ammo != "" and have < want:
			inv.add(ammo, want - have)
	if _crosshair_hud != null:
		var captured := TouchInput.playing()
		_crosshair_hud.show_crosshair = captured and not shooter.gun.is_aiming()
		_crosshair_hud.reticle = shooter.gun.reticle() if captured else ""
		# (0.41.24, owner) Through a scope: nothing but the scope, the damage readout and the touch controls.
		for element in _range_hud.get_children():
			if element != _crosshair_hud and element != _last_hit and element != _range_touch:
				(element as CanvasItem).visible = _crosshair_hud.reticle != "scope"


func _on_target_hit(amount: int, _from: Vector3, dummy: Node3D) -> void:
	_hit_damage = amount
	_hit_distance = Vector2(dummy.global_position.x - shooter.global_position.x,
		dummy.global_position.z - shooter.global_position.z).length() if shooter != null else 0.0
	_hit_head = false
	_show_last_hit.call_deferred()
	target_hit.emit()


func _on_hit_confirmed(_killed: bool, headshot: bool) -> void:
	_crosshair_hud.flash_hit(headshot)
	_hit_head = headshot
	_show_last_hit.call_deferred()


func _show_last_hit() -> void:
	_last_hit.text = "%d damage%s at %d m" % [_hit_damage, " (HEAD)" if _hit_head else "", roundi(_hit_distance)]


## The key the use (interact) action is on, for the prompts: F by default (E leans in a raid; 0.21.4, owner).
static func use_key() -> String:
	return Keybinds.name_of("interact")


## The key the inventory action is on (Tab by default): it opens and closes the hideout menu.
static func menu_key() -> String:
	return Keybinds.name_of("inventory")


# --- The quests and stats boards (0.21.4, owner: "give it more of its own space", "stats board more visible") ---
## Text painted on each board (Marker3Ds under Level/Boards, +z out of the board): your current quests, your record.
var boards := {}


func _build_boards(level: Node3D) -> void:
	var holder := level.get_node_or_null("Boards")
	if holder == null:
		return
	for marker: Node3D in holder.get_children():
		var size: Vector2 = marker.get_meta("size", Vector2(2.3, 1.6))
		var text := Label3D.new()
		text.name = "Text"
		text.font = HudStyle.font(30)
		text.font_size = 30
		text.pixel_size = 0.005 if marker.name == &"stats" else 0.0058   # (the record has more lines)
		text.modulate = HudStyle.TAPE_INK
		text.outline_size = 0
		text.shaded = false
		text.double_sided = false
		text.alpha_cut = Label3D.ALPHA_CUT_DISCARD
		text.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		text.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		text.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		text.width = size.x / text.pixel_size
		text.position = Vector3(-size.x / 2, size.y / 2, 0.025)   # (top left, just off the steel)
		marker.add_child(text)
		boards[String(marker.name)] = text
	fill_boards()


## Writes what's on the boards now (after a raid, a hand-in, a level up...).
func fill_boards() -> void:
	if boards.has("quests"):
		(boards["quests"] as Label3D).text = quest_board_text()
	if boards.has("stats"):
		(boards["stats"] as Label3D).text = stats_board_text()
	if trophies != null:
		trophies.refresh()
	if decor != null:
		decor.refresh()   # (PvE and PvP unlock things at their own pace)


## Each trader's quests for their next level and their current job, with your progress; at most 8 lines.
static func quest_board_text() -> String:
	var lines: Array[String] = []
	var today := Quests.daily_of(Quests.today())
	if not today.is_empty():
		lines.append("TODAY  (new ones in %d h)" % Quests.hours_left())
		for id in today:
			lines.append("   %s   %s" % [Quests.DAILY[id]["name"], "DONE" if Quests.daily_done(id) else "%d/%d" % [Quests.progress(id), int(Quests.DAILY[id]["count"])]])
	for trader: String in Traders.LIST:
		var lv := Profile.trader_level(trader)
		var open := Quests.open_for(trader)
		if open.is_empty():
			continue
		var leveling := lv < Traders.max_level(trader) and not Quests.for_level(trader, lv + 1).all(func(id: String) -> bool: return Profile.quests_done.has(id))
		lines.append("%s  (level %d)" % [Traders.title(trader).to_upper(), lv + 1] if leveling else Traders.title(trader).to_upper())
		for id: String in open:
			lines.append("   %s   %d/%d" % [Quests.LIST[id]["name"], Quests.progress(id), int(Quests.LIST[id]["count"])])
	if lines.is_empty():
		return "No jobs right now.\nEvery job is done, and every trader is at their top level or ready to level up."
	if lines.size() > 8:
		lines.resize(7)
		if not lines[-1].begins_with(" "):   # (no trader name with none of their quests under it)
			lines.resize(6)
		lines.append("   ...more at the traders")
	return "\n".join(lines)


static func stats_board_text() -> String:
	return RecordScreen.stats_text()


## The trader whose quests you'd want to look at: the first one with jobs still open (Ponta, the guns trader, if none).
static func quest_trader() -> String:
	for trader: String in Traders.LIST:
		if not Quests.open_for(trader).is_empty():
			return trader
	return "guns"
