class_name Trees3D
## 3D trees: bark trunks and branches (Props3D bark) under clumps of leaves
## (shaders/leaf.gdshader: sway, a palette per season, bare in winter for
## the ones that drop their leaves). Three takes of each kind, bigger than
## the old sprites.

static var _meshes := {}
static var _mats := {}

## Leaf palettes: [spring x4, summer x4, autumn x4].
static func _p(sp: Array, su: Array, au: Array) -> Array: return sp + su + au
const G0 := [Color(0.13, 0.3, 0.12), Color(0.2, 0.42, 0.15), Color(0.3, 0.55, 0.2), Color(0.45, 0.68, 0.27)]
const G_SPRING := [Color(0.2, 0.38, 0.12), Color(0.32, 0.52, 0.17), Color(0.46, 0.66, 0.24), Color(0.62, 0.8, 0.34)]
const G_LIGHT := [Color(0.22, 0.4, 0.14), Color(0.34, 0.55, 0.2), Color(0.48, 0.68, 0.26), Color(0.64, 0.8, 0.36)]
const G_DARK := [Color(0.06, 0.2, 0.14), Color(0.1, 0.3, 0.2), Color(0.16, 0.4, 0.26), Color(0.26, 0.52, 0.32)]
const AU_ORANGE := [Color(0.42, 0.18, 0.06), Color(0.66, 0.32, 0.1), Color(0.84, 0.5, 0.16), Color(0.95, 0.68, 0.3)]
const AU_YELLOW := [Color(0.5, 0.36, 0.08), Color(0.74, 0.58, 0.14), Color(0.9, 0.76, 0.25), Color(0.98, 0.9, 0.45)]
const AU_RED := [Color(0.4, 0.06, 0.06), Color(0.62, 0.12, 0.1), Color(0.8, 0.22, 0.14), Color(0.92, 0.4, 0.24)]
const PINK := [Color(0.62, 0.32, 0.45), Color(0.82, 0.5, 0.64), Color(0.94, 0.68, 0.8), Color(1.0, 0.85, 0.9)]
const PALM := [Color(0.12, 0.32, 0.1), Color(0.2, 0.48, 0.14), Color(0.34, 0.64, 0.2), Color(0.5, 0.78, 0.3)]
const SAVANNA := [Color(0.3, 0.4, 0.08), Color(0.48, 0.58, 0.12), Color(0.66, 0.74, 0.2), Color(0.82, 0.86, 0.36)]
const STRAW := [Color(0.48, 0.4, 0.12), Color(0.66, 0.56, 0.2), Color(0.8, 0.7, 0.3), Color(0.9, 0.82, 0.45)]
const SWAMP := [Color(0.1, 0.2, 0.1), Color(0.18, 0.3, 0.13), Color(0.28, 0.4, 0.17), Color(0.4, 0.52, 0.24)]
const HAUNT := [Color(0.14, 0.1, 0.2), Color(0.24, 0.17, 0.32), Color(0.34, 0.25, 0.44), Color(0.46, 0.36, 0.56)]
const ASH := [Color(0.26, 0.26, 0.27), Color(0.4, 0.4, 0.41), Color(0.54, 0.54, 0.54), Color(0.68, 0.68, 0.67)]
const GOLD_AU := [Color(0.56, 0.4, 0.06), Color(0.82, 0.62, 0.1), Color(0.96, 0.8, 0.2), Color(1.0, 0.94, 0.5)]
const JOSHUA := [Color(0.18, 0.3, 0.16), Color(0.3, 0.44, 0.22), Color(0.42, 0.56, 0.3), Color(0.56, 0.68, 0.4)]
const FROST := [Color(0.06, 0.18, 0.17), Color(0.1, 0.27, 0.26), Color(0.2, 0.38, 0.36), Color(0.46, 0.6, 0.58)]
const TAIGA := [Color(0.05, 0.16, 0.16), Color(0.08, 0.25, 0.24), Color(0.13, 0.34, 0.3), Color(0.22, 0.46, 0.38)]
const GLOW := [Color(0.05, 0.16, 0.16), Color(0.08, 0.24, 0.24), Color(0.14, 0.34, 0.32), Color(0.22, 0.46, 0.42)]

