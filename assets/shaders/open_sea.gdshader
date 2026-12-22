// The open sea in the expedition's ending (0.40.76, scripts/expedition_cutscene.gd): one flat sheet, the creek's ripple
// texture sliding over it in two layers, the sky's colour at a glancing angle, the low sun's glitter, and the truck's
// wake (a V of broken foam behind it, a churned strip down the middle). Snapped to pixels like the creek
// (water.gdshader); no depth texture, so it stays cheap on phones.
shader_type spatial;
render_mode cull_disabled;

uniform sampler2D ripples : filter_nearest_mipmap, repeat_enable;
uniform vec3 deep : source_color = vec3(0.07, 0.20, 0.26);
uniform vec3 sky : source_color = vec3(0.86, 0.66, 0.52);
uniform vec3 sun_colour : source_color = vec3(1.0, 0.82, 0.58);
uniform vec3 sun_from = vec3(0.0, 0.2, -1.0);   // the way to the sun
uniform vec4 boat = vec4(0.0, 0.0, 0.0, 0.0);   // x, z of the truck's stern, how strong its wake is, how long it is (m)

varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float away = length(CAMERA_POSITION_WORLD - world);
	vec2 p = (floor(world.xz * 12.0) + 0.5) / 12.0;
	vec4 a = texture(ripples, p / 5.0 + vec2(TIME * 0.05, -TIME * 0.09));
	vec4 b = texture(ripples, p.yx / 13.0 + vec2(-TIME * 0.03, TIME * 0.04));
	vec2 slope = (a.rg + b.rg - 1.0) * 0.7 / (1.0 + away * 0.012);
	vec3 n = normalize(vec3(slope.x, 1.0, slope.y));
	vec3 view = normalize(CAMERA_POSITION_WORLD - world);
	float glance = pow(1.0 - clamp(dot(n, view), 0.0, 1.0), 4.0);
	vec3 c = mix(deep * (0.85 + 0.5 * b.r), sky, clamp(glance, 0.0, 1.0) * 0.8);
	// the sun's glitter: facets that happen to mirror it
	float glint = pow(clamp(dot(reflect(-view, n), normalize(sun_from)), 0.0, 1.0), 60.0);
	c += sun_colour * step(0.35, glint) * 0.55;
	// the wake
	float behind = boat.y - p.y;
	if (boat.z > 0.0 && behind > 0.0 && behind < boat.w) {
		float fade = boat.z * (1.0 - behind / boat.w);
		float side = abs(p.x - boat.x);
		float arm = 1.1 + behind * 0.24;
		float broken = a.r * 0.6 + b.g * 0.6;
		float foam = (1.0 - smoothstep(0.0, 0.35 + behind * 0.035, abs(side - arm))) * 1.1;
		foam = max(foam, (1.0 - smoothstep(0.5, 1.3 + behind * 0.02, side)) * (1.0 - behind / boat.w) * 1.2);
		c = mix(c, vec3(0.93, 0.95, 0.94), step(0.62, foam * fade * (0.55 + broken)) * 0.85);
	}
	ALBEDO = vec3(0.0);
	EMISSION = c;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
