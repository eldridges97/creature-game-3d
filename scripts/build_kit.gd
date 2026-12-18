class_name BuildKit
extends RefCounted
## Buildings, furniture and pedestals from simple parts in the game's own
## procedural materials (no old textures). Build into a scratch Node3D,
## then bake() merges it into one mesh per material. The mock-up script
## (tools/building_mock.gd) shows the same pieces.

const SH := """
shader_type spatial;
render_mode cull_back, specular_disabled;
global uniform float season;
uniform vec3 c0 : source_color; uniform vec3 c1 : source_color; uniform vec3 c2 : source_color; uniform vec3 c3 : source_color;
uniform vec3 acc : source_color = vec3(0.5, 0.2, 0.15);
uniform int pat = 0;   // 0 wood, 1 stone, 2 mud, 3 thatch, 4 shingle, 5 reed, 6 plain, 7 grass
uniform vec3 axis = vec3(0.0, 1.0, 0.0);
uniform float moss = 0.0;
uniform float snow = 0.0;
uniform float dirt = 1.0;
uniform float wear = 1.0;
varying float vt;
uniform vec3 sun = vec3(-0.45, 0.8, 0.4);
varying vec3 wn; varying vec3 lp; varying vec3 ln; varying vec3 wp;
void vertex() { wn = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz; lp = CUSTOM0.xyz; ln = CUSTOM1.xyz; wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; vt = CUSTOM0.w; }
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
vec3 lin(vec3 c) { return pow(c, vec3(2.2)); }
void fragment() {
	vec3 n = normalize(wn);
	float d = dot(n, normalize(sun));
	int band = d > 0.7 ? 3 : (d > 0.25 ? 2 : (d > -0.3 ? 1 : 0));
	vec3 a = abs(ln);
	vec2 uv = a.y > a.x && a.y > a.z ? lp.xz : (a.x > a.z ? lp.zy : lp.xy);
	float along = dot(lp, axis);
	vec3 pv = lp - axis * along;
	float across = pv.x + pv.y + pv.z;
	// axis 0: a roof mesh; rows run parallel to each face's eave.
	if (length(axis) < 0.5) {
		vec2 hn = length(ln.xz) > 0.05 ? normalize(ln.xz) : vec2(0.0, 1.0);
		along = dot(lp.xz, hn) / max(abs(ln.y), 0.3);
		across = dot(lp.xz, vec2(-hn.y, hn.x));
		uv = vec2(across, along);
	}
	vec2 px = floor(uv * 10.67) + 0.5;
	float g = h21(px);
	vec3 c = band == 3 ? c3 : (band == 2 ? c2 : (band == 1 ? c1 : c0));
	if (pat == 0) {
		// Grain: streaks running along the board, knots now and then.
		float id = floor(across * 10.67);
		float s = h21(vec2(id, floor(along * 10.67 / 4.0 + h21(vec2(id, 3.0)) * 4.0)));
		if (s > 0.82) c = band > 0 ? (band == 1 ? c0 : (band == 2 ? c1 : c2)) : c0 * 0.8;
		else if (s < 0.06 && band < 3) c = band == 2 ? c3 : (band == 1 ? c2 : c1);
		vec3 k = vor(vec2(across, along) * 10.67 / 7.0);
		if (k.z > 0.92 && k.x < 0.07) c = c0 * 0.75;
	} else if (pat == 1) {
		vec3 v = vor(px * vec2(0.17, 0.26));
		float e = v.y - v.x;
		if (e < 0.12) c = c0 * 0.7;
		else {
			int b = band + (v.z > 0.7 ? 1 : (v.z < 0.25 ? -1 : 0));
			b = clamp(b, 0, 3);
			c = b == 3 ? c3 : (b == 2 ? c2 : (b == 1 ? c1 : c0));
			if (e < 0.22 && band < 3) c = mix(c, c3, 0.35);
		}
	} else if (pat == 2) {
		// Plaster, flaked off in patches to show brick, and cracked.
		vec3 v = vor(px / 9.0);
		if (wear > 0.5 && v.z > 0.72 && v.x < 0.55) {
			float row = floor(px.y / 2.0);
			float col = floor((px.x + mod(row, 2.0) * 2.0) / 4.0);
			bool joint = mod(px.y, 2.0) < 1.0 || mod(px.x + mod(row, 2.0) * 2.0, 4.0) < 1.0;
			c = joint ? acc * 0.55 : acc * (0.85 + h21(vec2(row, col)) * 0.3) * (band >= 2 ? 1.15 : 0.85);
		} else if (wear > 0.5 && v.z > 0.72 && v.x < 0.65) c = c0;
		vec3 w = vor(px / 14.0);
		if (w.y - w.x < 0.05 && w.z > (wear > 0.5 ? 0.55 : 0.9)) c = c0 * 0.75;
		if (g > 0.9) c = mix(c, c0, 0.5);
	} else if (pat == 3) {
		// Thatch: straws down the slope in layered bundles.
		float id = floor(across * 10.67);
		float st = along * 10.67 + h21(vec2(id, 7.0)) * 9.0;
		float row = floor(st / (5.0 + h21(vec2(id, 4.0)) * 6.0));
		float s = h21(vec2(id, row));
		if (s > 0.7) c = band > 0 ? (band == 1 ? c0 : (band == 2 ? c1 : c2)) : c0;
		else if (s < 0.15 && band < 3) c = band == 2 ? c3 : (band == 1 ? c2 : c1);
		if (h21(vec2(id, row + 50.0)) > 0.94) c = c0 * 0.85;
	} else if (pat == 4) {
		// Shingles in rows, the odd one gone.
		float row = floor(along * 10.67 / 3.0);
		float col = floor((across * 10.67 + mod(row, 2.0) * 2.0) / 4.0);
		float id = h21(vec2(row, col));
		float r = fract(along * 10.67 / 3.0);
		int b = clamp(band + (id > 0.75 ? 1 : (id < 0.2 ? -1 : 0)), 0, 3);
		c = b == 3 ? c3 : (b == 2 ? c2 : (b == 1 ? c1 : c0));
		if (r > 0.72 || fract((across * 10.67 + mod(row, 2.0) * 2.0) / 4.0) < 0.2) c = c0 * 0.75;
		if (wear > 0.5 && id < 0.035) c = c0 * 0.45;
		else if (id > 0.95) c = mix(c, lin(vec3(0.2, 0.26, 0.14)), 0.6);
	} else if (pat == 5) {
		// Reed: stalks side by side, bound every so often.
		float id = floor(across * 10.67 / 1.5);
		float f = fract(across * 10.67 / 1.5);
		if (f < 0.3) c = c0;
		else if (h21(vec2(id, 9.0)) > 0.6 && band < 3) c = band == 2 ? c3 : (band == 1 ? c2 : c1);
		if (mod(floor(along * 10.67), 14.0) < 1.0) c = acc;
	} else if (pat == 8) {
		// Lap siding: boards by height, joints staggered.
		float row = floor(lp.y * 10.67 / 2.5);
		float f = fract(lp.y * 10.67 / 2.5);
		float seg = floor((lp.x + lp.z) * 10.67 / 22.0 + h21(vec2(row, 1.0)) * 3.0);
		float id = h21(vec2(row, seg));
		int b = clamp(band + (id > 0.8 ? 1 : (id < 0.2 ? -1 : 0)), 0, 3);
		c = b == 3 ? c3 : (b == 2 ? c2 : (b == 1 ? c1 : c0));
		if (f < 0.3) c = c0 * 0.8;
		if (wear > 0.5 && id < 0.04) c = c0 * 0.5;
	} else if (pat == 9) {
		// Woven cloth: over-under checks, a stripe now and then.
		bool odd = mod(px.x + px.y, 2.0) < 1.0;
		if (odd && band > 0) c = band == 1 ? c0 : (band == 2 ? c1 : c2);
		if (mod(floor(along * 10.67), 11.0) < 1.0) c = mix(c, acc, 0.7);
	} else if (pat == 10) {
		// Quilt: square patches in two cloths, dark seams.
		vec2 q = floor(uv * 10.67 / 5.0);
		float id = h21(q);
		if (id > 0.55) c = mix(c, acc * (band >= 2 ? 1.0 : 0.7), 0.85);
		vec2 f = fract(uv * 10.67 / 5.0);
		if (f.x < 0.2 || f.y < 0.2) c = c0 * 0.8;
	} else if (pat == 7) {
		vec3 v = vor(px / 2.5);
		int b = clamp(band + (v.z > 0.75 ? 1 : (v.z < 0.2 ? -1 : 0)), 0, 3);
		c = b == 3 ? c3 : (b == 2 ? c2 : (b == 1 ? c1 : c0));
	}
	// Weather: dirt splashed up from the ground, moss and snow on top faces.
	float lo = wp.y + (h21(floor(wp.xz * 10.67)) - 0.5) * 0.25;
	if (dirt > 0.0 && lo < 0.35) c = mix(c, lin(vec3(0.2, 0.15, 0.1)), 0.45 * dirt);
	vec3 mv = vor(px / 2.2 + floor(wp.xz * 0.3) * 7.0);
	float up = n.y + (mv.z - 0.5) * 0.5;
	if (moss > 0.0 && up > 0.45 && mv.z < moss * 0.9 && mv.x < 0.45) c = band >= 3 ? lin(vec3(0.22, 0.3, 0.12)) : (band >= 1 ? lin(vec3(0.15, 0.22, 0.09)) : lin(vec3(0.09, 0.14, 0.06)));
	if (snow > 0.0 && up > 1.0 - snow && (vor(px / 7.0).z > 0.25 || up > 0.9)) c = band >= 2 ? vec3(0.95, 0.97, 1.0) : lin(vec3(0.74, 0.8, 0.9));
	if (pat != 4 && g > 0.95) c = mix(c, c0, 0.4);
	if (season > 2.5 && up > 0.62 && pat != 6) c = band >= 2 ? lin(vec3(0.96, 0.98, 1.0)) : lin(vec3(0.78, 0.85, 0.95));
	ALBEDO = c * vt * 0.8;
}
void light() { DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * 0.42; }
"""
const OUT := """
shader_type spatial;
render_mode unshaded, cull_front;
uniform vec3 col : source_color;
void vertex() { VERTEX += NORMAL * 0.022; }
void fragment() { ALBEDO = col; }
"""

const P := {
	"oldwood": [Color(0.25, 0.22, 0.19), Color(0.4, 0.36, 0.3), Color(0.53, 0.48, 0.4), Color(0.64, 0.59, 0.49)],
	"freshwood": [Color(0.36, 0.24, 0.13), Color(0.55, 0.38, 0.21), Color(0.7, 0.52, 0.31), Color(0.8, 0.64, 0.42)],
	"wood": [Color(0.27, 0.16, 0.09), Color(0.43, 0.27, 0.15), Color(0.56, 0.38, 0.22), Color(0.67, 0.49, 0.31)],
	"darkwood": [Color(0.15, 0.1, 0.07), Color(0.25, 0.17, 0.11), Color(0.34, 0.24, 0.16), Color(0.42, 0.31, 0.21)],
	"bark": [Color(0.22, 0.15, 0.1), Color(0.35, 0.25, 0.16), Color(0.47, 0.35, 0.22), Color(0.57, 0.44, 0.3)],
	"thatch": [Color(0.4, 0.3, 0.13), Color(0.58, 0.46, 0.23), Color(0.72, 0.6, 0.33), Color(0.83, 0.73, 0.45)],
	"oldthatch": [Color(0.27, 0.23, 0.15), Color(0.41, 0.36, 0.24), Color(0.53, 0.47, 0.32), Color(0.63, 0.57, 0.41)],
	"mud": [Color(0.42, 0.28, 0.18), Color(0.6, 0.42, 0.28), Color(0.73, 0.55, 0.38), Color(0.82, 0.67, 0.5)],
	"adobe": [Color(0.5, 0.36, 0.24), Color(0.7, 0.54, 0.37), Color(0.82, 0.68, 0.5), Color(0.9, 0.8, 0.64)],
	"stone": [Color(0.3, 0.3, 0.29), Color(0.45, 0.44, 0.42), Color(0.58, 0.57, 0.54), Color(0.7, 0.69, 0.66)],
	"warmstone": [Color(0.34, 0.3, 0.25), Color(0.5, 0.45, 0.38), Color(0.63, 0.58, 0.49), Color(0.74, 0.69, 0.59)],
	"slate": [Color(0.16, 0.17, 0.21), Color(0.25, 0.27, 0.32), Color(0.35, 0.37, 0.43), Color(0.45, 0.47, 0.53)],
	"siding": [Color(0.2, 0.24, 0.22), Color(0.31, 0.36, 0.33), Color(0.41, 0.46, 0.42), Color(0.5, 0.55, 0.5)],
	"reed": [Color(0.42, 0.4, 0.2), Color(0.6, 0.58, 0.31), Color(0.72, 0.7, 0.41), Color(0.82, 0.8, 0.53)],
	"turf": [Color(0.16, 0.22, 0.1), Color(0.22, 0.3, 0.13), Color(0.29, 0.37, 0.16), Color(0.36, 0.44, 0.2)],
	"terracotta": [Color(0.42, 0.17, 0.1), Color(0.6, 0.27, 0.15), Color(0.74, 0.38, 0.22), Color(0.84, 0.5, 0.32)],
	"whitewash": [Color(0.55, 0.55, 0.5), Color(0.72, 0.72, 0.66), Color(0.84, 0.84, 0.78), Color(0.93, 0.93, 0.88)],
	"sandstone": [Color(0.52, 0.42, 0.26), Color(0.7, 0.58, 0.38), Color(0.82, 0.71, 0.5), Color(0.9, 0.82, 0.62)],
	"redstone": [Color(0.42, 0.22, 0.15), Color(0.6, 0.34, 0.23), Color(0.74, 0.46, 0.32), Color(0.84, 0.58, 0.42)],
	"bluestone": [Color(0.26, 0.3, 0.36), Color(0.4, 0.45, 0.52), Color(0.54, 0.6, 0.67), Color(0.68, 0.74, 0.8)],
	"palestone": [Color(0.46, 0.45, 0.42), Color(0.62, 0.61, 0.57), Color(0.76, 0.75, 0.7), Color(0.87, 0.86, 0.81)],
	"basalt": [Color(0.1, 0.1, 0.11), Color(0.17, 0.17, 0.19), Color(0.25, 0.25, 0.27), Color(0.33, 0.33, 0.35)],
	"junglestone": [Color(0.24, 0.27, 0.22), Color(0.36, 0.4, 0.33), Color(0.47, 0.51, 0.42), Color(0.57, 0.61, 0.5)],
	"sand": [Color(0.62, 0.52, 0.34), Color(0.76, 0.66, 0.46), Color(0.86, 0.77, 0.57), Color(0.92, 0.85, 0.67)],
	"ash": [Color(0.2, 0.19, 0.19), Color(0.3, 0.28, 0.28), Color(0.39, 0.37, 0.36), Color(0.47, 0.45, 0.44)],
	"swampmud": [Color(0.17, 0.17, 0.1), Color(0.25, 0.25, 0.14), Color(0.33, 0.33, 0.19), Color(0.4, 0.4, 0.24)],
	"straw": [Color(0.5, 0.42, 0.22), Color(0.68, 0.59, 0.34), Color(0.8, 0.72, 0.46), Color(0.88, 0.82, 0.58)],
	"clay": [Color(0.45, 0.22, 0.13), Color(0.62, 0.33, 0.2), Color(0.75, 0.45, 0.29), Color(0.85, 0.57, 0.4)],
	"fur": [Color(0.3, 0.24, 0.18), Color(0.46, 0.38, 0.28), Color(0.6, 0.51, 0.39), Color(0.72, 0.64, 0.51)],
	"cream": [Color(0.6, 0.56, 0.46), Color(0.76, 0.72, 0.62), Color(0.87, 0.84, 0.75), Color(0.95, 0.93, 0.86)],
	"red": [Color(0.4, 0.12, 0.1), Color(0.58, 0.2, 0.16), Color(0.72, 0.3, 0.23), Color(0.82, 0.42, 0.33)],
	"blue": [Color(0.14, 0.2, 0.35), Color(0.22, 0.3, 0.5), Color(0.32, 0.42, 0.63), Color(0.45, 0.55, 0.74)],
	"green": [Color(0.16, 0.3, 0.18), Color(0.24, 0.42, 0.26), Color(0.34, 0.54, 0.34), Color(0.46, 0.64, 0.42)],
	"gold": [Color(0.45, 0.32, 0.08), Color(0.64, 0.48, 0.14), Color(0.8, 0.64, 0.24), Color(0.92, 0.8, 0.42)],
	"metal": [Color(0.32, 0.36, 0.4), Color(0.5, 0.55, 0.6), Color(0.68, 0.73, 0.78), Color(0.88, 0.92, 0.95)],
	"leaf": [Color(0.12, 0.26, 0.12), Color(0.2, 0.38, 0.16), Color(0.3, 0.5, 0.2), Color(0.42, 0.62, 0.26)],
	"cavefloor": [Color(0.13, 0.12, 0.12), Color(0.19, 0.18, 0.17), Color(0.25, 0.24, 0.22), Color(0.3, 0.29, 0.27)],
	"crystalstone": [Color(0.2, 0.16, 0.26), Color(0.31, 0.25, 0.39), Color(0.42, 0.35, 0.51), Color(0.53, 0.46, 0.62)],
	"crystal": [Color(0.45, 0.25, 0.6), Color(0.62, 0.4, 0.8), Color(0.78, 0.6, 0.92), Color(0.93, 0.85, 1.0)],
	"glowcyan": [Color(0.3, 0.75, 0.85), Color(0.45, 0.88, 0.95), Color(0.65, 0.96, 1.0), Color(0.85, 1.0, 1.0)],
	"glowgold": [Color(0.8, 0.55, 0.15), Color(0.92, 0.7, 0.25), Color(1.0, 0.84, 0.42), Color(1.0, 0.94, 0.65)],
	"glowpink": [Color(0.8, 0.35, 0.65), Color(0.92, 0.5, 0.8), Color(1.0, 0.7, 0.9), Color(1.0, 0.88, 0.96)],
	"grass": [Color(0.18, 0.29, 0.13), Color(0.26, 0.4, 0.18), Color(0.34, 0.5, 0.22), Color(0.42, 0.58, 0.27)],
	"snow": [Color(0.6, 0.66, 0.78), Color(0.78, 0.83, 0.92), Color(0.9, 0.93, 0.98), Color(0.98, 0.99, 1.0)],
	"ice": [Color(0.45, 0.62, 0.75), Color(0.6, 0.77, 0.87), Color(0.74, 0.87, 0.95), Color(0.88, 0.95, 1.0)],
	"dark": [Color(0.05, 0.04, 0.04), Color(0.08, 0.07, 0.06), Color(0.11, 0.1, 0.09), Color(0.14, 0.13, 0.12)],
	"rope": [Color(0.35, 0.27, 0.15), Color(0.5, 0.4, 0.24), Color(0.62, 0.52, 0.33), Color(0.7, 0.61, 0.42)],
	"glass": [Color(0.12, 0.17, 0.2), Color(0.2, 0.27, 0.3), Color(0.32, 0.4, 0.43), Color(0.5, 0.6, 0.62)],
}
var fresh := false     # a newly built house: rough but not worn
var indoor := false    # furniture: no mud splash
var couch_col := "red"
var carpet_col := "red"
var chimney_base := true
var window_back := true
static var mats := {}
var rng := RandomNumberGenerator.new()
var decor: Node3D = null   # when set, small bits (no collision) go here

