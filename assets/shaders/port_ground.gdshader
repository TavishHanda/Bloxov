shader_type spatial;
render_mode cull_back;
// Riptide's ground (0.40.4): concrete slabs on the port, plain sand under the water (the sea bed and the slope down).
uniform sampler2D slabs : source_color, filter_nearest, repeat_enable;
uniform vec3 sand : source_color = vec3(0.74, 0.68, 0.52);
uniform float tile = 4.0;       // metres per texture repeat
uniform float paved_from = 1.0; // world height: above it the ground is paved
varying vec3 world;
void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	vec3 paved = texture(slabs, world.xz / tile).rgb;
	ALBEDO = world.y > paved_from ? paved : sand;
	ROUGHNESS = 1.0;
}
