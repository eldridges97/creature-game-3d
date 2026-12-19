class_name Props3D
## 3D rocks, boulders and cave props (replacing their flat sprites): low-poly
## shapes built once from a seed, coloured by shaders/prop.gdshader from a
## palette spec. Designs from the approved mock-ups (tools/prop_mock.gd).

const PX := 1.5 / 16.0

static var _meshes := {}   # key -> ArrayMesh
static var _mats := {}     # key -> ShaderMaterial

# ---------------------------------------------------------------- palettes

const LICHEN := [Color(0.42, 0.45, 0.2), Color(0.6, 0.62, 0.28), Color(0.76, 0.76, 0.38)]
const MOSS := [Color(0.13, 0.22, 0.13), Color(0.22, 0.35, 0.18), Color(0.34, 0.48, 0.24)]
const SNOWC := [Color(0.62, 0.74, 0.88), Color(0.84, 0.92, 0.99), Color(0.97, 0.99, 1.0)]
const SALTC := [Color(0.78, 0.76, 0.72), Color(0.9, 0.89, 0.86), Color(1.0, 1.0, 0.98)]

## [dark, mid, light, hi, pattern, accent, moss colours, moss_cut, glowing cracks]
const BIOMES := {
	"Meadow": [Color(0.3, 0.31, 0.33), Color(0.48, 0.49, 0.5), Color(0.62, 0.63, 0.63), Color(0.76, 0.77, 0.76), 5, null, LICHEN, 0.86],
	"Forest": [Color(0.24, 0.25, 0.24), Color(0.38, 0.39, 0.37), Color(0.5, 0.51, 0.48), Color(0.62, 0.63, 0.6), 5, null, MOSS, 0.45],
	"River": [Color(0.2, 0.22, 0.24), Color(0.34, 0.37, 0.39), Color(0.48, 0.51, 0.52), Color(0.64, 0.66, 0.66), 3, null, MOSS, 0.7],   # wet, moss on top
	"Beach": [Color(0.5, 0.47, 0.42), Color(0.66, 0.63, 0.57), Color(0.79, 0.76, 0.7), Color(0.9, 0.88, 0.83), 2],
	"Desert": [Color(0.6, 0.42, 0.25), Color(0.78, 0.58, 0.36), Color(0.88, 0.7, 0.47), Color(0.95, 0.82, 0.6), 4],
	"Badlands": [Color(0.45, 0.2, 0.13), Color(0.66, 0.32, 0.2), Color(0.8, 0.45, 0.28), Color(0.9, 0.6, 0.4), 4],
	"Savanna": [Color(0.45, 0.36, 0.25), Color(0.62, 0.5, 0.35), Color(0.75, 0.63, 0.45), Color(0.86, 0.76, 0.58), 1, Color(0.8, 0.7, 0.5)],
	"Volcanic": [Color(0.1, 0.09, 0.1), Color(0.2, 0.19, 0.2), Color(0.3, 0.28, 0.29), Color(0.42, 0.4, 0.4), 2],
	"Snow": [Color(0.27, 0.3, 0.37), Color(0.4, 0.44, 0.52), Color(0.52, 0.56, 0.64), Color(0.64, 0.68, 0.75), 5, null, SNOWC, 0.5],
	"Swamp": [Color(0.15, 0.16, 0.13), Color(0.24, 0.25, 0.2), Color(0.33, 0.34, 0.27), Color(0.42, 0.43, 0.35), 5, null, [Color(0.1, 0.18, 0.1), Color(0.18, 0.28, 0.13), Color(0.27, 0.38, 0.17)], 0.3],
	"Alpine": [Color(0.33, 0.34, 0.38), Color(0.5, 0.51, 0.55), Color(0.64, 0.65, 0.68), Color(0.8, 0.81, 0.84), 1, Color(0.7, 0.72, 0.78)],
	"Haunted": [Color(0.16, 0.13, 0.19), Color(0.27, 0.23, 0.31), Color(0.37, 0.33, 0.42), Color(0.48, 0.44, 0.54), 1, Color(0.55, 0.4, 0.7), null, 0.6, true],
	"Salt": [Color(0.5, 0.48, 0.45), Color(0.66, 0.64, 0.6), Color(0.78, 0.76, 0.72), Color(0.88, 0.87, 0.84), 5, null, SALTC, 0.55],
}
## Cave kinds (Cave.KIND order): ROCK, DEEP, SEA, CRYSTAL, ICE, STORM, MAGMA.
const CAVES := [
	[Color(0.26, 0.24, 0.22), Color(0.42, 0.39, 0.35), Color(0.56, 0.52, 0.47), Color(0.68, 0.64, 0.58), 4],
	[Color(0.12, 0.12, 0.15), Color(0.22, 0.22, 0.27), Color(0.32, 0.32, 0.38), Color(0.44, 0.44, 0.5), 1, Color(0.5, 0.5, 0.6)],
	[Color(0.2, 0.24, 0.26), Color(0.32, 0.37, 0.38), Color(0.43, 0.48, 0.48), Color(0.56, 0.6, 0.58), 5, null, MOSS, 0.5],
	[Color(0.24, 0.2, 0.26), Color(0.38, 0.33, 0.4), Color(0.5, 0.45, 0.52), Color(0.62, 0.57, 0.64), 3, Color(0.85, 0.55, 1.0)],
	[Color(0.27, 0.3, 0.37), Color(0.4, 0.44, 0.52), Color(0.52, 0.56, 0.64), Color(0.64, 0.68, 0.75), 5, null, SNOWC, 0.4],
	[Color(0.16, 0.17, 0.22), Color(0.27, 0.28, 0.34), Color(0.37, 0.38, 0.45), Color(0.5, 0.51, 0.58), 1, Color(1.0, 0.92, 0.35), null, 0.6, true],
	[Color(0.09, 0.07, 0.07), Color(0.18, 0.14, 0.13), Color(0.27, 0.21, 0.19), Color(0.38, 0.3, 0.27), 1, Color(1.0, 0.45, 0.08), null, 0.6, true],
]
const ICE := [Color(0.5, 0.68, 0.86), Color(0.7, 0.85, 0.96), Color(0.88, 0.95, 1.0), Color(1, 1, 1), 0]
const ICE_BLOCK := [Color(0.22, 0.42, 0.7), Color(0.42, 0.65, 0.88), Color(0.68, 0.85, 0.98), Color(0.92, 0.97, 1.0), 1]
const FROZEN := [Color(0.2, 0.23, 0.3), Color(0.33, 0.37, 0.45), Color(0.46, 0.5, 0.58), Color(0.6, 0.64, 0.72), 5, null, [Color(0.55, 0.72, 0.9), Color(0.78, 0.9, 0.99), Color(0.95, 0.98, 1.0)], 0.82]
const MOSSY := [Color(0.2, 0.24, 0.26), Color(0.32, 0.37, 0.38), Color(0.43, 0.48, 0.48), Color(0.56, 0.6, 0.58), 5, null, MOSS, 0.6]

## Overworld rock sprites and the pattern each one's 3D rocks take.
const ROCKS := {"rock1_color": 3, "rock4": 0, "rock_ice2": 1, "rock_volcano1": 2, "badlands_rock1": 4,
	"ash_rock1": 2, "salt_rock1": 1}
const GEMS := {"purple": Color(0.8, 0.5, 1), "green": Color(0.45, 1, 0.55), "red": Color(1, 0.45, 0.4), "yellow": Color(1, 0.9, 0.4)}

## Biome boulder set for a painted ground kind ("" none).
static func biome_of(g: int) -> String:
	match g:
		IslandGen.G.MEADOW, IslandGen.G.TALL: return "Meadow"
		IslandGen.G.FLOOR, IslandGen.G.TAIGA: return "Forest"
		IslandGen.G.SAND: return "Beach"
		IslandGen.G.DESERT: return "Desert"
		IslandGen.G.BADLANDS: return "Badlands"
		IslandGen.G.SAVANNA, IslandGen.G.DIRT: return "Savanna"
		IslandGen.G.VOLCANO, IslandGen.G.ASH: return "Volcanic"
		IslandGen.G.SNOW, IslandGen.G.ICE: return "Snow"
		IslandGen.G.SWAMP_MUD, IslandGen.G.SWAMP_GRASS, IslandGen.G.MUDFLAT: return "Swamp"
		IslandGen.G.ALPINE: return "Alpine"
		IslandGen.G.HAUNTED: return "Haunted"
		IslandGen.G.SALT: return "Salt"
	return ""

