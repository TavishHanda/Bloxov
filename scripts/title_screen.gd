class_name TitleScreen
extends Node3D
## The main screen (0.21.13, owner: "a main screen when you open the game... play/options/privacy... then when you
## press PLAY you go to the hideout"): the game's name over a slow look round the hideout, and PLAY, OPTIONS,
## PRIVACY, CREDITS (QUIT on a computer build). 0.21.15 (owner picked look A, "Front line"): the town at dusk behind it,
## drifting slowly side to side (a still picture, tools/render_title_bg.gd, so phones don't draw a 3D scene here), with a
## military red PLAY. Red is for this screen only: in the game yellow stays the "active" colour and red means danger. 
## The hideout loads in the background while you're here, so PLAY is quick.
## 0.30.8 (owner: "people keep lagging when entering the game, in the hideout, and in raid... I want a way more clean
## experience loading on to the site, getting in to the hideout without any lag"): the screen opens with a loading bar
## where the buttons go, picking up from the web page's bar. Behind it the game builds the raid's and the hideout's
## shaders (ShaderWarm, quick once a browser has built them before) and loads the hideout; the picture holds still.
## Then the buttons fade in and the picture starts drifting.
## 0.34.13 (owner: "its the getting ready that takes a long time"): the bar waits only for the hideout's shaders (built
## first) and the hideout, so PLAY comes up in seconds; the raid's finish building behind the buttons.
## 0.40.11 (owner: "it takes like 45 seconds to a minute to load and u cant do anything... load in instantly, where u can
## kinda mess around (maybe in the hideout?) while everything is loading"): no loading bar any more. PLAY is up as soon
## as the game starts; the shaders keep building behind you, here and in the hideout (ShaderWarm), and a small line at
## the bottom says how long each part took (StartupTimes) and how close the raid is to ready.
## 0.40.22 (owner: "things need to be instant... maybe you load right into the hideout"): the web page shows its own
## PLAY while the game downloads; pressing it skips this screen and goes straight into the hideout.
## 0.41.25 (owner: "do we even need that" PLAY button): on the web there's no PLAY to press any more. The page keeps its
## loading picture up (web/seo/intro.html) and this goes straight into the hideout, so web players never see this
## screen; the Steam and phone versions still open on it.
## 0.41.58 (owner: on Steam "give you an option to pick PvE or PvP"): two big cards (ModeCard) say what each mode is and
## where its stash is kept; PLAY starts the picked one. It opens on the one you played last (GameSettings.play_mode, which
## also follows GO ONLINE / PLAY OFFLINE in the hideout); a new player has to pick. Other shooters hide this in a corner
## button and players keep asking where PvE is. They replace the SIGN IN buttons: PvP signs you in, with Steam when it can.
## 0.42.0 (owner: on Steam "for the getting ready part... just make it a loading screen... you can't do anything... once
## it's [done], then you can pick PvE or PvP"): the Steam version opens on a loading screen (the name and a bar, no
## buttons) until the hideout and every shader are ready, then the cards and buttons come up. Once a session: coming
## back from the hideout skips it. The other versions are as before.
## Then (owner, 2027-01-02: "on Steam... people don't mind waiting a bit longer... make a loading screen for the part
## where the files need to load... that [instant] request was mostly just for the browser"): every PC build has it, with
## or without GodotSteam, and the bar also loads every map, the raid and their trees, which are kept for the whole
## session, so START RAID has them already. The website and phones still load those when they're needed.

const HIDEOUT := "res://scenes/hideout_world.tscn"
const BACKGROUND := preload("res://assets/textures/title_dusk.jpg")
## Seconds for the picture to drift from one side to the other (and as long back).
const DRIFT_SECONDS := 25.0   # (0.21.21, owner: a bit faster; was 40)
const ACCENT := Color("b03b2e")   # (PLAY)
const NAME_BLOCK := preload("res://assets/textures/title_text.png")
const BUTTON_FACE := Color(0.13, 0.14, 0.15, 0.92)

