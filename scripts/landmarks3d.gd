class_name Landmarks3D
## 3D models for the landmarks' old sprites (ruins pillars and statue, the
## mansion's statue and shelves) and the cave ladder. Same sizes as the
## sprites (16 px = 1.5 m), flat-faceted like the rocks, outlined.

static var _meshes := {}

static func _st() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st

static func _mat(key: String, sp: Array, snow := true) -> ShaderMaterial:
	var m := Props3D.spec_mat("lm:" + key, sp)
	m.set_shader_parameter("winter_snow", snow)
	return m

static func sand() -> ShaderMaterial:
	return _mat("sand", [Color(0.46, 0.34, 0.12), Color(0.68, 0.53, 0.2), Color(0.83, 0.68, 0.29), Color(0.94, 0.83, 0.47), 1, Color(0.34, 0.24, 0.08), Props3D.MOSS, 0.78])
static func grey(snow := true) -> ShaderMaterial:
	return _mat("grey%s" % snow, [Color(0.36, 0.38, 0.38), Color(0.55, 0.57, 0.56), Color(0.7, 0.72, 0.7), Color(0.84, 0.86, 0.84), 3, Color(0.25, 0.26, 0.26)], snow)
static func pink() -> ShaderMaterial:
	return _mat("pink", [Color(0.56, 0.3, 0.4), Color(0.76, 0.46, 0.56), Color(0.88, 0.62, 0.7), Color(0.96, 0.8, 0.85), 3, Color(0.45, 0.22, 0.3)], false)
static func dark() -> ShaderMaterial:
	return _mat("dark", [Color(0.08, 0.08, 0.1), Color(0.14, 0.14, 0.17), Color(0.22, 0.22, 0.26), Color(0.32, 0.32, 0.36), 0, Color(0.05, 0.05, 0.06)], false)
static func cabinet() -> ShaderMaterial:
	return _mat("cabinet", [Color(0.16, 0.16, 0.18), Color(0.26, 0.26, 0.28), Color(0.36, 0.36, 0.38), Color(0.46, 0.46, 0.48), 0, Color(0.1, 0.1, 0.12)], false)
static func top_wood() -> ShaderMaterial:
	return _mat("topwood", [Color(0.3, 0.18, 0.08), Color(0.46, 0.3, 0.14), Color(0.58, 0.4, 0.2), Color(0.68, 0.5, 0.28), 0, Color(0.2, 0.12, 0.05)], false)
static func ladder_wood() -> ShaderMaterial:
	return _mat("ladder", [Color(0.42, 0.32, 0.18), Color(0.62, 0.5, 0.3), Color(0.76, 0.64, 0.42), Color(0.86, 0.76, 0.56), 0, Color(0.3, 0.22, 0.12)], false)
static func book(c: Color) -> ShaderMaterial:
	return _mat("book" + c.to_html(), [c * 0.55, c * 0.8, c, c.lerp(Color.WHITE, 0.3), 0, c * 0.4], false)

## A box (centre, size), turned by `b`, faces jittered by `jit`.
static func _box(st: SurfaceTool, c: Vector3, size: Vector3, b := Basis(), rng: RandomNumberGenerator = null, jit := 0.0) -> void:
	var h := size * 0.5
	var p: Array = []
	for k in 8:
		var v := Vector3(h.x if k & 1 else -h.x, h.y if k & 2 else -h.y, h.z if k & 4 else -h.z)
		if rng != null and jit > 0.0: v += Vector3(rng.randf_range(-jit, jit), rng.randf_range(-jit, jit) * 0.5, rng.randf_range(-jit, jit))
		p.append(c + b * v)
	for f in [[0, 1, 3, 2], [4, 6, 7, 5], [0, 4, 5, 1], [2, 3, 7, 6], [0, 2, 6, 4], [1, 5, 7, 3]]:
		Props3D._face(st, p[f[0]], p[f[1]], p[f[2]], c, Transform3D.IDENTITY)
		Props3D._face(st, p[f[0]], p[f[2]], p[f[3]], c, Transform3D.IDENTITY)

