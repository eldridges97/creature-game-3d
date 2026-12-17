extends SceneTree
## Mock-up: each rock sprite (back row) beside a 3D rock coloured from it (front row).
const PX := 1.5 / 16.0
const NAMES := ["rock1_color", "rock4", "rock_ice2", "rock_volcano1", "badlands_rock1", "ash_rock1", "salt_rock1", "cave:cave_boulder1"]
var SH := """
shader_type spatial;
render_mode unshaded;
uniform vec3 c_dark : source_color; uniform vec3 c_mid : source_color; uniform vec3 c_light : source_color; uniform vec3 c_hi : source_color;
uniform vec3 accent : source_color;
uniform int pattern = 0;   // 0 speckle, 1 cracks, 2 holes, 3 flecks, 4 strata, 5 moss
uniform vec3 m_dark : source_color = vec3(0.13, 0.22, 0.13);
uniform vec3 m_mid : source_color = vec3(0.22, 0.35, 0.18);
uniform vec3 m_light : source_color = vec3(0.34, 0.48, 0.24);
uniform float moss_cut = 0.6;
uniform vec3 sun = vec3(-0.45, 0.8, 0.4);
varying vec3 wn; varying vec3 lp; varying vec3 ln;
void vertex() { wn = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz; lp = VERTEX; ln = NORMAL; }
float h21(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
vec2 h22(vec2 p) { return fract(sin(vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)))) * 43758.5453); }
// Voronoi: x = nearest, y = second nearest, z = id of nearest.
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
void fragment() {
	float d = dot(normalize(wn), normalize(sun));
	int band = d > 0.7 ? 3 : (d > 0.25 ? 2 : (d > -0.3 ? 1 : 0));
	// Art pixels (16 per 1.5 m) on the face's main plane, so every rock,
	// big or small, keeps the sprites' pixel size.
	vec3 a = abs(ln);
	vec2 uv = a.y > a.x && a.y > a.z ? lp.xz : (a.x > a.z ? lp.zy : lp.xy);
	vec2 px = floor(uv * 10.67) + 0.5;
	float n = h21(px);
	if (pattern == 1) {
		vec3 v = vor(px / 9.0);
		float e = v.y - v.x;
		// Only some cell edges crack (the rest stay whole), lit lip beside.
		float keep = h21(floor(px / 9.0) + floor(v.z * 7.0));
		if (e < 0.07 && keep > 0.35) band = -2;
		else if (e < 0.16 && keep > 0.35 && band < 3) band += 1;
	} else if (pattern == 2) {
		vec3 v = vor(px / 4.0);
		vec2 cell = floor(px / 4.0);
		if (v.z > 0.5 && v.x < 0.28) band = -1;                // hole
		else if (v.z > 0.5 && v.x < 0.42) band = min(band + 1, 3);   // its pale rim
	} else if (pattern == 4) {
		float s = floor(uv.y * 10.67 / 3.0 + sin(uv.x * 2.0 + uv.y) * 0.8);
		float k = fract(s * 0.37);
		if (k < 0.3) band = max(band - 1, 0); else if (k > 0.8 && band < 3) band += 1;
	}
	vec3 c = band == -2 ? mix(c_dark, accent, 0.3) * 0.7 : band < 0 ? mix(c_dark, vec3(0.0), 0.35) : (band == 3 ? c_hi : (band == 2 ? c_light : (band == 1 ? c_mid : c_dark)));
	if (pattern == 3) {
		vec3 v = vor(px / 5.0);
		// Dark mottling, as on the sprite, with a few bright glints.
		if (v.z > 0.5 && v.x < 0.5) c = mix(c_dark, vec3(0.0), 0.3) * (band >= 2 ? 1.3 : 1.0);
		else if (v.z < 0.08 && v.x < 0.25) c = c_hi * 1.15;
	}
	if (pattern == 5) {
		// Moss over the upward faces, clumpy at its edge.
		vec3 v = vor(px / 3.0);
		float up = normalize(wn).y + (v.z - 0.5) * 0.5;
		if (up > moss_cut) c = band >= 3 ? m_light : (band >= 1 ? m_mid : m_dark);
		else if (up > moss_cut - 0.15 && v.x < 0.4) c = m_dark;
	}
	// A few odd pixels everywhere, like the sprites' grain.
	if (band >= 0) { if (n > 0.93) c = mix(c, c_dark, 0.45); else if (n < 0.04) c = mix(c, c_hi, 0.4); }
	ALBEDO = c;
}
"""
var OUT := """
shader_type spatial;
render_mode unshaded, cull_front;
uniform vec3 col : source_color;
void vertex() { VERTEX += NORMAL * 0.035; }
void fragment() { ALBEDO = col; }
"""

func pal(img: Image) -> Array:
	var cols: Array = []
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			if c.a > 0.5: cols.append(c)
	cols.sort_custom(func(a, b): return a.get_luminance() < b.get_luminance())
	var q := func(f): return cols[clampi(int(f * cols.size()), 0, cols.size() - 1)]
	# Accent: the most saturated bright colour (gold flecks, ice blue).
	var acc: Color = cols[cols.size() - 1]
	for c in cols:
		if c.get_luminance() > 0.35 and c.s > acc.s: acc = c
	return [q.call(0.02), q.call(0.12), q.call(0.38), q.call(0.62), q.call(0.86), acc]

