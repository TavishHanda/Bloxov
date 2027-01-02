// Building kit atlas (World art 0.17, performance: one material for every tiling kit texture of a building).
// art_source/scripts/make_building.py packs the kit textures into one atlas (assets/textures/kit_atlas.png,
// 16 x 16 cells of 64 px) and gives every vertex two UVs: UV = where it is in its texture (tiles, can run
// past 1), UV2 = the top-left corner of that texture's cell in 8 x 8 grid units (the atlas was 8 x 8 before it grew
// for the offices; u past 1 is the right half, v past 1 the bottom half, train station). The texture repeats inside its cell here.
// Lit like the imported materials (matte), times the baked sky light in the vertex colour; its alpha holds lamp glow.
shader_type spatial;

uniform sampler2D atlas : source_color, filter_nearest_mipmap, repeat_disable;
const vec2 GRID_TO_ATLAS = vec2(0.5, 0.5);
const float CELL_PX = 64.0;             // one atlas cell is 64 px square
const float ATLAS_PX = 1024.0;
// (0.34.12) Samples stay half a texel inside the cell: on the wrap the UV lands exactly on the cell's edge, and
// nearest filtering there picked the neighbouring cell's texel (bk_old showed bk_hazard's yellow stripes as a
// dotted line down the wall). The scale is a hair under 1, so the texture still tiles.
const vec2 INSIDE_SCALE = vec2((CELL_PX - 1.0) / ATLAS_PX, (CELL_PX - 1.0) / ATLAS_PX);
const vec2 INSIDE_OFFSET = vec2(0.5 / ATLAS_PX, 0.5 / ATLAS_PX);

// (0.43.14, the owner's "Golden" look) Set per material, as each map has its own sheet; the hideout's stays at these, which change nothing.
uniform vec3 indoor = vec3(1.0);        // times the light where the bake sees no sky: lamplit rooms
uniform float deeper = 1.0;             // how dark the baked corners are (1 = as baked)
uniform vec4 lamps[3];                  // textures that shine: their cell (x, y in the 16 x 16) and how bright
uniform float wet = 0.0;                // 1 = floors under the open sky are wet (WET_FROM and up)
const float WET_FROM = 0.9;              // (just under the quay, which lies at 1 m: at exactly 1 it came out half dry, in dots)
uniform int glossy[16];                 // painted metal and enamel: one row of cells each, a bit a cell (tools/gen_glossy.js)
uniform vec3 sheen : source_color = vec3(0.83, 0.64, 0.52);   // what they catch of the sky at a low angle
uniform float gloss = 1.0;              // (how much of it all: 0 = matte)
varying flat float shiny;
varying vec3 world;
varying float up;
varying flat float lit;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	up = (MODEL_MATRIX * vec4(NORMAL, 0.0)).y;
	vec2 cell = floor(UV2 * 8.0 + 0.5);
	shiny = float((glossy[int(cell.y)] >> int(cell.x)) & 1) * gloss;
	lit = 0.0;
	for (int i = 0; i < 3; i++) {
		if (lamps[i].z > 0.0 && distance(cell, lamps[i].xy) < 0.5) {
			lit = lamps[i].z;
		}
	}
}

void fragment() {
	vec2 inside = fract(UV) * INSIDE_SCALE + INSIDE_OFFSET;
	// Mip level from the unwrapped UV, so there's no seam where the texture wraps round inside its cell.
	vec4 texel = textureGrad(atlas, UV2 * GRID_TO_ATLAS + inside, dFdx(UV) * INSIDE_SCALE, dFdy(UV) * INSIDE_SCALE);
	float in_room = 1.0 - smoothstep(0.47, 0.7, COLOR.g);   // (the baked sky light: 0.45 = sees none)
	ALBEDO = texel.rgb * pow(COLOR.rgb, vec3(deeper)) * mix(vec3(1.0), indoor, in_room);
	ROUGHNESS = 1.0;
	METALLIC = 0.0;
	// (0.42.0) Baked lamp glow: warm light on top of the ambient, 1 - alpha of it (0 everywhere a model has no lamps).
	EMISSION = texel.rgb * vec3(1.0, 0.76, 0.48) * ((1.0 - COLOR.a) * 2.0) + texel.rgb * lit;
	if (shiny > 0.0) {
		float outside = shiny * (1.0 - 0.7 * in_room);
		ROUGHNESS = 1.0 - 0.52 * outside;
		EMISSION += sheen * 0.22 * outside * COLOR.g * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	}
	// (0.43.14) Wet with rain: darker, with a sheen of the sky at a low angle, most of it in the puddles.
	if (wet > 0.0) {
		float w = wet * step(WET_FROM, world.y) * smoothstep(0.7, 0.95, up) * (1.0 - in_room);
		float puddle = smoothstep(0.35, 0.65, 0.5 + 0.25 * sin(world.x * 0.9 + sin(world.z * 0.7) * 1.7)
			+ 0.25 * sin(world.z * 1.1 + sin(world.x * 0.5) * 2.1));
		ALBEDO *= 1.0 - 0.3 * w;
		ROUGHNESS = mix(1.0, mix(0.5, 0.22, puddle), w);
		EMISSION += vec3(0.145, 0.228, 0.305) * w * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0) * mix(0.5, 1.5, puddle);
	}
}