## An n-sided drum from y0 to y1, radius r0 -> r1; the top ring's heights
## jagged by `jag` (broken columns). Fluted: every other corner pulled in.
static func _drum(st: SurfaceTool, rng: RandomNumberGenerator, at: Vector3, y0: float, y1: float, r0: float, r1: float, n := 12, flute := 0.0, jag := 0.0) -> void:
	var lo: Array = []
	var hi: Array = []
	for k in n:
		var a := TAU * k / n
		var f := 1.0 - (flute if k % 2 == 1 else 0.0)
		var d := Vector3(cos(a), 0, sin(a)) * f
		lo.append(at + d * r0 + Vector3(0, y0, 0))
		hi.append(at + d * r1 + Vector3(0, y1 - (rng.randf_range(0.0, jag) if jag > 0.0 else 0.0), 0))
	var mid := at + Vector3(0, (y0 + y1) * 0.5, 0)
	var top := at + Vector3(0, y1 - jag * 0.5, 0)
	for k in n:
		var k2 := (k + 1) % n
		Props3D._face(st, lo[k], lo[k2], hi[k2], mid, Transform3D.IDENTITY)
		Props3D._face(st, lo[k], hi[k2], hi[k], mid, Transform3D.IDENTITY)
		Props3D._face(st, hi[k], hi[k2], top, mid - Vector3(0, 9, 0), Transform3D.IDENTITY)
		Props3D._face(st, lo[k], lo[k2], at + Vector3(0, y0, 0), mid + Vector3(0, 9, 0), Transform3D.IDENTITY)

static func _ball(st: SurfaceTool, rng: RandomNumberGenerator, at: Vector3, r: float, sq := Vector3.ONE) -> void:
	# _rock_st takes a width and sits on y = 0 about half as tall: stretch
	# it round and centre it on `at`.
	Props3D._rock_st(st, rng, r * 2.0, "boulder", Transform3D(Basis.from_scale(sq * Vector3(1, 2, 1)), at - Vector3(0, r * sq.y, 0)))

static func _rng(key: String) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = hash(key)
	return r

## Mesh for an old sprite name, or null.
static func mesh(name: String, v := 0, stone := "") -> ArrayMesh:
	var key := "%s:%d:%s" % [name, v, stone]
	if _meshes.has(key): return _meshes[key]
	var m: ArrayMesh = null
	match name:
		"ruins1_pillar1": m = _pillar(v, false, stone)
		"ruins1_pillar1_broken": m = _pillar(v, true, stone)
		"ruins_statue1": m = _ruins_statue(stone)
		"pkmnmansion_statue1": m = _mansion_statue()
		"pkmnmansion_shelf1": m = _shelf(v)
		"cave_ladder1": m = _ladder()
	_meshes[key] = m
	return m

## Sandstone column: plinth, fluted shaft in drums, capital. Broken: a
## jagged stump and a fallen drum at its foot.
## A ruin's stone (BuildKit palette name), mossy in wet biomes; "" is the
## old sandstone.
static func stone_mat(stone: String) -> ShaderMaterial:
	if stone == "": return sand()
	var p: Array = BuildKit.P[stone]
	var mossy := stone in ["junglestone", "warmstone", "palestone"]
	var sp := [p[0], p[1], p[2], p[3], 1 if stone != "basalt" else 3, p[0] * 0.7]
	if mossy: sp += [Props3D.MOSS, 0.55 if stone == "junglestone" else 0.75]
	return _mat("ruin:" + stone, sp)

## Square-cut columns where the stone is hard and dark or cold.
const SQUARE := ["basalt", "ash", "bluestone", "stone"]

