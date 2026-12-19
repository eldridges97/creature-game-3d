shader_type spatial;
render_mode cull_back;
// Painted ground from the 2D build, laid over the 3D island: each metre has
// a ground layer (kind map R); where layers meet they dither into each
// other pixel by pixel. Steep faces show the Gemini cliff strip for their
// rock (kind map G), with the top lip tinted to the ground above.

uniform sampler2DArray ground_tex : source_color, filter_nearest, repeat_enable;
uniform sampler2D kind_map : filter_nearest, repeat_disable;
uniform sampler2D strips : source_color, filter_nearest, repeat_enable;
uniform float size = 320.0;
uniform sampler2D layer_info : filter_nearest;   // x = layer: rgb average colour, a = speckle kept
uniform float level_h = 2.0;
uniform float shore_y = 0.35;
// Caves reuse this shader: their own kind map placed at origin, tighter
// borders, no sea sand, darker with depth, a tint per cave kind.
uniform vec2 origin = vec2(0.0);
uniform float jitter = 3.0;
uniform float sea_sand = 1.0;
uniform float depth_dark = 0.0;
uniform vec3 tint = vec3(1.0);
uniform float use_ao = 0.0;
uniform float rock_v2 = 0.0;   // terrain v2: chunky jointed rock with moss, not strips   // caves: vertex colour darkens floor by walls
varying float ao;

varying vec3 wpos;
varying vec3 wnrm;   // smooth vertex normal (1 m spread), no per-triangle steps
global uniform float season;   // 0 spring 1 summer 2 autumn 3 winter
global uniform float wetness;  // rain darkens the ground

// No sin(): it loses precision on phone GPUs at large coordinates.
float hash(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }

float vnoise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = NORMAL;
	ao = mix(1.0, COLOR.r, use_ao);
}

#include "res://shaders/rock_inc.gdshaderinc"

vec2 kind_at(vec2 cell) {
	return texture(kind_map, (clamp(cell - origin, vec2(0.0), vec2(size - 1.0)) + 0.5) / size).rg * 255.0;
}

