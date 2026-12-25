// The park's ground (map 3, art step 1; art_source/scripts/park_ground.py): paving everywhere, the footpaths'
// block pavers, asphalt in the car parks and yards, overgrown lawn in the open ground, concrete inside the
// ground-floor rooms, silt under the lake. Which one comes from the mask (2 px/m, each channel a signed distance to
// its edge: 0.5 on the edge, so linear filtering draws smooth, exact edges): R path, G asphalt, B lawn, A inside.
// The textures are the park kit's, from its atlas (16 px/m, the same cells and sampling as kit_atlas.gdshader); each
// 4 m tile picks one of two paintings of the same texture, so the ground doesn't repeat every 4 m.
// (touch-up 2026-12-19) Which paving and which floor come from `cells` (park_ground_cells.png, the mask's grid, read
// texel by texel): per land outside (R path, G its second painting, B open paving) and per room inside (R), each
// an atlas cell as cx + 16 * cy, 255 = the material's own (c_path, c_paving, c_floor).
shader_type spatial;
render_mode cull_back;

uniform sampler2D atlas : source_color, filter_nearest_mipmap, repeat_disable;
uniform sampler2D mask : filter_linear, repeat_disable;
uniform sampler2D cells : filter_nearest, repeat_disable;
uniform float map_size = 360.0;
uniform float mask_range = 4.0;    // metres across a mask channel's 0..1
uniform vec2 c_paving;
uniform vec2 c_paving_b;
uniform vec2 c_path;
uniform vec2 c_path_b;
uniform vec2 c_asphalt;
uniform vec2 c_asphalt_b;
uniform vec2 c_lawn;
uniform vec2 c_lawn_b;
uniform vec2 c_floor;
uniform vec2 c_mud;
uniform vec3 kerb : source_color = vec3(0.56, 0.55, 0.52);
uniform float tile = 4.0;
const float CELL_PX = 64.0;
const float ATLAS_PX = 1024.0;
const vec2 INSIDE_SCALE = vec2((CELL_PX - 1.0) / ATLAS_PX);
const vec2 INSIDE_OFFSET = vec2(0.5 / ATLAS_PX);
varying vec3 world;

vec2 cell_of(float code, vec2 fallback) {
	float k = floor(code * 255.0 + 0.5);
	if (k > 254.5) return fallback;
	return vec2(mod(k, 16.0), floor(k / 16.0)) / 8.0;
}

// (0.41.43) smooth noise 0..1, a value every `size` metres, in half-metre steps like everything else here
float patches(vec2 at, float size) {
	vec2 p = floor(at * 2.0) * 0.5 / size;
	vec2 i = floor(p);
	vec2 f = p - i;
	f = f * f * (3.0 - 2.0 * f);
	vec4 h = fract(sin(vec4(dot(i, vec2(12.9898, 78.233)), dot(i + vec2(1.0, 0.0), vec2(12.9898, 78.233)),
			dot(i + vec2(0.0, 1.0), vec2(12.9898, 78.233)), dot(i + vec2(1.0, 1.0), vec2(12.9898, 78.233)))) * 43758.5453);
	return mix(mix(h.x, h.y, f.x), mix(h.z, h.w, f.x), f.y);
}

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// (u east, v north-up like the kit's floors: the textures' tops point north)
	vec2 uv = vec2(world.x, -world.z) / tile;
	float pick = fract(sin(dot(floor(uv), vec2(12.9898, 78.233))) * 43758.5453);
	vec4 m = texture(mask, (world.xz + vec2(map_size * 0.5)) / map_size);
	ivec2 tx = clamp(ivec2(floor((world.xz + vec2(map_size * 0.5)) * float(textureSize(cells, 0).x) / map_size)),
			ivec2(0), textureSize(cells, 0) - ivec2(1));
	vec4 look = texelFetch(cells, tx, 0);
	vec2 cell = cell_of(look.b, pick < 0.5 ? c_paving : c_paving_b);
	if (m.b > 0.5) cell = pick < 0.5 ? c_lawn : c_lawn_b;
	if (m.g > 0.5) cell = pick < 0.5 ? c_asphalt : c_asphalt_b;
	if (m.r > 0.5) cell = pick < 0.5 ? cell_of(look.r, c_path) : cell_of(look.g, c_path_b);
	if (m.a > 0.5) cell = cell_of(look.r, c_floor);
	if (world.y < -0.5) cell = c_mud;
	vec2 inside = fract(uv) * INSIDE_SCALE + INSIDE_OFFSET;
	vec3 col = textureGrad(atlas, cell * 0.5 + inside, dFdx(uv) * INSIDE_SCALE, dFdy(uv) * INSIDE_SCALE).rgb;
	// (0.41.43) the lawns aren't one green: straw where the sun burnt them, dark clover, bare earth trodden by the paths
	if (m.b > 0.5 && m.r < 0.5 && m.g < 0.5 && m.a < 0.5 && world.y > -0.5) {
		float dry = patches(world.xz, 11.0) * 0.65 + patches(world.xz + 71.0, 2.5) * 0.35;
		col *= mix(vec3(0.74, 0.86, 0.80), vec3(1.0), smoothstep(0.28, 0.42, dry));
		col = mix(col, col * vec3(1.17, 1.03, 0.94), smoothstep(0.55, 0.68, dry));
		float bare = patches(world.xz + 33.0, 4.0) * 0.6 + patches(world.xz, 1.0) * 0.4 - (m.b - 0.5) * 0.9;
		col = mix(col, vec3(dot(col, vec3(0.34, 0.6, 0.06))) * vec3(1.22, 1.0, 0.74), step(0.56, bare) * 0.85);
	}
	// a kerb of pale edging stones along the footpaths' edges (not indoors, not under the lake)
	float edge = abs(m.r - 0.5) * mask_range;
	if (edge < 0.09 && m.a < 0.5 && world.y > -0.5) {
		col = kerb * (0.92 + 0.08 * fract(floor(world.x * 2.0 + world.z * 2.0) * 0.37));
	}
	ALBEDO = col;
	ROUGHNESS = 1.0;
	METALLIC = 0.0;
}
