class_name PurchaseCard
extends Control
## The card over the whole menu when you buy something that matters (0.41.45, owner: "theres nothing to confirm that it
## went through and i think thats really scary, i dont want people double purchasing"): the SHOP, stash space, a
## character, the workbench, the materials locker. One card, up to three steps: what it is and what you'll have left
## (BUY / CANCEL), BUYING... while the server answers, then a green PURCHASE COMPLETE with what you got and what's left,
## or a red NOT BOUGHT with why. Nothing behind it can be pressed and nothing on it can be pressed twice, so a double
## click never buys twice. Everyday trader goods don't use it (Hideout._message says those on a green tape).
##
## An item is a Dictionary: "name", "icon" (a PixelIcons id) or "texture", "price", "currency" ("cash", "gem" or "token"),
## "have" (before buying), and if wanted "detail" (what changes), "extra" (what else it uses up),
## "use" ([button text, Callable]: put it on right away). Gems bought with real money have "paid" (the price as the phone's
## store writes it) instead of a price in "currency", and their first step is the store's own sheet ("asking": what to say
## meanwhile, for a store whose sheet can be hidden).

enum Step { CLOSED, ASK, WAITING, DONE, FAILED }

## A card that just came up ignores presses this long, so the second half of a double click can't answer it.
const GUARD := 0.35
## No answer from the server by then: say so, and let them close it (a late answer still shows).
const SLOW_AFTER := 10.0
const WIDTH := 460.0
const CURRENCIES := {"cash": "", "gem": " GEMS", "token": " TOKENS"}

var step := Step.CLOSED
var item := {}
var _go := Callable()
var _shown_at := 0
var _slow := false
var _panel: PanelContainer
var _box: VBoxContainer


func _init() -> void:
	name = "PurchaseCard"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.72)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	_panel = PanelContainer.new()
	_panel.custom_minimum_size = Vector2(WIDTH, 0)
	center.add_child(_panel)
	_box = UiKit.margin(_panel, 18)
	_box.add_theme_constant_override("separation", 12)


## What it is and what it costs; BUY calls `go`, which ends in waiting(), done() or failed().
func ask(what: Dictionary, go: Callable) -> void:
	item = what
	_go = go
	_show(Step.ASK)


## The server has been asked: no buttons until it answers.
func waiting() -> void:
	_slow = false
	_show(Step.WAITING)


## It went through. `what` when nothing was asked first; `left` = what you have now.
func done(left: int, what := {}) -> void:
	if not what.is_empty():
		item = what
	item["left"] = left
	_show(Step.DONE)
	UISounds.play(self, UISounds.BUY, -6.0)


func failed(why: String) -> void:
	item["why"] = why
	_show(Step.FAILED)


func close() -> void:
	step = Step.CLOSED
	_go = Callable()
	visible = false


## Escape: closes it, except while the server is still answering. True if it was up (the press is used either way).
func escape() -> bool:
	if not visible:
		return false
	if step != Step.WAITING or _slow:
		close()
	return true


func _process(_delta: float) -> void:
	if step == Step.WAITING and not _slow and _age() > SLOW_AFTER:
		_slow = true
		_fill()


func _age() -> float:
	return (Time.get_ticks_msec() - _shown_at) / 1000.0