# ---------------------------------------------------------------- materials

static func spec_mat(key: String, sp: Array, gem := false) -> ShaderMaterial:
	if _mats.has(key): return _mats[key]
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/prop.gdshader")
	m.set_shader_parameter("c_dark", sp[0]); m.set_shader_parameter("c_mid", sp[1])
	m.set_shader_parameter("c_light", sp[2]); m.set_shader_parameter("c_hi", sp[3])
	m.set_shader_parameter("pattern", sp[4])
	m.set_shader_parameter("accent", sp[5] if sp.size() > 5 and sp[5] != null else sp[2])
	if sp.size() > 6 and sp[6] != null:
		m.set_shader_parameter("m_dark", sp[6][0]); m.set_shader_parameter("m_mid", sp[6][1]); m.set_shader_parameter("m_light", sp[6][2])
	if sp.size() > 7: m.set_shader_parameter("moss_cut", sp[7])
	if sp.size() > 8: m.set_shader_parameter("crack_glow", sp[8])
	m.set_shader_parameter("gem", gem)
	if gem: m.set_shader_parameter("winter_snow", false)
	var o := ShaderMaterial.new()
	o.shader = load("res://shaders/prop_outline.gdshader")
	o.set_shader_parameter("col", (sp[0] as Color) * (0.3 if gem else 0.45))
	m.next_pass = o
	_mats[key] = m
	return m

## A palette from a sprite (darkest outline, bands at its quantiles).
static func sprite_spec(path: String, pattern: int) -> Array:
	var tex: Texture2D = load(path)
	if tex == null: return [Color(0.3, 0.3, 0.3), Color(0.45, 0.45, 0.45), Color(0.6, 0.6, 0.6), Color(0.75, 0.75, 0.75), pattern]
	var img := tex.get_image()
	if img.is_compressed(): img.decompress()
	var cols: Array = []
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			if c.a > 0.5: cols.append(c)
	cols.sort_custom(func(a, b): return a.get_luminance() < b.get_luminance())
	var q := func(f: float) -> Color: return cols[clampi(int(f * cols.size()), 0, cols.size() - 1)]
	var acc: Color = cols[cols.size() - 1]
	for c in cols:
		if c.get_luminance() > 0.35 and c.s > acc.s: acc = c
	return [q.call(0.12), q.call(0.38), q.call(0.62), q.call(0.86), pattern, acc]

static func rock_mat(name: String) -> ShaderMaterial:
	return spec_mat("rock:" + name, sprite_spec("res://assets/flora/%s.png" % name, ROCKS.get(name, 0)))

static func biome_mat(b: String) -> ShaderMaterial:
	return spec_mat("biome:" + b, BIOMES[b])

static func cave_mat(kind: int) -> ShaderMaterial:
	return spec_mat("cave:%d" % kind, CAVES[clampi(kind, 0, CAVES.size() - 1)])

static func gem_mat(col: Color) -> ShaderMaterial:
	return spec_mat("gem:" + col.to_html(), [col * 0.5, col * 0.78, col.lerp(Color.WHITE, 0.25), col.lerp(Color.WHITE, 0.75), 0], true)

# ---------------------------------------------------------------- meshes

## Icosphere (one split) pushed about by noise, flat-shaded facets; base
## flat and sunk a little. Shapes: boulder, slab, crag, push, block.
static func _rock_st(st: SurfaceTool, rng: RandomNumberGenerator, w: float, shape: String, xf := Transform3D.IDENTITY, fine := true) -> void:
	var t := (1.0 + sqrt(5.0)) / 2.0
	var v: Array[Vector3] = [Vector3(-1,t,0),Vector3(1,t,0),Vector3(-1,-t,0),Vector3(1,-t,0),Vector3(0,-1,t),Vector3(0,1,t),Vector3(0,-1,-t),Vector3(0,1,-t),Vector3(t,0,-1),Vector3(t,0,1),Vector3(-t,0,-1),Vector3(-t,0,1)]
	var f: Array = [[0,11,5],[0,5,1],[0,1,7],[0,7,10],[0,10,11],[1,5,9],[5,11,4],[11,10,2],[10,7,6],[7,1,8],[3,9,4],[3,4,2],[3,2,6],[3,6,8],[3,8,9],[4,9,5],[2,4,11],[6,2,10],[8,6,7],[9,8,1]]
	var mid := {}
	var f2: Array = []
	for tri in (f if fine else []):
		var m: Array = []
		for e in 3:
			var a: int = tri[e]
			var b: int = tri[(e + 1) % 3]
			var key := Vector2i(mini(a, b), maxi(a, b))
			if not mid.has(key):
				mid[key] = v.size()
				v.append((v[a] + v[b]) * 0.5)
			m.append(mid[key])
		f2.append([tri[0], m[0], m[2]]); f2.append([tri[1], m[1], m[0]]); f2.append([tri[2], m[2], m[1]]); f2.append([m[0], m[1], m[2]])
	if not fine: f2 = f   # 20 faces: angular, cheap (terrain v2 crags)
	var n := FastNoiseLite.new()
	n.seed = rng.randi()
	n.frequency = 1.3
	var sq := Vector3(rng.randf_range(0.85, 1.15), 1.0, rng.randf_range(0.8, 1.1))
	var amp := 0.38
	var tall := 0.42
	match shape:
		"slab":
			sq.x *= 1.35; amp = 0.25; tall = 0.24
		"crag":
			amp = 0.5; tall = 0.7; n.frequency = 1.9
		"push":
			amp = 0.14; tall = 0.8; n.frequency = 0.9
		"block":
			amp = 0.15; tall = 0.85; n.frequency = 0.8
	for i in v.size():
		var p := v[i].normalized()
		p *= 1.0 + amp * n.get_noise_3dv(p * 2.0)
		if shape == "crag" and p.y > 0.0: p.y *= 1.0 + 0.6 * p.y
		if shape == "block":
			p = p.lerp(p / maxf(absf(p.x), maxf(absf(p.y), absf(p.z))) * 0.8, 0.85)
			if p.y > 0.55: p.y = 0.55 + (p.y - 0.55) * 0.15
		if p.y < -0.2: p.y = -0.2 - (p.y + 0.2) * 0.15
		v[i] = Vector3(p.x * w * 0.5 * sq.x, (p.y + 0.2) * w * tall, p.z * w * 0.5 * sq.z)
	var ctr := Vector3.ZERO
	for q in v: ctr += q
	ctr /= v.size()
	for tri in f2:
		var a: Vector3 = v[tri[0]]
		var b: Vector3 = v[tri[1]]
		var c: Vector3 = v[tri[2]]
		_face(st, a, b, c, ctr, xf)

static func _face(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, ctr: Vector3, xf: Transform3D) -> void:
	var nn := (b - a).cross(c - a).normalized()
	if nn.dot((a + b + c) / 3.0 - ctr) < 0:
		nn = -nn
		var tmp := b
		b = c
		c = tmp
	var nb := xf.basis.orthonormalized()
	for q in [a, c, b]:
		st.set_normal(nb * nn)
		st.add_vertex(xf * q)

