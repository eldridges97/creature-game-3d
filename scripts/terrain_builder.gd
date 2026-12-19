class_name TerrainBuilder
extends RefCounted
## Mesh arrays for one chunk of the island's render grid (IslandGen.FINE
## samples per metre).

const CHUNK := 32   # metres

static func chunk_arrays(gen: IslandGen, ci: int, cj: int) -> Array:
	var s := IslandGen.FS
	var step := 1.0 / IslandGen.FINE
	var n := CHUNK * IslandGen.FINE
	var i0 := ci * n
	var j0 := cj * n
	var i1 := mini(i0 + n, s - 1)
	var j1 := mini(j0 + n, s - 1)
	var w := i1 - i0 + 1
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	var h := gen.fine_heights
	var fc := gen.fine_colors   # locals: property reads per vertex contend across threads
	for j in range(j0, j1 + 1):
		for i in range(i0, i1 + 1):
			var k := j * s + i
			verts.append(Vector3(i * step, h[k], j * step))
			var hl := h[k - 1] if i > 0 else h[k]
			var hr := h[k + 1] if i < s - 1 else h[k]
			var hu := h[k - s] if j > 0 else h[k]
			var hd := h[k + s] if j < s - 1 else h[k]
			normals.append(Vector3(hl - hr, 2.0 * step, hu - hd).normalized())
			cols.append(fc[k])
	for j in j1 - j0:
		for i in w - 1:
			var a := j * w + i
			var b := a + 1
			var c := a + w
			var d := c + 1
			# Split each quad along the flatter diagonal so cliff edges stay sharp.
			if absf(verts[a].y - verts[d].y) <= absf(verts[b].y - verts[c].y):
				idx.append_array([a, b, d, a, d, c])
			else:
				idx.append_array([a, b, c, b, d, c])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = cols
	arrays[Mesh.ARRAY_INDEX] = idx
	return arrays

