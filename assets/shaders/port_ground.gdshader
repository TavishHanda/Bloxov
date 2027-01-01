shader_type spatial;
render_mode cull_back;
// Riptide's ground: plain sand under the water (the sea bed and the slope down), and the port's paving. Since 0.41.43
// the paving is a dozen surfaces (concrete, asphalt, setts, brick, timber...) with paint, repairs and stains on them:
// tools/gen_port_ground.py draws both pictures. `where`: red = the surface, green = how light, blue = the paint.
uniform sampler2D tiles : source_color, filter_nearest;     // 4 x 4 surfaces, 64 texels (`tile` metres) each; row 256: their averages
uniform sampler2D where : filter_nearest;                   // a texel per `cell` metres, its corner at `corner`
uniform vec3 sand : source_color = vec3(0.74, 0.68, 0.52);
uniform float tile = 4.0;       // metres per surface repeat
uniform vec2 corner = vec2(-180.0, -180.0);
uniform float cell = 0.25;
uniform float paved_from = 1.0; // world height: above it the ground is paved
uniform vec3 paints[7] : source_color;                      // (0 is unused: no paint)
varying vec3 world;
void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	vec3 colour = sand;
	if (world.y > paved_from) {
		ivec2 at = clamp(ivec2((world.xz - corner) / cell), ivec2(0), textureSize(where, 0) - 1);
		ivec3 here = ivec3(texelFetch(where, at, 0).rgb * 255.0 + 0.5);
		ivec2 inside = min(ivec2(fract(world.xz / tile) * 64.0), ivec2(63));
		colour = texelFetch(tiles, ivec2(here.r % 4, here.r / 4) * 64 + inside, 0).rgb;
		// (small stones would shimmer far away: they settle into their average colour)
		float far = smoothstep(14.0, 60.0, distance(world, CAMERA_POSITION_WORLD)) * 0.75;
		colour = mix(colour, texelFetch(tiles, ivec2(here.r, 256), 0).rgb, far);
		if (here.b > 0) {
			colour = mix(colour, paints[min(here.b, 6)], 0.78);      // (the surface shows through)
		}
		colour *= float(here.g) / 128.0;
	}
	ALBEDO = colour;
	ROUGHNESS = 1.0;
	// (0.43.11) Wet with rain: like the buildings' floors, kit_atlas.gdshader; darker, with a sheen of the sky at a low angle, most of it in the puddles.
	if (world.y > paved_from) {
		float puddle = smoothstep(0.35, 0.65, 0.5 + 0.25 * sin(world.x * 0.9 + sin(world.z * 0.7) * 1.7)
			+ 0.25 * sin(world.z * 1.1 + sin(world.x * 0.5) * 2.1));
		ALBEDO *= 0.7;
		ROUGHNESS = mix(0.5, 0.22, puddle);
		EMISSION = vec3(0.145, 0.228, 0.305) *  pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0) * mix(0.5, 1.5, puddle);
	}
}
