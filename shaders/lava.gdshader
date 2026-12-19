// Moltres's Caldera Nest: flowing lava under drifting crust plates, pixel
// sized to match the painted world. cooled = a crusted-over cell.
shader_type spatial;
render_mode cull_disabled;
uniform bool cooled = false;
uniform bool bubbles = false;   // a pool: bubbles swell and pop
varying vec3 wp;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) {
	float v = 0.0, a = 0.5;
	for (int k = 0; k < 4; k++) { v += a * noise(p); p *= 2.03; a *= 0.5; }
	return v;
}
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = floor(wp.xz * 16.0) / 16.0 * 1.7;
	float t = TIME * (cooled ? 0.0 : 0.22);
	vec2 q = vec2(fbm(p + vec2(t, 0.0)), fbm(p + vec2(0.0, -t) + 3.1));
	float n = fbm(p * 1.3 + q * 1.8 + vec2(t * 0.6, t * 0.3));
	float pulse = 0.85 + 0.15 * sin(TIME * 2.0 + n * 7.0);
	if (cooled) {
		float crack = 1.0 - smoothstep(0.0, 0.035, abs(n - 0.5));
		ALBEDO = vec3(0.13, 0.1, 0.1) + vec3(0.05) * noise(p * 8.0);
		ROUGHNESS = 0.95;
		EMISSION = vec3(1.0, 0.3, 0.05) * crack * 0.9 * pulse;
	} else {
		float molten = smoothstep(0.43, 0.55, n);
		vec3 hot = mix(vec3(1.0, 0.32, 0.03), vec3(1.0, 0.82, 0.3), smoothstep(0.62, 0.85, n));
		vec3 crust = vec3(0.16, 0.05, 0.03) + vec3(0.06, 0.02, 0.0) * noise(p * 9.0);
		ALBEDO = mix(crust, hot * 0.3, molten);
		ROUGHNESS = mix(0.9, 0.3, molten);
		EMISSION = hot * molten * 2.2 * pulse + vec3(0.25, 0.04, 0.0) * (1.0 - molten);
		if (bubbles) {
			// One bubble per cell: swells as a dark-skinned dome with a bright
			// rim, then pops into a flash ring.
			vec2 g = wp.xz / 1.9;
			vec2 id = floor(g);
			vec2 f = fract(g) - 0.5 - (vec2(hash(id), hash(id + 7.3)) - 0.5) * 0.5;
			float ph = fract(TIME * (0.25 + 0.3 * hash(id + 3.1)) + hash(id + 9.7));
			float r = 0.42 * smoothstep(0.0, 0.85, ph);
			float d = length(f);
			float on = step(0.55, hash(id + 1.9) + 0.25 * sin(TIME * 0.2 + id.x));   // only some cells boil at a time
			float dome = smoothstep(r, r - 0.06, d) * step(ph, 0.85);
			float rim = smoothstep(0.05, 0.0, abs(d - r)) * step(ph, 0.85);
			float pop = smoothstep(0.08, 0.0, abs(d - (ph - 0.85) * 3.0)) * step(0.85, ph) * (1.0 - (ph - 0.85) / 0.15);
			dome *= on; rim *= on; pop *= on;
			ALBEDO = mix(ALBEDO, vec3(0.2, 0.06, 0.02), dome * 0.5);
			EMISSION += vec3(1.0, 0.75, 0.3) * (rim * 1.6 + pop * 2.5) + vec3(1.0, 0.4, 0.05) * dome * 0.8;
		}
	}
}
