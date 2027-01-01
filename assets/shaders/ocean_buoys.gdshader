// The line of buoys at the edge of Riptide's sea (scripts/ocean.gd), riding the same swell as the water.
shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled, world_vertex_coords;

#include "ocean_waves.gdshaderinc"

uniform vec3 horizon : source_color = vec3(0.30, 0.385, 0.465);
uniform float haze = 0.0030;

varying vec3 tint;

void vertex() {
	vec2 at = MODEL_MATRIX[3].xz;
	VERTEX.y += wave_height(at, swell_at(at, TIME).x);
	tint = COLOR.rgb * (0.62 + 0.38 * NORMAL.y + 0.16 * NORMAL.z);
}

void fragment() {
	ALBEDO = mix(horizon, tint, exp(-length(VERTEX) * haze));
}
