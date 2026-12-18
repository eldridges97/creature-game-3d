shader_type spatial;
render_mode cull_back, specular_disabled;
// 3D rocks, boulders and cave props drawn like the sprites: a few flat
// colour bands from a fixed sun (the shape's own shading), a pattern in
// art-pixel squares (16 per 1.5 m), lit flatly by the scene so day,
// night, caves and shadows still apply.

uniform vec3 c_dark : source_color; uniform vec3 c_mid : source_color;
uniform vec3 c_light : source_color; uniform vec3 c_hi : source_color;
uniform vec3 accent : source_color;
uniform int pattern = 0;   // 0 grain, 1 cracks, 2 holes, 3 mottling, 4 strata, 5 moss/crust, 6 bark, 7 cut wood (by UV)
uniform vec3 m_dark : source_color = vec3(0.13, 0.22, 0.13);
uniform vec3 m_mid : source_color = vec3(0.22, 0.35, 0.18);
uniform vec3 m_light : source_color = vec3(0.34, 0.48, 0.24);
uniform float moss_cut = 0.6;
uniform bool crack_glow = false;   // cracks in the accent colour (magma, storm, haunted)
uniform bool gem = false;          // crystals: no grain, a glow of their own
uniform bool winter_snow = true;   // snow settles on top in winter
uniform bool moss_on = false;      // moss on top over any pattern (logs, stumps)
uniform bool bark_dash = false;    // birch: dark dashes across, not furrows
global uniform float season;
const vec3 SUN = vec3(-0.45, 0.8, 0.4);
varying vec3 wn; varying vec3 lp; varying vec3 ln; varying float vseason;

float h21(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
vec2 h22(vec2 p) { return fract(sin(vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)))) * 43758.5453); }
vec3 vor(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p);
	float d1 = 9.0; float d2 = 9.0; float id = 0.0;
	for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
		vec2 g = vec2(float(x), float(y));
		vec2 o = h22(i + g);
		float d = length(g + o - f);
		if (d < d1) { d2 = d1; d1 = d; id = h21(i + g); } else if (d < d2) { d2 = d; }
	}
	return vec3(d1, d2, id);
}

uniform float sway = 0.0;   // reeds and weed lean in the wind / current, tops only
uniform float tree_sway = 0.0;   // tree bark: same bend as the tree's leaves
void vertex() {
	if (tree_sway > 0.0) {
		vec3 tb = MODEL_MATRIX[3].xyz;
		float tt = TIME * 1.1 + tb.x * 0.37 + tb.z * 0.23;
		float th = max(VERTEX.y, 0.0);
		float k = tree_sway * 0.15 * th * th;
		VERTEX.x += k * sin(tt);
		VERTEX.z += k * 0.6 * sin(tt * 0.8 + 1.3);
	}
	if (sway > 0.0) {
		vec3 b = MODEL_MATRIX[3].xyz;
		VERTEX.x += sway * max(VERTEX.y, 0.0) * sin(TIME * 1.8 + b.x * 0.7 + b.z * 0.3);
		VERTEX.z += sway * 0.5 * max(VERTEX.y, 0.0) * sin(TIME * 1.3 + b.z * 0.9);
	}
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	lp = VERTEX * length(MODEL_MATRIX[0].xyz);   // pixel size stays the same at any scale
	ln = NORMAL;
	vec3 base = MODEL_MATRIX[3].xyz;
	vseason = mod(floor(season) + step(h21(floor(base.xz * 4.0)), fract(season)), 4.0);
}

