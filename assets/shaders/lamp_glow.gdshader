shader_type spatial;
// The soft glow round the hideout's bulbs, lanterns and fire (0.41.20, scripts/hideout_glow.gd): flat discs that face
// the camera, all one MultiMesh. An instance's colour is the glow's; its alpha says it stays with the lights off.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

uniform float lights = 1.0;   // the hideout's lights: 1 on, 0 off
varying float shown;

void vertex() {
	float size = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * size, INV_VIEW_MATRIX[1] * size, INV_VIEW_MATRIX[2] * size, MODEL_MATRIX[3]);
	MODELVIEW_MATRIX[3].xyz -= normalize(MODELVIEW_MATRIX[3].xyz) * min(0.35, size * 0.3);   // (in front of its own bulb)
	shown = max(lights, COLOR.a);
}

void fragment() {
	float r = clamp(1.0 - length(UV - 0.5) * 2.0, 0.0, 1.0);
	ALBEDO = COLOR.rgb * r * r * r * 0.55 * shown;
}
