class_name Music
extends Node
## The game's music (sound polish, owner-approved 2026-12; tools/make_music.py makes the files). Two loops and three
## stings: the title theme on the title screen, a quiet bed in the hideout, and short stings when a raid starts, when
## you extract, and when you die or go missing. No music in raids beyond the stings.
## One player node under the tree's root (made on first use, so it carries on across scene changes; not an
## autoload). Plays on the Music bus (GameSettings mix "music"). Never on the game server.
## In the hideout the bed fades right down while the radio or the jukebox plays (HideoutToys), so they never clash.

## Each is loaded the first time it plays, never with preload: the web has only the hideout's at first (the rest come
## after the hideout is up, tools/split_pck.py "raidsound").
const TRACKS := {&"title": "title", &"hideout": "hideout"}
const STINGS := {&"raid": "sting_raid", &"extract": "sting_extract", &"death": "sting_death"}
const FILES := "res://audio/music/%s.ogg"
const BUS := &"Music"
## Each track's level (dB) under the bus: the bed sits well under the hideout's own sounds.
const TRACK_DB := {&"title": -4.0, &"hideout": -10.0}
const STING_DB := -5.0
const FADE := 1.5
## How far the bed drops while the radio or jukebox plays (dB under its level; silence, in practice).
const DUCK_DB := -40.0
const SILENT_DB := -60.0

static var _node: Music


## The music `name`. The loops are set to loop here, not in the .import files (those aren't committed in this repo).
static func stream_of(name: StringName) -> AudioStreamOggVorbis:
	var stream := load(FILES % (TRACKS[name] if TRACKS.has(name) else STINGS[name])) as AudioStreamOggVorbis
	if stream != null:
		stream.loop = TRACKS.has(name)
	return stream


## What the loop is (&"" = none).
var track := &""
var _loop: AudioStreamPlayer
var _sting: AudioStreamPlayer
## The loop's level right now (dB, eased toward its target) and how fast it eases (dB a second).
var _level := SILENT_DB
var _target := SILENT_DB
var _rate := 40.0
var _sting_pending := false


## Starts loop `name` (title or hideout), faded in; already playing: nothing changes.
static func play(name: StringName, fade := FADE) -> void:
	var node := _instance()
	if node == null or not TRACKS.has(name) or node.track == name:
		return
	node._start(name, fade)


## A sting (raid, extract or death): the loop fades out fast and the sting plays once.
static func sting(name: StringName) -> void:
	var node := _instance()
	if node == null or not STINGS.has(name):
		return
	node._fade_to(&"", 0.4)
	node._sting.stream = stream_of(name)
	node._sting.volume_db = STING_DB
	if node.is_inside_tree():
		node._sting.play()
	else:
		node._sting_pending = true


## Fades the loop out (a sting already playing carries on).
static func stop(fade := FADE) -> void:
	if _node != null and is_instance_valid(_node):
		_node._fade_to(&"", fade)


## The loop playing now (&"" = none), for the tests.
static func current() -> StringName:
	return _node.track if _node != null and is_instance_valid(_node) else &""


## The loop's level now (dB).
static func level_db() -> float:
	return _node._level if _node != null and is_instance_valid(_node) else SILENT_DB


static func _instance() -> Music:
	if _node != null and is_instance_valid(_node):
		return _node
	if OS.get_cmdline_user_args().has("--server"):
		return null   # (the game server has no one to play to)
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return null
	_node = Music.new()
	_node.name = "Music"
	_node.process_mode = Node.PROCESS_MODE_ALWAYS
	tree.root.add_child.call_deferred(_node)
	return _node


func _init() -> void:
	_loop = AudioStreamPlayer.new()
	_sting = AudioStreamPlayer.new()
	for player in [_loop, _sting]:
		player.bus = Hearing.bus(BUS)
		add_child(player)


func _start(name: StringName, fade: float) -> void:
	track = name
	_loop.stream = stream_of(name)   # (looped in their .import; rendered round a circle, so the end runs into the start)
	_level = SILENT_DB
	_loop.volume_db = _level
	if is_inside_tree():
		_loop.play()
	_set_target(fade)


func _fade_to(name: StringName, fade: float) -> void:
	track = name
	_set_target(fade)


func _set_target(fade: float) -> void:
	_target = _wanted_db()
	_rate = absf(_target - _level) / maxf(fade, 0.05)


func _wanted_db() -> float:
	if track == &"":
		return SILENT_DB
	var db: float = TRACK_DB.get(track, 0.0)
	if track == &"hideout" and (HideoutToys.radio_on or HideoutToys.jukebox_on):
		db += DUCK_DB
	return maxf(db, SILENT_DB)


func _ready() -> void:
	if _loop.stream != null and not _loop.playing and track != &"":
		_loop.play()
	if _sting_pending:
		_sting_pending = false
		_sting.play()


func _process(delta: float) -> void:
	var wanted := _wanted_db()
	if not is_equal_approx(wanted, _target):
		_target = wanted
		_rate = maxf(absf(_target - _level) / FADE, 10.0)
	_level = move_toward(_level, _target, _rate * delta)
	_loop.volume_db = _level
	if track == &"" and _level <= SILENT_DB + 0.01 and _loop.playing:
		_loop.stop()
