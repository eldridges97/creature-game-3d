class_name Plants3D
## Small 3D plants: bushes, encounter grass, flowers, mushrooms, cacti and
## ferns. Leafy parts use the tree leaf shader (sway, season palettes,
## snow), so they turn with the trees. Three takes each, bigger than the
## old sprites, plus clusters.

static var _meshes := {}

const BUSH_SU := [Color(0.1, 0.28, 0.1), Color(0.18, 0.4, 0.14), Color(0.28, 0.52, 0.18), Color(0.42, 0.66, 0.26)]
const BUSH_AU := [Color(0.38, 0.14, 0.06), Color(0.58, 0.26, 0.1), Color(0.76, 0.42, 0.16), Color(0.9, 0.6, 0.28)]
const SAV := [Color(0.34, 0.36, 0.08), Color(0.5, 0.52, 0.12), Color(0.66, 0.66, 0.2), Color(0.8, 0.78, 0.34)]
const HAUNT_B := [Color(0.12, 0.08, 0.2), Color(0.2, 0.14, 0.3), Color(0.3, 0.22, 0.42), Color(0.42, 0.34, 0.54)]
const GRASS_SP := [Color(0.16, 0.36, 0.1), Color(0.26, 0.5, 0.14), Color(0.38, 0.64, 0.2), Color(0.54, 0.78, 0.3)]
const GRASS_SU := [Color(0.08, 0.26, 0.08), Color(0.14, 0.38, 0.12), Color(0.22, 0.5, 0.16), Color(0.34, 0.62, 0.22)]
const GRASS_AU := [Color(0.36, 0.3, 0.1), Color(0.52, 0.44, 0.16), Color(0.66, 0.58, 0.24), Color(0.78, 0.7, 0.36)]
const FERN := [Color(0.06, 0.24, 0.1), Color(0.12, 0.36, 0.14), Color(0.2, 0.48, 0.2), Color(0.32, 0.6, 0.28)]
const CACTUS := [Color(0.12, 0.28, 0.14), Color(0.2, 0.4, 0.2), Color(0.3, 0.52, 0.26), Color(0.42, 0.62, 0.34)]
const OLIVE := [Color(0.28, 0.3, 0.1), Color(0.42, 0.44, 0.16), Color(0.54, 0.56, 0.22), Color(0.66, 0.66, 0.32)]
const ALOE := [Color(0.16, 0.32, 0.22), Color(0.26, 0.46, 0.32), Color(0.38, 0.58, 0.42), Color(0.54, 0.7, 0.54)]
const STEM := [Color(0.62, 0.56, 0.46), Color(0.78, 0.72, 0.6), Color(0.88, 0.84, 0.74), Color(0.96, 0.94, 0.88)]
const RED := [Color(0.42, 0.06, 0.05), Color(0.64, 0.1, 0.08), Color(0.82, 0.18, 0.12), Color(0.94, 0.34, 0.24)]
const ORANGE := [Color(0.5, 0.2, 0.05), Color(0.74, 0.34, 0.08), Color(0.9, 0.5, 0.14), Color(0.98, 0.68, 0.3)]
const TAN := [Color(0.42, 0.38, 0.32), Color(0.58, 0.54, 0.46), Color(0.7, 0.67, 0.6), Color(0.82, 0.8, 0.74)]
const PETALS := {
	"yellow": [Color(0.66, 0.5, 0.04), Color(0.9, 0.74, 0.1), Color(0.98, 0.88, 0.25), Color(1.0, 0.96, 0.55)],
	"blue": [Color(0.12, 0.2, 0.56), Color(0.22, 0.38, 0.82), Color(0.4, 0.56, 0.95), Color(0.62, 0.76, 1.0)],
	"pink": [Color(0.56, 0.16, 0.34), Color(0.82, 0.3, 0.52), Color(0.94, 0.48, 0.68), Color(1.0, 0.7, 0.84)],
	"orange": [Color(0.6, 0.2, 0.04), Color(0.86, 0.36, 0.08), Color(0.96, 0.54, 0.16), Color(1.0, 0.72, 0.38)],
	"white": [Color(0.6, 0.66, 0.74), Color(0.78, 0.84, 0.9), Color(0.9, 0.94, 0.98), Color(1.0, 1.0, 1.0)],
	"purple": [Color(0.3, 0.12, 0.5), Color(0.46, 0.22, 0.7), Color(0.62, 0.38, 0.86), Color(0.78, 0.58, 0.96)],
	"red": [Color(0.5, 0.05, 0.08), Color(0.74, 0.1, 0.12), Color(0.9, 0.2, 0.2), Color(1.0, 0.42, 0.38)],
}

