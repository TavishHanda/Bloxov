class_name GameSettings
extends RefCounted
## Player settings (volume, mouse sensitivity, damage numbers, graphics, rebound keys), saved to user://settings.cfg.
## On web, user:// is stored in the browser, so settings survive reloads.

const PATH := "user://settings.cfg"
## The localStorage key of the web copy (0.25.5): moving to bloxov.com hands saves over through localStorage.
const WEB_KEY := "bloxov_settings"

## 0.0 to 1.0
const DEFAULT_VOLUME := 0.6
static var volume := DEFAULT_VOLUME
## The sound mix (Sound update 0.20.7), each 0.0 to 1.0 on top of `volume`: game effects, the AI's voices, the
## background ambience and the menus. Each is a sound bus (made by Hearing / UISounds when first used).
const DEFAULT_MIX := {"effects": 1.0, "voices": 1.0, "ambience": 1.0, "ui": 1.0, "music": 0.7}   # (music: sound polish, Music)
static var mix := DEFAULT_MIX.duplicate()
const MIX_BUSES := {"effects": &"World", "voices": &"Voices", "ambience": &"Ambience", "ui": &"UI", "music": &"Music"}
const MIX_NAMES := {"effects": "Effects", "voices": "Voices", "ambience": "Ambience", "ui": "Menus", "music": "Music"}
## Multiplier on the player's base mouse sensitivity.
static var sensitivity := 1.0
## Floating damage numbers on hits (off by default: Bloxov keeps hit feedback subtle).
static var damage_numbers := false
## First-person arms and gun swing as you walk and sprint (ArmBob); off keeps them nearly still.
static var arm_bob := true
## Comfort and control options (0.41.28, from the comparison with other shooters). Each starts as the game always was.
## Look speed while aiming, on top of `sensitivity` (which already slows down with the zoom).
static var aim_sensitivity := 1.0
## Field of view, degrees across at 16:9 like most shooters show it. FOV_MAX is the game's own (80 up and down), so
## nobody sees more than anyone else.
const FOV_MIN := 90.0
const FOV_MAX := 112.0
static var fov := FOV_MAX
## Moving the mouse up looks down.
static var invert_y := false
## Aim / sprint: tap to switch on and off instead of holding (keyboard and mouse only: touch has its own).
static var aim_toggle := false
static var sprint_toggle := false
## Head bob, camera shake, strafe tilt, landing dip and the wider view while sprinting. Off never changes recoil or
## the aim kick from being hit: those are part of the fight.
static var camera_motion := true
## Computer versions only: the most frames a second (0 = no limit) and vsync.
static var max_fps := 0
static var vsync := true
const MAX_FPS_CHOICES: Array[int] = [0, 60, 120, 144, 240]
## Lean: hold Q/E (false) or tap to toggle (true; planned default for touch screens).
static var lean_toggle := false
## Graphics (Look update 0.19, for phones and weak laptops): LOW, MEDIUM or HIGH. Changes how things are drawn
## (sun shadows, how close buildings switch to their far mesh, render scale), never what you can see through:
## bushes, grass and fog are the same on every setting. Phones start on LOW, everything else on HIGH.
static var graphics := HIGH
## Computer builds only (0.41.12, owner 2026-12-23): the game fills the screen; off = a window. F11 or Alt+Enter and
## OPTIONS > Full screen switch it. Browsers have their own F11.
static var fullscreen := true
## Last server and name used to go online from the hideout.
static var server_address := ""
static var player_name := ""
## The mode played last, Profile.SOLO or ONLINE ("" = never picked): the main screen opens on it (0.41.58).
static var play_mode := ""
## Opened Google's page for joining the Android app's test (AppTest): the hideout stops asking (0.41.88).
static var app_test_joined := false

