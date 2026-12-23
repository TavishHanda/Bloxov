shader_type sky;
// The sky over a map with thick fog (Look.add_fog): exactly the fog's colour from the ground to well above the rooftops,
// so nothing out past the fog stands out against it, then up to `high` overhead.

uniform vec3 haze : source_color = vec3(0.86, 0.58, 0.39);
uniform vec3 high : source_color = vec3(0.42, 0.33, 0.44);

void sky() {
	COLOR = mix(haze, high, smoothstep(0.34, 0.9, EYEDIR.y));
}
