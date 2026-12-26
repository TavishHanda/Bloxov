class_name ExpeditionCutscene
extends Node3D
## The expedition's ending (0.38.0, owner 2026-11-20: "some cool animation/cutscene of u leaving"; remade 0.40.80, owner
## 2026-12-22: beating the game deserves a proper one, with "a little bit of that safe haven... a bunch of NPCs...
## a market"). About 40 seconds in five shots, then the end card:
##   1 the truck rolls out of the garage at dawn, the crew waving it off   2 down the ramp into the sea
##   3 across open water, the haven's lights coming up out of the haze     4 in past the breakwater, up the slipway
##   5 on foot through the gate and the market, up over the lights to the lighthouse, and away to black.
## A key or tap skips to the end card, another leaves it; it ends back in the (new, wiped) hideout.
## The sets are models (art_source/scripts/make_haven.py), the people HavenPeople. Never on the server, never synced.

const SCENE := "res://scenes/expedition_cutscene.tscn"
const HIDEOUT := "res://scenes/hideout_world.tscn"
## When each shot starts (seconds), the last being the end card's black; the music (tools/make_music.py expedition())
## is written to these.
const SHOTS := [0.0, 6.0, 10.5, 16.5, 22.0, 35.0]
const CARD := 35.0
const LENGTH := 43.0
const FADE_OUT := 2.6        # the last shot's fade to the black
const DIP := 0.22            # the quick dip to black between shots
const SETS := "res://assets/models/props/haven/haven_%s.glb"
## The background download (the WebPacks autoload's script: its state is static).
const PACKS := preload("res://scripts/web_packs.gd")
const MUSIC := preload("res://audio/music/expedition.ogg")
const ENGINE := preload("res://audio/world/generator.wav")
const SEA := preload("res://audio/ambience/creek.wav")
const WIND := preload("res://audio/ambience/wind.wav")
const SPLASH := preload("res://audio/world/splash_big.wav")
const DOOR := preload("res://audio/world/heavy_door.wav")
const MARKET := preload("res://audio/world/market.wav")
const SEA_SHADER := preload("res://assets/shaders/open_sea.gdshader")
const RIPPLES := preload("res://assets/textures/water/ripples.png")
## The truck's part models (build_truck), one per part.
const TRUCK_MODELS := "res://assets/models/props/truck/truck_%s.glb"
## Where the two sets stand (the truck drives toward +z; the town's own origin is the scene's).
const SHORE_AT := Vector3(0.0, 0.0, -700.0)
## How deep the truck floats (its wheels' height, the sea being 0), and the moment it meets the water.
const FLOAT := -0.95
const SPLASH_AT := 8.35
## How long to wait for the sets when the web build is still downloading them (they come with the raid's files).
const WAIT_MOST := 25.0
## The trip number the line shows (set by the hideout before changing scene).
static var trips := 1
## Upgrade points the trip added to the shared pool (0 once the pool is full), and who went (a name, or "").
static var points := Expedition.POINTS
static var who := ""
## Their character id and skin, for the walk through the market.
static var who_id := "vega"
static var who_skin := ""

var _time := 0.0
var _shot := -1
var _waited := 0.0
var _built := false
var _warm := 0               # frames still to draw unseen before it starts (each shot once, so nothing hitches later)
var _truck: Node3D
var _camera: Camera3D
var _env: Environment
var _sky: ProceduralSkyMaterial
var _sun: DirectionalLight3D
var _sea: ShaderMaterial
var _spray: CPUParticles3D
var _crew: HavenPeople
var _people: HavenPeople
var _you: PixelModel
var _you_pose: BodyPose
var _gulls: Array[Node3D] = []
var _beam: Node3D
var _headlights: SpotLight3D
var _sets := {}                # set name -> its model
var _halos: MultiMeshInstance3D   # the haven's windows from far off
var _sounds := {}
var _splashed := false
var _fade: ColorRect
var _card: Control
var _lines: Array[Label] = []
var _hint: Label
var _bars: Array[ColorRect] = []
var _music: AudioStreamPlayer
var _done := false