void fragment() {
	// 16 art pixels per metre, as in the 2D build.
	vec2 px = floor(wpos.xz * 16.0);
	vec2 p = (px + 0.5) / 16.0;
	// Where ground kinds meet, the border wanders a metre or two either way.
	vec2 pj = p + (vec2(vnoise(px / 40.0), vnoise(px / 40.0 + 17.0)) - 0.5) * jitter;
	vec2 c0 = floor(pj);
	vec2 f = pj - c0;
	float best = -1.0;
	float layer = 0.0;
	vec2 corners[4] = vec2[](vec2(0.0), vec2(1.0, 0.0), vec2(0.0, 1.0), vec2(1.0));
	for (int i = 0; i < 4; i++) {
		vec2 c = corners[i];
		float w = (c.x > 0.5 ? f.x : 1.0 - f.x) * (c.y > 0.5 ? f.y : 1.0 - f.y);
		float score = w * (0.6 + 0.8 * hash(px + c * 17.0));
		if (score > best) { best = score; layer = kind_at(c0 + c).r; }
	}
	// The sea floor is all sand: mixed ground kinds there showed through the
	// water as a grid of 1 m squares.
	if (sea_sand > 0.5 && wpos.y < -0.25 - 0.3 * hash(px)) layer = 1.0;
	// Break the repeat of the ground art (its 128 px tile is 8 m): blotches
	// a few metres across each show it turned or mirrored and shifted, eight
	// ways, dithered where they meet, so no lattice shows.
	float sel = vnoise(px / 70.0) * 0.6 + vnoise(px / 29.0 + 5.3) * 0.4 + (hash(px * 0.37) - 0.5) * 0.08;
	int v = int(clamp(floor(sel * 12.0 - 2.0), 0.0, 7.0));
	vec2 q = px;
	if (v == 1) q = vec2(px.y, -px.x) + vec2(41.0, 7.0);
	else if (v == 2) q = vec2(-px.x, -px.y) + vec2(90.0, 61.0);
	else if (v == 3) q = vec2(-px.y, px.x) + vec2(13.0, 101.0);
	else if (v == 4) q = vec2(-px.x, px.y) + vec2(31.0, 77.0);
	else if (v == 5) q = vec2(px.x, -px.y) + vec2(117.0, 23.0);
	else if (v == 6) q = vec2(px.y, px.x) + vec2(64.0, 97.0);
	else if (v == 7) q = vec2(-px.y, -px.x) + vec2(5.0, 49.0);
	vec3 ground = texture(ground_tex, vec3(q / 256.0, layer)).rgb;
	// Calm the speckled art toward its average colour (less noisy from afar).
	int li = int(layer + 0.5);
	vec4 inf = texelFetch(layer_info, ivec2(li, 0), 0);
	ground = mix(inf.rgb, ground, inf.a);
	vec3 col = ground;
	// Seasons on temperate grass and earth (layer ids from IslandGen.G).
	float temp = texture(kind_map, (clamp(floor(p) - origin, vec2(0.0), vec2(size - 1.0)) + 0.5) / size).b;
	bool green_layer = layer < 0.5 || abs(layer - 4.0) < 0.5 || abs(layer - 5.0) < 0.5 || abs(layer - 13.0) < 0.5 || abs(layer - 14.0) < 0.5 || abs(layer - 15.0) < 0.5;
	// Transition days: a growing share of pixels already shows the next season.
	float ss = mod(floor(season) + step(hash(floor(px / 2.0) + 11.0), fract(season)), 4.0);
	if (green_layer) {
		if (ss < 0.5) col *= vec3(0.97, 1.05, 0.95);
		else if (ss > 1.5 && ss < 2.5 && temp < 0.72 && col.g > col.r) col = mix(col, vec3(col.g * 1.0, col.g * 0.72, col.b * 0.45), 0.7);
		else if (ss > 2.5 && temp < 0.6) {
			float lum = dot(col, vec3(0.3, 0.5, 0.2));
			if (hash(floor(px / 2.0) + 3.0) < 0.9 - (temp - 0.3)) col = vec3(0.90, 0.94, 1.0) * (0.82 + 0.3 * lum);
		}
	}
	col *= 1.0 - 0.25 * wetness;
	// Face normal from view-space position (small numbers near the camera):
	// from world position, phone GPUs' low-precision derivatives marked flat
	// ground as rock along triangle edges (grid lines on the grass).
	vec3 fn = normalize((INV_VIEW_MATRIX * vec4(cross(dFdy(VERTEX), dFdx(VERTEX)), 0.0)).xyz);
	float glass = 0.0;
	// Rock from the smooth normal: a per-triangle test turned diagonal
	// cliff edges into a zigzag and left lone diamonds on small banks.
	vec3 sn = normalize(wnrm);
	float steep = smoothstep(0.72, 0.5, sn.y);
	// A very steep triangle is rock whatever its smoothed normal says (at
	// cliff lips those showed as spikes of ground on the face).
	steep = max(steep, smoothstep(0.42, 0.3, fn.y));
	if (steep > 0.0) {
		// Where two rocks meet on one face the seam wanders a metre either
		// way instead of a straight cut.
		vec2 sj = (vec2(vnoise(px / 26.0 + 3.0), vnoise(px / 26.0 + 41.0)) - 0.5) * 2.2;
		float s = kind_at(floor(wpos.xz + sj + 0.5)).g;
		float lf = fract((wpos.y - shore_y) / level_h - 0.02);
		float v = (1.0 - lf) * 40.0;
		float row = (s * 40.0 + clamp(floor(v), 0.0, 39.0) + 0.5) / 320.0;
		// Faces running diagonally take the strip along both axes, blended
		// (picking one axis per pixel made a sawtooth on diagonal cliffs).
		float ax = abs(sn.x) / max(abs(sn.x) + abs(sn.z), 0.001);
		vec3 rz = texture(strips, vec2(floor(wpos.z * 16.0) / 128.0, row)).rgb;
		vec3 rx = texture(strips, vec2(floor(wpos.x * 16.0) / 128.0, row)).rgb;
		vec3 rock = mix(rx, rz, smoothstep(0.3, 0.7, ax));
		// The strip's top rows are its grass lip: take the ground's colour.
		if (v < 8.0) rock = mix(rock, ground * (0.85 + 0.3 * rock.g), 0.65);
		if (rock_v2 > 0.5) {
			// Triplanar: the face's own horizontal axis against height.
			float lit = 0.82 + 0.3 * clamp(dot(fn, normalize(vec3(-0.35, 0.85, 0.4))), 0.0, 1.0);
			vec3 a = rock_face(vec2(wpos.x, wpos.y), s, lit, wpos);
			vec3 b = rock_face(vec2(wpos.z, wpos.y) + 13.0, s, lit, wpos);
			rock = mix(a, b, smoothstep(0.3, 0.7, ax));
			// Moss and grass hang on ledges and spill over the lip from above,
			// thicker on wet rock (forest, swamp), none on desert or lava rock.
			float wet = (s < 0.5 || abs(s - 2.0) < 0.5 || abs(s - 4.0) < 0.5 || abs(s - 7.0) < 0.5) ? 1.0 : (abs(s - 3.0) < 0.5 ? 0.3 : 0.0);
			float mn = vnoise(px / 22.0) * 0.6 + vnoise(px / 7.0) * 0.4;
			float ledge = smoothstep(0.25, 0.6, fn.y);
			float moss = wet * (0.3 + 1.0 * rock_var(wpos).w) * clamp(ledge * 1.2 + (mn - 0.55) * 2.2, 0.0, 1.0);
			vec3 mc = mix(vec3(0.30, 0.48, 0.18), vec3(0.48, 0.62, 0.22), hash(floor(px / 2.0)));
			rock = mix(rock, mc * (0.8 + 0.3 * mn), step(0.5, moss + (hash(px) - 0.5) * 0.3));
		}
		// East-facing faces a touch darker, as in the painted build.
		rock *= (sn.x > 0.3 ? 0.88 : 1.0);
		col = mix(col, rock, steep);
		glass = step(7.5, s) * steep * rock_v2;
	}
	col *= ao * tint * (1.0 - depth_dark * clamp(-wpos.y / 1.3, 0.0, 1.0));
	ALBEDO = col;
	ROUGHNESS = mix(1.0, 0.18, glass);   // obsidian shines
	SPECULAR = 0.6 * glass;
}