## A spire of jittered rings narrowing to a tip (stalagmites, icicles).
static func _cone_st(st: SurfaceTool, rng: RandomNumberGenerator, r: float, h: float, sides := 7, rings := 6, jit := 0.18, bend := 0.15, xf := Transform3D.IDENTITY) -> void:
	var pts: Array = []
	var lean := Vector2(rng.randf_range(-bend, bend), rng.randf_range(-bend, bend))
	for k in rings:
		var tt := float(k) / rings
		var rr := r * pow(1.0 - tt, 1.25) * (1.0 + (rng.randf_range(-jit, jit) if k > 0 else 0.0))
		if k > 0 and k % 2 == 0: rr *= 1.0 + jit * 0.8
		var ring: Array = []
		var tw := rng.randf() * 0.4
		for sd in sides:
			var an := TAU * sd / sides + tw
			var j2 := 1.0 + rng.randf_range(-jit, jit)
			ring.append(Vector3(cos(an) * rr * j2 + lean.x * tt * tt * h, tt * h, sin(an) * rr * j2 + lean.y * tt * tt * h))
		pts.append(ring)
	var tip := Vector3(lean.x * h, h, lean.y * h)
	for k in rings - 1:
		for sd in sides:
			var a0: Vector3 = pts[k][sd]
			var a1: Vector3 = pts[k][(sd + 1) % sides]
			var b0: Vector3 = pts[k + 1][sd]
			var b1: Vector3 = pts[k + 1][(sd + 1) % sides]
			var c0 := Vector3(lean.x * a0.y / maxf(h, 0.01) * a0.y, a0.y, lean.y * a0.y / maxf(h, 0.01) * a0.y)
			_face(st, a0, a1, b1, c0, xf)
			_face(st, a0, b1, b0, c0, xf)
	for sd in sides:
		var a0: Vector3 = pts[rings - 1][sd]
		_face(st, a0, pts[rings - 1][(sd + 1) % sides], tip, Vector3(lean.x * a0.y, a0.y, lean.y * a0.y), xf)

## A six-sided crystal with a pointed cap, tilted by `tilt` (axis * angle).
static func _crystal_st(st: SurfaceTool, r: float, h: float, tilt: Vector3, xf := Transform3D.IDENTITY) -> void:
	var b := Basis(tilt.normalized(), tilt.length()) if tilt.length() > 0.001 else Basis()
	var lo: Array = []
	var hi: Array = []
	var body := h - r * 1.3
	for k in 6:
		var an := TAU * k / 6.0
		lo.append(b * Vector3(cos(an) * r, -0.15, sin(an) * r))
		hi.append(b * Vector3(cos(an) * r, body, sin(an) * r))
	var tip := b * Vector3(0, h, 0)
	var ctr := b * Vector3(0, h * 0.4, 0)
	for k in 6:
		var k2 := (k + 1) % 6
		_face(st, lo[k], lo[k2], hi[k2], ctr, xf)
		_face(st, lo[k], hi[k2], hi[k], ctr, xf)
		_face(st, hi[k], hi[k2], tip, ctr, xf)

static func _commit(st: SurfaceTool) -> ArrayMesh:
	return st.commit()

static func _new_st() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st

static func _rng(key: String) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = hash(key)
	return r

## Rock shape v (0-2) of a given width: the three approved shapes per type.
static func rock(name: String, v: int) -> ArrayMesh:
	var key := "rock:%s:%d" % [name, v]
	if _meshes.has(key): return _meshes[key]
	var rng := _rng(key)
	var st := _new_st()
	var w := 1.6
	if name == "rock4":   # scattered pebbles: a little cluster
		for k in 4 + v:
			_rock_st(st, rng, rng.randf_range(0.3, 0.6), "boulder", Transform3D(Basis(), Vector3(rng.randf_range(-0.7, 0.7), 0, rng.randf_range(-0.55, 0.55))))
	else:
		var tall: bool = name in ["rock_ice2", "rock_volcano1", "ash_rock1"]
		match v:
			0: _rock_st(st, rng, w, "crag" if tall else "boulder")
			1: _rock_st(st, rng, w * 1.1, "slab" if name != "rock_ice2" else "crag")
			_:
				_rock_st(st, rng, w * 0.8, "boulder", Transform3D(Basis(), Vector3(-0.2, 0, 0.1)))
				_rock_st(st, rng, w * 0.4, "crag", Transform3D(Basis(), Vector3(0.5, 0, 0.35)))
				_rock_st(st, rng, w * 0.3, "boulder", Transform3D(Basis(), Vector3(0.3, 0, -0.45)))
	_meshes[key] = _commit(st)
	return _meshes[key]

## Boulder shape: 0 round, 1 split in two, 2 a tor (slab balanced on top).
## Unit size (1 m); scale the instance for small / medium / large.
static func boulder(v: int, seed_key := "") -> ArrayMesh:
	var key := "boulder:%d:%s" % [v, seed_key]
	if _meshes.has(key): return _meshes[key]
	var rng := _rng(key)
	var st := _new_st()
	match v:
		0: _rock_st(st, rng, 1.0, "boulder")
		1:
			var side := Vector3(1, 0, 0.3).normalized()
			_rock_st(st, rng, 0.72, "crag", Transform3D(Basis(), -side * 0.22))
			_rock_st(st, rng, 0.62, "boulder", Transform3D(Basis(), side * 0.26))
		_:
			_rock_st(st, rng, 0.85, "boulder")
			var tilt := Basis.from_euler(Vector3(rng.randf_range(-0.12, 0.12), rng.randf() * TAU, rng.randf_range(-0.12, 0.12)))
			_rock_st(st, rng, 0.8, "slab", Transform3D(tilt, Vector3(0.05, 0.42, 0)))
	_meshes[key] = _commit(st)
	return _meshes[key]

## A pebble (small rock pieces of clusters and cave floors).
static func pebble(v: int) -> ArrayMesh:
	var key := "pebble:%d" % v
	if _meshes.has(key): return _meshes[key]
	var rng := _rng(key)
	var st := _new_st()
	_rock_st(st, rng, 1.0, ["boulder", "crag", "slab"][v % 3])
	_meshes[key] = _commit(st)
	return _meshes[key]

## Pushable cave boulder: round, a cell wide, heavy.
static func push_boulder(v: int) -> ArrayMesh:
	var key := "push:%d" % v
	if _meshes.has(key): return _meshes[key]
	var st := _new_st()
	_rock_st(st, _rng(key), 1.05, "push")
	_meshes[key] = _commit(st)
	return _meshes[key]

## Stalagmite (also mossy drip-stones in sea caves): 0 tall, 1 twin, 2 stubby mound.
static func stalagmite(v: int, stubby := false) -> ArrayMesh:
	var key := "stalagmite:%d:%s" % [v, stubby]
	if _meshes.has(key): return _meshes[key]
	var rng := _rng(key)
	var st := _new_st()
	var k := 0.55 if stubby else 1.0
	match v:
		0: _cone_st(st, rng, 0.45, 2.4 * k)
		1:
			_cone_st(st, rng, 0.38, 2.0 * k, 7, 6, 0.18, 0.15, Transform3D(Basis(), Vector3(-0.2, 0, 0)))
			_cone_st(st, rng, 0.32, 1.5 * k, 7, 6, 0.18, 0.15, Transform3D(Basis(), Vector3(0.25, 0, 0.1)))
			_cone_st(st, rng, 0.15, 0.5 * k, 7, 6, 0.18, 0.15, Transform3D(Basis(), Vector3(0.2, 0, 0.45)))
		_:
			_cone_st(st, rng, 0.7, 1.1 * k, 8, 5, 0.3, 0.05)
			_cone_st(st, rng, 0.2, 0.5 * k, 7, 6, 0.18, 0.15, Transform3D(Basis(), Vector3(0.6, 0, 0.3)))
	_meshes[key] = _commit(st)
	return _meshes[key]

## Hanging: 0 one long, 1 three, 2 a fringe. Built pointing down from y = 0.
static func hanging(v: int, thin: bool) -> ArrayMesh:
	var key := "hang:%d:%s" % [v, thin]
	if _meshes.has(key): return _meshes[key]
	var rng := _rng(key)
	var st := _new_st()
	var flip := Basis(Vector3.RIGHT, PI)
	match v:
		0: _cone_st(st, rng, 0.2 if thin else 0.3, 1.7, 6, 5, 0.1, 0.03, Transform3D(flip, Vector3.ZERO))
		1:
			for k in 3: _cone_st(st, rng, 0.14 if thin else 0.22, rng.randf_range(0.7, 1.5), 6, 4, 0.12, 0.04, Transform3D(flip, Vector3(-0.35 + k * 0.35, 0, rng.randf_range(-0.1, 0.1))))
		_:
			for k in 6: _cone_st(st, rng, 0.08 if thin else 0.12, rng.randf_range(0.3, 1.0), 5, 3, 0.1, 0.02, Transform3D(flip, Vector3(-0.65 + k * 0.26, 0, 0)))
	_meshes[key] = _commit(st)
	return _meshes[key]

