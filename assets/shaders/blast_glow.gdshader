shader_type spatial;
// A grenade's flash (0.43.1, Effects.blast_flash): a soft glow added over what's behind it, never a real light. One quad
// faces you round the blast (`face` 1), one lies on the ground under it (0). It fades out close to your eyes, so it can't
// fill the screen, and walls hide it like anything else.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform float face = 1.0;
uniform vec3 colour = vec3(1.0, 0.72, 0.34);
uniform float strength = 1.0;   // (set each frame by the script)
uniform float reach[12];        // the one on the ground: how far it gets each way before a wall, as a share of its radius

void vertex() {
	if (face > 0.5) {
		float size = length(MODEL_MATRIX[0].xyz);
		MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * size, INV_VIEW_MATRIX[1] * size, INV_VIEW_MATRIX[2] * size, MODEL_MATRIX[3]);
	}
}

void fragment() {
	float r = clamp(1.0 - length(UV - 0.5) * 2.0, 0.0, 1.0);
	r *= 1.0 - face * smoothstep(0.0, 0.17, UV.y - 0.5);   // (gone where it meets the ground, so there's no line across)
	if (face < 0.5) {
		vec2 off = vec2(UV.x - 0.5, 0.5 - UV.y) * 2.0;
		float way = fract(atan(off.y, off.x) / TAU + 1.0) * 12.0;
		float open_to = min(reach[int(way) % 12], reach[(int(way) + 1) % 12]);
		r *= 1.0 - smoothstep(open_to - 0.12, open_to, length(off));
	}
	ALBEDO = colour * r * r * strength * smoothstep(0.8, 3.5, length(VERTEX));
}
