class_name ShaderWarm
extends Node
## Builds the raid's and the hideout's shaders ahead of time (0.29.5, owner: "i just want the first time you load
## into raid not to take so long, it took like 30 seconds first time").
## A browser builds a shader the first time something using it is drawn, and keeps it for next time. With nothing
## kept yet (a first visit, or after a Godot update changed every shader) the first raid built ~220 of them while it
## loaded. This draws one stand-in per shader (listed by tools/gen_shader_warm.gd in assets/warm/) in tiny hidden
## views, so the raid and the hideout find them built. Looks only; never on servers or headless runs.
## 0.30.8 (owner: "people keep lagging when entering the game, in the hideout, and in raid"): it runs behind the title
## screen's loading bar now, as fast as the machine builds them, instead of one a frame while you were already
## clicking round the title screen and walking the hideout. And each list is drawn the way it's really lit: a shader is
## built again for different light, so the hideout's (no sun) were built for the raid's sunlight and the hideout built
## them all over again as you walked in, and on LOW graphics (no sun shadows) the raid's were built for shadows.
## 0.34.13 (owner: "its the getting ready that takes a long time"): the hideout's come first now, so the title screen
## only waits for those (a few seconds) and the raid's finish behind the buttons. Leaving the title stops the rest:
## the hideout and the raid build whatever's left themselves, as before.
## 0.40.11 (owner: "load in instantly, where u can kinda mess around (maybe in the hideout?) while everything is
## loading"): nothing waits for it any more. PLAY is up straight away; leaving the title drops the hideout's stand-ins
## that are left (the hideout builds its own as it draws), and the raid's carry on in the hideout: gently while you walk
## round (one now and then, when frames are quick), at full speed while a menu is up (a still screen hides the
## hitches), and not at all while the hideout's curtain is up. START RAID stops it (the raid builds whatever's left).
## 0.40.22 (owner: "when I'm in the website, it lags everything out of my browser while I was downloading stuff"):
## gentle everywhere now, the title and menus too. A browser builds shaders in its graphics process, which every tab
## and the browser itself share, so building many at once froze the whole browser, not just the game. One stand-in
## at most every few frames, and only after a quick frame.
## 0.40.41 (owner: "if you press play and start doing stuff while it's loading... your game is just dead"): measured on
## the owner's PC (Windows, RTX 4060 Ti), each shader froze the whole game for 0.6-1.2 s however gently they were
## spaced, because Godot waited for the browser to finish each one. Our web engine now lets the browser build them on
## its own threads (tools/web_engine/async_shaders.patch) and skips drawing a thing until its shader is in. With that
## engine (`background_builds()`), stand-ins start several builds at once (up to MAX_PENDING waiting) without any
## pauses, and are kept (hidden) afterwards so their shaders stay built for the real things that share them.
## Browser lag 2 (2026-12-30, a playtester on Firefox: "his game is super laggy and it's freezing" while the raid's files
## load). Firefox can't say when a shader is done (no KHR_parallel_shader_compile), so all of the above was off there: each
## raid shader stopped the whole game while you walked the hideout, and every shader was built in four versions, not one or
## two. Our engine now asks in a way that never makes the game wait, but Firefox still builds them one after another in the
## process that draws the game, so the picture stands still for each. So there (`one_by_one()`) the raid's are built only
## where that can't be felt: while you stand still, and behind the loading screen (`finish`), unless they're quick.

## Quick start (owner, 2027-01-02: over a minute on a Surface): on the web this starts once you're in the hideout, with the
## raid's list alone (`start_raid`), its materials loaded one a frame. And a computer that draws slowly has fewer builds
## going at once: the browser builds them on the same chip and processor the game needs.

const RAID_LIST := "res://assets/warm/raid_warm.tscn"
const HIDEOUT_LIST := "res://assets/warm/hideout_warm.tscn"
## Built in this order: the title screen waits for the hideout's, then PLAY comes up while the raid's follow.
const LISTS := [HIDEOUT_LIST, RAID_LIST]
## Frames should take about this long while it builds (ms): it draws more stand-ins a frame while frames are quicker,
## fewer while slower, so the loading bar keeps moving.
const TARGET_MS := 90.0
const MAX_PER_FRAME := 16