func _ready() -> void:
	Music.stop(1.0)
	_camera = Camera3D.new()
	_camera.far = 900.0
	add_child(_camera)
	_camera.make_current()
	_build_overlay()
	_truck = build_truck()
	add_child(_truck)
	if PACKS.raid_ready():
		_build()
	else:
		PACKS.pace("fast")


func _process(delta: float) -> void:
	if not _built:
		_waited += delta
		if PACKS.raid_ready():
			_build()
		elif _waited > WAIT_MOST:   # (no sets to show: straight to the end card)
			_built = true
			_time = CARD
		return
	if _warm > 0:   # behind the black: every shot drawn once first, so its shaders are built before it's seen
		_warm -= 1
		_place(SHOTS[_warm % (SHOTS.size() - 1)] + 1.5)
		_fade.color.a = 1.0
		if _warm == 0:
			_shot = -1
			_music.play()
		return
	_time += minf(delta, 0.1)
	_place(_time)
	if _time >= LENGTH:
		_finish()


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey or event is InputEventMouseButton or event is InputEventScreenTouch) or not event.is_pressed() \
			or event.is_echo():
		return
	if _time > CARD + 1.0:
		_finish()
	elif _time > 1.0 and _time < CARD:
		_time = CARD   # (skipped: what the trip earned is still worth seeing)
		_music.seek(CARD)


func _finish() -> void:
	if _done:
		return
	_done = true
	get_tree().change_scene_to_file(HIDEOUT)


# --- The film -----------------------------------------------------------------------------------------------------

static func _ease(t: float, from: float, to: float) -> float:
	return smoothstep(from, to, t)


## Everything where it is at time `t`.
func _place(t: float) -> void:
	var shot := 0
	while shot < SHOTS.size() - 1 and t >= SHOTS[shot + 1]:
		shot += 1
	if _sun != null and shot != _shot:
		_shot = shot
		_start_shot(shot)
	var into: float = t - SHOTS[shot]
	if _sun != null:
		match shot:
			0: _shot_leaving(t)
			1: _shot_splash(t)
			2: _shot_sea(into)
			3: _shot_arriving(into)
			4: _shot_market(into)
		_every_shot(t, shot)
	_texts(t, shot, into)


func _start_shot(shot: int) -> void:
	var home := shot <= 1
	_crew.visible = home
	_crew.process_mode = Node.PROCESS_MODE_INHERIT if home else Node.PROCESS_MODE_DISABLED
	_people.visible = shot >= 3
	_people.process_mode = Node.PROCESS_MODE_INHERIT if shot >= 3 else Node.PROCESS_MODE_DISABLED
	_you.visible = shot == 4
	_spray.emitting = false
	(_sets["shore"] as Node3D).visible = home
	(_sets["town"] as Node3D).visible = not home
	_halos.visible = shot == 2
	_headlights.visible = shot < 4   # (parked behind you it would only bleach your back)
	_light(home)
	if shot == 2:   # (further out it's greyer and darker, so the haven's lights carry)
		_env.fog_light_color = Color(0.5, 0.43, 0.5)
		_env.fog_density = 0.0036
		_sun.light_energy = 0.55
		_sky.sky_horizon_color = Color(0.86, 0.5, 0.4)
		_sky.ground_horizon_color = _env.fog_light_color
		_sea.set_shader_parameter("sky", _env.fog_light_color.lerp(_sky.sky_horizon_color, 0.35))
	if shot == 4 or shot == 5:   # (parked on the quay, behind you as you walk in)
		_sit_truck(Vector3(0.0, 1.2, 7.6), 0.0, 0.0)