func mat(pal: String, pat := 0, axis := Vector3.UP, moss := 0.0, snow := 0.0, acc := Color(0.55, 0.25, 0.17)) -> ShaderMaterial:
	if fresh:
		pal = {"oldwood": "freshwood", "oldthatch": "thatch", "bark": "wood"}.get(pal, pal)
		moss = 0.0
	var key := "%s|%d|%s|%.2f|%.2f|%s|%s|%s" % [pal, pat, axis, moss, snow, acc, fresh, indoor]
	if mats.has(key): return mats[key]
	var m := ShaderMaterial.new(); m.shader = Shader.new(); m.shader.code = SH
	var p: Array = P[pal]
	m.set_shader_parameter("c0", p[0]); m.set_shader_parameter("c1", p[1]); m.set_shader_parameter("c2", p[2]); m.set_shader_parameter("c3", p[3])
	m.set_shader_parameter("pat", pat); m.set_shader_parameter("axis", axis)
	m.set_shader_parameter("moss", moss); m.set_shader_parameter("snow", snow); m.set_shader_parameter("acc", acc)
	if pal in ["dark", "glass"]: m.set_shader_parameter("dirt", 0.0)
	elif indoor: m.set_shader_parameter("dirt", 0.0)
	elif fresh: m.set_shader_parameter("dirt", 0.35)
	m.set_shader_parameter("wear", 0.0 if fresh else 1.0)
	var o := ShaderMaterial.new(); o.shader = Shader.new(); o.shader.code = OUT
	o.set_shader_parameter("col", p[0] * 0.45)
	m.next_pass = o
	mats[key] = m
	return m

