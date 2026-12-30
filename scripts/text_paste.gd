class_name TextPaste
extends RefCounted
## Pasting into the game's text boxes (0.43.1): TextPaste.watch(box, say) once per LineEdit.
## In a browser Godot gets this wrong: it stops the browser's own paste, asks for the clipboard and pastes what it
## read the time BEFORE (nothing the first time; then the username again where the password goes), and the browser may
## ask for permission first. Here the page gives Ctrl+V / Cmd+V back to the browser while a watched box has the
## cursor, and what the browser pastes goes into the box. Right click > Paste and the PASTE button (touch screens)
## have to ask the browser for the clipboard: they wait for its answer.
## Everywhere: spaces and line breaks round the pasted text go, and text too long for the box is refused out loud
## (a password cut short looks just like a whole one). Copying is Godot's own, and never gives a hidden password away.

## The box's own right-click Paste gets this id, so Godot's own Paste doesn't run as well.
const MENU_ID := 9001
const SAY := &"paste_say"
## Seen as space by people but not by strip_edges: no-break space, zero-width space, byte order mark.
const HIDDEN_SPACES := " \u00a0\u200b\ufeff"
const PAGE_JS := """window.bloxovPaste = window.bloxovPaste || function (ask, give) {
	var watched = function () { var q = {box: false}; ask(q); return q.box; };
	window.addEventListener('keydown', function (e) {
		var k = e.key || '';
		var v = k === 'v' || k === 'V' || (e.code === 'KeyV' && k.length === 1 && k.charCodeAt(0) > 127);
		var paste = (v && (e.ctrlKey || e.metaKey) && !e.altKey) || (k === 'Insert' && e.shiftKey && !e.ctrlKey);
		if (!paste || !watched()) return;
		e.stopImmediatePropagation();
		if (e.repeat) e.preventDefault();
	}, true);
	window.addEventListener('paste', function (e) {
		if (!e.clipboardData || !watched()) return;
		e.preventDefault();
		give(e.clipboardData.getData('text') || '');
	}, true);
};
window.bloxovReadClipboard = window.bloxovReadClipboard || function (done) {
	try { navigator.clipboard.readText().then(function (t) { done(true, t || ''); }, function () { done(false, ''); }); }
	catch (e) { done(false, ''); }
};"""

static var _ask: JavaScriptObject     # (JavaScriptBridge drops callbacks nobody holds)
static var _give: JavaScriptObject
static var _read: JavaScriptObject
static var _asked_for: LineEdit       # the box a clipboard answer is for


## `say` shows the player a line ("" clears it).
static func watch(box: LineEdit, say: Callable) -> void:
	box.set_meta(SAY, say)   # (kept on the box, so it goes when the box does)
	var menu := box.get_menu()
	var at := menu.get_item_index(LineEdit.MENU_PASTE)
	if at >= 0:
		menu.set_item_id(at, MENU_ID)
		if not GameSettings.is_phone():
			menu.set_item_accelerator(at, KEY_MASK_CMD_OR_CTRL | KEY_V)   # (shown beside the word, as on the others)
		menu.id_pressed.connect(func(id: int) -> void:
			if id == MENU_ID:
				from_clipboard(box))
	if OS.has_feature("web"):
		_start_page()
		return
	box.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventKey and event.is_pressed() and event.is_action("ui_paste", true):
			box.accept_event()
			from_clipboard(box))


## A PASTE button for `box` (touch screens have no Ctrl+V).
static func button(box: LineEdit) -> Button:
	var b := Button.new()
	b.name = "Paste" + box.name
	b.text = "PASTE"
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(96, 44)
	LootUI.style_button(b, 20)
	b.pressed.connect(func() -> void: from_clipboard(box))
	return b


## Pastes what's on the clipboard into `box` (in a browser once it answers).
static func from_clipboard(box: LineEdit) -> void:
	if not OS.has_feature("web"):
		var text := DisplayServer.clipboard_get()
		if text != "" and tidy(text) == text and _fits(box, text):
			box.menu_option(LineEdit.MENU_PASTE)   # (nothing to tidy: Godot's own paste, which Ctrl+Z takes back)
			_say(box, "")
		else:
			put(box, text)
		return
	_start_page()
	_asked_for = box
	JavaScriptBridge.get_interface("window").bloxovReadClipboard(_read)


## Pastes `text` where the cursor is, over what's selected. False when it doesn't fit (the box stays as it was).
static func put(box: LineEdit, text: String) -> bool:
	if not is_instance_valid(box) or not box.editable:
		return false
	var trimmed := tidy(text)
	if trimmed == "":
		_say(box, "There's no text to paste.")
		return false
	if not _fits(box, trimmed):
		_say(box, "That's too long to paste here: %d characters at most." % box.max_length)
		return false
	if box.has_selection():
		box.delete_text(box.get_selection_from_column(), box.get_selection_to_column())
		box.deselect()
	box.insert_text_at_caret(trimmed)
	box.text_changed.emit(box.text)
	_say(box, "")
	return true


static func _fits(box: LineEdit, text: String) -> bool:
	var picked := box.get_selection_to_column() - box.get_selection_from_column() if box.has_selection() else 0
	return box.max_length <= 0 or box.text.length() - picked + text.length() <= box.max_length


## Without the spaces and line breaks a copy often picks up at its ends, or line breaks and tabs inside it.
static func tidy(text: String) -> String:
	var out := text.strip_edges()
	return out.lstrip(HIDDEN_SPACES).rstrip(HIDDEN_SPACES).strip_edges().strip_escapes()


static func _say(box: LineEdit, line: String) -> void:
	var say: Callable = box.get_meta(SAY, Callable())
	if say.is_valid():
		say.call(line)


## The watched box with the cursor in it, or null.
static func _focused() -> LineEdit:
	var tree := Engine.get_main_loop() as SceneTree
	var box := tree.root.gui_get_focus_owner() as LineEdit
	return box if box != null and box.has_meta(SAY) and box.is_visible_in_tree() else null


static func _start_page() -> void:
	if _ask != null:
		return
	JavaScriptBridge.eval(PAGE_JS, true)
	_ask = JavaScriptBridge.create_callback(func(args: Array) -> void: args[0].box = _focused() != null)
	_give = JavaScriptBridge.create_callback(func(args: Array) -> void:
		if _focused() != null:
			put(_focused(), str(args[0])))
	_read = JavaScriptBridge.create_callback(func(args: Array) -> void:
		var box := _asked_for
		_asked_for = null
		if not is_instance_valid(box):
			return
		if args[0]:
			put(box, str(args[1]))
		else:
			_say(box, "Your browser didn't let the game paste. " + ("Allow it, or type it in." if TouchInput.active else "Press Ctrl+V (Cmd+V on a Mac) instead.")))
	JavaScriptBridge.get_interface("window").bloxovPaste(_ask, _give)