## Dawn at the shore, the sun going down behind you at the haven.
func _light(dawn: bool) -> void:
	var haze := Color(0.67, 0.66, 0.68) if dawn else Color(0.8, 0.54, 0.46)
	_env.fog_light_color = haze
	_env.fog_density = 0.0045 if dawn else 0.0046
	_env.ambient_light_color = Color(0.62, 0.68, 0.8) if dawn else Color(0.6, 0.56, 0.72)
	_env.ambient_light_energy = 0.7 if dawn else 0.62
	_sky.sky_top_color = Color(0.3, 0.42, 0.6) if dawn else Color(0.17, 0.22, 0.42)
	_sky.sky_horizon_color = Color(0.93, 0.74, 0.58) if dawn else Color(0.96, 0.56, 0.36)
	_sky.ground_horizon_color = _sky.sky_horizon_color
	_sky.ground_bottom_color = Color(0.2, 0.25, 0.3)
	_sun.light_color = Color(1.0, 0.86, 0.7) if dawn else Color(1.0, 0.68, 0.46)
	_sun.light_energy = 0.8 if dawn else 0.8
	_sun.rotation_degrees = Vector3(-19.0, 28.0, 0.0) if dawn else Vector3(-15.0, 207.0, 0.0)
	_sea.set_shader_parameter("sky", haze.lerp(_sky.sky_horizon_color, 0.5))
	_sea.set_shader_parameter("sun_colour", _sun.light_color)
	_sea.set_shader_parameter("sun_from", _sun.basis.z)


## The truck with its wheels' middle at `at`, nose `down` (radians), rolled `roll`.
func _sit_truck(at: Vector3, down: float, roll: float) -> void:
	_truck.position = at
	_truck.rotation = Vector3(down, 0.0, roll)


## The truck leaving the shore at time `t`: out of the garage, across the apron, down the ramp and afloat.
func _leave_truck(t: float) -> void:
	var z := -34.0 + 3.6 * maxf(0.0, t - 0.7) + 0.27 * maxf(0.0, t - 0.7) ** 2 if t < 6.0 else 0.0
	if t >= 6.0:
		z = lerpf(-7.6, 3.4, clampf((t - 6.0) / 2.35, 0.0, 1.0)) if t < SPLASH_AT else 3.4 + (t - SPLASH_AT) * 4.6
	var road := 2.4 - maxf(0.0, z + 4.0) * 4.6 / 13.5   # (the ramp, make_haven.py shore())
	var slope := atan2(4.6, 13.5) * smoothstep(-6.0, -2.0, z)
	var k := t - SPLASH_AT
	var y := maxf(road, FLOAT) if k < 0.0 else FLOAT - 0.28 * exp(-k * 1.6) * cos(k * 4.0) + 0.05 * sin(k * 2.0)
	if k >= 0.0:
		slope = slope * exp(-k * 2.2) + 0.03 * sin(k * 2.4)
	var rumble := 0.012 * sin(t * 31.0) if k < 0.0 else 0.0
	_sit_truck(SHORE_AT + Vector3(0.0, y + rumble, z), slope, 0.006 * sin(t * 5.0) if k < 0.0 else 0.025 * sin(k * 1.7))


func _shot_leaving(t: float) -> void:
	_leave_truck(t)
	var k := _ease(t, 0.0, 6.0)
	_camera.fov = 48.0
	_camera.position = SHORE_AT + Vector3(3.3, 3.5, -2.2).lerp(Vector3(4.6, 4.3, -1.2), k)
	_camera.look_at(SHORE_AT + Vector3(0.0, 4.4, -21.0).lerp(_truck.position - SHORE_AT + Vector3(-0.3, 1.7, 0.0), _ease(t, 1.5, 4.5)))


func _shot_splash(t: float) -> void:
	_leave_truck(t)
	_camera.fov = 52.0
	_camera.position = SHORE_AT + Vector3(8.6, 1.15, 13.5) + Vector3(0.4, 0.25, 1.2) * (t - 6.0) / 4.5
	_camera.look_at(_truck.position + Vector3(0.0, 1.5, 1.0))
	_spray.position = _truck.position + Vector3(0.0, 1.0, 3.3)
	_spray.emitting = t > SPLASH_AT - 0.12 and t < SPLASH_AT + 0.75
	if t >= SPLASH_AT and not _splashed and _warm == 0:
		_splashed = true
		(_sounds["splash"] as AudioStreamPlayer).play()