func _mi(par: Node3D, mesh: Mesh, pos: Vector3, rot: Vector3, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh; mi.position = pos; mi.rotation_degrees = rot; mi.material_override = m
	par.add_child(mi)
	return mi

func box(par: Node3D, pos: Vector3, size: Vector3, m: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var b := BoxMesh.new(); b.size = size
	return _mi(par, b, pos, rot, m)

func cyl(par: Node3D, pos: Vector3, r: float, h: float, m: Material, rot := Vector3.ZERO, r2 := -1.0, seg := 7) -> MeshInstance3D:
	var c := CylinderMesh.new(); c.top_radius = r; c.bottom_radius = r if r2 < 0 else r2; c.height = h
	c.radial_segments = seg; c.rings = 1
	return _mi(par, c, pos, rot, m)

## A flat polygon (x, y) pushed out `depth` along z, flat-shaded.
func slab(par: Node3D, poly: PackedVector2Array, depth: float, pos: Vector3, rot: Vector3, m: Material) -> MeshInstance3D:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tris := Geometry2D.triangulate_polygon(poly)
	var hz := depth * 0.5
	for i in range(0, tris.size(), 3):
		for zz in [hz, -hz]:
			var idx := [tris[i], tris[i + 2], tris[i + 1]] if zz > 0 else [tris[i], tris[i + 1], tris[i + 2]]
			st.set_normal(Vector3(0, 0, signf(zz)))
			for k in idx: st.add_vertex(Vector3(poly[k].x, poly[k].y, zz))
	var cw := Geometry2D.is_polygon_clockwise(poly)
	for i in poly.size():
		var a := poly[i]; var b := poly[(i + 1) % poly.size()]
		var e := (b - a).normalized()
		var nn := Vector3(e.y, -e.x, 0) * (-1.0 if cw else 1.0)
		var q := [Vector3(a.x, a.y, hz), Vector3(b.x, b.y, hz), Vector3(b.x, b.y, -hz), Vector3(a.x, a.y, -hz)]
		var order := [0, 1, 2, 0, 2, 3] if not cw else [0, 2, 1, 0, 3, 2]
		st.set_normal(nn)
		for k in order: st.add_vertex(q[k])
	return _mi(par, st.commit(), pos, rot, m)

func lump(par: Node3D, pos: Vector3, s: float, m: Material) -> void:
	var sp := SphereMesh.new(); sp.radius = s; sp.height = s * 1.3; sp.radial_segments = 6; sp.rings = 3
	_mi(par, sp, pos, Vector3(rng.randf() * 20, rng.randf() * 360, 0), m)

func j(a: float) -> float: return rng.randf_range(-a, a)

# ---- walls -----------------------------------------------------------------

## Upright planks along a wall from x0 to x1 (local x), with holes
## [x0, x1, y0, y1]. Wall runs along +x, faces +z; placed by `par`.
func plank_wall(par: Node3D, x0: float, x1: float, top: float, holes: Array, pal: String, moss := 0.0) -> void:
	var x := x0
	while x < x1 - 0.05:
		var w := minf(rng.randf_range(0.2, 0.32), x1 - x)
		var cx := x + w * 0.5
		var h := top + j(0.04 if fresh else 0.12)
		var segs := [[0.0, h]]
		for ho in holes:
			if cx > ho[0] and cx < ho[1]:
				segs = []
				if ho[2] > 0.05: segs.append([0.0, ho[2]])
				if ho[3] < h - 0.05: segs.append([ho[3], h])
		if not fresh and rng.randf() < 0.06 and holes.is_empty() == false: segs = [[0.0, h * rng.randf_range(0.4, 0.7)]]
		var m := mat(pal if fresh or rng.randf() > 0.2 else ("bark" if pal == "oldwood" else "oldwood"), 0, Vector3.UP, moss)
		for sg in segs:
			box(par, Vector3(cx, (sg[0] + sg[1]) * 0.5, j(0.015)), Vector3(w - 0.025, sg[1] - sg[0], 0.07), m, Vector3(j(0.6 if fresh else 1.5), 0, j(0.7 if fresh else 1.8)))
		x += w

## Stacked round logs, ends sticking out past the corners.
func log_wall(par: Node3D, x0: float, x1: float, top: float, holes: Array, off: float, pal := "bark") -> void:
	var y := 0.14 + off
	var m := mat(pal, 0, Vector3.UP)
	while y < top:
		var spans := [[x0 - 0.25, x1 + 0.25]]
		for ho in holes:
			if y > ho[2] and y < ho[3]:
				var ns := []
				for s in spans:
					if ho[0] > s[0]: ns.append([s[0], ho[0]])
					if ho[1] < s[1]: ns.append([ho[1], s[1]])
				spans = ns
		for s in spans:
			var L: float = s[1] - s[0]
			cyl(par, Vector3((s[0] + s[1]) * 0.5, y, 0), 0.14 + j(0.015), L + j(0.05), m, Vector3(0, j(1), 90 + j(0.8)))
		y += 0.27

func stone_wall(par: Node3D, x0: float, x1: float, top: float, holes: Array, pal := "stone", moss := 0.3, broken := 0.0) -> void:
	var y := 0.0
	var row := 0
	while y < top:
		var hgt := rng.randf_range(0.22, 0.34)
		var x := x0 - (0.15 if row % 2 else 0.0)
		while x < x1:
			var w := rng.randf_range(0.3, 0.55)
			var cx := clampf(x + w * 0.5, x0, x1)
			var hole := false
			for ho in holes:
				if cx > ho[0] and cx < ho[1] and y + hgt * 0.5 > ho[2] and y + hgt * 0.5 < ho[3]: hole = true
			var lim := top - broken * (0.5 + 0.5 * sin(cx * 2.3 + 1.0)) * top
			if not hole and y < lim:
				var sb := box(par, Vector3(cx, y + hgt * 0.5, j(0.03)), Vector3(minf(w, x1 - x + 0.1) - 0.03, hgt - 0.03, 0.32 + j(0.04)), mat(pal, 6, Vector3.UP, moss), Vector3(j(2), j(3), j(2)))
				sb.set_meta("tint", rng.randf_range(0.82, 1.1))
			x += w
		y += hgt
		row += 1

func mud_wall(par: Node3D, x0: float, x1: float, top: float, door: Array, pal := "mud", acc := Color(0.55, 0.28, 0.18)) -> void:
	var poly := PackedVector2Array()
	poly.append(Vector2(x0, 0))
	if not door.is_empty():
		poly.append(Vector2(door[0], 0)); poly.append(Vector2(door[0] + 0.05, door[1])); poly.append(Vector2(door[2] - 0.05, door[1])); poly.append(Vector2(door[2], 0))
	poly.append(Vector2(x1, 0))
	var n := 8
	for i in range(n, -1, -1):
		var t := float(i) / n
		poly.append(Vector2(lerpf(x0, x1, t), top + j(0.07) + sin(t * 9.0) * 0.04))
	slab(par, poly, 0.3, Vector3.ZERO, Vector3.ZERO, mat(pal, 2, Vector3.UP, 0.0, 0.0, acc))

# ---- roofs -----------------------------------------------------------------

## Gable roof over w (x) by dp (z), ridge along x at `rise` above eaves y0.
## kind: planks, thatch, turf, shingle, bark
func gable(par: Node3D, w: float, dp: float, y0: float, rise: float, kind: String, over := 0.35, sag := 0.08, snow := 0.0, moss := 0.0) -> void:
	if fresh: sag *= 0.2
	var run := dp * 0.5 + over
	var ang := atan2(rise, dp * 0.5)
	var L := run / cos(ang) + 0.05
	for side in [1, -1]:
		var rows := 6 if kind == "thatch" else 1
		var x := -w * 0.5 - over
		var strip := 0.3 if kind in ["planks", "bark"] else (w + over * 2.0)
		while x < w * 0.5 + over - 0.05:
			var sw := minf(strip + j(0.05) if kind in ["planks", "bark"] else strip, w * 0.5 + over - x)
			var cx := x + sw * 0.5
			var s := sag * (1.0 - pow(cx / (w * 0.5 + over), 2.0))
			var th := 0.07 if kind in ["planks", "bark", "shingle"] else (0.3 if kind == "thatch" else 0.22)
			var pal: String = {"planks": "oldwood", "bark": "bark", "thatch": "thatch", "turf": "turf", "shingle": "slate"}[kind]
			if kind == "bark" and not fresh and rng.randf() < 0.3: pal = "oldwood"
			var pat: int = {"planks": 0, "bark": 0, "thatch": 3, "turf": 7, "shingle": 4}[kind]
			var m := mat(pal, pat, Vector3.BACK, moss, snow)
			# Slab centre: halfway down the slope from the ridge.
			var mid := Vector3(cx, y0 + rise - s - sin(ang) * (L * 0.5 - 0.05) + th * 0.5, side * cos(ang) * (L * 0.5 - 0.05))
			if kind == "thatch":
				# Courses laid from the eave up, each upper one over the last.
				var pv := Node3D.new(); pv.position = Vector3(0, y0 + rise - s + 0.05, 0); pv.rotation_degrees.x = rad_to_deg(ang) * side; par.add_child(pv)
				for i in 4:
					box(pv, Vector3(cx, th * 0.5 + (3 - i) * 0.08, side * L * (i + 0.5) / 4.0), Vector3(sw + j(0.05), th, L / 4.0 + 0.2), m, Vector3(j(1.5), 0, j(0.8)))
			else:
				box(par, mid, Vector3(sw - (0.02 if kind in ["planks", "bark"] else 0.0), th, L), m, Vector3(rad_to_deg(ang) * side + j(1.2), 0, j(1.0)))
			if kind == "turf":
				box(par, mid - Vector3(0, th + 0.02, 0), Vector3(sw, 0.06, L), mat("oldwood", 0, Vector3.BACK), Vector3(rad_to_deg(ang) * side, 0, 0))
			if kind == "thatch":
				var eave := Vector3(0, y0 + rise - s - sin(ang) * L + th * 0.3, side * cos(ang) * L)
				var fx := cx - sw * 0.5
				while fx < cx + sw * 0.5:
					box(par, eave + Vector3(fx + 0.12, j(0.04), 0), Vector3(0.26, 0.22 + j(0.08), 0.12), mat("oldthatch", 3, Vector3.UP), Vector3(rad_to_deg(ang) * side + j(8), j(6), j(5)))
					fx += 0.24
			x += sw
	# Ridge cap.
	if kind == "thatch":
		cyl(par, Vector3(0, y0 + rise + 0.12 - sag, 0), 0.2, w + over * 2.0 + 0.2, mat("oldthatch", 3, Vector3.UP), Vector3(0, 0, 90))
	elif kind == "shingle":
		box(par, Vector3(0, y0 + rise + 0.04 - sag * 0.5, 0), Vector3(w + over * 2.0, 0.1, 0.22), mat("darkwood"))
	else:
		cyl(par, Vector3(0, y0 + rise + 0.06 - sag * 0.5, 0), 0.08, w + over * 2.0 + 0.3, mat("bark"), Vector3(0, 0, 90))

## Gable end triangle in planks (shrinking rows) or logs, at local z = 0, facing z.
func gable_end(par: Node3D, dp: float, y0: float, rise: float, pal := "oldwood", logs := false) -> void:
	var y := y0
	var step := 0.27 if logs else 0.22
	while y < y0 + rise - 0.05:
		var t := (y + step * 0.5 - y0) / rise
		var w := dp * (1.0 - t)
		if logs: cyl(par, Vector3(0, y + 0.13, 0), 0.13, w + 0.1, mat("bark", 0, Vector3.UP), Vector3(0, 0, 90))
		else: box(par, Vector3(j(0.03), y + step * 0.5, 0), Vector3(w, step - 0.02, 0.06), mat(pal if rng.randf() > 0.25 else "bark", 0, Vector3.RIGHT), Vector3(0, 0, j(1.5)))
		y += step

func door(par: Node3D, pos: Vector3, w: float, h: float, open: float, pal := "wood") -> void:
	var d := Node3D.new(); d.position = pos; d.rotation_degrees.y = open; par.add_child(d)
	var n := 3
	for i in n:
		box(d, Vector3(w * (i + 0.5) / n, h * 0.5, 0), Vector3(w / n - 0.02, h + j(0.04), 0.05), mat(pal, 0, Vector3.UP))
	for y in [0.3, h - 0.3]:
		box(d, Vector3(w * 0.5, y, 0.05), Vector3(w * 0.95, 0.1, 0.04), mat("darkwood", 0, Vector3.RIGHT))
	box(d, Vector3(w * 0.5, h * 0.5, 0.05), Vector3(0.09, h * 0.85, 0.04), mat("darkwood", 0, Vector3.UP), Vector3(0, 0, rad_to_deg(atan2(w, h - 0.6))))

func base_dirt(par: Node3D, r: Vector2, pal := "mud") -> void:
	var c := cyl(par, Vector3(0, 0.005, 0), 1.0, 0.01, mat(pal, 7), Vector3.ZERO, -1.0, 12)
	c.scale = Vector3(r.x, 1, r.y)
	for i in 14:
		var a := rng.randf() * TAU
		var p := Vector3(cos(a) * r.x * rng.randf_range(0.85, 1.1), 0.0, sin(a) * r.y * rng.randf_range(0.85, 1.1))
		if rng.randf() < 0.5: lump(par, p, rng.randf_range(0.1, 0.22), mat("stone", 1, Vector3.UP, 0.4))
		else: cyl(par, p + Vector3(0, 0.15, 0), 0.0, 0.3, mat("grass", 7), Vector3(j(10), 0, j(10)), 0.09, 5)

## Corner posts and the inside dark box (seen through gaps and windows).
func frame(par: Node3D, w: float, dp: float, h: float, pal := "darkwood") -> void:
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			box(par, Vector3(sx * w * 0.5, h * 0.5 + 0.05, sz * dp * 0.5), Vector3(0.16, h + 0.1, 0.16), mat(pal), Vector3(j(1.5), j(10), j(1.5)))
	box(par, Vector3(0, h * 0.5, 0), Vector3(w - 0.25, h - 0.05, dp - 0.25), mat("dark", 6))

## A wall object placed along a side: f(node) builds along +x facing +z.
func side(par: Node3D, pos: Vector3, yaw: float) -> Node3D:
	var n := Node3D.new(); n.position = pos; n.rotation_degrees.y = yaw; par.add_child(n)
	return n

# ---- buildings -------------------------------------------------------------

## Player house, crude wood (the default style).
func b_wood(r: Node3D) -> void:
	var w := 4.0; var dp := 3.0; var h := 2.3
	base_dirt(r, Vector2(3.2, 2.6))
	frame(r, w, dp, h)
	plank_wall(side(r, Vector3(-w * 0.5, 0, dp * 0.5), 0), 0.0, w, h, [[2.2, 3.0, 0.0, 1.9], [0.6, 1.4, 1.05, 1.65]], "oldwood", 0.25)
	plank_wall(side(r, Vector3(w * 0.5, 0, -dp * 0.5), 180), 0.0, w, h, [], "oldwood", 0.25)
	plank_wall(side(r, Vector3(w * 0.5, 0, dp * 0.5), 90), 0.0, dp, h, [[1.1, 1.7, 1.05, 1.6]], "oldwood", 0.25)
	plank_wall(side(r, Vector3(-w * 0.5, 0, -dp * 0.5), -90), 0.0, dp, h, [], "oldwood", 0.25)
	door(r, Vector3(0.2, 0.02, dp * 0.5 + 0.05), 0.8, 1.85, -25)
	# Window: a stick frame with one shutter hanging askew.
	var f := side(r, Vector3(-w * 0.5, 0, dp * 0.5 + 0.06), 0)
	box(f, Vector3(1.0, 1.02, 0), Vector3(1.0, 0.07, 0.07), mat("bark", 0, Vector3.RIGHT))
	box(f, Vector3(0.35, 1.3, 0.04), Vector3(0.36, 0.62, 0.04), mat("wood", 0, Vector3.UP), Vector3(0, -40, 0 if fresh else 8))
	for zz in [-1, 1]: gable_end(side(r, Vector3(zz * w * 0.5, 0, 0), 90), dp, h, 1.3)
	gable(r, w, dp, h, 1.3, "bark", 0.35, 0.1, 0.0, 0.25)
	# A stone-and-stick chimney leaning on the back, a lean-to woodpile.
	for i in 6: box(r, Vector3(1.3 + j(0.03), 0.3 + i * 0.5, -dp * 0.5 - 0.3), Vector3(0.6 - i * 0.04, 0.48, 0.5 - i * 0.03), mat("stone", 1, Vector3.UP, 0.3), Vector3(0, j(5), j(2)))
	for i in 7: cyl(r, Vector3(-w * 0.5 - 0.35, 0.1 + (i % 3) * 0.17, -0.6 + (i / 3) * 0.17 + (i % 3) * 0.05), 0.08, 0.7, mat("bark"), Vector3(90, 0, 0))
	box(r, Vector3(-w * 0.5 - 0.3, 0.6, 0.6), Vector3(0.22, 1.3, 0.05), mat("oldwood"), Vector3(0, 90, 20))

## Savanna: mud walls with poles, a big shaggy thatch hip/cone roof.
func b_savanna(r: Node3D) -> void:
	var w := 4.0; var dp := 3.0; var h := 2.1
	base_dirt(r, Vector2(3.3, 2.8))
	box(r, Vector3(0, h * 0.5, 0), Vector3(w - 0.3, h - 0.05, dp - 0.3), mat("dark", 6))
	mud_wall(side(r, Vector3(-w * 0.5, 0, dp * 0.5 - 0.15), 0), 0, w, h, [1.6, 1.8, 2.4])
	mud_wall(side(r, Vector3(w * 0.5, 0, -dp * 0.5 + 0.15), 180), 0, w, h, [])
	mud_wall(side(r, Vector3(w * 0.5 - 0.15, 0, dp * 0.5), 90), 0, dp, h, [])
	mud_wall(side(r, Vector3(-w * 0.5 + 0.15, 0, -dp * 0.5), -90), 0, dp, h, [])
	# Small round windows (dark holes), sticks poking from the walls.
	for p in [Vector3(-1.0, 1.35, dp * 0.5 + 0.01), Vector3(w * 0.5 + 0.01, 1.35, 0.3)]:
		cyl(r, p, 0.2, 0.05, mat("dark", 6), Vector3(90, 0, 0) if p.z > 1 else Vector3(0, 0, 90), -1.0, 8)
	for i in 6:
		var a := rng.randf_range(-1.6, 1.6)
		box(r, Vector3(a, h - 0.25 + j(0.1), dp * 0.5 + 0.05), Vector3(0.05, 0.05, 0.4), mat("bark", 0, Vector3.BACK), Vector3(j(8), j(15), 0))
	# Thatch: three layered cones, ragged hem.
	var c := cyl(r, Vector3(0, h + 1.0, 0), 0.15, 2.1, mat("thatch", 3, Vector3.UP), Vector3.ZERO, 3.1, 14)
	c.scale = Vector3(1.0, 1.0, 0.82)
	var c2 := cyl(r, Vector3(0, h + 1.95, 0), 0.05, 0.6, mat("oldthatch", 3, Vector3.UP), Vector3(j(4), 0, j(4)), 0.75, 9)
	c2.scale = Vector3(1.0, 1.0, 0.85)
	cyl(r, Vector3(0, h + 2.0, 0), 0.02, 0.5, mat("bark"), Vector3(0, 0, 6), 0.06)
	for i in 18:
		var a := float(i) / 18 * TAU
		box(r, Vector3(cos(a) * 3.0, h - 0.05 + j(0.05), sin(a) * 2.5), Vector3(0.45, 0.25 + j(0.08), 0.08), mat("oldthatch", 3, Vector3.UP), Vector3(0, -rad_to_deg(a) + 90, 0))
	door(r, Vector3(-0.4, 0.02, dp * 0.5 + 0.02), 0.62, 1.55, 10, "bark")

## Tundra: log cabin with a turf roof.
func b_tundra(r: Node3D) -> void:
	var w := 4.0; var dp := 3.0; var h := 2.2
	base_dirt(r, Vector2(3.4, 2.7))
	box(r, Vector3(0, h * 0.5, 0), Vector3(w - 0.3, h - 0.05, dp - 0.3), mat("dark", 6))
	log_wall(side(r, Vector3(-w * 0.5, 0, dp * 0.5), 0), 0, w, h, [[2.3, 3.1, 0.0, 1.85], [0.6, 1.4, 1.0, 1.6]], 0.0)
	log_wall(side(r, Vector3(w * 0.5, 0, -dp * 0.5), 180), 0, w, h, [], 0.0)
	log_wall(side(r, Vector3(w * 0.5, 0, dp * 0.5), 90), 0, dp, h, [], 0.13)
	log_wall(side(r, Vector3(-w * 0.5, 0, -dp * 0.5), -90), 0, dp, h, [], 0.13)
	for zz in [-1, 1]: gable_end(side(r, Vector3(zz * (w * 0.5), 0, 0), 90), dp, h + 0.1, 1.1, "bark", true)
	gable(r, w + 0.4, dp, h + 0.1, 1.1, "turf", 0.4, 0.1)
	# Grass tufts and a few flowers on the turf.
	for i in 16:
		var x := rng.randf_range(-2.2, 2.2); var z := rng.randf_range(-1.6, 1.6)
		var y := h + 0.1 + 1.1 * (1.0 - absf(z) / 1.9) + 0.22
		cyl(r, Vector3(x, y + 0.04, z), 0.0, 0.14, mat("grass", 7), Vector3(j(20), 0, j(20)), 0.06, 4)
	door(r, Vector3(0.3, 0.02, dp * 0.5 + 0.16), 0.8, 1.8, -5, "darkwood")
	box(r, Vector3(-0.6 - 1.0 + 0.6, 1.3, dp * 0.5 + 0.16), Vector3(0.8, 0.6, 0.04), mat("glass", 6))
	for i in 5: box(r, Vector3(-w * 0.5 - 0.5, 0.17 + i * 0.32, 0.4 - i * 0.05), Vector3(0.6, 0.3, 1.4 - i * 0.2), mat("bark", 0, Vector3.BACK), Vector3(0, j(5), 0))

## Desert: adobe with a sloping pole-and-palm roof, vigas sticking out.
func b_desert(r: Node3D) -> void:
	var w := 4.0; var dp := 3.0; var hf := 2.6; var hb := 2.0
	base_dirt(r, Vector2(3.3, 2.6))
	box(r, Vector3(0, hb * 0.5, 0), Vector3(w - 0.3, hb - 0.05, dp - 0.3), mat("dark", 6))
	mud_wall(side(r, Vector3(-w * 0.5, 0, dp * 0.5 - 0.15), 0), 0, w, hf, [2.2, 1.8, 3.0], "adobe", Color(0.62, 0.36, 0.22))
	mud_wall(side(r, Vector3(w * 0.5, 0, -dp * 0.5 + 0.15), 180), 0, w, hb, [], "adobe", Color(0.62, 0.36, 0.22))
	for sx in [1, -1]:
		var poly := PackedVector2Array([Vector2(0, 0), Vector2(dp, 0), Vector2(dp, hb), Vector2(dp * 0.5, (hf + hb) * 0.5 + j(0.05)), Vector2(0, hf)])
		slab(r, poly, 0.3, Vector3(sx * (w * 0.5 - 0.15), 0, dp * 0.5), Vector3(0, 90, 0), mat("adobe", 2, Vector3.UP, 0, 0, Color(0.62, 0.36, 0.22)))
	# Shed roof: poles across, palm thatch over, ends poking out the front.
	var ang := rad_to_deg(atan2(hf - hb, dp))
	for i in 7:
		var x := -1.8 + i * 0.6
		cyl(r, Vector3(x, (hf + hb) * 0.5 + 0.05, 0.25), 0.07, dp + 1.0, mat("bark"), Vector3(90 - ang, 0, 0))
	box(r, Vector3(0, (hf + hb) * 0.5 + 0.2, 0), Vector3(w + 0.5, 0.18, dp + 0.5), mat("oldthatch", 3, Vector3.BACK), Vector3(-ang, 0, j(2)))
	for i in 9: box(r, Vector3(-2.2 + i * 0.55 + j(0.1), hf + 0.1, dp * 0.5 + 0.5), Vector3(0.12, 0.04, 0.5), mat("thatch", 3, Vector3.BACK), Vector3(30 + j(10), j(15), 0))
	# Cloth over the door, pots by the wall.
	box(r, Vector3(-w * 0.5 + 2.6, 1.0, dp * 0.5 + 0.02), Vector3(0.75, 1.65, 0.03), mat("rope", 6), Vector3(0, 0, 3))
	for p in [Vector3(-1.7, 0.25, dp * 0.5 + 0.45), Vector3(-1.25, 0.2, dp * 0.5 + 0.55)]:
		lump(r, p, 0.28, mat("adobe", 6, Vector3.UP, 0, 0, Color(0.62, 0.36, 0.22)))
	box(r, Vector3(-0.8, 1.6, dp * 0.5 + 0.02), Vector3(0.4, 0.4, 0.04), mat("dark", 6))

## Lake: reed walls on bound posts, steep thatch with crossed ridge poles.
func b_lake(r: Node3D) -> void:
	var w := 4.0; var dp := 3.0; var h := 2.0
	base_dirt(r, Vector2(3.2, 2.6))
	frame(r, w, dp, h, "bark")
	for s in [[Vector3(-w * 0.5, 0, dp * 0.5), 0, w], [Vector3(w * 0.5, 0, -dp * 0.5), 180, w], [Vector3(w * 0.5, 0, dp * 0.5), 90, dp], [Vector3(-w * 0.5, 0, -dp * 0.5), -90, dp]]:
		var n := side(r, s[0], s[1])
		var L: float = s[2]
		var front: bool = s[1] == 0
		for seg in ([[0.1, 1.5], [2.3, L - 0.1]] if front else [[0.1, L - 0.1]]):
			box(n, Vector3((seg[0] + seg[1]) * 0.5, h * 0.5 - 0.02, 0), Vector3(seg[1] - seg[0], h - 0.04 + j(0.05), 0.1), mat("reed", 5, Vector3.UP, 0, 0, Color(0.3, 0.22, 0.12)), Vector3(j(1), 0, j(1)))
		for y in [0.4, 1.5]: cyl(n, Vector3(L * 0.5, y, 0.07), 0.035, L, mat("bark"), Vector3(0, 0, 90))
	box(r, Vector3(-0.1, 1.0, dp * 0.5 + 0.03), Vector3(0.8, 1.7, 0.04), mat("reed", 5, Vector3.UP, 0, 0, Color(0.3, 0.22, 0.12)), Vector3(0, 0, 4))
	gable(r, w, dp, h, 1.9, "thatch", 0.45, 0.12)
	for zz in [-1, 1]:
		var n := side(r, Vector3(zz * w * 0.5, 0, 0), 90)
		var poly := PackedVector2Array([Vector2(-dp * 0.5, 0), Vector2(dp * 0.5, 0), Vector2(0, 1.9)])
		slab(n, poly, 0.08, Vector3(0, h, 0), Vector3.ZERO, mat("reed", 5, Vector3.UP, 0, 0, Color(0.3, 0.22, 0.12)))
		for s in [-1, 1]: cyl(r, Vector3(zz * (w * 0.5 + 0.45), h + 2.0, s * 0.2), 0.05, 1.2, mat("bark"), Vector3(s * 35, 0, 0))

## Stilt: plank hut on stilts with a ladder and a thatch roof.
func b_stilt(r: Node3D) -> void:
	var w := 3.6; var dp := 3.0; var h := 2.0; var lift := 1.3
	base_dirt(r, Vector2(2.8, 2.4))
	for sx in [-1, 0, 1]:
		for sz in [-1, 1]:
			cyl(r, Vector3(sx * (w * 0.5 - 0.1), lift * 0.5, sz * (dp * 0.5 - 0.1)), 0.09, lift + 0.2, mat("bark"), Vector3(j(3), 0, j(3)))
	cyl(r, Vector3(0, lift * 0.45, 0), 0.04, 3.5, mat("bark"), Vector3(0, 0, 70))
	var deck := Node3D.new(); deck.position.y = lift; r.add_child(deck)
	var x := -w * 0.5 - 0.5
	while x < w * 0.5:
		box(deck, Vector3(x + 0.15, 0, 0.3), Vector3(0.28, 0.07, dp + 0.6), mat("oldwood", 0, Vector3.BACK), Vector3(0, j(1.5), j(1)))
		x += 0.3
	box(deck, Vector3(0, h * 0.5, 0), Vector3(w - 0.25, h - 0.05, dp - 0.25), mat("dark", 6))
	plank_wall(side(deck, Vector3(-w * 0.5, 0, dp * 0.5), 0), 0, w, h, [[1.5, 2.3, 0.0, 1.8]], "wood", 0.2)
	plank_wall(side(deck, Vector3(w * 0.5, 0, -dp * 0.5), 180), 0, w, h, [], "wood", 0.2)
	plank_wall(side(deck, Vector3(w * 0.5, 0, dp * 0.5), 90), 0, dp, h, [[1.0, 1.8, 0.9, 1.5]], "wood", 0.2)
	plank_wall(side(deck, Vector3(-w * 0.5, 0, -dp * 0.5), -90), 0, dp, h, [], "wood", 0.2)
	for zz in [-1, 1]: gable_end(side(deck, Vector3(zz * w * 0.5, 0, 0), 90), dp, h, 1.5, "wood")
	gable(deck, w, dp, h, 1.5, "thatch", 0.4, 0.1)
	# Ladder down the front.
	var lad := side(r, Vector3(-0.1, 0, dp * 0.5 + 0.9), 0)
	for s in [-0.25, 0.25]: cyl(lad, Vector3(s, lift * 0.5, 0), 0.04, lift + 0.4, mat("bark"), Vector3(-20, 0, 0))
	for i in 4: cyl(lad, Vector3(0, 0.25 + i * 0.32, -0.1 - i * 0.12), 0.03, 0.6, mat("bark"), Vector3(0, 0, 90))

## Snow: rough fieldstone, steep plank roof under heavy snow, icicles.
func b_snow(r: Node3D) -> void:
	var w := 4.0; var dp := 3.0; var h := 2.0
	base_dirt(r, Vector2(3.2, 2.6))
	box(r, Vector3(0, h * 0.5, 0), Vector3(w - 0.4, h - 0.05, dp - 0.4), mat("dark", 6))
	stone_wall(side(r, Vector3(-w * 0.5, 0, dp * 0.5 - 0.15), 0), 0, w, h, [[2.3, 3.1, 0.0, 1.75], [0.6, 1.3, 0.95, 1.5]], "stone", 0.0)
	stone_wall(side(r, Vector3(w * 0.5, 0, -dp * 0.5 + 0.15), 180), 0, w, h, [], "stone", 0.0)
	stone_wall(side(r, Vector3(w * 0.5 - 0.15, 0, dp * 0.5), 90), 0, dp, h, [], "stone", 0.0)
	stone_wall(side(r, Vector3(-w * 0.5 + 0.15, 0, -dp * 0.5), -90), 0, dp, h, [], "stone", 0.0)
	for zz in [-1, 1]: gable_end(side(r, Vector3(zz * (w * 0.5 - 0.1), 0, 0), 90), dp, h, 1.8, "darkwood")
	gable(r, w, dp, h, 1.8, "planks", 0.4, 0.05)
	# Snow blanket over each slope, drooping lip, icicles under the eaves.
	var ang := atan2(1.8, dp * 0.5)
	var L := (dp * 0.5 + 0.4) / cos(ang)
	for s in [1, -1]:
		box(r, Vector3(0, h + 1.8 - sin(ang) * L * 0.5 + 0.17, s * cos(ang) * L * 0.5), Vector3(w + 0.9, 0.18, L + 0.05), mat("snow", 7), Vector3(rad_to_deg(ang) * s, 0, 0))
		box(r, Vector3(0, h - 0.33 + 0.12, s * (dp * 0.5 + 0.46)), Vector3(w + 0.9, 0.16, 0.12), mat("snow", 7))
		for i in 11:
			var ix := -2.3 + i * 0.46 + j(0.1)
			var l := rng.randf_range(0.15, 0.45)
			cyl(r, Vector3(ix, h - 0.25 - l * 0.5, s * (dp * 0.5 + 0.45)), 0.04, l, mat("ice", 6), Vector3.ZERO, 0.0, 5)
	door(r, Vector3(0.3, 0.02, dp * 0.5 + 0.05), 0.8, 1.7, -8, "darkwood")
	box(r, Vector3(-1.05, 1.22, dp * 0.5 + 0.02), Vector3(0.7, 0.55, 0.04), mat("glass", 6))
	for i in 8: lump(r, Vector3(rng.randf_range(-2.5, 2.5), 0.02, rng.randf_range(-2.2, 2.2) + 0.0), rng.randf_range(0.2, 0.45), mat("snow", 7))

## The mansion: two storeys of faded siding, steep cross gables, slate with
## gaps, boarded windows, a sagging porch, ivy.
func b_mansion(r: Node3D) -> void:
	var w := 8.0; var dp := 5.0; var h := 4.6
	base_dirt(r, Vector2(5.6, 4.0))
	frame(r, w, dp, h, "darkwood")
	# Stone footing.
	for s in [[Vector3(-w * 0.5, 0, dp * 0.5 - 0.1), 0, w], [Vector3(w * 0.5, 0, -dp * 0.5 + 0.1), 180, w], [Vector3(w * 0.5 - 0.1, 0, dp * 0.5), 90, dp], [Vector3(-w * 0.5 + 0.1, 0, -dp * 0.5), -90, dp]]:
		stone_wall(side(r, s[0], s[1]), 0, s[2], 0.5, [], "warmstone", 0.4)
		var n := side(r, s[0] + Vector3(0, 0.5, 0) + Vector3(0, 0, 0), s[1])
		var L: float = s[2]
		var y := 0.0
		var m := mat("siding", 0, Vector3.RIGHT, 0.2)
		while y < h - 0.5:
			var gap := 0.0
			box(n, Vector3(L * 0.5 + j(0.02), y + 0.11, 0.08 + y * 0.0), Vector3(L, 0.2, 0.05), m, Vector3(-6, 0, j(0.6)))
			y += 0.22
	# Windows: two rows, some boarded, some glass, shutters.
	for wx in [-2.8, -1.2, 1.6, 3.0]:
		for wy in [1.3, 3.4]:
			var p := Vector3(wx, wy, dp * 0.5 + 0.12)
			box(r, p, Vector3(0.8, 1.1, 0.04), mat("glass", 6))
			box(r, p + Vector3(0, 0.62, 0.03), Vector3(1.0, 0.12, 0.08), mat("darkwood"))
			if rng.randf() < 0.5:
				for k in 3: box(r, p + Vector3(0, -0.3 + k * 0.3, 0.06), Vector3(1.0, 0.16, 0.04), mat("oldwood", 0, Vector3.RIGHT), Vector3(0, 0, j(12)))
			else:
				box(r, p + Vector3(0, 0, 0.04), Vector3(0.05, 1.1, 0.03), mat("darkwood"))
				box(r, p + Vector3(-0.55, 0, 0.05), Vector3(0.3, 1.1, 0.04), mat("siding", 0, Vector3.UP), Vector3(0, 0, j(6)))
	# Main roof and a front cross gable over the door.
	for zz in [-1, 1]: gable_end(side(r, Vector3(zz * w * 0.5, 0, 0), 90), dp, h, 2.6, "siding")
	gable(r, w, dp, h, 2.6, "shingle", 0.4, 0.12, 0.0, 0.2)
	var cg := Node3D.new(); cg.position = Vector3(0.2, 0, dp * 0.5 - 0.3); cg.rotation_degrees.y = 90; r.add_child(cg)
	gable_end(side(cg, Vector3(1.2, 0, 0), 90), 2.4, h, 1.6, "siding")
	gable(cg, 2.4, 2.4, h, 1.6, "shingle", 0.3, 0.06)
	# Porch: posts, sagging roof, broken rail.
	for px in [-1.2, 0.2, 1.6]:
		cyl(r, Vector3(px, 1.2, dp * 0.5 + 1.2), 0.08, 2.4, mat("oldwood"), Vector3(j(2), 0, j(3)), -1.0, 6)
	box(r, Vector3(0.2, 2.45, dp * 0.5 + 0.8), Vector3(3.4, 0.08, 1.4), mat("slate", 4, Vector3.BACK), Vector3(-14, 0, 3))
	box(r, Vector3(0.2, 0.12, dp * 0.5 + 0.7), Vector3(3.4, 0.12, 1.4), mat("oldwood", 0, Vector3.RIGHT))
	box(r, Vector3(-0.9, 0.85, dp * 0.5 + 1.25), Vector3(1.2, 0.06, 0.06), mat("oldwood", 0, Vector3.RIGHT), Vector3(0, 0, 9))
	door(r, Vector3(-0.3, 0.18, dp * 0.5 + 0.14), 1.0, 2.1, -15, "darkwood")
	# Chimney and ivy.
	for i in 9: box(r, Vector3(-2.8, 3.5 + i * 0.45, -0.8), Vector3(0.7, 0.44, 0.7), mat("warmstone", 1, Vector3.UP, 0.3), Vector3(0, j(3), j(1.5)))
	for i in 40:
		var x := rng.randf_range(2.6, 4.0) if i % 2 else rng.randf_range(-4.0, -3.0)
		lump(r, Vector3(x, rng.randf_range(0.3, 3.6) * (1.0 - absf(x) / 8.0 + 0.4), dp * 0.5 + 0.18), rng.randf_range(0.12, 0.25), mat("grass", 7))

## Ruin: a roofless stone house, broken walls, fallen beams, grass inside.
func b_ruin(r: Node3D) -> void:
	var w := 4.6; var dp := 3.6; var h := 2.6
	base_dirt(r, Vector2(3.4, 2.8))
	stone_wall(side(r, Vector3(-w * 0.5, 0, dp * 0.5 - 0.15), 0), 0, w, h, [[1.8, 2.7, 0.0, 1.9]], "warmstone", 0.5, 0.55)
	stone_wall(side(r, Vector3(w * 0.5, 0, -dp * 0.5 + 0.15), 180), 0, w, h, [[1.4, 2.0, 1.1, 1.7]], "warmstone", 0.5, 0.25)
	stone_wall(side(r, Vector3(w * 0.5 - 0.15, 0, dp * 0.5), 90), 0, dp, h + 0.8, [], "warmstone", 0.5, 0.6)
	stone_wall(side(r, Vector3(-w * 0.5 + 0.15, 0, -dp * 0.5), -90), 0, dp, h * 0.6, [], "warmstone", 0.5, 0.5)
	for b in [[Vector3(0.3, 1.0, 0.0), Vector3(0, 30, 24)], [Vector3(-0.6, 0.3, 0.6), Vector3(0, -20, 6)], [Vector3(1.2, 1.5, -1.0), Vector3(0, 80, 35)]]:
		cyl(r, b[0], 0.1, 3.0, mat("darkwood", 0, Vector3.UP, 0.3), b[1] + Vector3(0, 0, 90), -1.0, 6)
	for i in 14: lump(r, Vector3(rng.randf_range(-2.8, 2.8), 0.05, rng.randf_range(-2.4, 2.4)), rng.randf_range(0.12, 0.3), mat("warmstone", 1, Vector3.UP, 0.5))
	for i in 20: cyl(r, Vector3(rng.randf_range(-2.0, 2.0), 0.15, rng.randf_range(-1.5, 1.5)), 0.0, 0.32, mat("grass", 7), Vector3(j(12), 0, j(12)), 0.1, 5)


# ---- world structures: manors and ruins -------------------------------------

## Clockwise-front triangle with a flat normal facing `out`.
func tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, out: Vector3) -> void:
	if (b - a).cross(c - a).dot(out) > 0.0:
		var t := b; b = c; c = t
	st.set_normal(-(b - a).cross(c - a).normalized())
	st.add_vertex(a); st.add_vertex(b); st.add_vertex(c)

## Roof over w (x) by d (z): ridge along x. Hip slopes the ends too.
func roof_mesh(w: float, d: float, rise: float, hip: bool, o: float) -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sl := rise / (d * 0.5)
	var ey := -o * sl
	var hx := w * 0.5 + o; var hz := d * 0.5 + o
	var rx := maxf(w * 0.5 - d * 0.5, 0.0) if hip else hx
	for th in [0.0, 0.12]:
		var e := [Vector3(-hx, ey - th, hz), Vector3(hx, ey - th, hz), Vector3(hx, ey - th, -hz), Vector3(-hx, ey - th, -hz)]
		var r0 := Vector3(-rx, rise - th, 0); var r1 := Vector3(rx, rise - th, 0)
		var sg := 1.0 if th == 0.0 else -1.0
		tri(st, e[0], e[1], r1, Vector3(0, 1, 1) * sg); tri(st, e[0], r1, r0, Vector3(0, 1, 1) * sg)
		tri(st, e[2], e[3], r0, Vector3(0, 1, -1) * sg); tri(st, e[2], r0, r1, Vector3(0, 1, -1) * sg)
		if hip:
			tri(st, e[1], e[2], r1, Vector3(1, 1, 0) * sg)
			tri(st, e[3], e[0], r0, Vector3(-1, 1, 0) * sg)
	return st.commit()

const STY := {
	"temperate": {"wall": ["siding", 8], "roof": ["slate", 4], "hip": false, "pitch": 0.75, "foot": "warmstone", "trim": "darkwood", "moss": 0.25, "ground": "grass", "base": "mud"},
	"snow": {"wall": ["stone", 1], "roof": ["slate", 4], "hip": false, "pitch": 0.95, "foot": "stone", "trim": "darkwood", "moss": 0.0, "snow": 0.4, "ground": "snow", "base": "snow"},
	"desert": {"wall": ["adobe", 2], "roof": ["terracotta", 4], "hip": true, "pitch": 0.3, "foot": "sandstone", "trim": "wood", "moss": 0.0, "ground": "sand", "base": "sand"},
	"tropical": {"wall": ["whitewash", 8], "roof": ["thatch", 3], "hip": true, "pitch": 0.6, "foot": "warmstone", "trim": "wood", "moss": 0.1, "ground": "grass", "base": "sand", "veranda": true},
	"swamp": {"wall": ["darkwood", 8], "roof": ["slate", 4], "hip": false, "pitch": 0.8, "foot": "junglestone", "trim": "bark", "moss": 0.6, "ground": "swampmud", "base": "swampmud", "stilts": true, "lean": true},
}

## One wing: walls, storey bands, windows, roof. Ridge along the longer side.
func wing(par: Node3D, at: Vector3, w: float, d: float, floors: int, sty: Dictionary, tower := false) -> void:
	var n := Node3D.new(); n.position = at; par.add_child(n)
	var sh := 2.7
	var h := floors * sh
	var lift := 1.0 if sty.get("stilts", false) else 0.0
	var wm := mat(sty.wall[0], sty.wall[1], Vector3.UP, sty.moss * 0.5, 0.0, Color(0.55, 0.3, 0.2))
	if lift > 0.0:
		for x in range(int(w / 2.0) + 1):
			for z in [-1, 1]:
				cyl(n, Vector3(-w * 0.5 + x * w / int(w / 2.0), lift * 0.5, z * d * 0.45), 0.14, lift + 0.3, mat("bark", 0, Vector3.UP, 0.4))
	else:
		box(n, Vector3(0, 0.25, 0), Vector3(w + 0.2, 0.5, d + 0.2), mat(sty.foot, 1, Vector3.UP, sty.moss))
	box(n, Vector3(0, lift + h * 0.5 + (0.25 if lift == 0.0 else 0.0), 0), Vector3(w, h, d), wm)
	var y0 := lift + (0.5 if lift == 0.0 else 0.0)
	for f in range(1, floors + 1):
		box(n, Vector3(0, y0 + f * sh - 0.05, 0), Vector3(w + 0.12, 0.14, d + 0.12), mat(sty.trim))
	# Windows on all four sides, each floor.
	for face in [[Vector3(0, 0, d * 0.5), 0.0, w], [Vector3(0, 0, -d * 0.5), 180.0, w], [Vector3(w * 0.5, 0, 0), 90.0, d], [Vector3(-w * 0.5, 0, 0), -90.0, d]]:
		var fn := Node3D.new(); fn.position = face[0]; fn.rotation_degrees.y = face[1]; n.add_child(fn)
		var L: float = face[2]
		var cnt := maxi(int(L / 2.0), 1)
		for f in floors:
			for i in cnt:
				var x := -L * 0.5 + (i + 0.5) * L / cnt
				var y := y0 + f * sh + 1.45
				if f == 0 and face[1] == 0.0 and absf(x) < 0.9 and not tower: continue
				if sty.wall[0] == "adobe":
					box(fn, Vector3(x, y, 0.0), Vector3(0.75, 1.3, 0.1), mat("dark", 6))
					box(fn, Vector3(x, y + 0.72, 0.06), Vector3(1.0, 0.14, 0.12), mat("wood", 0, Vector3.RIGHT))
					continue
				box(fn, Vector3(x, y, 0.02), Vector3(0.8, 1.2, 0.06), mat("glass", 6))
				box(fn, Vector3(x, y + 0.66, 0.06), Vector3(1.0, 0.12, 0.1), mat(sty.trim))
				box(fn, Vector3(x, y - 0.64, 0.07), Vector3(0.95, 0.08, 0.14), mat(sty.trim))
				if sty.moss > 0.2 and rng.randf() < 0.3:
					for k in 3: box(fn, Vector3(x, y - 0.35 + k * 0.33, 0.1), Vector3(1.0, 0.15, 0.04), mat("oldwood", 0, Vector3.RIGHT), Vector3(0, 0, j(14)))
				elif sty.wall[0] != "stone" or rng.randf() < 0.5:
					box(fn, Vector3(x - 0.58, y, 0.06), Vector3(0.32, 1.2, 0.05), mat(sty.trim, 0, Vector3.UP), Vector3(0, 0, j(4) if sty.moss > 0.2 else 0.0))
					box(fn, Vector3(x + 0.58, y, 0.06), Vector3(0.32, 1.2, 0.05), mat(sty.trim, 0, Vector3.UP))
	# Roof.
	var top := y0 + h
	var rw := w; var rd := d; var yaw := 0.0
	if d > w and not tower:
		rw = d; rd = w; yaw = 90.0
	var pitch: float = sty.pitch * (1.6 if tower else 1.0)
	var rise := rd * 0.5 * pitch
	var rm := mat(sty.roof[0], sty.roof[1], Vector3.ZERO, sty.moss, sty.get("snow", 0.0))
	var hip: bool = sty.hip or tower
	_mi(n, roof_mesh(rw, rd, rise, hip, 0.5), Vector3(0, top, 0), Vector3(0, yaw, 0), rm)
	if not hip:
		for sx in [-1, 1]:
			var g := Node3D.new(); g.position = Vector3(0, top, 0); g.rotation_degrees.y = yaw; n.add_child(g)
			slab(g, PackedVector2Array([Vector2(-rd * 0.5, 0), Vector2(rd * 0.5, 0), Vector2(0, rise)]), 0.2, Vector3(sx * (rw * 0.5 - 0.1), 0, 0), Vector3(0, 90, 0), wm)
	if sty.has("snow"):
		for s2 in [-1, 1]:
			for i in int(rw / 0.5):
				var l := rng.randf_range(0.15, 0.5)
				var p := Vector3(-rw * 0.5 + 0.25 + i * 0.5, top - 0.5 * rise / (rd * 0.5) - l * 0.5 - 0.1, s2 * (rd * 0.5 + 0.48))
				cyl(n, p.rotated(Vector3.UP, deg_to_rad(yaw)), 0.04, l, mat("ice", 6), Vector3.ZERO, 0.0, 5)

## A manor: style by biome, size and layout picked per seed.
func manor(r: Node3D, style: String, size: int, layout: String) -> float:
	var sty: Dictionary = STY[style]
	var W: float = [9.0, 12.0, 15.0][size]
	var D: float = [6.0, 7.0, 8.0][size]
	var F: int = [2, 2, 3][size]
	base_dirt(r, Vector2(W * 0.75 + 3.0, D + 4.0), sty.base)
	var body := Node3D.new(); r.add_child(body)
	if sty.get("lean", false): body.rotation_degrees = Vector3(1.5, 0, -2.0)
	wing(body, Vector3.ZERO, W, D, F, sty)
	match layout:
		"L":
			wing(body, Vector3(W * 0.5 - 2.5, 0, D * 0.5 + 2.0), 5.0, 6.0, F, sty)
		"T":
			wing(body, Vector3(0, 0, -D * 0.5 - 2.5), 5.0, 6.0, maxi(F - 1, 1), sty)
		"U":
			for sx in [-1, 1]: wing(body, Vector3(sx * (W * 0.5 - 2.2), 0, D * 0.5 + 2.2), 4.4, 5.5, maxi(F - 1, 1), sty)
		"tower":
			wing(body, Vector3(-W * 0.5 - 1.0, 0, D * 0.5 - 1.2), 3.4, 3.4, F + 1, sty, true)
		"wings":
			for sx in [-1, 1]: wing(body, Vector3(sx * (W * 0.5 + 2.4), 0, 0.5), 4.8, D - 1.5, maxi(F - 1, 1), sty)
	# Front door and steps; veranda or porch.
	var lift := 1.0 if sty.get("stilts", false) else 0.5
	door(body, Vector3(-0.55, lift, D * 0.5 + 0.06), 1.1, 2.2, -12, "darkwood")
	for i in 3: box(body, Vector3(0, lift - 0.17 - i * 0.17 + 0.08, D * 0.5 + 0.3 + i * 0.3), Vector3(2.2, 0.17, 0.3), mat(sty.foot, 1, Vector3.UP, sty.moss))
	if sty.get("veranda", false) or sty.get("stilts", false):
		var vw := W
		box(body, Vector3(0, lift + 0.05, D * 0.5 + 1.2), Vector3(vw, 0.12, 2.4), mat("oldwood", 0, Vector3.RIGHT, sty.moss))
		for i in int(vw / 2.0) + 1:
			var px := -vw * 0.5 + i * vw / int(vw / 2.0)
			cyl(body, Vector3(px, lift + 1.35, D * 0.5 + 2.3), 0.08, 2.6, mat(sty.trim), Vector3(j(1.5), 0, j(1.5)), -1.0, 6)
			if sty.get("stilts", false): cyl(body, Vector3(px, lift * 0.5, D * 0.5 + 2.3), 0.12, lift + 0.2, mat("bark", 0, Vector3.UP, 0.4))
		box(body, Vector3(0, lift + 2.75, D * 0.5 + 1.3), Vector3(vw + 0.4, 0.1, 2.8), mat(sty.roof[0], sty.roof[1], Vector3.UP, sty.moss), Vector3(-12, 0, 0))
		box(body, Vector3(0, lift + 0.95, D * 0.5 + 2.35), Vector3(vw, 0.07, 0.07), mat(sty.trim))
	elif style == "temperate":
		for px in [-1.4, 1.4]: cyl(body, Vector3(px, 1.6, D * 0.5 + 1.4), 0.09, 2.3, mat(sty.trim), Vector3.ZERO, -1.0, 6)
		box(body, Vector3(0, 2.85, D * 0.5 + 0.9), Vector3(3.4, 0.1, 1.6), mat(sty.roof[0], sty.roof[1], Vector3.UP, sty.moss), Vector3(-14, 0, 0))
	# Chimneys (not in the desert), ivy, vines, snow drifts, pots.
	if style != "desert" and style != "tropical":
		var ch := 1 + size
		for i in ch:
			var cx := -W * 0.35 + i * W * 0.7 / maxi(ch - 1, 1)
			var ctop: float = 0.5 + F * 2.7 + D * 0.25 * sty.pitch + 1.0
			box(body, Vector3(cx, ctop * 0.5 + 0.5, -D * 0.25), Vector3(0.7, ctop, 0.7), mat(sty.foot, 1, Vector3.UP, sty.moss))
	if sty.moss > 0.2:
		for i in 50:
			var x := rng.randf_range(-W * 0.5, W * 0.5)
			lump(body, Vector3(x, rng.randf_range(0.3, F * 2.4) * rng.randf(), D * 0.5 + 0.12), rng.randf_range(0.12, 0.28), mat("grass", 7))
	if style == "desert":
		for i in 4: lump(r, Vector3(rng.randf_range(-W * 0.5, W * 0.5), 0.25, D * 0.5 + rng.randf_range(0.8, 1.6)), 0.3, mat("terracotta", 6))
	if style == "snow":
		for i in 10: cyl(r, Vector3(rng.randf_range(-W * 0.6, W * 0.6), 0.1, rng.randf_range(-D, D)), 0.15, 0.22, mat("snow", 7), Vector3.ZERO, rng.randf_range(0.4, 0.8), 8)
	return maxf(W, D) / 7.0 + (0.35 if layout in ["L", "U", "wings", "tower"] else 0.0)

const RUIN := {
	"temperate": {"stone": "warmstone", "moss": 0.5, "ground": "grass", "base": "mud"},
	"desert": {"stone": "sandstone", "moss": 0.0, "ground": "sand", "base": "sand", "cols": true, "steps": true},
	"snow": {"stone": "stone", "moss": 0.0, "snow": 0.5, "ground": "snow", "base": "snow"},
	"jungle": {"stone": "junglestone", "moss": 0.9, "ground": "grass", "base": "swampmud", "steps": true, "vines": true},
	"volcanic": {"stone": "basalt", "moss": 0.0, "ground": "ash", "base": "ash", "cols": true},
}

## Stone choices per biome (one picked per ruin).
const RUIN_STONES := {"temperate": ["warmstone", "stone", "palestone"], "desert": ["sandstone", "redstone", "sandstone"],
	"snow": ["stone", "bluestone", "palestone"], "jungle": ["junglestone", "warmstone", "junglestone"], "volcanic": ["basalt", "ash", "redstone"]}

## A ruin: a few rooms of broken wall, maybe columns and a stepped base.
func ruin(r: Node3D, biome: String, rooms: int, stone := "") -> float:
	var sty: Dictionary = RUIN[biome].duplicate()
	if stone != "": sty.stone = stone
	var st: String = sty.stone
	var span := 4.0 + rooms * 3.0
	base_dirt(decor if decor != null else r, Vector2(span * 0.6 + 1.0, span * 0.45 + 1.0), sty.base)
	var lift := 0.0
	if sty.get("steps", false):
		for i in 3:
			var sz := Vector3(span + 2.0 - i * 0.8, 0.3, span * 0.8 + 1.6 - i * 0.8)
			box(r, Vector3(0, 0.15 + i * 0.3, 0), sz, mat(st, 1, Vector3.UP, sty.moss * 0.6))
		lift = 0.9
	var x := -span * 0.5
	for i in rooms:
		var rw := rng.randf_range(3.2, 4.4); var rd := rng.randf_range(3.2, 4.6)
		var c := Vector3(x + rw * 0.5, lift, rng.randf_range(-0.6, 0.6))
		var h := rng.randf_range(2.2, 3.4)
		var brk := rng.randf_range(0.3, 0.65)
		var walls := [[Vector3(-rw * 0.5, 0, rd * 0.5 - 0.15), 0.0, rw, [[rw * 0.5 - 0.5, rw * 0.5 + 0.5, 0.0, 2.0]]], [Vector3(rw * 0.5, 0, -rd * 0.5 + 0.15), 180.0, rw, []],
			[Vector3(rw * 0.5 - 0.15, 0, rd * 0.5), 90.0, rd, [[rd * 0.5 - 0.5, rd * 0.5 + 0.5, 0.0, 2.0]] if i < rooms - 1 else []], [Vector3(-rw * 0.5 + 0.15, 0, -rd * 0.5), -90.0, rd, []]]
		for wd in walls:
			if rng.randf() < 0.15: continue
			var n := side(r, c + wd[0], wd[1])
			stone_wall(n, 0, wd[2], h, wd[3], st, sty.moss, brk)
		# A doorway arch on the front.
		for sx in [-1, 1]: box(r, c + Vector3(sx * 0.65, 1.15, rd * 0.5), Vector3(0.4, 2.3, 0.45), mat(st, 1, Vector3.UP, sty.moss))
		if rng.randf() < 0.7: box(r, c + Vector3(0, 2.45, rd * 0.5), Vector3(1.8, 0.35, 0.5), mat(st, 1, Vector3.UP, sty.moss), Vector3(0, 0, j(4)))
		x += rw - 0.3
	if sty.get("cols", false):
		for i in 6:
			var px := -span * 0.5 + i * span / 5.0
			var tall := rng.randf_range(0.6, 3.2)
			if rng.randf() < 0.25:
				cyl(r, Vector3(px, lift + 0.28, span * 0.4 + 1.2), 0.28, 2.6, mat(st, 1, Vector3.UP, sty.moss), Vector3(90, rng.randf() * 180, 0), -1.0, 8)
			else:
				cyl(r, Vector3(px, lift + tall * 0.5, span * 0.4), 0.28, tall, mat(st, 1, Vector3.UP, sty.moss), Vector3(j(3), 0, j(3)), -1.0, 8)
				box(r, Vector3(px, lift + 0.1, span * 0.4), Vector3(0.8, 0.2, 0.8), mat(st, 1, Vector3.UP, sty.moss))
	var dr: Node3D = decor if decor != null else r
	for i in 18: lump(dr, Vector3(rng.randf_range(-span * 0.7, span * 0.7), lift * 0.0 + 0.05, rng.randf_range(-span * 0.6, span * 0.6)), rng.randf_range(0.12, 0.35), mat(st, 1, Vector3.UP, sty.moss))
	if sty.get("vines", false):
		for i in 60: lump(dr, Vector3(rng.randf_range(-span * 0.55, span * 0.55), lift + rng.randf_range(0.2, 2.6), rng.randf_range(-span * 0.4, span * 0.4)), rng.randf_range(0.15, 0.35), mat("turf", 7))
	if sty.has("snow"):
		for i in 12: cyl(dr, Vector3(rng.randf_range(-span * 0.6, span * 0.6), 0.1, rng.randf_range(-span * 0.5, span * 0.5)), 0.15, 0.22, mat("snow", 7), Vector3.ZERO, rng.randf_range(0.4, 0.8), 8)
	for i in 14: cyl(dr, Vector3(rng.randf_range(-span * 0.5, span * 0.5), lift + 0.15, rng.randf_range(-span * 0.35, span * 0.35)), 0.0, 0.32, mat("grass" if biome != "desert" else "sand", 7), Vector3(j(12), 0, j(12)), 0.1, 5)
	return span / 9.5

const SETS := [
	["m", "temperate", 2, "L"], ["m", "temperate", 1, "tower"], ["m", "snow", 1, "T"],
	["m", "desert", 2, "U"], ["m", "tropical", 1, "wings"], ["m", "swamp", 0, "block"],
	["r", "temperate", 2], ["r", "desert", 2], ["r", "snow", 1],
	["r", "jungle", 2], ["r", "volcanic", 1], ["r", "temperate", 3],
]

# ---- furniture: three takes on each piece ------------------------------------

func W(axis := Vector3.UP) -> ShaderMaterial: return mat("freshwood", 0, axis)
func LOG() -> ShaderMaterial: return mat("bark", 0, Vector3.UP)
func CL(pal: String, acc := Color(0.85, 0.75, 0.4)) -> ShaderMaterial: return mat(pal, 9, Vector3.RIGHT, 0.0, 0.0, acc)

func legs(par: Node3D, c: Vector3, sx: float, sz: float, h: float, r := 0.04, m: Material = null) -> void:
	for x in [-1, 1]:
		for z in [-1, 1]:
			box(par, c + Vector3(x * sx, h * 0.5, z * sz), Vector3(r * 2, h, r * 2), m if m else W(), Vector3(j(2), 0, j(2)))

func pot(par: Node3D, c: Vector3, r: float, h: float, pal := "clay") -> void:
	cyl(par, c + Vector3(0, h * 0.5, 0), r, h, mat(pal, 6), Vector3.ZERO, r * 0.75, 9)
	cyl(par, c + Vector3(0, h, 0), r * 1.08, 0.05, mat(pal, 6), Vector3.ZERO, -1.0, 9)

func fern(par: Node3D, c: Vector3, n := 9, l := 0.4) -> void:
	for i in n:
		var a := float(i) / n * 360.0 + j(15)
		box(par, c + Vector3(0, 0.08, 0), Vector3(0.09, 0.02, l), mat("leaf", 7), Vector3(rng.randf_range(-45, -20), a, 0)).position += Vector3(sin(deg_to_rad(a)), 0.05, cos(deg_to_rad(a))) * l * 0.4

func f_bed(r: Node3D, v: int) -> void:
	match v:
		0:
			box(r, Vector3(0, 0.25, 0), Vector3(1.0, 0.12, 1.9), W(Vector3.BACK))
			legs(r, Vector3.ZERO, 0.44, 0.88, 0.22)
			box(r, Vector3(0, 0.55, -0.95), Vector3(1.04, 0.7, 0.08), W(Vector3.RIGHT))
			box(r, Vector3(0, 0.37, 0.05), Vector3(0.9, 0.14, 1.75), mat("straw", 3, Vector3.BACK))
			box(r, Vector3(0, 0.46, 0.25), Vector3(0.94, 0.06, 1.3), mat("cream", 10, Vector3.UP, 0, 0, Color(0.6, 0.25, 0.2)), Vector3(j(1), 0, 0))
			box(r, Vector3(0, 0.5, -0.65), Vector3(0.6, 0.12, 0.3), CL("cream"))
		1:
			for x in [-0.5, 0.5]: cyl(r, Vector3(x, 0.2, 0), 0.1, 2.0, LOG(), Vector3(90, 0, 0))
			for z in [-0.95, 0.95]: cyl(r, Vector3(0, 0.2, z), 0.1, 1.2, LOG(), Vector3(0, 0, 90))
			box(r, Vector3(0, 0.25, 0), Vector3(0.9, 0.1, 1.8), mat("straw", 3, Vector3.BACK))
			box(r, Vector3(0.05, 0.33, 0.15), Vector3(1.05, 0.08, 1.4), mat("fur", 3, Vector3.BACK), Vector3(0, j(4), j(2)))
			cyl(r, Vector3(0, 0.36, -0.7), 0.12, 0.6, CL("cream"), Vector3(0, 0, 90))
		2:
			box(r, Vector3(0, 0.15, 0), Vector3(1.2, 0.3, 2.0), mat("mud", 6))
			box(r, Vector3(0, 0.32, 0), Vector3(1.05, 0.06, 1.85), mat("straw", 9, Vector3.BACK, 0, 0, Color(0.4, 0.3, 0.15)))
			box(r, Vector3(0, 0.37, 0.25), Vector3(1.1, 0.05, 1.2), CL("red", Color(0.9, 0.75, 0.35)), Vector3(0, j(3), 0))
			box(r, Vector3(0, 0.4, -0.65), Vector3(0.55, 0.1, 0.28), CL("straw"))

func f_table(r: Node3D, v: int) -> void:
	match v:
		0:
			for i in 4: box(r, Vector3(-0.42 + i * 0.28, 0.76, 0), Vector3(0.27, 0.06, 0.8), W(Vector3.BACK), Vector3(0, j(1), 0))
			legs(r, Vector3.ZERO, 0.45, 0.32, 0.74)
			box(r, Vector3(0, 0.22, 0), Vector3(0.95, 0.05, 0.05), W(Vector3.RIGHT))
			pot(r, Vector3(0.2, 0.79, 0.1), 0.08, 0.14)
		1:
			cyl(r, Vector3(0, 0.33, 0), 0.22, 0.66, LOG(), Vector3.ZERO, 0.26, 8)
			cyl(r, Vector3(0, 0.7, 0), 0.55, 0.1, mat("freshwood", 0, Vector3.RIGHT), Vector3.ZERO, -1.0, 12)
			cyl(r, Vector3(-0.15, 0.78, 0.1), 0.07, 0.08, mat("clay", 6), Vector3.ZERO, -1.0, 8)
		2:
			for x in [-0.4, 0.4]: lump(r, Vector3(x, 0.3, 0), 0.32, mat("stone", 6))
			box(r, Vector3(0, 0.66, 0), Vector3(1.3, 0.14, 0.7), mat("stone", 6), Vector3(0, j(3), j(1.5)))

func f_stool(r: Node3D, v: int) -> void:
	match v:
		0:
			cyl(r, Vector3(0, 0.45, 0), 0.22, 0.06, W(Vector3.RIGHT), Vector3.ZERO, -1.0, 10)
			for i in 3:
				var a := i * TAU / 3.0
				box(r, Vector3(cos(a) * 0.13, 0.21, sin(a) * 0.13), Vector3(0.05, 0.45, 0.05), W(), Vector3(sin(a) * 10, 0, -cos(a) * 10))
		1:
			cyl(r, Vector3(0, 0.22, 0), 0.2, 0.44, LOG(), Vector3.ZERO, 0.23, 8)
			cyl(r, Vector3(0, 0.445, 0), 0.19, 0.01, mat("freshwood", 0, Vector3.RIGHT), Vector3.ZERO, -1.0, 8)
		2:
			cyl(r, Vector3(0, 0.2, 0), 0.2, 0.4, mat("straw", 9, Vector3.UP, 0, 0, Color(0.4, 0.3, 0.15)), Vector3.ZERO, 0.17, 10)
			cyl(r, Vector3(0, 0.42, 0), 0.22, 0.06, CL("blue"), Vector3.ZERO, -1.0, 10)

func f_shelf(r: Node3D, v: int) -> void:
	match v:
		0:
			for x in [-0.45, 0.45]: box(r, Vector3(x, 0.8, 0), Vector3(0.06, 1.6, 0.35), W())
			for y in [0.1, 0.6, 1.1, 1.55]: box(r, Vector3(0, y, 0), Vector3(0.96, 0.05, 0.36), W(Vector3.RIGHT))
			for i in 5: box(r, Vector3(-0.35 + i * 0.1, 0.77, 0), Vector3(0.07, 0.28 + j(0.05), 0.22), mat(["red", "blue", "green", "cream", "fur"][i], 6))
			pot(r, Vector3(0.25, 1.12, 0), 0.08, 0.16)
			pot(r, Vector3(-0.2, 0.12, 0), 0.12, 0.25, "cream")
		1:
			for x in [-0.45, 0.45]: cyl(r, Vector3(x, 0.8, 0), 0.06, 1.6, LOG())
			for y in [0.4, 0.9, 1.4]: box(r, Vector3(0, y, 0), Vector3(1.05, 0.07, 0.3), mat("bark", 0, Vector3.RIGHT))
			box(r, Vector3(0, 0.98, 0.02), Vector3(0.5, 0.12, 0.25), mat("fur", 3, Vector3.RIGHT), Vector3(0, 0, j(4)))
			pot(r, Vector3(0.25, 0.44, 0), 0.1, 0.2)
			cyl(r, Vector3(-0.2, 1.5, 0), 0.08, 0.15, mat("straw", 9), Vector3.ZERO, -1.0, 8)
		2:
			box(r, Vector3(0, 0.6, 0), Vector3(1.1, 1.2, 0.4), mat("mud", 6))
			for y in [0.35, 0.85]: box(r, Vector3(0, y, 0.08), Vector3(0.85, 0.32, 0.3), mat("dark", 6))
			pot(r, Vector3(-0.2, 0.2, 0.08), 0.1, 0.22)
			pot(r, Vector3(0.2, 0.7, 0.08), 0.08, 0.16, "cream")
			cyl(r, Vector3(0.15, 0.25, 0.08), 0.08, 0.16, mat("straw", 9), Vector3.ZERO, -1.0, 8)

func f_dresser(r: Node3D, v: int) -> void:
	match v:
		0:
			box(r, Vector3(0, 0.5, 0), Vector3(0.9, 0.9, 0.45), W(Vector3.RIGHT))
			for y in [0.28, 0.55, 0.82]:
				box(r, Vector3(0, y, 0.23), Vector3(0.8, 0.22, 0.03), W(Vector3.RIGHT))
				cyl(r, Vector3(0, y, 0.26), 0.025, 0.04, LOG(), Vector3(90, 0, 0), -1.0, 6)
			legs(r, Vector3.ZERO, 0.4, 0.18, 0.06)
		1:
			for k in 3:
				var c := Vector3(j(0.04), 0.2 + k * 0.38, j(0.03))
				box(r, c, Vector3(0.8 - k * 0.05, 0.36, 0.5), W(Vector3.RIGHT), Vector3(0, j(6), 0))
				box(r, c + Vector3(0, 0, 0.26), Vector3(0.6 - k * 0.05, 0.05, 0.02), mat("darkwood"))
		2:
			box(r, Vector3(0, 0.3, 0), Vector3(0.9, 0.55, 0.5), mat("straw", 9, Vector3.UP, 0, 0, Color(0.4, 0.3, 0.15)))
			box(r, Vector3(0, 0.6, 0), Vector3(0.95, 0.08, 0.55), mat("straw", 9, Vector3.RIGHT, 0, 0, Color(0.4, 0.3, 0.15)), Vector3(0, 0, -5))
			box(r, Vector3(0, 0.66, 0), Vector3(0.5, 0.05, 0.3), CL("red"))

func f_couch(r: Node3D, v: int) -> void:
	var cols := [couch_col, couch_col, couch_col]
	match v:
		0:
			box(r, Vector3(0, 0.3, 0), Vector3(1.7, 0.1, 0.6), W(Vector3.RIGHT))
			legs(r, Vector3.ZERO, 0.75, 0.24, 0.26)
			box(r, Vector3(0, 0.65, -0.28), Vector3(1.7, 0.6, 0.08), W(Vector3.RIGHT), Vector3(-8, 0, 0))
			for x in [-0.42, 0.42]:
				box(r, Vector3(x, 0.42, 0.02), Vector3(0.78, 0.14, 0.52), CL(cols[0]), Vector3(0, 0, j(2)))
				box(r, Vector3(x, 0.66, -0.17), Vector3(0.7, 0.36, 0.12), CL(cols[0]), Vector3(-12, j(3), 0))
		1:
			cyl(r, Vector3(0, 0.22, 0), 0.22, 1.8, LOG(), Vector3(0, 0, 90))
			cyl(r, Vector3(0, 0.6, -0.3), 0.15, 1.8, LOG(), Vector3(0, 0, 90))
			for x in [-0.8, 0.8]: cyl(r, Vector3(x, 0.4, -0.3), 0.07, 0.8, LOG())
			box(r, Vector3(0.1, 0.45, 0.0), Vector3(1.4, 0.06, 0.6), mat("fur", 3, Vector3.BACK), Vector3(-6, j(4), 0))
		2:
			box(r, Vector3(0, 0.2, 0), Vector3(1.8, 0.4, 0.7), mat("mud", 6))
			box(r, Vector3(0, 0.5, -0.3), Vector3(1.8, 0.6, 0.15), mat("mud", 6))
			box(r, Vector3(0, 0.43, 0.03), Vector3(1.7, 0.08, 0.62), mat("straw", 9, Vector3.RIGHT, 0, 0, Color(0.45, 0.3, 0.15)))
			for x in [-0.55, 0.0, 0.55]: box(r, Vector3(x, 0.62, -0.17), Vector3(0.45, 0.32, 0.12), CL(cols[int(x * 2 + 1.1) % 3]), Vector3(-12, j(8), 0))

func f_vanity(r: Node3D, v: int) -> void:
	match v:
		0:
			box(r, Vector3(0, 0.72, 0), Vector3(1.0, 0.06, 0.45), W(Vector3.RIGHT))
			legs(r, Vector3.ZERO, 0.45, 0.18, 0.7)
			box(r, Vector3(0, 1.25, -0.2), Vector3(0.6, 0.8, 0.05), W())
			box(r, Vector3(0, 1.25, -0.17), Vector3(0.48, 0.66, 0.02), mat("metal", 6))
			cyl(r, Vector3(0.3, 0.8, 0.05), 0.12, 0.1, mat("clay", 6), Vector3.ZERO, 0.08, 10)
		1:
			cyl(r, Vector3(0, 0.36, 0), 0.25, 0.72, LOG(), Vector3.ZERO, -1.0, 8)
			box(r, Vector3(0, 0.75, 0), Vector3(0.9, 0.08, 0.45), mat("bark", 0, Vector3.RIGHT))
			cyl(r, Vector3(0, 1.2, -0.18), 0.28, 0.04, LOG(), Vector3(90, 0, 0), -1.0, 10)
			cyl(r, Vector3(0, 1.2, -0.15), 0.23, 0.02, mat("metal", 6), Vector3(90, 0, 0), -1.0, 10)
			cyl(r, Vector3(-0.25, 0.85, 0.05), 0.12, 0.12, mat("bark", 0), Vector3.ZERO, 0.09, 8)
		2:
			box(r, Vector3(0, 0.35, 0), Vector3(0.9, 0.7, 0.45), mat("stone", 6))
			cyl(r, Vector3(0, 0.72, 0.02), 0.22, 0.06, mat("stone", 6), Vector3.ZERO, 0.18, 10)
			cyl(r, Vector3(0, 0.75, 0.02), 0.17, 0.01, mat("ice", 6), Vector3.ZERO, -1.0, 10)
			box(r, Vector3(0, 1.15, -0.2), Vector3(0.5, 0.6, 0.05), mat("metal", 6))
			for x in [-0.3, 0.3]: box(r, Vector3(x, 1.15, -0.2), Vector3(0.06, 0.7, 0.07), mat("stone", 6))

func f_clock(r: Node3D, v: int) -> void:
	match v:
		0:
			box(r, Vector3(0, 0.85, 0), Vector3(0.45, 1.7, 0.3), W())
			box(r, Vector3(0, 1.85, 0), Vector3(0.52, 0.3, 0.33), W(Vector3.RIGHT))
			cyl(r, Vector3(0, 1.45, 0.155), 0.17, 0.02, mat("cream", 6), Vector3(90, 0, 0), -1.0, 12)
			box(r, Vector3(0, 1.5, 0.17), Vector3(0.02, 0.12, 0.01), mat("dark", 6))
			box(r, Vector3(0.04, 1.45, 0.17), Vector3(0.09, 0.02, 0.01), mat("dark", 6))
			box(r, Vector3(0, 0.75, 0.155), Vector3(0.25, 0.8, 0.02), mat("dark", 6))
			cyl(r, Vector3(0.03, 0.55, 0.16), 0.07, 0.02, mat("gold", 6), Vector3(90, 0, 0), -1.0, 10)
		1:
			cyl(r, Vector3(0, 0.25, 0), 0.2, 0.5, LOG(), Vector3.ZERO, 0.24, 8)
			cyl(r, Vector3(0, 0.75, 0), 0.25, 0.5, mat("freshwood", 0, Vector3.RIGHT), Vector3(90, 0, 0), -1.0, 12)
			cyl(r, Vector3(0, 0.75, 0.26), 0.2, 0.02, mat("cream", 6), Vector3(90, 0, 0), -1.0, 12)
			box(r, Vector3(0, 0.8, 0.28), Vector3(0.02, 0.12, 0.01), mat("dark", 6))
			box(r, Vector3(0.05, 0.75, 0.28), Vector3(0.1, 0.02, 0.01), mat("dark", 6))
		2:
			box(r, Vector3(0, 0.03, 0), Vector3(0.4, 0.06, 0.4), W(Vector3.RIGHT))
			box(r, Vector3(0, 0.67, 0), Vector3(0.4, 0.06, 0.4), W(Vector3.RIGHT))
			for x in [-0.17, 0.17]: cyl(r, Vector3(x, 0.35, 0.17), 0.025, 0.6, W())
			cyl(r, Vector3(0, 0.2, 0), 0.03, 0.26, mat("glass", 6), Vector3.ZERO, 0.14, 10)
			cyl(r, Vector3(0, 0.48, 0), 0.14, 0.26, mat("glass", 6), Vector3.ZERO, 0.03, 10)
			cyl(r, Vector3(0, 0.12, 0), 0.03, 0.1, mat("sand", 6), Vector3.ZERO, 0.1, 10)
			cyl(r, Vector3(0, 0.45, 0), 0.1, 0.12, mat("sand", 6), Vector3.ZERO, 0.02, 10)

func f_plant(r: Node3D, v: int) -> void:
	match v:
		0:
			pot(r, Vector3.ZERO, 0.2, 0.35)
			fern(r, Vector3(0, 0.34, 0), 11, 0.5)
		1:
			cyl(r, Vector3(0, 0.2, 0), 0.18, 0.4, W(), Vector3.ZERO, 0.15, 10)
			for y in [0.08, 0.32]: cyl(r, Vector3(0, y, 0), 0.19, 0.04, mat("metal", 6), Vector3.ZERO, -1.0, 10)
			for i in 6:
				var p := Vector3(j(0.12), 0.55 + rng.randf() * 0.25, j(0.12))
				cyl(r, (p + Vector3(0, 0.4, 0)) * 0.5, 0.01, p.y - 0.4, mat("leaf", 7))
				lump(r, p, 0.07, mat(["red", "gold", "cream"][i % 3], 6))
			fern(r, Vector3(0, 0.38, 0), 7, 0.3)
		2:
			cyl(r, Vector3(0, 0.18, 0), 0.22, 0.36, mat("straw", 9, Vector3.UP, 0, 0, Color(0.4, 0.3, 0.15)), Vector3.ZERO, 0.18, 10)
			cyl(r, Vector3(0, 0.6, 0), 0.04, 0.6, LOG())
			for i in 7: lump(r, Vector3(j(0.25), 0.95 + j(0.15), j(0.25)), 0.18, mat("leaf", 7))

func f_trash(r: Node3D, v: int) -> void:
	match v:
		0:
			cyl(r, Vector3(0, 0.3, 0), 0.22, 0.6, W(), Vector3.ZERO, 0.2, 12)
			for y in [0.1, 0.5]: cyl(r, Vector3(0, y, 0), 0.225, 0.05, mat("metal", 6), Vector3.ZERO, 0.205, 12)
			box(r, Vector3(0.02, 0.6, 0.05), Vector3(0.2, 0.05, 0.12), mat("cream", 6), Vector3(0, 30, 10))
		1:
			cyl(r, Vector3(0, 0.25, 0), 0.23, 0.5, mat("straw", 9, Vector3.UP, 0, 0, Color(0.4, 0.3, 0.15)), Vector3.ZERO, 0.17, 12)
			cyl(r, Vector3(0, 0.5, 0), 0.24, 0.04, mat("straw", 3), Vector3.ZERO, -1.0, 12)
		2:
			cyl(r, Vector3(0, 0.28, 0), 0.15, 0.56, mat("clay", 6), Vector3.ZERO, 0.17, 10)
			lump(r, Vector3(0, 0.28, 0), 0.25, mat("clay", 6))
			cyl(r, Vector3(0, 0.57, 0), 0.13, 0.04, mat("clay", 6), Vector3.ZERO, -1.0, 10)

func f_carpet(r: Node3D, v: int) -> void:
	match v:
		0:
			var c := cyl(r, Vector3(0, 0.01, 0), 1.0, 0.02, CL(carpet_col, Color(0.9, 0.75, 0.35)), Vector3.ZERO, -1.0, 16)
			c.scale = Vector3(1.0, 1, 0.65)
			var c2 := cyl(r, Vector3(0, 0.015, 0), 0.7, 0.02, CL("cream", Color(0.9, 0.85, 0.7)), Vector3.ZERO, -1.0, 16)
			c2.scale = Vector3(1.0, 1, 0.65)
		1:
			var poly := PackedVector2Array()
			for i in 14:
				var a := float(i) / 14 * TAU
				var rr := 0.75 + (0.25 if i in [2, 5, 9, 12] else 0.0) + j(0.06)
				poly.append(Vector2(cos(a) * rr * 1.2, sin(a) * rr * 0.8))
			slab(r, poly, 0.03, Vector3(0, 0.015, 0), Vector3(-90, 0, 0), mat("cream", 7))
		2:
			box(r, Vector3(0, 0.01, 0), Vector3(1.8, 0.02, 1.1), mat("straw", 9, Vector3.RIGHT, 0, 0, Color(0.3, 0.45, 0.35)))
			for x in [-0.92, 0.92]:
				for k in 6: box(r, Vector3(x * (1.0 + j(0.03)), 0.01, -0.45 + k * 0.18), Vector3(0.1, 0.015, 0.03), mat("straw", 6))

func f_window(r: Node3D, v: int) -> void:
	var y := 1.3
	if window_back: box(r, Vector3(0, y, -0.06), Vector3(1.6, 2.0, 0.1), mat("freshwood", 0, Vector3.UP)).set_meta("tint", 0.8)
	match v:
		0:
			box(r, Vector3(0, y, 0), Vector3(0.7, 0.8, 0.04), mat("glass", 6))
			for d in [[0, 0.43, 0.8, 0.07], [0, -0.43, 0.9, 0.09], [-0.38, 0, 0.07, 0.9], [0.38, 0, 0.07, 0.9]]: box(r, Vector3(d[0], y + d[1], 0.03), Vector3(d[2], d[3], 0.06), W())
			for s2 in [-1, 1]: box(r, Vector3(s2 * 0.62, y, 0.1), Vector3(0.35, 0.8, 0.04), W(), Vector3(0, s2 * 25, 0))
		1:
			cyl(r, Vector3(0, y, 0.0), 0.47, 0.06, LOG(), Vector3(90, 0, 0), -1.0, 14)
			cyl(r, Vector3(0, y, 0.035), 0.38, 0.02, mat("glass", 6), Vector3(90, 0, 0), -1.0, 14)
			box(r, Vector3(0, y, 0.05), Vector3(0.05, 0.8, 0.04), W())
			box(r, Vector3(0, y, 0.05), Vector3(0.8, 0.05, 0.04), W())
		2:
			box(r, Vector3(0, y, 0), Vector3(0.8, 0.7, 0.04), mat("dark", 6))
			for i in 4: cyl(r, Vector3(-0.3 + i * 0.2, y, 0.04), 0.025, 0.75, LOG())
			box(r, Vector3(0, y + 0.42, 0.08), Vector3(1.0, 0.2, 0.05), CL("red", Color(0.9, 0.75, 0.35)))
			box(r, Vector3(-0.3, y + 0.05, 0.09), Vector3(0.35, 0.65, 0.03), CL("red", Color(0.9, 0.75, 0.35)), Vector3(0, 0, 4))

func f_chimney(r: Node3D, v: int) -> void:
	if chimney_base: box(r, Vector3(0, 0.15, 0), Vector3(1.6, 0.3, 1.2), mat("thatch", 3, Vector3.BACK), Vector3(-25, 0, 0))
	match v:
		0:
			for i in 5: box(r, Vector3(j(0.02), 0.25 + i * 0.25, 0), Vector3(0.55, 0.24, 0.55), mat("stone", 6), Vector3(0, j(5), 0)).set_meta("tint", rng.randf_range(0.85, 1.1))
			box(r, Vector3(0, 1.45, 0), Vector3(0.65, 0.1, 0.65), mat("stone", 6))
		1:
			cyl(r, Vector3(0, 0.7, 0), 0.18, 1.3, mat("clay", 6), Vector3.ZERO, 0.22, 10)
			cyl(r, Vector3(0, 1.38, 0), 0.22, 0.1, mat("clay", 6), Vector3.ZERO, -1.0, 10)
		2:
			box(r, Vector3(0, 0.65, 0), Vector3(0.5, 1.2, 0.5), mat("mud", 2), Vector3(0, 0, 3))
			for k in 4: box(r, Vector3(0.26, 0.3 + k * 0.28, 0.0), Vector3(0.04, 0.04, 0.6), LOG(), Vector3(0, 0, 3))

const FURN := ["bed", "table", "stool", "shelf", "dresser", "couch", "vanity", "clock", "plant", "trash", "carpet", "window", "chimney"]

# ---- Regi pedestals: three designs, tinted per cave kind ---------------------

const PED_TINT := {
	"rock": {"stone": "warmstone", "moss": 0.0, "glow": "glowgold"},
	"deep": {"stone": "stone", "moss": 0.0, "glow": "glowcyan"},
	"sea": {"stone": "junglestone", "moss": 0.6, "glow": "glowcyan"},
	"crystal": {"stone": "crystalstone", "moss": 0.0, "glow": "glowpink", "shards": true},
}

## The Regi mark: a ring of six dots round one in the middle, raised studs.
func dots(par: Node3D, c: Vector3, rad: float, m: Material, yaw := 0.0) -> void:
	var n := Node3D.new(); n.position = c; n.rotation_degrees.y = yaw; par.add_child(n)
	cyl(n, Vector3.ZERO, rad * 0.32, 0.06, m, Vector3(90, 0, 0), -1.0, 8)
	for i in 6:
		var a := TAU * i / 6.0 + PI / 6.0
		cyl(n, Vector3(cos(a) * rad, sin(a) * rad, 0), rad * 0.22, 0.06, m, Vector3(90, 0, 0), -1.0, 8)

## Braille-like rows of studs round a band.
func stud_rows(par: Node3D, c: Vector3, w: float, rows: int, m: Material, yaw := 0.0) -> void:
	var n := Node3D.new(); n.position = c; n.rotation_degrees.y = yaw; par.add_child(n)
	for rr in rows:
		var x := -w * 0.5 + 0.08
		while x < w * 0.5 - 0.08:
			for k in 2:
				for q in 3:
					if rng.randf() < 0.55: cyl(n, Vector3(x + k * 0.07, -rr * 0.28 - q * 0.07, 0), 0.025, 0.04, m, Vector3(90, 0, 0), -1.0, 6)
			x += 0.24

func shards(par: Node3D, around: float) -> void:
	for i in 7:
		var a := rng.randf() * TAU
		var p := Vector3(cos(a), 0, sin(a)) * around * rng.randf_range(0.9, 1.3)
		cyl(par, p + Vector3(0, 0.3, 0), 0.0, rng.randf_range(0.4, 0.9), mat("crystal", 6), Vector3(j(25), 0, j(25)), rng.randf_range(0.1, 0.18), 5)

## 1: stepped altar, a stone bowl for the offering, the mark on the front.
func ped_altar(r: Node3D, t: Dictionary) -> void:
	var st := mat(t.stone, 6, Vector3.UP, t.moss)
	var g := mat(t.glow, 6)
	for i in 3:
		var w := 2.6 - i * 0.6
		box(r, Vector3(0, 0.15 + i * 0.3, 0), Vector3(w, 0.3, w * 0.85), st, Vector3(0, j(1.5), 0))
	box(r, Vector3(0, 1.15, 0), Vector3(0.9, 0.6, 0.75), st)
	cyl(r, Vector3(0, 1.55, 0), 0.5, 0.22, st, Vector3.ZERO, 0.35, 10)
	cyl(r, Vector3(0, 1.66, 0), 0.38, 0.02, mat("dark", 6), Vector3.ZERO, -1.0, 10)
	dots(r, Vector3(0, 1.15, 0.39), 0.16, g)
	stud_rows(r, Vector3(0, 0.75, 0.73), 1.4, 1, g)
	# Cracks: a chipped corner and a fallen chunk.
	lump(r, Vector3(1.35, 0.12, 0.9), 0.2, st)
	lump(r, Vector3(-1.2, 0.08, -0.7), 0.14, st)

## 2: a drum pedestal with an open stone hand, four standing stones round it.
func ped_ring(r: Node3D, t: Dictionary) -> void:
	var st := mat(t.stone, 6, Vector3.UP, t.moss)
	var g := mat(t.glow, 6)
	cyl(r, Vector3(0, 0.05, 0), 1.9, 0.1, st, Vector3.ZERO, -1.0, 16)
	cyl(r, Vector3(0, 0.5, 0), 0.45, 0.9, st, Vector3.ZERO, 0.55, 10)
	cyl(r, Vector3(0, 1.0, 0), 0.6, 0.12, st, Vector3.ZERO, 0.5, 10)
	# The hand: palm and three stubby fingers, curled up.
	box(r, Vector3(0, 1.12, 0), Vector3(0.5, 0.12, 0.45), st)
	for k in 3: box(r, Vector3(-0.17 + k * 0.17, 1.25, -0.22), Vector3(0.12, 0.3, 0.12), st, Vector3(25, 0, 0))
	dots(r, Vector3(0, 0.55, 0.5), 0.13, g)
	for i in 4:
		var a := TAU * i / 4.0 + PI / 4.0
		var p := Vector3(cos(a), 0, sin(a)) * 1.6
		var h := rng.randf_range(1.2, 1.8)
		var sb := box(r, p + Vector3(0, h * 0.5, 0), Vector3(0.45, h, 0.3), st, Vector3(j(4), -rad_to_deg(a) + 90, j(4)))
		stud_rows(sb, Vector3(0, h * 0.3, 0.16), 0.4, 2, g)

## 3: a squat arch over a square plinth, the big mark in the arch.
func ped_arch(r: Node3D, t: Dictionary) -> void:
	var st := mat(t.stone, 6, Vector3.UP, t.moss)
	var g := mat(t.glow, 6)
	box(r, Vector3(0, 0.12, 0), Vector3(3.0, 0.24, 2.0), st)
	for sx in [-1, 1]:
		for k in 4: box(r, Vector3(sx * 1.05, 0.45 + k * 0.45, -0.5), Vector3(0.55, 0.43, 0.55), st, Vector3(0, j(3), 0)).set_meta("tint", rng.randf_range(0.88, 1.08))
	box(r, Vector3(0, 2.25, -0.5), Vector3(2.8, 0.45, 0.6), st, Vector3(0, 0, j(1.5)))
	box(r, Vector3(0, 2.6, -0.5), Vector3(1.0, 0.3, 0.5), st)
	dots(r, Vector3(0, 2.25, -0.19), 0.15, g)
	box(r, Vector3(0, 0.45, 0.2), Vector3(0.9, 0.45, 0.9), st)
	box(r, Vector3(0, 0.72, 0.2), Vector3(1.05, 0.1, 1.05), st)
	stud_rows(r, Vector3(0, 0.5, 0.66), 0.8, 1, g)
	for i in 3: lump(r, Vector3(rng.randf_range(-1.4, 1.4), 0.1, rng.randf_range(0.5, 1.0)), 0.15, st)

const KINDS := ["abandoned", "wood", "savanna", "tundra", "desert", "lake", "stilt", "snow", "ruin", "mansion"]

# ---- baking ----------------------------------------------------------------

## Merge every mesh under `root` into one mesh, a surface per material.
## Each vertex keeps its part's own position and normal (CUSTOM0/1) so the
## patterns run along the part as in the mock-ups; tint rides in CUSTOM0.w.
static func bake(root: Node3D) -> ArrayMesh:
	var acc := {}   # material -> [verts, norms, c0, c1, idx]
	var stack: Array = [[root, Transform3D.IDENTITY]]
	while not stack.is_empty():
		var e: Array = stack.pop_back()
		var nd: Node3D = e[0]
		var xf: Transform3D = e[1]
		for ch in nd.get_children():
			if ch is Node3D: stack.append([ch, xf * (ch as Node3D).transform])
		if not nd is MeshInstance3D or (nd as MeshInstance3D).mesh == null: continue
		var mi := nd as MeshInstance3D
		var m: Material = mi.material_override
		if not acc.has(m): acc[m] = [PackedVector3Array(), PackedVector3Array(), PackedFloat32Array(), PackedFloat32Array(), PackedInt32Array()]
		var a: Array = acc[m]
		var arr := mi.mesh.surface_get_arrays(0)
		var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var ns: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		var tint: float = mi.get_meta("tint", 1.0)
		var nb := xf.basis.inverse().transposed()
		var base: int = (a[0] as PackedVector3Array).size()
		for k in vs.size():
			a[0].append(xf * vs[k])
			a[1].append((nb * ns[k]).normalized())
			a[2].append_array([vs[k].x, vs[k].y, vs[k].z, tint])
			a[3].append_array([ns[k].x, ns[k].y, ns[k].z, 0.0])
		var ix = arr[Mesh.ARRAY_INDEX]
		if ix is PackedInt32Array and not (ix as PackedInt32Array).is_empty():
			for k in ix: a[4].append(base + k)
		else:
			for k in vs.size(): a[4].append(base + k)
	var am := ArrayMesh.new()
	var fl := (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)
	for m in acc:
		var a: Array = acc[m]
		var out := []
		out.resize(Mesh.ARRAY_MAX)
		out[Mesh.ARRAY_VERTEX] = a[0]
		out[Mesh.ARRAY_NORMAL] = a[1]
		out[Mesh.ARRAY_CUSTOM0] = a[2]
		out[Mesh.ARRAY_CUSTOM1] = a[3]
		out[Mesh.ARRAY_INDEX] = a[4]
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out, [], {}, fl)
		am.surface_set_material(am.get_surface_count() - 1, m)
	return am

