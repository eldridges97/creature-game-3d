shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, specular_disabled, unshaded;
// Soft cloud billboards: each a camera-facing quad with its own billowing
// noise shape, lit on top, shadowed underneath. Many overlap into a mass.
global uniform float daylight;
uniform vec3 top_col : source_color = vec3(0.45, 0.46, 0.52);
uniform vec3 under_col : source_color = vec3(0.12, 0.13, 0.17);
uniform float density = 0.9;
varying vec3 seed;
float hash(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
float vnoise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) { float v = 0.0; float a = 0.5; for (int k = 0; k < 5; k++) { v += a * vnoise(p); p = p * 2.07 + 1.3; a *= 0.5; } return v; }
void vertex() {
	vec2 sc = vec2(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz));
	seed = MODEL_MATRIX[3].xyz;
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(sc.x, 0, 0, 0), vec4(0, sc.y, 0, 0), vec4(0, 0, 1, 0), vec4(0, 0, 0, 1));
}
void fragment() {
	vec2 c = UV * 2.0 - 1.0;
	vec2 o = seed.xz * 0.37 + vec2(TIME * 0.02, TIME * 0.013);
	float n = fbm(c * 1.6 + o);
	// Round-ish body eroded by the noise: billows at the edge, flat-ish base.
	float body = 1.0 - length(c * vec2(1.0, 1.25 - 0.35 * step(0.0, c.y)));
	float a = smoothstep(0.0, 0.35, body + (n - 0.5) * 0.9);
	float light = smoothstep(-0.7, 0.8, -c.y + (n - 0.5) * 0.8);   // UV.y grows downward
	vec3 col = mix(under_col, top_col, light) * (0.45 + 0.55 * daylight);
	ALBEDO = col * COLOR.rgb;
	ALPHA = a * COLOR.a * density * smoothstep(10.0, 35.0, length(VERTEX));
}