func _shot_sea(into: float) -> void:
	var z := -215.0 + into * 8.5
	_sit_truck(Vector3(0.0, FLOAT + 0.09 * sin(into * 2.1), z), 0.035 * sin(into * 1.7), 0.03 * sin(into * 1.25))
	var k := _ease(into, 0.0, 6.0)
	_camera.fov = lerpf(50.0, 38.0, k)
	_camera.position = Vector3(lerpf(6.5, 2.6, k), lerpf(2.6, 6.6, k), z - lerpf(9.0, 20.0, k))
	_camera.look_at(Vector3(lerpf(0.0, 0.8, k), lerpf(1.6, -1.5, k), z + lerpf(6.0, 60.0, k)))


func _shot_arriving(into: float) -> void:
	# in past the breakwater, then the wheels take the slipway
	var z := -30.0 + into * 8.6 - into * into * 0.36
	var road := -1.6 + (z + 7.0) * 2.8 / 16.0           # (the slipway, make_haven.py town())
	var climbing := smoothstep(-6.0, 0.0, z)
	var y := maxf(FLOAT + 0.05 * sin(into * 2.2) * (1.0 - climbing), road)
	_sit_truck(Vector3(0.0, y, z), -atan2(2.8, 16.0) * climbing, 0.02 * sin(into * 1.5) * (1.0 - climbing))
	_camera.fov = 46.0
	_camera.position = Vector3(-7.4, 3.5, 11.0).lerp(Vector3(-6.2, 3.1, 13.5), into / 5.5)
	_camera.look_at(Vector3(-0.4, 1.6, -14.0).lerp(Vector3(-0.6, 2.2, 2.0), _ease(into, 0.5, 5.5)))


func _shot_market(into: float) -> void:
	# You, on foot, in through the gate; the camera walks behind, then lifts off over the lights.
	var z := 14.8 + into * 2.05
	_you.position = Vector3(-0.15, 1.2, z)
	_you.rotation.y = PI   # (the models face -z)
	var up := _ease(into, 6.8, 13.0)
	var back := lerpf(3.4, 9.0, up)
	_camera.fov = lerpf(58.0, 52.0, up)
	_camera.position = Vector3(lerpf(0.95, 0.0, up) + 0.03 * sin(into * 4.1), 1.2 + lerpf(2.0, 9.2, up) + 0.02 * sin(into * 8.2) * (1.0 - up), z - back)
	_camera.look_at(Vector3(0.0, lerpf(lerpf(4.1, 2.8, _ease(into, 1.5, 4.5)), 10.5, up), z + lerpf(6.0, 34.0, up)))


## What runs through all of it: the sea's wake, gulls, the lighthouse, the sounds.
func _every_shot(t: float, shot: int) -> void:
	var afloat := (shot == 1 and t > SPLASH_AT) or shot == 2 or (shot == 3 and _truck.position.z < -4.0)
	var stern := _truck.position.z - 2.6
	_sea.set_shader_parameter("boat", Vector4(0.0, stern, 1.0 if afloat else 0.0, 46.0 if shot > 1 else clampf((t - SPLASH_AT) * 5.0, 0.5, 46.0)))
	if shot == 2 or shot == 3:
		_spray.position = _truck.position + Vector3(0.0, 0.9, 3.4)
	_beam.rotation.y = t * 0.7
	for k in _gulls.size():
		var gull := _gulls[k]
		var a := t * (0.32 + 0.05 * k) + k * 1.3
		var r := 9.0 + 3.5 * k
		var middle := SHORE_AT + Vector3(6.0, 13.0, 6.0) if shot <= 1 else (Vector3(-4.0, 12.0, _truck.position.z + 34.0) if shot == 2 else Vector3(-2.0, 13.0, -14.0 if shot == 3 else 48.0))
		gull.position = middle + Vector3(cos(a) * r, sin(t * 0.8 + k) * 1.2 + k * 0.7, sin(a) * r)
		gull.rotation = Vector3(0.0, -a, 0.35)
		var flap := sin(t * 9.0 + k * 2.0) * (0.25 + 0.35 * maxf(0.0, sin(t * 0.9 + k)))
		(gull.get_child(1) as Node3D).rotation.z = flap
		(gull.get_child(2) as Node3D).rotation.z = -flap
	var out := 1.0 - _ease(t, CARD - FADE_OUT, CARD)
	var driving := (1.0 if shot <= 3 else 0.0) * _ease(t, 0.3, 1.2)
	_level("engine", driving * (0.5 if shot == 2 else 0.8))
	(_sounds["engine"] as AudioStreamPlayer).pitch_scale = 0.75 + 0.1 * sin(t * 0.7) + (0.12 if afloat else 0.0)
	_level("sea", (0.75 if shot >= 1 and shot <= 3 else 0.25) * out)
	_level("wind", (0.9 if shot == 2 else 0.35) * out)
	_level("market", _ease(t, SHOTS[3] + 2.0, SHOTS[4] + 2.5) * out)


