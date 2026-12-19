class_name RockForms
extends RefCounted
## Terrain v2 rock that a height map can't hold: overhanging ledges at cliff
## lips, crags jutting from faces, and natural arches off rocky coasts. Built
## from the approved 3D rock shapes (Props3D), in the face's own rock, one
## mesh and collider per 64 m block so phones cull what's off screen.

const BLOCK := 64.0
const ROCK := ["Forest", "Desert", "Swamp", "Snow", "Forest", "Badlands", "Volcanic", "Forest"]
const DIRS := [Vector2(1, 0), Vector2(0.7071, 0.7071), Vector2(0, 1), Vector2(-0.7071, 0.7071),
	Vector2(-1, 0), Vector2(-0.7071, -0.7071), Vector2(0, -1), Vector2(0.7071, -0.7071)]

static func build(gen: IslandGen, parent: Node3D) -> int:
	var rng := RandomNumberGenerator.new()
	rng.seed = gen.seed_value * 31 + 7
	var sts := {}   # Vector3i(block x, block z, rock) -> SurfaceTool
	var used := {}
	var count := 0
	var S := IslandGen.SIZE
	for j in range(8, S - 8, 3):
		for i in range(8, S - 8, 3):
			var k := j * S + i
			if gen.water_kind[k] != 0 or gen.cliffy[k] < 0.5: continue
			var p := Vector2(i + 0.5, j + 0.5)
			var h0 := gen.height_at(p.x, p.y)
			var best := 0.0
			var d := Vector2.ZERO
			for dd: Vector2 in DIRS:
				var q := p + dd * 3.0
				var dr := h0 - gen.height_at(q.x, q.y)
				if dr > best:
					best = dr
					d = dd
			if best < 3.0: continue
			var cell := Vector2i(int(p.x / 7.0), int(p.y / 7.0))
			if used.has(cell): continue
			used[cell] = true
			# The lip: walk out until the ground falls away.
			var e := p
			for t in 24:
				if gen.height_at(e.x + d.x * 0.25, e.y + d.y * 0.25) < h0 - 0.5: break
				e += d * 0.25
			var top := gen.height_at(e.x, e.y)
			# The foot: on down the face.
			var f := e
			var foot := top
			for t in 60:
				f += d * 0.25
				foot = minf(foot, gen.height_at(f.x, f.y))
				if gen.height_at(f.x + d.x * 0.5, f.y + d.y * 0.5) > foot - 0.05 and top - foot > 2.0: break
			var drop := top - foot
			if drop < 2.5: continue
			var rock := clampi(gen.strip_id[k], 0, ROCK.size() - 1)
			var key := Vector3i(int(e.x / BLOCK), int(e.y / BLOCK), rock)
			if not sts.has(key):
				var st0 := SurfaceTool.new()
				st0.begin(Mesh.PRIMITIVE_TRIANGLES)
				sts[key] = st0
			var st: SurfaceTool = sts[key]
			var along := Vector3(-d.y, 0.0, d.x)
			var yaw := atan2(-along.z, along.x)
			# Overhanging ledge: a slab upside down (flat face up), its top just
			# under the grass, jutting out past the face.
			if rng.randf() < 0.75:
				var w := rng.randf_range(2.6, 4.6)
				var b := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, PI) * Basis.from_scale(Vector3(1.0, rng.randf_range(1.1, 1.8), rng.randf_range(0.9, 1.3)))
				var at := Vector3(e.x + d.x * rng.randf_range(0.2, 0.7), top + 0.02, e.y + d.y * rng.randf_range(0.2, 0.7))
				Props3D._rock_st(st, rng, w, "slab", Transform3D(b, at))
				count += 1
			# Crags jutting from the face below.
			var n := 1 + int(drop / 5.0)
			for c in n:
				var hy := foot + drop * rng.randf_range(0.15, 0.75)
				var m := e
				for t in 60:
					if gen.height_at(m.x, m.y) <= hy: break
					m += d * 0.25
				var w2 := clampf(drop * rng.randf_range(0.25, 0.45), 1.4, 4.0)
				var off := along * rng.randf_range(-2.5, 2.5)
				var b2 := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(-0.4, 0.4))
				var at2 := Vector3(m.x - d.x * w2 * 0.15, hy - w2 * 0.35, m.y - d.y * w2 * 0.15) + off
				Props3D._rock_st(st, rng, w2, "crag" if rng.randf() < 0.5 else "block", Transform3D(b2, at2))
				count += 1
	count += _arches(gen, rng, sts)
	for key: Vector3i in sts:
		var st: SurfaceTool = sts[key]
		var mesh := st.commit()
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = mat(key.z)
		parent.add_child(mi)
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		cs.shape = mesh.create_trimesh_shape()
		body.add_child(cs)
		parent.add_child(body)
	return count