static func _pillar(v: int, broken: bool, stone := "") -> ArrayMesh:
	var r := _rng("pillar%d%s%s" % [v, broken, stone])
	var sq := stone in SQUARE
	var s := _st()
	_box(s, Vector3(0, 0.15, 0), Vector3(1.25, 0.3, 1.25), Basis(), r, 0.03)
	_box(s, Vector3(0, 0.38, 0), Vector3(1.05, 0.16, 1.05), Basis(), r, 0.02)
	var top := 2.55 if not broken else r.randf_range(1.1, 1.6)
	var y := 0.46
	var drums := 4 if not broken else 2
	for k in drums:
		var y1 := minf(y + (top - 0.46) / drums, top)
		if sq: _drum(s, r, Vector3.ZERO, y, y1 - 0.02, 0.5, 0.48, 4, 0.0, 0.35 if broken and k == drums - 1 else 0.0)
		else: _drum(s, r, Vector3.ZERO, y, y1 - 0.02, 0.4 - k * 0.01, 0.39 - k * 0.01, 16, 0.05, 0.35 if broken and k == drums - 1 else 0.0)
		y = y1
	if not broken:
		_box(s, Vector3(0, top + 0.1, 0), Vector3(0.95, 0.2, 0.95), Basis(), r, 0.02)
		_box(s, Vector3(0, top + 0.32, 0), Vector3(1.2, 0.24, 1.2), Basis(), r, 0.03)
	else:
		# The fallen piece, on its side, and a few chips.
		var a := r.randf() * TAU
		var dir := Vector3(cos(a), 0, sin(a))
		var b := Basis(dir.cross(Vector3.UP).normalized(), PI * 0.5)
		var st2 := _st()
		_drum(st2, r, Vector3.ZERO, -0.3, 0.3, 0.38, 0.38, 16, 0.05, 0.0)
		var arr := st2.commit_to_arrays()
		var xf := Transform3D(b, dir * 1.1 + Vector3(0, 0.36, 0))
		var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var norms: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		for k in verts.size():
			s.set_normal(xf.basis * norms[k])
			s.add_vertex(xf * verts[k])
		for k in 3: _ball(s, r, dir.rotated(Vector3.UP, r.randf_range(-1.2, 1.2)) * r.randf_range(0.7, 1.3), r.randf_range(0.1, 0.18), Vector3(1, 0.6, 1))
	return Props3D._wood_mesh([[s, stone_mat(stone)]])

## The ruins' statue: a plinth and post holding a great stone eye (an
## Unown's), its pupil dark.
static func _ruins_statue(stone := "") -> ArrayMesh:
	var r := _rng("rstatue")
	var s := _st()
	var e := _st()
	_box(s, Vector3(0, 0.2, 0), Vector3(1.3, 0.4, 1.0), Basis(), r, 0.03)
	_box(s, Vector3(0, 0.55, 0), Vector3(1.0, 0.3, 0.8), Basis(), r, 0.02)
	_box(s, Vector3(0, 1.05, 0), Vector3(0.36, 0.7, 0.36), Basis(), r, 0.02)
	# The eye: a thick ring standing up, facing south (+Z).
	var c := Vector3(0, 2.05, 0)
	var n := 14
	for k in n:
		var a0 := TAU * k / n
		var a1 := TAU * (k + 1) / n
		var o0 := Vector3(cos(a0), sin(a0), 0)
		var o1 := Vector3(cos(a1), sin(a1), 0)
		for z in [-0.2, 0.2]:
			Props3D._face(s, c + o0 * 0.42 + Vector3(0, 0, z), c + o1 * 0.42 + Vector3(0, 0, z), c + o1 * 0.72 + Vector3(0, 0, z), c + Vector3(0, 0, -z * 9), Transform3D.IDENTITY)
			Props3D._face(s, c + o0 * 0.42 + Vector3(0, 0, z), c + o1 * 0.72 + Vector3(0, 0, z), c + o0 * 0.72 + Vector3(0, 0, z), c + Vector3(0, 0, -z * 9), Transform3D.IDENTITY)
		var p0 := [c + o0 * 0.72 + Vector3(0, 0, -0.2), c + o1 * 0.72 + Vector3(0, 0, -0.2), c + o1 * 0.72 + Vector3(0, 0, 0.2), c + o0 * 0.72 + Vector3(0, 0, 0.2)]
		Props3D._face(s, p0[0], p0[1], p0[2], c, Transform3D.IDENTITY)
		Props3D._face(s, p0[0], p0[2], p0[3], c, Transform3D.IDENTITY)
		var q0 := [c + o0 * 0.42 + Vector3(0, 0, -0.2), c + o1 * 0.42 + Vector3(0, 0, -0.2), c + o1 * 0.42 + Vector3(0, 0, 0.2), c + o0 * 0.42 + Vector3(0, 0, 0.2)]
		Props3D._face(e, q0[0], q0[1], q0[2], c + o0 * 2.0, Transform3D.IDENTITY)
		Props3D._face(e, q0[0], q0[2], q0[3], c + o0 * 2.0, Transform3D.IDENTITY)
	# Pupil: a dark disc set in the ring, both sides.
	for k in n:
		var a0 := TAU * k / n
		var a1 := TAU * (k + 1) / n
		for z in [-0.08, 0.08]:
			Props3D._face(e, c + Vector3(0, 0, z), c + Vector3(cos(a0), sin(a0), 0) * 0.42 + Vector3(0, 0, z), c + Vector3(cos(a1), sin(a1), 0) * 0.42 + Vector3(0, 0, z), c - Vector3(0, 0, z * 9), Transform3D.IDENTITY)
	_ball(e, r, c + Vector3(0, 0, 0.12), 0.18, Vector3(1, 1.3, 0.5))
	# A little stone point on top, like the sprite's crest.
	_drum(s, r, c + Vector3(0, 0.66, 0), 0.0, 0.3, 0.14, 0.02, 6)
	return Props3D._wood_mesh([[s, grey() if stone == "" else stone_mat(stone)], [e, dark()]])