## Spikes: 0 three shards, 1 one big shard, 2 a ring of thin ones.
static func spike(v: int) -> ArrayMesh:
	var key := "spike:%d" % v
	if _meshes.has(key): return _meshes[key]
	var rng := _rng(key)
	var st := _new_st()
	match v:
		0:
			for k in 3: _cone_st(st, rng, 0.18, rng.randf_range(0.9, 1.6), 5, 3, 0.05, 0.35, Transform3D(Basis(), Vector3(rng.randf_range(-0.3, 0.3), 0, rng.randf_range(-0.3, 0.3))))
		1: _cone_st(st, rng, 0.34, 2.3, 5, 3, 0.05, 0.25)
		_:
			for k in 6:
				var an := TAU * k / 6.0
				_cone_st(st, rng, 0.12, rng.randf_range(0.7, 1.3), 4, 3, 0.05, 0.5, Transform3D(Basis(), Vector3(cos(an), 0, sin(an)) * 0.3))
	_meshes[key] = _commit(st)
	return _meshes[key]

## Ice spire: 0 one sharp, 1 a cluster.
static func ice_spire(v: int) -> ArrayMesh:
	var key := "icespire:%d" % v
	if _meshes.has(key): return _meshes[key]
	var rng := _rng(key)
	var st := _new_st()
	if v == 0:
		_cone_st(st, rng, 0.35, 2.0, 6, 4, 0.1, 0.05)
	else:
		for k in 4: _cone_st(st, rng, rng.randf_range(0.15, 0.3), rng.randf_range(0.7, 1.7), 6, 3, 0.08, 0.3, Transform3D(Basis(), Vector3(rng.randf_range(-0.35, 0.35), 0, rng.randf_range(-0.35, 0.35))))
	_meshes[key] = _commit(st)
	return _meshes[key]

## Crystal cluster parts: [rock base mesh or null, gem mesh]. 0 fan on a
## slab, 1 one big gem and two small, 2 a geode (rock ring, small points).
static func crystal(v: int) -> Array:
	var key := "crystal:%d" % v
	if _meshes.has(key): return _meshes[key]
	var rng := _rng(key)
	var base := _new_st()
	var gems := _new_st()
	var has_base := true
	match v:
		0:
			_rock_st(base, rng, 1.2, "slab", Transform3D(Basis(), Vector3(0, -0.15, 0)))
			var n := 6
			for k in n:
				var an := TAU * k / n + rng.randf_range(-0.3, 0.3)
				var out := Vector3(cos(an), 0, sin(an))
				if k == 0: _crystal_st(gems, 0.2, 1.4, Vector3.ZERO, Transform3D(Basis(), Vector3(0, 0.05, 0)))
				else: _crystal_st(gems, rng.randf_range(0.11, 0.16), rng.randf_range(0.75, 1.15), Vector3(out.z, 0, -out.x) * rng.randf_range(0.55, 0.95), Transform3D(Basis(), out * rng.randf_range(0.3, 0.45) + Vector3(0, 0.05, 0)))
		1:
			has_base = false
			_crystal_st(gems, 0.3, 2.0, Vector3(0.12, 0, 0.05))
			_crystal_st(gems, 0.13, 0.7, Vector3(0, 0, 0.6), Transform3D(Basis(), Vector3(0.35, 0, 0.15)))
			_crystal_st(gems, 0.1, 0.5, Vector3(0.5, 0, 0), Transform3D(Basis(), Vector3(-0.3, 0, 0.25)))
		_:
			for k in 7:
				var an := TAU * k / 7.0
				_rock_st(base, rng, 0.5, "crag", Transform3D(Basis(), Vector3(cos(an), 0, sin(an)) * 0.55))
			for k in 9:
				_crystal_st(gems, 0.08, rng.randf_range(0.3, 0.6), Vector3(rng.randf_range(-0.3, 0.3), 0, rng.randf_range(-0.3, 0.3)), Transform3D(Basis(), Vector3(rng.randf_range(-0.3, 0.3), 0, rng.randf_range(-0.3, 0.3))))
	_meshes[key] = [_commit(base) if has_base else null, _commit(gems)]
	return _meshes[key]

## Ice-cave rocks: 0 squared ice block, 1 frozen boulder with crystal points
## on top, 2 frozen boulder with an ice crust and shards at its foot.
## Parts: [[mesh, spec key], ...].
static func ice_rock(v: int) -> Array:
	var key := "icerock:%d" % v
	if _meshes.has(key): return _meshes[key]
	var rng := _rng(key)
	var out: Array = []
	match v:
		0:
			var st := _new_st()
			_rock_st(st, rng, 1.4, "block")
			out.append([_commit(st), "ice_block"])
		_:
			var st := _new_st()
			_rock_st(st, rng, 1.5, "boulder")
			out.append([_commit(st), "frozen"])
			var gs := _new_st()
			if v == 1:
				for k in 4:
					var an := TAU * k / 4.0 + rng.randf()
					_crystal_st(gs, rng.randf_range(0.1, 0.16), rng.randf_range(0.5, 0.9), Vector3(sin(an), 0, -cos(an)) * 0.5, Transform3D(Basis(), Vector3(cos(an), 0, sin(an)) * 0.5 + Vector3(0, 0.25, 0)))
			else:
				for k in 3:
					var an := PI * 0.3 + k * 0.5 + rng.randf_range(-0.1, 0.1)
					_crystal_st(gs, rng.randf_range(0.08, 0.12), rng.randf_range(0.35, 0.6), Vector3(sin(an), 0, -cos(an)) * 0.9, Transform3D(Basis(), Vector3(cos(an), 0, sin(an)) * 0.85))
			out.append([_commit(gs), "icegem"])
	_meshes[key] = out
	return out

static func named_mat(k: String) -> ShaderMaterial:
	match k:
		"ice_block": return spec_mat(k, ICE_BLOCK)
		"frozen": return spec_mat(k, FROZEN)
		"icegem": return gem_mat(Color(0.62, 0.82, 1.0))
		"ice": return spec_mat(k, ICE)
		"mossy": return spec_mat(k, MOSSY)
	return spec_mat("stone", CAVES[0])

# ---------------------------------------------------------------- drawing

## One MultiMesh of `mesh` at the given transforms, under parent.
static func batch(parent: Node3D, mesh: Mesh, m: Material, xfs: Array, shadows := true) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xfs.size()
	for n in xfs.size(): mm.set_instance_transform(n, xfs[n])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = m
	if not shadows: mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mmi)
	return mm

## A placement: at p, size s, turned by a random yaw from rng.
static func xf(p: Vector3, s: float, rng: RandomNumberGenerator) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * s), p)

# ---------------------------------------------------------------- wood

## Bark per tree kind: [dark, mid, light, hi, pattern, accent, moss, moss_cut].
const BARK := {
	"oak": [Color(0.2, 0.12, 0.07), Color(0.33, 0.21, 0.12), Color(0.45, 0.3, 0.17), Color(0.56, 0.39, 0.23), 6, Color(0.1, 0.06, 0.04), MOSS, 1.0],
	"mossy": [Color(0.2, 0.12, 0.07), Color(0.33, 0.21, 0.12), Color(0.45, 0.3, 0.17), Color(0.56, 0.39, 0.23), 6, Color(0.1, 0.06, 0.04), MOSS, 0.3],
	"birch": [Color(0.55, 0.55, 0.53), Color(0.76, 0.76, 0.73), Color(0.88, 0.88, 0.85), Color(0.96, 0.96, 0.93), 6, Color(0.12, 0.12, 0.12), MOSS, 2.0],
	"spruce": [Color(0.14, 0.1, 0.09), Color(0.24, 0.17, 0.14), Color(0.33, 0.24, 0.19), Color(0.42, 0.32, 0.26), 6, Color(0.08, 0.05, 0.04), MOSS, 0.9],
}
## Cut wood: [dark, ring, wood, hi, 7, bark rim].
const CUT := {
	"oak": [Color(0.3, 0.2, 0.12), Color(0.66, 0.47, 0.28), Color(0.84, 0.66, 0.43), Color(0.92, 0.77, 0.55), 7, Color(0.33, 0.21, 0.12)],
	"birch": [Color(0.4, 0.32, 0.22), Color(0.78, 0.66, 0.48), Color(0.92, 0.84, 0.66), Color(0.97, 0.9, 0.75), 7, Color(0.76, 0.76, 0.73)],
	"spruce": [Color(0.26, 0.17, 0.11), Color(0.6, 0.42, 0.26), Color(0.78, 0.6, 0.4), Color(0.88, 0.72, 0.5), 7, Color(0.24, 0.17, 0.14)],
}
const SHROOM := [Color(0.45, 0.08, 0.07), Color(0.7, 0.14, 0.11), Color(0.85, 0.25, 0.18), Color(0.95, 0.45, 0.35), 0]
const STEM := [Color(0.62, 0.58, 0.5), Color(0.8, 0.77, 0.7), Color(0.9, 0.88, 0.82), Color(0.97, 0.96, 0.92), 0]