const BARKS := {
	"palm": [Color(0.38, 0.28, 0.16), Color(0.52, 0.4, 0.24), Color(0.64, 0.52, 0.32), Color(0.74, 0.63, 0.42), 4, Color(0.3, 0.2, 0.1), null, 2.0],
	"dead": [Color(0.4, 0.38, 0.35), Color(0.56, 0.54, 0.5), Color(0.68, 0.66, 0.62), Color(0.8, 0.78, 0.74), 6, Color(0.25, 0.24, 0.22), null, 2.0],
	"haunted": [Color(0.12, 0.09, 0.14), Color(0.2, 0.16, 0.23), Color(0.28, 0.23, 0.32), Color(0.36, 0.3, 0.4), 6, Color(0.06, 0.04, 0.08), null, 2.0],
	"ash": [Color(0.12, 0.11, 0.11), Color(0.2, 0.19, 0.19), Color(0.3, 0.29, 0.28), Color(0.4, 0.39, 0.38), 6, Color(0.06, 0.06, 0.06), null, 2.0],
	"mangrove": [Color(0.24, 0.2, 0.16), Color(0.36, 0.31, 0.25), Color(0.47, 0.42, 0.34), Color(0.58, 0.53, 0.44), 6, Color(0.14, 0.11, 0.08), null, 2.0],
	"bamboo": [Color(0.22, 0.4, 0.12), Color(0.36, 0.58, 0.18), Color(0.5, 0.72, 0.26), Color(0.66, 0.84, 0.38), 4, Color(0.2, 0.3, 0.1), null, 2.0],
	"baobab": [Color(0.32, 0.26, 0.22), Color(0.48, 0.4, 0.33), Color(0.6, 0.52, 0.44), Color(0.7, 0.63, 0.55), 6, Color(0.2, 0.15, 0.12), null, 2.0],
	"redwood": [Color(0.28, 0.1, 0.06), Color(0.44, 0.18, 0.1), Color(0.58, 0.26, 0.15), Color(0.68, 0.36, 0.22), 6, Color(0.16, 0.05, 0.03), null, 2.0],
	"joshua": [Color(0.3, 0.24, 0.16), Color(0.44, 0.36, 0.24), Color(0.56, 0.47, 0.32), Color(0.66, 0.57, 0.4), 1, Color(0.2, 0.15, 0.1), null, 2.0],
	"swamp": [Color(0.14, 0.12, 0.08), Color(0.22, 0.19, 0.13), Color(0.31, 0.27, 0.19), Color(0.4, 0.35, 0.25), 6, Color(0.08, 0.06, 0.04), Props3D.MOSS, 0.5],
}

static func bark(kind: String) -> ShaderMaterial:
	if Props3D.BARK.has(kind): return Props3D.bark_mat(kind)
	var key := "tbark:" + kind
	if _mats.has(key): return _mats[key]
	var m := Props3D.spec_mat(key, BARKS[kind])
	m.set_shader_parameter("moss_on", kind == "swamp")
	m.set_shader_parameter("bark_dash", false)
	_mats[key] = m
	return m

static func leaves(key: String, pal: Array, deciduous := false, snow := false, sway := 0.02, dots := 0.0, accent := Color.WHITE, glow := false, outline := true) -> ShaderMaterial:
	if _mats.has("leaf:" + key): return _mats["leaf:" + key]
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/leaf.gdshader")
	m.set_shader_parameter("pal", PackedColorArray(pal))
	m.set_shader_parameter("deciduous", deciduous)
	m.set_shader_parameter("evergreen_snow", snow)
	m.set_shader_parameter("sway", sway)
	m.set_shader_parameter("dots", dots)
	m.set_shader_parameter("accent", accent)
	m.set_shader_parameter("glow", glow)
	var o := ShaderMaterial.new()
	o.shader = load("res://shaders/leaf_outline.gdshader")
	o.set_shader_parameter("col", (pal[4] as Color) * 0.45)
	o.set_shader_parameter("sway", sway)
	o.set_shader_parameter("deciduous", deciduous)
	if not key.begins_with("p_"):
		m.set_shader_parameter("tree", true)
		o.set_shader_parameter("tree", true)
	if outline: m.next_pass = o
	_mats["leaf:" + key] = m
	return m

# ---------------------------------------------------------------- parts

static func _dir_basis(d: Vector3) -> Basis:
	d = d.normalized()
	if absf(d.y) > 0.999: return Basis() if d.y > 0 else Basis(Vector3.RIGHT, PI)
	return Basis(Vector3.UP.cross(d).normalized(), Vector3.UP.angle_to(d))

## A limb from `at` along `d`, tapering (a cone with a few rings).
static func _limb(st: SurfaceTool, rng: RandomNumberGenerator, at: Vector3, d: Vector3, len: float, r: float) -> Vector3:
	Props3D._cone_st(st, rng, r, len * 1.15, 6, 3, 0.06, 0.04, Transform3D(_dir_basis(d), at))
	return at + d.normalized() * len

## A leafy clump: a lumpy ball, squashed by `flat`.
static func _clump(st: SurfaceTool, rng: RandomNumberGenerator, at: Vector3, w: float, flat := 1.0) -> void:
	Props3D._rock_st(st, rng, w, "boulder", Transform3D(Basis.from_scale(Vector3(1, flat * 1.5, 1)), at - Vector3(0, w * 0.2 * flat, 0)))

## A flat strip both ways round (fronds, hanging strands): from `at` along
## `d`, drooping by `droop`, `w` wide at the base.
static func _strip(st: SurfaceTool, at: Vector3, d: Vector3, len: float, w: float, droop: float, n := 5) -> void:
	var side: Vector3 = d.cross(Vector3.UP).normalized() if absf(d.normalized().y) < 0.99 else Vector3.RIGHT
	var pts: Array = []
	for k in n + 1:
		var t: float = float(k) / n
		pts.append(at + d.normalized() * len * t - Vector3(0, droop * t * t * len, 0))
	for k in n:
		var t0: float = float(k) / n
		var t1: float = float(k + 1) / n
		var w0: float = w * (1.0 - t0 * 0.85) * (0.6 + 0.4 * sin(t0 * PI + 0.4))
		var w1: float = w * (1.0 - t1 * 0.85) * (0.6 + 0.4 * sin(t1 * PI + 0.4))
		var a0: Vector3 = pts[k] - side * w0
		var a1: Vector3 = pts[k] + side * w0
		var b0: Vector3 = pts[k + 1] - side * w1
		var b1: Vector3 = pts[k + 1] + side * w1
		var up: Vector3 = (b0 - a0).cross(a1 - a0).normalized()
		for face in [[a0, a1, b1], [a0, b1, b0]]:
			Props3D._face(st, face[0], face[1], face[2], (face[0] + face[1] + face[2]) / 3.0 - up, Transform3D.IDENTITY)
			Props3D._face(st, face[0], face[1], face[2], (face[0] + face[1] + face[2]) / 3.0 + up, Transform3D.IDENTITY)