## The mansion's statue: a small grey stone creature (round body, big head,
## ears, curling tail) sitting on a pink plinth.
static func _mansion_statue() -> ArrayMesh:
	var r := _rng("mstatue")
	var b := _st()
	var g := _st()
	_box(b, Vector3(0, 0.3, 0), Vector3(1.2, 0.6, 1.0), Basis(), r, 0.02)
	_box(b, Vector3(0, 0.68, 0), Vector3(1.0, 0.16, 0.85), Basis(), r, 0.02)
	_ball(g, r, Vector3(0, 1.08, 0), 0.34, Vector3(1.0, 1.15, 0.9))       # body
	_ball(g, r, Vector3(0, 1.62, 0.06), 0.36, Vector3(1.1, 1.0, 1.0))     # head
	for sx in [-1.0, 1.0]:
		_drum(g, r, Vector3(sx * 0.26, 1.82, 0.04), 0.0, 0.32, 0.12, 0.01, 6)   # ears
		_ball(g, r, Vector3(sx * 0.2, 0.86, 0.2), 0.11, Vector3(1.1, 0.8, 1.4))  # feet
		_ball(g, r, Vector3(sx * 0.28, 1.2, 0.18), 0.09, Vector3(0.8, 1.4, 0.8)) # arms
	# Tail: a curl of small beads up the back.
	for k in 7:
		var t := float(k) / 6.0
		_ball(g, r, Vector3(0.3 * sin(t * 2.4), 0.82 + t * 1.0, -0.32 - 0.25 * sin(t * PI)), 0.07 - t * 0.02)
	return Props3D._wood_mesh([[b, pink()], [g, grey(false)]])

## The mansion's shelves: a dark cabinet with a wood top, two shelves of
## books and a pair of drawer knobs below.
static func _shelf(v: int) -> ArrayMesh:
	var r := _rng("shelf%d" % v)
	var c := _st()
	var t := _st()
	var w := 1.3
	var d := 0.5
	var h := 2.2
	_box(c, Vector3(0, h * 0.5, -d * 0.5 + 0.04), Vector3(w, h, 0.08))           # back
	for sx in [-1.0, 1.0]: _box(c, Vector3(sx * (w * 0.5 - 0.04), h * 0.5, 0), Vector3(0.08, h, d))
	_box(c, Vector3(0, 0.35, 0), Vector3(w, 0.7, d))                              # drawer block
	for y in [1.15, 1.7]: _box(c, Vector3(0, y - 0.03, 0), Vector3(w, 0.06, d))  # shelves
	_box(t, Vector3(0, h + 0.05, 0.02), Vector3(w + 0.1, 0.1, d + 0.1))
	for sx in [-0.25, 0.25]: _box(t, Vector3(sx, 0.42, d * 0.5 + 0.03), Vector3(0.12, 0.08, 0.06))
	var cols := [Color(0.7, 0.18, 0.16), Color(0.2, 0.36, 0.66), Color(0.26, 0.5, 0.26), Color(0.74, 0.6, 0.24), Color(0.46, 0.26, 0.5)]
	var books: Array = []
	for c2 in cols: books.append(_st())
	for y in [0.7, 1.15]:
		var x := -w * 0.5 + 0.1
		while x < w * 0.5 - 0.14:
			var bw := r.randf_range(0.07, 0.12)
			var bh := r.randf_range(0.32, 0.44)
			var lean := 0.0 if r.randf() < 0.85 else 0.25
			_box(books[r.randi() % cols.size()], Vector3(x + bw * 0.5, y + bh * 0.5, 0.02), Vector3(bw, bh, d * 0.7), Basis(Vector3.BACK, lean))
			x += bw + 0.01 + (0.08 if r.randf() < 0.1 else 0.0)
	var parts := [[c, cabinet()], [t, top_wood()]]
	for k in cols.size(): parts.append([books[k], book(cols[k])])
	return Props3D._wood_mesh(parts)

