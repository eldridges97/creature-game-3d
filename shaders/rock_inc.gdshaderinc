// Shared rock look for terrain v2 faces and RockForms meshes.
float hash1(float x) { return hash(vec2(x, 3.7)); }   // needs hash(vec2) above
// Voronoi on a plane: x = distance to nearest edge, y = cell id hash.
vec2 vor(vec2 p) {
	vec2 g = floor(p); vec2 f = fract(p);
	float d1 = 9.0; float d2 = 9.0; vec2 id = vec2(0.0);
	for (int j = -1; j <= 1; j++) for (int i = -1; i <= 1; i++) {
		vec2 o = vec2(float(i), float(j));
		vec2 c = o + vec2(hash(g + o), hash(g + o + 31.7)) * 0.85 + 0.075;
		float d = length(c - f);
		if (d < d1) { d2 = d1; d1 = d; id = g + o; } else if (d < d2) { d2 = d; }
	}
	return vec2(d2 - d1, hash(id + 5.1));
}
// Rock colours per strip row (Forest, Desert, Swamp, Snow, Forest, Badlands, Volcanic, Forest).
vec3 rock_col(float s) {
	int i = int(s + 0.5);
	if (i == 1) return vec3(0.72, 0.60, 0.44);
	if (i == 2) return vec3(0.36, 0.38, 0.33);
	if (i == 3) return vec3(0.55, 0.74, 0.90);   // glacier ice
	if (i == 5) return vec3(0.66, 0.40, 0.30);
	if (i == 6) return vec3(0.25, 0.23, 0.24);
	return vec3(0.44, 0.45, 0.44);
}
// Rock varies from place to place: x tone (dark .. light), y smooth (0
// fractured .. 1 big smooth slabs), z mud, w moss amount.
vec4 rock_var(vec3 wp) {
	vec2 r = wp.xz + vec2(wp.y * 0.35, -wp.y * 0.2);
	float tone = vnoise(r / 23.0) * 0.65 + vnoise(r / 7.0 + 31.0) * 0.35;
	float smooth_r = smoothstep(0.35, 0.75, vnoise(r / 31.0 + 57.0));
	float mud = smoothstep(0.55, 0.8, vnoise(r / 17.0 + 83.0)) * smoothstep(9.0, 2.0, wp.y);
	float moss = smoothstep(0.3, 0.75, vnoise(r / 19.0 + 121.0));
	return vec4(tone, smooth_r, mud, moss);
}
// Jointed rock on a face: blocks stretched along the strata, dark cracks,
// each block a shade lighter or darker, lit on its upper edge. wp: world
// position, for the variation from place to place.
vec3 rock_face(vec2 uv, float s, float lit, vec3 wp) {
	vec2 q = floor(uv * 16.0) / 16.0;   // pixel art grid
	vec4 rv = rock_var(wp);
	// Smooth rock: bigger blocks, fewer cracks. Fractured: small, many.
	vec2 sc = mix(vec2(1.3, 2.2), vec2(0.5, 0.8), rv.y);
	vec2 v1 = vor(q * sc);
	vec2 v2 = vor(q * sc * 2.7 + 7.0);
	vec2 v3 = vor(q * vec2(6.0, 9.0) + 3.0);
	vec3 base = rock_col(s);
	// Tone: dark to light, a touch warmer when light, cooler when dark.
	base *= mix(0.62, 1.32, rv.x);
	base *= mix(vec3(0.94, 0.97, 1.06), vec3(1.06, 1.02, 0.94), rv.x);
	float shade = 0.74 + 0.36 * v1.y + 0.10 * (v2.y - 0.5);
	// Strata: faint horizontal bands.
	shade *= 0.93 + 0.14 * vnoise(vec2(wp.y * 1.7, floor(uv.x * 0.2)));
	// Water stains running down the rock, darker in long streaks.
	float stain = smoothstep(0.45, 0.8, hash1(floor(q.x * 1.3)) * 0.6 + hash1(floor(q.x * 0.4) + 9.0) * 0.4);
	shade *= 1.0 - 0.22 * stain;
	// Grain: speckle and small pits.
	shade *= 0.93 + 0.14 * hash(q * 16.0);
	shade *= 1.0 - 0.18 * smoothstep(0.06, 0.0, v3.x) * (1.0 - rv.y);
	vec3 c = base * shade * lit;
	// Upper edges of blocks catch light, lower edges shadowed.
	float top_edge = smoothstep(0.10, 0.0, vor((q + vec2(0.0, 0.06)) * sc).x);
	c *= 1.0 + 0.14 * top_edge;
	c = mix(c, base * 0.26, smoothstep(0.07, 0.02, v1.x));   // deep joints
	c = mix(c, base * 0.55, smoothstep(0.05, 0.015, v2.x) * mix(0.8, 0.25, rv.y));   // fine cracks
	// Lichen: pale specks on light rock.
	float li = step(0.93, hash(floor(q * 8.0) + 77.0)) * step(0.5, vnoise(q * 0.9 + 11.0));
	c = mix(c, vec3(0.72, 0.74, 0.55), li * 0.6);
	// Mud washed down the lower rock, in drips.
	float drip = rv.z * smoothstep(0.3, 0.7, hash1(floor(q.x * 2.0) + 41.0) + 0.4 - fract(wp.y * 0.13) * 0.4);
	c = mix(c, vec3(0.36, 0.28, 0.19) * (0.85 + 0.3 * hash(q * 16.0 + 5.0)), clamp(drip, 0.0, 0.75));
	return c;
}
