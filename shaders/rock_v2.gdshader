shader_type spatial;
render_mode cull_back;
// RockForms (terrain v2 ledges, crags, arches): the same jointed rock as the
// cliff faces, moss on top faces of wet rock.
uniform float strip = 0.0;
uniform float moss_amt = 1.0;
varying vec3 wpos;
varying vec3 wn;
global uniform float wetness;

float hash(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
float vnoise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
#include "res://shaders/rock_inc.gdshaderinc"

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 n = normalize(wn);
	vec3 a = rock_face(vec2(wpos.x, wpos.y), strip, 1.0, wpos);
	vec3 b = rock_face(vec2(wpos.z, wpos.y) + 13.0, strip, 1.0, wpos);
	vec3 t = rock_face(wpos.xz * 0.8 + 29.0, strip, 1.0, wpos);
	vec3 w = abs(n);
	w = pow(w, vec3(4.0));
	w /= (w.x + w.y + w.z);
	vec3 col = b * w.x + t * w.y + a * w.z;
	vec2 px = floor(wpos.xz * 16.0);
	float mn = vnoise(px / 22.0) * 0.6 + vnoise(px / 7.0) * 0.4;
	float moss = moss_amt * (0.3 + 1.0 * rock_var(wpos).w) * clamp(smoothstep(0.45, 0.8, n.y) * 1.3 + (mn - 0.6) * 1.5, 0.0, 1.0);
	vec3 mc = mix(vec3(0.30, 0.48, 0.18), vec3(0.48, 0.62, 0.22), hash(floor(px / 2.0)));
	col = mix(col, mc * (0.8 + 0.3 * mn), step(0.5, moss + (hash(px) - 0.5) * 0.3));
	ALBEDO = col * (1.0 - 0.25 * wetness);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