## A palm frond: a drooping rib with paired leaflets hanging off it.
static func _frond(st: SurfaceTool, rng: RandomNumberGenerator, at: Vector3, d: Vector3, len: float, droop: float) -> void:
	var dn := d.normalized()
	var side: Vector3 = dn.cross(Vector3.UP).normalized() if absf(dn.y) < 0.99 else Vector3.RIGHT
	_strip(st, at, d, len, 0.05, droop, 4)
	var n := 9
	for i in range(1, n):
		var t: float = float(i) / n
		var p: Vector3 = at + dn * len * t - Vector3(0, droop * t * t * len, 0)
		var ll: float = len * 0.32 * sin(PI * (0.15 + 0.85 * t)) + 0.08
		for sg in [-1.0, 1.0]:
			var ld: Vector3 = (side * sg + dn * 0.55 + Vector3(0, -0.45 - 0.3 * t, 0)).normalized()
			_strip(st, p, ld, ll * rng.randf_range(0.85, 1.1), 0.1, 0.15, 1)

static func _mesh(key: String, parts: Array) -> ArrayMesh:
	_meshes[key] = Props3D._wood_mesh(parts)
	return _meshes[key]

# ---------------------------------------------------------------- kinds

## Every tree kind and its three takes.
const KINDS := ["oak", "birch", "maple", "blossom", "spruce", "pine", "taiga", "palm", "acacia", "jungle", "mangrove",
	"willow", "swamp", "roots", "dead", "glow", "haunted", "ash", "bamboo", "berry",
	# New: baobab (savanna), redwood (giant forest), cypress (swamp, with
	# knees), aspen (white groves, gold in autumn), joshua (desert), banyan
	# (jungle, hanging roots), ginkgo (bright yellow autumn), fir (frosted, alpine).
	"baobab", "redwood", "cypress", "aspen", "joshua", "banyan", "ginkgo", "fir"]

