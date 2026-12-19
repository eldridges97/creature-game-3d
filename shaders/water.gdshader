shader_type spatial;
render_mode cull_disabled, unshaded, blend_mix, depth_draw_never;
// The sea, smooth: clear turquoise over sand to deep blue, a lit swell
// with sun highlights and sky at glancing angles, waves rolling in over the
// shallows, soft foam at the waterline.

uniform sampler2D ground : filter_linear, repeat_disable;
uniform float size = 320.0;
uniform float res = 1.0;   // ground texels per metre (v2: the 0.5 m carved ground)

// Bilinear by hand: float textures aren't filtered on every GPU, which drew
// the depth bands as 1 m squares.
float ground_h(vec2 w) {
	vec2 c = clamp(w * res, vec2(0.0), vec2((size - 1.0) * res - 0.001));
	ivec2 i = ivec2(floor(c));
	vec2 t = c - vec2(i);
	float a = texelFetch(ground, i, 0).r;
	float b = texelFetch(ground, i + ivec2(1, 0), 0).r;
	float d = texelFetch(ground, i + ivec2(0, 1), 0).r;
	float e = texelFetch(ground, i + ivec2(1, 1), 0).r;
	return mix(mix(a, b, t.x), mix(d, e, t.x), t.y);
}
uniform float tide = 0.0;
uniform float smooth_r = 0.0;   // v2: depth colours from a blurred sea floor (no 1 m steps)
varying vec3 wpos;
global uniform float daylight;

float hash(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
float vnoise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float swell(vec2 p) {
	float t = TIME;
	return vnoise(p * 0.35 + vec2(t * 0.10, t * 0.06)) * 0.5 + vnoise(p * 0.9 - vec2(t * 0.08, -t * 0.13)) * 0.3 + vnoise(p * 2.2 + vec2(t * 0.2, t * 0.15)) * 0.2;
}

void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
	vec2 p = wpos.xz;
	vec2 uv = (p + 0.5) / size;
	float g = ground_h(p);
	if (uv.x < 0.0 || uv.y < 0.0 || uv.x > 1.0 || uv.y > 1.0) g = -12.0;
	float depth = tide - g;
	if (depth < -0.02) discard;
	float e = 0.15;
	float h = swell(p);
	vec3 n = normalize(vec3((h - swell(p + vec2(e, 0.0))) / e * 0.45, 1.0, (h - swell(p + vec2(0.0, e))) / e * 0.45));
	vec3 v = normalize(CAMERA_POSITION_WORLD - wpos);
	vec3 sun = normalize(vec3(-0.35, 0.85, 0.4));
	// Clear green-turquoise over sand, through to deep ocean blue.
	vec3 c0 = vec3(0.50, 0.86, 0.66);
	vec3 c1 = vec3(0.20, 0.64, 0.62);
	vec3 c2 = vec3(0.10, 0.38, 0.62);
	vec3 c3 = vec3(0.05, 0.20, 0.42);
	float cd = depth;
	if (smooth_r > 0.0) {
		float r = smooth_r;
		float gs = g * 0.2 + (ground_h(p + vec2(r, 0.0)) + ground_h(p - vec2(r, 0.0)) + ground_h(p + vec2(0.0, r)) + ground_h(p - vec2(0.0, r))) * 0.1
			+ (ground_h(p + vec2(r, r) * 1.6) + ground_h(p - vec2(r, r) * 1.6) + ground_h(p + vec2(r, -r) * 1.6) + ground_h(p - vec2(r, -r) * 1.6)) * 0.1;
		cd = max(tide - gs, 0.0);
		cd = mix(cd, depth, smoothstep(0.6, 0.0, depth));   // true depth at the waterline
	}
	vec3 col = mix(c0, c1, smoothstep(0.0, 2.0, cd));
	col = mix(col, c2, smoothstep(1.5, 6.0, cd));
	col = mix(col, c3, smoothstep(6.0, 14.0, cd));
	float fres = pow(1.0 - clamp(dot(n, v), 0.0, 1.0), 3.0);
	col = mix(col, vec3(0.72, 0.87, 0.96), fres * 0.5);
	col *= 0.86 + 0.24 * clamp(dot(n, sun), 0.0, 1.0);
	col += vec3(1.0, 0.98, 0.92) * pow(clamp(dot(reflect(-sun, n), v), 0.0, 1.0), 120.0) * 0.9;
	float a = mix(0.5, 0.94, smoothstep(0.0, 2.5, cd));
	// Waves rolling in over the shallows.
	float w = 0.0;
	if (depth < 3.0) {
		float ph = depth * 0.55 + TIME * 0.22 + (vnoise(p * 0.15) - 0.5) * 0.6;
		w = smoothstep(0.88, 1.0, sin(ph * 6.2832) * 0.5 + 0.5) * (1.0 - depth / 3.0) * (0.6 + 0.6 * vnoise(p * 0.8));
	}
	// Foam along the waterline, breathing with the waves.
	float lap = 0.06 + 0.05 * sin(TIME * 1.1 + vnoise(p * 0.3) * 6.28);
	float foam = 1.0 - smoothstep(lap * 0.3, lap + 0.12, depth);
	foam *= 0.65 + 0.35 * vnoise(p * 2.5 + TIME * 0.25);
	foam = max(foam, w * 0.7);
	col = mix(col, vec3(0.97, 1.0, 1.0), foam);
	a = mix(a, 0.95, foam);
	ALBEDO = col * daylight;
	ALPHA = a;
}
