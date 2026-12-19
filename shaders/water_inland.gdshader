shader_type spatial;
render_mode cull_disabled, unshaded, blend_mix, depth_draw_never;
// Lakes and rivers, smooth: depth colour from clear shallows to deep blue,
// a rippled surface lit by the sun with soft highlights and sky reflected
// at a glancing angle, currents streaming downstream (COLOR.rg), soft foam
// along gentle banks.

uniform sampler2D ground : filter_linear, repeat_disable;
uniform float size = 320.0;
global uniform float daylight;
varying vec3 wpos;
varying vec2 cur;
varying float swamp;
varying float whitew;
varying float vdepth;   // true depth from the mesh (UV.y = 1 marks it given)
varying float has_d;
varying float edge;   // 1 at the sheet's dry edge corners   // v2: rapids and falls (from the water's own slope)

uniform float res = 1.0;   // ground texels per metre (v2/w3: the 0.5 m ground)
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
float hash(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
float vnoise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
// Ripples: two layers crossing on still water; on a river the layers are
// stretched along the current and carried with it.
float surf(vec2 p, vec2 dir, float flowing, float spd) {
	vec2 perp = vec2(-dir.y, dir.x);
	vec2 s = vec2(dot(p, perp), dot(p, dir));
	vec2 str = mix(vec2(1.0), vec2(1.8, 0.55), flowing);
	vec2 m = s * str;
	float t = TIME;
	float a = vnoise(m * 1.3 + vec2(0.0, -t * (0.25 + 2.0 * spd)) + vec2(t * 0.07, 0.0));
	float b = vnoise(m * 2.7 + vec2(3.1, -t * (0.4 + 2.6 * spd)) - vec2(t * 0.11, 0.0));
	float c = vnoise(m * 5.3 + vec2(7.7, -t * (0.6 + 3.0 * spd)));
	return a * 0.55 + b * 0.3 + c * 0.15;
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	cur = COLOR.rg * 2.0 - 1.0;
	swamp = COLOR.b;
	vdepth = UV.x;
	has_d = UV.y;
	edge = clamp(UV.y - 1.0, 0.0, 1.0);
	whitew = COLOR.a < 0.999 ? COLOR.a : 0.0;   // old meshes leave alpha at 1
}

void fragment() {
	vec2 p = wpos.xz;
	float gh = ground_h(p);
	float depth = res > 1.5 ? wpos.y - gh : (has_d > 0.5 ? vdepth : wpos.y - gh);   // per pixel from the 0.5 m ground where given
	float spd = length(cur);
	float flowing = smoothstep(0.1, 0.4, spd);
	vec2 dir = spd > 0.05 ? cur / spd : normalize(vec2(1.0, 0.35));
	float e = 0.08;
	float h = surf(p, dir, flowing, spd);
	float hx = surf(p + vec2(e, 0.0), dir, flowing, spd);
	float hz = surf(p + vec2(0.0, e), dir, flowing, spd);
	vec3 n = normalize(vec3((h - hx) / e * 0.18, 1.0, (h - hz) / e * 0.18));
	vec3 v = normalize(CAMERA_POSITION_WORLD - wpos);
	vec3 sun = normalize(vec3(-0.35, 0.85, 0.4));
	// Body colour: clear teal in the shallows to deep blue.
	float d = smoothstep(-0.1, 1.4, depth);
	// Lakes clear teal to blue; rivers darker; swamps dark and green.
	vec3 shallow = mix(vec3(0.24, 0.64, 0.72), vec3(0.14, 0.45, 0.56), flowing);
	vec3 deep = mix(vec3(0.07, 0.30, 0.52), vec3(0.05, 0.20, 0.38), flowing);
	shallow = mix(shallow, vec3(0.20, 0.33, 0.20), swamp);
	deep = mix(deep, vec3(0.08, 0.16, 0.10), swamp);
	vec3 col = mix(shallow, deep, d);
	// Sky in the surface at a glancing angle, sun highlight on the ripples.
	float fres = pow(1.0 - clamp(dot(n, v), 0.0, 1.0), 3.0);
	col = mix(col, vec3(0.70, 0.86, 0.96), fres * 0.35);
	float diff = clamp(dot(n, sun), 0.0, 1.0);
	col *= 0.85 + 0.25 * diff;
	float spec = pow(clamp(dot(reflect(-sun, n), v), 0.0, 1.0), 90.0);
	col += vec3(1.0, 0.98, 0.92) * spec * 0.9;
	// Soft bright crests: on a river they read as streaks of current.
	col = mix(col, vec3(0.85, 0.96, 1.0), smoothstep(0.62, 0.78, h) * mix(0.12, 0.35, flowing));
	float a = mix(mix(0.78, 0.94, d), 0.95, swamp);
	// Where a river meets the sea it fades into the sea.
	float to_sea = 0.0;
	if (wpos.y < 0.45) {
		float sea_near = min(min(ground_h(p + vec2(3.0, 0.0)), ground_h(p - vec2(3.0, 0.0))), min(ground_h(p + vec2(0.0, 3.0)), ground_h(p - vec2(0.0, 3.0))));
		to_sea = sea_near < 0.0 ? 1.0 - smoothstep(0.04, 0.45, wpos.y) : 0.0;
		// Over the sea floor itself it gives way to the sea, softly (a hard
		// mesh edge showed where the river water stopped).
		float bed = has_d > 0.5 ? wpos.y - vdepth : gh;   // the carved bed (banks raised the coarse one)
		// Where the bed is below sea level the sea plane is right there at 0:
		// as this water comes down to it, it hands over to the sea.
		to_sea = max(to_sea, smoothstep(0.05, -0.15, bed) * (1.0 - smoothstep(0.03, 0.4, wpos.y)));
	}
	if (has_d > 0.5) {
		// Over the sea floor the sheet's edge fades out rather than ending
		// in a line over the sea.
		float bed2 = wpos.y - vdepth;
		to_sea = max(to_sea, smoothstep(0.05, -0.15, bed2) * smoothstep(0.0, 0.9, edge));
	}
	// Soft foam lapping on gentle banks (not at the foot of a wall).
	float slope = (depth < 0.25 && has_d < 0.5) ? abs(ground_h(p + vec2(0.5, 0.0)) - gh) + abs(ground_h(p + vec2(0.0, 0.5)) - gh) : 9.0;
	float lap = 0.05 + 0.04 * sin(TIME * 1.3 + vnoise(p * 0.6) * 6.28);
	float foam = (1.0 - smoothstep(lap * 0.4, lap + 0.08, depth)) * (1.0 - smoothstep(0.4, 0.8, slope)) * (1.0 - to_sea);
	foam *= 0.6 + 0.4 * vnoise(p * 3.0 + TIME * 0.3);
	col = mix(col, vec3(0.96, 1.0, 1.0), foam);
	a = mix(a, 0.95, foam);
	// Steep water (rapids, falls): white water streaming down the slope.
	// Face normal from view-space position (small numbers near the camera):
	// from world position, phone GPUs' low-precision derivatives marked flat
	// ground as rock along triangle edges (grid lines on the grass).
	vec3 gn = normalize((INV_VIEW_MATRIX * vec4(cross(dFdy(VERTEX), dFdx(VERTEX)), 0.0)).xyz);
	float steep = whitew;
	if (steep > 0.0) {
		vec2 down = length(gn.xz) > 0.001 ? normalize(gn.xz) * sign(gn.y) : dir;
		vec2 q = vec2(dot(p, vec2(-down.y, down.x)), dot(p, down) + wpos.y);
		float streak = vnoise(vec2(q.x * 3.0, q.y * 0.6 - TIME * 3.0)) * 0.6 + vnoise(vec2(q.x * 7.0, q.y * 1.4 - TIME * 4.5)) * 0.4;
		vec3 white = mix(vec3(0.72, 0.86, 0.94), vec3(0.98, 1.0, 1.0), smoothstep(0.35, 0.75, streak));
		col = mix(col, white, steep);
		a = mix(a, 0.97, steep);
	}
	// The shoreline where the ground meets the water (depth from the mesh
	// crosses 0 between a wet corner and a tucked dry one), not the mesh edge.
	if (has_d > 0.5) a *= smoothstep(-0.03, 0.05, res > 1.5 ? depth : vdepth);
	ALBEDO = col * daylight;
	ALPHA = a * (1.0 - to_sea);
}