## Build with `f` (a Callable taking a Node3D) and bake it.
func make(f: Callable) -> ArrayMesh:
	var r := Node3D.new()
	f.call(r)
	var m := bake(r)
	r.free()
	return m

# ---- the mansion in the world: a hall you walk into ------------------------

## Manor for the game. The main wing's ground floor is a hollow hall with a
## floor and old furniture; everything above it (upper floors, roof, side
## wings, porch roof) is in "up" and lifts away inside, like house roofs.
## The hall's four walls are separate ("faces": S N E W) so the ones
## between the camera and you can hide. Door faces +z.
## Returns {low, up, faces, decor, hall (Rect2 local), door (Vector3),
## statue, shelves}.
func manor_game(style: String, size: int, layout: String) -> Dictionary:
	var sty: Dictionary = STY[style].duplicate()
	sty.erase("stilts")
	var W: float = [9.0, 12.0, 15.0][size]
	var D: float = [6.0, 7.0, 8.0][size]
	var F: int = [2, 2, 3][size]
	var sh := 2.7
	var low := Node3D.new(); var up := Node3D.new(); var dec := Node3D.new()
	var faces: Array = []
	for i in 4: faces.append(Node3D.new())
	base_dirt(dec, Vector2(W * 0.75 + 3.0, D + 4.0), sty.base)
	var dx := -W * 0.25 if layout == "L" else 0.0
	var wm := mat(sty.wall[0], sty.wall[1], Vector3.UP, sty.moss * 0.5, 0.0, Color(0.55, 0.3, 0.2))
	var inner := mat("oldwood" if style != "desert" else "adobe", 0 if style != "desert" else 2, Vector3.UP)
	var t := 0.25
	# Hall walls, outer surface on the footprint edge.
	var fdef := [[Vector3(0, 0, D * 0.5), 0.0, W], [Vector3(0, 0, -D * 0.5), 180.0, W], [Vector3(W * 0.5, 0, 0), 90.0, D], [Vector3(-W * 0.5, 0, 0), -90.0, D]]
	for fi in 4:
		var fn := Node3D.new(); fn.position = fdef[fi][0]; fn.rotation_degrees.y = fdef[fi][1]; faces[fi].add_child(fn)
		var L: float = fdef[fi][2]
		var segs := [[-L * 0.5, L * 0.5]]

		if fi == 0:
			segs = [[-L * 0.5, dx - 0.65], [dx + 0.65, L * 0.5]]
			box(fn, Vector3(dx, 2.45, -t * 0.5), Vector3(1.3, sh - 2.2 + 0.0, t), wm)
			box(fn, Vector3(dx, 2.45, -t - 0.02), Vector3(1.3, sh - 2.2, 0.04), inner)
			door(fn, Vector3(dx - 0.55, 0.0, 0.0), 1.1, 2.2, -70, "darkwood")
		for sg in segs:
			var a: float = sg[0]; var b: float = sg[1]
			box(fn, Vector3((a + b) * 0.5, sh * 0.5, -t * 0.5), Vector3(b - a, sh, t), wm)
			box(fn, Vector3((a + b) * 0.5, sh * 0.5, -t - 0.02), Vector3(b - a - 0.04, sh, 0.04), inner)
		# Ground floor windows.
		var cnt := maxi(int(L / 2.0), 1)
		for i in cnt:
			var x := -L * 0.5 + (i + 0.5) * L / cnt
			if fi == 0 and absf(x - dx) < 1.1: continue
			var y := 1.45
			if sty.wall[0] == "adobe":
				box(fn, Vector3(x, y, 0.0), Vector3(0.75, 1.3, 0.1), mat("dark", 6))
				box(fn, Vector3(x, y + 0.72, 0.06), Vector3(1.0, 0.14, 0.12), mat("wood", 0, Vector3.RIGHT))
				continue
			box(fn, Vector3(x, y, 0.02), Vector3(0.8, 1.2, 0.06), mat("glass", 6))
			box(fn, Vector3(x, y + 0.66, 0.06), Vector3(1.0, 0.12, 0.1), mat(sty.trim))
			box(fn, Vector3(x, y - 0.64, 0.07), Vector3(0.95, 0.08, 0.14), mat(sty.trim))
			box(fn, Vector3(x, y, -t - 0.03), Vector3(0.8, 1.2, 0.03), mat("glass", 6))
	# Plinth (stays when walls hide), floor.
	var pm := mat(sty.foot, 1, Vector3.UP, sty.moss)
	box(low, Vector3(-W * 0.25 + dx * 0.5 - 0.33, 0.15, D * 0.5 - 0.1), Vector3(W * 0.5 + dx - 0.65 + 0.2, 0.3, 0.4), pm)
	box(low, Vector3(W * 0.25 + dx * 0.5 + 0.33, 0.15, D * 0.5 - 0.1), Vector3(W * 0.5 - dx - 0.65 + 0.2, 0.3, 0.4), pm)
	box(low, Vector3(0, 0.15, -D * 0.5 + 0.1), Vector3(W + 0.2, 0.3, 0.4), pm)
	for sx in [-1, 1]: box(low, Vector3(sx * (W * 0.5 - 0.1), 0.15, 0), Vector3(0.4, 0.3, D + 0.2), pm)
	box(low, Vector3(0, 0.03, 0), Vector3(W - 0.3, 0.06, D - 0.3), mat("oldwood", 0, Vector3.RIGHT, 0.0))
	# Upper floors and roof of the hall.
	var h := F * sh
	if F > 1:
		var ub := Node3D.new(); up.add_child(ub)
		box(ub, Vector3(0, sh + (h - sh) * 0.5, 0), Vector3(W, h - sh, D), wm)
		for f in range(1, F + 1): box(ub, Vector3(0, f * sh - 0.05, 0), Vector3(W + 0.12, 0.14, D + 0.12), mat(sty.trim))
		for face in fdef:
			var fn := Node3D.new(); fn.position = face[0]; fn.rotation_degrees.y = face[1]; ub.add_child(fn)
			var L: float = face[2]
			var cnt := maxi(int(L / 2.0), 1)
			for f in range(1, F):
				for i in cnt:
					var x := -L * 0.5 + (i + 0.5) * L / cnt
					var y := f * sh + 1.45
					if sty.wall[0] == "adobe":
						box(fn, Vector3(x, y, 0.0), Vector3(0.75, 1.3, 0.1), mat("dark", 6))
						continue
					box(fn, Vector3(x, y, 0.02), Vector3(0.8, 1.2, 0.06), mat("glass", 6))
					box(fn, Vector3(x, y + 0.66, 0.06), Vector3(1.0, 0.12, 0.1), mat(sty.trim))
					if sty.moss > 0.2 and rng.randf() < 0.3:
						for k in 3: box(fn, Vector3(x, y - 0.35 + k * 0.33, 0.1), Vector3(1.0, 0.15, 0.04), mat("oldwood", 0, Vector3.RIGHT), Vector3(0, 0, j(14)))
	else:
		box(up, Vector3(0, sh - 0.05, 0), Vector3(W + 0.12, 0.14, D + 0.12), mat(sty.trim))
	var rw := W; var rd := D; var yaw := 0.0
	var rise: float = rd * 0.5 * sty.pitch
	var rm := mat(sty.roof[0], sty.roof[1], Vector3.ZERO, sty.moss, sty.get("snow", 0.0))
	_mi(up, roof_mesh(rw, rd, rise, sty.hip, 0.5), Vector3(0, h, 0), Vector3(0, yaw, 0), rm)
	if not sty.hip:
		for sx in [-1, 1]:
			slab(up, PackedVector2Array([Vector2(-rd * 0.5, 0), Vector2(rd * 0.5, 0), Vector2(0, rise)]), 0.2, Vector3(sx * (rw * 0.5 - 0.1), h, 0), Vector3(0, 90, 0), wm)
	# Side wings: whole, outside the hall, lifted away with the roof.
	match layout:
		"L": wing(up, Vector3(W * 0.5 - 2.5, 0, D * 0.5 + 3.0), 5.0, 6.0, F, sty)
		"T": wing(up, Vector3(0, 0, -D * 0.5 - 3.0), 5.0, 6.0, maxi(F - 1, 1), sty)
		"U":
			for sx in [-1, 1]: wing(up, Vector3(sx * (W * 0.5 - 1.9), 0, D * 0.5 + 2.75), 3.8, 5.5, maxi(F - 1, 1), sty)
		"tower": wing(up, Vector3(-W * 0.5 - 1.7, 0, D * 0.5 - 1.2), 3.4, 3.4, F + 1, sty, true)
		"wings":
			for sx in [-1, 1]: wing(up, Vector3(sx * (W * 0.5 + 2.4), 0, 0.5), 4.8, D - 1.5, maxi(F - 1, 1), sty)
	# Porch: posts stay, its roof lifts.
	if sty.get("veranda", false):
		box(low, Vector3(dx, 0.08, D * 0.5 + 1.2), Vector3(minf(W, 6.0), 0.12, 2.4), mat("oldwood", 0, Vector3.RIGHT, sty.moss))
		for px in [-2.6, 2.6]: cyl(low, Vector3(dx + px, 1.35, D * 0.5 + 2.3), 0.08, 2.7, mat(sty.trim), Vector3.ZERO, -1.0, 6)
		box(up, Vector3(dx, 2.75, D * 0.5 + 1.3), Vector3(6.4, 0.1, 2.8), mat(sty.roof[0], sty.roof[1], Vector3.UP, sty.moss), Vector3(-12, 0, 0))
	elif style in ["temperate", "swamp", "snow"]:
		for px in [-1.4, 1.4]: cyl(low, Vector3(dx + px, 1.3, D * 0.5 + 1.4), 0.09, 2.6, mat(sty.trim), Vector3.ZERO, -1.0, 6)
		box(up, Vector3(dx, 2.75, D * 0.5 + 0.9), Vector3(3.4, 0.1, 1.6), mat(sty.roof[0], sty.roof[1], Vector3.UP, sty.moss), Vector3(-14, 0, 0))
	if style != "desert" and style != "tropical":
		var ch := 1 + size
		for i in ch:
			var cx := -W * 0.35 + i * W * 0.7 / maxi(ch - 1, 1)
			var ctop: float = h + rise * 0.5 + 1.0
			box(up, Vector3(cx, ctop * 0.5, -D * 0.25), Vector3(0.7, ctop, 0.7), mat(sty.foot, 1, Vector3.UP, sty.moss))
	# Ivy on the front: low on the hall face, high on the upper floors.
	if sty.moss > 0.2:
		for i in 50:
			var x := rng.randf_range(-W * 0.5, W * 0.5)
			var y := rng.randf_range(0.3, F * 2.4) * rng.randf()
			if absf(x - dx) < 0.8 and y < 2.3: continue
			lump(faces[0] if y < sh else up, Vector3(x, y, D * 0.5 + 0.12), rng.randf_range(0.12, 0.28), mat("grass", 7))
	if style == "desert":
		for i in 4: lump(dec, Vector3(rng.randf_range(-W * 0.5, W * 0.5), 0.25, D * 0.5 + rng.randf_range(0.8, 1.6)), 0.3, mat("terracotta", 6))
	if style == "snow":
		for i in 10: cyl(dec, Vector3(rng.randf_range(-W * 0.6, W * 0.6), 0.1, rng.randf_range(D * 0.5 + 1.0, D + 2.0) * (1 if rng.randf() < 0.6 else -1)), 0.15, 0.22, mat("snow", 7), Vector3.ZERO, rng.randf_range(0.4, 0.8), 8)
	# Old furniture along the back wall.
	var was_fresh := fresh; var was_in := indoor
	fresh = false; indoor = true
	var fx := []
	for i in 4:
		var x := -W * 0.5 + 1.2 + i * (W - 2.4) / 3.0
		if absf(x) < 1.6: continue
		var fnode := Node3D.new(); fnode.position = Vector3(x, 0.06, -D * 0.5 + 0.75); low.add_child(fnode)
		var pick := rng.randi() % 3
		match pick:
			0: f_shelf(fnode, rng.randi() % 3)
			1: f_dresser(fnode, rng.randi() % 3)
			2: f_clock(fnode, rng.randi() % 3)
		fnode.scale = Vector3.ONE * 0.9
		fx.append(Vector3(x, 0, -D * 0.5 + 0.75))
	var cnode := Node3D.new(); cnode.position = Vector3(0, 0.07, 0.4); low.add_child(cnode)
	carpet_col = ["red", "blue", "green"][rng.randi() % 3]
	f_carpet(cnode, 0)
	fresh = was_fresh; indoor = was_in
	return {"low": low, "up": up, "faces": faces, "decor": dec, "hall": Rect2(-W * 0.5, -D * 0.5, W, D),
		"statue": Vector3(0, 0.06, -D * 0.5 + 1.6), "shelves": fx, "sh": sh}