func _level(sound: String, amount: float) -> void:
	var player := _sounds[sound] as AudioStreamPlayer
	player.volume_db = float(player.get_meta(&"db")) + linear_to_db(maxf(amount, 0.0001))


func _texts(t: float, shot: int, into: float) -> void:
	var dark := clampf(1.0 - (t - 0.2) / 1.1, 0.0, 1.0)
	if shot > 0 and shot < SHOTS.size() - 1:
		dark = maxf(dark, 1.0 - into / DIP)
	if shot < SHOTS.size() - 2:
		dark = maxf(dark, 1.0 - (SHOTS[shot + 1] - t) / DIP)
	_fade.color.a = clampf(maxf(dark, _ease(t, CARD - FADE_OUT, CARD - 0.3)), 0.0, 1.0)
	var end := clampf(LENGTH - t, 0.0, 1.0)
	for k in _lines.size():
		_lines[k].modulate.a = minf(_ease(t, CARD + 0.4 + k * 0.9, CARD + 1.4 + k * 0.9), end)
	_hint.modulate.a = 0.55 * minf(_ease(t, 2.5, 3.5), 1.0 - _ease(t, 7.0, 8.0))


# --- Building it --------------------------------------------------------------------------------------------------

func _build() -> void:
	_built = true
	_warm = 10
	_build_sky()
	for set_name: String in ["shore", "town"]:
		var model := (load(SETS % set_name) as PackedScene).instantiate() as Node3D
		model.position = SHORE_AT if set_name == "shore" else Vector3.ZERO
		add_child(model)
		_sets[set_name] = model
		var glow := model.find_child("Glow*", true, false) as MeshInstance3D
		if glow != null:
			var lit := _glow(Color(1.0, 0.8, 0.46))
			lit.disable_fog = true   # (the haven's lights come through the haze before its walls do)
			glow.material_override = lit
			glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if set_name == "town":
				_build_halos(glow)
	_build_lights()
	_build_sign()
	_build_people()
	_build_extras()
	_build_sounds()


## A soft glow on each of the haven's lights, so they show from out at sea where a window is smaller than a pixel.
func _build_halos(glow: MeshInstance3D) -> void:
	var spots := {}   # (3 m cell -> a point of the light in it)
	for point: Vector3 in glow.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		var at := glow.global_transform * point
		if at.z > 14.0:
			spots.get_or_add(Vector3i((at / 3.0).floor()), at)
	var shine := Gradient.new()
	shine.set_color(0, Color(1.0, 0.72, 0.36, 0.42))
	shine.set_color(1, Color(1.0, 0.6, 0.3, 0.0))
	var round := GradientTexture2D.new()
	round.gradient = shine
	round.fill = GradientTexture2D.FILL_RADIAL
	round.fill_from = Vector2(0.5, 0.5)
	round.fill_to = Vector2(1.0, 0.5)
	var mat := _glow(Color.WHITE)
	mat.albedo_texture = round
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.disable_fog = true
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * 2.8
	quad.material = mat
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = quad
	many.instance_count = spots.size()
	var k := 0
	for at: Vector3 in spots.values():
		many.set_instance_transform(k, Transform3D(Basis.IDENTITY, at + Vector3(0.0, 0.0, -0.8)))
		k += 1
	_halos = MultiMeshInstance3D.new()
	_halos.multimesh = many
	_halos.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_halos)


