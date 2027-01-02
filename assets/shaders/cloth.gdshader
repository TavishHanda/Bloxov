// Curtains and washing (0.22.0, World reacts; scripts/cloth.gd, which works out how far each one is open and how it
// swings): cloth hung by its top edge, in folds, drifting a little. A curtain is two halves that gather up towards
// their own side of the doorway when someone goes through, and swing shut behind them (owner, 2027-01-02: "we should
// fix the animation when moving through it": one sheet used to stretch across your face). Woven fabric with a hem and
// grime at the bottom (UV: metres across and down). Lit like the building kit (matte, times the baked lamp light in
// COLOR.rgb). Looks only.
// COLOR.a: 0 at the top edge, 1 at the bottom. UV2: which sheet, and where across it (-1 to 1; a curtain's halves meet at 0).
shader_type spatial;
render_mode cull_disabled;

const float FOLD = 0.2;          // metres of cloth in a fold

// Each sheet: how far its left and right half are open (0 to 1), its swing (metres at the bottom), half its width
// (below 0: washing, one piece).
uniform vec4 sheets[32];
varying float fold;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

void vertex() {
	vec4 s = sheets[int(UV2.x + 0.5)];
	float k = COLOR.a;
	float half_width = abs(s.w);
	float way = UV2.y < 0.0 ? -1.0 : 1.0;
	float open = s.w < 0.0 ? 0.0 : (way < 0.0 ? s.x : s.y);
	vec3 side = normalize(cross(vec3(0.0, 1.0, 0.0), NORMAL));
	vec3 out_of = NORMAL;
	float from_edge = (1.0 - abs(UV2.y)) * half_width;      // metres of cloth from the side it gathers up at
	fold = from_edge / FOLD * TAU;
	// Gathered up, the bottom trailing a little behind the top; the folds get deeper as they get closer.
	float gathered = open * (1.0 - 0.12 * k * (1.0 - open));
	VERTEX += side * way * from_edge * gathered;
	VERTEX += out_of * sin(fold) * mix(0.014, 0.05, open) * (0.6 + 0.4 * k);
	// The swing, most at the bottom and at the free edge.
	float loose = s.w < 0.0 ? 1.0 : 0.45 + 0.55 * from_edge / max(half_width, 0.01);
	float swing = s.z * pow(k, 1.4) * loose;
	VERTEX += out_of * swing;
	VERTEX.y += swing * swing * 0.5;
	// A little drift, always.
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX += out_of * sin(TIME * 0.9 + world.x * 0.7 + world.z * 0.4) * 0.015 * k;
}

void fragment() {
	vec2 px = floor(UV * 32.0);
	float weave = 0.9 + 0.1 * hash(px) + 0.05 * step(0.5, fract((px.x + px.y) * 0.5));
	float folds = 0.82 + 0.18 * (FRONT_FACING ? sin(fold) : -sin(fold));
	float hem = COLOR.a > 0.95 ? 0.75 : 1.0;
	float top = (COLOR.a < 0.04 && fract(UV.x / 0.15) < 0.25) ? 0.5 : 1.0;    // the rings on the rail
	float grime = 1.0 - 0.22 * smoothstep(0.65, 1.0, COLOR.a) * (0.6 + 0.4 * hash(floor(UV * 8.0)));
	ALBEDO = COLOR.rgb * weave * folds * hem * top * grime;
	ROUGHNESS = 1.0;
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
}