static var _running: ShaderWarm
static var _done := false
## True once the lists above have been queued (the hideout's are queued first, then the raid's).
static var _started := false
## How many stand-ins the hideout's share has: once that many are drawn, the title screen can come up.
static var _ready_total := 0
static var _total := 0
static var _drawn := 0
## (0.40.11) True while you walk round the hideout: one stand-in at most every few frames, and only after a quick frame.
static var gentle := true
## (0.40.11) True while the hideout's curtain waits for smooth frames: nothing is drawn.
static var held := false
## Frames between stand-ins while gentle, and the slowest frame (ms) that lets one through.
const GENTLE_EVERY := 3
const GENTLE_MAX_MS := 40.0
## (0.40.41, background builds) Most shaders the browser builds at once, and most stand-ins started a frame.
const MAX_PENDING := 8
const ASYNC_PER_FRAME := 4
## Where frames usually take longer than this (ms), this many at once instead.
const SLOW_MS := 30.0
const SLOW_PENDING := 2
## One at a time (Firefox): how long nothing may have been pressed or moved before the next one starts (s), and the time a
## shader takes (ms) that is quick enough to build them anyway.
const STILL_FOR := 1.5
const QUICK_MS := 15.0
## START RAID waits at most this long for the rest (s), and has this many going at once.
const FINISH_MAX := 20.0
const FINISH_PENDING := 3
## -1 = not asked yet, 0 = the engine waits for each shader, 1 = the browser builds them in the background, 2 = in the
## background too, but one after another in the process that draws the game (Firefox).
static var _async := -1
## One at a time: START RAID's loading screen is up, so they're all built now.
static var _finishing := false

## Only the raid's list: you're in the hideout already.
var _raid_only := false
## What the raid's list uses, still to load (one a frame), and what has been.
var _to_load: Array[String] = []
var _loaded: Array[Resource] = []
var _queue: Array[GeometryInstance3D] = []
var _shown: Array[GeometryInstance3D] = []
var _per_frame := 1
var _last_usec := 0
var _hideout_view: Node
var _gentle_wait := 0
## The usual frame time here (ms), from frames that drew no stand-in: a slow computer's frames are all over the
## limit above, so a frame about as quick as usual lets one through too.
var _usual_ms := 16.0
## (0.40.41) Stand-ins already drawn, kept so their shaders stay built (background builds only).
var _kept: Array[GeometryInstance3D] = []
## One at a time: seconds since anything was pressed or moved, and how long a shader takes here (ms, -1 = not known).
var _still := 0.0
var _each_ms := -1.0


## Starts building (once per game session; later calls do nothing).
static func start(tree: SceneTree) -> void:
	if _done or _running != null or tree == null:
		return
	if DisplayServer.get_name() == "headless":
		_done = true
		return
	_running = ShaderWarm.new()
	_running.name = "ShaderWarm"
	tree.root.add_child.call_deferred(_running)


## The same for the raid's alone: the web build, once the hideout is up.
static func start_raid(tree: SceneTree) -> void:
	var was := _running
	start(tree)
	if _running != null and _running != was:
		_running._raid_only = true


## Leaving the title for the hideout (0.40.11): the hideout's stand-ins still waiting are dropped (the hideout builds its
## own shaders as it draws them), so only the raid's are left to build in there.
static func skip_hideout() -> void:
	if _running == null or _running._hideout_view == null:
		return
	var view := _running._hideout_view
	var kept: Array[GeometryInstance3D] = []
	for node in _running._queue:
		if view.is_ancestor_of(node):
			_drawn += 1
			node.queue_free()
		else:
			kept.append(node)
	_running._queue = kept


## Stops (leaving the title: the hideout and the raid build whatever's left themselves).
static func stop() -> void:
	if _running != null:
		if background_builds():
			_running._finish()   # (keeps what's built: the raid's things share those shaders)
		else:
			_running.queue_free()
		_running = null


## (0.40.41) True when the browser builds shaders in the background (our web engine, a browser that can): nothing
## freezes while one builds, the thing using it just isn't drawn until it's in.
static func background_builds() -> bool:
	if _async < 0:
		if not OS.has_feature("web"):
			_async = 0
		else:
			# (-1: not known yet, the engine says once it builds its first 3D shader; a stock engine never does, so
			# not seen by the time the game draws its first 3D view means no)
			var on = JavaScriptBridge.eval("globalThis.BLOXOV_SHADERS ? Number(globalThis.BLOXOV_SHADERS.async) : -1", true)
			var said := int(on) if (on is int or on is float) else -1
			if said < 0 and Engine.get_frames_drawn() < 30:
				return false
			_async = clampi(said, 0, 2)
	return _async >= 1