func _build_sky() -> void:
	_env = Environment.new()
	_sky = ProceduralSkyMaterial.new()
	_sky.sun_angle_max = 24.0
	_sky.sky_curve = 0.13
	var sky := Sky.new()
	sky.sky_material = _sky
	_env.background_mode = Environment.BG_SKY
	_env.sky = sky
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	_env.fog_enabled = true
	_env.fog_sky_affect = 0.25
	var world := WorldEnvironment.new()
	world.environment = _env
	add_child(world)
	_sun = DirectionalLight3D.new()
	_sun.name = "Sun"   # (GameSettings.apply_graphics looks for it)
	add_child(_sun)
	GameSettings.shadows_on(_sun)
	_sea = ShaderMaterial.new()
	_sea.shader = SEA_SHADER
	_sea.set_shader_parameter("ripples", RIPPLES)
	for at: Vector3 in [SHORE_AT + Vector3(0.0, 0.0, 210.0), Vector3(0.0, 0.0, 170.0)]:
		var sheet := MeshInstance3D.new()
		var plane := PlaneMesh.new()
		plane.size = Vector2(1800.0, 1320.0 if at.z > -400.0 else 440.0)   # (out into the haze: no edge to see)
		sheet.mesh = plane
		sheet.material_override = _sea
		sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sheet.position = at
		add_child(sheet)
	_light(true)


func _build_lights() -> void:
	# The truck's headlights: two bright lenses and one wide beam.
	for side in [-1.0, 1.0]:
		var lens := _box(_truck, Vector3(0.17, 0.17, 0.04), Vector3(side * 0.75, 1.58, 2.53), Color.WHITE)
		lens.material_override = _glow(Color(1.0, 0.95, 0.8))
	var beam := SpotLight3D.new()
	beam.position = Vector3(0.0, 1.7, 2.8)
	beam.rotation_degrees = Vector3(-7.0, 180.0, 0.0)
	beam.light_color = Color(1.0, 0.92, 0.74)
	beam.light_energy = 5.0
	beam.spot_range = 22.0
	beam.spot_angle = 38.0
	_truck.add_child(beam)
	_headlights = beam
	# Warm pools of light (few: a set is one mesh, and a mesh takes eight lights on this renderer).
	for row: Array in [[SHORE_AT + Vector3(0.0, 6.2, -26.0), 11.0, 2.2], [Vector3(0.0, 5.0, 24.0), 10.0, 0.9], [Vector3(0.0, 5.0, 31.0), 12.0, 1.5],
			[Vector3(0.0, 5.0, 41.5), 12.0, 1.5], [Vector3(0.0, 5.0, 52.0), 12.0, 1.4], [Vector3(0.0, 3.2, 60.0), 9.0, 0.9]]:
		var lamp := OmniLight3D.new()
		lamp.position = row[0]
		lamp.omni_range = row[1]
		lamp.light_energy = row[2]
		lamp.light_color = Color(1.0, 0.76, 0.46)
		add_child(lamp)
	# The lighthouse's sweep.
	_beam = Node3D.new()
	_beam.position = Vector3(0.0, 31.8, 122.0)
	add_child(_beam)
	for side in [-1.0, 1.0]:
		var ray := MeshInstance3D.new()
		var cone := CylinderMesh.new()
		cone.top_radius = 0.7
		cone.bottom_radius = 7.0
		cone.height = 70.0
		cone.radial_segments = 8
		cone.rings = 1
		cone.cap_bottom = false
		cone.cap_top = false
		ray.mesh = cone
		ray.rotation.z = side * PI / 2.0
		ray.position.x = side * 35.0
		var mat := _glow(Color(1.0, 0.88, 0.62, 0.07))
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		ray.material_override = mat
		ray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_beam.add_child(ray)


