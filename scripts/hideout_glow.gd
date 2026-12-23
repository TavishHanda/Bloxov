extends Node3D
## The hideout's warm light (0.41.20, the campfire look the owner picked): a soft glow round every bulb, lantern and
## star on the rock, and the campfire: blocky flames, embers going up, its glow beating and a crackle you hear close
## by. The light on the walls is baked into the model (art_source/scripts/hideout_campfire.py); this is what moves.
## With the lights switched off (HideoutToys) the bulbs' glow goes with them, but the fire keeps burning and lights
## its corner. Looks only: nothing collides, nothing is sent online, and a headless run (the server, the tests) draws none.

const STRIDE := 8              # x, y, z, size, r, g, b, 1 = stays with the lights off
const GLOW := preload("res://assets/shaders/lamp_glow.gdshader")
const FLAME := preload("res://assets/shaders/campfire.gdshader")
const CRACKLE := preload("res://audio/world/campfire.wav")
const NEAR_FIRE := 11.0        # metres you hear it from
const TONGUES := 14
const FIRE_COLOUR := Color(1.0, 0.5, 0.18)

@export var data := PackedFloat32Array()
@export var fires := PackedVector3Array()   # where the flames stand

var flames: MultiMeshInstance3D
var embers: CPUParticles3D
var crackle: AudioStreamPlayer3D
var _bulbs: ShaderMaterial
var _beat: MultiMesh           # the fire's own glows (they pulse)
var _lights: Array[OmniLight3D] = []
var _time := 0.0


func _ready() -> void:
	set_process(false)
	if not Reacts.wanted(self):
		return
	var n := data.size() / STRIDE
	var bulbs := _glows(n)
	_bulbs = (bulbs.mesh as QuadMesh).material
	for i in n:
		var k := i * STRIDE
		bulbs.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * data[k + 3]), Vector3(data[k], data[k + 1], data[k + 2])))
		bulbs.set_instance_color(i, Color(data[k + 4], data[k + 5], data[k + 6], data[k + 7]))
	if not fires.is_empty():
		_beat = _glows(fires.size() * 2)
		for at in fires:
			_fire(at)
		_pulse()
		set_process(true)
	Reacts.warm_up(self, bulbs.mesh, _bulbs)


## The lights' level (1 on, 0 off; HideoutToys fades it).
func set_lights(level: float) -> void:
	if _bulbs == null:
		return
	_bulbs.set_shader_parameter(&"lights", level)
	for light in _lights:
		light.visible = level < 0.99
		light.light_energy = (1.0 - level) * 1.6


func _process(delta: float) -> void:
	_time += delta
	_pulse()


func _pulse() -> void:
	var beat := 1.0 + 0.05 * sin(_time * 7.0) + 0.04 * sin(_time * 11.3 + 1.0) + 0.03 * sin(_time * 3.1)
	for i in fires.size():
		_beat.set_instance_transform(i * 2, Transform3D(Basis.from_scale(Vector3.ONE * 4.6 * beat), fires[i] + Vector3.UP * 0.55))
		_beat.set_instance_transform(i * 2 + 1, Transform3D(Basis.from_scale(Vector3.ONE * 1.3 * beat), fires[i] + Vector3.UP * 0.32))
		_beat.set_instance_color(i * 2, Color(FIRE_COLOUR * beat, 1.0))
		_beat.set_instance_color(i * 2 + 1, Color(0.8, 0.45, 0.15, 1.0))


func _glows(count: int) -> MultiMesh:
	var quad := QuadMesh.new()
	var material := ShaderMaterial.new()
	material.shader = GLOW
	quad.material = material
	return _multi(quad, count).multimesh


func _multi(mesh: Mesh, count: int) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = count
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


func _fire(at: Vector3) -> void:
	var box := BoxMesh.new()
	var material := ShaderMaterial.new()
	material.shader = FLAME
	box.material = material
	flames = _multi(box, TONGUES)
	flames.name = "Flames"
	var dice := RandomNumberGenerator.new()
	dice.seed = 7
	for k in TONGUES:   # (a pale heart, amber round it, orange outside, lower towards the edge)
		var out := 0.34 * sqrt(k / float(TONGUES - 1))
		var tall := 0.85 * (1.0 - out / 0.42) + dice.randf_range(0.14, 0.28)
		var turn := k * 2.4
		var place := at + Vector3(cos(turn) * out, tall * 0.5, sin(turn) * out)
		flames.multimesh.set_instance_transform(k, Transform3D(Basis(Vector3.UP, turn).scaled_local(Vector3(0.15, tall, 0.15)), place))
		flames.multimesh.set_instance_color(k, Color("ffe08a") if k < 2 else (Color("ffb040") if k < 7 else Color("ff7a22")))
	Reacts.warm_up(self, box, material)
	embers = _embers(at)
	var light := OmniLight3D.new()   # (only while the lights are off: with them on, its light is in the model)
	light.light_color = Color(1.0, 0.58, 0.28)
	light.omni_range = 9.0
	light.light_energy = 0.0
	light.shadow_enabled = false
	light.visible = false
	add_child(light)
	light.position = at + Vector3.UP * 0.9
	_lights.append(light)
	crackle = AudioStreamPlayer3D.new()
	crackle.name = "Crackle"
	crackle.stream = Ambience.looped(CRACKLE)
	crackle.volume_db = -12.0
	crackle.unit_size = 2.5
	crackle.max_distance = NEAR_FIRE
	crackle.bus = Hearing.world_bus()
	crackle.autoplay = true
	add_child(crackle)
	crackle.position = at + Vector3.UP * 0.4


func _embers(at: Vector3) -> CPUParticles3D:
	var mesh := BoxMesh.new()
	mesh.size = Vector3.ONE * 0.022
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.vertex_color_use_as_albedo = true
	mesh.material = material
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.6, 1.0])
	ramp.colors = PackedColorArray([Color(1.0, 0.8, 0.4, 1.0), Color(1.0, 0.45, 0.15, 0.9), Color(0.7, 0.2, 0.08, 0.0)])
	var p := CPUParticles3D.new()
	p.name = "Embers"
	p.mesh = mesh
	p.amount = 16
	p.lifetime = 3.2
	p.preprocess = 3.2
	p.lifetime_randomness = 0.5
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.25
	p.direction = Vector3.UP
	p.spread = 18.0
	p.initial_velocity_min = 0.5
	p.initial_velocity_max = 1.1
	p.gravity = Vector3(0.05, 0.05, 0.0)
	p.color_ramp = ramp
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	p.position = at + Vector3.UP * 0.5
	return p
