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
					for o in [0, 3, -3, 3 * SZ, -3 * SZ]:
						var g: int = gid[clampi(ck + o, 0, gid.size() - 1)]
						if g == SWM or g == SWG: sw = 1.0
					cols.append(Color(0.5 + 0.5 * fv.x, 0.5 + 0.5 * fv.y, sw))
				ids.append(map[c])
			# Split along the flatter diagonal. Steep water between wet points is
			# a fall: left out here, drawn as its own sheet (falls_arrays).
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

## Waterfalls: a curved sheet from the lip down to the pool (u across 0..1,
## v metres from the top, UV2 = width and length in metres) and a foam pool
## where it lands (COLOR.b = 1).
static func falls_arrays(gen: IslandGen) -> Array:
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var uv2s := PackedVector2Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	for f in gen.falls:
		var top: Vector3 = f[0]
		var foot: Vector3 = f[1]
		var flow: Vector2 = f[2]
		var hw: float = f[3]
		var d3 := Vector3(flow.x, 0, flow.y)
		var side := Vector3(-flow.y, 0, flow.x)
		# Profile: back over the lip, round the crest, down, out at the pool.
		# The way down has a point every half metre so the sheet can drape
		# over the rock below it (a tall fall over terraces is a cascade; a
		# straight sheet had the steps poking through it).
		var prof := [top - d3 * 0.45 + Vector3(0, 0.03, 0), top + d3 * 0.05 + Vector3(0, -0.05, 0),
			top + d3 * 0.22 + Vector3(0, -0.35, 0)]
		var p0: Vector3 = prof[2]
		var p1 := foot + d3 * 0.25 + Vector3(0, 0.15, 0)
		var segs := maxi(1, int(Vector2(p1.x - p0.x, p1.z - p0.z).length() / 0.5))
		for q in range(1, segs):
			prof.append(p0.lerp(p1, float(q) / segs))
		prof.append(p1)
		prof.append(foot + d3 * 0.4 + Vector3(0, -0.04, 0))
		var vs := [0.0]
		for q in range(1, prof.size()): vs.append(vs[q - 1] + (prof[q] as Vector3).distance_to(prof[q - 1]))
		var length: float = vs[vs.size() - 1]
		var base := verts.size()
		const NC := 8
		for q in prof.size():
			for e in NC + 1:
				var u := float(e) / NC
				var x := u * 2.0 - 1.0
				# The middle bows out a little: water pushes over the lip.
				var bow := d3 * 0.18 * (1.0 - x * x) * (1.0 if q > 0 else 0.3)
				var pt: Vector3 = prof[q] + side * hw * x + bow
				if q >= 2 and q < prof.size() - 1:
					pt.y = maxf(pt.y, gen.height_at(pt.x, pt.z) + 0.15)
				verts.append(pt)
				uvs.append(Vector2(u, vs[q]))
				uv2s.append(Vector2(hw * 2.0, length))
				cols.append(Color(0, 0, 0))
		for q in prof.size() - 1:
			for e in NC:
				var a := base + q * (NC + 1) + e
				idx.append_array([a, a + 1, a + NC + 2, a, a + NC + 2, a + NC + 1])
		# Foam pool on the water below.
		base = verts.size()
		var pw := hw + 0.5
		var pl := clampf((top.y - foot.y) * 0.5, 1.2, 3.0)
		for q in 2:
			for e in 2:
				verts.append(foot + d3 * (0.35 + q * pl) + side * pw * (e * 2 - 1) + Vector3(0, 0.02, 0))
				uvs.append(Vector2(e, q * pl))
				uv2s.append(Vector2(pw * 2.0, pl))
				cols.append(Color(0, 0, 1))
		idx.append_array([base, base + 1, base + 3, base, base + 3, base + 2])
	if idx.is_empty(): return []
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_TEX_UV2] = uv2s
	arrays[Mesh.ARRAY_COLOR] = cols
	arrays[Mesh.ARRAY_INDEX] = idx
	return arrays
