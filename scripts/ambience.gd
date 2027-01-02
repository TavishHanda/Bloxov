class_name Ambience
extends Node
## The raid's background sound (Sound update 0.20.5), for the local player only: a steady background noise (0.40.77),
## wind outdoors, birds and insects in
## the woods, the creek and the waterfall where they are, the war rumbling far off now and then, and a quiet room
## tone indoors. Everything fades smoothly as you move; it all goes through the Ambience bus.

## The background noise of a raid (0.40.77, owner): steady open air, fainter indoors. The Ambience slider mutes it.
## Since 0.41.103 it and WIND are recordings of wind in trees (tools/make_wind.py).
## The raid's sounds are loaded as the raid starts, never with preload: the web downloads them after the hideout is up
## (tools/split_pck.py, "raidsound").
const SOUNDS := "res://audio/ambience/%s.wav"
const RUMBLE_TAKES := 3
## The hideout's own (0.30.2, owner: it sounded like the ocean, and the random noises had to go): three quiet, steady
## beds of different lengths, so the loop never lines up. A deep room rumble, a low ventilation rumble and an
## electrical hum; no one-off sounds and no war overhead.
const BUNKER_BEDS: Array[AudioStream] = [preload("res://audio/ambience/bunker_air.wav"),
	preload("res://audio/ambience/bunker_vent.wav"), preload("res://audio/ambience/bunker_hum.wav")]
const BUNKER_BED_DB: Array[float] = [-31.0, -35.0, -34.0]
## A fixed detune per bed, so the three never line up exactly (no random drift).
const BUNKER_BED_PITCH: Array[float] = [0.997, 1.0, 1.003]
const BUS := &"Ambience"
## Loudness (dB) of each at full: quiet, under the game.
const AIR_DB := -25.0   # (about 10 dB under your own walking step; it is noise, so keep it low)
const WIND_DB := -22.0
const WOODS_DB := -20.0
const ROOM_DB := -30.0
const CREEK_DB := -26.0   # (0.20.10, owner: water "way too loud")
const WATERFALL_DB := -20.0
const RUMBLE_DB := -16.0
## A rumble swells in over this long (s) instead of starting with a thump, so it's never taken for a shot (0.43.0).
const RUMBLE_SWELL := 0.7
## Trees within WOODS_RADIUS m for the birds at full.
const WOODS_RADIUS := 25.0
const WOODS_FULL := 12
const CHECK_EVERY := 0.25
const FADE := 1.5   # (dB-ish per second of linear fade, see _fade)
## A fight dips the raid's ambience (0.30.3): -5 dB while a shot you can hear is within 50 m, ramping over 0.25 s.
## Someone else's footsteps close by add a shorter dip on top. Rumbles keep their own level.
const DUCK_DB := -5.0
const DUCK_RAMP := 0.25
const STEP_DUCK_DB := -2.5

var listener: Node3D
## True in the hideout: only the steady bunker beds (no wind, birds, water or war down there).
var bunker := false
var _air: AudioStreamPlayer
var _wind: AudioStreamPlayer
var _woods: AudioStreamPlayer
var _room: AudioStreamPlayer
var _creek: AudioStreamPlayer3D
var _waterfall: AudioStreamPlayer3D
var _check_left := 0.0
var _waterfall_placed := false
var _woods_level := 0.0
var _rumble_left := 0.0
var _dice := RandomNumberGenerator.new()
## The hideout's beds and the loudness (linear) each is faded toward.
var _beds: Array[AudioStreamPlayer] = []
var _bed_target: Array[float] = []
var _rumble_takes: Array[AudioStream] = []
## The raid's current fight duck in dB (0 when quiet, DUCK_DB in a fight).
var _duck_db := 0.0


## Starts the ambience for `who` (the local player) in their raid.
static func start(who: Node3D) -> Ambience:
	var ambience := Ambience.new()
	ambience.name = "Ambience"
	ambience.listener = who
	who.add_child(ambience)
	return ambience


## The hideout's background sound (0.30.2): the bunker's steady room tone, with no one-off noises.
static func start_bunker(parent: Node) -> Ambience:
	var ambience := Ambience.new()
	ambience.name = "Ambience"
	ambience.bunker = true
	parent.add_child(ambience)
	return ambience


func _ready() -> void:
	Hearing.bus(BUS)
	_rumble_left = _dice.randf_range(15.0, 40.0)
	if not bunker:
		_air = _loop(sound("raid_air"))
		for i in RUMBLE_TAKES:
			_rumble_takes.append(sound("rumble%d" % (i + 1)))
	_wind = _loop(null if bunker else sound("wind"))
	_woods = _loop(null if bunker else sound("woods"))
	_room = _loop(null if bunker else sound("room"))
	_creek = _loop_at(null if bunker else sound("creek"), 3.0, 22.0)
	_waterfall = _loop_at(null if bunker else sound("waterfall"), 5.0, 45.0)
	_creek.stop()
	_waterfall.stop()   # (both until the map says where they are)
	if bunker:
		_room.stop()
		for i in BUNKER_BEDS.size():
			var bed := _loop(BUNKER_BEDS[i])
			bed.pitch_scale = BUNKER_BED_PITCH[i]
			_beds.append(bed)
			_bed_target.append(db_to_linear(BUNKER_BED_DB[i]))


