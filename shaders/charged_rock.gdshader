// Zapdos's Storm Peak: dark slate with a web of cracks that glow as the
// band charges and blaze when it's live (charge 0 quiet .. 1 live).
shader_type spatial;
uniform float charge = 0.0;
varying vec3 wp;
vec2 h2(vec2 p) { p = vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3))); return fract(sin(p) * 43758.5453); }
float edge(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	float d1 = 8.0, d2 = 8.0;
	for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
		vec2 g = vec2(float(x), float(y));
		vec2 o = h2(i + g);
		float d = length(g + o - f);
		if (d < d1) { d2 = d1; d1 = d; } else if (d < d2) { d2 = d; }
	}
	return d2 - d1;
}
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = floor(wp.xz * 16.0) / 16.0;
	float e = edge(p * 2.2);
	float fine = edge(p * 5.0 + 7.0);
	float crack = 1.0 - smoothstep(0.0, 0.09, e);
	float crack2 = (1.0 - smoothstep(0.0, 0.06, fine)) * 0.5;
	float flick = 0.75 + 0.25 * sin(TIME * 47.0 + p.x * 13.0) * sin(TIME * 31.0 + p.y * 9.0);
	float c = max(crack, crack2 * charge * (1.0 - step(0.99, charge)));
	ALBEDO = vec3(0.13, 0.13, 0.17) + vec3(0.04, 0.04, 0.05) * fract(sin(dot(floor(p * 4.0), vec2(12.9, 78.2))) * 437.5);
	ROUGHNESS = 0.8;
	float glow = 0.12 + 0.55 * charge + 0.8 * step(0.99, charge) * flick;
	EMISSION = mix(vec3(1.0, 0.85, 0.25), vec3(1.0, 0.93, 0.5), step(0.99, charge)) * c * glow;
}
