// Grass tufts (World art 0.17, outdoor step 2; scripts/grass_tufts.gd): two crossed pixel-art quads per tuft, cut out
// (no blending, cheap on phones), swaying a little in the wind, and sinking into the ground towards fade_end so they
// don't pop out of sight. INSTANCE_CUSTOM.r picks the sprite, in quarters: three of plain blades, then one in flower.
shader_type spatial;
render_mode cull_disabled;

uniform sampler2D sprites : source_color, filter_nearest_mipmap, repeat_disable;
uniform sampler2D drift : filter_linear_mipmap, repeat_enable;
uniform float fade_start = 26.0;
uniform float fade_end = 36.0;
uniform float sway = 0.04;
// The ground's average shading (ground.gdshader's `untinted`), so tufts sit in it rather than glow.
uniform float shade = 0.93;
uniform float patch_size = 140.0;
uniform vec3 grass_cool = vec3(1.0);   // (both from ground.tres)
uniform vec3 grass_warm = vec3(1.0);
varying vec3 tint;

void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float d = distance(world, CAMERA_POSITION_WORLD);
	float keep = 1.0 - smoothstep(fade_start, fade_end, d);
	float top = UV.y < 0.5 ? 1.0 : 0.0;
	VERTEX.y *= keep;
	VERTEX.xz += top * sway * vec2(sin(TIME * 1.7 + world.x * 0.6), cos(TIME * 1.3 + world.z * 0.5)) * keep;
	UV.x = (UV.x + floor(INSTANCE_CUSTOM.r * 4.0 + 0.5)) * 0.25;
	// (the tint of the ground under it, worked out as ground.gdshader does)
	vec2 at = MODEL_MATRIX[3].xz;
	float big = textureLod(drift, at / patch_size, 0.0).r;
	float small = textureLod(drift, at / 24.0, 0.0).b;
	tint = mix(grass_cool, grass_warm, clamp(big * 0.75 + small * 0.25, 0.0, 1.0)) * shade;
}

void fragment() {
	vec4 c = texture(sprites, UV);
	ALBEDO = c.rgb * tint;
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	// (lit like the ground under it, not like an upright card; both sides alike)
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	ROUGHNESS = 1.0;
}
