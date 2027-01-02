class_name StartupTimes
extends CanvasLayer
## What's still loading while you're in the hideout, and how long the start took (0.40.11). The small line in the bottom
## corner is there only while a browser downloads the raid's maps (WebPacks), and says you can play meanwhile: it used to
## be "RAID GETTING READY 65%" with a row of load times, which read as if the game weren't ready (owner, 2027-01-02: "so
## misleading to load in and then have more loading"). Shaders still building are never mentioned: nothing waits for them.
## The load times (`line`, seconds from opening the page: downloaded = the page's own download bar, game files = the game
## started, in the hideout = you can see it, hideout look / raid look = shaders, raid files = the map downloads) are on F3
## in the hideout (StartReport). Looks only; never on servers or headless runs (nothing is added there to show).

const WEB_PACKS := preload("res://scripts/web_packs.gd")
## The download is mentioned once it has taken this long (seconds): on a later visit it's only a moment.
const SHOW_AFTER := 4.0
## Seconds "RAIDS ARE READY" stays up once everything is in, before the line fades.
const READY_HOLD := 6.0

## Seconds from opening the page (or starting the game) to each part being ready, in the order they're shown.
static var marks := {}
## Seconds from opening the page to the engine's clock starting (the web page's download and start-up).
static var _page_offset := -1.0
static var _all_done_usec := 0

var _label: Label
var _waited := 0.0
var _ready_for := 0.0


## Called once the title screen is up: the game's files are in and it's running.
static func mark_started() -> void:
	if _page_offset < 0.0:
		_page_offset = 0.0
		if OS.has_feature("web"):
			var page_ms = JavaScriptBridge.eval("performance.now()", true)
			if page_ms is float or page_ms is int:
				_page_offset = maxf(0.0, float(page_ms) / 1000.0 - Time.get_ticks_msec() / 1000.0)
			var in_ms = JavaScriptBridge.eval("window.BLOXOV_FILES_IN || 0", true)   # (the page: everything downloaded)
			if (in_ms is float or in_ms is int) and in_ms > 0:
				marks["downloaded"] = float(in_ms) / 1000.0
	_mark("game files")


static func _now() -> float:
	return maxf(_page_offset, 0.0) + Time.get_ticks_msec() / 1000.0


static func _mark(part: String) -> void:
	if not marks.has(part):
		marks[part] = _now()


## You can see the hideout (LoadingScreen.page_done).
static func mark_hideout() -> void:
	_mark("in the hideout")


## Notes any part that has just finished. True once all of them have.
static func check() -> bool:
	if ShaderWarm.is_ready():
		_mark("hideout look")
	if ShaderWarm.is_done():
		_mark("raid look")
	if WEB_PACKS.raid_ready():
		_mark("raid files")
	var done := marks.has_all(["game files", "hideout look", "raid look", "raid files"])
	if done and _all_done_usec == 0:
		_all_done_usec = Time.get_ticks_usec()
		if OS.is_debug_build():
			print("Startup times: %s" % line())
	return done


## The load times: "game files 8.9 s · hideout look 12.0 s · raid look 33.2 s · raid files 35.1 s" (each from opening the page).
static func line() -> String:
	var parts: PackedStringArray = []
	for part: String in ["downloaded", "game files", "in the hideout", "hideout look", "raid look", "raid files"]:
		if marks.has(part):
			parts.append("%s %.1f s" % [part, marks[part]])
	return "LOAD TIMES: " + " · ".join(parts)


func _ready() -> void:
	layer = 3
	process_mode = Node.PROCESS_MODE_ALWAYS
	if DisplayServer.get_name() == "headless":
		return
	_label = Label.new()
	_label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT, Control.PRESET_MODE_KEEP_SIZE, 12)
	_label.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.visible = false
	HudStyle.style_label(_label, 16, HudStyle.INK)
	add_child(_label)
	SafeArea.fit(_label)


func _process(delta: float) -> void:
	if _label == null:
		set_process(false)
		return
	var done := check()
	if WEB_PACKS.all_in():
		# (only said to someone who saw it downloading)
		_ready_for += delta
		_label.text = "RAIDS ARE READY"
		_label.modulate.a = clampf(READY_HOLD + 1.0 - _ready_for, 0.0, 1.0)
		if done and (not _label.visible or _ready_for > READY_HOLD + 1.0):
			set_process(false)
		return
	_waited += delta
	if _waited >= SHOW_AFTER:
		_label.visible = true
		_label.text = words(WEB_PACKS.progress())


static func words(done: float) -> String:
	return "YOU CAN PLAY NOW. RAID MAPS ARE DOWNLOADING IN THE BACKGROUND: %d%%" % int(done * 100.0)