## Inland water (lakes, rivers, falls) for one chunk; empty if none. Vertices
## next to the water dip just under the bank so the edge meets the ground.
static func water_arrays(gen: IslandGen, ci: int, cj: int, lava := false) -> Array:
	var s := IslandGen.FS
	var step := 1.0 / IslandGen.FINE
	var n := CHUNK * IslandGen.FINE
	var i0 := ci * n
	var j0 := cj * n
	var i1 := mini(i0 + n, s - 1)
	var j1 := mini(j0 + n, s - 1)
	var fw := gen.fine_water
	var fh := gen.fine_heights
	var fl := gen.fine_lava
	var flow := gen.flow
	var gid := gen.ground_id
	const NW := IslandGen.NO_WATER + 1.0
	const SZ := IslandGen.SIZE
	const SWM := IslandGen.G.SWAMP_MUD
	const SWG := IslandGen.G.SWAMP_GRASS
	var verts := PackedVector3Array()
	var idx := PackedInt32Array()
	var cols := PackedColorArray()
	var uvs := PackedVector2Array()   # x: depth to the (carved) bed here
	var map := {}
	var wet_v := PackedByteArray()
	for j in range(j0, j1):
		for i in range(i0, i1):
			var k := j * s + i
			var corners := [k, k + 1, k + s, k + s + 1]
			if (fl[k] == 1) != lava: continue
			# New water: rivers are strips (river_arrays), not grid.
			if gen.water2 and not lava and not gen.t2 and gen.water_kind[mini(j / 2, SZ - 1) * SZ + mini(i / 2, SZ - 1)] == 3: continue
			var wet := false
			for c in corners:
				if fw[c] > NW and fw[c] > fh[c] - 0.05:
					wet = true
			if not wet: continue
			# v2: where the sea plane already covers it (sea floor under water
			# at sea level), leave it to the sea: two sheets there showed a seam.
			pass
			var ids := []
			for c in corners:
				if not map.has(c):
					map[c] = verts.size()
					var y: float = fw[c]
					var cx: int = c % s
					var cy: int = c / s
					if fw[c] <= NW:
						# Dry edge: tuck just under the nearby surface instead of
						# hanging down to the foot of a cliff as a sheet.
						var top := IslandGen.NO_WATER
						for d in [1, -1, s, -s, s + 1, s - 1, -s + 1, -s - 1]:
							var q: int = c + d
							if q >= 0 and q < fw.size(): top = maxf(top, fw[q])
						# Never above the water either: a high bank hides the edge,
						# and a dry corner on a cliff top made sawtooth spikes.
						y = fh[c] - 0.1
						if top > NW: y = clampf(y, top - 0.3, top)
					verts.append(Vector3(cx * step, y, cy * step))
					uvs.append(Vector2(y - fh[c], 1.0 if fw[c] > NW else 2.0))   # y: 2 at a dry edge corner
					wet_v.append(1 if fw[c] > NW else 0)
					# River current for the water shader (0.5 = still).
					var ck := clampi(int(round(cy * step)), 0, SZ - 1) * SZ + clampi(int(round(cx * step)), 0, SZ - 1)
					var fv: Vector2 = flow[ck]
					# Swamp water (dark and green) where swamp ground is near.
					var sw := 0.0
					var bid := gen.body_id[ck] if gen.water2 else -1
					if bid >= 0: sw = 1.0 if gen.body_swamp[bid] else 0.0
					for o in ([] if bid >= 0 else [0, 3, -3, 3 * SZ, -3 * SZ]):
						var g: int = gid[clampi(ck + o, 0, gid.size() - 1)]
						if g == SWM or g == SWG: sw = 1.0
					# v2: white water where the surface itself falls away
					# (from wet neighbours only: a dry bank corner isn't a fall).
					var stp := 0.0
					if gen.t2 and fw[c] > NW:
						for o in [1, -1, s, -s]:
							var q2: int = c + o
							if q2 >= 0 and q2 < fw.size() and fw[q2] > NW: stp = maxf(stp, absf(fw[c] - fw[q2]) / step)
						stp = smoothstep(0.6, 1.6, stp)
					cols.append(Color(0.5 + 0.5 * fv.x, 0.5 + 0.5 * fv.y, sw, stp))
				ids.append(map[c])
			# Split along the flatter diagonal. Steep water between wet points is
			# a fall: left out here (rivers and falls are strips, river_arrays).
			var tris: Array = [[0, 1, 3], [0, 3, 2]] if absf(verts[ids[0]].y - verts[ids[3]].y) <= absf(verts[ids[1]].y - verts[ids[2]].y) else [[0, 1, 2], [1, 3, 2]]
			for t in tris:
				var ya: float = verts[ids[t[0]]].y
				var yb: float = verts[ids[t[1]]].y
				var yc: float = verts[ids[t[2]]].y
				# v2: one sheet, falls and rapids included (no gaps between pieces).
				if gen.t2 and not lava:
					idx.append_array([ids[t[0]], ids[t[1]], ids[t[2]]])
					continue
				if maxf(ya, maxf(yb, yc)) - minf(ya, minf(yb, yc)) > 0.45: continue
				# Water tilted between wet points is a rapid or fall (drawn as
				# a fall sheet): leave it out, it showed as glassy facets.
				var lo := INF
				var hi := -INF
				for e in t:
					if wet_v[ids[e]] == 1:
						lo = minf(lo, verts[ids[e]].y)
						hi = maxf(hi, verts[ids[e]].y)
				if hi - lo > 0.2: continue
				idx.append_array([ids[t[0]], ids[t[1]], ids[t[2]]])
	if idx.is_empty():
		return []
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_COLOR] = cols
	arrays[Mesh.ARRAY_INDEX] = idx
	return arrays