static func bark_mat(kind: String) -> ShaderMaterial:
	var key := "bark:" + kind
	if _mats.has(key): return _mats[key]
	var m := spec_mat(key, BARK[kind])
	m.set_shader_parameter("moss_on", true)
	m.set_shader_parameter("bark_dash", kind == "birch")
	m.set_shader_parameter("pattern", 6)
	return m

static func cut_mat(kind: String) -> ShaderMaterial:
	return spec_mat("cut:" + kind, CUT["oak" if kind == "mossy" else kind])

## A triangle with UVs, its normal turned toward `out`.
static func _tri(st: SurfaceTool, p: Array, uv: Array, out: Vector3, xf: Transform3D) -> void:
	var p0: Vector3 = p[0]
	var nn := ((p[1] as Vector3) - p0).cross((p[2] as Vector3) - p0).normalized()
	var order := [0, 1, 2]
	if nn.dot(out) < 0:
		nn = -nn
		order = [0, 2, 1]
	var nb := xf.basis.orthonormalized()
	# Godot fronts are clockwise: emit reversed.
	for i in [order[0], order[2], order[1]]:
		st.set_normal(nb * nn)
		st.set_uv(uv[i])
		st.add_vertex(xf * (p[i] as Vector3))

## A trunk piece up local Y from 0 to h: radius r0 to r1, wobbly; roots
## flare the foot; hollow (0-1 of the radius) opens the top (and the
## foot if `both`); jag breaks the top into splinters; caps cut faces.
static func _tube(bark: SurfaceTool, cut: SurfaceTool, rng: RandomNumberGenerator, h: float, r0: float, r1: float,
		xf := Transform3D.IDENTITY, roots := 0, hollow := 0.0, jag := 0.0, both := false, sides := 10, segs := 4) -> void:
	var rings: Array = []
	var lean := Vector2(rng.randf_range(-0.06, 0.06), rng.randf_range(-0.06, 0.06))
	for k in segs + 1:
		var t := float(k) / segs
		var ring: Array = []
		for sd in sides:
			var an := TAU * sd / sides
			var r := lerpf(r0, r1, t) * (1.0 + rng.randf_range(-0.06, 0.06))
			if roots > 0 and k == 0: r *= 1.15
			var y := t * h
			if jag > 0.0 and k == segs: y += rng.randf_range(-jag, jag * 0.4) - jag * 0.3
			ring.append(Vector3(cos(an) * r + lean.x * t * h, y, sin(an) * r + lean.y * t * h))
		rings.append(ring)
	var circ := TAU * (r0 + r1) * 0.5
	for k in segs:
		for sd in sides:
			var s2 := (sd + 1) % sides
			var u0 := circ * sd / sides
			var u1 := circ * (sd + 1) / sides
			var a0: Vector3 = rings[k][sd]
			var a1: Vector3 = rings[k][s2]
			var b0: Vector3 = rings[k + 1][sd]
			var b1: Vector3 = rings[k + 1][s2]
			var out := ((a0 + a1 + b0 + b1) * 0.25) * Vector3(1, 0, 1) - Vector3(lean.x, 0, lean.y) * (a0.y + b0.y) * 0.5
			_tri(bark, [a0, a1, b1], [Vector2(u0, a0.y), Vector2(u1, a1.y), Vector2(u1, b1.y)], out, xf)
			_tri(bark, [a0, b1, b0], [Vector2(u0, a0.y), Vector2(u1, b1.y), Vector2(u0, b0.y)], out, xf)
	# Roots: spurs from the foot, out and down into the ground.
	for k in roots:
		var an := TAU * k / roots + rng.randf_range(-0.3, 0.3)
		var dir := Vector3(cos(an), -0.75, sin(an)).normalized()
		var b := Basis(Vector3.UP.cross(dir).normalized(), Vector3.UP.angle_to(dir))
		# Tips buried: only the swelling shows above ground.
		_cone_st(bark, rng, r0 * rng.randf_range(0.42, 0.52), r0 * rng.randf_range(1.6, 2.0), 6, 3, 0.1, 0.05, xf * Transform3D(b, Vector3(cos(an), 0, sin(an)) * r0 * 0.7 + Vector3(0, h * 0.4, 0)))
	_cap(cut, rings[segs], hollow, jag, Vector3.UP, xf, rng)
	if both: _cap(cut, rings[0], hollow, 0.0, Vector3.DOWN, xf, rng)

## The cut (or broken) face of a ring: rings of wood, or a hollow with a
## dark throat going down.
static func _cap(cut: SurfaceTool, ring: Array, hollow: float, jag: float, up: Vector3, xf: Transform3D, rng: RandomNumberGenerator) -> void:
	var n := ring.size()
	var c := Vector3.ZERO
	for q in ring: c += q
	c /= n
	var rad := 0.0
	for q in ring: rad += Vector2(q.x - c.x, q.z - c.z).length()
	rad /= n
	if jag > 0.0: c.y -= jag * 0.4
	var uvf := func(q: Vector3) -> Vector2: return Vector2(q.x - c.x, q.z - c.z) / rad
	if hollow <= 0.0:
		for sd in n:
			var a: Vector3 = ring[sd]
			var b: Vector3 = ring[(sd + 1) % n]
			_tri(cut, [c, a, b], [Vector2.ZERO, uvf.call(a), uvf.call(b)], up, xf)
		return
	var inner: Array = []
	var deep: Array = []
	for q: Vector3 in ring:
		var d := Vector3(q.x - c.x, 0, q.z - c.z) * hollow
		inner.append(Vector3(c.x, q.y, c.z) + d)
		deep.append(Vector3(c.x, c.y, c.z) + d * 0.8 - up * rad * 1.4)
	for sd in n:
		var s2 := (sd + 1) % n
		var a: Vector3 = ring[sd]
		var b: Vector3 = ring[s2]
		var ia: Vector3 = inner[sd]
		var ib: Vector3 = inner[s2]
		_tri(cut, [a, b, ib], [uvf.call(a), uvf.call(b), uvf.call(ib)], up, xf)
		_tri(cut, [a, ib, ia], [uvf.call(a), uvf.call(ib), uvf.call(ia)], up, xf)
		# Throat: faces toward the middle, dark.
		var mid := Vector3(c.x, (ia.y + deep[sd].y) * 0.5, c.z)
		var dk := Vector2(3, 3)
		_tri(cut, [ia, ib, deep[s2]], [dk, dk, dk], mid - (ia + ib) * 0.5, xf)
		_tri(cut, [ia, deep[s2], deep[sd]], [dk, dk, dk], mid - (ia + deep[sd]) * 0.5, xf)

## A toadstool (stem and cap) on the "extra" surface pair.
static func _shroom(stem: SurfaceTool, cap: SurfaceTool, rng: RandomNumberGenerator, at: Vector3, s: float, xf: Transform3D) -> void:
	var x2 := xf * Transform3D(Basis(Vector3(rng.randf_range(-0.2, 0.2), 0, rng.randf_range(-0.2, 0.2)).normalized() if rng.randf() < 0.7 else Vector3.UP, rng.randf_range(0.0, 0.25)), at)
	_cone_st(stem, rng, 0.05 * s, 0.24 * s, 6, 2, 0.05, 0.0, x2)
	var c2 := x2 * Transform3D(Basis.from_scale(Vector3(1, 0.55, 1)), Vector3(0, 0.17 * s, 0))
	_cone_st(cap, rng, 0.14 * s, 0.2 * s, 7, 3, 0.05, 0.0, c2)