## Ruin for the game: walls (solid) and decor apart.
func ruin_game(biome: String, rooms: int, stone := "") -> Dictionary:
	var r := Node3D.new(); var dec := Node3D.new()
	decor = dec
	var span := ruin(r, biome, rooms, stone)
	decor = null
	return {"solid": r, "decor": dec, "span": 4.0 + rooms * 3.0, "scale": span}

# ---- things you build in the open: 3 takes each -----------------------------

const FLAME_SH := """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
varying float hy;
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	float t = TIME * 7.0 + o.x * 3.1 + o.z * 1.7 + VERTEX.x * 9.0;
	float k = clamp(CUSTOM0.y / 0.4 + 0.5, 0.0, 1.0);   // 0 at the flame's foot, 1 at its tip
	VERTEX.x += sin(t) * 0.035 * k;
	VERTEX.z += cos(t * 1.3) * 0.035 * k;
	VERTEX.y += k * 0.08 * sin(t * 0.7);
	hy = k;
}
void fragment() {
	vec3 a = vec3(1.0, 0.92, 0.45);
	vec3 b = vec3(1.0, 0.45, 0.08);
	vec3 c = hy < 0.35 ? a : (hy < 0.7 ? mix(a, b, 0.6) : b);
	ALBEDO = pow(c, vec3(2.2));
	EMISSION = ALBEDO * 0.6;
}
"""
static var _flame: ShaderMaterial

