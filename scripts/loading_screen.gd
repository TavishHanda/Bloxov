class_name LoadingScreen
extends Control
## The loading screen (Look update 0.19.3, owner picked look B "map vista"): a shot of the map with the late
## afternoon look, the map's name, a random tip and ENTERING THE RAID. The hideout puts it up when START RAID is
## pressed; the web build can't draw while the raid loads, so it's a still picture, not a moving bar. The raid then
## puts the same screen (same tip) over its first second, while it settles (shaders, the AI's map), and fades it out.
## The pictures are made by `tools/render_loading.gd` (its header has the three views).

const PICTURE := "res://assets/textures/loading_battlegrounds.jpg"
const MAP_NAME := "Bloxov Frontlines"
## (0.40.30) Each map has its own picture and name, by its scene path (tools/render_loading.gd renders them, with
## the map's own look). Anything not listed uses Frontlines'.
const MAP_SCREENS := {
	"res://scenes/maps/riptide.tscn": ["res://assets/textures/loading_riptide.jpg", "Riptide"],
	"res://scenes/maps/park.tscn": ["res://assets/textures/loading_park.jpg", "The Park"],
	RaidMap.TRAINING: ["res://assets/textures/loading_training.jpg", "Training Yard"],
}
## How long the raid keeps it up at least (seconds, counted once the raid is drawing) and how long the fade takes.
const HOLD := 0.8
const FADE := 0.5
## (0.30.8) It then stays up until the game is drawing smoothly (SETTLE_FRAMES frames in a row, none a hitch), but
## never longer than SETTLE_MAX seconds. A hitch is a frame over SPIKE_MS and well over the usual frame.
const SETTLE_FRAMES := 12
## (a slow computer's frames are long: this many seconds of smooth ones will do too, FEW_FRAMES at least)
const SETTLE_TIME := 0.35
const FEW_FRAMES := 3
const SETTLE_MAX := 8.0
const SPIKE_MS := 45.0
## The hideout's curtain (0.30.8): the title picture, darkened, over its first frames.
const CURTAIN_PICTURE := "res://assets/textures/title_dusk.jpg"
const CURTAIN_FADE := 0.35
## (0.41.25) The longest it stays up (seconds): on a first visit, small things may still be building after that.
const CURTAIN_MAX := 5.0
## (Browser lag 2) The same where shaders are built one after another (Firefox, ShaderWarm.one_by_one): the picture would
## stand still for each of them, so they're all built behind it.
const SETTLE_MAX_SLOW := 20.0
## Gameplay tips (true for desktop and phones alike: no keys named).
const TIPS := [
	"Crouch-walking is quiet: scavs hear sprinting footsteps from much farther away.",
	"Crouching or standing still makes you harder for scavs to spot.",
	"An extract only works while it's open. Check the map for yours before the timer runs out.",
	"Searching containers takes time. Listen out while you loot.",
	"Items found in raid can be handed in for quests at the traders.",
	"Kills only count for quests if you make it out alive.",
	"Low walls, sandbags and crates can be vaulted. Jump at them.",
	"Lean round corners to shoot while showing less of yourself.",
	"Some doors need keys. The bunker and the bank vault hide the best loot.",
	"Bandages are quick, medkits heal more. Heal up in cover before you push.",
]

## The browser key remembering which Godot version this browser has built the raid's shaders for (0.29.5): until
## then the first raid takes long, so the loading screen says it's a one-time setup instead of looking stuck.
const SETUP_KEY := "bloxov_shaders_built"

## The tip picked for this load, so the raid shows the same one the hideout did.
static var tip := ""
## (0.39.32) When START RAID was pressed (Time.get_ticks_usec(), 0 = not timed): the raid's cover prints how long
## the whole load took once it lifts (in a browser: its console), so a real machine's load time can be read off.
static var started_usec := 0

## The hideout is being made a piece a frame (HideoutWorld, browsers): the curtain stays down until it's whole.
static var building := false

## Set on the raid's copy: fade out (and free its layer) once the raid has settled.
var fades := false
## The background map download (the WebPacks autoload's script: its state is static).
const WEB_PACKS := preload("res://scripts/web_packs.gd")
## The ENTERING THE RAID line (it shows the map download while START RAID waits for it, wait_for_map).
var entering: Label