static func _wood_mesh(parts: Array) -> ArrayMesh:
	# parts: [[SurfaceTool, material], ...]; empty tools skipped.
	var am := ArrayMesh.new()
	for p in parts:
		var st: SurfaceTool = p[0]
		var arr := st.commit_to_arrays()
		if not arr[Mesh.ARRAY_VERTEX] is PackedVector3Array or (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).is_empty(): continue
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		am.surface_set_material(am.get_surface_count() - 1, p[1])
	return am

## [length, radius] of a fallen log kind.
static func log_size(kind: String) -> Vector2:
	return Vector2({"long": 3.6, "mossy_hollow": 2.4, "broken": 2.2}.get(kind, 2.6), {"long": 0.24, "mossy_hollow": 0.4, "birch": 0.27}.get(kind, 0.33))

## Fallen logs, lying along X, centred: oak, mossy_hollow, birch, broken,
## taiga, long.
static func log_mesh(kind: String) -> ArrayMesh:
	var key := "log:" + kind
	if _meshes.has(key): return _meshes[key]
	var rng := _rng(key)
	var bk := {"birch": "birch", "taiga": "spruce", "mossy_hollow": "mossy", "broken": "oak", "long": "oak"}.get(kind, "oak") as String
	var bark := _new_st()
	var cut := _new_st()
	var stem := _new_st()
	var cap := _new_st()
	var L := {"long": 3.6, "mossy_hollow": 2.4, "broken": 2.2}.get(kind, 2.6) as float
	var r := {"long": 0.24, "mossy_hollow": 0.4, "birch": 0.27}.get(kind, 0.33) as float
	var lie := Transform3D(Basis(Vector3.BACK, -PI / 2.0), Vector3(-L * 0.5, r * 0.92, 0))
	var hollow := 0.62 if kind == "mossy_hollow" else 0.0
	_tube(bark, cut, rng, L, r * 1.04, r * 0.9, lie, 0, hollow, 0.12 if kind == "broken" else 0.0, true, 10, 6)
	# Broken-off branch stubs.
	if kind != "mossy_hollow":
		for k in (3 if kind == "long" else 2):
			var x := rng.randf_range(-L * 0.35, L * 0.35)
			var an := rng.randf_range(-1.2, 1.2) + (PI if k % 2 == 1 else 0.0)
			var dir := Vector3(0.35, cos(an), sin(an)).normalized()
			var b := Basis(Vector3.UP.cross(dir).normalized(), Vector3.UP.angle_to(dir)) if absf(dir.y) < 0.999 else Basis()
			_cone_st(bark, rng, r * 0.26, r * 1.0, 6, 3, 0.08, 0.05, Transform3D(b, Vector3(x, r * 0.92, 0) + dir * r * 0.7))
	if kind == "mossy_hollow":
		for k in 3: _shroom(stem, cap, rng, Vector3(rng.randf_range(-0.9, 0.9), 0, r * 1.0 + rng.randf_range(0.0, 0.2)), rng.randf_range(0.8, 1.2), Transform3D.IDENTITY)
	_meshes[key] = _wood_mesh([[bark, bark_mat(bk)], [cut, cut_mat("spruce" if bk == "spruce" else ("birch" if bk == "birch" else "oak"))],
		[stem, spec_mat("stem", STEM)], [cap, spec_mat("shroom", SHROOM)]])
	return _meshes[key]

## Stumps, standing: roots (big hollow, rooted), roots_taiga, birch,
## mossy (hollow, mushrooms), oak, snapped, spruce.
static func stump_mesh(kind: String) -> ArrayMesh:
	var key := "stump:" + kind
	if _meshes.has(key): return _meshes[key]
	var rng := _rng(key)
	var bk := {"birch": "birch", "roots_taiga": "spruce", "spruce": "spruce", "mossy": "mossy"}.get(kind, "oak") as String
	var bark := _new_st()
	var cut := _new_st()
	var stem := _new_st()
	var cap := _new_st()
	match kind:
		"roots", "roots_taiga": _tube(bark, cut, rng, 0.75, 0.55, 0.5, Transform3D.IDENTITY, 5, 0.6)
		"birch": _tube(bark, cut, rng, 0.8, 0.32, 0.3, Transform3D.IDENTITY, 0)
		"mossy":
			_tube(bark, cut, rng, 0.7, 0.45, 0.42, Transform3D.IDENTITY, 4, 0.55)
			for k in 2: _shroom(stem, cap, rng, Vector3(0.5 + k * 0.12, 0, 0.25 - k * 0.3), 1.0 - k * 0.25, Transform3D.IDENTITY)
		"oak": _tube(bark, cut, rng, 0.65, 0.48, 0.44, Transform3D.IDENTITY, 4)
		"snapped":
			_tube(bark, cut, rng, 1.05, 0.3, 0.27, Transform3D.IDENTITY, 3, 0.0, 0.28)
			for k in 3:
				var an := TAU * k / 3.0 + rng.randf()
				_cone_st(cut, rng, 0.07, rng.randf_range(0.25, 0.45), 4, 2, 0.1, 0.1, Transform3D(Basis(), Vector3(cos(an) * 0.17, 0.95, sin(an) * 0.17)))
		"spruce": _tube(bark, cut, rng, 0.7, 0.4, 0.37, Transform3D.IDENTITY, 6)
	_meshes[key] = _wood_mesh([[bark, bark_mat(bk)], [cut, cut_mat("spruce" if bk == "spruce" else ("birch" if bk == "birch" else "oak"))],
		[stem, spec_mat("stem", STEM)], [cap, spec_mat("shroom", SHROOM)]])
	return _meshes[key]

# ---------------------------------------------------------------- water plants

## The 3D mesh for a water plant sprite name (take v, 0-2), or null.
## Corals after the sprites: [kind, colour] for coral1..15.
const CORALS := [["staghorn", "pink"], ["brain", "pink"], ["staghorn", "orange"], ["staghorn", "purple"], ["fan", "red"],
	["fan", "yellow"], ["brain", "green"], ["brain", "pink"], ["tube", "blue"], ["pillar", "yellow"], ["table", "purple"],
	["staghorn", "blue"], ["table", "pink"], ["table", "green"], ["table", "orange"]]
const WEEDS := [["blue", 0], ["blue", 1], ["green", 2], ["green", 1], ["brown", 1], ["green", 0]]
static func plant(name: String, v: int) -> Mesh:
	match name:
		"lily_flower1": return lily([0, 1, 0][v])
		"lotus_flower1": return lotus(v)
		"reed_flower1": return reed(v)
		"swamp_cattail1": return cattail(v)
	if name.begins_with("seaweed"):
		var k := int(name.trim_prefix("seaweed")) - 1
		if k < 0 or k >= WEEDS.size(): return null
		# Kelp keeps its kind; tufts and ribbons swap takes.
		var w: Array = WEEDS[k]
		return seaweed(w[0], w[1] if w[1] == 2 else [w[1], 1 - w[1], w[1]][v])
	if name.begins_with("coral"):
		var k := int(name.trim_prefix("coral")) - 1
		if k < 0 or k >= CORALS.size(): return null
		return coral(CORALS[k][0], CORALS[k][1], v)
	return null