func flame_mat() -> ShaderMaterial:
	if _flame == null:
		_flame = ShaderMaterial.new(); _flame.shader = Shader.new(); _flame.shader.code = FLAME_SH
	return _flame

## A little fire: a few leaning flame cones.
func flames(par: Node3D, c: Vector3, s := 1.0) -> void:
	var fm := flame_mat()
	cyl(par, c + Vector3(0, 0.22 * s, 0), 0.0, 0.45 * s, fm, Vector3.ZERO, 0.16 * s, 6)
	for i in 4:
		var a := TAU * i / 4.0 + 0.4
		cyl(par, c + Vector3(cos(a) * 0.09 * s, 0.14 * s, sin(a) * 0.09 * s), 0.0, 0.3 * s, fm, Vector3(cos(a) * 14.0, 0, -sin(a) * 14.0), 0.09 * s, 5)

func i_campfire(r: Node3D, v: int) -> void:
	var st := mat("stone", 1, Vector3.UP, 0.15)
	match v:
		0:   # ring of stones, crossed logs
			for i in 9:
				var a := TAU * i / 9.0
				lump(r, Vector3(cos(a) * 0.5, 0.08, sin(a) * 0.5), rng.randf_range(0.11, 0.15), st)
			for a in [20.0, 80.0, 140.0]:
				cyl(r, Vector3(0, 0.08, 0), 0.06, 0.75, mat("bark", 0, Vector3.UP), Vector3(90, a, 0))
			box(r, Vector3(0, 0.02, 0), Vector3(0.6, 0.03, 0.6), mat("ash", 6), Vector3(0, 30, 0))
			flames(r, Vector3(0, 0.08, 0))
		1:   # log teepee
			for i in 6:
				var a := TAU * i / 6.0
				cyl(r, Vector3(cos(a) * 0.16, 0.3, sin(a) * 0.16), 0.045, 0.7, mat("bark", 0, Vector3.UP), Vector3(-sin(a) * 25.0, 0, cos(a) * 25.0) * Vector3(1, 0, 1) + Vector3(0, 0, 0))
			for i in 6:
				var a := TAU * i / 6.0 + 0.5
				lump(r, Vector3(cos(a) * 0.42, 0.06, sin(a) * 0.42), 0.1, st)
			flames(r, Vector3(0, 0.02, 0), 1.1)
		2:   # stone pit with a spit
			for i in 12:
				var a := TAU * i / 12.0
				box(r, Vector3(cos(a) * 0.48, 0.1, sin(a) * 0.48), Vector3(0.24, 0.2, 0.14), st, Vector3(0, -rad_to_deg(a) + 90.0, 0))
			for i in 3: cyl(r, Vector3(j(0.1), 0.06, j(0.1)), 0.05, 0.5, mat("bark", 0, Vector3.UP), Vector3(90, rng.randf() * 180.0, 0))
			for sx in [-1, 1]:
				cyl(r, Vector3(sx * 0.62, 0.38, 0), 0.03, 0.76, mat("wood", 0, Vector3.UP))
				cyl(r, Vector3(sx * 0.62 + 0.05, 0.78, 0), 0.025, 0.14, mat("wood", 0, Vector3.UP), Vector3(0, 0, -30))
			cyl(r, Vector3(0, 0.74, 0), 0.02, 1.34, mat("darkwood", 0, Vector3.UP), Vector3(0, 0, 90))
			flames(r, Vector3(0, 0.05, 0), 0.9)