## The words on the gate (make_haven.py leaves the board bare).
func _build_sign() -> void:
	var sign_text := Label3D.new()
	sign_text.text = "SAFE HAVEN"
	sign_text.font = HudStyle.font(40)
	sign_text.font_size = 80
	sign_text.pixel_size = 0.0105
	sign_text.outline_size = 0
	sign_text.modulate = Color(0.96, 0.9, 0.74)
	sign_text.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sign_text.alpha_cut = Label3D.ALPHA_CUT_DISCARD
	sign_text.position = Vector3(0.0, 5.95, 21.27)
	sign_text.rotation.y = PI
	add_child(sign_text)


func _build_people() -> void:
	_crew = HavenPeople.new()
	_crew.position = SHORE_AT
	add_child(_crew)
	_people = HavenPeople.new()
	add_child(_people)
	_you = PlayableModels.make(who_id, who_skin)
	add_child(_you)
	var gun := _you.get_node_or_null("Gun") as Node3D
	if gun != null:
		gun.visible = false
	_you_pose = BodyPose.new(_you)
	_you_pose.armed = false
	_you_pose.speed = 2.05
	_people.walker = _you   # (they look round as you pass)
	_crew.walker = _truck
	if Reacts.wanted(self):   # (nobody in a headless run, like the hideout's crew)
		_crew.wave_off()
		_crew.ready_props()
		_people.fill_town()
		_people.ready_props()


func _build_extras() -> void:
	_spray = CPUParticles3D.new()
	_spray.emitting = false
	_spray.amount = 260
	_spray.lifetime = 1.15
	_spray.explosiveness = 0.25
	_spray.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_spray.emission_box_extents = Vector3(1.5, 0.1, 0.7)
	_spray.direction = Vector3(0.0, 1.0, 0.35)
	_spray.spread = 48.0
	_spray.initial_velocity_min = 3.0
	_spray.initial_velocity_max = 8.5
	_spray.gravity = Vector3(0.0, -10.0, 0.0)
	_spray.scale_amount_min = 0.5
	_spray.scale_amount_max = 2.4
	_spray.mesh = _drop(0.11, Color(0.93, 0.96, 0.97, 0.9))
	add_child(_spray)
	# Steam off the soup, smoke from a few chimneys.
	for row: Array in [[Vector3(-4.72, 2.75, 48.4), 0.5, 0.16], [Vector3(-4.72, 2.75, 49.0), 0.5, 0.16], [Vector3(-14.0, 12.5, 40.0), 1.0, 0.5],
			[Vector3(13.5, 12.5, 47.0), 1.0, 0.5], [Vector3(-18.0, 15.0, 86.0), 1.2, 0.6], [Vector3(21.0, 18.0, 97.0), 1.2, 0.6]]:
		var smoke := CPUParticles3D.new()
		smoke.position = row[0]
		smoke.amount = 14
		smoke.lifetime = 4.0
		smoke.preprocess = 4.0
		smoke.direction = Vector3(0.25, 1.0, 0.1)
		smoke.spread = 9.0
		smoke.gravity = Vector3(0.12, 0.05, 0.0)
		smoke.initial_velocity_min = 0.45 * float(row[1])
		smoke.initial_velocity_max = 0.8 * float(row[1])
		smoke.scale_amount_min = 0.7
		smoke.scale_amount_max = 1.5
		var thin := Gradient.new()
		thin.set_color(0, Color(1, 1, 1, 0.55))
		thin.set_color(1, Color(1, 1, 1, 0.0))
		smoke.color_ramp = thin
		smoke.mesh = _drop(row[2], Color(0.9, 0.84, 0.8, 0.5))
		add_child(smoke)
	# Gulls: a body and two flapping wings.
	for k in 5:
		var gull := Node3D.new()
		add_child(gull)
		_box(gull, Vector3(0.18, 0.16, 0.6), Vector3.ZERO, Color(0.93, 0.93, 0.9))
		for side in [-1.0, 1.0]:
			var wing := Node3D.new()
			wing.position.x = side * 0.08
			gull.add_child(wing)
			_box(wing, Vector3(0.62, 0.04, 0.26), Vector3(side * 0.31, 0.0, 0.0), Color(0.8, 0.81, 0.82))
			_box(wing, Vector3(0.16, 0.045, 0.2), Vector3(side * 0.68, 0.0, 0.02), Color(0.2, 0.2, 0.22))
		_gulls.append(gull)