static func _m(key: String, pal: Array, deciduous := false, sway := 0.0, dots := 0.0, accent := Color.WHITE, glow := false, outline := true) -> ShaderMaterial:
	return Trees3D.leaves("p_" + key, pal, deciduous, false, sway, dots, accent, glow, outline)

## A blade: one bent triangle, both sides (cheap: there are tens of thousands).
static func _blade(st: SurfaceTool, at: Vector3, d: Vector3, len: float, w: float) -> void:
	var side: Vector3 = d.cross(Vector3.UP).normalized() if absf(d.normalized().y) < 0.99 else Vector3.RIGHT
	var tip: Vector3 = at + d.normalized() * len
	var a: Vector3 = at - side * w
	var b: Vector3 = at + side * w
	var up: Vector3 = (b - a).cross(tip - a).normalized()
	var c: Vector3 = (a + b + tip) / 3.0
	Props3D._face(st, a, b, tip, c - up, Transform3D.IDENTITY)
	Props3D._face(st, a, b, tip, c + up, Transform3D.IDENTITY)

## A small jittered ball of 10 faces (flower heads, fallen petals).
static func _bead(st: SurfaceTool, rng: RandomNumberGenerator, at: Vector3, r: float, flat := 1.0) -> void:
	var p: Array = []
	var a0: float = rng.randf() * TAU
	for k in 5:
		var an: float = a0 + TAU * k / 5.0
		p.append(at + Vector3(cos(an), 0, sin(an)) * r * rng.randf_range(0.8, 1.15))
	var top: Vector3 = at + Vector3(0, r * flat * rng.randf_range(0.8, 1.1), 0)
	var bot: Vector3 = at - Vector3(0, r * flat * 0.7, 0)
	for k in 5:
		var q0: Vector3 = p[k]
		var q1: Vector3 = p[(k + 1) % 5]
		Props3D._face(st, q0, q1, top, at, Transform3D.IDENTITY)
		Props3D._face(st, q0, q1, bot, at, Transform3D.IDENTITY)

static func _x3(a: Array) -> Array: return a + a + a

static func _st() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st

## Spot name -> mesh (or null when it isn't a 3D plant).
const NAMES := ["bush2_color", "bush_savanna1", "haunted_tree4", "tall_tuft", "flower_yellow1", "flower_blue1", "flower_pink1",
	"flower_orange1", "alpine_flower1", "petals_flower1", "grass_mushroom1", "mushroom_redcap1", "mushroom_cluster1",
	"mushroom_giant1", "cactus1", "cactus2", "cactus3", "cactus4", "cactus5", "aloe_large1"]

## Size in the world (the old sprites were 1.5 m wide).
const SIZE := {"tall_tuft": 1.6, "flower_yellow1": 1.7, "flower_blue1": 1.7, "flower_pink1": 1.7, "flower_orange1": 1.7,
	"alpine_flower1": 1.6, "plant3d_flower_violet": 1.7, "plant3d_flower_poppy": 1.7, "petals_flower1": 1.5,
	"grass_mushroom1": 2.0, "mushroom_redcap1": 1.6, "mushroom_cluster1": 1.3, "plant3d_mushroom_glow": 1.6, "plant3d_fern": 1.2}
const BLOCKS := ["bush2_color", "bush_savanna1", "haunted_tree4", "plant3d_berrybush", "plant3d_azalea", "mushroom_giant1",
	"cactus1", "cactus2", "cactus3", "cactus4", "cactus5", "aloe_large1"]

static func size(name: String) -> float: return SIZE.get(name, 1.0)

static func has(name: String) -> bool:
	return name in NAMES or name.begins_with("plant3d_")