func i_torch(r: Node3D, v: int) -> void:
	match v:
		0:   # stick, wrapped head
			cyl(r, Vector3(0, 0.55, 0), 0.035, 1.1, mat("wood", 0, Vector3.UP), Vector3.ZERO, 0.045)
			cyl(r, Vector3(0, 1.14, 0), 0.075, 0.2, mat("rope", 0, Vector3.UP), Vector3.ZERO, 0.055, 7)
			flames(r, Vector3(0, 1.22, 0), 0.75)
		1:   # cane pole with a clay bowl
			cyl(r, Vector3(0, 0.6, 0), 0.04, 1.2, mat("straw", 5, Vector3.UP))
			for y in [0.3, 0.7, 1.0]: cyl(r, Vector3(0, y, 0), 0.047, 0.03, mat("darkwood", 0, Vector3.UP))
			cyl(r, Vector3(0, 1.24, 0), 0.13, 0.14, mat("clay", 6), Vector3.ZERO, 0.06, 8)
			flames(r, Vector3(0, 1.28, 0), 0.65)
		2:   # stone foot, iron cage
			lump(r, Vector3(0, 0.1, 0), 0.22, mat("stone", 1, Vector3.UP, 0.2))
			cyl(r, Vector3(0, 0.65, 0), 0.03, 1.1, mat("metal", 6))
			for i in 6:
				var a := TAU * i / 6.0
				cyl(r, Vector3(cos(a) * 0.12, 1.3, sin(a) * 0.12), 0.014, 0.3, mat("metal", 6), Vector3(-sin(a) * -12.0, 0, cos(a) * -12.0))
			cyl(r, Vector3(0, 1.17, 0), 0.1, 0.04, mat("metal", 6), Vector3.ZERO, -1.0, 8)
			cyl(r, Vector3(0, 1.44, 0), 0.155, 0.03, mat("metal", 6), Vector3.ZERO, -1.0, 10)
			for i in 3: lump(r, Vector3(j(0.04), 1.22, j(0.04)), 0.05, mat("bark"))
			flames(r, Vector3(0, 1.2, 0), 0.75)