static func tree(kind: String, v: int, berry := Color(0.85, 0.15, 0.2)) -> ArrayMesh:
	var key := "tree:%s:%d:%s" % [kind, v, berry.to_html()]
	if _meshes.has(key): return _meshes[key]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(key)
	var bk := _new()
	var cut := _new()
	var lf := _new()
	var bark_kind := "oak"
	var lmat: ShaderMaterial
	var lean := Vector3(rng.randf_range(-0.15, 0.15), 1, rng.randf_range(-0.15, 0.15)).normalized()
	match kind:
		"oak", "maple", "berry", "swamp", "glow", "haunted", "ash":
			var big: float = {"oak": 1.0, "maple": 0.95, "berry": 0.75, "swamp": 0.85, "glow": 0.8, "haunted": 0.75, "ash": 0.8}[kind] as float
			big *= [1.0, 1.15, 0.9][v]
			var th: float = 2.6 * big
			Props3D._tube(bk, cut, rng, th, 0.36 * big, 0.28 * big, Transform3D.IDENTITY, 4 if kind != "berry" else 3)
			var top: Vector3 = Vector3(0, th, 0)
			var tips: Array = []
			for k in 3 + v:
				var an: float = TAU * k / (3 + v) + rng.randf() * 0.5
				var d: Vector3 = Vector3(cos(an) * 0.8, 1.0, sin(an) * 0.8)
				var tip: Vector3 = _limb(bk, rng, top - Vector3(0, 0.3, 0), d, 1.6 * big, 0.16 * big)
				tips.append(tip)
				# Twigs inside the crown: what shows when the leaves are gone.
				for w in 3:
					var ta: float = an + rng.randf_range(-1.0, 1.0)
					var tw: Vector3 = _limb(bk, rng, tip, Vector3(cos(ta), rng.randf_range(0.4, 1.2), sin(ta)), rng.randf_range(0.5, 0.8) * big, 0.07 * big)
					_limb(bk, rng, tw, Vector3(cos(ta + 0.7), 1.0, sin(ta + 0.7)), 0.35 * big, 0.035 * big)
			tips.append(top + Vector3(0, 1.8 * big, 0))
			for t: Vector3 in tips:
				_clump(lf, rng, t, rng.randf_range(2.0, 2.6) * big, 0.8)
			if kind == "haunted" or kind == "ash":
				# Thinner crowns: bare twisted limbs show through.
				for k in 3: _limb(bk, rng, top, Vector3(rng.randf_range(-1, 1), 0.6, rng.randf_range(-1, 1)), 2.2 * big, 0.1 * big)
			bark_kind = {"swamp": "swamp", "haunted": "haunted", "ash": "ash"}.get(kind, "oak")
			match kind:
				"oak": lmat = leaves("oak", G_SPRING + G0 + AU_ORANGE, true)
				"maple": lmat = leaves("maple", G_SPRING + G0 + AU_RED, true)
				"berry": lmat = leaves("berry" + berry.to_html(), G_LIGHT + G0 + AU_YELLOW, false, false, 0.02, 0.22, berry)
				"swamp": lmat = leaves("swamp", SWAMP + SWAMP + SWAMP, false)
				"glow": lmat = leaves("glow", GLOW + GLOW + GLOW, false, false, 0.015, 0.18, Color(1.0, 0.9, 0.4), true)
				"haunted": lmat = leaves("haunted", HAUNT + HAUNT + HAUNT, false, false, 0.01)
				_: lmat = leaves("ash", ASH + ASH + ASH, false, false, 0.01)
		"birch":
			var th: float = [5.0, 6.0, 4.4][v]
			Props3D._tube(bk, cut, rng, th, 0.22, 0.17, Transform3D(Basis(Vector3(lean.z, 0, -lean.x).normalized(), 0.06 * (v - 1) + 0.001), Vector3.ZERO), 0)
			for k in 4 + v:
				var y: float = th * 0.5 + k * 0.85
				var an: float = rng.randf() * TAU + k * 2.3
				# A thin upswept branch with twigs under each clump (bare in winter).
				var tip: Vector3 = _limb(bk, rng, Vector3(0, y, 0), Vector3(cos(an), 1.3, sin(an)), 0.9, 0.06)
				for w in 2:
					var ta: float = an + (w - 0.5) * 1.4
					_limb(bk, rng, tip, Vector3(cos(ta), 1.4, sin(ta)), 0.5, 0.03)
				_clump(lf, rng, tip + Vector3(0, 0.3, 0), rng.randf_range(1.4, 1.8), 1.1)
			bark_kind = "birch"
			lmat = leaves("birch", G_SPRING + G_LIGHT + AU_YELLOW, true, false, 0.025)
		"blossom":
			Props3D._tube(bk, cut, rng, 1.8, 0.32, 0.26, Transform3D.IDENTITY, 3)
			for k in 2 + (v % 2):
				var an: float = TAU * k / (2 + (v % 2)) + rng.randf()
				var tip: Vector3 = _limb(bk, rng, Vector3(0, 1.6, 0), Vector3(cos(an), 0.9, sin(an)), 2.2, 0.17)
				for c in 2: _clump(lf, rng, tip + Vector3(rng.randf_range(-0.6, 0.6), c * 0.6, rng.randf_range(-0.6, 0.6)), rng.randf_range(2.0, 2.5), 0.7)
			_clump(lf, rng, Vector3(0, 3.6, 0), 2.6, 0.7)
			lmat = leaves("blossom", PINK + G0 + AU_ORANGE, true, false, 0.02, 0.0)
		"spruce", "taiga":
			var tiers: int = [7, 8, 6][v]
			var hh: float = [8.0, 9.5, 7.0][v] * (0.9 if kind == "taiga" else 1.0)
			Props3D._tube(bk, cut, rng, hh * 0.4, 0.3, 0.22, Transform3D.IDENTITY, 3)
			for k in tiers:
				var t: float = float(k) / tiers
				var r: float = lerpf(2.2, 0.55, t) * (0.85 if kind == "taiga" else 1.0)
				Props3D._cone_st(lf, rng, r, hh * 0.32, 9, 2, 0.14, 0.03, Transform3D(Basis(), Vector3(0, hh * 0.16 + t * hh * 0.72, 0)))
			bark_kind = "spruce"
			lmat = leaves(kind, (G_DARK + G_DARK + G_DARK) if kind == "spruce" else (TAIGA + TAIGA + TAIGA), false, true, 0.01)
		"pine":
			var hh: float = [8.5, 10.0, 7.5][v]
			Props3D._tube(bk, cut, rng, hh * 0.75, 0.3, 0.2, Transform3D.IDENTITY, 3)
			for k in 5 + v:
				var an: float = rng.randf() * TAU
				var y: float = hh * (0.5 + 0.08 * k)
				var tip: Vector3 = _limb(bk, rng, Vector3(0, y, 0), Vector3(cos(an), 0.35, sin(an)), rng.randf_range(0.8, 1.4), 0.09)
				_clump(lf, rng, tip + Vector3(0, 0.2, 0), rng.randf_range(1.3, 1.8), 0.55)
			_clump(lf, rng, Vector3(0, hh * 0.95, 0), 1.6, 0.6)
			bark_kind = "spruce"
			lmat = leaves("pine", G_DARK + G_DARK + G_DARK, false, true, 0.012)
		"palm":
			# A curving trunk of rings, a crown of drooping fronds, coconuts.
			var segs := 8
			var bend: Vector3 = Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)).normalized() * [0.06, 0.1, 0.03][v]
			var at: Vector3 = Vector3.ZERO
			var d: Vector3 = Vector3.UP
			var sl: float = [0.95, 1.05, 0.85][v]
			for k in segs:
				var xf: Transform3D = Transform3D(_dir_basis(d), at)
				Props3D._tube(bk, cut, rng, sl * 1.02, 0.26 - k * 0.012, 0.25 - k * 0.012, xf, 0, 0.0, 0.0, false, 7, 1)
				at += d * sl
				d = (d + bend).normalized()
			# Two rings of feathery fronds (outer drooping, inner rising) and a
			# skirt of dry ones hanging under the crown.
			var nf := 10
			for k in nf:
				var an: float = TAU * k / nf + rng.randf_range(-0.2, 0.2)
				_frond(lf, rng, at, Vector3(cos(an), rng.randf_range(0.15, 0.45), sin(an)), rng.randf_range(3.0, 3.7), 0.5)
			for k in 5:
				var an: float = TAU * (k + 0.5) / 5.0 + rng.randf_range(-0.3, 0.3)
				_frond(lf, rng, at + Vector3(0, 0.1, 0), Vector3(cos(an) * 0.5, 1.0, sin(an) * 0.5), rng.randf_range(1.6, 2.1), 0.25)
			for k in 4:
				var an: float = TAU * k / 4.0 + rng.randf_range(-0.4, 0.4)
				_strip(bk, at - Vector3(0, 0.25, 0), Vector3(cos(an) * 0.35, -1.0, sin(an) * 0.35), rng.randf_range(1.2, 1.7), 0.16, 0.0, 2)
			for k in 3: Props3D._rock_st(cut, rng, 0.32, "boulder", Transform3D(Basis(), at + Vector3(cos(k * 2.1), -0.35, sin(k * 2.1)) * 0.3))
			bark_kind = "palm"
			lmat = leaves("palm", PALM + PALM + PALM, false, false, 0.03)
		"acacia":
			var trunk_top := Vector3(rng.randf_range(-0.4, 0.4), 3.0, rng.randf_range(-0.4, 0.4))
			Props3D._tube(bk, cut, rng, 2.0, 0.3, 0.24, Transform3D.IDENTITY, 3)
			for k in 3:
				var an: float = TAU * k / 3.0 + rng.randf()
				var tip: Vector3 = _limb(bk, rng, Vector3(0, 1.8, 0), Vector3(cos(an) * 1.1, 1.0, sin(an) * 1.1), 2.6, 0.15)
				_clump(lf, rng, tip + Vector3(0, 0.3, 0), [3.2, 3.8, 2.8][v], 0.32)
			lmat = leaves("acacia", SAVANNA + SAVANNA + STRAW, false, false, 0.015)
		"jungle":
			var hh: float = [7.5, 9.0, 6.5][v]
			Props3D._tube(bk, cut, rng, hh, 0.38, 0.28, Transform3D.IDENTITY, 5)
			for k in 4:
				var an: float = TAU * k / 4.0 + rng.randf()
				_clump(lf, rng, Vector3(cos(an) * 1.3, hh + rng.randf_range(-0.3, 0.5), sin(an) * 1.3), 2.4, 0.6)
				# Vines hanging off the crown.
				for s in 2:
					var va: float = an + rng.randf_range(-0.4, 0.4)
					_strip(lf, Vector3(cos(va) * 1.9, hh - 0.3, sin(va) * 1.9), Vector3(cos(va) * 0.05, -1, sin(va) * 0.05), rng.randf_range(2.0, 3.6), 0.12, 0.0, 4)
			_clump(lf, rng, Vector3(0, hh + 0.8, 0), 2.6, 0.6)
			lmat = leaves("jungle", G_DARK + G_DARK + G_DARK, false, false, 0.012)
		"mangrove":
			Props3D._tube(bk, cut, rng, 3.2, 0.26, 0.22, Transform3D(Basis(), Vector3(0, 1.0, 0)), 0)
			for k in 6:
				var an: float = TAU * k / 6.0 + rng.randf() * 0.4
				_limb(bk, rng, Vector3(0, 1.4, 0), Vector3(cos(an), -0.9, sin(an)), 1.9, 0.1)
			for k in 3 + v:
				var an: float = TAU * k / (3 + v)
				_clump(lf, rng, Vector3(cos(an) * 1.0, 4.4 + rng.randf() * 0.5, sin(an) * 1.0), 2.2, 0.7)
			bark_kind = "mangrove"
			lmat = leaves("mangrove", G0 + G0 + G0, false, false, 0.015)
		"willow":
			Props3D._tube(bk, cut, rng, 2.8, 0.42, 0.32, Transform3D.IDENTITY, 4)
			var crown: Array = []
			for k in 4:
				var an: float = TAU * k / 4.0 + rng.randf()
				crown.append(Vector3(cos(an) * 1.2, 4.2 + rng.randf() * 0.6, sin(an) * 1.2))
			for c: Vector3 in crown: _clump(lf, rng, c, 2.4, 0.6)
			for k in [22, 28, 18][v]:
				var an: float = TAU * k / 22.0 + rng.randf_range(-0.1, 0.1)
				var r: float = rng.randf_range(1.8, 2.5)
				_strip(lf, Vector3(cos(an) * r, 4.6, sin(an) * r), Vector3(cos(an) * 0.15, -1, sin(an) * 0.15), rng.randf_range(2.4, 3.6), 0.16, 0.0, 4)
			bark_kind = "swamp"
			lmat = leaves("willow", G_SPRING + G_LIGHT + AU_YELLOW, false, false, 0.03)
		"roots":
			Props3D._tube(bk, cut, rng, 3.4, 0.5, 0.32, Transform3D.IDENTITY, 7)
			for k in 3: _clump(lf, rng, Vector3(cos(k * 2.1) * 0.9, 5.0 + k * 0.3, sin(k * 2.1) * 0.9), 2.3, 0.8)
			bark_kind = "swamp"
			lmat = leaves("roots", SWAMP + SWAMP + SWAMP)
		"dead":
			var th: float = [4.5, 5.5, 3.6][v]
			Props3D._tube(bk, cut, rng, th, 0.32, 0.18, Transform3D.IDENTITY, 4, 0.0, 0.3)
			for k in 5 + v:
				var y: float = th * rng.randf_range(0.4, 0.95)
				var an: float = rng.randf() * TAU
				var tip: Vector3 = _limb(bk, rng, Vector3(0, y, 0), Vector3(cos(an), rng.randf_range(0.3, 1.0), sin(an)), rng.randf_range(1.0, 2.0), 0.09)
				_limb(bk, rng, tip, Vector3(cos(an + 0.8), 0.8, sin(an + 0.8)), 0.8, 0.05)
			bark_kind = "dead"
			lmat = leaves("none", G0 + G0 + G0)
		"bamboo":
			for k in [7, 10, 5][v]:
				var at: Vector3 = Vector3(rng.randf_range(-0.6, 0.6), 0, rng.randf_range(-0.6, 0.6))
				var hh: float = rng.randf_range(4.5, 7.0)
				var tilt: Basis = Basis(Vector3(at.z, 0, -at.x).normalized() if at.length() > 0.05 else Vector3.RIGHT, at.length() * 0.12)
				Props3D._tube(bk, cut, rng, hh, 0.1, 0.08, Transform3D(tilt, at), 0, 0.0, 0.0, false, 6, 6)
				var top: Vector3 = at + tilt * Vector3(0, hh, 0)
				for s in 4:
					var an: float = rng.randf() * TAU
					_strip(lf, top - Vector3(0, s * 0.6, 0), Vector3(cos(an), 0.2, sin(an)), 1.1, 0.12, 0.4, 3)
			bark_kind = "bamboo"
			lmat = leaves("bamboo", G_LIGHT + G_LIGHT + AU_YELLOW, false, false, 0.03)
		"baobab":
			# A fat bottle trunk, short stubby limbs, a thin flat crown.
			var hh: float = [6.0, 7.0, 5.2][v]
			Props3D._tube(bk, cut, rng, hh, 1.1, 0.75, Transform3D.IDENTITY, 0, 0.0, 0.0, false, 12, 5)
			for k in 6 + v:
				var an: float = TAU * k / (6 + v) + rng.randf() * 0.3
				var tip: Vector3 = _limb(bk, rng, Vector3(0, hh - 0.2, 0), Vector3(cos(an), 0.7, sin(an)), rng.randf_range(1.4, 2.0), 0.2)
				_clump(lf, rng, tip + Vector3(0, 0.15, 0), rng.randf_range(1.2, 1.6), 0.45)
			bark_kind = "baobab"
			lmat = leaves("baobab", SAVANNA + SAVANNA + STRAW, true, false, 0.01)
		"redwood":
			# Giant: a tall red trunk bare a long way up, narrow crown on top.
			var hh: float = [14.0, 17.0, 12.0][v]
			Props3D._tube(bk, cut, rng, hh * 0.68, 0.85, 0.45, Transform3D.IDENTITY, 6, 0.0, 0.0, false, 12, 6)
			for k in 7:
				var t: float = float(k) / 7.0
				Props3D._cone_st(lf, rng, lerpf(2.6, 0.8, t), hh * 0.22, 9, 2, 0.16, 0.03, Transform3D(Basis(), Vector3(0, hh * (0.5 + t * 0.42), 0)))
			bark_kind = "redwood"
			lmat = leaves("redwood", G_DARK + G_DARK + G_DARK, false, true, 0.008)
		"cypress":
			# Bald cypress: flared base, knees poking up round it, a feathery crown.
			Props3D._tube(bk, cut, rng, 5.0, 0.7, 0.3, Transform3D.IDENTITY, 0, 0.0, 0.0, false, 10, 5)
			for k in 5 + v:
				var an: float = rng.randf() * TAU
				var r: float = rng.randf_range(1.0, 2.2)
				Props3D._cone_st(bk, rng, 0.12, rng.randf_range(0.35, 0.7), 5, 2, 0.1, 0.05, Transform3D(Basis(), Vector3(cos(an) * r, 0, sin(an) * r)))
			for k in 4:
				_clump(lf, rng, Vector3(rng.randf_range(-0.8, 0.8), 5.0 + k * 1.0, rng.randf_range(-0.8, 0.8)), 2.4 - k * 0.35, 0.55)
			bark_kind = "swamp"
			lmat = leaves("cypress", G_SPRING + SWAMP + AU_ORANGE, true, false, 0.02)
		"aspen":
			# Slim white trunks with dark eyes, small round crowns, gold in autumn.
			var hh: float = [6.5, 7.5, 5.5][v]
			Props3D._tube(bk, cut, rng, hh, 0.17, 0.12, Transform3D(Basis(Vector3(lean.z, 0, -lean.x).normalized(), 0.05), Vector3.ZERO), 0)
			for k in 3:
				var an: float = rng.randf() * TAU + k * 2.1
				var tip: Vector3 = _limb(bk, rng, Vector3(0, hh * 0.6 + k * 0.8, 0), Vector3(cos(an), 1.6, sin(an)), 0.7, 0.05)
				for w in 2: _limb(bk, rng, tip, Vector3(cos(an + w * 1.3 - 0.6), 1.5, sin(an + w * 1.3 - 0.6)), 0.45, 0.025)
				_clump(lf, rng, tip + Vector3(0, 0.3, 0), 1.6 - k * 0.2, 0.9)
			bark_kind = "birch"
			lmat = leaves("aspen", G_SPRING + G_LIGHT + GOLD_AU, true, false, 0.035)
		"joshua":
			# Desert: a shaggy trunk forking into arms, spiky tufts at the ends.
			var hh: float = [3.2, 4.0, 2.6][v]
			Props3D._tube(bk, cut, rng, hh, 0.3, 0.24, Transform3D.IDENTITY, 0)
			var arms: Array = [Vector3(0, hh, 0)]
			for k in 2 + v:
				var an: float = TAU * k / (2 + v) + rng.randf()
				var tip: Vector3 = _limb(bk, rng, Vector3(0, hh - 0.3, 0), Vector3(cos(an), 0.9, sin(an)), rng.randf_range(1.0, 1.6), 0.18)
				arms.append(tip)
				if rng.randf() < 0.5: arms.append(_limb(bk, rng, tip, Vector3(cos(an + 1.0), 1.0, sin(an + 1.0)), 0.8, 0.13))
			for a: Vector3 in arms:
				_clump(lf, rng, a + Vector3(0, 0.15, 0), 0.7, 1.0)
				for s in 9:
					var an: float = TAU * s / 9.0
					var d: Vector3 = Vector3(cos(an), rng.randf_range(-0.2, 0.9), sin(an))
					Props3D._cone_st(lf, rng, 0.11, rng.randf_range(0.6, 0.85), 4, 2, 0.0, 0.0, Transform3D(_dir_basis(d), a + Vector3(0, 0.15, 0)))
			bark_kind = "joshua"
			lmat = leaves("joshua", JOSHUA + JOSHUA + JOSHUA, false, false, 0.005)
		"banyan":
			# Jungle: wide crown on several trunks, roots hanging down to the ground.
			Props3D._tube(bk, cut, rng, 4.5, 0.7, 0.5, Transform3D.IDENTITY, 6)
			for k in 3:
				var an: float = TAU * k / 3.0 + rng.randf()
				Props3D._tube(bk, cut, rng, 4.8, 0.22, 0.2, Transform3D(Basis(), Vector3(cos(an) * 2.6, 0, sin(an) * 2.6)), 0)
			for k in 5 + v:
				var an: float = TAU * k / (5 + v) + rng.randf() * 0.4
				_clump(lf, rng, Vector3(cos(an) * 2.8, 5.4 + rng.randf() * 0.6, sin(an) * 2.8), 2.8, 0.55)
				var rr: float = rng.randf_range(1.5, 3.4)
				Props3D._cone_st(bk, rng, 0.06, 4.8, 4, 3, 0.05, 0.02, Transform3D(Basis(Vector3.RIGHT, PI), Vector3(cos(an + 0.4) * rr, 5.0, sin(an + 0.4) * rr)))
			_clump(lf, rng, Vector3(0, 6.4, 0), 3.2, 0.55)
			lmat = leaves("banyan", G_DARK + G0 + G0, false, false, 0.012)
		"ginkgo":
			# Upright, fan-shaped crown; blazing yellow in autumn.
			var hh: float = [4.0, 5.0, 3.4][v]
			Props3D._tube(bk, cut, rng, hh, 0.3, 0.22, Transform3D.IDENTITY, 3)
			for k in 5:
				var an: float = TAU * k / 5.0 + rng.randf() * 0.3
				var tip: Vector3 = _limb(bk, rng, Vector3(0, hh * 0.6 + k * 0.3, 0), Vector3(cos(an) * 0.6, 1.0, sin(an) * 0.6), 1.8, 0.1)
				_clump(lf, rng, tip, 1.8, 1.0)
			lmat = leaves("ginkgo", G_SPRING + G_LIGHT + GOLD_AU, true, false, 0.025)
		"fir":
			# Alpine: a slim spire of drooping tiers, frosted blue-green.
			var tiers: int = [9, 11, 8][v]
			var hh: float = [8.0, 10.0, 6.5][v]
			Props3D._tube(bk, cut, rng, hh * 0.3, 0.24, 0.2, Transform3D.IDENTITY, 0)
			for k in tiers:
				var t: float = float(k) / tiers
				Props3D._cone_st(lf, rng, lerpf(1.6, 0.35, t), hh * 0.24, 8, 2, 0.12, 0.02, Transform3D(Basis(), Vector3(0, hh * 0.12 + t * hh * 0.8, 0)))
			bark_kind = "spruce"
			lmat = leaves("fir", FROST + FROST + FROST, false, true, 0.01)
	var sw: float = lmat.get_shader_parameter("sway")
	return _mesh(key, [[bk, _swayed(bark(bark_kind), sw)], [cut, _swayed(Props3D.cut_mat("spruce" if bark_kind == "spruce" else ("birch" if bark_kind == "birch" else "oak")), sw)], [lf, lmat]])