static func mesh(name: String, v: int) -> ArrayMesh:
	var key := name + ":" + str(v)
	if _meshes.has(key): return _meshes[key]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(key)
	var m: ArrayMesh
	match name:
		"bush2_color": m = bush(rng, v, "bush")
		"bush_savanna1": m = bush(rng, v, "savanna")
		"haunted_tree4": m = bush(rng, v, "haunted")
		"plant3d_berrybush": m = bush(rng, v, "berry")
		"plant3d_azalea": m = bush(rng, v, "azalea")
		"tall_tuft": m = tuft(rng, v)
		"flower_yellow1": m = flowers(rng, v, "yellow")
		"flower_blue1": m = flowers(rng, v, "blue")
		"flower_pink1": m = flowers(rng, v, "pink")
		"flower_orange1": m = flowers(rng, v, "orange")
		"alpine_flower1": m = flowers(rng, v, "white", true)
		"plant3d_flower_violet": m = flowers(rng, v, "purple")
		"plant3d_flower_poppy": m = flowers(rng, v, "red")
		"petals_flower1": m = petals(rng, v)
		"grass_mushroom1": m = mushrooms(rng, v, "tiny")
		"mushroom_redcap1": m = mushrooms(rng, v, "redcap")
		"mushroom_cluster1": m = mushrooms(rng, v, "cluster")
		"mushroom_giant1": m = mushrooms(rng, v, "giant")
		"plant3d_mushroom_glow": m = mushrooms(rng, v, "glow")
		"cactus1": m = cactus(rng, v, "pear")
		"cactus2": m = cactus(rng, v, "saguaro")
		"cactus3": m = cactus(rng, v, "column")
		"cactus4", "cactus5": m = cactus(rng, v, "barrel")
		"aloe_large1": m = cactus(rng, v, "aloe")
		"plant3d_fern": m = fern(rng, v)
		_: return null
	_meshes[key] = m
	return m

## A leafy shrub of a few clumps; berry bushes carry fruit, azaleas flower.
static func bush(rng: RandomNumberGenerator, v: int, kind: String) -> ArrayMesh:
	var bk := _st()
	var lf := _st()
	var w: float = [1.5, 1.8, 1.25][v] * (0.85 if kind == "savanna" else 1.0)
	var n := 3 + v
	for k in n:
		var an: float = TAU * k / n + rng.randf() * 0.6
		var r: float = w * 0.32
		Trees3D._clump(lf, rng, Vector3(cos(an) * r, w * 0.38, sin(an) * r), w * rng.randf_range(0.6, 0.75), 0.75)
	Trees3D._clump(lf, rng, Vector3(0, w * 0.62, 0), w * 0.7, 0.8)
	for k in 3:
		Trees3D._limb(bk, rng, Vector3.ZERO, Vector3(cos(k * 2.1), 1.2, sin(k * 2.1)), w * 0.45, 0.06)
	var lm: ShaderMaterial
	match kind:
		"savanna": lm = _m("savanna", SAV + SAV + Trees3D.STRAW, false, 0.02)
		"haunted": lm = _m("haunted", HAUNT_B + HAUNT_B + HAUNT_B, false, 0.01)
		"berry": lm = _m("berry", Trees3D.G_LIGHT + BUSH_SU + BUSH_AU, false, 0.02, 0.25, Color(0.3, 0.3, 0.85))
		"azalea": lm = _m("azalea", PETALS["pink"] + BUSH_SU + BUSH_AU, false, 0.02, 0.2, Color(1, 0.8, 0.9))
		_: lm = _m("bush", Trees3D.G_SPRING + BUSH_SU + BUSH_AU, false, 0.02)
	return Props3D._wood_mesh([[bk, Trees3D.bark("oak")], [lf, lm]])

## Encounter grass: a tuft of tapering blades that lean in the wind.
static func tuft(rng: RandomNumberGenerator, v: int) -> ArrayMesh:
	var lf := _st()
	for k in [10, 12, 9][v]:
		var an: float = rng.randf() * TAU
		var at: Vector3 = Vector3(cos(an), 0, sin(an)) * rng.randf_range(0.0, 0.32)
		var d: Vector3 = Vector3(cos(an) * rng.randf_range(0.15, 0.5), 1.0, sin(an) * rng.randf_range(0.15, 0.5))
		_blade(lf, at, d, rng.randf_range(0.55, 0.95), 0.08)
	return Props3D._wood_mesh([[lf, _m("grass", GRASS_SP + GRASS_SU + GRASS_AU, false, 0.09, 0.0, Color.WHITE, false, false)]])

