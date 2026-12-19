shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled;
// Frozen Spire aurora: rippling green-violet curtains, brightest at night.
global uniform float daylight;
float h1(float x) { return fract(sin(x * 127.1) * 43758.5); }
float n1(float x) { float i = floor(x); float f = fract(x); return mix(h1(i), h1(i + 1.0), f * f * (3.0 - 2.0 * f)); }
void fragment() {
	float x = UV.x * 3.0 + TIME * 0.05;
	float rays = n1(x * 9.0 + TIME * 0.3) * 0.6 + n1(x * 23.0 - TIME * 0.5) * 0.4;
	float fold = 0.5 + 0.5 * sin(UV.x * 14.0 + TIME * 0.4 + n1(x * 3.0) * 4.0);
	float v = UV.y;
	float body = smoothstep(0.0, 0.12, v) * pow(1.0 - v, 1.6);
	vec3 col = mix(vec3(0.15, 1.0, 0.55), vec3(0.6, 0.3, 1.0), smoothstep(0.35, 0.95, v));
	float night = smoothstep(0.62, 0.38, daylight) * 1.3;
	ALBEDO = col * body * (0.35 + 0.65 * rays) * (0.6 + 0.4 * fold) * night * 0.9;
}