func rock_mesh(rng: RandomNumberGenerator, w: float, h: float, shape := "boulder") -> ArrayMesh:
	# Icosphere (1 split), pushed about by noise, flat-shaded facets.
	var t := (1.0 + sqrt(5.0)) / 2.0
	var v: Array[Vector3] = [Vector3(-1,t,0),Vector3(1,t,0),Vector3(-1,-t,0),Vector3(1,-t,0),Vector3(0,-1,t),Vector3(0,1,t),Vector3(0,-1,-t),Vector3(0,1,-t),Vector3(t,0,-1),Vector3(t,0,1),Vector3(-t,0,-1),Vector3(-t,0,1)]
	var f: Array = [[0,11,5],[0,5,1],[0,1,7],[0,7,10],[0,10,11],[1,5,9],[5,11,4],[11,10,2],[10,7,6],[7,1,8],[3,9,4],[3,4,2],[3,2,6],[3,6,8],[3,8,9],[4,9,5],[2,4,11],[6,2,10],[8,6,7],[9,8,1]]
	var mid := {}
	var f2: Array = []
	for tri in f:
		var m: Array = []
		for e in 3:
			var a: int = tri[e]; var b: int = tri[(e + 1) % 3]
			var key := Vector2i(mini(a, b), maxi(a, b))
			if not mid.has(key):
				mid[key] = v.size(); v.append((v[a] + v[b]) * 0.5)
			m.append(mid[key])
		f2.append([tri[0], m[0], m[2]]); f2.append([tri[1], m[1], m[0]]); f2.append([tri[2], m[2], m[1]]); f2.append([m[0], m[1], m[2]])
	var n := FastNoiseLite.new()
	n.seed = rng.randi(); n.frequency = 1.3
	var sq := Vector3(rng.randf_range(0.85, 1.15), 1.0, rng.randf_range(0.8, 1.1))
	var amp := 0.38
	var tall := 0.42
	match shape:
		"slab":
			sq.x *= 1.35; amp = 0.25; tall = 0.24
		"crag":
			amp = 0.5; tall = 0.7; n.frequency = 1.9
		"block":
			amp = 0.15; tall = 0.85; n.frequency = 0.8
	for i in v.size():
		var p := v[i].normalized()
		p *= 1.0 + amp * n.get_noise_3dv(p * 2.0)
		if shape == "crag" and p.y > 0.0: p.y *= 1.0 + 0.6 * p.y
		if shape == "block":
			# Squared off: pushed out toward a cube, top sliced flat.
			p = p.lerp(p / maxf(absf(p.x), maxf(absf(p.y), absf(p.z))) * 0.8, 0.85)
			if p.y > 0.55: p.y = 0.55 + (p.y - 0.55) * 0.15
		if p.y < -0.2: p.y = -0.2 - (p.y + 0.2) * 0.15
		v[i] = Vector3(p.x * w * 0.5 * sq.x, (p.y + 0.2) * w * tall, p.z * w * 0.5 * sq.z)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for tri in f2:
		var a: Vector3 = v[tri[0]]; var b: Vector3 = v[tri[1]]; var c: Vector3 = v[tri[2]]
		var nn := (b - a).cross(c - a).normalized()
		if nn.dot((a + b + c) / 3.0 - Vector3(0, h * 0.3, 0)) < 0:
			nn = -nn
			var tmp := b
			b = c
			c = tmp
		for p in [a, c, b]:
			st.set_normal(nn); st.add_vertex(p)
	return st.commit()

## A spire: rings of jittered points narrowing to a tip (flip for one
## hanging down); crystals use few sides and no jitter.
func cone_mesh(rng: RandomNumberGenerator, r: float, h: float, sides := 7, rings := 6, jit := 0.18, bend := 0.15) -> ArrayMesh:
	var pts: Array = []
	var lean := Vector2(rng.randf_range(-bend, bend), rng.randf_range(-bend, bend))
	for k in rings:
		var t := float(k) / rings
		var rr := r * pow(1.0 - t, 1.25) * (1.0 + (rng.randf_range(-jit, jit) if k > 0 else 0.0))
		if k > 0 and k % 2 == 0: rr *= 1.0 + jit * 0.8   # knobbly rings, like dripped stone
		var ring: Array = []
		var tw := rng.randf() * 0.4
		for sd in sides:
			var an := TAU * sd / sides + tw
			var j2 := 1.0 + rng.randf_range(-jit, jit)
			ring.append(Vector3(cos(an) * rr * j2 + lean.x * t * t * h, t * h, sin(an) * rr * j2 + lean.y * t * t * h))
		pts.append(ring)
	var tip := Vector3(lean.x * h, h, lean.y * h)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tri := func(a: Vector3, b: Vector3, c: Vector3):
		var nn := (b - a).cross(c - a).normalized()
		var mid3 := (a + b + c) / 3.0
		if nn.dot(mid3 - Vector3(lean.x * mid3.y, mid3.y, lean.y * mid3.y)) < 0:
			nn = -nn
			var tmp := b
			b = c
			c = tmp
		for q in [a, c, b]:
			st.set_normal(nn); st.add_vertex(q)
	for k in rings - 1:
		for sd in sides:
			var a0: Vector3 = pts[k][sd]; var a1: Vector3 = pts[k][(sd + 1) % sides]
			var b0: Vector3 = pts[k + 1][sd]; var b1: Vector3 = pts[k + 1][(sd + 1) % sides]
			tri.call(a0, a1, b1); tri.call(a0, b1, b0)
	for sd in sides:
		tri.call(pts[rings - 1][sd], pts[rings - 1][(sd + 1) % sides], tip)
	return st.commit()

