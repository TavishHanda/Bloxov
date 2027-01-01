shader_type sky;
render_mode use_debanding;
// The sky of the park and Riptide: the same sum as the engine's ProceduralSkyMaterial (which they had up to 0.43.11), which can't
// give off a light of its own (sky_light.gdshaderinc).

#include "res://assets/looks/sky_light.gdshaderinc"

uniform vec3 top : source_color;
uniform vec3 horizon : source_color;
uniform float curve = 5.0;          // (0.6 / the engine's sky_curve)
uniform float sun_reach = 0.978148; // cosine of how far the glow round the sun goes (12 degrees)

void sky() {
	float away = 1.0 - clamp(abs(EYEDIR.y), 0.0, 1.0);
	vec3 above = mix(top, horizon, clamp(pow(away, curve), 0.0, 1.0));
	if (LIGHT0_ENABLED) {
		float near = dot(LIGHT0_DIRECTION, EYEDIR);
		float disk = cos(LIGHT0_SIZE);
		if (near > disk) {
			above = LIGHT0_COLOR * LIGHT0_ENERGY;
		} else if (near > sun_reach) {
			above = mix(above, LIGHT0_COLOR * LIGHT0_ENERGY, clamp(pow(1.0 - (disk - near) / (disk - sun_reach), 22.78), 0.0, 1.0));
		}
	}
	COLOR = EYEDIR.y >= 0.0 ? above : mix(top, horizon, clamp(pow(away, 30.0), 0.0, 1.0));
	if (AT_CUBEMAP_PASS) {
		COLOR = sky_light(EYEDIR, LIGHT0_DIRECTION);
	}
}