## What the privacy page says (docs/STORE_RULES.md: the stores want it reachable in the game). Keep it true: update it
## whenever what the game collects changes.
const PRIVACY := """WHAT BLOXOV KEEPS ABOUT YOU

PvE (solo): your progress (stash, loadout, traders, record, character) and your settings stay on this device. No
account. OPTIONS > SAVE TO FILE gives you a copy of them as a file to keep; it goes only to you. In the Steam version,
Steam Cloud also keeps a copy (stored by Valve) so it follows you to other computers; you can turn that off in Steam.

Online play: the server is sent the name you type and your connection's IP address, which it needs to put you in a
raid. Other players in your raid see that name and your character. Online raids can also include AI-controlled PMCs, which collect nothing. The server's log keeps names, IP addresses and
anti-cheat catches for a short time, to keep play fair.

PvP account (only if you make one): your username, your password scrambled so it can't be read back, your PvP stash,
money, loadout, stats, traders and quests, your raid results, and when you last played. No email and no real name.
It's kept in a database on a server we rent in Canada from OVHcloud until you delete it; accounts not used for 12 months are deleted. A ban for
cheating is kept with the account. Signing in with Steam or linking Steam keeps your Steam ID (a number) so Steam can
sign you in; we never see your Steam password or friends, and UNLINK STEAM removes it. Your wallet (tokens, gems,
skins owned, battle pass) is kept with it, with a history of each change; that history stays after the account is
deleted, without your username, as purchases are money records. ONLINE > PvP ACCOUNT >
DOWNLOAD MY PvP DATA gives you all of it as a file.

On bloxov.com only: Cloudflare Web Analytics counts visits to the page (which page, browser, country, how fast it
loaded) and how many visitors reach the hideout, start a raid, finish one and sign in. These are only totals: it uses
no cookies and keeps nothing that identifies you. The phone and computer versions don't have it.

No ads, no tracking across other sites or apps, and nothing is sold. The server is hosted by OVHcloud in
Canada, and Backblaze stores its backups, which are encrypted.

To delete your PvP account: ONLINE > PvP ACCOUNT > DELETE PvP ACCOUNT. It's gone after 30 days (signing in before
then cancels it), and the backups may keep a copy up to 30 days more. You can also email contact@bloxov.com, or
see bloxov.com/privacy. To delete your PvE progress: clear this site's data in your browser (or uninstall the game)."""

const CREDITS := """BLOXOV: NO MAN'S LAND

A game by Tavish

Made with the Godot Engine (godotengine.org), MIT licence:
Copyright (c) 2014-present Godot Engine contributors; (c) 2007-2014 Juan Linietsky, Ariel Manzur.

Fonts (SIL Open Font Licence 1.1):
Jersey, by the Soft Type Project Authors (Bloxov Jersey is a modified version)
Silkscreen, by the Silkscreen Project Authors
Pixelify Sans, by the Pixelify Sans Project Authors

Steam version: GodotSteam (godotsteam.com), MIT licence,
Copyright (c) the GodotSteam authors and contributors.
Steam and the Steam logo are trademarks of Valve Corporation."""

## PLAY PvP was pressed: the hideout opens its sign-in ("account" or "steam"; "" = PvE).
static var account_wish := ""
## The loading screen has been through once since the game started.
static var _loaded_once := false
## What it loaded, kept so it stays loaded.
static var _held: Array[Resource] = []
## How long a frame of the loading screen spends building a map's trees (microseconds).
const TREE_USEC := 30000
const TREES := preload("res://scripts/trees.gd")

var _time := 0.0
var _background: TextureRect
## Where the picture's window is now (UV, for the test).
var drift_offset := Vector2.ZERO
var _ui: CanvasLayer
var _main_box: VBoxContainer
## The PvE and PvP cards with the line under them, and the cards by mode (Profile.SOLO / ONLINE).
var _modes: VBoxContainer
var cards := {}
## The OPTIONS / PRIVACY / CREDITS (/ QUIT) row under that.
var _row: HBoxContainer
var _poster: CenterContainer
var _page: PanelContainer
var _page_title: Label
var _page_body: VBoxContainer
var _page_scroll: ScrollContainer
var _play_button: Button
## DISCORD, small in the top right corner (Community.shown says who gets it).
var _discord: Button
## The PC version's loading bar and its words (null when there's none up).
var _loading: VBoxContainer
var _load_bar: ProgressBar
var _load_words: Label
## The loading screen's files, the one it's on, and how many maps' trees are built.
var _files: PackedStringArray = []
var _file := 0
var _trees := 0
## Frames to draw before the first file, so the screen is up when it starts.
var _settle := 2
## The hideout, once it's loaded.
var _hideout: PackedScene
## Set once the buttons are up (a PC build: once everything has loaded).
var ready_to_play := false
var _hideout_requested := false
## Seconds until the web build loads the hideout in one go (a moment after the screen is up, so it isn't a black pause).
var _hideout_wait := 0.5


