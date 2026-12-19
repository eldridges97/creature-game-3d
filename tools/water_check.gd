extends SceneTree
## Water join check: builds a world's water meshes exactly as the game does
## (inland water, rivers, falls, the sea plane at 0) and walks every river
## from source to mouth, asking at each half metre: is there water you can
## see here (a water surface at or above the ground), and does it join the
## next sample without a jump?
##   GAP    no visible water on the river line (ground over it, or none)
##   STEP   the water surface jumps more than STEP_MAX between samples with
##          no sloped water (fall or rapid) between them: a seam
##   MOUTH  the river's last point isn't inside the sea, a lake or another river
## Usage: godot --headless --path . --script tools/water_check.gd -- seed type [seed type ...]
## Env PW3D_T2=0 checks the old terrain.

const STEP := 0.5
const STEP_MAX := 0.3     # per half metre, outside falls
const SEE := 0.03         # water this far under the ground still shows (no z-fight)
const CELL := 2.0

var tris: Dictionary = {}     # Vector2i cell -> Array of [a, b, c, fall]

func _init() -> void:
	var a := OS.get_cmdline_user_args()
	for i in range(0, a.size(), 2):
		_check(int(a[i]), a[i + 1])
	quit()

func _add(arrays: Array, fall: bool) -> void:
	if arrays.is_empty(): return
	var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var idx = arrays[Mesh.ARRAY_INDEX]
	var n: int = idx.size() if idx != null else v.size()
	for t in range(0, n, 3):
		var p0: Vector3 = v[idx[t] if idx != null else t]
		var p1: Vector3 = v[idx[t + 1] if idx != null else t + 1]
		var p2: Vector3 = v[idx[t + 2] if idx != null else t + 2]
		var lo := Vector2(minf(p0.x, minf(p1.x, p2.x)), minf(p0.z, minf(p1.z, p2.z)))
		var hi := Vector2(maxf(p0.x, maxf(p1.x, p2.x)), maxf(p0.z, maxf(p1.z, p2.z)))
		for cj in range(int(floor(lo.y / CELL)), int(floor(hi.y / CELL)) + 1):
			for ci in range(int(floor(lo.x / CELL)), int(floor(hi.x / CELL)) + 1):
				var k := Vector2i(ci, cj)
				if not tris.has(k): tris[k] = []
				# Steep water is a fall or rapid, whichever mesh it's in.
				var nrm := (p1 - p0).cross(p2 - p0).normalized()
				tris[k].append([p0, p1, p2, fall or absf(nrm.y) < 0.9])

## Highest water surface over p, and whether it's a fall sheet. -INF if none.
func _water(p: Vector2) -> Array:
	var best := -INF
	var fall := false
	var k := Vector2i(int(floor(p.x / CELL)), int(floor(p.y / CELL)))
	for t in tris.get(k, []):
		var a: Vector3 = t[0]
		var b: Vector3 = t[1]
		var c: Vector3 = t[2]
		var d := (b.z - c.z) * (a.x - c.x) + (c.x - b.x) * (a.z - c.z)
		if absf(d) < 1e-9: continue
		var w0 := ((b.z - c.z) * (p.x - c.x) + (c.x - b.x) * (p.y - c.z)) / d
		var w1 := ((c.z - a.z) * (p.x - c.x) + (a.x - c.x) * (p.y - c.z)) / d
		var w2 := 1.0 - w0 - w1
		if w0 < -0.001 or w1 < -0.001 or w2 < -0.001: continue
		var y := a.y * w0 + b.y * w1 + c.y * w2
		if y > best:
			best = y
			fall = t[3]
	return [best, fall]

func _check(sd: int, ty: String) -> void:
	tris.clear()
	var g := IslandGen.new()
	var t0 := Time.get_ticks_msec()
	g.generate(sd, ty)
	var n := IslandGen.SIZE / TerrainBuilder.CHUNK
	for c in n * n: _add(TerrainBuilder.water_arrays(g, c % n, c / n), false)
	if not g.t2: _add(TerrainBuilder.river_arrays(g)[0], false)   # v2: rivers are in the one sheet
	var gaps := 0
	var gap_m := 0.0
	var steps := 0
	var mouths := 0
	var total := 0.0
	var worst: Array = []     # [score, kind, x, z, detail]
	for run in g.river_runs:
		var pts: PackedVector2Array = run.pts
		if pts.size() < 2: continue
		# Resample the line every STEP metres.
		var line: Array = [pts[0]]
		var carry := 0.0
		for i in range(1, pts.size()):
			var a := pts[i - 1]
			var b := pts[i]
			var L := a.distance_to(b)
			var s := STEP - carry
			while s <= L:
				line.append(a.lerp(b, s / L))
				s += STEP
			carry = L - (s - STEP)
		total += (line.size() - 1) * STEP
		var prev_top := NAN
		var prev_fall := false
		var prev_q := Vector2.ZERO
		var in_gap := false
		for q: Vector2 in line:
			var gy := g.height_at(q.x, q.y)
			var w := _water(q)
			var top: float = w[0]
			if gy < 0.0: top = maxf(top, 0.0)   # the sea plane
			var seen := top > gy - SEE
			if not seen:
				gap_m += STEP
				if not in_gap:
					gaps += 1
					worst.append([1.0 + (gy - top if top > -INF else 9.0), "GAP", q.x, q.y, "ground %.2f water %s" % [gy, ("none" if top == -INF else "%.2f" % top)]])
				in_gap = true
			else:
				in_gap = false
				if not is_nan(prev_top) and not w[1] and not prev_fall and not _water((q + prev_q) * 0.5)[1] and absf(top - prev_top) > STEP_MAX:
					steps += 1
					worst.append([absf(top - prev_top), "STEP", q.x, q.y, "%.2f -> %.2f" % [prev_top, top]])
				prev_top = top
				prev_fall = w[1]
				prev_q = q
		# The mouth: the river's last point must be inside what it ends in:
		# open sea, a lake, or another river (gaps and seams on the way there
		# are caught above).
		var e: Vector2 = line[-1]
		var ek := int(e.y) * IslandGen.SIZE + int(e.x)
		var bad := ""
		var in_sea := g.height_at(e.x, e.y) < -0.2
		var in_lake := g.water_kind[ek] == 2
		var in_river := g.water_kind[ek] == 3 and g.body_id[ek] != int(run.body)
		if not (in_sea or in_lake or in_river):
			bad = "ends on %s (ground %.2f)" % ["its own channel" if g.water_kind[ek] == 3 else "land", g.height_at(e.x, e.y)]
		if bad != "":
			mouths += 1
			worst.append([5.0, "MOUTH", e.x, e.y, bad])
	worst.sort_custom(func(x, y): return x[0] > y[0])
	print("WORLD %d %s %s: %d rivers, %.0f m of river, built in %d ms" % [sd, ty, "v2" if g.t2 else "old", g.river_runs.size(), total, Time.get_ticks_msec() - t0])
	print("  GAP %d (%.0f m, %.1f%% of river)  STEP %d  MOUTH %d of %d" % [gaps, gap_m, 100.0 * gap_m / maxf(total, 1.0), steps, mouths, g.river_runs.size()])
	for w in worst.slice(0, 8):
		print("  worst %s at %d,%d  %s" % [w[1], int(w[2]), int(w[3]), w[4]])