static var _mats := {}
## Jointed rock in strip row s's colour; moss on wet rock only.
static func mat(s: int) -> ShaderMaterial:
	if not _mats.has(s):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/rock_v2.gdshader")
		m.set_shader_parameter("strip", float(s))
		m.set_shader_parameter("moss_amt", 1.0 if s in [0, 2, 4, 7] else (0.3 if s == 3 else 0.0))
		_mats[s] = m
	return _mats[s]

## Natural arches: a leg on a rocky shore, the other out in the shallows,
## built as a chain of crags along a curve, thick at the feet.
static func _arches(gen: IslandGen, rng: RandomNumberGenerator, sts: Dictionary) -> int:
	var want := rng.randi_range(2, 4) + (3 if gen.has("karst") else 0)
	var made := 0
	var placed: Array[Vector2] = []
	var S := IslandGen.SIZE
	for tries in 4000:
		if made >= want: break
		var a := Vector2(rng.randi_range(20, S - 20), rng.randi_range(20, S - 20))
		var ka := int(a.y) * S + int(a.x)
		if gen.water_kind[ka] != 0 or gen.cliffy[ka] < 0.4: continue
		var ha := gen.height_at(a.x, a.y)
		if ha < 4.0: continue
		# Out to sea from here.
		var d := Vector2.from_angle(rng.randf() * TAU)
		var span := rng.randf_range(9.0, 18.0)
		var b := a + d * span
		if gen.water_depth(b.x, b.y) < 0.6 or gen.water_depth(b.x, b.y) > 5.0: continue
		var mid := (a + b) * 0.5
		if gen.water_depth(mid.x, mid.y) < 0.4: continue
		var far := true
		for o in placed:
			if o.distance_to(a) < 60.0: far = false
		if not far: continue
		placed.append(a)
		var rock := clampi(gen.strip_id[ka], 0, ROCK.size() - 1)
		var key := Vector3i(int(mid.x / BLOCK), int(mid.y / BLOCK), rock)
		if not sts.has(key):
			var st0 := SurfaceTool.new()
			st0.begin(Mesh.PRIMITIVE_TRIANGLES)
			sts[key] = st0
		var st: SurfaceTool = sts[key]
		var ya := minf(ha, 10.0)
		var yb := gen.height_at(b.x, b.y)
		var rise := maxf(ya, 5.0) + rng.randf_range(1.0, 3.0)
		var steps := int(span * 1.4) + 6
		for s in steps + 1:
			var t := float(s) / steps
			var p := a.lerp(b, t)
			var base_y := lerpf(ya - 1.0, yb, t)
			var y := base_y + (rise - base_y) * sin(t * PI) * 1.0
			y = lerpf(y, maxf(y, rise - 1.0), smoothstep(0.25, 0.5, t) * smoothstep(0.75, 0.5, t))
			var thick := lerpf(2.2, 4.2, pow(absf(t - 0.5) * 2.0, 2.0))
			var bb := Basis(Vector3.UP, rng.randf() * TAU)
			Props3D._rock_st(st, rng, thick * rng.randf_range(0.9, 1.2), "crag" if s % 2 == 0 else "block", Transform3D(bb, Vector3(p.x, y - thick * 0.45, p.y)))
		# Legs down to the ground or sea floor.
		for leg in [[a, ya - 1.0, gen.height_at(a.x, a.y)], [b, yb, yb]]:
			var lp: Vector2 = leg[0]
			var y0: float = minf(leg[1], leg[2]) - 2.0
			var yy := y0
			while yy < rise - 1.0:
				Props3D._rock_st(st, rng, rng.randf_range(3.6, 4.8), "block", Transform3D(Basis(Vector3.UP, rng.randf() * TAU), Vector3(lp.x, yy, lp.y)))
				yy += 1.8
		made += 1
	return made
