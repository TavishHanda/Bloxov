shader_type spatial;
// Your own shadow's body (scripts/own_shadow.gd): only ever drawn into the sun's shadow map. Its upper half is slid along
// the sunlight, past your first-person gun and hands. The shadow it throws on the ground and walls is the same (it moves
// along the light), but it no longer darkens the gun whenever the sun is behind you.
render_mode unshaded;

uniform vec3 light_dir = vec3(0.0, -1.0, 0.0);
uniform float slide = 0.0;
uniform float feet_y = 0.0;
uniform float eyes_y = 1.6;

void vertex() {
	vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float part = smoothstep(eyes_y - 0.9, eyes_y - 0.5, at.y);
	// (never into the ground)
	float room = max(at.y - feet_y - 0.1, 0.0) / max(-light_dir.y, 0.05);
	at += light_dir * min(slide * part, room);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(at, 1.0)).xyz;
}

void fragment() {
	ALBEDO = vec3(0.0);
}