## A clump of flowers: stems, leaves at the foot, round heads.
static func flowers(rng: RandomNumberGenerator, v: int, col: String, alpine := false) -> ArrayMesh:
	var stem := _st()
	var head := _st()
	var eye := _st()
	var n: int = [4, 6, 3][v]
	for k in n:
		var an: float = rng.randf() * TAU
		var at: Vector3 = Vector3(cos(an), 0, sin(an)) * rng.randf_range(0.05, 0.3)
		var h: float = rng.randf_range(0.3, 0.55) * (0.7 if alpine else 1.0)
		var top: Vector3 = at + Vector3(rng.randf_range(-0.06, 0.06), h, rng.randf_range(-0.06, 0.06))
		_blade(stem, at, top - at, h, 0.03)
		# A leaf partway up the stem.
		var la: float = rng.randf() * TAU
		Trees3D._strip(stem, at + (top - at) * 0.4, Vector3(cos(la), 0.5, sin(la)), 0.14, 0.05, 0.4, 1)
		# Head: a ring of petals cupped upward round a coloured eye.
		var r: float = rng.randf_range(0.1, 0.14)
		var np: int = 6 if col == "white" or col == "yellow" else 5
		var a0: float = rng.randf() * TAU
		for q in np:
			var pa: float = a0 + TAU * q / np
			var pd: Vector3 = Vector3(cos(pa), 0.45, sin(pa))
			Trees3D._strip(head, top, pd, r * 1.25, r * 0.85, 0.25, 1)
		_bead(eye, rng, top + Vector3(0, 0.02, 0), r * 0.38, 0.8)
	for k in 5:
		var an: float = TAU * k / 5.0 + rng.randf() * 0.4
		Trees3D._strip(stem, Vector3.ZERO, Vector3(cos(an), 0.7, sin(an)), 0.3, 0.07, 0.5, 1)
	var eye_pal: Array = _x3([Color(0.45, 0.25, 0.08), Color(0.62, 0.38, 0.1), Color(0.8, 0.55, 0.12), Color(0.9, 0.7, 0.2)]) if col == "yellow" or col == "orange" else _x3(PETALS["yellow"])
	return Props3D._wood_mesh([[stem, _m("stem_green", GRASS_SP + GRASS_SU + GRASS_AU, false, 0.05, 0.0, Color.WHITE, false, false)],
		[head, _m("petal_" + col, _x3(PETALS[col]), false, 0.05, 0.0, Color.WHITE, false, false)],
		[eye, _m("eye_" + ("brown" if col == "yellow" or col == "orange" else "yellow"), eye_pal, false, 0.05, 0.0, Color.WHITE, false, false)]])

## Fallen petals scattered low on the grass.
static func petals(rng: RandomNumberGenerator, v: int) -> ArrayMesh:
	var head := _st()
	for k in [9, 12, 7][v]:
		var at: Vector3 = Vector3(rng.randf_range(-0.5, 0.5), 0.03, rng.randf_range(-0.5, 0.5))
		_bead(head, rng, at, 0.07, 0.3)
	return Props3D._wood_mesh([[head, _m("petal_fall", _x3(PETALS["pink"]), false, 0.0, 0.0, Color.WHITE, false, false)]])