const LOW := 0
const MEDIUM := 1
const HIGH := 2
const GRAPHICS_NAMES := ["Low", "Medium", "High"]
## Per setting (LOW, MEDIUM, HIGH): sun shadow reach in metres (0 = no shadows), shadow map size, how far out
## buildings switch to their far mesh (times FarView.FROM), and the 3D render scale (off the web only: render_scale()).
const SHADOW_DISTANCE := [0.0, 40.0, 60.0]
## (0.40.3, owner 2026-12-08: raise Frontlines' average FPS) In a Frontlines raid the sun's shadows reach at most this
## far (HIGH draws ~7% fewer triangles on average). Riptide and the hideout keep SHADOW_DISTANCE.
const FRONTLINES_SHADOW_MAX := 40.0
const SHADOW_SIZE := [1024, 2048, 4096]
const FAR_SCALE := [0.65, 0.8, 1.0]
const RENDER_SCALE := [0.7, 0.85, 1.0]
## Per setting: how many pixels a model's lighter level of detail may be off on screen before the full one is drawn
## (0.39.42, owner: "yes as long as it doesn't look bad for player"; Godot's default is 1). Far things get lighter
## sooner: on HIGH the busiest Frontlines view draws about 14% fewer triangles.
const LOD_PIXELS := [8.0, 6.0, 4.0]
## ...and with the computer version's extras (has_extras).
const EXTRA_LOD_PIXELS := 1.0

## Saved keys have had their old C crouch moved to Ctrl (computer versions, once: C can be picked again after).
static var ctrl_crouch := false
static var _loaded := false


static func load_settings() -> void:
	if _loaded:
		return
	_loaded = true
	_listen_for_window_keys()
	PhoneApp.start()
	var cfg := ConfigFile.new()
	var web := _web_read()
	var from_file := cfg.load(PATH) == OK
	if not from_file and web != "":
		cfg = from_text(web)
	var codes := {}   # the saved keys
	if from_file or web != "":
		volume = cfg.get_value("audio", "volume", volume)
		for key: String in mix:
			mix[key] = clampf(float(cfg.get_value("audio", key, mix[key])), 0.0, 1.0)
		sensitivity = cfg.get_value("controls", "sensitivity", sensitivity)
		damage_numbers = cfg.get_value("gameplay", "damage_numbers", damage_numbers)
		arm_bob = cfg.get_value("gameplay", "arm_bob", arm_bob)
		lean_toggle = cfg.get_value("controls", "lean_toggle", lean_toggle)
		fov = clampf(float(cfg.get_value("controls", "fov", fov)), FOV_MIN, FOV_MAX)
		aim_sensitivity = clampf(float(cfg.get_value("controls", "aim_sensitivity", aim_sensitivity)), 0.1, 3.0)
		invert_y = cfg.get_value("controls", "invert_y", invert_y)
		aim_toggle = cfg.get_value("controls", "aim_toggle", aim_toggle)
		sprint_toggle = cfg.get_value("controls", "sprint_toggle", sprint_toggle)
		camera_motion = cfg.get_value("gameplay", "camera_motion", camera_motion)
		max_fps = int(cfg.get_value("graphics", "max_fps", max_fps))
		vsync = cfg.get_value("graphics", "vsync", vsync)
		# Touch controls (0.29.9).
		TouchInput.auto_ads = cfg.get_value("touch", "auto_ads", TouchInput.auto_ads)
		TouchInput.lean = clampi(int(cfg.get_value("touch", "lean", TouchInput.lean)), 0, 2) as TouchInput.Lean
		TouchInput.load_layout(str(cfg.get_value("touch", "layout", "")))
		server_address = cfg.get_value("online", "server_address", server_address)
		player_name = cfg.get_value("online", "player_name", player_name)
		play_mode = str(cfg.get_value("online", "play_mode", play_mode))
		app_test_joined = cfg.get_value("online", "app_test_joined", false) == true
		# Rebound controls (0.26.0).
		ctrl_crouch = cfg.get_value("controls", "ctrl_crouch", ctrl_crouch) == true
		if cfg.has_section("keys"):
			for action in cfg.get_section_keys("keys"):
				codes[action] = cfg.get_value("keys", action)
	if not OS.has_feature("web") and not ctrl_crouch:
		Keybinds.move_crouch_to_ctrl(codes)
		ctrl_crouch = true
	Keybinds.load_saved(codes)   # (with nothing saved too: the computer version's defaults aren't all in the input map)
	fullscreen = cfg.get_value("graphics", "fullscreen", fullscreen)
	if not cfg.has_section_key("graphics", "quality"):
		graphics = LOW if is_phone() else HIGH
	else:
		graphics = clampi(cfg.get_value("graphics", "quality", graphics), LOW, HIGH)
	apply()
	if OS.has_feature("template"):
		apply_window()
		apply_frames()
	# Saves from before the web copy (0.25.5) get one now, so a move to bloxov.com takes them along.
	if from_file and web == "" and OS.has_feature("web"):
		save()


