class_name HideoutToys
extends Node3D
## Things to do in the mess and the bunks (0.21.7, owner asked for all four; "fun to just roam around... in call with
## your friend late at night"): a radio you can switch on, the couch and the mess benches to sit on, darts, and a
## light switch for the bunks. Just for fun: nothing here is saved or changes how you play.
## The level (art_source/scripts/make_hideout.py) places them: Level/Seats, Level/Dartboard, Level/Quarters and the
## radio, darts and lights stations.

const RADIO_SONG := preload("res://audio/world/radio.wav")
const RADIO_KNOB := preload("res://audio/world/radio_on.wav")
## The hangout's jukebox (0.25.17): its own tune, made by tools/make_sounds.py like the radio's.
const JUKEBOX_SONG := preload("res://audio/world/jukebox.wav")
const SWITCH_CLACK := preload("res://audio/world/switch.wav")
const DARTS_FOV := 45.0      # zoomed in a little at the line, so the board's easier to see
const SEAT_REACH := 1.5
const SEATED_EYE := 0.72       # how far above the seat your eyes are, sitting
const LIGHTS_ON_ENERGY := Look.HIDEOUT_LIGHT
const LIGHTS_OFF_ENERGY := 0.12
const LIGHTS_FADE := 2.5       # how quickly the bunks go dark (per second)

const RADIO_UNIT_SIZE := 5.0
## Left on (or off) until the game closes, like a real radio.
static var radio_on := false
static var lights_on := true
static var jukebox_on := false

var walker: HideoutWalker
var environment: Environment
## The seat you're on (its Marker3D) or null; where you stood before sitting down.
var seat: Node3D
var _stood_at := Vector3.ZERO
## The gym's punching bag (0.36.39), or null.
var bag: PunchingBag
## Playing darts (standing at the line).
var darts := false
var darts_game: DartsGame
var _radio: AudioStreamPlayer3D
var _jukebox: AudioStreamPlayer3D
var _area := Rect2()
## 0 = the lights on, 1 = off (fades).
var _off := 0.0
var flicker := 1.0   # (HideoutWar: the lights dip when a shell lands up top)
var _glows: MultiMeshInstance3D
var _tv_light: OmniLight3D
var _bunk_light: OmniLight3D
var _lamp_glow: Node   # (HideoutGlow, in the level)


func setup(level: Node3D, who: HideoutWalker, env: Environment) -> void:
	walker = who
	environment = env
	_lamp_glow = level.get_node_or_null("Glow")
	var board := level.get_node_or_null("Dartboard") as Node3D
	if board != null:
		darts_game = DartsGame.new()
		darts_game.name = "Darts"
		add_child(darts_game)
		darts_game.setup(board, who)
	var quarters := level.get_node_or_null("Quarters") as Node3D
	if quarters != null:
		_area = quarters.get_meta("area")
		_build_radio(quarters.get_meta("radio"))
		_build_dark(quarters)
	var life := level.get_node_or_null("Life") as Node3D
	if life != null and life.has_meta(&"bag"):   # (0.36.39: the gym's punching bag)
		bag = PunchingBag.new()
		bag.name = "PunchingBag"
		add_child(bag)
		bag.setup(life)
	var den := level.get_node_or_null("Hangout") as Node3D
	if den != null:
		_jukebox = _music(den.get_meta("jukebox"), JUKEBOX_SONG, -6.0, 3.0, 24.0, jukebox_on)


## Sitting or playing darts: the hideout's own prompts and USE wait until you get up.
func busy() -> bool:
	return seat != null or darts


## What the world does with a station's use: true if it's one of these.
func use(id: String) -> bool:
	match id:
		"radio":
			switch_radio(not radio_on)
		"lights":
			switch_lights(not lights_on)
		"jukebox":
			switch_jukebox(not jukebox_on)
		"darts":
			start_darts()
		"bag":
			if bag != null:
				bag.punch(walker.camera.global_position - Vector3.UP * 0.3)
				Network.main.send_hideout_act("punch", walker.camera.global_position - Vector3.UP * 0.3)   # (party mates see it, 0.39.0)
		_:
			return false
	return true


## Keys while sitting or playing: the use key, jump or Esc gets you up; a click throws a dart. True if used.
func handle_input(event: InputEvent) -> bool:
	if not busy():
		return false
	if event.is_action_pressed("interact") or event.is_action_pressed("jump") or event.is_action_pressed("ui_cancel"):
		stand_up()
		return true
	return darts and darts_game.handle_input(event)