## A copy of a bark/cut material that bends with the tree's leaves.
static func _swayed(m: ShaderMaterial, sw: float) -> ShaderMaterial:
	var key := "sw:%d:%.4f" % [m.get_instance_id(), sw]
	if _mats.has(key): return _mats[key]
	var c := m.duplicate() as ShaderMaterial
	c.set_shader_parameter("tree_sway", sw)
	if m.next_pass != null:
		var o := m.next_pass.duplicate() as ShaderMaterial
		o.set_shader_parameter("tree_sway", sw)
		c.next_pass = o
	_mats[key] = c
	return c

static func _new() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st

## Groups of trees that spawn together: [kind, take, offset, yaw, scale].
const CLUSTERS := {
	"oak_grove": ["oak", 5, 3.2], "birch_stand": ["birch", 6, 1.8], "spruce_clump": ["spruce", 5, 2.6],
	"palm_trio": ["palm", 3, 2.0], "bamboo_thicket": ["bamboo", 5, 1.6], "redwood_grove": ["redwood", 4, 4.0],
	"aspen_grove": ["aspen", 8, 1.7], "maple_ring": ["maple", 4, 3.4], "fir_line": ["fir", 5, 1.9],
	"mixed_edge": ["oak|birch|maple", 5, 3.0], "dead_snag": ["dead|swamp", 3, 2.2], "cypress_knees": ["cypress", 3, 2.6],
}