func _show(to: Step) -> void:
	step = to
	_shown_at = Time.get_ticks_msec()
	visible = true
	move_to_front()
	_fill()
	if to in [Step.ASK, Step.DONE] and is_inside_tree():
		_panel.pivot_offset = Vector2(WIDTH * 0.5, 150)
		create_tween().tween_property(_panel, "scale", Vector2.ONE, 0.18).from(Vector2.ONE * 0.92).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _fill() -> void:
	UiKit.clear(_box)
	var edge: Color = {Step.DONE: HudStyle.LIFE, Step.FAILED: HudStyle.BLOOD}.get(step, HudStyle.BRASS)
	_panel.add_theme_stylebox_override("panel", UiKit.box(Color("16181b"), edge, 4, 4))
	var title: String = {Step.ASK: "BUY THIS?", Step.WAITING: "BUYING...", Step.DONE: "PURCHASE COMPLETE", Step.FAILED: "NOT BOUGHT"}[step]
	var head := HBoxContainer.new()
	head.alignment = BoxContainer.ALIGNMENT_CENTER
	head.add_theme_constant_override("separation", 12)
	_box.add_child(head)
	if step == Step.DONE:
		head.add_child(PixelIcons.rect("check", 3))
	var words := UiKit.heading(title, 40, edge if step != Step.ASK else HudStyle.INK)
	words.name = "Title"
	head.add_child(words)
	_box.add_child(_picture())
	_box.add_child(_line(str(item.get("name", "")), HudStyle.INK, 30))
	if item.has("detail"):
		_box.add_child(_line(str(item["detail"]), HudStyle.LIFE if step == Step.DONE else HudStyle.INK))
	match step:
		Step.ASK:
			_fill_ask()
		Step.WAITING:
			_box.add_child(_line(str(item["asking"]) if item.has("asking") else "This is taking longer than usual. Check what you have before buying it again." if _slow
				else "Don't close the game", HudStyle.INK_DIM))
			if _slow:
				_button("Close", "CLOSE", HudStyle.FACE_HI, close)
		Step.DONE:
			_row("PAID", str(item.get("paid", _words(int(item.get("price", 0))))), HudStyle.INK_DIM)
			_row("YOU NOW HAVE" if item.has("paid") else "YOU HAVE LEFT", _words(int(item["left"])), HudStyle.INK)
			if item.has("use"):
				var use: Array = item["use"]
				_button("Use", str(use[0]), HudStyle.LIFE, func() -> void:
					close()
					(use[1] as Callable).call())
			_button("Close", "DONE", HudStyle.FACE_HI if item.has("use") else HudStyle.LIFE, close)
		Step.FAILED:
			_box.add_child(_line(str(item.get("why", "")), HudStyle.INK))
			_button("Close", "OK", HudStyle.FACE_HI, close)


func _fill_ask() -> void:
	var price := int(item["price"])
	var short := price - int(item["have"])
	_row("PRICE", _words(price), HudStyle.INK)
	if item.has("extra"):
		_box.add_child(_line(str(item["extra"]), HudStyle.INK_DIM))
	_row("YOU HAVE", _words(int(item["have"])), HudStyle.INK_DIM)
	if short > 0:
		_row("YOU NEED", _words(short) + " MORE", HudStyle.BLOOD.lightened(0.25))
	else:
		_row("LEFT AFTER", _words(-short), HudStyle.INK_DIM)
		if str(item.get("currency", "cash")) != "cash" and PhoneApp.separate_note() != "":
			var note := _line(PhoneApp.separate_note(), HudStyle.INK_DIM)
			note.name = "Separate"
			_box.add_child(note)
		_button("Buy", "BUY FOR " + _words(price), HudStyle.HAZARD, func() -> void:
			var go := _go
			_go = Callable()   # (once, whatever happens)
			if not go.is_valid():
				return
			go.call()
			if step == Step.ASK:   # (it couldn't, and said why on the tape)
				close())
	_button("Cancel", "CANCEL", HudStyle.FACE_HI, close)


func _picture() -> Control:
	var texture := item.get("texture") as Texture2D
	if texture != null:
		return UiKit.picture(texture, Vector2(0, 120))
	var icon := PixelIcons.rect(str(item.get("icon", "crate")), 5)
	icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	return icon


func _words(amount: int) -> String:
	var currency := str(item.get("currency", "cash"))
	return ItemDB.money(amount) if currency == "cash" else ItemDB.money(amount).trim_prefix("$") + CURRENCIES[currency]


func _line(text: String, color: Color, size := 20) -> Label:
	var label := UiKit.heading(text, size, color)
	label.add_theme_font_override("font", HudStyle.spaced_font(size))
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label


func _row(left: String, right: String, color: Color) -> void:
	var row := HBoxContainer.new()
	_box.add_child(row)
	var name_label := UiKit.note(left)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(name_label)
	row.add_child(UiKit.note(right, color))


func _button(id: String, text: String, face: Color, on_press: Callable) -> void:
	var b := UiKit.menu_button(text, func() -> void:
		if _age() >= GUARD:
			on_press.call(), face, 30 if id != "Cancel" else 20)
	b.name = id
	_box.add_child(b)