## Rivers as one strip each along their course, falls included: over a fall
## the strip bends over the lip, runs down the rock and curves out into the
## river below as white water, then foam trails off downstream. Inland water
## shader: COLOR.rg current, b swamp, a = 1 - white water; UV.x across.
static func river_arrays(gen: IslandGen) -> Array:
	var fv := PackedVector3Array()
	var fc := PackedColorArray()
	var fi := PackedInt32Array()
	var fu := PackedVector2Array()
	var fu2 := PackedVector2Array()
	for r in gen.river_runs:
		var pts: PackedVector2Array = r.pts
		var s: PackedFloat32Array = r.s
		var ws: PackedFloat32Array = r.w
		var swamp := 1.0 if gen.body_swamp[r.body] else 0.0
		var np := pts.size()
		# Ends where it meets the sea (past that it stuck out over the sea).
		for p in np:
			var sk := clampi(int(pts[p].y), 0, IslandGen.SIZE - 1) * IslandGen.SIZE + clampi(int(pts[p].x), 0, IslandGen.SIZE - 1)
			if gen.water_kind[sk] == 1 or gen.heights[sk] < 0.0 or s[p] <= 0.02:
				np = mini(np, p + 3)
				# A fall off a sea cliff: run on to its foot, or the sheet
				# down the rock was cut off at the lip.
				for fr in r.falls:
					if p >= fr[0] - 1 and p <= fr[1]: np = mini(pts.size(), maxi(np, fr[1] + 2))
				break
		# Rows: [position, level, direction, half width, white water, in lake].
		var fall_of := PackedInt32Array()
		fall_of.resize(np)
		fall_of.fill(-1)
		for fr in r.falls:
			for z in range(fr[0], mini(fr[1], np)): fall_of[z] = fr[1]
		var rows: Array = []
		var foam := 0.0
		var gap := false   # v2: the strip stops at a fall's lip and starts again at its foot
		for p in np:
			if gen.t2 and p > 0 and fall_of[p] >= 0 and fall_of[p - 1] >= 0:
				gap = true
				continue
			var d := pts[mini(p + 1, np - 1)] - pts[maxi(p - 1, 0)]
			var dir := d.normalized() if d != Vector2.ZERO else Vector2(1, 0)
			var k := clampi(int(pts[p].y), 0, IslandGen.SIZE - 1) * IslandGen.SIZE + clampi(int(pts[p].x), 0, IslandGen.SIZE - 1)
			var lake := gen.water_kind[k] == 2
			var dr := s[maxi(p - 1, 0)] - s[mini(p + 1, np - 1)]
			var rap := clampf((dr - 0.05) / 0.3, 0.0, 1.0)
			if fall_of[p] >= 0 and fall_of[maxi(p - 1, 0)] < 0: rap = 0.0   # the lip itself
			foam = maxf(rap, foam * 0.86)   # foam trails off below white water
			var in_fall := fall_of[p] >= 0 or (p > 0 and fall_of[p - 1] >= 0)
			if gap: foam = 1.0
			rows.append([pts[p], s[p], dir, ws[p], foam, lake, in_fall, gap])
			gap = false
			if fall_of[p] >= 0 and p + 1 < np and not gen.t2:
				# Extra rows down the fall, every 25 cm of drop, along its curve.
				var a: int = -1
				var b: int = fall_of[p]
				for fr in r.falls:
					if fr[1] == b: a = fr[0]
				var drop := s[a] - s[b]
				var sub := maxi(1, int(ceil((s[p] - s[p + 1]) / 0.25)))
				for t in range(1, sub):
					var h := (float(p - a) + float(t) / sub) / float(b - a)
					var y := s[a] - drop * IslandGen.fall_v(h)
					var pos := pts[p].lerp(pts[p + 1], float(t) / sub)
					# White water builds over the lip instead of starting white.
					rows.append([pos, y, dir, lerpf(ws[p], ws[p + 1], float(t) / sub), smoothstep(0.0, 0.35, h), false, true, false])
				foam = 1.0
		var base := fv.size()
		# A river rises from a spring: narrow and faint over its first 8 m.
		var from_head := 0.0
		var prev_pos: Vector2 = rows[0][0] if not rows.is_empty() else Vector2.ZERO
		var along := 0.0
		var last := Vector3.INF
		var prev_y := INF
		for row in rows:
			var pos: Vector2 = row[0]
			var dir: Vector2 = row[2]
			var rap: float = row[4]
			var side := Vector2(-dir.y, dir.x)
			var y: float = row[1]
			if rap > 0.5: y = maxf(y, gen.height_at(pos.x, pos.y) + 0.1)
			# Never above the water just upstream (draped, it climbed walls).
			y = minf(y, prev_y)
			prev_y = y
			from_head += pos.distance_to(prev_pos)
			prev_pos = pos
			var spring := smoothstep(0.0, 8.0, from_head) if r.get("spring", true) else 1.0
			var hw: float = (row[3] + 0.3) * (0.3 + 0.7 * spring)
			# Flow distance: shorter per metre where it races, so the pattern
			# stretches out and speeds up down rapids and falls.
			var here := Vector3(pos.x, y, pos.y)
			if last != Vector3.INF: along += here.distance_to(last) / (1.0 + 3.0 * rap)
			last = here
			for e in 3:
				var x := float(e - 1)
				var c2 := pos + side * hw * x
				fv.append(Vector3(c2.x, y, c2.y))
				fu.append(Vector2(x, along))
				fu2.append(Vector2(hw, 0.0))
				var spd := (1.0 - 0.5 * absf(x)) * 0.9
				fc.append(Color(0.5 + 0.5 * dir.x * spd, 0.5 + 0.5 * dir.y * spd, swamp, 1.0 - rap))
				fu2[fu2.size() - 1].y = spring
		for q in rows.size() - 1:
			if rows[q][5] and rows[q + 1][5]: continue
			if rows[q + 1][7]: continue
			for e in 2:
				var v := base + q * 3 + e
				fi.append_array([v, v + 1, v + 4, v, v + 4, v + 3])
	var flat := []
	if not fi.is_empty():
		flat.resize(Mesh.ARRAY_MAX)
		flat[Mesh.ARRAY_VERTEX] = fv
		flat[Mesh.ARRAY_COLOR] = fc
		flat[Mesh.ARRAY_TEX_UV] = fu
		flat[Mesh.ARRAY_TEX_UV2] = fu2
		flat[Mesh.ARRAY_INDEX] = fi
	return [flat]