static func cluster(name: String, seed: int) -> Array:
	var c: Array = CLUSTERS[name]
	var kinds: PackedStringArray = (c[0] as String).split("|")
	var n: int = c[1]
	var gap: float = c[2]
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var out: Array = []
	var spots: Array = []
	for k in n * 6:
		if spots.size() >= n: break
		var p: Vector3
		if name == "maple_ring":
			var an := TAU * spots.size() / n
			p = Vector3(cos(an), 0, sin(an)) * gap
		elif name == "fir_line":
			p = Vector3(spots.size() * gap - n * gap * 0.5, 0, rng.randf_range(-0.6, 0.6))
		else:
			p = Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)) * gap * sqrt(n)
		var ok := true
		for q: Vector3 in spots:
			if q.distance_to(p) < gap: ok = false
		if ok: spots.append(p)
	for p: Vector3 in spots:
		# Middle trees grow taller, edge ones smaller.
		var mid := 1.0 - clampf(p.length() / (gap * sqrt(n) * 1.2), 0.0, 1.0)
		out.append([kinds[rng.randi() % kinds.size()], rng.randi() % 3, p, rng.randf() * TAU, 0.8 + 0.3 * mid + rng.randf_range(-0.05, 0.05)])
	return out

# ---------------------------------------------------------------- world

