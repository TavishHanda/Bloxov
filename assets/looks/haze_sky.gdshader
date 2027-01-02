shader_type sky;
// The sky over a map with thick fog (Look.add_fog): exactly the fog's colour from the ground to well above the rooftops,
// so nothing out past the fog stands out against it, then up to `high` overhead.
// `scatter`: the fog takes on the sun's colour toward the sun (Environment.fog_sun_scatter); the same sum as the engine's.

#include "res://assets/looks/sky_light.gdshaderinc"

uniform vec3 haze : source_color = vec3(0.86, 0.58, 0.39);
uniform vec3 high : source_color = vec3(0.42, 0.33, 0.44);
uniform float scatter = 0.0;

void sky() {
	vec3 sun = LIGHT0_ENABLED ? LIGHT0_COLOR * LIGHT0_ENERGY * PI * pow(max(dot(EYEDIR, LIGHT0_DIRECTION), 0.0), 8.0) * scatter : vec3(0.0);
	COLOR = mix(haze, high, smoothstep(0.34, 0.9, EYEDIR.y)) + sun;
	if (AT_CUBEMAP_PASS) {
		COLOR = sky_light(EYEDIR, LIGHT0_DIRECTION);
	}
}