const PAD := [Color(0.12, 0.3, 0.12), Color(0.2, 0.45, 0.17), Color(0.32, 0.6, 0.22), Color(0.48, 0.74, 0.3), 0]
const PETAL := [Color(0.62, 0.3, 0.45), Color(0.86, 0.5, 0.64), Color(0.96, 0.7, 0.8), Color(1.0, 0.88, 0.92), 0]
const WHITE_PETAL := [Color(0.7, 0.72, 0.68), Color(0.88, 0.9, 0.86), Color(0.96, 0.97, 0.94), Color(1, 1, 1), 0]
const GOLD := [Color(0.6, 0.45, 0.1), Color(0.85, 0.68, 0.2), Color(0.96, 0.84, 0.35), Color(1.0, 0.94, 0.6), 0]
const REED := [Color(0.22, 0.32, 0.12), Color(0.36, 0.48, 0.18), Color(0.5, 0.6, 0.25), Color(0.64, 0.72, 0.35), 0]
const CATTAIL := [Color(0.22, 0.12, 0.06), Color(0.36, 0.2, 0.1), Color(0.47, 0.28, 0.14), Color(0.58, 0.38, 0.2), 0]
## Seaweed: blue weed, green kelp, brown kelp.
const WEED := {
	"blue": [Color(0.1, 0.22, 0.4), Color(0.18, 0.38, 0.6), Color(0.3, 0.55, 0.78), Color(0.5, 0.72, 0.9), 0],
	"green": [Color(0.1, 0.2, 0.14), Color(0.18, 0.32, 0.2), Color(0.28, 0.45, 0.27), Color(0.4, 0.58, 0.35), 0],
	"brown": [Color(0.2, 0.15, 0.1), Color(0.33, 0.26, 0.17), Color(0.45, 0.37, 0.24), Color(0.56, 0.48, 0.32), 0],
}
## Coral colours, after the sprites.
const CORAL := {
	"purple": [Color(0.25, 0.14, 0.45), Color(0.4, 0.26, 0.68), Color(0.55, 0.42, 0.85), Color(0.72, 0.62, 0.95), 2],
	"red": [Color(0.4, 0.1, 0.12), Color(0.62, 0.2, 0.22), Color(0.8, 0.34, 0.32), Color(0.92, 0.52, 0.48), 2],
	"yellow": [Color(0.45, 0.36, 0.1), Color(0.7, 0.58, 0.2), Color(0.86, 0.76, 0.35), Color(0.95, 0.88, 0.55), 2],
	"green": [Color(0.1, 0.3, 0.2), Color(0.2, 0.48, 0.32), Color(0.34, 0.64, 0.44), Color(0.52, 0.78, 0.58), 2],
	"pink": [Color(0.5, 0.18, 0.42), Color(0.74, 0.34, 0.62), Color(0.88, 0.52, 0.78), Color(0.97, 0.72, 0.9), 2],
	"blue": [Color(0.1, 0.25, 0.5), Color(0.2, 0.42, 0.72), Color(0.36, 0.6, 0.88), Color(0.58, 0.78, 0.96), 2],
	"orange": [Color(0.5, 0.2, 0.08), Color(0.75, 0.36, 0.16), Color(0.9, 0.52, 0.28), Color(0.97, 0.7, 0.48), 2],
}

## A plant mesh from [[SurfaceTool, material], ...].
static func _plant(key: String, parts: Array) -> ArrayMesh:
	_meshes[key] = _wood_mesh(parts)
	return _meshes[key]

static func _sway_mat(key: String, sp: Array, sway: float) -> ShaderMaterial:
	var m := spec_mat(key, sp)
	m.set_shader_parameter("sway", sway)
	m.set_shader_parameter("winter_snow", false)
	return m

## A flat pad: a disc with a notch, a little thick.
static func _pad(st: SurfaceTool, rng: RandomNumberGenerator, r: float, at: Vector3, yaw: float) -> void:
	var n := 12
	var xf := Transform3D(Basis(Vector3.UP, yaw), at)
	var top := Vector3(0, 0.03, 0)
	var pts: Array = []
	for k in n + 1:
		var an := lerpf(0.35, TAU - 0.35, float(k) / n)
		pts.append(Vector3(cos(an), 0, sin(an)) * r * rng.randf_range(0.95, 1.05))
	for k in n:
		_face(st, top, pts[k] + top, pts[k + 1] + top, Vector3(0, -1, 0), xf)
		_face(st, pts[k], pts[k + 1], pts[k + 1] + top, Vector3(0, 0.015, 0), xf)
		_face(st, pts[k], pts[k + 1] + top, pts[k] + top, Vector3(0, 0.015, 0), xf)

## Lily pads (0 three, 1 five with a bud, 2 a big one with a white flower).
static func lily(v: int) -> ArrayMesh:
	var key := "lily:%d" % v
	if _meshes.has(key): return _meshes[key]
	var rng := _rng(key)
	var pad := _new_st()
	var pet := _new_st()
	var mid := _new_st()
	var count: int = [3, 5, 1][v]
	for k in count:
		var at := Vector3.ZERO if k == 0 else Vector3(cos(k * 2.3), 0, sin(k * 2.3)) * rng.randf_range(0.45, 0.8)
		_pad(pad, rng, (0.55 if v == 2 else rng.randf_range(0.25, 0.4)), at, rng.randf() * TAU)
	if v >= 1:
		var c := Vector3(0.15, 0.03, 0.1) if v == 2 else Vector3(cos(4.6), 0.03, sin(4.6)) * 0.7
		var ring := 6 if v == 2 else 4
		for k in ring:
			var an := TAU * k / ring
			var d := Vector3(cos(an), 0, sin(an))
			var b := Basis(Vector3.UP.cross(d).normalized(), 0.75 if v == 2 else 0.35)
			_cone_st(pet, rng, 0.07, 0.24, 4, 2, 0.05, 0.0, Transform3D(b, c + d * 0.05))
		_cone_st(mid, rng, 0.06, 0.08, 6, 2, 0.05, 0.0, Transform3D(Basis(), c))
	return _plant(key, [[pad, _sway_mat("pad", PAD, 0.0)], [pet, _sway_mat("whitepetal", WHITE_PETAL, 0.0)], [mid, _sway_mat("gold", GOLD, 0.0)]])

## Lotus: a raised pink cup over pads (0 open, 1 half-open, 2 two flowers).
static func lotus(v: int) -> ArrayMesh:
	var key := "lotus:%d" % v
	if _meshes.has(key): return _meshes[key]
	var rng := _rng(key)
	var pad := _new_st()
	var pet := _new_st()
	var mid := _new_st()
	_pad(pad, rng, 0.5, Vector3.ZERO, rng.randf() * TAU)
	_pad(pad, rng, 0.35, Vector3(0.6, 0, 0.3), rng.randf() * TAU)
	var flowers: Array = [Vector3(-0.05, 0.12, 0.0)]
	if v == 2: flowers.append(Vector3(0.62, 0.1, 0.32))
	for c: Vector3 in flowers:
		var open := 0.9 if v == 0 else 0.45
		for layer in 2:
			var ring := 7 if layer == 0 else 5
			for k in ring:
				var an := TAU * k / ring + layer * 0.4
				var d := Vector3(cos(an), 0, sin(an))
				var b := Basis(Vector3.UP.cross(d).normalized(), open * (1.0 - layer * 0.45))
				_cone_st(pet, rng, 0.09, 0.32 - layer * 0.06, 4, 2, 0.05, 0.0, Transform3D(b, c + d * 0.04 + Vector3(0, layer * 0.03, 0)))
		_cone_st(mid, rng, 0.08, 0.1, 7, 2, 0.05, 0.0, Transform3D(Basis(), c + Vector3(0, 0.05, 0)))
		_cone_st(pad, rng, 0.03, 0.14, 5, 2, 0.0, 0.0, Transform3D(Basis(), c - Vector3(0, 0.14, 0)))
	return _plant(key, [[pad, _sway_mat("pad", PAD, 0.0)], [pet, _sway_mat("petal", PETAL, 0.0)], [mid, _sway_mat("gold", GOLD, 0.0)]])

## A bunch of thin blades (reeds, sea grass), bending as they rise.
static func _blades(st: SurfaceTool, rng: RandomNumberGenerator, n: int, h: float, w: float, spread: float, bend: float) -> void:
	for k in n:
		var at := Vector3(rng.randf_range(-spread, spread), 0, rng.randf_range(-spread, spread))
		_cone_st(st, rng, w * rng.randf_range(0.8, 1.2), h * rng.randf_range(0.6, 1.1), 3, 4, 0.05, bend, Transform3D(Basis(Vector3.UP, rng.randf() * TAU), at))

