// The waterfall by the creek (World art 0.17; redone after 0.43.0: it hides the secret room behind it). Two meshes from
// tools/make_waterfall.gd: the water running over the rock and falling round it (splash = 0), and the foam and spray at
// its foot (splash = 1). Streaks from the creek's ripple texture (art_source/scripts/make_water.py) in a few flat
// tones, 32 px a metre like the ground. Nothing is see-through: pixels are drawn or left out, so it costs no more than
// a wall, hides what's behind it on every graphics setting, and never sorts wrongly with the creek.
// No collision anywhere: you walk through it, and it opens round your eyes as you do.
shader_type spatial;
render_mode cull_disabled, specular_disabled;

uniform sampler2D ripples : filter_nearest_mipmap, repeat_enable;
uniform float splash = 0.0;
uniform vec3 deep : source_color = vec3(0.19, 0.32, 0.38);
uniform vec3 mid : source_color = vec3(0.34, 0.49, 0.55);
uniform vec3 light : source_color = vec3(0.55, 0.69, 0.73);
uniform vec3 pale : source_color = vec3(0.76, 0.85, 0.87);
uniform vec3 foam : source_color = vec3(0.95, 0.97, 0.97);
uniform float start = 1.3;        // metres a second over the rim ...
uniform float pull = 6.0;         // ... and how hard it speeds up falling

const float PX = 32.0;

float noise(vec2 at) {
	return texture(ripples, at).b;
}

vec3 tone(float v) {
	return v < 0.30 ? deep : v < 0.45 ? mid : v < 0.60 ? light : v < 0.76 ? pale : foam;
}

void fragment() {
	vec2 m = (floor(UV * PX) + 0.5) / PX;   // (snapped to the pixel grid)
	float v;
	if (splash < 0.5) {
		// how long ago this water left the rim: streaks in it stretch by themselves as it speeds up
		float drop = m.y - UV2.x;
		float t = drop < 0.0 ? drop / start : (sqrt(start * start + 2.0 * pull * drop) - start) / pull;
		float fall = clamp(drop / 6.8, 0.0, 1.0);
		float thick = noise(vec2(m.x * 0.23, 0.35 + TIME * 0.012));            // (ropes of water that stay put)
		float a = noise(vec2(m.x * 0.75, (t - TIME) * 0.55));
		float b = noise(vec2(m.x * 1.7 + 0.3, (t - TIME * 1.12) * 0.9));
		v = 0.28 * thick + 0.40 * a + 0.32 * b;
		v = (v - 0.5) * 1.5 + 0.44;
		v += 0.30 * smoothstep(0.62, 1.0, fall) + 0.16 * (1.0 - smoothstep(0.0, 0.5, abs(drop)));   // (white at the rim and low down)
		// high up, where there's only cliff behind it, it parts round the rock; the gaps close as it falls, well above the door
		float high = 1.0 - smoothstep(0.0, 0.33, fall);
		float open = high * (1.0 - smoothstep(-0.05, 0.03, thick - 0.46 * high)) * 1.2 + 0.36 * high * smoothstep(0.45, 1.0, UV2.y);
		open = max(open, 0.5 * (1.0 - smoothstep(0.0, 0.8, m.y)));             // (where it wells up)
		v = max(v, 0.02);
		if (v < open) {
			discard;
		}
	} else if (UV2.y < 0.5) {
		// foam on the pool, spreading out and breaking up
		vec2 q = vec2(m.x, floor(UV.y * 2.05 * PX) / PX);
		float a = noise(vec2(q.x * 0.55, q.y * 0.5 - TIME * 0.22));
		float cut = 0.20 + UV.y * 0.55 + UV2.x * 0.8;
		if (a * 0.5 + 0.5 < cut) {
			discard;   // (most of it is open water: found out with half the work)
		}
		float b = noise(vec2(q.x * 1.1 + 0.4, q.y * 0.9 - TIME * 0.33));
		v = a * 0.5 + b * 0.5;
		if (v < cut) {
			discard;
		}
		v = v < cut + 0.08 ? 0.7 : 0.9;
	} else {
		// spray jumping up round the foot
		vec2 q = vec2(m.x, floor(UV.y * 0.8 * PX) / PX);
		float a = noise(vec2(q.x * 0.8, q.y * 0.55 - TIME * 0.5));
		float cut = 0.36 + UV.y * 0.42 + UV2.x * 0.8;
		if (a * 0.55 + 0.45 < cut) {
			discard;
		}
		float b = noise(vec2(q.x * 1.9 + 0.2, q.y * 1.1 - TIME * 0.8));
		v = a * 0.55 + b * 0.45;
		if (v < cut) {
			discard;
		}
		v = v < cut + 0.10 ? 0.7 : 0.9;
	}
	// it opens round your eyes, pixel by pixel, so walking through never fills the screen
	float near = smoothstep(0.15, 0.5, length(VERTEX));
	if (near < 1.0 && fract(sin(dot(floor(UV * PX), vec2(12.9, 78.2))) * 43758.5) >= near) {
		discard;
	}
	if (splash > 0.5) {
		NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);   // (lit from above, whichever side you see)
	}
	ALBEDO = tone(v) * 0.85;
	EMISSION = tone(v) * vec3(0.19, 0.17, 0.14);   // (light comes through it: its shady side isn't night blue)
}