## Mushrooms: tiny caps, a pair of red caps, a tall grey cluster, the giant
## toadstool, or glowing caps.
static func mushrooms(rng: RandomNumberGenerator, v: int, kind: String) -> ArrayMesh:
	var stem := _st()
	var cap := _st()
	var caps: Array = []   # [at, size, height]
	match kind:
		"tiny":
			for k in [5, 7, 4][v]: caps.append([Vector3(rng.randf_range(-0.4, 0.4), 0, rng.randf_range(-0.4, 0.4)), rng.randf_range(0.08, 0.12), rng.randf_range(0.07, 0.12)])
		"redcap", "glow":
			for k in [2, 3, 1][v]: caps.append([Vector3(rng.randf_range(-0.2, 0.2), 0, rng.randf_range(-0.2, 0.2)), rng.randf_range(0.22, 0.34), rng.randf_range(0.2, 0.32)])
		"cluster":
			for k in [4, 6, 3][v]: caps.append([Vector3(rng.randf_range(-0.18, 0.18), 0, rng.randf_range(-0.18, 0.18)), rng.randf_range(0.26, 0.4), rng.randf_range(0.4, 1.0)])
		"giant":
			caps.append([Vector3.ZERO, [2.4, 2.9, 2.0][v], [2.0, 2.5, 1.7][v]])
			if v == 1: caps.append([Vector3(0.9, 0, 0.6), 0.9, 0.8])
	for c: Array in caps:
		var at: Vector3 = c[0]
		var s: float = c[1]
		var h: float = c[2]
		Props3D._tube(stem, stem, rng, h, s * 0.16, s * 0.12, Transform3D(Basis(), at), 0, 0.0, 0.0, false, 7, 2)
		Trees3D._clump(cap, rng, at + Vector3(0, h, 0), s, 0.45)
	var cm: ShaderMaterial
	match kind:
		"tiny": cm = _m("cap_orange", ORANGE + ORANGE + ORANGE)
		"cluster": cm = _m("cap_tan", TAN + TAN + TAN)
		"glow": cm = _m("cap_glow", _x3(Trees3D.GLOW), false, 0.0, 0.35, Color(0.5, 1.0, 0.9), true)
		_: cm = _m("cap_red", RED + RED + RED, false, 0.0, 0.3, Color(1, 0.97, 0.9))
	return Props3D._wood_mesh([[stem, _m("stem", STEM + STEM + STEM)], [cap, cm]])

## Cacti: prickly pear pads, saguaro arms, a ribbed column, barrels, aloe.
static func cactus(rng: RandomNumberGenerator, v: int, kind: String) -> ArrayMesh:
	var body := _st()
	var mat: ShaderMaterial = _m("cactus", CACTUS + CACTUS + CACTUS, false, 0.0, 0.1, Color(1.0, 0.95, 0.7))
	match kind:
		"saguaro":
			var hh: float = [3.2, 3.8, 2.6][v]
			Props3D._tube(body, body, rng, hh, 0.32, 0.28, Transform3D.IDENTITY, 0, 0.0, 0.0, false, 10, 4)
			Trees3D._clump(body, rng, Vector3(0, hh, 0), 0.6, 0.6)
			for k in [2, 3, 1][v]:
				var an: float = TAU * k / 3.0 + rng.randf() * 0.5
				var y: float = hh * rng.randf_range(0.35, 0.6)
				var out: Vector3 = Vector3(cos(an), 0, sin(an))
				var elbow: Vector3 = Vector3(0, y, 0) + out * 0.7
				Props3D._tube(body, body, rng, 0.75, 0.2, 0.2, Transform3D(Trees3D._dir_basis(out + Vector3(0, 0.25, 0)), Vector3(0, y, 0)), 0, 0.0, 0.0, false, 8, 2)
				var up: float = rng.randf_range(0.8, 1.4)
				Props3D._tube(body, body, rng, up, 0.2, 0.18, Transform3D(Basis(), elbow + Vector3(0, 0.1, 0)), 0, 0.0, 0.0, false, 8, 2)
				Trees3D._clump(body, rng, elbow + Vector3(0, up + 0.1, 0), 0.38, 0.6)
		"column":
			for k in [3, 5, 2][v]:
				var an: float = TAU * k / 5.0
				var at: Vector3 = Vector3(cos(an), 0, sin(an)) * (0.0 if k == 0 else 0.35)
				var hh: float = rng.randf_range(1.6, 2.6)
				Props3D._tube(body, body, rng, hh, 0.2, 0.17, Transform3D(Basis(), at), 0, 0.0, 0.0, false, 8, 3)
				Trees3D._clump(body, rng, at + Vector3(0, hh, 0), 0.36, 0.6)
		"barrel":
			for k in [1, 3, 2][v]:
				var at: Vector3 = Vector3(rng.randf_range(-0.4, 0.4), 0, rng.randf_range(-0.4, 0.4)) if k > 0 else Vector3.ZERO
				var s: float = rng.randf_range(0.7, 1.0) * (1.0 if k == 0 else 0.6)
				Trees3D._clump(body, rng, at + Vector3(0, s * 0.45, 0), s, 1.05)
			mat = _m("barrel", OLIVE + OLIVE + OLIVE, false, 0.0, 0.22, Color(1.0, 0.45, 0.6))
		"pear":
			# Flat pads stacked on each other.
			var pads: Array = [[Vector3(0, 0.35, 0), 0.0]]
			for k in [5, 7, 4][v]:
				var base: Array = pads[rng.randi() % pads.size()]
				var an: float = rng.randf() * TAU
				pads.append([base[0] + Vector3(cos(an) * 0.25, 0.42, sin(an) * 0.25), an])
			for p: Array in pads:
				Props3D._rock_st(body, rng, 0.55, "boulder", Transform3D(Basis(Vector3.UP, p[1]).scaled(Vector3(1.0, 1.2, 0.35)), p[0]))
			mat = _m("pear", CACTUS + CACTUS + CACTUS, false, 0.0, 0.14, Color(1.0, 0.85, 0.2))
		"aloe":
			for k in [10, 13, 8][v]:
				var an: float = TAU * k / 10.0 + rng.randf() * 0.3
				Trees3D._strip(body, Vector3.ZERO, Vector3(cos(an), rng.randf_range(0.8, 1.6), sin(an)), rng.randf_range(0.9, 1.4), 0.16, 0.35, 3)
			mat = _m("aloe", ALOE + ALOE + ALOE, false, 0.015)
	return Props3D._wood_mesh([[body, mat]])

