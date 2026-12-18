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
static func _rock_st(st: SurfaceTool, rng: RandomNumberGenerator, w: float, shape: String, xf := Transform3D.IDENTITY) -> void:
	var t := (1.0 + sqrt(5.0)) / 2.0
	var v: Array[Vector3] = [Vector3(-1,t,0),Vector3(1,t,0),Vector3(-1,-t,0),Vector3(1,-t,0),Vector3(0,-1,t),Vector3(0,1,t),Vector3(0,-1,-t),Vector3(0,1,-t),Vector3(t,0,-1),Vector3(t,0,1),Vector3(-t,0,-1),Vector3(-t,0,1)]
	var f: Array = [[0,11,5],[0,5,1],[0,1,7],[0,7,10],[0,10,11],[1,5,9],[5,11,4],[11,10,2],[10,7,6],[7,1,8],[3,9,4],[3,4,2],[3,2,6],[3,6,8],[3,8,9],[4,9,5],[2,4,11],[6,2,10],[8,6,7],[9,8,1]]
	var mid := {}
	var f2: Array = []
	for tri in f:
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