## Old tree sprites -> [3D kind, size].
const SPRITES := {
	"tree_large1_oak1": ["oak", 1.0], "tree_large1_oak2": ["oak", 1.1], "tree_oak1": ["oak", 0.85],
	"tree_birch1": ["birch", 0.9], "tree_large1_birch1": ["birch", 1.05], "maple_tree1": ["maple", 0.85],
	"tree_large1_maple1": ["maple", 1.05], "blossom_tree1": ["blossom", 1.0], "tree_spruce1": ["fir", 1.0],
	"tree_spruce2": ["spruce", 1.0], "taiga_tree1": ["taiga", 1.0], "tree_pine1": ["pine", 1.0],
	"palm_tree2": ["palm", 1.0], "palm_tree3": ["palm", 0.9], "palm_tree4": ["palm", 1.1], "palm_tree5": ["palm", 1.0],
	"tree_savanna1": ["acacia", 1.0], "jungle_vinetree1": ["jungle", 1.0], "mangrove_tree1": ["mangrove", 1.0],
	"swamp_willowtree1": ["willow", 1.0], "swamp_tree10": ["swamp", 1.0], "swamp_roottree1": ["roots", 1.0],
	"swamp_deadtree1": ["dead", 1.0], "swamp_glowtree1": ["glow", 1.0], "haunted_tree1": ["haunted", 1.0],
	"ash_tree1": ["ash", 1.0], "bamboo1": ["bamboo", 1.0],
	"berrytree_cheri1": ["berry", 1.0], "berrytree_pecha1": ["berry", 1.0], "berrytree_persim1": ["berry", 1.0],
	"berrytree_rawst1": ["berry", 1.0], "berrytree_aspear1": ["berry", 1.0], "berrytree_chesto1": ["berry", 1.0],
	"berrytree_lum1": ["berry", 1.0],
}
const BERRY_COL := {"cheri": Color(0.9, 0.15, 0.2), "pecha": Color(1.0, 0.6, 0.75), "persim": Color(0.95, 0.5, 0.75),
	"rawst": Color(0.35, 0.75, 0.35), "aspear": Color(1.0, 0.9, 0.3), "chesto": Color(0.4, 0.3, 0.75), "lum": Color(0.45, 0.85, 0.35)}
