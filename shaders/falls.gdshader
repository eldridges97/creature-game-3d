shader_type spatial;
render_mode cull_disabled, unshaded, blend_mix, depth_draw_never;
// Waterfalls in the reference's pixel style: a rounded light crest, a blue
// sheet with wavy light bands rolling down, lighter rim columns down the
// sides, white churn at the foot; a foam pool spreading where it lands.

global uniform float daylight;
const vec3 C_DARK = vec3(0.17, 0.38, 0.70);
const vec3 C_BASE = vec3(0.23, 0.49, 0.81);
const vec3 C_LIGHT = vec3(0.42, 0.72, 0.95);
const vec3 C_HI = vec3(0.70, 0.90, 1.0);
const vec3 C_FOAM = vec3(0.93, 0.98, 1.0);
float hash(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }

varying vec2 dims;
varying float pool;
void vertex() { dims = UV2; pool = COLOR.b; }

void fragment() {
	float wpx = max(floor(dims.x * 16.0), 4.0);
	vec2 px = floor(vec2(UV.x * dims.x, UV.y) * 16.0);
	float e = min(px.x, wpx - 1.0 - px.x);          // pixels from the nearer side
	vec3 col;
	float a = 0.95;
	if (pool > 0.5) {
		float len = dims.y * 16.0;
		float t = px.y / max(len, 1.0);             // 0 at the fall, 1 at the far end
		float side = smoothstep(0.0, 10.0, e);
		float dens = (1.0 - t) * side;
		float ring = mod(px.y - TIME * 10.0 + hash(vec2(floor(px.x / 4.0), 3.0)) * 6.0, 9.0);
		float speck = hash(px + floor(TIME * 5.0));
		if (speck < dens * dens * 0.9 || (ring < 1.0 && hash(px) < dens)) col = C_FOAM;
		else if (ring < 2.0 && hash(px + 7.0) < dens * 0.8) col = C_HI;
		else discard;
		a = 0.9;
	} else {
		float yy = px.y - floor(TIME * 22.0);         // rolls down
		float row = floor(yy / 14.0);
		float wave = floor(1.6 * sin(px.x * 0.31 + row * 2.1) + 0.5);
		float band = mod(yy + wave, 14.0);
		col = C_BASE;
		if (band < 1.0) col = C_HI;
		else if (band < 3.0) col = C_LIGHT;
		else if (band >= 8.0 && band < 9.0 && hash(vec2(floor(px.x / 5.0), row)) > 0.35) col = C_DARK;
		else if (band >= 5.0 && band < 6.0 && hash(vec2(px.x, row)) > 0.93) col = C_LIGHT;
		// Rim columns: lighter, a bright outline, bulging bands.
		if (e < 4.0) {
			col = (mod(yy + e, 12.0) < 2.0) ? C_HI : C_LIGHT;
			if (e < 1.0) col = vec3(0.55, 0.83, 0.98);
		}
		// Crest over the lip, rounded at the corners.
		float vt = px.y;
		if (vt < 7.0) {
			col = vt < 2.0 ? C_HI : (vt < 4.0 ? vec3(0.58, 0.85, 1.0) : C_LIGHT);
			if (e + vt < 2.5) discard;
		}
		// Churn at the foot.
		float fb = dims.y * 16.0 - px.y;
		if (fb < 12.0) {
			float f = hash(vec2(px.x, floor((px.y - TIME * 8.0) / 2.0)));
			if (f < 1.0 - fb / 12.0) col = C_FOAM;
			else if (f < 1.2 - fb / 12.0) col = C_HI;
		}
	}
	ALBEDO = col * daylight;
	ALPHA = a;
}
