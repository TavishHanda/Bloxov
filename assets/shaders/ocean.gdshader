// Riptide's sea (scripts/ocean.gd builds the mesh). Tavish, 2026-12-29: "make the water in Riptide look more like an
// ocean". Dark storm water with rollers, blocky ripples, whitecaps on the crests and foam where it meets the quay, the
// ship and the barges, running out to the horizon. Cheap on purpose: solid (nothing drawn behind it), no lights or
// shadows, no depth or screen texture, four small texture reads. Snapped to pixels like the creek (water.gdshader).
shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled, cull_back;

#include "ocean_waves.gdshaderinc"

uniform sampler2D ripples : filter_nearest_mipmap, repeat_enable;   // the creek's: R, G slope, B blotches, A specks
uniform sampler2D shore : filter_linear, repeat_disable;            // metres to the nearest solid thing, 1 = 8 m or more
uniform vec4 shore_box = vec4(-34.0, -184.0, 184.0, 184.0);         // what `shore` covers: x0, z0, x1, z1
uniform vec3 deep : source_color = vec3(0.055, 0.145, 0.205);
uniform vec3 crest : source_color = vec3(0.13, 0.34, 0.41);
uniform vec3 sky : source_color = vec3(0.40, 0.50, 0.58);
uniform vec3 foam_colour : source_color = vec3(0.80, 0.87, 0.91);
uniform vec3 horizon : source_color = vec3(0.30, 0.385, 0.465);     // what it fades to far out
uniform float haze = 0.0030;                                        // how soon (a metre)

varying vec3 world;

void vertex() {
	vec2 p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	VERTEX.y += wave_height(p, swell_at(p, TIME).x);
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float away = length(CAMERA_POSITION_WORLD - world);
	vec2 dx = dFdx(world.xz);
	vec2 dy = dFdy(world.xz);
	vec2 p = (floor(world.xz * 16.0) + 0.5) / 16.0;   // 16 pixels a metre
	vec3 roll = swell_at(p, TIME);
	// small waves: the ripple picture sliding over itself twice, and once more, large, for gusts and whitecaps
	vec4 a = textureGrad(ripples, p / 4.0 + vec2(TIME * 0.13, TIME * 0.06), dx / 5.0, dy / 5.0);
	vec4 b = textureGrad(ripples, p.yx / 17.0 + vec2(-TIME * 0.025, TIME * 0.055), dx.yx / 21.0, dy.yx / 21.0);
	vec4 g = textureGrad(ripples, p / 97.0 + vec2(TIME * 0.011, TIME * 0.004), dx / 97.0, dy / 97.0);
	vec2 slope = (a.rg + b.rg - 1.0) * 0.55 + roll.yz * 1.3;
	vec3 n = normalize(vec3(-slope.x, 1.0, -slope.y));
	vec3 view = (CAMERA_POSITION_WORLD - world) / away;
	float up = roll.x * 0.5 + 0.5;
	vec3 c = mix(deep, crest, clamp(up * 0.5 + (b.b - 0.5) * 0.7 + (g.b - 0.5) * 0.5 + (a.b - 0.5) * 0.35, 0.0, 1.0));
	float glance = 1.0 - clamp(dot(n, view), 0.0, 1.0);
	glance *= glance;
	c = mix(c, sky, glance * glance * 0.62);
	// whitecaps: on the crests, in patches the gusts pick, torn up by the small waves
	float cap = up * 0.6 + g.b * 0.55 + b.b * 0.25;
	float torn = a.b * 0.6 + b.r * 0.4;
	float white = step(1.0 + (1.0 - smoothstep(0.38, 0.62, torn)) * 0.35, cap + a.b * 0.12) * (0.42 + a.r * 0.4);
	// foam where the sea meets something, washing in and out
	float off = texture(shore, (p - shore_box.xy) / (shore_box.zw - shore_box.xy)).r * 8.0;
	float wash = 0.75 + 0.45 * sin(TIME * 0.9 + (p.x + p.y) * 0.35);
	white = max(white, step(off, wash * (0.35 + a.b * 1.5)) * (0.45 + a.r * 0.45));
	c = mix(c, foam_colour, white);
	ALBEDO = mix(horizon, c, exp(-away * haze));
}