## Trunk radius per kind, for the collider.
const TRUNK := {"oak": 0.38, "birch": 0.22, "maple": 0.34, "blossom": 0.32, "spruce": 0.3, "pine": 0.3, "taiga": 0.3,
	"palm": 0.26, "acacia": 0.3, "jungle": 0.38, "mangrove": 0.3, "willow": 0.42, "swamp": 0.32, "roots": 0.5,
	"dead": 0.32, "glow": 0.3, "haunted": 0.28, "ash": 0.3, "bamboo": 0.55, "berry": 0.27, "baobab": 1.0,
	"redwood": 0.8, "cypress": 0.6, "aspen": 0.18, "joshua": 0.3, "banyan": 0.7, "ginkgo": 0.3, "fir": 0.24}

## The 3D kind for a spot name ("tree3d_<kind>" or an old sprite), or "".
static func of(name: String) -> String:
	if name.begins_with("tree3d_"): return name.trim_prefix("tree3d_")
	return SPRITES[name][0] if SPRITES.has(name) else ""

static func size_of(name: String) -> float:
	return SPRITES[name][1] if SPRITES.has(name) else 1.0

static func mesh_for(name: String, v: int) -> ArrayMesh:
	var kind := of(name)
	if kind == "berry": return tree("berry", v, BERRY_COL.get(name.trim_prefix("berrytree_").trim_suffix("1"), Color.RED))
	return tree(kind, v)