## A wooden ladder, 3 m, two rails and eight rungs, leaning back a little.
static func _ladder() -> ArrayMesh:
	var r := _rng("ladder")
	var s := _st()
	var lean := Basis(Vector3.RIGHT, -0.12)
	for sx in [-0.3, 0.3]:
		_box(s, lean * Vector3(sx, 1.5, 0), Vector3(0.09, 3.0, 0.09), lean, r, 0.01)
	for k in 8:
		var y := 0.3 + k * 0.36
		_box(s, lean * Vector3(0, y, 0), Vector3(0.62, 0.06, 0.07), lean, r, 0.008)
	return Props3D._wood_mesh([[s, ladder_wood()]])

# ---------------------------------------------------------------- Regi pedestal

## Stone and glow per cave kind (Cave.KIND: ROCK, DEEP, SEA, CRYSTAL).
const PED_STONE := [
	[Color(0.24, 0.21, 0.17), Color(0.35, 0.31, 0.26), Color(0.44, 0.4, 0.34), Color(0.52, 0.48, 0.41)],
	[Color(0.21, 0.21, 0.2), Color(0.32, 0.31, 0.3), Color(0.41, 0.4, 0.38), Color(0.5, 0.49, 0.47)],
	[Color(0.17, 0.19, 0.15), Color(0.26, 0.29, 0.23), Color(0.34, 0.37, 0.3), Color(0.41, 0.44, 0.36)],
	[Color(0.14, 0.11, 0.18), Color(0.22, 0.18, 0.28), Color(0.3, 0.25, 0.37), Color(0.38, 0.33, 0.45)],
]
const PED_GLOW := [Color(1.0, 0.75, 0.3), Color(0.45, 0.9, 1.0), Color(0.45, 0.9, 1.0), Color(1.0, 0.55, 0.85)]

static func ped_stone(kind: int) -> ShaderMaterial:
	var c: Array = PED_STONE[clampi(kind, 0, 3)]
	if kind == 2: return _mat("ped2", [c[0], c[1], c[2], c[3], 5, c[0] * 0.8, Props3D.MOSS, 0.55], false)
	return _mat("ped%d" % kind, [c[0], c[1], c[2], c[3], 0, c[0] * 0.8], false)

## The Regi mark (six dots round one) on a face, studs standing out along
## the face's normal `b.z`.
static func _mark(st: SurfaceTool, c: Vector3, rad: float, b: Basis) -> void:
	_box(st, c, Vector3(rad * 0.5, rad * 0.5, 0.06), b)
	for i in 6:
		var a := TAU * i / 6.0 + PI / 6.0
		_box(st, c + b * Vector3(cos(a) * rad, sin(a) * rad, 0), Vector3(rad * 0.36, rad * 0.36, 0.06), b)

## Braille-like studs in a band `w` wide.
static func _studs(st: SurfaceTool, r: RandomNumberGenerator, c: Vector3, w: float, rows: int, b: Basis) -> void:
	for rr in rows:
		var x := -w * 0.5 + 0.08
		while x < w * 0.5 - 0.08:
			for k in 2:
				for q in 3:
					if r.randf() < 0.55: _box(st, c + b * Vector3(x + k * 0.07, -rr * 0.28 - q * 0.07, 0), Vector3(0.045, 0.045, 0.04), b)
			x += 0.24

## Footprint (x, z) of each design, for its collider.
const PED_SIZE := [Vector2(2.6, 2.2), Vector2(3.6, 3.6), Vector2(3.0, 2.0)]