## One quartz-like crystal: a six-sided prism with a pointed cap, tilted.
func crystal_mesh(r: float, h: float, tilt: Vector3) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var b := Basis(tilt.normalized() if tilt.length() > 0.001 else Vector3.RIGHT, tilt.length())
	var lo: Array = []; var hi: Array = []
	var body := h - r * 1.3
	for k in 6:
		var an := TAU * k / 6.0
		lo.append(b * Vector3(cos(an) * r, -0.15, sin(an) * r))
		hi.append(b * Vector3(cos(an) * r, body, sin(an) * r))
	var tip := b * Vector3(0, h, 0)
	var ctr := b * Vector3(0, h * 0.4, 0)
	var face := func(a: Vector3, c: Vector3, d: Vector3):
		var nn := (c - a).cross(d - a).normalized()
		if nn.dot((a + c + d) / 3.0 - ctr) < 0:
			nn = -nn
			var t := c
			c = d
			d = t
		for q in [a, d, c]:
			st.set_normal(nn); st.add_vertex(q)
	for k in 6:
		var k2 := (k + 1) % 6
		face.call(lo[k], lo[k2], hi[k2]); face.call(lo[k], hi[k2], hi[k])
		face.call(hi[k], hi[k2], tip)
	return st.commit()

func gem_mat(col: Color) -> ShaderMaterial:
	var m := ShaderMaterial.new(); m.shader = Shader.new(); m.shader.code = SH
	m.set_shader_parameter("c_dark", col * 0.5); m.set_shader_parameter("c_mid", col * 0.78)
	m.set_shader_parameter("c_light", col.lerp(Color.WHITE, 0.25)); m.set_shader_parameter("c_hi", col.lerp(Color.WHITE, 0.75))
	m.set_shader_parameter("pattern", 0)
	var o := ShaderMaterial.new(); o.shader = Shader.new(); o.shader.code = OUT
	o.set_shader_parameter("col", col * 0.22)
	m.next_pass = o
	return m

## A cluster: a half-sunk rock with crystals fanning out of it.
func crystal_cluster(root3: Node3D, rng: RandomNumberGenerator, at: Vector3, col: Color) -> void:
	var rock := MeshInstance3D.new()
	rock.mesh = rock_mesh(rng, 1.2, 1.0, "slab")
	rock.material_override = mat_for("cave_boulder1", 4)
	rock.position = at + Vector3(0, -0.15, 0)
	root3.add_child(rock)
	var gm := gem_mat(col)
	var n := rng.randi_range(5, 7)
	for k in n:
		var an := TAU * k / n + rng.randf_range(-0.3, 0.3)
		var out := Vector3(cos(an), 0, sin(an))
		var big := k == 0
		var mi := MeshInstance3D.new()
		var tilt := Vector3(0, 0, 0) if big else Vector3(out.z, 0, -out.x) * rng.randf_range(0.55, 0.95)
		mi.mesh = crystal_mesh(0.2 if big else rng.randf_range(0.11, 0.16), 1.4 if big else rng.randf_range(0.75, 1.15), tilt)
		mi.material_override = gm
		mi.position = at + (Vector3.ZERO if big else out * rng.randf_range(0.3, 0.45)) + Vector3(0, 0.05, 0)
		root3.add_child(mi)
	var l := OmniLight3D.new(); l.light_color = col; l.omni_range = 3.0; l.light_energy = 1.4
	l.position = at + Vector3(0, 1.0, 0)
	root3.add_child(l)

func mat_for(nm: String, pat: int, glow := false) -> ShaderMaterial:
	var path := "res://assets/cave/%s.png" % nm
	var img := (load(path) as Texture2D).get_image()
	if img.is_compressed(): img.decompress()
	var p := pal(img)
	var m := ShaderMaterial.new(); m.shader = Shader.new(); m.shader.code = SH
	m.set_shader_parameter("c_dark", p[1]); m.set_shader_parameter("c_mid", p[2]); m.set_shader_parameter("c_light", p[3]); m.set_shader_parameter("c_hi", p[4])
	m.set_shader_parameter("pattern", pat); m.set_shader_parameter("accent", p[5])
	var o := ShaderMaterial.new(); o.shader = Shader.new(); o.shader.code = OUT
	o.set_shader_parameter("col", p[0])
	m.next_pass = o
	return m