## Reeds with seed tips (0 a tuft, 1 tall, 2 a wide clump).
static func reed(v: int) -> ArrayMesh:
	var key := "reed:%d" % v
	if _meshes.has(key): return _meshes[key]
	var rng := _rng(key)
	var bl := _new_st()
	var tip := _new_st()
	var n: int = [9, 7, 16][v]
	var h: float = [1.1, 1.7, 1.2][v]
	var spread: float = [0.2, 0.15, 0.45][v]
	_blades(bl, rng, n, h, 0.05, spread, 0.35)
	for k in [2, 3, 4][v]:
		var at := Vector3(rng.randf_range(-0.2, 0.2), 0, rng.randf_range(-0.2, 0.2))
		var sh: float = h * rng.randf_range(0.9, 1.15)
		_cone_st(bl, rng, 0.02, sh, 3, 2, 0.0, 0.05, Transform3D(Basis(), at))
		_cone_st(tip, rng, 0.06, 0.28, 5, 3, 0.15, 0.1, Transform3D(Basis(), at + Vector3(0, sh * 0.85, 0)))
	return _plant(key, [[bl, _sway_mat("reed", REED, 0.08)], [tip, _sway_mat("reedtip", [Color(0.4, 0.3, 0.15), Color(0.58, 0.45, 0.24), Color(0.72, 0.6, 0.35), Color(0.84, 0.74, 0.48), 0], 0.08)]])

## Cattails: blades and brown heads on stalks (0 few, 1 many, 2 one tall).
static func cattail(v: int) -> ArrayMesh:
	var key := "cattail:%d" % v
	if _meshes.has(key): return _meshes[key]
	var rng := _rng(key)
	var bl := _new_st()
	var hd := _new_st()
	var nb: int = [8, 12, 5][v]
	_blades(bl, rng, nb, 1.2, 0.06, 0.25, 0.4)
	for k in [3, 5, 1][v]:
		var at := Vector3(rng.randf_range(-0.22, 0.22), 0, rng.randf_range(-0.22, 0.22)) if v != 2 else Vector3.ZERO
		var sh: float = rng.randf_range(1.2, 1.6) * (1.25 if v == 2 else 1.0)
		_cone_st(bl, rng, 0.025, sh + 0.25, 3, 2, 0.0, 0.0, Transform3D(Basis(), at))
		# The head: a fat brown sausage.
		var t := Transform3D(Basis(), at + Vector3(0, sh - 0.12, 0))
		_tube(hd, hd, rng, 0.34, 0.08, 0.08, t, 0, 0.0, 0.0, true, 6, 2)
	return _plant(key, [[bl, _sway_mat("reed", REED, 0.08)], [hd, _sway_mat("cattail", CATTAIL, 0.08)]])

## Seaweed (blue weed, green / brown kelp). 0 a short tuft, 1 tall
## ribbons, 2 kelp to the surface (scaled by the depth when placed).
static func seaweed(colour: String, v: int) -> ArrayMesh:
	var key := "seaweed:%s:%d" % [colour, v]
	if _meshes.has(key): return _meshes[key]
	var rng := _rng(key)
	var st := _new_st()
	match v:
		0: _blades(st, rng, 10, 0.7, 0.07, 0.3, 0.3)
		1:
			for k in 5:
				var at := Vector3(rng.randf_range(-0.3, 0.3), 0, rng.randf_range(-0.3, 0.3))
				# Flat ribbon: a squashed spire.
				_cone_st(st, rng, 0.12, rng.randf_range(1.0, 1.6), 4, 6, 0.15, 0.45, Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(1.0, 1.0, 0.25)), at))
		_:
			for k in 3:
				var at := Vector3(rng.randf_range(-0.2, 0.2), 0, rng.randf_range(-0.2, 0.2))
				_cone_st(st, rng, 0.05, 1.0, 4, 6, 0.1, 0.15, Transform3D(Basis(), at))
				for f in 5:
					var y := 0.18 + f * 0.17
					_cone_st(st, rng, 0.07, 0.3, 4, 2, 0.1, 0.0, Transform3D(Basis(Vector3(1, 0, 0) if f % 2 == 0 else Vector3(0, 0, 1), 0.9 * (1 if f % 2 == 0 else -1)).scaled(Vector3(1, 1, 0.3)), at + Vector3(0, y, 0)))
	return _plant(key, [[st, _sway_mat("weed:" + colour, WEED[colour], 0.12)]])

## Corals: staghorn, fan, brain, table, tube, pillar; three takes each.
static func coral(kind: String, colour: String, v: int) -> ArrayMesh:
	var key := "coral:%s:%s:%d" % [kind, colour, v]
	if _meshes.has(key): return _meshes[key]
	var rng := _rng(key)
	var st := _new_st()
	var m := spec_mat("coral:" + colour, CORAL[colour])
	m.set_shader_parameter("winter_snow", false)
	match kind:
		"staghorn":
			# Branches forking upward.
			var tips: Array = [[Vector3.ZERO, Vector3.UP, 0.11, 0]]
			while not tips.is_empty():
				var t: Array = tips.pop_back()
				var d: Vector3 = t[1]
				var len := rng.randf_range(0.3, 0.45) * (1.0 + v * 0.15)
				var b := Basis(Vector3.UP.cross(d).normalized(), Vector3.UP.angle_to(d)) if absf(d.y) < 0.999 else Basis()
				_cone_st(st, rng, t[2], len * 1.25, 5, 2, 0.05, 0.0, Transform3D(b, t[0]))
				if t[3] < 2 + (1 if v == 2 else 0):
					for k in 2 + (1 if v == 1 and t[3] == 0 else 0):
						var an := rng.randf() * TAU
						var nd := (d + Vector3(cos(an), 0.1, sin(an)) * 0.7).normalized()
						tips.append([t[0] + d * len, nd, t[2] * 0.75, t[3] + 1])
		"fan":
			for k in (1 if v < 2 else 2):
				# A slab stood on edge: a flat fan facing the current.
				var fb := Basis(Vector3.UP, k * 0.9 + v * 0.5) * Basis(Vector3.RIGHT, PI / 2.0) * Basis.from_scale(Vector3(1.0, 0.45, 0.85))
				_rock_st(st, rng, 1.0 - k * 0.3, "slab", Transform3D(fb, Vector3(k * 0.3, 0.5 - k * 0.12, 0)))
			_cone_st(st, rng, 0.06, 0.4, 5, 2, 0.0, 0.0)
		"brain":
			var bw: float = [0.8, 1.1, 0.6][v]
			_rock_st(st, rng, bw, "boulder")
			if v == 2: _rock_st(st, rng, 0.5, "boulder", Transform3D(Basis(), Vector3(0.45, 0, 0.2)))
			m = spec_mat("brain:" + colour, CORAL[colour].slice(0, 4) + [1])
			m.set_shader_parameter("winter_snow", false)
		"table":
			for k in (1 if v == 0 else 2):
				var at := Vector3(k * 0.55, 0, k * 0.2)
				var hh := 0.45 - k * 0.15 + v * 0.05
				_cone_st(st, rng, 0.1, hh + 0.2, 5, 2, 0.05, 0.0, Transform3D(Basis(), at))
				_rock_st(st, rng, 0.85 - k * 0.3, "slab", Transform3D(Basis.from_scale(Vector3(1, 0.4, 1)), at + Vector3(0, hh, 0)))
		"tube":
			var cut := st
			for k in [3, 5, 4][v]:
				var at := Vector3(rng.randf_range(-0.25, 0.25), 0, rng.randf_range(-0.25, 0.25))
				_tube(st, cut, rng, rng.randf_range(0.35, 0.7), 0.09, 0.11, Transform3D(Basis(), at), 0, 0.6, 0.0, false, 7, 2)
		_:
			for k in [4, 6, 3][v]:
				var at := Vector3(rng.randf_range(-0.3, 0.3), 0, rng.randf_range(-0.3, 0.3))
				_tube(st, st, rng, rng.randf_range(0.4, 0.9), 0.1, 0.09, Transform3D(Basis(), at), 0, 0.0, 0.0, false, 6, 2)
	return _plant(key, [[st, m]])
