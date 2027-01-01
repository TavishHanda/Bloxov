// The light a raid's sky gives (0.43.10, the owner's "Golden" look): what shaded sides, corners and rooms are lit with. Only in the
// small copy of the sky the engine takes its ambient light from (AT_CUBEMAP_PASS), so the sky you see stays as it's painted.
// Cool from above, warm toward the sun, bluer away from it, earthy from below.

uniform vec3 light_up : source_color = vec3(0.58, 0.68, 1.0);
uniform vec3 light_sun : source_color = vec3(0.70, 0.57, 0.60);
uniform vec3 light_shade : source_color = vec3(0.42, 0.49, 0.80);
uniform vec3 light_down : source_color = vec3(0.52, 0.44, 0.38);

vec3 sky_light(vec3 dir, vec3 sun) {
	float side = dot(dir, normalize(vec3(sun.x, 0.0, sun.z) + vec3(0.00001))) * 0.5 + 0.5;
	vec3 level = mix(light_shade, light_sun, smoothstep(0.1, 0.9, side));
	return mix(level, dir.y > 0.0 ? light_up : light_down, pow(abs(dir.y), 0.7));
}
