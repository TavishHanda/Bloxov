class_name StartReport
extends CanvasLayer
## F3 in the hideout: what this browser and computer made of the start, so a player's screenshot can say what "it lags"
## was (a playtester's lag in Opera, 2026-12-30, couldn't be told from what they wrote): the graphics chip really used
## (or that the browser draws without one), the graphics setting, whether shaders build in the background, the load times,
## and the longest freezes since the game started, with when they were and if the menu was open.
## It is only ever shown on this screen, and only after F3: nothing is saved or sent (docs/STORE_RULES.md).

## A frame that took longer than this (ms) counts as a freeze.
const FREEZE_MS := 100.0
const KEEP := 5
const REFRESH := 0.5
## Drawing without a graphics chip, as browsers name it (hardware acceleration off or blocked).
const SOFTWARE := ["swiftshader", "llvmpipe", "basic render", "software"]

## The longest freezes: {"ms", "at" (seconds since the game started), "menu" (it was open)}, longest first.
static var freezes: Array[Dictionary] = []
static var count := 0
static var total_ms := 0.0

var world: HideoutWorld
var _label: Label
var _last := 0
var _was_there := false
var _wait := 0.0
var _chip := ""
var _system := ""


func _init(owner_world: HideoutWorld) -> void:
	world = owner_world
	name = "StartReport"
	layer = 90
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	_label = Label.new()
	_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT, Control.PRESET_MODE_KEEP_SIZE, 14)
	_label.grow_vertical = Control.GROW_DIRECTION_BOTH
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	HudStyle.style_label(_label, 20)
	var plate := StyleBoxFlat.new()
	plate.bg_color = Color(HudStyle.DEEP, 0.85)
	plate.set_content_margin_all(10)
	_label.add_theme_stylebox_override("normal", plate)
	_label.visible = false
	add_child(_label)


## Notes a frame of `ms` that ended `at` seconds after the game started.
static func note(ms: float, at: float, menu_open: bool) -> void:
	if ms < FREEZE_MS:
		return
	count += 1
	total_ms += ms
	freezes.append({"ms": ms, "at": at, "menu": menu_open})
	freezes.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["ms"] > b["ms"])
	if freezes.size() > KEEP:
		freezes.resize(KEEP)


func _process(delta: float) -> void:
	var now := Time.get_ticks_usec()
	var there := get_window().has_focus()   # (another tab or window on top: the browser stops the game, no freeze)
	if _last != 0 and there and _was_there:
		note((now - _last) / 1000.0, now / 1e6, world.menu_open())
	_last = now
	_was_there = there
	if not _label.visible:
		return
	_wait -= delta
	if _wait <= 0.0:
		_wait = REFRESH
		_label.text = text()


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo and key.physical_keycode == KEY_F3:
		_label.visible = not _label.visible
		_wait = 0.0
		get_viewport().set_input_as_handled()


func text() -> String:
	if _chip == "":
		_chip = chip()
		_system = system()
	var lines: PackedStringArray = ["BLOXOV %s   %s" % [ProjectSettings.get_setting("application/config/version", ""), _system]]
	lines.append("Graphics: " + _chip)
	if is_software(_chip):
		lines.append("DRAWN WITHOUT A GRAPHICS CHIP: turn on hardware acceleration in the browser's settings")
	lines.append("Setting: %s   %d FPS now   %d x %d" % [GameSettings.GRAPHICS_NAMES[GameSettings.graphics],
		int(Engine.get_frames_per_second()), get_window().size.x, get_window().size.y])
	if OS.has_feature("web"):
		lines.append("Shaders in the background: %s   waiting: %d" % [
			"one at a time" if ShaderWarm.one_by_one() else "yes" if ShaderWarm.background_builds() else "NO", ShaderWarm.pending()])
	lines.append(StartupTimes.line())
	lines.append("Freezes over %.1f s: %d, %.1f s in all" % [FREEZE_MS / 1000.0, count, total_ms / 1000.0])
	for freeze: Dictionary in freezes:
		lines.append("   %.1f s long, %d s in%s" % [freeze["ms"] / 1000.0, int(freeze["at"]), ", menu open" if freeze["menu"] else ""])
	lines.append("F3 hides this. It stays on your screen: nothing is sent.")
	return "\n".join(lines)


static func is_software(chip_name: String) -> bool:
	var low := chip_name.to_lower()
	return SOFTWARE.any(func(word: String) -> bool: return low.contains(word))


## The graphics chip (a browser gives Godot only "WebKit WebGL": its own page may ask for the real name).
static func chip() -> String:
	if OS.has_feature("web"):
		var said = JavaScriptBridge.eval("""(function () { try {
			var gl = document.getElementById('canvas').getContext('webgl2'), info = gl.getExtension('WEBGL_debug_renderer_info');
			return String(gl.getParameter(info ? info.UNMASKED_RENDERER_WEBGL : gl.RENDERER));
		} catch (e) { return ''; } })()""", true)
		if said is String and said != "":
			return said
	return RenderingServer.get_video_adapter_name()


## The browser, or the system off the web.
static func system() -> String:
	if not OS.has_feature("web"):
		return OS.get_name()
	var said = JavaScriptBridge.eval("""(function () { try {
		var ua = navigator.userAgent, m = ua.match(/(OPR|Edg|Firefox)\\/([0-9]+)/) || ua.match(/(Chrome)\\/([0-9]+)/) || ua.match(/(Version)\\/([0-9]+)/);
		var name = {OPR: 'Opera', Edg: 'Edge', Version: 'Safari'};
		return (m ? (name[m[1]] || m[1]) + ' ' + m[2] : 'browser') + (/Windows/.test(ua) ? ', Windows' : /Mac/.test(ua) ? ', Mac' : '');
	} catch (e) { return 'browser'; } })()""", true)
	return str(said)
