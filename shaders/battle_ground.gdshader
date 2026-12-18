shader_type spatial;
render_mode specular_disabled;
// Battle field ground: pixel patches of the biome's four colours; water
// rolls and glints when `water` is on.
uniform vec3 c0 : source_color; uniform vec3 c1 : source_color;
uniform vec3 c2 : source_color; uniform vec3 c3 : source_color;
uniform float water = 0.0;
varying vec3 wp;
float h21(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vn(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1, 0)), f.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), f.x), f.y);
}
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 px = floor(wp.xz * 10.0) / 10.0;
	vec2 q = px;
	if (water > 0.5) q += vec2(TIME * 0.25, sin(TIME * 0.4) * 0.3);
	float n = vn(q * 0.35) * 0.6 + vn(q * 1.3) * 0.3 + h21(px) * 0.1;
	vec3 c = n < 0.3 ? c0 : (n < 0.5 ? c1 : (n < 0.7 ? c2 : c3));
	if (water > 0.5 && vn(q * 2.0 + TIME * 0.6) > 0.82) c = mix(c, vec3(1.0), 0.6);
	ALBEDO = c;
	ROUGHNESS = 1.0;
}
