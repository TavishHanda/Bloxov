class_name PhoneApp
extends RefCounted
## What only the phone app needs (0.41.81; the web game on a phone doesn't use it): Android's Back button, and
## leaving the app for a call or another app in the middle of a raid. The builds: tools/build_phone.sh.

const RAID_SCENE := "res://scenes/main.tscn"

static var forced_note := ""   # ("app" or "web": tests and pictures)


## Said before a player on a phone signs up or buys (owner, 2026-12-26): the phone app is its own game, with its own accounts.
## "" on computers. It names no other platform or store: Apple doesn't allow that inside an app, and Google allows no pointers to
## another place to pay (docs/STORE_RULES.md).
static func separate_note() -> String:
	if OS.has_feature("mobile") or forced_note == "app":
		return "Bloxov on phones is a separate game with its own accounts. Accounts, progress and purchases don't carry over to or from any other version of Bloxov."
	if OS.has_feature("web_android") or OS.has_feature("web_ios") or forced_note == "web":
		return "A Bloxov phone app is coming, and it's a separate game. This account, your progress and anything you buy here won't carry over to it."
	return ""


## Listens for the phone's own buttons (once; GameSettings.load_settings calls it).
static func start() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or not OS.has_feature("mobile") or tree.root.go_back_requested.is_connected(go_back):
		return
	tree.root.go_back_requested.connect(go_back)
	PhoneStore.start(tree)
	AgeCheck.ask()
	SafeArea.start(tree)


## Android's Back button (or the swipe from the edge): the pause menu while playing a raid, else what Escape does:
## closes what's open. It never closes the game (`quit_on_go_back` is off): that would end a raid by accident.
static func go_back() -> void:
	if pause_raid():
		return
	for down: bool in [true, false]:
		var key := InputEventKey.new()
		key.physical_keycode = KEY_ESCAPE
		key.keycode = KEY_ESCAPE
		key.pressed = down
		Input.parse_input_event(key)


## Playing a raid with the touch controls: puts the pause menu up (online the raid goes on behind it, as always).
static func pause_raid() -> bool:
	var tree := Engine.get_main_loop() as SceneTree
	var scene := tree.current_scene if tree != null else null
	if scene == null or scene.scene_file_path != RAID_SCENE or not TouchInput.active or not TouchInput.playing():
		return false
	TouchInput.paused = true
	return true