## A new loading screen (picks a new tip).
static func make() -> LoadingScreen:
	tip = TIPS.pick_random()
	var screen := LoadingScreen.new()
	screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	screen.mouse_filter = Control.MOUSE_FILTER_STOP
	return screen


## The small copy of a map's loading picture, for menus (assets/textures/map_cards/, 960 x 540). Make it again when the
## loading picture changes.
static func card_of(picture: String) -> String:
	return "res://assets/textures/map_cards/" + picture.get_file().trim_prefix("loading_")


## Puts the loading screen over `raid` (a raid scene being made) and fades it once the raid has settled.
## Not on servers or headless runs.
static func cover(raid: Node) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var layer := CanvasLayer.new()
	layer.name = "LoadingCover"
	layer.layer = 100
	layer.process_mode = Node.PROCESS_MODE_ALWAYS   # (the HUD pauses the raid until the mouse is captured)
	var screen := make() if tip == "" else _again()
	screen.fades = true
	layer.add_child(screen)
	raid.add_child(layer)


static func _again() -> LoadingScreen:
	var keep := tip
	var screen := make()
	tip = keep
	return screen


func _ready() -> void:
	var picture := TextureRect.new()
	var screen_info: Array = MAP_SCREENS.get(RaidMap.path(), [PICTURE, MAP_NAME])
	# (a first visit on the web: the full-size pictures are still downloading, so the title's picture stands in)
	picture.texture = load(screen_info[0] if WEB_PACKS.has("pictures") else CURTAIN_PICTURE)
	picture.set_anchors_preset(Control.PRESET_FULL_RECT)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	add_child(picture)
	# Dark from the middle down, so the words read on any picture.
	var shade := TextureRect.new()
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	gradient.colors = PackedColorArray([Color(0.04, 0.04, 0.05, 0.0), Color(0.04, 0.04, 0.05, 0.0), Color(0.04, 0.04, 0.05, 0.92)])
	var shade_texture := GradientTexture2D.new()
	shade_texture.gradient = gradient
	shade_texture.fill_from = Vector2(0, 0)
	shade_texture.fill_to = Vector2(0, 1)
	shade.texture = shade_texture
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	add_child(shade)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	SafeArea.fit(margin)
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 64)
	margin.add_theme_constant_override("margin_bottom", 48)
	add_child(margin)
	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_END
	column.add_theme_constant_override("separation", 10)
	margin.add_child(column)
	var title := Label.new()
	title.text = String(screen_info[1]).to_upper()
	HudStyle.style_label(title, 50)
	column.add_child(title)
	var bar := ColorRect.new()
	bar.color = HudStyle.BRASS
	bar.custom_minimum_size = Vector2(380, 5)
	bar.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	column.add_child(bar)
	var tip_label := Label.new()
	tip_label.text = "TIP: " + tip if not RaidMap.training else "A practice raid. Nothing in here counts, and you can't die."
	tip_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	HudStyle.style_label(tip_label, 22, HudStyle.INK, false)
	tip_label.add_theme_font_override("font", HudStyle.tape_font())
	column.add_child(tip_label)
	if first_setup():
		var setup := Label.new()
		setup.text = "FIRST-TIME SETUP: GETTING THE GRAPHICS READY. ONLY SLOW THE FIRST TIME."
		setup.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		setup.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		HudStyle.style_label(setup, 18, HudStyle.INK, false)
		column.add_child(setup)
	entering = Label.new()
	entering.text = _entering_words()
	entering.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	HudStyle.style_label(entering, 30, HudStyle.BRASS)
	column.add_child(entering)
	if fades:
		_fade_out()