func cave_scene(root3: Node3D, rng: RandomNumberGenerator) -> void:
	for c in root3.get_children():
		if not (c is Camera3D or c is WorldEnvironment or c is DirectionalLight3D): c.queue_free()
	var env: WorldEnvironment = root3.get_children().filter(func(c): return c is WorldEnvironment)[0]
	env.environment.background_color = Color(0.05, 0.05, 0.07)
	var floor_m := MeshInstance3D.new()
	var pm := PlaneMesh.new(); pm.size = Vector2(40, 30)
	floor_m.mesh = pm
	var fm := StandardMaterial3D.new(); fm.albedo_color = Color(0.36, 0.33, 0.3)
	floor_m.material_override = fm
	root3.add_child(floor_m)
	# A back wall (a ledge) for stalactites to hang from.
	var wall := MeshInstance3D.new()
	var bm := BoxMesh.new(); bm.size = Vector3(26, 2.4, 2.5)
	wall.mesh = bm
	wall.position = Vector3(0, 1.2, -4.2)
	wall.material_override = mat_for("cave_boulder1", 4)
	root3.add_child(wall)
	# Sprites for reference, left.
	var names := ["cave_stalagmite1", "cave_stalagmite2", "cave_spike1", "cave_crystal_purple", "cave_crystal_green", "cave_boulder2"]
	for i in names.size():
		var tex: Texture2D = load("res://assets/cave/%s.png" % names[i])
		var spr := Sprite3D.new()
		spr.texture = tex; spr.pixel_size = PX; spr.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		spr.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST; spr.centered = false
		spr.offset = Vector2(-tex.get_width() / 2.0, 0); spr.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		spr.position = Vector3(-5.0 + i * 2.0, 0, 4.6)
		root3.add_child(spr)
	var add := func(mesh: Mesh, m: Material, at: Vector3, flip := false):
		var mi := MeshInstance3D.new()
		mi.mesh = mesh; mi.material_override = m; mi.position = at
		if flip: mi.rotation.x = PI
		mi.rotation.y = rng.randf() * TAU
		root3.add_child(mi)
	var sm1 := mat_for("cave_stalagmite1", 4)
	var sm2 := mat_for("cave_stalagmite2", 4)
	# Stalagmite groups: one tall, a couple short beside it.
	for g in 3:
		var base := Vector3(-4.5 + g * 2.6, 0, 0.2 + (g % 2) * 1.4)
		var m := sm1 if g % 2 == 0 else sm2
		add.call(cone_mesh(rng, 0.42, rng.randf_range(1.8, 2.6)), m, base)
		add.call(cone_mesh(rng, 0.25, rng.randf_range(0.8, 1.2)), m, base + Vector3(0.6, 0, 0.3))
		add.call(cone_mesh(rng, 0.18, rng.randf_range(0.4, 0.7)), m, base + Vector3(-0.45, 0, 0.45))
	# Stalactites hanging off the ledge's front edge.
	for k in 14:
		var x := -9.0 + k * 1.4 + rng.randf_range(-0.3, 0.3)
		var hh := rng.randf_range(0.6, 1.6)
		add.call(cone_mesh(rng, rng.randf_range(0.16, 0.3), hh, 6, 5, 0.15, 0.05), sm1, Vector3(x, 2.4, -2.9 + rng.randf_range(0, 0.15)), true)
	# Spikes: sharper, darker shards in a cluster.
	var spm := mat_for("cave_spike1", 1)
	for k in 5:
		add.call(cone_mesh(rng, 0.14, rng.randf_range(0.6, 1.3), 5, 3, 0.05, 0.35), spm, Vector3(3.6 + rng.randf_range(-0.5, 0.5), 0, 0.6 + rng.randf_range(-0.4, 0.4)))
	crystal_cluster(root3, rng, Vector3(6.0, 0, 0.0), Color(0.8, 0.5, 1))
	crystal_cluster(root3, rng, Vector3(7.8, 0, 1.9), Color(0.45, 1, 0.55))
	# A boulder pile.
	var bmat := mat_for("cave_boulder2", 4)
	add.call(rock_mesh(rng, 1.6, 1.0, "boulder"), bmat, Vector3(-7.2, 0, 1.6))
	add.call(rock_mesh(rng, 0.7, 1.0, "crag"), bmat, Vector3(-6.3, 0, 2.3))

func flat_mat(dark: Color, mid: Color, light: Color, hi: Color, pat := 0) -> ShaderMaterial:
	var m := ShaderMaterial.new(); m.shader = Shader.new(); m.shader.code = SH
	m.set_shader_parameter("c_dark", dark); m.set_shader_parameter("c_mid", mid); m.set_shader_parameter("c_light", light); m.set_shader_parameter("c_hi", hi)
	m.set_shader_parameter("pattern", pat); m.set_shader_parameter("accent", light)
	var o := ShaderMaterial.new(); o.shader = Shader.new(); o.shader.code = OUT
	o.set_shader_parameter("col", dark * 0.45)
	m.next_pass = o
	return m