func _ready() -> void:
	if OS.get_cmdline_user_args().has("--server"):
		return   # (0.41.79: the game server drops this scene at once; nothing here is for it, least of all the hideout)
	get_tree().paused = false
	GameSettings.load_settings()
	SteamBuild.start()   # (the Steam version: the overlay and Steam Cloud from here on; nothing elsewhere, 0.39.43)
	SteamStore.start(get_tree())
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_build_ui()
	_drift()
	Music.play(&"title")
	ShaderWarm.start(get_tree())   # builds the hideout's shaders, then the raid's, behind the buttons (0.29.5, 0.40.11)
	var wait := loading_wanted()
	if not wait:
		add_child(StartupTimes.new())   # (0.40.11: how long each part took, and the raid's progress)
	StartupTimes.mark_started()
	# The hideout loads in the background, so PLAY is quick (on the web, without threads, in one go a moment from now).
	if wait:
		_hideout_requested = true   # (the loading screen loads it, first of its files)
	elif OS.has_feature("threads") or DisplayServer.get_name() == "headless":
		ResourceLoader.load_threaded_request(HIDEOUT)
		_hideout_requested = true
	if wait:
		_show_loading()
	else:
		_show_ready(false)
	# (0.41.25) On the web, straight into the hideout behind the page's loading picture: this screen is never seen.
	if OS.has_feature("web"):
		Profile.load_profile()   # (asks which tab plays now, so the answer is in by the time you're in the hideout)
		play.call_deferred()


func _process(delta: float) -> void:
	_discord.visible = ready_to_play and not _page.visible and Community.shown()
	if not _hideout_requested:
		_hideout_wait -= delta
		if _hideout_wait <= 0.0:
			_hideout_requested = true
			_hideout = load(HIDEOUT) as PackedScene
	if _loading != null:
		_update_loading()   # (the picture holds still while it loads: shaders building would make the drift choppy)
		return
	_time += delta
	_drift()


## A PC build, the first time the screen opens.
static func loading_wanted() -> bool:
	return not _loaded_once and not OS.has_feature("web") and not OS.has_feature("mobile")


## Everything the loading screen loads: the hideout, then the raid, each map and the practice yard.
static func loading_files() -> PackedStringArray:
	var files: PackedStringArray = [HIDEOUT, RaidPrep.RAID_SCENE]
	for map: Array in RaidMap.MAPS:
		files.append(map[1])
	files.append(RaidMap.TRAINING)
	if ResourceLoader.exists(FarSquares.FILE):
		files.append(FarSquares.FILE)
	return files


## Only the name and a bar: nothing to press until it's all in.
func _show_loading() -> void:
	ready_to_play = false
	_files = loading_files()
	ShaderWarm.gentle = false   # (nothing to keep smooth yet: build as fast as the computer can)
	_play_button.visible = false
	_modes.visible = false
	_row.visible = false
	_loading = VBoxContainer.new()
	_loading.name = "Loading"
	_loading.add_theme_constant_override("separation", 10)
	_loading.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_main_box.add_child(_loading)
	_load_words = Label.new()
	_load_words.text = "LOADING... 0%"
	_load_words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	HudStyle.style_label(_load_words, 30, HudStyle.INK)
	_loading.add_child(_load_words)
	_load_bar = ProgressBar.new()
	_load_bar.show_percentage = false
	_load_bar.max_value = 100.0
	_load_bar.custom_minimum_size = Vector2(520, 18)
	var back := StyleBoxFlat.new()
	back.bg_color = BUTTON_FACE
	back.set_border_width_all(2)
	back.border_color = Color.BLACK
	var fill := back.duplicate() as StyleBoxFlat
	fill.bg_color = ACCENT
	_load_bar.add_theme_stylebox_override("background", back)
	_load_bar.add_theme_stylebox_override("fill", fill)
	_loading.add_child(_load_bar)
	var note := UiKit.note("The first time takes a bit longer.", HudStyle.INK)
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_loading.add_child(note)