## Design 0 stepped altar, 1 stone ring with an open hand, 2 arch.
static func pedestal(design: int, kind: int) -> ArrayMesh:
	var key := "ped:%d:%d" % [design, kind]
	if _meshes.has(key): return _meshes[key]
	var r := _rng(key)
	var s := _st()
	var g := _st()
	var I := Basis()
	match design:
		0:
			for i in 3:
				var w := 2.6 - i * 0.6
				_box(s, Vector3(0, 0.15 + i * 0.3, 0), Vector3(w, 0.3, w * 0.85), Basis(Vector3.UP, r.randf_range(-0.02, 0.02)), r, 0.02)
			_box(s, Vector3(0, 1.15, 0), Vector3(0.9, 0.6, 0.75), I, r, 0.02)
			_drum(s, r, Vector3.ZERO, 1.44, 1.66, 0.35, 0.5, 10)
			_mark(g, Vector3(0, 1.15, 0.39), 0.16, I)
			_studs(g, r, Vector3(0, 0.75, 0.75), 1.4, 1, I)
			_ball(s, r, Vector3(1.35, 0.12, 0.9), 0.2, Vector3(1, 0.7, 1))
			_ball(s, r, Vector3(-1.2, 0.08, -0.7), 0.14, Vector3(1, 0.7, 1))
		1:
			_drum(s, r, Vector3.ZERO, 0.0, 0.1, 1.8, 1.8, 16)
			_drum(s, r, Vector3.ZERO, 0.1, 0.95, 0.55, 0.45, 10)
			_drum(s, r, Vector3.ZERO, 0.95, 1.07, 0.5, 0.6, 10)
			_box(s, Vector3(0, 1.13, 0), Vector3(0.5, 0.12, 0.45), I)
			for k in 3: _box(s, Vector3(-0.17 + k * 0.17, 1.27, -0.2), Vector3(0.12, 0.3, 0.12), Basis(Vector3.RIGHT, 0.45))
			_mark(g, Vector3(0, 0.55, 0.53), 0.13, I)
			for i in 4:
				var a := TAU * i / 4.0 + PI / 4.0
				var p := Vector3(cos(a), 0, sin(a)) * 1.6
				var h := r.randf_range(1.2, 1.8)
				var b := Basis(Vector3.UP, -a + PI * 0.5) * Basis(Vector3.FORWARD, r.randf_range(-0.06, 0.06))
				_box(s, p + Vector3(0, h * 0.5, 0), Vector3(0.45, h, 0.3), b, r, 0.03)
				_studs(g, r, p + Vector3(0, h * 0.8, 0) + b * Vector3(0, 0, 0.16), 0.4, 2, b)
		2:
			_box(s, Vector3(0, 0.12, 0), Vector3(3.0, 0.24, 2.0), I, r, 0.02)
			for sx in [-1, 1]:
				for k in 4: _box(s, Vector3(sx * 1.05, 0.45 + k * 0.45, -0.5), Vector3(0.55, 0.43, 0.55), Basis(Vector3.UP, r.randf_range(-0.05, 0.05)), r, 0.02)
			_box(s, Vector3(0, 2.25, -0.5), Vector3(2.8, 0.45, 0.6), Basis(Vector3.BACK, r.randf_range(-0.025, 0.025)), r, 0.02)
			_box(s, Vector3(0, 2.6, -0.5), Vector3(1.0, 0.3, 0.5), I, r, 0.02)
			_mark(g, Vector3(0, 2.25, -0.18), 0.15, I)
			_box(s, Vector3(0, 0.45, 0.2), Vector3(0.9, 0.45, 0.9), I, r, 0.02)
			_box(s, Vector3(0, 0.72, 0.2), Vector3(1.05, 0.1, 1.05), I, r, 0.01)
			_studs(g, r, Vector3(0, 0.55, 0.67), 0.8, 1, I)
			for i in 3: _ball(s, r, Vector3(r.randf_range(-1.4, 1.4), 0.1, r.randf_range(0.5, 1.0)), 0.15, Vector3(1, 0.7, 1))
	var parts := [[s, ped_stone(kind)], [g, Props3D.gem_mat(PED_GLOW[clampi(kind, 0, 3)])]]
	if kind == 3:
		var cr := _st()
		for i in 7:
			var a := r.randf() * TAU
			var p := Vector3(cos(a), 0, sin(a)) * 2.2 * r.randf_range(0.9, 1.3)
			Props3D._crystal_st(cr, r.randf_range(0.1, 0.18), r.randf_range(0.4, 0.9), Vector3(r.randf_range(-0.4, 0.4), 0, r.randf_range(-0.4, 0.4)), Transform3D(Basis(), p))
		parts.append([cr, Props3D.gem_mat(Color(0.8, 0.5, 1))])
	var m := Props3D._wood_mesh(parts)
	_meshes[key] = m
	return m