## (0.36.30) The web build downloads the map models in the background (WebPacks): if START RAID comes before
## they're all in, this waits for the rest, showing how far along it is. Returns at once when they're in.
## `groups`: only these packs (the practice yard); [] = everything a raid needs.
func wait_for_map(groups: Array[String] = []) -> void:
	ShaderWarm.hurry()   # (Firefox: the raid's shaders are built meanwhile)
	var all_here := func() -> bool: return WEB_PACKS.raid_ready() if groups.is_empty() else groups.all(WEB_PACKS.has)
	if not all_here.call():
		WEB_PACKS.pace("fast")   # (the page stops resting between pieces)
	while not all_here.call():
		if entering != null:
			entering.text = ("CONNECTION LOST, TRYING AGAIN..." if WEB_PACKS.retrying()
					else "DOWNLOADING THE %s... %d%%" % ["YARD" if RaidMap.training else "MAP", int(WEB_PACKS.progress_of(groups) * 100.0)])
		await get_tree().create_timer(0.1).timeout
	if entering != null:
		entering.text = _entering_words()
	# (two frames so the plate is drawn as it was before the game stops drawing to load the raid)
	await get_tree().process_frame
	await get_tree().process_frame


static func _entering_words() -> String:
	return "ENTERING THE RAID..." if not RaidMap.training else "ENTERING THE TRAINING YARD..."


## (0.36.35) How far RaidPrep has got the raid ready, 0 to 1.
func show_progress(done: float) -> void:
	if entering != null:
		entering.text = "LOADING THE %s... %d%%" % ["YARD" if RaidMap.training else "RAID", int(done * 100.0)]


## (Browser lag 2) The last of the raid's shaders, where they can't be built in the background (Firefox).
func show_graphics(done: float) -> void:
	if entering != null:
		entering.text = "GETTING THE GRAPHICS READY... %d%%" % int(done * 100.0)


## Back to ENTERING THE RAID for the last step, drawn before the game stops drawing to make the raid.
func entering_now() -> void:
	if entering != null:
		entering.text = _entering_words()
	await get_tree().process_frame
	await get_tree().process_frame


## Waits for the raid to settle (HOLD seconds of drawing), then fades out and frees its layer.
func _fade_out() -> void:
	var tree := get_tree()
	await settle(tree, HOLD)
	if not RaidMap.training:   # (the yard shows only a few of a raid's materials)
		setup_done()
	if started_usec != 0:
		if OS.is_debug_build():
			print("Raid load (%s): %.1f s from START RAID to playing" % [RaidMap.path().get_file().get_basename(),
				(Time.get_ticks_usec() - started_usec) / 1e6])
		started_usec = 0
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 0.0, FADE)
	await tween.finished
	tip = ""
	get_parent().queue_free()


## Waits until the game is drawing smoothly (0.30.8, owner: people lagged just after getting in): at least `at_least`
## seconds of frames, then SETTLE_FRAMES frames in a row with no hitch (a shader being built, things being set up),
## at most `at_most` seconds. A slow machine's frames are all slow, so a hitch is measured against the usual frame.
static func settle(tree: SceneTree, at_least := 0.0, at_most := SETTLE_MAX) -> void:
	for i in 3:   # (the first frames after a load take long; start the clock once frames are coming)
		await tree.process_frame
	var start := Time.get_ticks_usec()
	var last := start
	var smooth := 0
	var smooth_ms := 0.0
	var recent: Array[float] = []
	if at_most > 0.0 and ShaderWarm.one_by_one():
		at_most = maxf(at_most, SETTLE_MAX_SLOW)
	while true:
		await tree.process_frame
		var now := Time.get_ticks_usec()
		var ms := (now - last) / 1000.0
		last = now
		var usual := ms
		if not recent.is_empty():
			var sorted := recent.duplicate()
			sorted.sort()
			usual = sorted[sorted.size() / 2]
		recent.append(ms)
		if recent.size() > 20:
			recent.pop_front()
		var fine := ms < maxf(SPIKE_MS, usual * 1.6)
		smooth = smooth + 1 if fine else 0
		smooth_ms = smooth_ms + ms if fine else 0.0
		var waited := (now - start) / 1e6
		# (0.40.41) with background shader builds, frames stay smooth while things wait for their shaders unseen
		var built := ShaderWarm.pending() == 0
		if ((smooth >= SETTLE_FRAMES or (smooth >= FEW_FRAMES and smooth_ms >= SETTLE_TIME * 1000.0)) and waited >= at_least and built) or waited >= at_most:
			return