## The browser builds shaders one after another where it draws the game (Firefox): the picture stops for each.
static func one_by_one() -> bool:
	return background_builds() and _async == 2


## START RAID, one at a time only: builds the raid's shaders behind the loading screen, alongside its other work (`finish`
## then waits for what's left).
static func hurry() -> void:
	_finishing = one_by_one()


## Waits until they're all built, FINISH_MAX at most. `progress` gets 0..1.
static func finish(tree: SceneTree, progress := Callable()) -> void:
	hurry()
	if not _finishing or _running == null:
		return
	var from := _drawn
	var start := Time.get_ticks_msec()
	while _running != null and not _done and Time.get_ticks_msec() - start < FINISH_MAX * 1000.0:
		if progress.is_valid():
			progress.call(float(_drawn - from) / maxi(_total - from, 1))
		await tree.process_frame
	_finishing = false


## (0.40.41) How many shaders the browser is still building in the background (0 without background builds).
static func pending() -> int:
	if not background_builds():
		return 0
	var n = JavaScriptBridge.eval("globalThis.BLOXOV_SHADERS ? globalThis.BLOXOV_SHADERS.pending : 0", true)
	return int(n) if (n is int or n is float) else 0


static func is_done() -> bool:
	return _done


## True once the hideout's shaders are built: what the title screen waits for before showing PLAY (0.34.13). The
## raid's keep building behind the buttons.
static func is_ready() -> bool:
	return _done or (_started and _drawn >= _ready_total)


## How far along the hideout's share is, 0-1 (1 once it's built, or when there's nothing to build).
static func ready_progress() -> float:
	if _done or (_started and _ready_total == 0):
		return 1.0
	return 0.0 if not _started else clampf(float(_drawn) / _ready_total, 0.0, 1.0)


## How far along it is, 0-1 (1 once done, or when there's nothing to build).
static func progress() -> float:
	if _done:
		return 1.0
	return 0.0 if _total == 0 else clampf(float(_drawn) / _total, 0.0, 1.0)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().root.window_input.connect(_on_input)
	if _raid_only:
		for path in ResourceLoader.get_dependencies(RAID_LIST):
			_to_load.append(path.get_slice("::", 2) if path.contains("::") else path)
		return
	_add_hideout()
	_add_raid()


func _add_hideout() -> void:
	# The hideout first (0.34.13): the title screen waits only for these, so PLAY comes up in a few seconds. Its
	# light: underground, no sun (Look.hideout_environment).
	var hideout := _view("Hideout")
	_hideout_view = hideout
	(hideout.get_node("WorldEnvironment") as WorldEnvironment).environment = Look.hideout_environment()
	_add_list(hideout, HIDEOUT_LIST)
	_ready_total = _queue.size()


func _add_raid() -> void:
	# The raid: its look and its sun, with the graphics setting's shadows (main.tscn's Sun).
	var raid := _view("Raid")
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	raid.add_child(sun)
	Look.apply(raid)   # (its light, and GameSettings.shadows_on for the sun)
	_add_list(raid, RAID_LIST)
	_total = _queue.size()
	_started = true
	_last_usec = Time.get_ticks_usec()


## A tiny hidden view of its own world; returns the node to put things in.
func _view(view_name: String) -> Node3D:
	var view := SubViewport.new()
	view.name = view_name
	view.size = Vector2i(64, 64)
	view.own_world_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(view)
	var world := Node3D.new()
	world.name = "World"
	view.add_child(world)
	var environment := WorldEnvironment.new()
	environment.name = "WorldEnvironment"
	world.add_child(environment)
	var camera := Camera3D.new()
	camera.current = true
	world.add_child(camera)
	return world


func _add_list(world: Node3D, path: String) -> void:
	var scene := load(path) as PackedScene
	if scene == null:
		return
	var list := scene.instantiate()
	world.add_child(list)
	for child in list.get_children():
		if child is GeometryInstance3D:
			child.visible = false
			child.position = Vector3(0, 0, -3)
			_queue.append(child)