## A fern: fronds arching out from the middle.
static func fern(rng: RandomNumberGenerator, v: int) -> ArrayMesh:
	var lf := _st()
	for k in [8, 10, 6][v]:
		var an: float = TAU * k / 8.0 + rng.randf() * 0.3
		Trees3D._strip(lf, Vector3(0, 0.05, 0), Vector3(cos(an), rng.randf_range(0.9, 1.4), sin(an)), rng.randf_range(0.8, 1.1), 0.18, 0.9, 4)
	return Props3D._wood_mesh([[lf, _m("fern", Trees3D.G_SPRING + FERN + BUSH_AU, false, 0.04)]])

## Small-plant clusters: [name, count, spread].
const CLUSTERS := {
	"wildflowers": [["flower_yellow1", "flower_blue1", "flower_pink1", "flower_orange1", "plant3d_flower_violet", "plant3d_flower_poppy"], 9, 2.2],
	"poppy_patch": [["plant3d_flower_poppy"], 8, 1.6], "violet_patch": [["plant3d_flower_violet", "flower_blue1"], 7, 1.6],
	"fairy_ring": [["mushroom_redcap1"], 9, 1.8], "shroom_patch": [["mushroom_cluster1", "grass_mushroom1", "mushroom_redcap1"], 6, 1.4],
	"glowcaps": [["plant3d_mushroom_glow", "grass_mushroom1"], 6, 1.4], "fern_bed": [["plant3d_fern"], 6, 1.7],
	"hedge": [["bush2_color", "plant3d_azalea"], 5, 1.4], "berry_bushes": [["plant3d_berrybush"], 4, 1.8],
	"cactus_garden": [["cactus4", "cactus1", "cactus3", "aloe_large1"], 5, 2.0], "grass_meadow": [["tall_tuft"], 14, 2.4],
}

static func cluster(cname: String, seed: int) -> Array:
	var c: Array = CLUSTERS[cname]
	var names: Array = c[0]
	var n: int = c[1]
	var spread: float = c[2]
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var out: Array = []
	for k in n:
		var p: Vector3
		if cname == "fairy_ring":
			var an: float = TAU * k / n
			p = Vector3(cos(an), 0, sin(an)) * spread
		else:
			p = Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)) * spread
		out.append([names[rng.randi() % names.size()], p])
	return out