func i_chest(r: Node3D, v: int) -> void:
	match v:
		0:   # plank chest, iron bands
			box(r, Vector3(0, 0.25, 0), Vector3(0.9, 0.5, 0.55), mat("wood", 0, Vector3.RIGHT))
			var lid := cyl(r, Vector3(0, 0.5, 0), 0.275, 0.9, mat("wood", 0, Vector3.RIGHT), Vector3(0, 0, 90), -1.0, 10)
			lid.scale = Vector3(1, 1, 1)
			for x in [-0.32, 0.32]:
				box(r, Vector3(x, 0.25, 0), Vector3(0.06, 0.52, 0.57), mat("metal", 6))
				cyl(r, Vector3(x, 0.5, 0), 0.285, 0.06, mat("metal", 6), Vector3(0, 0, 90), -1.0, 10)
			box(r, Vector3(0, 0.45, 0.29), Vector3(0.12, 0.14, 0.03), mat("gold", 6))
			box(r, Vector3(0, 0.5, 0), Vector3(0.9, 0.02, 0.56), mat("dark", 6))
		1:   # woven basket trunk
			cyl(r, Vector3(0, 0.25, 0), 0.38, 0.5, mat("straw", 9, Vector3.RIGHT, 0, 0, Color(0.5, 0.36, 0.2)), Vector3.ZERO, 0.32, 10).scale = Vector3(1.25, 1, 0.85)
			cyl(r, Vector3(0, 0.53, 0), 0.4, 0.08, mat("straw", 9, Vector3.RIGHT, 0, 0, Color(0.42, 0.33, 0.18)), Vector3.ZERO, -1.0, 10).scale = Vector3(1.25, 1, 0.85)
			cyl(r, Vector3(0, 0.58, 0), 0.06, 0.04, mat("rope", 3), Vector3.ZERO, -1.0, 6)
			for sx in [-1, 1]: cyl(r, Vector3(sx * 0.5, 0.35, 0), 0.06, 0.02, mat("rope", 3), Vector3(0, 0, 90), -1.0, 8)
		2:   # log crate with rope
			for i in 3:
				for sd in [-1, 1]:
					cyl(r, Vector3(0, 0.1 + i * 0.17, sd * 0.25), 0.085, 0.95, mat("bark", 0, Vector3.UP), Vector3(0, 0, 90))
			for sx in [-1, 1]:
				box(r, Vector3(sx * 0.42, 0.27, 0), Vector3(0.1, 0.5, 0.5), mat("wood", 0, Vector3.UP))
			box(r, Vector3(0, 0.55, 0), Vector3(0.95, 0.07, 0.62), mat("wood", 0, Vector3.RIGHT))
			for x in [-0.2, 0.2]: box(r, Vector3(x, 0.32, 0), Vector3(0.05, 0.5, 0.66), mat("rope", 3))

## Fence: post, and rails toward each neighbour in `dirs` (+x, +z, -x, -z
## as booleans). With none, a straight run along x.
func i_fence(r: Node3D, v: int, dirs := [true, false, true, false]) -> void:
	var post := mat("bark" if v != 1 else "wood", 0, Vector3.UP)
	var rail := mat("wood", 0, Vector3.RIGHT)
	match v:
		0: cyl(r, Vector3(0, 0.5, 0), 0.07, 1.0, post, Vector3(j(2), 0, j(2)), 0.08)
		1: box(r, Vector3(0, 0.5, 0), Vector3(0.12, 1.0, 0.12), post)
		2: cyl(r, Vector3(0, 0.55, 0), 0.05, 1.1, post, Vector3(j(3), 0, j(3)), 0.06)
	for i in 4:
		if not dirs[i]: continue
		var a := Node3D.new(); a.rotation_degrees.y = -90.0 * i; r.add_child(a)
		match v:
			0:   # split rails
				for y in [0.4, 0.75]: box(a, Vector3(0.25, y + j(0.03), 0), Vector3(0.5, 0.09, 0.06), rail, Vector3(0, 0, j(3)))
			1:   # pickets
				box(a, Vector3(0.25, 0.3, 0), Vector3(0.5, 0.06, 0.04), rail)
				box(a, Vector3(0.25, 0.7, 0), Vector3(0.5, 0.06, 0.04), rail)
				for k in 2:
					var px := 0.14 + k * 0.24
					box(a, Vector3(px, 0.5, 0.03), Vector3(0.1, 0.9, 0.03), mat("wood", 0, Vector3.UP))
					slab(a, PackedVector2Array([Vector2(-0.05, 0), Vector2(0.05, 0), Vector2(0, 0.07)]), 0.03, Vector3(px, 0.95, 0.03), Vector3.ZERO, mat("wood", 0, Vector3.UP))
			2:   # woven wattle
				for k in 2: cyl(a, Vector3(0.2 + k * 0.2, 0.45, 0), 0.02, 0.9, mat("bark", 0, Vector3.UP))
				for y in range(6):
					box(a, Vector3(0.25, 0.15 + y * 0.13, 0.02 * (1 if y % 2 == 0 else -1)), Vector3(0.52, 0.09, 0.03), mat("straw", 5, Vector3.RIGHT, 0, 0, Color(0.42, 0.33, 0.18)))

func i_grave(r: Node3D, v: int) -> void:
	var st := mat("stone", 1, Vector3.UP, 0.25)
	match v:
		0:   # rounded headstone, mound
			var mnd := cyl(r, Vector3(0, 0.03, 0.45), 0.3, 0.08, mat("swampmud", 2), Vector3.ZERO, 0.4, 9)
			mnd.scale = Vector3(0.8, 1, 1.2)
			var pts := PackedVector2Array()
			pts.append(Vector2(-0.3, 0)); pts.append(Vector2(0.3, 0))
			for k in range(0, 9):
				var a := PI * k / 8.0
				pts.append(Vector2(cos(a) * 0.3, 0.6 + sin(a) * 0.3))
			slab(r, pts, 0.12, Vector3(0, 0, 0), Vector3(j(4), 0, j(4)), st)
			box(r, Vector3(0, 0.05, 0), Vector3(0.75, 0.1, 0.25), st)
		1:   # stone cross
			box(r, Vector3(0, 0.55, 0), Vector3(0.16, 1.1, 0.14), st, Vector3(0, 0, j(4)))
			box(r, Vector3(0, 0.78, 0), Vector3(0.6, 0.15, 0.14), st, Vector3(0, 0, j(4)))
			box(r, Vector3(0, 0.08, 0), Vector3(0.45, 0.16, 0.35), st)
			for i in 4: lump(r, Vector3(j(0.4), 0.05, rng.randf_range(0.2, 0.6)), 0.08, mat("grass", 7))
		2:   # cairn with a wood marker
			var y := 0.08
			var rad := 0.4
			for i in 4:
				for k in maxi(5 - i, 1):
					var a := TAU * k / maxi(5 - i, 1) + i
					lump(r, Vector3(cos(a) * rad, y, sin(a) * rad), 0.16 - i * 0.02, st)
				y += 0.17; rad *= 0.6
			box(r, Vector3(0, 0.85, -0.05), Vector3(0.06, 0.8, 0.05), mat("oldwood", 0, Vector3.UP), Vector3(j(5), 0, j(5)))
			box(r, Vector3(0, 1.05, -0.05), Vector3(0.36, 0.06, 0.05), mat("oldwood", 0, Vector3.RIGHT))

func i_statue(r: Node3D, v: int) -> void:
	var st := mat("warmstone", 1, Vector3.UP, 0.2)
	match v:
		0:   # tiered octagon
			for i in 4:
				cyl(r, Vector3(0, 0.1 + i * 0.2, 0), 0.55 - i * 0.12, 0.2, st, Vector3.ZERO, -1.0, 8)
			lump(r, Vector3(0, 1.05, 0), 0.22, mat("stone", 6))
		1:   # obelisk
			box(r, Vector3(0, 0.12, 0), Vector3(0.8, 0.24, 0.8), st)
			cyl(r, Vector3(0, 0.95, 0), 0.12, 1.45, st, Vector3(0, 45, 0), 0.22, 4)
			cyl(r, Vector3(0, 1.75, 0), 0.0, 0.16, st, Vector3(0, 45, 0), 0.12, 4)
		2:   # rough carved stone on a block
			box(r, Vector3(0, 0.2, 0), Vector3(0.7, 0.4, 0.6), st)
			lump(r, Vector3(0, 0.7, 0), 0.32, st)
			lump(r, Vector3(0, 1.08, 0.02), 0.22, st)
			for sx in [-1, 1]: lump(r, Vector3(sx * 0.14, 1.27, 0.0), 0.08, st)
			for sx in [-1, 1]: box(r, Vector3(sx * 0.08, 1.1, 0.2), Vector3(0.06, 0.06, 0.03), mat("dark", 6))

func ball(par: Node3D, c: Vector3, rr: float) -> void:
	var top := SphereMesh.new(); top.radius = rr; top.height = rr; top.is_hemisphere = true; top.radial_segments = 12; top.rings = 4
	_mi(par, top, c, Vector3.ZERO, mat("red", 6))
	_mi(par, top, c, Vector3(180, 0, 0), mat("cream", 6))
	cyl(par, c, rr * 1.02, rr * 0.14, mat("dark", 6), Vector3.ZERO, -1.0, 12)
	cyl(par, c + Vector3(0, 0, rr * 0.95), rr * 0.3, rr * 0.12, mat("cream", 6), Vector3(90, 0, 0), -1.0, 10)

func i_kiln(r: Node3D, v: int) -> void:
	match v:
		0:   # clay dome, fire mouth, ball on top
			var d := SphereMesh.new(); d.radius = 0.55; d.height = 0.9; d.is_hemisphere = true; d.radial_segments = 10; d.rings = 4
			_mi(r, d, Vector3(0, 0.1, 0), Vector3.ZERO, mat("clay", 2))
			cyl(r, Vector3(0, 0.05, 0), 0.6, 0.1, mat("stone", 1), Vector3.ZERO, -1.0, 10)
			box(r, Vector3(0, 0.3, 0.45), Vector3(0.36, 0.34, 0.2), mat("dark", 6))
			flames(r, Vector3(0, 0.13, 0.4), 0.4)
			ball(r, Vector3(0, 1.05, 0), 0.13)
		1:   # brick box with a chimney
			box(r, Vector3(0, 0.4, 0), Vector3(0.9, 0.8, 0.75), mat("terracotta", 1))
			box(r, Vector3(0, 0.82, 0), Vector3(0.98, 0.06, 0.83), mat("stone", 1))
			box(r, Vector3(0.25, 1.15, -0.15), Vector3(0.24, 0.6, 0.24), mat("terracotta", 1))
			box(r, Vector3(-0.12, 0.3, 0.38), Vector3(0.36, 0.3, 0.02), mat("dark", 6))
			flames(r, Vector3(-0.12, 0.17, 0.32), 0.35)
			ball(r, Vector3(-0.15, 0.97, 0.1), 0.11)
		2:   # wood cabinet with the ball mark
			box(r, Vector3(0, 0.45, 0), Vector3(0.85, 0.9, 0.6), mat("wood", 0, Vector3.UP))
			box(r, Vector3(0, 0.92, 0), Vector3(0.92, 0.06, 0.66), mat("darkwood", 0, Vector3.RIGHT))
			box(r, Vector3(0, 0.35, 0.31), Vector3(0.6, 0.5, 0.02), mat("dark", 6))
			ball(r, Vector3(0, 0.36, 0.3), 0.14)
			for x in [-0.36, 0.36]: box(r, Vector3(x, 0.45, 0.31), Vector3(0.06, 0.9, 0.03), mat("metal", 6))

func i_sapling(r: Node3D, v: int) -> void:
	cyl(r, Vector3(0, 0.03, 0), 0.2, 0.06, mat("swampmud", 2), Vector3.ZERO, 0.26, 8)
	match v:
		0:
			cyl(r, Vector3(0, 0.3, 0), 0.025, 0.55, mat("wood", 0, Vector3.UP), Vector3(j(5), 0, j(5)), 0.03)
			for i in 4: lump(r, Vector3(j(0.12), 0.58 + j(0.06), j(0.12)), 0.13, mat("leaf", 7))
		1:
			cyl(r, Vector3(0, 0.22, 0), 0.02, 0.4, mat("wood", 0, Vector3.UP))
			for i in 6:
				var a := TAU * i / 6.0
				cyl(r, Vector3(cos(a) * 0.1, 0.42, sin(a) * 0.1), 0.0, 0.24, mat("leaf", 7), Vector3(cos(a + PI * 0.5) * 50.0, 0, -sin(a + PI * 0.5) * 50.0) * Vector3(1, 0, 1), 0.05, 4)
		2:
			cyl(r, Vector3(0.0, 0.2, 0), 0.02, 0.36, mat("bark", 0, Vector3.UP))
			cyl(r, Vector3(0, 0.25, 0), 0.025, 0.5, mat("leaf", 7), Vector3.ZERO, 0.0, 6)
			cyl(r, Vector3(0, 0.42, 0), 0.0, 0.4, mat("leaf", 7), Vector3.ZERO, 0.18, 6)
			cyl(r, Vector3(0, 0.25, 0), 0.0, 0.35, mat("leaf", 7), Vector3.ZERO, 0.24, 6)