## Ice cave (left) and sea cave (right), side by side.
func ice_sea_scene(root3: Node3D, rng: RandomNumberGenerator) -> void:
	for c in root3.get_children():
		if not (c is Camera3D or c is WorldEnvironment or c is DirectionalLight3D): c.queue_free()
	var add := func(mesh: Mesh, m: Material, at: Vector3, flip := false):
		var mi := MeshInstance3D.new()
		mi.mesh = mesh; mi.material_override = m; mi.position = at
		if flip: mi.rotation.x = PI
		mi.rotation.y = rng.randf() * TAU
		root3.add_child(mi)
		return mi
	# Floors and back walls.
	var ice_floor := StandardMaterial3D.new(); ice_floor.albedo_color = Color(0.72, 0.84, 0.92)
	var sea_floor := StandardMaterial3D.new(); sea_floor.albedo_color = Color(0.22, 0.27, 0.27)
	for side in [-1, 1]:
		var f := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(13, 30)
		f.mesh = pm; f.position = Vector3(side * 6.5, 0, 0)
		f.material_override = ice_floor if side < 0 else sea_floor
		root3.add_child(f)
		var w := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(13, 2.4, 2.5)
		w.mesh = bm; w.position = Vector3(side * 6.5, 1.2, -4.2)
		root3.add_child(w)
		w.material_override = flat_mat(Color(0.45, 0.6, 0.78), Color(0.62, 0.78, 0.9), Color(0.8, 0.9, 0.97), Color(0.95, 0.98, 1.0), 1) if side < 0 else flat_mat(Color(0.18, 0.22, 0.24), Color(0.28, 0.33, 0.35), Color(0.38, 0.44, 0.45), Color(0.5, 0.56, 0.55), 5)
	# Ice: icicles off the wall edge, ice spires, ice rocks with cracks.
	var icicle := flat_mat(Color(0.5, 0.68, 0.86), Color(0.7, 0.85, 0.96), Color(0.88, 0.95, 1.0), Color(1, 1, 1))
	for k in 16:
		var x := -12.2 + k * 0.78 + rng.randf_range(-0.2, 0.2)
		add.call(cone_mesh(rng, rng.randf_range(0.08, 0.18), rng.randf_range(0.5, 1.6), 6, 4, 0.08, 0.02), icicle, Vector3(x, 2.4, -2.9), true)
	for g in 3:
		var base := Vector3(-10.0 + g * 3.0, 0, 0.4 + (g % 2) * 1.5)
		add.call(cone_mesh(rng, 0.3, rng.randf_range(1.3, 2.0), 6, 4, 0.1, 0.05), icicle, base)
		add.call(cone_mesh(rng, 0.16, rng.randf_range(0.6, 0.9), 6, 3, 0.1, 0.1), icicle, base + Vector3(0.45, 0, 0.25))
	var ice_rock := mat_for_flora("rock_ice2", 1)
	add.call(rock_mesh(rng, 1.4, 1.0, "crag"), ice_rock, Vector3(-9.5, 0, 3.6))
	add.call(rock_mesh(rng, 1.0, 1.0, "boulder"), ice_rock, Vector3(-5.0, 0, 3.2))
	add.call(rock_mesh(rng, 0.5, 1.0, "crag"), ice_rock, Vector3(-4.3, 0, 3.8))
	# Sea: mossy boulders and slabs, mossy stubby stalagmites, damp dark stone.
	var mossy := flat_mat(Color(0.2, 0.24, 0.26), Color(0.32, 0.37, 0.38), Color(0.43, 0.48, 0.48), Color(0.56, 0.6, 0.58), 5)
	add.call(rock_mesh(rng, 1.8, 1.0, "boulder"), mossy, Vector3(3.0, 0, 0.6))
	add.call(rock_mesh(rng, 0.8, 1.0, "boulder"), mossy, Vector3(4.2, 0, 1.4))
	add.call(rock_mesh(rng, 2.0, 1.0, "slab"), mossy, Vector3(8.5, 0, 0.8))
	add.call(rock_mesh(rng, 1.2, 1.0, "crag"), mossy, Vector3(6.0, 0, 3.4))
	add.call(rock_mesh(rng, 0.6, 1.0, "boulder"), mossy, Vector3(6.9, 0, 3.9))
	add.call(rock_mesh(rng, 1.3, 1.0, "boulder"), mossy, Vector3(10.5, 0, 3.2))
	for g in 2:
		var base := Vector3(3.5 + g * 6.0, 0, 3.6 - g * 0.6)
		add.call(cone_mesh(rng, 0.38, rng.randf_range(1.0, 1.5)), mossy, base)
	for k in 10:
		add.call(cone_mesh(rng, rng.randf_range(0.14, 0.26), rng.randf_range(0.5, 1.2), 6, 4, 0.15, 0.05), mossy, Vector3(1.0 + k * 1.15 + rng.randf_range(-0.2, 0.2), 2.4, -2.9), true)

## Grey stone below, a crust of snow-ice on the upward faces (the moss
## pattern, recoloured).
func frozen_mat() -> ShaderMaterial:
	var m := flat_mat(Color(0.2, 0.23, 0.3), Color(0.33, 0.37, 0.45), Color(0.46, 0.5, 0.58), Color(0.6, 0.64, 0.72), 5)
	m.set_shader_parameter("m_dark", Color(0.55, 0.72, 0.9))
	m.set_shader_parameter("m_mid", Color(0.78, 0.9, 0.99))
	m.set_shader_parameter("m_light", Color(0.95, 0.98, 1.0))
	m.set_shader_parameter("moss_cut", 0.82)
	return m

func mat_for_flora(nm: String, pat: int) -> ShaderMaterial:
	var img := (load("res://assets/flora/%s.png" % nm) as Texture2D).get_image()
	if img.is_compressed(): img.decompress()
	var p := pal(img)
	var m := ShaderMaterial.new(); m.shader = Shader.new(); m.shader.code = SH
	m.set_shader_parameter("c_dark", p[1]); m.set_shader_parameter("c_mid", p[2]); m.set_shader_parameter("c_light", p[3]); m.set_shader_parameter("c_hi", p[4])
	m.set_shader_parameter("pattern", pat); m.set_shader_parameter("accent", p[5])
	var o := ShaderMaterial.new(); o.shader = Shader.new(); o.shader.code = OUT
	o.set_shader_parameter("col", p[0])
	m.next_pass = o
	return m

## Variant catalogue: each prop type down a column, three takes across.
func put(root3: Node3D, rng: RandomNumberGenerator, mesh: Mesh, m: Material, at: Vector3, flip := false) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh; mi.material_override = m; mi.position = at
	if flip: mi.rotation.x = PI
	mi.rotation.y = rng.randf() * TAU
	root3.add_child(mi)

