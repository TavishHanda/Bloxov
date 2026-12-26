class_name StartupTimes
extends CanvasLayer
## How long the game took to get ready, and how close the raid is (0.40.11, owner: "it takes like 45 seconds to a
## minute to load and u cant do anything"). PLAY no longer waits for anything, so this small line in the bottom corner
## of the title screen and the hideout is the only sign of what's still loading: "RAID GETTING READY 64%" while the
## raid's shaders build (ShaderWarm) and its map files download (WebPacks), then "RAID READY" for a few seconds.
## Under it, in grey, the seconds each part took from opening the page (game files = the page's own download bar,
## hideout look / raid look = shaders, raid files = the map downloads), so a screenshot of it says what's slow on that
## computer. Looks only; never on servers or headless runs (nothing is added there to show).

const WEB_PACKS := preload("res://scripts/web_packs.gd")
## Seconds "RAID READY" stays up once everything is in, before the line fades.
const READY_HOLD := 6.0

## Seconds from opening the page (or starting the game) to each part being ready, in the order they're shown.
static var marks := {}
## Seconds from opening the page to the engine's clock starting (the web page's download and start-up).
static var _page_offset := -1.0
static var _all_done_usec := 0

var _label: Label
var _times: Label


## Called once the title screen is up: the game's files are in and it's running.
static func mark_started() -> void:
	if _page_offset < 0.0:
		_page_offset = 0.0
		if OS.has_feature("web"):
			var page_ms = JavaScriptBridge.eval("performance.now()", true)
			if page_ms is float or page_ms is int:
				_page_offset = maxf(0.0, float(page_ms) / 1000.0 - Time.get_ticks_msec() / 1000.0)
	_mark("game files")


static func _now() -> float:
	return maxf(_page_offset, 0.0) + Time.get_ticks_msec() / 1000.0


static func _mark(part: String) -> void:
	if not marks.has(part):
		marks[part] = _now()


## Notes any part that has just finished. True once all of them have.
static func check() -> bool:
	if ShaderWarm.is_ready():
		_mark("hideout look")
	if ShaderWarm.is_done():
		_mark("raid look")
	if WEB_PACKS.raid_ready():
		_mark("raid files")
	var done := marks.size() >= 4
	if done and _all_done_usec == 0:
		_all_done_usec = Time.get_ticks_usec()
		if OS.is_debug_build():
			print("Startup times: %s" % line())
	return done


## How far along the raid is, 0-1: its shaders and its map files, half each.
static func raid_progress() -> float:
	return 0.5 * ShaderWarm.progress() + 0.5 * WEB_PACKS.progress()


## The grey line: "game files 8.9 s · hideout look 12.0 s · raid look 33.2 s · raid files 35.1 s" (each from opening the page).
static func line() -> String:
	var parts: PackedStringArray = []
	for part: String in ["game files", "hideout look", "raid look", "raid files"]:
		if marks.has(part):
			parts.append("%s %.1f s" % [part, marks[part]])
	return "LOAD TIMES: " + " · ".join(parts)


func _ready() -> void:
	layer = 3
	process_mode = Node.PROCESS_MODE_ALWAYS
	if DisplayServer.get_name() == "headless":
		return
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT, Control.PRESET_MODE_KEEP_SIZE, 12)
	box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	SafeArea.fit(box)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 2)
	add_child(box)
	_label = Label.new()
	HudStyle.style_label(_label, 16, HudStyle.INK)
	box.add_child(_label)
	_times = Label.new()
	HudStyle.style_label(_times, 13, HudStyle.INK, false)
	_times.modulate = Color(1, 1, 1, 0.6)
	box.add_child(_times)
	_refresh()


func _process(_delta: float) -> void:
	if _label != null:
		_refresh()


func _refresh() -> void:
	var done := check()
	_times.text = line()
	if not done:
		_label.text = "RAID GETTING READY %d%%" % int(raid_progress() * 100.0)
		return
	_label.text = "RAID READY"
	var since := (Time.get_ticks_usec() - _all_done_usec) / 1e6
	# (fades a second after the hold; a scene opened long after it's all done shows nothing)
	(_label.get_parent() as Control).modulate.a = clampf(READY_HOLD + 1.0 - since, 0.0, 1.0)
	if since > READY_HOLD + 1.0:
		set_process(false)