## (The window hears everything first: a menu or the player may take an event before it gets to `_input` here.)
func _on_input(event: InputEvent) -> void:
	if event is InputEventKey or event is InputEventMouse or event is InputEventScreenTouch or event is InputEventScreenDrag \
			or event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.2):
		_still = 0.0


## One at a time: whether the next may start. The ones the hideout itself needed say how long one takes here.
func _may_build() -> bool:
	if _finishing:
		return true
	if _each_ms < 0.0:
		var ms = JavaScriptBridge.eval("globalThis.BLOXOV_SHADERS && globalThis.BLOXOV_SHADERS.waits ? globalThis.BLOXOV_SHADERS.waited / globalThis.BLOXOV_SHADERS.waits : 1000", true)
		_each_ms = float(ms) if (ms is float or ms is int) else 1000.0
	return _still >= STILL_FOR or _each_ms <= QUICK_MS


func _process(delta: float) -> void:
	if not _started:
		if held:
			return
		if not _to_load.is_empty():
			var path: String = _to_load.pop_back()
			if ResourceLoader.exists(path):
				_loaded.append(load(path))
			return
		_add_raid()
		_loaded.clear()   # (the list has them now)
		return
	_still = 0.0 if held or Input.is_anything_pressed() else _still + delta   # (held: you're only just walking in)
	# (the last frame's time includes building the shaders drawn in it)
	var now := Time.get_ticks_usec()
	var frame_ms := (now - _last_usec) / 1000.0
	_last_usec = now
	if frame_ms < TARGET_MS * 0.6:
		_per_frame = mini(_per_frame * 2, MAX_PER_FRAME)
	elif frame_ms > TARGET_MS * 1.6:
		_per_frame = maxi(_per_frame / 2, 1)
	var keep := background_builds()
	for node in _shown:
		if keep:
			node.visible = false
			_kept.append(node)
		else:
			node.queue_free()
	_drawn += _shown.size()
	_shown.clear()
	if _queue.is_empty():
		if keep and pending() > 0:
			return   # (the browser is still building the last ones)
		_done = true
		_running = null
		LoadingScreen.setup_done()   # (the browser has every shader built now; 0.40.11: was the title screen's job)
		if keep:
			_finish()
		else:
			queue_free()
		return
	if held:
		return
	if keep:
		# (0.40.41) Starting a build costs next to nothing here; only how many the browser builds at once is limited.
		_usual_ms = lerpf(_usual_ms, minf(frame_ms, 200.0), 0.1)
		var quick_enough := _usual_ms <= SLOW_MS
		var room := mini(ASYNC_PER_FRAME, (MAX_PENDING if quick_enough else SLOW_PENDING) - pending())
		if one_by_one():
			room = 0 if not _may_build() else 1 if pending() < (FINISH_PENDING if _finishing else 1) else 0
		for i in mini(room, _queue.size()):
			var node: GeometryInstance3D = _queue.pop_front()
			node.visible = true
			_shown.append(node)
		return
	var count := _per_frame
	if gentle:
		_gentle_wait -= 1
		var quick := frame_ms <= maxf(GENTLE_MAX_MS, _usual_ms * 1.25)
		if _gentle_wait > 0 or not quick:
			if _gentle_wait < GENTLE_EVERY - 1:   # (not the frame right after one was drawn: that one paid for it)
				_usual_ms = lerpf(_usual_ms, frame_ms, 0.1)
			return
		_gentle_wait = GENTLE_EVERY
		count = 1
	for i in mini(count, _queue.size()):
		var node: GeometryInstance3D = _queue.pop_front()
		node.visible = true
		_shown.append(node)


## (0.40.41, background builds) Done or stopped: the stand-ins still waiting are dropped (the hideout and the raid
## build their own as they draw), the drawn ones stay so their shaders stay built, and the hidden views stop drawing.
func _finish() -> void:
	for node in _queue:
		node.queue_free()
	_queue.clear()
	for node in _shown:
		node.visible = false
		_kept.append(node)
	_shown.clear()
	set_process(false)
	for view in get_children():
		if view is SubViewport:
			(view as SubViewport).render_target_update_mode = SubViewport.UPDATE_DISABLED