func _build_sounds() -> void:
	_music = AudioStreamPlayer.new()
	_music.stream = MUSIC
	_music.bus = Hearing.bus(Music.BUS)
	_music.volume_db = -3.0
	add_child(_music)
	for row: Array in [["engine", ENGINE, -15.0], ["sea", SEA, -15.0], ["wind", WIND, -14.0], ["market", MARKET, -13.0]]:
		var player := _sound(row[0], Ambience.looped(row[1]), row[2])
		player.volume_db = -80.0
		player.play()
	_sound("splash", SPLASH, -5.0)
	_sound("door", DOOR, -12.0).play()


func _sound(id: String, stream: AudioStream, db: float) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.volume_db = db
	player.set_meta(&"db", db)
	player.bus = Hearing.bus(Ambience.BUS)
	add_child(player)
	_sounds[id] = player
	return player


func _build_overlay() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	for top in [true, false]:   # the film's black bars
		var bar := ColorRect.new()
		bar.color = Color.BLACK
		bar.anchor_right = 1.0
		bar.anchor_top = 0.0 if top else 0.91
		bar.anchor_bottom = 0.09 if top else 1.0
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		layer.add_child(bar)
		_bars.append(bar)
	_fade = ColorRect.new()
	_fade.color = Color(0, 0, 0, 1)
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_fade)
	var card := VBoxContainer.new()
	card.set_anchors_preset(Control.PRESET_FULL_RECT)
	card.alignment = BoxContainer.ALIGNMENT_CENTER
	card.add_theme_constant_override("separation", 18)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(card)
	_card = card
	var name_line := "%s made it to the safe haven." % who if who != "" else "You made it to the safe haven."
	var earned := "+%d upgrade points to spend on any character" % points if points > 0 else "Your upgrade points are full"
	for row: Array in [["OUT OF THE WAR", 64, HudStyle.INK], [name_line, 28, HudStyle.INK],
			["Expedition %d  -  %s" % [trips, earned], 24, HudStyle.BRASS], ["But the war isn't over, and someone has to go back.", 22, HudStyle.INK_DIM]]:
		var line := Label.new()
		line.text = row[0]
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		HudStyle.style_label(line, row[1], row[2])
		line.modulate.a = 0.0
		card.add_child(line)
		_lines.append(line)
	_hint = Label.new()
	_hint.text = "TAP TO SKIP" if TouchInput.active else "ANY KEY TO SKIP"
	_hint.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_hint.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_hint.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_hint.offset_right = -28.0
	_hint.offset_bottom = -18.0
	SafeArea.fit(_hint)
	_hint.modulate.a = 0.0
	HudStyle.style_label(_hint, 18)
	layer.add_child(_hint)


static func _box(parent: Node3D, size: Vector3, at: Vector3, color: Color) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mesh.mesh = box
	mesh.position = at
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 1.0
	mesh.material_override = mat
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mesh)
	return mesh


static func _glow(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	return mat


static func _drop(size: float, color: Color) -> BoxMesh:
	var mesh := BoxMesh.new()
	mesh.size = Vector3.ONE * size
	var mat := _glow(color)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	mesh.material = mat
	return mesh


## The amphibious armoured truck (front = +z). `parts` = which parts are on it (all by default): the frame is always
## there and each built part adds its model (0.38.3: art_source/scripts/make_truck.py, assets/models/props/truck/,
## modelled bow at -z, so each is turned round). The hideout's garage reuses this. Looks only: never on the server.
static func build_truck(parts: Array = ["frame", "engine", "armor", "radio", "supplies"]) -> Node3D:
	var truck := Node3D.new()
	truck.name = "Truck"
	for part: String in ["frame", "engine", "armor", "radio", "supplies"]:
		if part != "frame" and not parts.has(part):
			continue
		var scene := load(TRUCK_MODELS % part) as PackedScene
		if scene == null:
			continue
		var model := scene.instantiate() as Node3D
		model.name = part.capitalize()
		model.rotation.y = PI
		truck.add_child(model)
	return truck