func ledge(root3: Node3D, at: Vector3, w: float, m: Material) -> void:
	var b := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(w, 0.6, 1.0)
	b.mesh = bm; b.material_override = m; b.position = at + Vector3(0, 0.3, -0.5)
	root3.add_child(b)

func prop(root3: Node3D, rng: RandomNumberGenerator, kind: String, v: int, at: Vector3, mats: Dictionary) -> void:
	var m: Material = mats.get(kind, mats.get("stone"))
	match kind:
		"stalagmite":
			if v == 0:
				put(root3, rng, cone_mesh(rng, 0.45, 2.4), m, at)
			elif v == 1:   # twin spires grown together
				put(root3, rng, cone_mesh(rng, 0.38, 2.0), m, at + Vector3(-0.2, 0, 0))
				put(root3, rng, cone_mesh(rng, 0.32, 1.5), m, at + Vector3(0.25, 0, 0.1))
				put(root3, rng, cone_mesh(rng, 0.15, 0.5), m, at + Vector3(0.2, 0, 0.45))
			else:          # broad stubby mound with ledges
				put(root3, rng, cone_mesh(rng, 0.7, 1.1, 8, 5, 0.3, 0.05), m, at)
				put(root3, rng, cone_mesh(rng, 0.2, 0.5), m, at + Vector3(0.6, 0, 0.3))
		"stalactite", "icicle":
			ledge(root3, at + Vector3(0, 2.0, 0), 2.2, mats.get("ledge"))
			var thin := kind == "icicle"
			var top := at + Vector3(0, 2.0, 0)
			if v == 0:
				put(root3, rng, cone_mesh(rng, 0.2 if thin else 0.3, 1.7, 6, 5, 0.1, 0.03), m, top, true)
			elif v == 1:
				for k in 3: put(root3, rng, cone_mesh(rng, 0.14 if thin else 0.22, rng.randf_range(0.7, 1.5), 6, 4, 0.12, 0.04), m, top + Vector3(-0.35 + k * 0.35, 0, rng.randf_range(-0.1, 0.1)), true)
			else:          # a curtain / fringe
				for k in 8: put(root3, rng, cone_mesh(rng, 0.08 if thin else 0.12, rng.randf_range(0.3, 1.0), 5, 3, 0.1, 0.02), m, top + Vector3(-0.9 + k * 0.26, 0, 0), true)
		"spike":
			if v == 0:
				for k in 3: put(root3, rng, cone_mesh(rng, 0.14, rng.randf_range(0.7, 1.3), 5, 3, 0.05, 0.35), m, at + Vector3(rng.randf_range(-0.3, 0.3), 0, rng.randf_range(-0.3, 0.3)))
			elif v == 1:
				put(root3, rng, cone_mesh(rng, 0.28, 1.9, 5, 3, 0.05, 0.25), m, at)
			else:
				for k in 6:
					var an := TAU * k / 6.0
					put(root3, rng, cone_mesh(rng, 0.09, rng.randf_range(0.5, 1.0), 4, 3, 0.05, 0.5), m, at + Vector3(cos(an), 0, sin(an)) * 0.25)
		"crystal_purple", "crystal_green":
			var col: Color = Color(0.8, 0.5, 1) if kind == "crystal_purple" else Color(0.45, 1, 0.55)
			if v == 0:
				crystal_cluster(root3, rng, at, col)
			elif v == 1:   # one big gem with a couple at its foot
				var gm := gem_mat(col)
				put(root3, rng, crystal_mesh(0.3, 2.0, Vector3(0.12, 0, 0.05)), gm, at)
				put(root3, rng, crystal_mesh(0.13, 0.7, Vector3(0, 0, 0.6)), gm, at + Vector3(0.35, 0, 0.15))
				put(root3, rng, crystal_mesh(0.1, 0.5, Vector3(0.5, 0, 0)), gm, at + Vector3(-0.3, 0, 0.25))
				var l := OmniLight3D.new(); l.light_color = col; l.omni_range = 3.0; l.light_energy = 1.4; l.position = at + Vector3(0, 1, 0)
				root3.add_child(l)
			else:          # a geode: a broken rock bowl full of small points
				var gm2 := gem_mat(col)
				for k in 7:
					var an := TAU * k / 7.0
					put(root3, rng, rock_mesh(rng, 0.5, 1.0, "crag"), mats["stone"], at + Vector3(cos(an), 0, sin(an)) * 0.55)
				for k in 9:
					put(root3, rng, crystal_mesh(0.08, rng.randf_range(0.3, 0.6), Vector3(rng.randf_range(-0.3, 0.3), 0, rng.randf_range(-0.3, 0.3))), gm2, at + Vector3(rng.randf_range(-0.3, 0.3), 0, rng.randf_range(-0.3, 0.3)))
				var l2 := OmniLight3D.new(); l2.light_color = col; l2.omni_range = 3.0; l2.light_energy = 1.4; l2.position = at + Vector3(0, 1, 0)
				root3.add_child(l2)
		"ice_spire":
			if v == 0:
				put(root3, rng, cone_mesh(rng, 0.35, 2.0, 6, 4, 0.1, 0.05), m, at)
			elif v == 1:
				for k in 4: put(root3, rng, cone_mesh(rng, rng.randf_range(0.15, 0.3), rng.randf_range(0.7, 1.7), 6, 3, 0.08, 0.3), m, at + Vector3(rng.randf_range(-0.35, 0.35), 0, rng.randf_range(-0.35, 0.35)))
			else:          # a frozen boulder: dark stone, ice crusted over its top, a few icy points
				var bm2 := rock_mesh(rng, 1.5, 1.0, "boulder")
				put(root3, rng, bm2, mats["frozen"], at)
				var gm3 := gem_mat(Color(0.62, 0.82, 1.0))
				for k in 3:
					var an := PI * 0.3 + k * 0.5 + rng.randf_range(-0.1, 0.1)
					put(root3, rng, crystal_mesh(rng.randf_range(0.08, 0.12), rng.randf_range(0.35, 0.6), Vector3(sin(an), 0, -cos(an)) * 0.9), gm3, at + Vector3(cos(an), 0, sin(an)) * 0.85)
		"mossy":
			if v == 0: put(root3, rng, rock_mesh(rng, 1.7, 1.0, "boulder"), m, at)
			elif v == 1: put(root3, rng, rock_mesh(rng, 2.0, 1.0, "slab"), m, at)
			else:
				put(root3, rng, rock_mesh(rng, 1.1, 1.0, "boulder"), m, at)
				put(root3, rng, rock_mesh(rng, 0.6, 1.0, "crag"), m, at + Vector3(0.7, 0, 0.3))
				put(root3, rng, rock_mesh(rng, 0.4, 1.0, "boulder"), m, at + Vector3(-0.6, 0, 0.5))
		"mossy_drip":
			if v == 0: put(root3, rng, cone_mesh(rng, 0.45, 1.3), m, at)
			elif v == 1:
				put(root3, rng, cone_mesh(rng, 0.35, 1.2), m, at + Vector3(-0.2, 0, 0))
				put(root3, rng, cone_mesh(rng, 0.28, 0.9), m, at + Vector3(0.25, 0, 0.15))
			else:
				put(root3, rng, cone_mesh(rng, 0.6, 0.8, 8, 4, 0.3, 0.05), m, at)
				put(root3, rng, rock_mesh(rng, 0.5, 1.0, "boulder"), m, at + Vector3(0.6, 0, 0.3))

