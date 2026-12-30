// Riptide's swell (scripts/ocean.gd): how high the sea stands at `p` (world x, z), shared by the water and the buoys
// so they ride the same waves. Low near the port and the ship (a swimmer's eyes are 0.3 m over the water, the pontoon's
// deck 0.8), dead calm along the hull, real seas out past the buoys.
uniform vec4 calm = vec4(29.7, -104.3, 66.3, 110.3);   // the ship: x0, z0, x1, z1
uniform vec4 inside = vec4(-180.0, -180.0, 180.0, 180.0);   // the map: x0, z0, x1, z1

float off_box(vec2 p, vec4 box) {
	return length(max(max(box.xy - p, p - box.zw), vec2(0.0)));
}

float wave_height(vec2 p, float swell) {
	float out_there = off_box(p, inside);
	float size = mix(0.11, 1.3, smoothstep(0.0, 170.0, out_there)) * smoothstep(0.0, 9.0, off_box(p, calm));
	return size * (1.0 - smoothstep(420.0, 800.0, out_there)) * swell;
}

// The swell itself, about -1 to 1, and its slope: long rollers coming in from the open sea (east-north-east, with the
// rain), sharper on top than in the troughs.
vec3 swell_at(vec2 p, float t) {
	vec3 sum = vec3(0.0);
	vec2 d = vec2(-0.110, -0.052);           // 52 m from crest to crest
	float a = dot(p, d) - t * 1.05;
	float e = sin(a) * 0.5 + 0.5;
	sum += vec3(e * e, d * e * cos(a)) * 1.0;
	d = vec2(-0.152, 0.071);                 // 37 m
	a = dot(p, d) - t * 1.25 + 1.7;
	e = sin(a) * 0.5 + 0.5;
	sum += vec3(e * e, d * e * cos(a)) * 0.6;
	d = vec2(-0.121, -0.243);                // 23 m
	a = dot(p, d) - t * 1.6 + 4.1;
	e = sin(a) * 0.5 + 0.5;
	sum += vec3(e * e, d * e * cos(a)) * 0.4;
	return vec3(sum.x * 1.05 - 0.85, sum.yz);
}