## A frame of loading: the next file, then a map's trees; the shaders build alongside (ShaderWarm). The files are
## loaded here rather than on a background thread: closing the game halfway through a background load of a map made
## Godot report broken files and could hang it. So the bar moves a file at a time.
func _update_loading() -> void:
	if _settle > 0:
		_settle -= 1
	elif _file < _files.size():
		_load_file(_files[_file])
		_file += 1
	elif _trees < RaidMap.MAPS.size():
		if TREES.prebuild(RaidPrep.trees_file(RaidMap.MAPS[_trees][1]), TREE_USEC):
			_trees += 1
	var done := 0.6 * ShaderWarm.progress() + 0.3 * _file / _files.size() + 0.1 * _trees / RaidMap.MAPS.size()
	_load_bar.value = done * 100.0
	_load_words.text = "LOADING... %d%%" % int(done * 100.0)
	if _trees >= RaidMap.MAPS.size() and ShaderWarm.is_done():
		_finish_loading()


## One that fails is skipped: whatever needs it loads it then, as it would anyway.
func _load_file(path: String) -> void:
	var loaded := load(path)
	if loaded == null:
		return
	_held.append(loaded)
	if path == HIDEOUT:
		_hideout = loaded as PackedScene


func _finish_loading() -> void:
	_loaded_once = true
	ShaderWarm.gentle = true
	_loading.queue_free()
	_loading = null
	_show_ready(true)


## The buttons come up (fading in after a load).
func _show_ready(fade: bool) -> void:
	ready_to_play = true
	# (0.39.32) The raid's trees start building behind the buttons too, a few ms a frame (the hideout carries on).
	add_child(preload("res://scripts/tree_prebuild.gd").new())
	_play_button.visible = true
	_modes.visible = GameSettings.pvp_stash_on()
	_row.visible = true
	if fade:
		for node: CanvasItem in [_play_button, _modes, _row]:
			node.modulate.a = 0.0
			create_tween().tween_property(node, "modulate:a", 1.0, 0.4)


## The picture fills the screen's height and slides across what's wider than the screen, easing at each end. It slides
## in a shader (0.21.20, owner: the drift was choppy): a Control moved by itself snaps to whole pixels, so at a few
## pixels a second it stepped.
func _drift() -> void:
	var screen := get_viewport().get_visible_rect().size
	var picture := Vector2(BACKGROUND.get_size())
	var fit := maxf(screen.y / picture.y, screen.x / picture.x)
	var window := screen / (picture * fit)   # (the part of the picture on screen, 0-1)
	var along := 0.5 - 0.5 * cos(_time * PI / DRIFT_SECONDS)
	drift_offset = Vector2((1.0 - window.x) * along, (1.0 - window.y) * 0.5)
	var material := _background.material as ShaderMaterial
	material.set_shader_parameter("window", window)
	material.set_shader_parameter("offset", drift_offset)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and _page.visible:
		_show_page("")
		get_viewport().set_input_as_handled()


## A card was pressed: PLAY says which mode it starts.
func pick(mode: String) -> void:
	GameSettings.set_play_mode(mode)
	_show_pick()


func _show_pick() -> void:
	if not GameSettings.pvp_stash_on():
		return
	var mode := GameSettings.play_mode
	for id: String in cards:
		(cards[id] as ModeCard).button_pressed = id == mode
	_play_button.disabled = not cards.has(mode)
	_play_button.text = "PLAY " + str(ModeCard.MODES[mode]["title"]) if cards.has(mode) else "PICK PvE OR PvP"


## PLAY: into the hideout, and for PvP on to its sign-in there. A remembered account signs in by itself; otherwise the
## Steam version asks Steam, and anything else (or Steam not running) shows the username and password.
func play_picked() -> void:
	if not ready_to_play:
		return
	account_wish = ""
	if GameSettings.pvp_stash_on() and GameSettings.play_mode == Profile.ONLINE:
		account_wish = "steam" if SteamBuild.running() and SessionStore.read().is_empty() else "account"
	play()