void fragment() {
	float d = dot(wn, normalize(SUN));
	int band = d > 0.7 ? 3 : (d > 0.25 ? 2 : (d > -0.3 ? 1 : 0));
	vec3 a = abs(ln);
	vec2 uv = a.y > a.x && a.y > a.z ? lp.xz : (a.x > a.z ? lp.zy : lp.xy);
	vec2 px = floor(uv * 10.67) + 0.5;
	float n = h21(px);
	if (pattern == 1) {
		vec3 v = vor(px / 9.0);
		float e = v.y - v.x;
		float keep = h21(floor(px / 9.0) + floor(v.z * 7.0));
		if (e < 0.07 && keep > 0.35) band = -2;
		else if (e < 0.16 && keep > 0.35 && band < 3) band += 1;
	} else if (pattern == 2) {
		vec3 v = vor(px / 4.0);
		if (v.z > 0.5 && v.x < 0.28) band = -1;
		else if (v.z > 0.5 && v.x < 0.42) band = min(band + 1, 3);
	} else if (pattern == 4) {
		float s = floor(uv.y * 10.67 / 3.0 + sin(uv.x * 2.0 + uv.y) * 0.8);
		float k = fract(s * 0.37);
		if (k < 0.3) band = max(band - 1, 0); else if (k > 0.8 && band < 3) band += 1;
	}
	// Bark and cut wood follow the mesh's UV (around and along the trunk;
	// across the cut face, 0 at the pith, 1 at the bark, > 2 inside a hollow).
	vec2 pu = floor(UV * 10.67) + 0.5;
	if (pattern == 6) {
		if (bark_dash) {
			if (h21(vec2(floor(pu.x / 3.0), pu.y)) > 0.88 && mod(pu.y, 2.0) < 1.0) band = -2;
		} else {
			float col = floor(pu.x / 2.0);
			float seg = floor((pu.y + h21(vec2(col, 7.0)) * 20.0) / 5.0);
			float k = h21(vec2(col, seg));
			if (k > 0.62) band = max(band - 1, 0); else if (k < 0.12 && band < 3) band += 1;
		}
	}
	vec3 c = band == -2 ? (crack_glow ? accent : mix(c_dark, accent, 0.3) * 0.7) : band < 0 ? mix(c_dark, vec3(0.0), 0.35) :
		(band == 3 ? c_hi : (band == 2 ? c_light : (band == 1 ? c_mid : c_dark)));
	if (pattern == 3) {
		vec3 v = vor(px / 5.0);
		if (v.z > 0.5 && v.x < 0.5) c = mix(c_dark, accent, 0.25) * (band >= 2 ? 1.3 : 1.0);
		else if (v.z < 0.08 && v.x < 0.25) c = c_hi * 1.15;
	}
	if (pattern == 7) {
		float r = length(UV);
		if (r > 2.0) c = c_dark * 0.35;
		else if (r > 0.86) c = accent;
		else {
			float w = r * 4.5 + (h21(floor(pu / 2.0)) - 0.5) * 0.35;
			c = fract(w) < 0.22 ? c_mid : (r < 0.12 ? c_mid : (band >= 2 ? c_light : c_mid));
			if (n > 0.94) c = c_dark;
		}
	}
	float up = wn.y + (vor(px / 3.0).z - 0.5) * 0.5;
	if (pattern == 5 || moss_on) {
		if (up > moss_cut) c = band >= 3 ? m_light : (band >= 1 ? m_mid : m_dark);
		else if (up > moss_cut - 0.15 && vor(px / 3.0).x < 0.4) c = m_dark;
	}
	if (!gem) {
		if (band >= 0) { if (n > 0.93) c = mix(c, c_dark, 0.45); else if (n < 0.04) c = mix(c, c_hi, 0.4); }
		// Winter: snow settles on the tops.
		if (winter_snow && vseason > 2.5 && up > 0.62) c = band >= 2 ? vec3(0.96, 0.98, 1.0) : vec3(0.78, 0.85, 0.95);
	}
	ALBEDO = c * 0.8;   // the scene lights it brighter than the flat mock-ups
	if (gem) EMISSION = c * 0.45;
}

void light() {
	// Flat: the bands already shade the shape; the scene only sets how bright.
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * 0.42;
}
