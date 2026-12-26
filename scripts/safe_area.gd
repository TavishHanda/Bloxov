class_name SafeArea
extends Node
## Keeps buttons and readouts clear of a phone's camera notch and rounded corners (0.41.85). `side` is how far to stay
## in from the left and right edges, in the game's own pixels: 0 everywhere but the phone apps. The same on both sides,
## so nothing moves when the phone is turned round. Pictures and full-screen drawing still reach the edges.

const CHECK_EVERY := 2.0   # (seconds; a phone may only know its notch a moment after the game starts)

static var side := 0.0
static var _fitted: Array[WeakRef] = []


## Phones only (PhoneApp.start): measure now, when the screen changes, and now and then.
static func start(tree: SceneTree) -> void:
	var node := SafeArea.new()
	node.name = "SafeArea"
	var timer := Timer.new()
	timer.wait_time = CHECK_EVERY
	timer.autostart = true
	timer.ignore_time_scale = true
	timer.process_mode = Node.PROCESS_MODE_ALWAYS
	timer.timeout.connect(node.measure)
	node.add_child(timer)
	tree.root.size_changed.connect(node.measure)
	tree.root.add_child.call_deferred(node)
	set_side(side_for(DisplayServer.get_display_safe_area(), _window(), tree.root.get_visible_rect().size.x))


func measure() -> void:
	set_side(side_for(DisplayServer.get_display_safe_area(), _window(), get_viewport().get_visible_rect().size.x))


static func _window() -> Rect2i:
	return Rect2i(DisplayServer.window_get_position(), DisplayServer.window_get_size())


## The larger of the two side notches, as the game's pixels. `safe` and `window` are in screen pixels, `view_width` is
## how wide the game draws. A silly answer from the phone (no size, or a third of the screen) counts as no notch.
static func side_for(safe: Rect2i, window: Rect2i, view_width: float) -> float:
	if safe.size.x <= 0 or window.size.x <= 0:
		return 0.0
	var widest := maxi(safe.position.x - window.position.x, window.end.x - safe.end.x)
	if widest <= 0 or widest > window.size.x / 3:
		return 0.0
	return ceilf(widest * view_width / window.size.x)


static func set_side(pixels: float) -> void:
	if is_equal_approx(pixels, side):
		return
	side = pixels
	for i in range(_fitted.size() - 1, -1, -1):
		var control := _fitted[i].get_ref() as Control
		if control == null:
			_fitted.remove_at(i)
		else:
			_move(control)


## Keeps `control` clear of the notch from now on: moved in when it hangs on the left or right edge, narrowed when it
## stretches across, left alone in the middle. Call it after setting its anchors and offsets (again if they're reset).
static func fit(control: Control) -> void:
	if not control.has_meta("safe_side"):
		_fitted.append(weakref(control))
	control.set_meta("safe_side", 0.0)
	_move(control)


static func _move(control: Control) -> void:
	var by := side - float(control.get_meta("safe_side"))
	control.set_meta("safe_side", side)
	if is_zero_approx(by):
		return
	var on_left := is_zero_approx(control.anchor_left)
	var on_right := is_equal_approx(control.anchor_right, 1.0)
	if on_left:
		control.offset_left += by
		if not on_right:
			control.offset_right += by
	if on_right:
		control.offset_right -= by
		if not on_left:
			control.offset_left -= by


## `x` (0-1 across the safe part) as a place on a screen `width` wide, and back.
static func across(x: float, width: float) -> float:
	return side + (width - side * 2.0) * x


static func along(px: float, width: float) -> float:
	return (px - side) / maxf(width - side * 2.0, 1.0)