## Into the hideout.
func play() -> void:
	ShaderWarm.skip_hideout()   # (0.40.11: the hideout builds its own as it draws; the raid's carry on in there)
	_play_button.disabled = true
	_play_button.text = "LOADING..."
	var scene := _hideout
	if scene == null and _hideout_requested and OS.has_feature("threads"):
		scene = ResourceLoader.load_threaded_get(HIDEOUT) as PackedScene
	get_tree().change_scene_to_packed(scene if scene != null else load(HIDEOUT) as PackedScene)


# --- The screen -------------------------------------------------------------------------------

func _build_ui() -> void:
	_ui = CanvasLayer.new()
	add_child(_ui)
	_background = TextureRect.new()
	_background.name = "Background"
	_background.texture = BACKGROUND
	_background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_background.stretch_mode = TextureRect.STRETCH_SCALE
	_background.set_anchors_preset(Control.PRESET_FULL_RECT)
	_background.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var shader := Shader.new()
	shader.code = "shader_type canvas_item;\nuniform vec2 window = vec2(1.0);\nuniform vec2 offset = vec2(0.0);\n" \
		+ "void fragment() { COLOR = texture(TEXTURE, offset + UV * window); }"
	var material := ShaderMaterial.new()
	material.shader = shader
	_background.material = material
	_background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(_background)
	# 0.27.2 (owner: "use the brag.jpg for like our main screens... i like that picture a lot"): laid out like that poster,
	# the picture darkened warm, the name big in the middle, the red bar, NO MAN'S LAND and the gold line under it, and the
	# buttons below. Drawn live (not the poster itself) so it fits any screen shape.
	var shade := ColorRect.new()
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.07, 0.03, 0.02, 0.55)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(shade)
	_poster = CenterContainer.new()
	_poster.name = "Poster"
	_poster.set_anchors_preset(Control.PRESET_FULL_RECT)
	_poster.offset_bottom = -20
	_ui.add_child(_poster)
	_main_box = VBoxContainer.new()
	_main_box.add_theme_constant_override("separation", 12)
	_main_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_poster.add_child(_main_box)
	# The name block (0.28.2, owner: the live lettering "looks off"): one picture lettered like the poster by
	# tools/make_web_branding.py at 1080p size, shown at the screen's scale, so its pixels stay even on every screen.
	var name_block := TextureRect.new()
	name_block.name = "Logo"
	name_block.texture = NAME_BLOCK
	name_block.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	name_block.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	name_block.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	name_block.custom_minimum_size = Vector2(NAME_BLOCK.get_size()) * (720.0 / 1080.0) * (0.62 if GameSettings.pvp_stash_on() else 1.0)
	name_block.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	name_block.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_main_box.add_child(name_block)
	var gap2 := Control.new()
	gap2.custom_minimum_size.y = 2
	_main_box.add_child(gap2)
	_modes = VBoxContainer.new()
	_modes.name = "Modes"
	_modes.add_theme_constant_override("separation", 10)
	_main_box.add_child(_modes)
	var card_row := HBoxContainer.new()
	card_row.add_theme_constant_override("separation", 20)
	card_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_modes.add_child(card_row)
	for mode: String in ModeCard.MODES:
		var card := ModeCard.new(mode)
		card.pressed.connect(pick.bind(mode))
		card_row.add_child(card)
		cards[mode] = card
	var remembered := str(SessionStore.read().get("username", ""))
	(cards[Profile.ONLINE] as ModeCard).set_account_line("Signed in as %s." % remembered if remembered != ""
		else "Sign in with Steam: no password." if SteamBuild.running() else "Needs a free account.")
	var apart := UiKit.note("Two separate stashes: what you earn in one stays there. Switch any time, here or in the hideout.", HudStyle.INK)
	apart.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_modes.add_child(apart)
	_play_button = _button("PLAY", play_picked, 46, ACCENT)
	_play_button.custom_minimum_size = Vector2(400, 72)
	_play_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_show_pick()
	_row = HBoxContainer.new()
	_row.add_theme_constant_override("separation", 12)
	_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_main_box.add_child(_row)
	_button("OPTIONS", func() -> void: _show_page("options"))
	_button("PRIVACY", func() -> void: _show_page("privacy"))
	_button("CREDITS", func() -> void: _show_page("credits"))
	if not OS.has_feature("web") and not OS.has_feature("mobile"):
		_button("QUIT", func() -> void: get_tree().quit())
	var version := Label.new()
	version.name = "Version"
	version.text = "v%s" % ProjectSettings.get_setting("application/config/version", "?")
	HudStyle.style_label(version, 20, Color(HudStyle.INK, 0.45))
	version.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	version.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	version.grow_vertical = Control.GROW_DIRECTION_BEGIN
	version.offset_right = -12
	version.offset_bottom = -8
	SafeArea.fit(version)
	_ui.add_child(version)
	_discord = _button("DISCORD", Community.open_discord, 22, BUTTON_FACE, _ui)
	_discord.custom_minimum_size = Vector2(150, 48)
	_discord.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_discord.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_discord.offset_left = -162
	_discord.offset_right = -12
	_discord.offset_top = 12
	_discord.offset_bottom = 60
	SafeArea.fit(_discord)
	_discord.visible = false
	# A page for options, privacy and credits, on the right.
	_page = PanelContainer.new()
	_page.name = "Page"
	LootUI.skin_panel(_page)
	_page.set_anchors_preset(Control.PRESET_FULL_RECT)
	_page.offset_left = 80
	_page.offset_top = 50
	_page.offset_right = -80
	_page.offset_bottom = -50
	SafeArea.fit(_page)
	_page.visible = false
	_ui.add_child(_page)
	var page_margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		page_margin.add_theme_constant_override("margin_" + side, 20)
	_page.add_child(page_margin)
	var page_box := VBoxContainer.new()
	page_box.add_theme_constant_override("separation", 14)
	page_margin.add_child(page_box)
	var head := HBoxContainer.new()
	page_box.add_child(head)
	_page_title = Label.new()
	_page_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	HudStyle.style_label(_page_title, 40)
	head.add_child(_page_title)
	var close := Button.new()
	close.text = "CLOSE"
	close.focus_mode = Control.FOCUS_NONE
	close.custom_minimum_size = Vector2(120, 44)
	LootUI.style_button(close, 20)
	close.pressed.connect(func() -> void: _show_page(""))
	head.add_child(close)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	page_box.add_child(scroll)
	_page_body = VBoxContainer.new()
	_page_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_page_body.add_theme_constant_override("separation", 14)
	_page_scroll = scroll
	UiKit.scroll_inset(scroll).add_child(_page_body)


