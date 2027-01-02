class_name GameMenu
extends CanvasLayer
## The hideout's Escape menu (owner, 2026-12-26: "a typical game sends you to that screen, like options, quit the game,
## etc.", it used to open the stash): RESUME, OPTIONS, DISCORD, MAIN MENU, QUIT GAME. The stash and traders stay on the inventory
## key. A raid has its own (the HUD's pause menu). A browser has no main screen and can't close itself: RESUME, OPTIONS and DISCORD.
## The hideout goes on behind it. The raid's look (SideMenu, 2027-01-02): buttons down the left, OPTIONS beside them. HideoutWorld opens it and does what its buttons ask.

signal resumed
signal title_asked
signal quit_asked
## REPLAY TUTORIAL in OPTIONS.
signal replay_asked

const PICTURE := "res://assets/textures/title_dusk.jpg"

var side: SideMenu
var _discord: Button


func _init() -> void:
	name = "GameMenu"
	layer = 8   # (over the stash menu and the tutorial's cards)
	visible = false


func _ready() -> void:
	side = SideMenu.new(load(PICTURE), "BLOXOV")
	add_child(side)
	side.fill_page = func(_id: String, body: VBoxContainer) -> void: OptionsPage.build(body, replay_asked.emit)
	side.add_button("Resume", "RESUME", resumed.emit, HudStyle.HAZARD, 64.0)
	side.add_page("options", "Options", "OPTIONS")
	_discord = side.add_button("Discord", "DISCORD", Community.open_discord)
	var app := not OS.has_feature("web")
	if app:
		side.add_button("MainMenu", "MAIN MENU", title_asked.emit)
	side.add_space()
	if app and not OS.has_feature("mobile"):   # (phones close apps themselves)
		side.add_button("Quit", "QUIT GAME", quit_asked.emit, SideMenu.QUIT_RED)
	side.add_version()


func open() -> void:
	close_options()
	_discord.visible = Community.shown()
	visible = true


## Escape: OPTIONS goes back to the menu, the menu back to the hideout.
func back() -> void:
	if options_open():
		close_options()
	else:
		resumed.emit()


func open_options() -> void:
	side.show_page("options")


func close_options() -> void:
	side.show_page("")


func options_open() -> bool:
	return visible and side.page != ""