## RESET TO DEFAULTS in OPTIONS: sound, mouse, damage numbers, lean and graphics back to what a new player gets
## (never the keys, which have their own reset, nor the server and name).
static func reset_defaults() -> void:
	volume = DEFAULT_VOLUME
	mix = DEFAULT_MIX.duplicate()
	sensitivity = 1.0
	damage_numbers = false
	arm_bob = true
	lean_toggle = false
	aim_sensitivity = 1.0
	fov = FOV_MAX
	invert_y = false
	aim_toggle = false
	sprint_toggle = false
	camera_motion = true
	max_fps = 0
	vsync = true
	apply_frames()
	graphics = LOW if is_phone() else HIGH
	set_fullscreen(true)
	apply()
	save()


## True on Windows, Linux and Mac builds: there the game has a window of its own to size.
static func has_window() -> bool:
	return not OS.has_feature("web") and not OS.has_feature("mobile") and DisplayServer.get_name() != "headless"


static func set_fullscreen(on: bool) -> void:
	fullscreen = on
	apply_window()
	save()


## F11 or Alt+Enter, anywhere in the game.
static func is_fullscreen_key(event: InputEvent) -> bool:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return false
	return key.physical_keycode == KEY_F11 or (key.alt_pressed and key.physical_keycode == KEY_ENTER)


static func _listen_for_window_keys() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree != null and has_window() and not tree.root.window_input.is_connected(_window_key):
		tree.root.window_input.connect(_window_key)


static func _window_key(event: InputEvent) -> void:
	if not is_fullscreen_key(event):
		return
	var tree := Engine.get_main_loop() as SceneTree
	tree.root.set_input_as_handled()
	set_fullscreen(not fullscreen)
	# Any Full screen switch on screen follows.
	tree.call_group("fullscreen_toggle", "set_pressed_no_signal", fullscreen)


static func apply_window() -> void:
	if not has_window():
		return
	var mode := DisplayServer.window_get_mode()
	var is_full := mode == DisplayServer.WINDOW_MODE_FULLSCREEN or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN
	if fullscreen != is_full:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)


## The FPS limit and vsync (browsers and phones pace themselves).
static func apply_frames() -> void:
	if not has_window():
		return
	Engine.max_fps = max_fps if MAX_FPS_CHOICES.has(max_fps) else 0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED)


static func set_max_fps(value: int) -> void:
	max_fps = value
	apply_frames()
	save()


static func set_vsync(on: bool) -> void:
	vsync = on
	apply_frames()
	save()


static func set_fov(value: float) -> void:
	fov = clampf(value, FOV_MIN, FOV_MAX)
	save()


## The camera's (up and down) field of view when the game's own is `widest`.
static func camera_fov(widest: float) -> float:
	if fov >= FOV_MAX:
		return widest
	return minf(rad_to_deg(2.0 * atan(tan(deg_to_rad(fov) * 0.5) * 9.0 / 16.0)), widest)


static func set_aim_sensitivity(value: float) -> void:
	aim_sensitivity = clampf(value, 0.1, 3.0)
	save()


static func set_invert_y(on: bool) -> void:
	invert_y = on
	save()


static func set_aim_toggle(on: bool) -> void:
	aim_toggle = on
	save()


static func set_sprint_toggle(on: bool) -> void:
	sprint_toggle = on
	save()


static func set_camera_motion(on: bool) -> void:
	camera_motion = on
	save()


static func set_volume(value: float) -> void:
	volume = clampf(value, 0.0, 1.0)
	apply()
	save()


static func set_mix(key: String, value: float) -> void:
	mix[key] = clampf(value, 0.0, 1.0)
	apply_mix()
	save()


## Puts the mix on its buses (those made so far).
static func apply_mix() -> void:
	for key: String in mix:
		var bus := AudioServer.get_bus_index(MIX_BUSES[key])
		if bus >= 0:
			AudioServer.set_bus_mute(bus, mix[key] <= 0.001)
			AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(mix[key] * mix[key], 0.0001)))


static func set_sensitivity(value: float) -> void:
	sensitivity = clampf(value, 0.1, 3.0)
	save()


static func set_lean_toggle(on: bool) -> void:
	lean_toggle = on
	save()


static func set_damage_numbers(on: bool) -> void:
	damage_numbers = on
	save()


static func set_arm_bob(on: bool) -> void:
	arm_bob = on
	save()


static func set_online(address: String, online_name: String) -> void:
	server_address = address
	player_name = online_name
	save()