## v2 waterfalls, each its own sheet: rolls over the lip (overlapping the
## river above), drops clear of the rock on a falling curve, dips under the
## water at the foot, then runs out as foam to where the river strip picks up,
## with a churning foam pool where it lands. Fall shader: UV.x across (-1..1),
## UV.y metres along, UV2 = (kind: 0 sheet 1 run-out 2 pool, half width),
## COLOR.r drop / 30, COLOR.g share of the way down (or along).
static func fall_arrays(gen: IslandGen, mists: Array = []) -> Array:
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var col := PackedColorArray()
	var idx := PackedInt32Array()
	for r in gen.river_runs:
		var pts: PackedVector2Array = r.pts
		var s: PackedFloat32Array = r.s
		var ws: PackedFloat32Array = r.w
		for fr in r.falls:
			var fa: int = fr[0]
			var fb: int = mini(fr[1], pts.size() - 1)
			if fb <= fa: continue
			var lip := pts[fa]
			var foot := pts[fb]
			var top := s[fa]
			var bot := s[fb]
			var drop := top - bot
			var dir := pts[mini(fa + 2, pts.size() - 1)] - pts[maxi(fa - 2, 0)]
			dir = dir.normalized() if dir != Vector2.ZERO else (foot - lip).normalized()
			var side := Vector2(-dir.y, dir.x)
			var hw := ws[fa] + 0.3
			# Rows: [centre, y, half width, along, share down].
			var rows: Array = [[lip - dir * 0.6, top, hw, 0.0, 0.0]]
			var dvs: Array = [0.0, 0.03, 0.1, 0.2, 0.34]
			var dv := 0.34
			while dv < drop + 0.25:
				dv = minf(dv + 0.35, drop + 0.25)
				dvs.append(dv)
			var out := 0.0
			var along := 0.6
			var last := lip - dir * 0.6
			for d in dvs:
				var y: float = top - d
				# Falling clear: out from the lip as water would, never back in,
				# and pushed off any rock in the way.
				var o := 1.1 * sqrt(2.0 * maxf(d, 0.0) / 9.8)
				var t := 0.0
				while t < 4.0 and d > 0.15 and y > bot and gen.height_at(lip.x + dir.x * (o + t), lip.y + dir.y * (o + t)) > y - 0.25: t += 0.1
				out = maxf(out, o + t)
				var c := lip + dir * out
				along += Vector2(c - last).length() + absf(d - (top - rows[rows.size() - 1][1]))
				last = c
				rows.append([c, y, hw * (1.0 + 0.18 * minf(d / maxf(drop, 0.1), 1.0)), along, d / maxf(drop, 0.1)])
			_strip(v, uv, uv2, col, idx, rows, side, 0.0, drop)
			# Run-out: foam from the landing to past where the river strip
			# starts again, on the water.
			var land: Vector2 = rows[rows.size() - 1][0]
			var end := foot + dir * 1.2
			var n := maxi(2, int(land.distance_to(end) / 0.5) + 1)
			var ro: Array = []
			for q in n + 1:
				var c := land.lerp(end, float(q) / n)
				ro.append([c, bot + 0.03, hw * 1.15, land.distance_to(c), float(q) / n])
			if land.distance_to(end) > 0.2: _strip(v, uv, uv2, col, idx, ro, side, 1.0, drop)
			mists.append([Vector3(land.x, bot + 0.05, land.y), dir, hw, drop])
			# Pool: churning foam round the landing.
			var pr := hw * 1.7 + minf(drop, 20.0) * 0.06
			var base := v.size()
			v.append(Vector3(land.x, bot + 0.05, land.y))
			uv.append(Vector2.ZERO)
			uv2.append(Vector2(2.0, pr))
			col.append(Color(drop / 30.0, 0, 0, 1))
			for a in 17:
				var ang := a * TAU / 16.0
				var e := Vector2(cos(ang), sin(ang))
				v.append(Vector3(land.x + e.x * pr, bot + 0.05, land.y + e.y * pr))
				uv.append(e)
				uv2.append(Vector2(2.0, pr))
				col.append(Color(drop / 30.0, 0, 0, 1))
			for a in 16: idx.append_array([base, base + 1 + a, base + 2 + a])
	if idx.is_empty(): return []
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_TEX_UV2] = uv2
	arr[Mesh.ARRAY_COLOR] = col
	arr[Mesh.ARRAY_INDEX] = idx
	return arr

static func _strip(v: PackedVector3Array, uv: PackedVector2Array, uv2: PackedVector2Array, col: PackedColorArray, idx: PackedInt32Array, rows: Array, side: Vector2, kind: float, drop: float) -> void:
	var base := v.size()
	for row in rows:
		var c: Vector2 = row[0]
		var hw: float = row[2]
		for e in 5:
			var x := float(e) * 0.5 - 1.0
			var p := c + side * hw * x
			v.append(Vector3(p.x, row[1], p.y))
			uv.append(Vector2(x, row[3]))
			uv2.append(Vector2(kind, hw))
			col.append(Color(drop / 30.0, row[4], 0, 1))
	for q in rows.size() - 1:
		for e in 4:
			var a := base + q * 5 + e
			idx.append_array([a, a + 1, a + 6, a, a + 6, a + 5])
