shader_type spatial;
render_mode cull_disabled, unshaded, blend_mix, depth_draw_never;
// Waterfalls, smooth: a glassy crest over the lip, streaky water racing
// down with soft white bands, misty edges, churning foam at the foot; the
// pool below carries soft foam and spreading rings.

global uniform float daylight;
float hash(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
float vnoise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
varying vec2 dims;
varying float pool;
void vertex() { dims = UV2; pool = COLOR.b; }

void fragment() {
	float x = UV.x * dims.x;          // metres across
	float edge = min(x, dims.x - x);  // metres from the nearer side
	vec3 col;
	float a;
	if (pool > 0.5) {
		vec2 m = vec2((UV.x - 0.5) * dims.x * 0.7, UV.y);
		float r = length(m);
		float fade = 1.0 - smoothstep(0.0, dims.y, r);
		float n = vnoise(vec2(x, UV.y) * 2.5 + vec2(0.0, -TIME * 0.8)) * 0.6 + vnoise(vec2(x, UV.y) * 6.0 - TIME * 0.5) * 0.4;
		float ring = smoothstep(0.85, 1.0, sin((r * 2.2 - TIME * 1.3) * 6.2832) * 0.5 + 0.5);
		float f = clamp(fade * (n * 1.4 - 0.2) + ring * fade * 0.5, 0.0, 1.0);
		f *= smoothstep(0.0, 0.6, edge);
		col = vec3(0.96, 1.0, 1.0);
		a = f * 0.9;
	} else {
		float v = UV.y;
		float len = dims.y;
		float t = clamp(v / max(len, 0.5), 0.0, 1.0);
		// Streaks: noise stretched down the fall, moving fast.
		float s1 = vnoise(vec2(x * 3.2, (v - TIME * 4.0) * 0.6));
		float s2 = vnoise(vec2(x * 7.0 + 3.0, (v - TIME * 5.5) * 1.1));
		float s = s1 * 0.6 + s2 * 0.4;
		vec3 top = vec3(0.70, 0.90, 0.98);
		vec3 mid = vec3(0.30, 0.62, 0.84);
		col = mix(top, mid, smoothstep(0.0, 0.5, t));
		col = mix(col, vec3(0.92, 0.98, 1.0), smoothstep(0.5, 0.75, s));
		col *= 0.9 + 0.15 * s;
		// Crest: glassy highlight bending over the lip.
		col = mix(col, vec3(0.95, 1.0, 1.0), (1.0 - smoothstep(0.05, 0.35, v)) * 0.7);
		// Foam at the foot.
		float fb = len - v;
		float churn = (1.0 - smoothstep(0.0, 0.9, fb)) * (0.6 + 0.4 * vnoise(vec2(x * 4.0, v * 4.0 + TIME * 3.0)));
		col = mix(col, vec3(0.97, 1.0, 1.0), churn);
		// Soft, misty edges.
		a = 0.9 * smoothstep(0.0, 0.35 + 0.25 * vnoise(vec2(v * 2.0 - TIME * 3.0, x < dims.x * 0.5 ? 1.0 : 9.0)), edge);
	}
	ALBEDO = col * daylight;
	ALPHA = a;
}