static func set_play_mode(mode: String) -> void:
	if mode == play_mode:
		return
	play_mode = mode
	save()


static func set_app_test_joined() -> void:
	app_test_joined = true
	save()


static func set_graphics(value: int) -> void:
	graphics = clampi(value, LOW, HIGH)
	apply()
	save()


## The PvE/PvP stash switch (Stash update, 0.31): ON for everyone since 0.31.4 (owner, 2026-11-06). `?pvp_stash`
## and `--pvp-stash` still turn it on; the smoke test sets `pvp_stash_default` false so the older sections keep
## testing the one-stash online flow.
static var pvp_stash_forced := false   # (tests)
static var pvp_stash_default := true

static func pvp_stash_on() -> bool:
	if pvp_stash_forced or OS.get_cmdline_user_args().has("--pvp-stash"):
		return true
	if pvp_stash_default:
		return true
	if OS.has_feature("web"):
		var query = JavaScriptBridge.eval("(function () { try { return location.search || '' } catch (e) { return '' } })()", true)
		return query is String and (query as String).contains("pvp_stash")
	return false


## A phone or tablet (the app, or the web game in a phone's browser).
static func is_phone() -> bool:
	return OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios")


## The computer version's extras on High (0.43.12, owner: "Steam only things to make the game look nicer"): smooth edges, softer sun
## shadows and full models further out. None of it shows anyone more than a browser does. Not in browsers, on phones, or where Godot
## draws through ANGLE (smoothing edges there is slow).
static func has_extras() -> bool:
	return graphics == HIGH and not OS.has_feature("web") and not is_phone() \
		and not RenderingServer.get_video_adapter_name().contains("ANGLE")


## Puts the graphics setting on the game's window and the raid being played (if any): render scale, the sun's
## shadows, and where buildings switch to their far mesh. Raids made later pick it up from Look.apply / FarView.
static func apply_graphics() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return
	tree.root.scaling_3d_scale = render_scale()
	var extras := has_extras()
	tree.root.mesh_lod_threshold = EXTRA_LOD_PIXELS if extras else LOD_PIXELS[graphics]
	tree.root.msaa_3d = Viewport.MSAA_4X if extras else Viewport.MSAA_DISABLED
	RenderingServer.directional_soft_shadow_filter_set_quality(
		RenderingServer.SHADOW_QUALITY_SOFT_HIGH if extras else RenderingServer.SHADOW_QUALITY_SOFT_LOW)
	RenderingServer.directional_shadow_atlas_set_size(SHADOW_SIZE[graphics], true)
	var raid := tree.current_scene
	if raid != null:
		shadows_on(raid.get_node_or_null("Sun") as DirectionalLight3D)
		glow_on(raid)
	FarView.refresh(tree)


## The 3D render scale for the graphics setting. Always 1 in browsers (and anywhere Godot runs on ANGLE): there a
## scaled 3D picture makes Godot copy the depth buffer through the CPU every frame (ANGLE on Direct3D 11, i.e. every
## browser on Windows), which made Low and Medium slower than High (0.20.20).
static func render_scale() -> float:
	if OS.has_feature("web") or RenderingServer.get_video_adapter_name().contains("ANGLE"):
		return 1.0
	return RENDER_SCALE[graphics]


## Turns the raid's glow on if its look has one (Look.glow), except on Low: it costs a few passes over the picture.
static func glow_on(raid: Node) -> void:
	var world := raid.get_node_or_null("WorldEnvironment") as WorldEnvironment
	if world != null and world.environment != null and raid.has_meta(&"look_glow"):
		world.environment.glow_enabled = bool(raid.get_meta(&"look_glow")) and graphics != LOW


## Gives `sun` the graphics setting's shadows.
static func shadows_on(sun: DirectionalLight3D) -> void:
	if sun == null:
		return
	var reach: float = SHADOW_DISTANCE[graphics]
	var scene := sun.get_tree().current_scene if sun.is_inside_tree() else null
	# (RaidMap by path: naming it here makes a fresh import fail, it pulls in scripts that preload sounds)
	if (scene != null and scene.scene_file_path == "res://scenes/main.tscn"
			and String(load("res://scripts/raid_map.gd").get("scene_path")) == "res://scenes/maps/old_bloxov.tscn"):
		reach = minf(reach, FRONTLINES_SHADOW_MAX)
	sun.shadow_enabled = reach > 0.0
	sun.directional_shadow_max_distance = maxf(reach, 1.0)


