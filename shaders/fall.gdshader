shader_type spatial;
render_mode cull_disabled, unshaded, blend_mix, depth_draw_never;
// v2 waterfalls (TerrainBuilder.fall_arrays). Sheet: glassy over the lip,
// white streaks racing down, ragged edges; tall falls break into spray low
// down. Run-out: foam streaming off downstream. Pool: churning foam rings.
global uniform float daylight;
varying float kind;
varying float hw;
varying float drop;
varying float down;

float hash(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
float vnoise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	kind = UV2.x;
	hw = UV2.y;
	drop = COLOR.r * 30.0;
	down = COLOR.g;
}

void fragment() {
	vec3 white = vec3(0.95, 0.98, 1.0);
	vec3 body = vec3(0.52, 0.76, 0.90);
	vec3 col;
	float a;
	if (kind < 0.5) {
		float x = UV.x * hw;
		float y = UV.y;
		float s1 = vnoise(vec2(x * 2.2, y * 0.30 - TIME * 2.4));
		float s2 = vnoise(vec2(x * 5.5 + 3.0, y * 0.7 - TIME * 3.6));
		float s3 = vnoise(vec2(x * 12.0 + 9.0, y * 1.6 - TIME * 5.0));
		float st = s1 * 0.5 + s2 * 0.32 + s3 * 0.18;
		// Glassy over the lip, white once it's falling.
		float glass = 1.0 - smoothstep(0.1, 0.6, y - 0.6);
		col = mix(body, white, clamp(smoothstep(0.35, 0.7, st) * 0.85 + 0.25 * down, 0.0, 1.0));
		col = mix(col, vec3(0.30, 0.60, 0.75) + 0.25 * st, glass * 0.7);
		float edge = abs(UV.x) + (vnoise(vec2(y * 1.2 - TIME * 3.0, UV.x * 4.0)) - 0.5) * 0.35;
		a = smoothstep(1.0, 0.78, edge) * mix(0.96, 0.8, glass);
		// Tall falls: the lower part breaks up into drifting spray.
		float spray = smoothstep(7.0, 18.0, drop) * smoothstep(0.45, 1.0, down);
		float puff = vnoise(vec2(x * 1.6, y * 0.9 - TIME * 1.6)) * 0.6 + vnoise(vec2(x * 4.0, y * 2.2 - TIME * 2.8)) * 0.4;
		col = mix(col, white, spray * 0.8);
		a *= 1.0 - spray * smoothstep(0.75, 0.25, puff) * 0.85;
		// Churned white where it meets the water.
		col = mix(col, white, smoothstep(0.85, 1.0, down));
	} else if (kind < 1.5) {
		float x = UV.x * hw;
		float t = UV.y;
		float f = vnoise(vec2(x * 2.5, t * 1.4 - TIME * 2.2)) * 0.6 + vnoise(vec2(x * 6.0, t * 3.0 - TIME * 3.2)) * 0.4;
		col = mix(body, white, smoothstep(0.3, 0.6, f));
		a = smoothstep(1.0, 0.65, abs(UV.x) + (f - 0.5) * 0.4) * mix(0.95, 0.15, down) * smoothstep(0.25, 0.55, f + 0.35 * (1.0 - down));
	} else {
		float r = length(UV);
		float ang = atan(UV.y, UV.x);
		float ring = vnoise(vec2(ang * 3.0 + r * 2.0, r * 5.0 - TIME * 1.8)) * 0.6 + vnoise(vec2(ang * 7.0, r * 11.0 - TIME * 2.6)) * 0.4;
		col = mix(body, white, smoothstep(0.35, 0.65, ring + (1.0 - r) * 0.4));
		a = smoothstep(1.0, 0.45, r) * smoothstep(0.25, 0.5, ring + (1.0 - r) * 0.5) * 0.9;
	}
	ALBEDO = col * daylight;
	ALPHA = a;
}
