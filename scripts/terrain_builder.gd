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
	var map := {}
	var wet_v := PackedByteArray()
	for j in range(j0, j1):
		for i in range(i0, i1):
			var k := j * s + i
			var corners := [k, k + 1, k + s, k + s + 1]
			if (fl[k] == 1) != lava: continue
			# New water: rivers are strips (river_arrays), not grid.
			if gen.water2 and not lava and gen.water_kind[mini(j / 2, SZ - 1) * SZ + mini(i / 2, SZ - 1)] == 3: continue
			var wet := false
			for c in corners:
				if fw[c] > NW and fw[c] > fh[c] - 0.05:
					wet = true
			if not wet: continue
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
					cols.append(Color(0.5 + 0.5 * fv.x, 0.5 + 0.5 * fv.y, sw))
				ids.append(map[c])
			# Split along the flatter diagonal. Steep water between wet points is
			# a fall: left out here (rivers and falls are strips, river_arrays).
			var tris: Array = [[0, 1, 3], [0, 3, 2]] if absf(verts[ids[0]].y - verts[ids[3]].y) <= absf(verts[ids[1]].y - verts[ids[2]].y) else [[0, 1, 2], [1, 3, 2]]
			for t in tris:
				var ya: float = verts[ids[t[0]]].y
				var yb: float = verts[ids[t[1]]].y
				var yc: float = verts[ids[t[2]]].y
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
		for p in np:
			var d := pts[mini(p + 1, np - 1)] - pts[maxi(p - 1, 0)]
			var dir := d.normalized() if d != Vector2.ZERO else Vector2(1, 0)
			var k := clampi(int(pts[p].y), 0, IslandGen.SIZE - 1) * IslandGen.SIZE + clampi(int(pts[p].x), 0, IslandGen.SIZE - 1)
			var lake := gen.water_kind[k] == 2
			var dr := s[maxi(p - 1, 0)] - s[mini(p + 1, np - 1)]
			var rap := clampf((dr - 0.05) / 0.3, 0.0, 1.0)
			if fall_of[p] >= 0 and fall_of[maxi(p - 1, 0)] < 0: rap = 0.0   # the lip itself
			foam = maxf(rap, foam * 0.86)   # foam trails off below white water
			rows.append([pts[p], s[p], dir, ws[p], foam, lake])
			if fall_of[p] >= 0 and p + 1 < np:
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
					rows.append([pos, y, dir, lerpf(ws[p], ws[p + 1], float(t) / sub), smoothstep(0.0, 0.35, h), false])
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