static func apply() -> void:
	apply_graphics()
	var bus := AudioServer.get_bus_index("Master")
	AudioServer.set_bus_mute(bus, volume <= 0.001)
	# Squared so the slider feels even (ears hear loudness logarithmically).
	AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(volume * volume, 0.0001)))
	apply_mix()


static func save() -> void:
	_current().save(PATH)
	if OS.has_feature("web"):
		JavaScriptBridge.eval("try { localStorage.setItem('%s', %s) } catch (e) {}" % [WEB_KEY, JSON.stringify(save_text())], true)


## The settings as JSON ({section: {key: value}}, the same as settings.cfg): the web copy, and what a backup file
## carries (SaveBackup). Not ConfigFile text: a backup can come from anywhere, and that text can build objects.
static func save_text() -> String:
	var cfg := _current()
	var data := {}
	for section in cfg.get_sections():
		data[section] = {}
		for key in cfg.get_section_keys(section):
			data[section][key] = cfg.get_value(section, key)
	return JSON.stringify(data)


## Settings JSON (see save_text) back into a ConfigFile. Only known settings of the right type are kept, so a
## hand-made file can't put a string where a number goes.
static func from_text(text: String) -> ConfigFile:
	var cfg := ConfigFile.new()
	var json := JSON.new()
	var data = json.data if json.parse(text) == OK else null
	if not data is Dictionary:
		return cfg
	var known := _current()
	for section in known.get_sections():
		var values = data.get(section)
		if not values is Dictionary:
			continue
		for key in known.get_section_keys(section):
			var want = known.get_value(section, key)
			var value = values.get(key)
			if (want is float or want is int) and (value is float or value is int):
				cfg.set_value(section, key, float(value) if want is float else int(value))
			elif value != null and typeof(value) == typeof(want):
				cfg.set_value(section, key, value)
	return cfg


static func _current() -> ConfigFile:
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "volume", volume)
	for key: String in mix:
		cfg.set_value("audio", key, mix[key])
	cfg.set_value("controls", "sensitivity", sensitivity)
	cfg.set_value("gameplay", "damage_numbers", damage_numbers)
	cfg.set_value("gameplay", "arm_bob", arm_bob)
	cfg.set_value("gameplay", "camera_motion", camera_motion)
	cfg.set_value("controls", "aim_sensitivity", aim_sensitivity)
	cfg.set_value("controls", "fov", fov)
	cfg.set_value("controls", "invert_y", invert_y)
	cfg.set_value("controls", "aim_toggle", aim_toggle)
	cfg.set_value("controls", "sprint_toggle", sprint_toggle)
	cfg.set_value("graphics", "max_fps", max_fps)
	cfg.set_value("graphics", "vsync", vsync)
	cfg.set_value("controls", "lean_toggle", lean_toggle)
	cfg.set_value("controls", "ctrl_crouch", ctrl_crouch)
	cfg.set_value("touch", "auto_ads", TouchInput.auto_ads)
	cfg.set_value("touch", "lean", int(TouchInput.lean))
	cfg.set_value("touch", "layout", TouchInput.layout_text())
	cfg.set_value("online", "server_address", server_address)
	cfg.set_value("online", "player_name", player_name)
	cfg.set_value("online", "play_mode", play_mode)
	cfg.set_value("online", "app_test_joined", app_test_joined)
	cfg.set_value("graphics", "quality", graphics)
	cfg.set_value("graphics", "fullscreen", fullscreen)
	var codes := Keybinds.saved()
	for action: String in codes:
		cfg.set_value("keys", action, codes[action])
	return cfg


## Swaps the settings for saved ones (JSON, see save_text) and puts them on the game. Ones the save doesn't have
## stay as they are.
static func replace_with(text: String) -> void:
	var saved := from_text(text)
	var cfg := _current()
	for section in saved.get_sections():
		for key in saved.get_section_keys(section):
			cfg.set_value(section, key, saved.get_value(section, key))
	cfg.save(PATH)
	_loaded = false
	load_settings()
	save()


static func _web_read() -> String:
	if not OS.has_feature("web"):
		return ""
	var text = JavaScriptBridge.eval("(function () { try { return localStorage.getItem('%s') || '' } catch (e) { return '' } })()" % WEB_KEY, true)
	return text if text is String else ""