func _button(text: String, on_press: Callable, size := 26, color := BUTTON_FACE, into: Node = null) -> Button:
	var button := Button.new()
	button.name = text.capitalize().replace(" ", "")
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(190, 56)   # (big enough to tap)
	LootUI.style_button(button, size, color)
	button.pressed.connect(on_press)
	if into == null:
		into = _main_box if _row == null else _row
	into.add_child(button)
	return button


## Shows page `id` ("options", "privacy", "credits"), or closes it ("").
func _show_page(id: String) -> void:
	_page.visible = id != ""
	_poster.visible = id == ""   # (the page sits where the name and buttons were)
	for child in _page_body.get_children():
		child.queue_free()
	_page_scroll.scroll_vertical = 0   # (not where the last page was left)
	match id:
		"options":
			_page_title.text = "OPTIONS"
			OptionsPage.build(_page_body)
		"privacy":
			_page_title.text = "PRIVACY"
			_text(PRIVACY)
		"credits":
			_page_title.text = "CREDITS"
			_text(CREDITS)


func page_open() -> String:
	return _page_title.text.to_lower() if _page.visible else ""


func _text(text: String) -> void:
	_page_body.add_child(page_text(text))


## A page's words (PRIVACY, CREDITS) as a label that wraps; OPTIONS in the hideout shows them too (0.41.25).
static func page_text(text: String) -> Label:
	var label := Label.new()
	label.text = text.replace("\n\n", " ").replace("\n", " ").replace(" ", "\n\n")
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	HudStyle.style_label(label, 20)
	label.add_theme_font_override("font", HudStyle.spaced_font(20))
	return label
