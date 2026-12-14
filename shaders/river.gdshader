shader_type spatial;
render_mode cull_disabled, unshaded, blend_mix, depth_draw_never;
// River strips (TerrainBuilder.river_arrays): the water's pattern runs along
// the strip itself, so it bends with the river and pours over each fall.
// UV.x across (-1..1), UV.y flow distance (shorter where it races, so the
// pattern stretches and speeds up), UV2.x half width in metres; COLOR.b
// swamp, COLOR.a = 1 - white water.

uniform sampler2D ground : filter_linear, repeat_disable;
uniform float size = 1024.0;
global uniform float daylight;
varying vec3 wpos;
varying float swamp;
varying float rapid;
varying float hw;
varying float spring;   // 0 at a river's head, 1 from 8 m on

float ground_h(vec2 w) {
	vec2 c = clamp(w, vec2(0.0), vec2(size - 1.001));
	ivec2 i = ivec2(floor(c));
	vec2 t = c - vec2(i);
	float a = texelFetch(ground, i, 0).r;
	float b = texelFetch(ground, i + ivec2(1, 0), 0).r;
	float d = texelFetch(ground, i + ivec2(0, 1), 0).r;
	float e = texelFetch(ground, i + ivec2(1, 1), 0).r;
	return mix(mix(a, b, t.x), mix(d, e, t.x), t.y);
}
float hash(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
float vnoise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
// Water pattern in strip space: x metres across, t along the flow.
float flowp(float x, float t) {
	float a = vnoise(vec2(x * 1.4, (t - TIME * 1.2) * 0.9));
	float b = vnoise(vec2(x * 3.1 + 5.0, (t - TIME * 1.7) * 1.9));
	float c = vnoise(vec2(x * 6.5 + 9.0, (t - TIME * 2.3) * 3.6));
	return a * 0.55 + b * 0.3 + c * 0.15;
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	swamp = COLOR.b;
	rapid = 1.0 - COLOR.a;
	hw = UV2.x;
	spring = UV2.y;
}

void fragment() {
	float x = UV.x * hw;
	float t = UV.y;
	float h = flowp(x, t);
	float hx = flowp(x + 0.08, t);
	float ht = flowp(x, t + 0.08);
	vec3 n = normalize(vec3((h - hx) * 2.2, 1.0, (h - ht) * 2.2));
	vec3 v = normalize(CAMERA_POSITION_WORLD - wpos);
	vec3 sun = normalize(vec3(-0.35, 0.85, 0.4));
	float depth = wpos.y - ground_h(wpos.xz);
	float d = smoothstep(-0.1, 1.2, depth);
	vec3 shallow = mix(vec3(0.16, 0.48, 0.60), vec3(0.20, 0.33, 0.20), swamp);
	vec3 deep = mix(vec3(0.05, 0.22, 0.40), vec3(0.08, 0.16, 0.10), swamp);
	vec3 col = mix(shallow, deep, d);
	float fres = pow(1.0 - clamp(abs(dot(n, v)), 0.0, 1.0), 3.0);
	col = mix(col, vec3(0.70, 0.86, 0.96), fres * 0.3);
	col *= 0.85 + 0.25 * clamp(dot(n, sun), 0.0, 1.0);
	col += vec3(1.0, 0.98, 0.92) * pow(clamp(dot(reflect(-sun, n), v), 0.0, 1.0), 80.0) * 0.8;
	// Current: soft bright threads running with the water.
	col = mix(col, vec3(0.80, 0.94, 1.0), smoothstep(0.6, 0.8, h) * 0.3);
	float a = mix(0.85, 0.95, d);
	// White water: rapids and falls, solid, streaming along the strip.
	vec3 white = mix(vec3(0.94, 0.98, 1.0), vec3(0.78, 0.84, 0.72), swamp);
	vec3 body = mix(vec3(0.55, 0.78, 0.92), vec3(0.42, 0.52, 0.40), swamp);
	float streak = smoothstep(0.38, 0.72, flowp(x * 1.6, t * 1.3 + 3.0));
	vec3 rush = mix(body, white, streak * 0.85 + 0.15);
	col = mix(col, rush, smoothstep(0.15, 0.7, rapid));
	a = mix(a, 1.0, smoothstep(0.2, 0.7, rapid));
	// Lapping foam at the shallow edges.
	float edge = abs(UV.x);
	col = mix(col, white, smoothstep(0.7, 0.95, edge) * (0.3 + 0.4 * vnoise(vec2(x * 3.0, t * 2.0 - TIME))) * (1.0 - rapid));
	// Fade into the bank, and into the sea at a mouth.
	a *= 1.0 - smoothstep(0.75, 1.0, edge);
	if (wpos.y < 0.45) {
		vec2 p = wpos.xz;
		float sea_near = min(min(ground_h(p + vec2(3.0, 0.0)), ground_h(p - vec2(3.0, 0.0))), min(ground_h(p + vec2(0.0, 3.0)), ground_h(p - vec2(0.0, 3.0))));
		if (sea_near < 0.0) a *= smoothstep(0.04, 0.45, wpos.y);
	}
	ALBEDO = col * daylight;
	ALPHA = a * spring;
}
