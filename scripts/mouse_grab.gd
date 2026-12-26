class_name MouseGrab
extends Node
## Takes the mouse for looking round, without asking (owner, 2026-12-26: "get rid of the click to look around feature").
## The hideout and the raid's HUD each have one. They say when the game should have the mouse (`wanted`), and this takes it.
##
## Desktop: at once, whenever the window has focus. There is never a message.
## Browser: a page only gets the mouse if the player has just pressed a key or clicked, or if the page itself was the last to
## let go of it (opening a menu does that, so closing one gets it back). For about a second after Escape it's refused.
## So: one try with no press, then any key or click does it. `hint_due` is the last resort, for when nothing was pressed.
## Escape in a browser frees the mouse, sometimes without the game hearing the key: that counts as the key here.
## Phones and touch: nothing, there is no mouse to take.

## Tries again this often (msec), for this long after a key or click (longer than the browser's wait after Escape).
const RETRY := 200
const KEEP_TRYING := 2500
## The browser message waits this long (msec): usually the mouse is ours by then.
const HINT_AFTER := 700
## Escape or another window? The browser frees the mouse a moment before the page knows it lost focus (msec).
const LOST_WAIT := 150

## Should the game have the mouse now? (returns bool)
var wanted: Callable
## Browser: the mouse is wanted, and it takes a key or a click to get it.
var hint_due := false
## How far the mouse moved (pixels) while we wanted it and didn't have it.
var moved := 0.0

var _wanting_since := -1
var _try_until := 0
var _next_try := 0
var _tried := false
var _had := false
var _lost_at := -1
var _escape_at := -10000


func _init(when: Callable) -> void:
	wanted = when
	name = "MouseGrab"
	process_mode = Node.PROCESS_MODE_ALWAYS   # (a raid waiting for the mouse is paused)


static func has_mouse() -> bool:
	return Input.mouse_mode == Input.MOUSE_MODE_CAPTURED


## Is there a mouse to take at all? (not on phones, with touch controls on, or with no screen)
static func can_take() -> bool:
	return not GameSettings.is_phone() and not TouchInput.active and DisplayServer.get_name() != "headless"


func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		if _wanting_since >= 0:
			moved += event.screen_relative.length()
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_ESCAPE:
			_escape_at = Time.get_ticks_msec()   # (never counts as a press for the browser)
			_try_until = 0
		else:
			_pressed()


## (clicks on a button are the button's: taking the mouse then would lose the click)
func _unhandled_input(event: InputEvent) -> void:
	if Keybinds.is_click(event):
		_pressed()


func _pressed() -> void:
	_try_until = Time.get_ticks_msec() + KEEP_TRYING


func _process(_delta: float) -> void:
	var now := Time.get_ticks_msec()
	var web := OS.has_feature("web")
	var want: bool = can_take() and wanted.call()
	var has := has_mouse()
	if not want or has:
		_wanting_since = -1
		_tried = false
		_lost_at = -1
		_had = want and has
		hint_due = false
		moved = 0.0
		return
	if _wanting_since < 0:
		_wanting_since = now
	if not web:
		if DisplayServer.window_is_focused():
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		return
	if _had:   # (we had it and nobody here let go: Escape, or the player went to another window)
		_had = false
		_tried = true
		_try_until = 0   # (a key from just before must not take it straight back)
		_lost_at = now
	if _lost_at >= 0 and now - _lost_at >= LOST_WAIT:
		var real_key := _escape_at >= _lost_at - 300
		_lost_at = -1
		if not real_key and JavaScriptBridge.eval("document.hasFocus()", true):
			_send_escape()
			return
	hint_due = now - _wanting_since > HINT_AFTER
	# (not with Escape still down: its key repeats would free the mouse again)
	if now < _next_try or Input.is_physical_key_pressed(KEY_ESCAPE):
		return
	if not _tried or now < _try_until:
		_tried = true
		_next_try = now + RETRY
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _send_escape() -> void:
	for down: bool in [true, false]:
		var key := InputEventKey.new()
		key.physical_keycode = KEY_ESCAPE
		key.keycode = KEY_ESCAPE
		key.pressed = down
		Input.parse_input_event(key)
