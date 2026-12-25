extends Node3D
## The hideout's soft lights (0.41.20; since 0.41.26 the living room with the lantern market's paper lanterns): a glow
## round every bulb and lantern, in the lantern's own colour. The light on the walls is baked into the model
## (art_source/scripts/hideout_living_room.py). With the lights switched off (HideoutToys) the glow goes with them,
## except the fairy lights and the lantern on the low table, which lights the sofas round it. Looks only: nothing
## collides, nothing is sent online, and a headless run (the server, the tests) draws none.

const STRIDE := 8              # x, y, z, size, r, g, b, 1 = stays with the lights off
const GLOW := preload("res://assets/shaders/lamp_glow.gdshader")

@export var data := PackedFloat32Array()
@export var stay_lit := PackedVector3Array()   # lanterns that light their corner while the lights are off

var _bulbs: ShaderMaterial
var _lights: Array[OmniLight3D] = []


func _ready() -> void:
	if not Reacts.wanted(self):
		return
	var n := data.size() / STRIDE
	var quad := QuadMesh.new()
	_bulbs = ShaderMaterial.new()
	_bulbs.shader = GLOW
	quad.material = _bulbs
	var bulbs := MultiMesh.new()
	bulbs.transform_format = MultiMesh.TRANSFORM_3D
	bulbs.use_colors = true
	bulbs.mesh = quad
	bulbs.instance_count = n
	for i in n:
		var k := i * STRIDE
		bulbs.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * data[k + 3]), Vector3(data[k], data[k + 1], data[k + 2])))
		bulbs.set_instance_color(i, Color(data[k + 4], data[k + 5], data[k + 6], data[k + 7]))
	var shown := MultiMeshInstance3D.new()
	shown.multimesh = bulbs
	shown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shown)
	Reacts.warm_up(self, quad, _bulbs)
	for at in stay_lit:
		var light := OmniLight3D.new()   # (only while the lights are off)
		light.light_color = Color(1.0, 0.78, 0.45)
		light.omni_range = 8.0
		light.light_energy = 0.0
		light.shadow_enabled = false
		light.visible = false
		add_child(light)
		light.position = at + Vector3.UP * 0.7
		_lights.append(light)


## The lights' level (1 on, 0 off; HideoutToys fades it).
func set_lights(level: float) -> void:
	if _bulbs == null:
		return
	_bulbs.set_shader_parameter(&"lights", level)
	for light in _lights:
		light.visible = level < 0.99
		light.light_energy = (1.0 - level) * 1.3
