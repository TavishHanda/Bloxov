extends Node
## The website's way into the hideout (owner, 2027-01-02: "my page went unresponsive"). In a browser the game has one thread,
## so loading the hideout's scripts and scenes in one go stopped the whole page for as long as it took: 4 s on a fast
## computer, over 12 s on a Surface. Here it's done a piece a frame, so the page can answer in between, and the title screen
## (never seen on the web since 0.41.25) isn't built at all. project.godot's `run/main_scene.web` starts here; every
## other version starts on the title screen.
## The order matters: each piece needs the ones above it, so it only costs what it adds. One missing from the list isn't
## wrong, it just loads with the piece that needs it. Must not name another game script's class here, or that one loads
## (with everything it uses) before the first frame.

const HIDEOUT := "res://scenes/hideout_world.tscn"
const PIECES: PackedStringArray = [
	"res://assets/materials/kit_atlas.tres", "res://assets/textures/title_dusk.jpg",
	"res://assets/models/buildings/hideout.glb", "res://assets/models/characters/trader.glb",
	"res://scripts/item_stack.gd", "res://scripts/game_settings.gd", "res://scripts/hand_item.gd", "res://scripts/trees.gd",
	"res://scripts/hideout_decor.gd", "res://scripts/gun.gd", "res://scripts/online_badge.gd",
	"res://scripts/trader_screen.gd", "res://scripts/shop_screen.gd", "res://scripts/map_select.gd",
	"res://scripts/skill_tree.gd", "res://scripts/character_screen.gd", "res://scripts/locker_screen.gd",
	"res://scripts/wardrobe_screen.gd", "res://scripts/box_opening.gd", "res://scripts/decor_picker.gd",
	"res://scripts/hideout_trophies.gd", "res://scripts/hideout_toys.gd", "res://scripts/touch_controls.gd",
	"res://scripts/options_page.gd", "res://scripts/craft_screen.gd", "res://scripts/hideout_cat.gd",
	"res://scripts/hideout.gd", "res://scripts/hideout_world.gd", HIDEOUT,
]
## Small pieces share a frame until it has taken this long (ms).
const FRAME_MS := 40

## What's loaded so far, kept until the hideout (which uses it all) is up.
var _kept: Array[Resource] = []
var _at := 0


func _process(_delta: float) -> void:
	var start := Time.get_ticks_msec()
	while _at < PIECES.size():
		_kept.append(load(PIECES[_at]))
		_at += 1
		if Time.get_ticks_msec() - start > FRAME_MS:
			return
	set_process(false)
	# (the first time these are named in a running game: see WebStart)
	load("res://scripts/web_start.gd").call("go", get_tree(), _kept.back())