func _process(delta: float) -> void:
	if busy() and Input.get_vector("move_left", "move_right", "move_forward", "move_back").length() > 0.5:
		stand_up()   # (walking off)
	_update_dark(delta)


# --- Sitting ---------------------------------------------------------------------------------

## The seat you're next to and looking at (of several, the one you look at most directly), or null.
func seat_in_reach() -> Node3D:
	var level := get_parent().get_node_or_null("Level")
	if level == null or not level.has_node("Seats") or busy():
		return null
	var best: Node3D = null
	var best_score := INF
	for node: Node in level.get_node("Seats").get_children():
		var marker := node as Node3D
		if marker.has_meta(&"taken"):
			continue                       # (someone of the crew's sat there: HideoutCrew)
		var to := marker.global_position - walker.global_position
		if to.y < -0.4 or to.y > 1.4:
			continue                       # (0.25.37, owner: "i can sit on snack bar chairs from upstairs")
		to.y = 0.0
		var d := to.length()
		if d >= SEAT_REACH or (d >= 0.5 and walker.facing().dot(to / d) <= 0.3):
			continue
		var score := UseAim.score(seat_off(marker), d, false)
		if score < best_score:
			best = marker
			best_score = score
	return best


## How far off your view a seat is (UseAim.off).
func seat_off(marker: Node3D) -> float:
	var at := marker.global_position
	return UseAim.off(walker.camera, at, at + Vector3.UP * UseAim.SEAT_BACK, UseAim.SEAT)


func sit(on: Node3D) -> void:
	stand_up()
	walker.straighten()   # (0.28.3: sitting down from a crouch or prone, you sit up straight)
	seat = on
	_stood_at = walker.global_position
	_pin(true)
	walker.global_position = on.global_position + Vector3.DOWN * (HideoutWalker.EYE_HEIGHT - SEATED_EYE)
	walker.rotation.y = on.global_rotation.y
	walker.look(0.0, 0.0)


## Back on your feet (from a seat or the darts line).
func stand_up() -> void:
	if seat != null:
		walker.global_position = _stood_at
		seat = null
	if darts:
		darts = false
		darts_game.end()
		walker.camera.fov = HideoutWalker.FOV
	_pin(false)


## Holds you still (looking round is still fine), without bumping into the seat you're on.
func _pin(on: bool) -> void:
	walker.pinned = on
	walker.velocity = Vector3.ZERO
	(walker.get_node("CollisionShape3D") as CollisionShape3D).disabled = on and seat != null


# --- Darts (scripts/darts_game.gd) -----------------------------------------------------------

## To the line, facing the board.
func start_darts() -> void:
	if darts_game == null:
		return
	stand_up()
	var spot := get_parent().get_node("Level/Stations/darts") as Node3D
	walker.straighten()   # (0.28.3: you stand at the line to throw)
	walker.global_position = Vector3(spot.global_position.x, walker.global_position.y, spot.global_position.z)
	var to := darts_game.board.global_position - walker.global_position
	walker.rotation.y = atan2(-to.x, -to.z)
	darts = true
	walker.camera.fov = DARTS_FOV
	_pin(true)
	darts_game.begin()


# --- The radio -------------------------------------------------------------------------------

func _build_radio(at: Vector3) -> void:
	_radio = AudioStreamPlayer3D.new()
	_radio.name = "Radio"
	_radio.stream = Ambience.looped(RADIO_SONG)
	# Heard all over the hideout while it plays (0.25.22, owner), loudest by the radio, fading gently as you walk
	# away (it used to stop 22 m off): about 20 dB down at the far end of the hub, 26 at the range's far targets.
	_radio.volume_db = -8.0
	_radio.unit_size = RADIO_UNIT_SIZE
	_radio.max_distance = 0.0   # (no limit)
	_radio.bus = Hearing.world_bus()
	add_child(_radio)
	_radio.global_position = at
	if radio_on:
		_radio.play()


func switch_radio(on: bool) -> void:
	radio_on = on
	if _radio == null:
		return
	Effects.sound_at(self, RADIO_KNOB, _radio.global_position, -10.0, 0.05, 1.0, 3.0, 20.0)
	if on:
		_radio.play()
	else:
		_radio.stop()


func radio_playing() -> bool:
	return _radio != null and _radio.playing


# --- The hangout's jukebox (0.25.17) -----------------------------------------------------------