func catalogue(root3: Node3D, rng: RandomNumberGenerator, kinds: Array, mats: Dictionary, floor_col: Color) -> void:
	for c in root3.get_children():
		if not (c is Camera3D or c is WorldEnvironment or c is DirectionalLight3D): c.queue_free()
	var f := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(40, 30)
	f.mesh = pm
	var fm := StandardMaterial3D.new(); fm.albedo_color = floor_col
	f.material_override = fm
	root3.add_child(f)
	for col in kinds.size():
		for v in 3:
			prop(root3, rng, kinds[col], v, Vector3((col - (kinds.size() - 1) / 2.0) * 3.4, 0, -2.6 + v * 3.0), mats)

func _init() -> void:
	await process_frame
	var root3 := Node3D.new()
	get_root().add_child(root3)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.55, 0.75, 0.9)
	env.environment.ambient_light_color = Color(1, 1, 1)
	env.environment.ambient_light_energy = 0.6
	root3.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-58, -30, 0)
	sun.light_energy = 0.9
	sun.shadow_enabled = true
	root3.add_child(sun)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new(); pm.size = Vector2(60, 30)
	ground.mesh = pm
	var gm := StandardMaterial3D.new(); gm.albedo_color = Color(0.45, 0.66, 0.32)
	ground.material_override = gm
	root3.add_child(ground)
	var rng := RandomNumberGenerator.new(); rng.seed = 7
	for i in NAMES.size():
		var nm: String = NAMES[i]
		var path := "res://assets/cave/%s.png" % nm.trim_prefix("cave:") if nm.begins_with("cave:") else "res://assets/flora/%s.png" % nm
		var tex: Texture2D = load(path)
		var img := tex.get_image()
		if img.is_compressed(): img.decompress()
		var x := (i - (NAMES.size() - 1) / 2.0) * 2.4
		var spr := Sprite3D.new()
		spr.texture = tex; spr.pixel_size = PX; spr.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		spr.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST; spr.centered = false
		spr.offset = Vector2(-tex.get_width() / 2.0, 0)
		spr.position = Vector3(x, 0, -2.2); spr.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		root3.add_child(spr)
		var p := pal(img)
		var w := tex.get_width() * PX * 0.8
		var h := tex.get_height() * PX * 0.75
		var detail: bool = nm in ["rock_ice2", "rock_volcano1", "badlands_rock1", "ash_rock1", "salt_rock1", "rock1_color"]
		var parts: Array = []
		parts.append([Vector3(0, 0, 0.6), w, "crag" if nm in ["rock_ice2", "rock_volcano1", "ash_rock1"] else "boulder"])
		parts.append([Vector3(0, 0, 2.6), w * 1.1, "slab" if not nm in ["rock_ice2"] else "crag"])
		parts.append([Vector3(-0.25, 0, 4.6), w * 0.8, "boulder"])
		parts.append([Vector3(0.55, 0, 4.9), w * 0.4, "crag"])
		parts.append([Vector3(0.3, 0, 4.1), w * 0.3, "boulder"])
		if nm == "rock4":
			parts = []
			for row in 3:
				for k in 4 + row: parts.append([Vector3(rng.randf_range(-0.7, 0.7), 0, row * 2.0 + 0.6 + rng.randf_range(-0.5, 0.5)), rng.randf_range(0.2, 0.45), "boulder"])
		for part in parts:
			var mi := MeshInstance3D.new()
			mi.mesh = rock_mesh(rng, part[1], h, part[2])
			var m := ShaderMaterial.new(); m.shader = Shader.new(); m.shader.code = SH
			var pat: int = {"rock_ice2": 1, "salt_rock1": 1, "rock_volcano1": 2, "ash_rock1": 2, "rock1_color": 3, "badlands_rock1": 4, "cave:cave_boulder1": 4}.get(nm, 0)
			m.set_shader_parameter("pattern", pat)
			m.set_shader_parameter("accent", p[5])
			m.set_shader_parameter("c_dark", p[1]); m.set_shader_parameter("c_mid", p[2]); m.set_shader_parameter("c_light", p[3]); m.set_shader_parameter("c_hi", p[4])
			var o := ShaderMaterial.new(); o.shader = Shader.new(); o.shader.code = OUT
			o.set_shader_parameter("col", p[0])
			m.next_pass = o
			mi.material_override = m
			mi.position = Vector3(x, 0, 0.0) + part[0]
			mi.rotation.y = rng.randf() * TAU
			root3.add_child(mi)
	var cam := Camera3D.new()
	cam.fov = 38.0
	root3.add_child(cam)
	for yaw in [0.0, 0.9]:
		var off := Vector3(0, 15.0, 13.0).rotated(Vector3.UP, yaw) * 0.75
		cam.look_at_from_position(off + Vector3(0, 0, 1.5), Vector3(0, 0, 1.5))
		for k in 8: await process_frame
		var shot := get_root().get_texture().get_image()
		shot.save_png(OS.get_environment("OUT") + "_%d.png" % int(yaw * 10))
	cave_scene(root3, rng)
	for k in 6: await process_frame
	cam.look_at_from_position(Vector3(0, 13.0, 14.0), Vector3(0, 0.5, 0.8))
	for k in 8: await process_frame
	get_root().get_texture().get_image().save_png(OS.get_environment("OUT") + "_cave.png")
	cam.look_at_from_position(Vector3(0, 15.0, 13.0).rotated(Vector3.UP, 0.8) * 0.85, Vector3(0, 0.5, 0.8))
	for k in 8: await process_frame
	get_root().get_texture().get_image().save_png(OS.get_environment("OUT") + "_cave2.png")
	var stone := mat_for("cave_boulder1", 4)
	var ice := flat_mat(Color(0.5, 0.68, 0.86), Color(0.7, 0.85, 0.96), Color(0.88, 0.95, 1.0), Color(1, 1, 1))
	var mossy := flat_mat(Color(0.2, 0.24, 0.26), Color(0.32, 0.37, 0.38), Color(0.43, 0.48, 0.48), Color(0.56, 0.6, 0.58), 5)
	var mats := {"stone": stone, "ledge": stone, "stalagmite": mat_for("cave_stalagmite1", 4), "stalactite": mat_for("cave_stalagmite2", 4), "spike": mat_for("cave_spike1", 1)}
	catalogue(root3, rng, ["stalagmite", "stalactite", "spike", "crystal_purple", "crystal_green"], mats, Color(0.36, 0.33, 0.3))
	for k in 6: await process_frame
	cam.look_at_from_position(Vector3(0, 14.0, 15.0), Vector3(0, 0.6, 0.4))
	for k in 8: await process_frame
	get_root().get_texture().get_image().save_png(OS.get_environment("OUT") + "_varcave.png")
	var mats2 := {"stone": stone, "ledge": flat_mat(Color(0.45, 0.6, 0.78), Color(0.62, 0.78, 0.9), Color(0.8, 0.9, 0.97), Color(0.95, 0.98, 1.0), 1), "icicle": ice, "ice_spire": ice, "ice_rock": mat_for_flora("rock_ice2", 1), "frozen": frozen_mat(), "ice_block": flat_mat(Color(0.22, 0.42, 0.7), Color(0.42, 0.65, 0.88), Color(0.68, 0.85, 0.98), Color(0.92, 0.97, 1.0), 1), "mossy": mossy, "mossy_drip": mossy}
	catalogue(root3, rng, ["icicle", "ice_spire", "mossy", "mossy_drip"], mats2, Color(0.42, 0.45, 0.48))
	for k in 6: await process_frame
	cam.look_at_from_position(Vector3(-1.7, 7.0, 9.0), Vector3(-1.7, 0.4, 2.6))
	for k in 8: await process_frame
	get_root().get_texture().get_image().save_png(OS.get_environment("OUT") + "_iceblock.png")
	for k in 6: await process_frame
	cam.look_at_from_position(Vector3(0, 13.0, 14.0), Vector3(0, 0.6, 0.4))
	for k in 8: await process_frame
	get_root().get_texture().get_image().save_png(OS.get_environment("OUT") + "_varicesea.png")
	ice_sea_scene(root3, rng)
	for k in 6: await process_frame
	cam.look_at_from_position(Vector3(0, 13.0, 14.0), Vector3(0, 0.5, 0.8))
	for k in 8: await process_frame
	get_root().get_texture().get_image().save_png(OS.get_environment("OUT") + "_icesea.png")
	quit()
