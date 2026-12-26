// The ground (World art 0.17, outdoor step 2; repainted 0.41.101): BoxMap's height grid and the outdoor kit's earth banks
// and crater rims. Pixel tiles (art_source/scripts/make_ground.py, 128 px for 4 m) picked per pixel by world position:
// grass whose tint drifts from cool to warm across the map, bare earth on steep slopes, and what the generator painted
// into the splat map (tools/gen_old_bloxov.py: R worn earth, G mud, B scorched earth, A gravel). Edges between them are
// ragged, cut along the art's own pixels, with the turf's shadow along them (owner 2026-12-26, look B).
// `drift` holds three noises: R the slow drift, G small lumps, B clumps.
shader_type spatial;

uniform sampler2D grass_a : source_color, filter_nearest_mipmap, repeat_enable;
uniform sampler2D grass_b : source_color, filter_nearest_mipmap, repeat_enable;
uniform sampler2D earth : source_color, filter_nearest_mipmap, repeat_enable;
uniform sampler2D mud : source_color, filter_nearest_mipmap, repeat_enable;
uniform sampler2D scorch : source_color, filter_nearest_mipmap, repeat_enable;
uniform sampler2D gravel : source_color, filter_nearest_mipmap, repeat_enable;
uniform sampler2D drift : filter_linear_mipmap, repeat_enable;
uniform sampler2D splat : filter_linear, repeat_disable;
uniform vec2 map_origin = vec2(-175.0, -175.0);
uniform float map_size = 350.0;
uniform float tile = 4.0;            // metres per texture tile (128 px)
uniform float patch_size = 140.0;    // metres the slow drift from cool to warm grass repeats over
uniform float slope_earth = 0.36;    // 1 - normal.y where steep ground turns to bare earth
// The grass drifts between these two tints; the tufts (scripts/grass_tufts.gd) read them from ground.tres too.
uniform vec3 grass_cool = vec3(0.84, 0.95, 0.93);
uniform vec3 grass_warm = vec3(1.2, 1.04, 0.88);
uniform float grass_mean = 1.14;       // r + g + b of the grass tile on average
// The ground mesh's vertex colours shade hilltops lighter and slopes darker (BoxMap); relative to this colour.
uniform vec3 tint_base = vec3(0.47, 0.62, 0.36);
uniform float untinted = 0.93;       // the average of that shading, for meshes without it

varying vec3 world_pos;
varying vec3 world_normal;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec2 uv = world_pos.xz / tile;
	vec2 dx = dFdx(uv);
	vec2 dy = dFdy(uv);
	vec2 px = (floor(world_pos.xz * 32.0) + 0.5) / 32.0;     // the middle of the pixel of the art
	float big = texture(drift, world_pos.xz / patch_size).r;
	vec2 small = textureGrad(drift, px / 24.0, dx / 6.0, dy / 6.0).gb;   // g: ragged edges (under a metre), b: clumps
	vec3 c = small.y < 0.5 ? textureGrad(grass_a, uv, dx, dy).rgb : textureGrad(grass_b, uv, dx, dy).rgb;
	float fine = textureLod(drift, px / 7.0, 0.0).g;
	float blades = dot(c, vec3(1.0));
	c *= mix(grass_cool, grass_warm, clamp(big * 0.75 + small.y * 0.25, 0.0, 1.0));
	vec2 suv = (px - map_origin) / map_size;
	suv += (small - 0.5) * 0.9 / map_size;
	// (the land outside the map, outdoor step 9: plain grass, not the edge's paint smeared outward)
	vec4 s = (suv.x < 0.0 || suv.y < 0.0 || suv.x > 1.0 || suv.y > 1.0) ? vec4(0.0) : textureLod(splat, suv, 0.0);
	float steep = smoothstep(slope_earth - 0.08, slope_earth + 0.08, 1.0 - world_normal.y);
	// Edges: pushed in and out by small lumps, and light blades reach further over the bare ground than the gaps do.
	float j = (small.x - 0.5) * 0.3 - (blades - grass_mean) * 0.9 + (fine - 0.5) * 0.35;
	// (only near an edge: open grass keeps clean)
	j *= smoothstep(0.02, 0.2, max(max(max(s.r, s.g), max(s.b, s.a)), steep));
	float bare = max(s.r, steep) + j;
	float most = max(max(bare, s.b + j), max(s.a, s.g) + j);
	// the turf's shadow line where it stops
	c *= most > 0.34 ? 0.80 : 1.0;
	if (s.a + j > 0.5) c = texture(gravel, uv).rgb;
	if (s.g + j > 0.5) c = texture(mud, uv).rgb;
	if (bare > 0.5) c = texture(earth, uv).rgb * (bare < 0.66 ? 0.84 : 1.0);
	if (s.b + j > 0.5) c = texture(scorch, uv).rgb;
	// (meshes without vertex colours, the earth banks, come in white: no shading from them)
	if (COLOR.r < 0.99 || COLOR.g < 0.99) {
		c *= clamp(COLOR.rgb / tint_base, vec3(0.7), vec3(1.25));
	} else {
		c *= untinted;
	}
	ALBEDO = c;
	ROUGHNESS = 1.0;
	METALLIC = 0.0;
}