## One of the raid's background sounds.
static func sound(called: String) -> AudioStream:
	return load(SOUNDS % called) as AudioStream


## A copy of `stream` that repeats end to start (the files are made to loop without a seam; .import files aren't
## kept in git, so it's set here). Loops always start at the beginning (0.22.8): on the web Godot repeats a loop from
## where it was started, so one started near its end (they used to start at a random point) repeated a few
## milliseconds over and over as a loud buzz.
static func looped(stream: AudioStream) -> AudioStream:
	var wav := stream as AudioStreamWAV
	if wav == null or wav.loop_mode != AudioStreamWAV.LOOP_DISABLED:
		return stream
	wav = wav.duplicate() as AudioStreamWAV
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = int(wav.get_length() * wav.mix_rate)
	return wav


func _loop(stream: AudioStream) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.stream = looped(stream)
	player.bus = BUS
	player.volume_linear = 0.0
	add_child(player)
	player.play()
	return player


func _loop_at(stream: AudioStream, unit_size: float, reach: float) -> AudioStreamPlayer3D:
	var player := AudioStreamPlayer3D.new()
	player.stream = looped(stream)
	player.bus = BUS
	player.unit_size = unit_size
	player.max_distance = reach
	player.top_level = true
	add_child(player)
	player.play()
	return player


func _map() -> BoxMap:
	for node in RaidScope.nodes(listener, &"box_maps"):
		return node as BoxMap
	return null


func _process(delta: float) -> void:
	if bunker:
		_bunker(delta)
		return
	if listener == null or not listener.is_inside_tree():
		return
	var indoors := Hearing.indoors
	_check_left -= delta
	if _check_left <= 0.0:
		_check_left = CHECK_EVERY
		var map := _map()
		if map and not _waterfall_placed:
			_waterfall_placed = true
			var fall := map.get_parent().get_node_or_null("WaterfallSheet") as Node3D
			if fall:
				_waterfall.global_position = fall.global_position
				_waterfall.play()
		var water := map.nearest_water(listener.global_position) if map else Vector3.INF
		if water != Vector3.INF:
			_creek.global_position = water
			if not _creek.playing:
				_creek.play()
		_woods_level = clampf(float(map.trees_near(listener.global_position, WOODS_RADIUS)) / WOODS_FULL, 0.0, 1.0) if map else 0.0
	_duck(delta)
	_fade(_air, db_to_linear(AIR_DB) * (0.3 if indoors else 1.0) * db_to_linear(_duck_db), delta)
	_fade(_wind, db_to_linear(WIND_DB) * (0.25 if indoors else 1.0) * db_to_linear(_duck_db), delta)
	_fade(_woods, db_to_linear(WOODS_DB) * _woods_level * (0.3 if indoors else 1.0) * db_to_linear(_duck_db), delta)
	_fade(_room, (db_to_linear(ROOM_DB) if indoors else 0.0) * db_to_linear(_duck_db), delta)
	_creek.volume_db = CREEK_DB - (8.0 if indoors else 0.0) + _duck_db
	_waterfall.volume_db = WATERFALL_DB - (8.0 if indoors else 0.0) + _duck_db
	_rumbles(delta, RUMBLE_DB, 0.8)


## The hideout's sound (0.30.2): three steady beds, faded in and kept at a fixed quiet level. No random one-off sounds.
func _bunker(delta: float) -> void:
	for i in _beds.size():
		_fade(_beds[i], _bed_target[i], delta * 0.15)


## The raid's fight duck (0.30.3): down to DUCK_DB while a shot you can hear is about, plus a shorter dip for someone
## close by. Ramps at 5 dB per 0.25 s, so it is quick but not a click.
func _duck(delta: float) -> void:
	var want := 0.0
	if Hearing.fight_left > 0.0:
		want += DUCK_DB
	if Hearing.step_left > 0.0:
		want += STEP_DUCK_DB
	_duck_db = move_toward(_duck_db, want, delta * absf(DUCK_DB) / DUCK_RAMP)


## Now and then, the war rumbling far off (`db` loud, pitched from `low_pitch` to 1.1: lower sounds farther/deeper).
## True when one started this frame.
func _rumbles(delta: float, db: float, low_pitch: float) -> bool:
	_rumble_left -= delta
	if _rumble_left <= 0.0:
		if Hearing.hushed():
			_rumble_left = 2.0   # (someone is shooting far off: the war waits its turn, 0.43.0)
			return false
		_rumble_left = _dice.randf_range(25.0, 70.0)
		var rumble := AudioStreamPlayer.new()
		rumble.stream = _rumble_takes[_dice.randi() % _rumble_takes.size()]
		rumble.bus = BUS
		var loud := db + _dice.randf_range(-4.0, 2.0)
		rumble.volume_db = loud - 30.0
		rumble.pitch_scale = _dice.randf_range(low_pitch, 1.1)
		add_child(rumble)
		rumble.finished.connect(rumble.queue_free)
		rumble.play()
		rumble.create_tween().tween_property(rumble, "volume_db", loud, RUMBLE_SWELL)
		return true
	return false


## Moves `player`'s loudness toward `target` (linear), smoothly.
func _fade(player: AudioStreamPlayer, target: float, delta: float) -> void:
	player.volume_linear = move_toward(player.volume_linear, target, delta * FADE * maxf(target, 0.05))