func _music(at: Vector3, song: AudioStream, db: float, unit: float, reach: float, on: bool) -> AudioStreamPlayer3D:
	var player := AudioStreamPlayer3D.new()
	player.stream = Ambience.looped(song)
	player.volume_db = db
	player.unit_size = unit
	player.max_distance = reach
	player.bus = Hearing.world_bus()
	add_child(player)
	player.global_position = at
	if on:
		player.play()
	return player


func switch_jukebox(on: bool) -> void:
	jukebox_on = on
	if _jukebox == null:
		return
	Effects.sound_at(self, SWITCH_CLACK, _jukebox.global_position, -12.0, 0.05, 1.0, 3.0, 20.0)
	if on:
		_jukebox.play()
	else:
		_jukebox.stop()


func jukebox_playing() -> bool:
	return _jukebox != null and _jukebox.playing


# --- The bunks' lights -----------------------------------------------------------------------

## With the lights off the whole bunker goes dark (0.22.1, owner), but the fairy lights and the TV stay on.
func _build_dark(quarters: Node3D) -> void:
	var points: PackedVector3Array = quarters.get_meta("glows")
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	var bulb := BoxMesh.new()
	bulb.size = Vector3(0.08, 0.1, 0.08)
	multi.mesh = bulb
	multi.instance_count = points.size()
	for k in points.size():
		multi.set_instance_transform(k, Transform3D(Basis(), points[k] + Vector3.UP * 0.09))   # (the bulb, over its light)
	_glows = MultiMeshInstance3D.new()
	_glows.name = "FairyLights"
	_glows.multimesh = multi
	_glows.material_override = Effects.unshaded(Color(1.0, 0.86, 0.6))
	_glows.visible = false
	add_child(_glows)
	var tv: Vector3 = quarters.get_meta("tv")
	var screen := MeshInstance3D.new()
	screen.name = "TVScreen"
	var quad := BoxMesh.new()
	quad.size = Vector3(0.012, 0.42, 0.56)
	screen.mesh = quad
	screen.material_override = Effects.unshaded(Color(0.45, 0.6, 0.85))
	screen.position = tv
	_glows.add_child(screen)
	_tv_light = _omni(tv + Vector3(0.5, 0.0, 0.0), Color(0.5, 0.65, 1.0), 4.5)
	var middle := Vector3.ZERO
	for p in points:
		middle += p
	_bunk_light = _omni(middle / maxf(1.0, points.size()) + Vector3.DOWN * 0.4, Color(1.0, 0.8, 0.55), 7.0)


func _omni(at: Vector3, color: Color, reach: float) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.light_color = color
	light.omni_range = reach
	light.light_energy = 0.0
	light.shadow_enabled = false
	light.visible = false
	add_child(light)
	light.position = at
	return light


func switch_lights(on: bool) -> void:
	lights_on = on
	var switch := get_parent().get_node_or_null("Level/Stations/lights") as Node3D
	Effects.sound_at(self, SWITCH_CLACK, switch.global_position + Vector3.UP * 1.3 if switch else walker.global_position,
		-6.0, 0.05, 1.0, 3.0, 20.0)


## The switch is for the whole bunker (0.22.1, owner): off, the hideout's light dims everywhere and stays dimmed
## wherever you walk. (0.21.7 dimmed it only while you stood in the bunks.)
func _update_dark(delta: float) -> void:
	_off = move_toward(_off, 0.0 if lights_on else 1.0, LIGHTS_FADE * delta)
	if environment != null:
		environment.ambient_light_energy = lerpf(LIGHTS_ON_ENERGY, LIGHTS_OFF_ENERGY, _off) * flicker
		environment.background_energy_multiplier = environment.ambient_light_energy / LIGHTS_ON_ENERGY   # (seen through hairline cracks: as dark as the floor)
	if _lamp_glow != null:   # (the glow round the bulbs and lanterns goes with the lights)
		_lamp_glow.call(&"set_lights", (1.0 - _off) * minf(flicker, 1.0) if _off > 0.0 or flicker != 1.0 else 1.0)
	var on := _off > 0.01
	if _glows != null:
		_glows.visible = on
		_tv_light.visible = on
		_bunk_light.visible = on
		var flicker := 0.85 + 0.15 * sin(Time.get_ticks_msec() * 0.011) * sin(Time.get_ticks_msec() * 0.0037)
		_tv_light.light_energy = _off * 0.9 * flicker
		_bunk_light.light_energy = _off * 0.6
