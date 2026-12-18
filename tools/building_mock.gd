extends SceneTree
## Mock-up: new 3D buildings (crude player houses per style, the mansion,
## a ruin). Own procedural materials, no old textures. OUT=path prefix.

const SH := """
shader_type spatial;
render_mode unshaded;
uniform vec3 c0 : source_color; uniform vec3 c1 : source_color; uniform vec3 c2 : source_color; uniform vec3 c3 : source_color;
uniform vec3 acc : source_color = vec3(0.5, 0.2, 0.15);
uniform int pat = 0;   // 0 wood, 1 stone, 2 mud, 3 thatch, 4 shingle, 5 reed, 6 plain, 7 grass
uniform vec3 axis = vec3(0.0, 1.0, 0.0);
uniform float moss = 0.0;
uniform float snow = 0.0;
uniform float dirt = 1.0;
uniform float wear = 1.0;
uniform vec3 sun = vec3(-0.45, 0.8, 0.4);
varying vec3 wn; varying vec3 lp; varying vec3 ln; varying vec3 wp;
void vertex() { wn = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz; lp = VERTEX; ln = NORMAL; wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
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
	} else if (pat == 7) {
		vec3 v = vor(px / 2.5);
		int b = clamp(band + (v.z > 0.75 ? 1 : (v.z < 0.2 ? -1 : 0)), 0, 3);
		c = b == 3 ? c3 : (b == 2 ? c2 : (b == 1 ? c1 : c0));
	}
	// Weather: dirt splashed up from the ground, moss and snow on top faces.
	float lo = wp.y + (h21(floor(wp.xz * 10.67)) - 0.5) * 0.25;
	if (dirt > 0.0 && lo < 0.35) c = mix(c, lin(vec3(0.2, 0.15, 0.1)), 0.45 * dirt);
	vec3 mv = vor(floor(vec2(wp.x, wp.z + wp.y) * 10.67) / 2.2);
	float up = n.y + (mv.z - 0.5) * 0.5;
	if (moss > 0.0 && up > 0.45 && mv.z < moss * 0.9 && mv.x < 0.45) c = band >= 3 ? lin(vec3(0.22, 0.3, 0.12)) : (band >= 1 ? lin(vec3(0.15, 0.22, 0.09)) : lin(vec3(0.09, 0.14, 0.06)));
	if (snow > 0.0 && up > 1.0 - snow) c = band >= 2 ? vec3(0.95, 0.97, 1.0) : lin(vec3(0.74, 0.8, 0.9));
	if (pat != 4 && g > 0.95) c = mix(c, c0, 0.4);
	ALBEDO = c;
}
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
	"grass": [Color(0.18, 0.29, 0.13), Color(0.26, 0.4, 0.18), Color(0.34, 0.5, 0.22), Color(0.42, 0.58, 0.27)],
	"snow": [Color(0.6, 0.66, 0.78), Color(0.78, 0.83, 0.92), Color(0.9, 0.93, 0.98), Color(0.98, 0.99, 1.0)],
	"ice": [Color(0.45, 0.62, 0.75), Color(0.6, 0.77, 0.87), Color(0.74, 0.87, 0.95), Color(0.88, 0.95, 1.0)],
	"dark": [Color(0.05, 0.04, 0.04), Color(0.08, 0.07, 0.06), Color(0.11, 0.1, 0.09), Color(0.14, 0.13, 0.12)],
	"rope": [Color(0.35, 0.27, 0.15), Color(0.5, 0.4, 0.24), Color(0.62, 0.52, 0.33), Color(0.7, 0.61, 0.42)],
	"glass": [Color(0.12, 0.17, 0.2), Color(0.2, 0.27, 0.3), Color(0.32, 0.4, 0.43), Color(0.5, 0.6, 0.62)],
}
var fresh := false     # a newly built house: rough but not worn
var mats := {}
var rng := RandomNumberGenerator.new()

func mat(pal: String, pat := 0, axis := Vector3.UP, moss := 0.0, snow := 0.0, acc := Color(0.55, 0.25, 0.17)) -> ShaderMaterial:
	if fresh:
		pal = {"oldwood": "freshwood", "oldthatch": "thatch", "bark": "wood"}.get(pal, pal)
		moss = 0.0
	var key := "%s|%d|%s|%.2f|%.2f|%s|%s" % [pal, pat, axis, moss, snow, acc, fresh]
	if mats.has(key): return mats[key]
	var m := ShaderMaterial.new(); m.shader = Shader.new(); m.shader.code = SH
	var p: Array = P[pal]
	m.set_shader_parameter("c0", p[0]); m.set_shader_parameter("c1", p[1]); m.set_shader_parameter("c2", p[2]); m.set_shader_parameter("c3", p[3])
	m.set_shader_parameter("pat", pat); m.set_shader_parameter("axis", axis)
	m.set_shader_parameter("moss", moss); m.set_shader_parameter("snow", snow); m.set_shader_parameter("acc", acc)
	if pal in ["dark", "glass"]: m.set_shader_parameter("dirt", 0.0)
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
				box(par, Vector3(cx, y + hgt * 0.5, j(0.03)), Vector3(minf(w, x1 - x + 0.1) - 0.03, hgt - 0.03, 0.32 + j(0.04)), mat(pal, 1, Vector3.UP, moss), Vector3(j(2), j(3), j(2)))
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

func base_dirt(par: Node3D, r: Vector2) -> void:
	var c := cyl(par, Vector3(0, 0.005, 0), 1.0, 0.01, mat("mud", 7), Vector3.ZERO, -1.0, 12)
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

const KINDS := ["abandoned", "wood", "savanna", "tundra", "desert", "lake", "stilt", "snow", "ruin", "mansion"]

func _init() -> void:
	await process_frame
	var root3 := Node3D.new()
	get_root().add_child(root3)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.55, 0.75, 0.9)
	root3.add_child(env)
	var cam := Camera3D.new(); cam.fov = 38.0
	root3.add_child(cam)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new(); pm.size = Vector2(80, 80)
	ground.mesh = pm
	ground.material_override = mat("grass", 7)
	root3.add_child(ground)
	var only := OS.get_environment("ONLY")
	for k in KINDS:
		if only != "" and k != only: continue
		rng.seed = hash(("wood" if k == "abandoned" else k) + OS.get_environment("SEED"))
		fresh = not k in ["ruin", "mansion", "abandoned"]
		var r := Node3D.new(); root3.add_child(r)
		call("b_wood" if k == "abandoned" else "b_" + k, r)
		var big: float = 1.6 if k == "mansion" else 1.0
		for yaw in [0.0, 0.8]:
			var off := Vector3(0, 7.6, 8.6).rotated(Vector3.UP, yaw) * big
			cam.look_at_from_position(off + Vector3(0, 1.4 * big, 0), Vector3(0, 1.4 * big, 0))
			for f in 4: await process_frame
			get_root().get_texture().get_image().save_png(OS.get_environment("OUT") + "_%s_%d.png" % [k, int(yaw * 10)])
		r.free()
	quit()
