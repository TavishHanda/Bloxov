shader_type spatial;
// The hideout campfire's flames (0.41.20, scripts/hideout_glow.gd): blocky tongues (one MultiMesh of boxes standing on
// the logs) that stretch, lean and dip out of step with each other. Looks only.
render_mode unshaded, shadows_disabled;

varying vec3 tint;

void vertex() {
	float own = float(INSTANCE_ID) * 1.7;
	float up = VERTEX.y + 0.5;   // (0 at the tongue's foot, 1 at its tip)
	float beat = 0.80 + 0.16 * sin(TIME * 7.3 + own) + 0.10 * sin(TIME * 12.1 + own * 2.3);
	VERTEX.y = up * beat - 0.5;
	VERTEX.xz *= 1.0 - 0.45 * up;
	VERTEX.x += up * 0.35 * sin(TIME * 4.1 + own);
	VERTEX.z += up * 0.35 * sin(TIME * 3.3 + own * 1.9);
	tint = COLOR.rgb * (0.92 + 0.08 * sin(TIME * 9.0 + own));
}

void fragment() {
	ALBEDO = tint;
}