## (0.41.25) The hideout is drawn: the web page fades out its loading picture (web/seo/intro.html). Nothing elsewhere.
static func page_done() -> void:
	VisitSteps.reach(VisitSteps.HIDEOUT)
	StartupTimes.mark_hideout()
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.BLOXOV_IN && window.BLOXOV_IN()", true)


## Puts the title picture over `scene` (the hideout, as you walk in) until it draws smoothly, then fades it out.
## Not on servers or headless runs.
static func curtain(scene: Node) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var layer := CanvasLayer.new()
	layer.name = "Curtain"
	layer.layer = 100
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	var picture := TextureRect.new()
	picture.texture = load(CURTAIN_PICTURE)
	picture.set_anchors_preset(Control.PRESET_FULL_RECT)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	picture.mouse_filter = Control.MOUSE_FILTER_STOP
	picture.modulate = Color(0.45, 0.4, 0.38)   # (as dark as the title screen's shade)
	layer.add_child(picture)
	scene.add_child(layer)
	ShaderWarm.held = true   # (0.40.11: the raid's shaders wait while the curtain waits for smooth frames)
	_lift.call_deferred(layer, picture)


static func _lift(layer: CanvasLayer, picture: TextureRect) -> void:
	if not is_instance_valid(layer) or not layer.is_inside_tree():
		ShaderWarm.held = false
		page_done()
		return
	while building and is_instance_valid(layer) and layer.is_inside_tree():
		await Engine.get_main_loop().process_frame
	building = false
	if not is_instance_valid(layer) or not layer.is_inside_tree():
		ShaderWarm.held = false
		page_done()
		return
	if OS.has_feature("web"):
		await _look_round(layer)
	await settle(layer.get_tree(), 0.0, CURTAIN_MAX)
	ShaderWarm.held = false
	page_done()
	if OS.has_feature("web"):
		ShaderWarm.start_raid(Engine.get_main_loop() as SceneTree)
	WEB_PACKS.pace("gentle")   # (you're walking round now: the raid's files start downloading, gently)
	if not is_instance_valid(layer):
		return
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tween := layer.create_tween()
	tween.tween_property(picture, "modulate:a", 0.0, CURTAIN_FADE)
	tween.tween_callback(layer.queue_free)


## (Browser lag 2) Where the picture stands still while a shader is built (Firefox), turning round for the first time in the
## hideout froze it for what comes into view. So what's behind you is asked for too, behind the curtain: a tiny view each
## way, for a few frames.
static func _look_round(layer: CanvasLayer) -> void:
	var tree := layer.get_tree()
	for i in 2:   # (the engine says how this browser builds shaders once it has drawn something)
		await tree.process_frame
	if not is_instance_valid(layer) or not layer.is_inside_tree() or not ShaderWarm.one_by_one():
		return
	var camera := layer.get_viewport().get_camera_3d()
	if camera == null:
		return
	var views: Array[SubViewport] = []
	for turn in [90.0, 180.0, 270.0]:
		var view := SubViewport.new()
		view.size = Vector2i(64, 64)
		view.world_3d = layer.get_viewport().find_world_3d()
		view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		var eye := Camera3D.new()
		eye.fov = 100.0
		view.add_child(eye)
		layer.add_child(view)
		eye.global_transform = Transform3D(Basis(Vector3.UP, deg_to_rad(turn + camera.global_rotation_degrees.y)), camera.global_position)
		eye.current = true
		views.append(view)
	for i in 3:
		await tree.process_frame
	for view in views:
		if is_instance_valid(view):
			view.queue_free()


## True in a browser that hasn't loaded a raid on this Godot version yet (its shaders aren't built and kept yet).
static func first_setup() -> bool:
	if not OS.has_feature("web"):
		return false
	var seen = JavaScriptBridge.eval("(function () { try { return localStorage.getItem('%s') || '' } catch (e) { return '' } })()" % SETUP_KEY, true)
	return str(seen) != _engine_version()


static func setup_done() -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("try { localStorage.setItem('%s', '%s') } catch (e) {}" % [SETUP_KEY, _engine_version()], true)


static func _engine_version() -> String:
	return Engine.get_version_info().string
