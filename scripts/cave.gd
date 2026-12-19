class_name Cave
extends RefCounted
## A cave behind a cliff mouth: winding cellular-automaton chambers, drawn
## as smooth ground with the island's own terrain shader (rounded rock walls
## in the island's cliff strip, low walls on the camera side so they never
## hide you), boulders and stalagmites, crystals glowing in the far end.
## Built far from the island; the lit entrance at the bottom leads back out.
## Some caves go down a floor: a ladder in a pit, or a hole to drop into.
## The lower floor's ladder leads back up.
## Kinds (old game's caves): rock, deep (bigger, darker), sea (pools of sea
## water), crystal (crystals glowing all through). A cave system has two or
## more lit exits along the bottom, each leading out of its own mouth.

## ICE: the Frozen Spire's cave (Articuno). Three ice-floor rooms, each a
## sliding puzzle (you slide until a rock or wall stops you), from the
## shore mouth up to the summit mouth.
## STORM: Storm Peak (Zapdos): bands of charged rock across each room
## flare in turn; time your crossing (caught on one, you're thrown back).
## MAGMA: Caldera Nest (Moltres): lava channels across each room; push
## the boulders in to crust them over (leave the room and they reset).
enum KIND { ROCK, DEEP, SEA, CRYSTAL, ICE, STORM, MAGMA }
const ROUTES := {KIND.ROCK: ["cave_deep1", "cave_rock1"], KIND.DEEP: ["cave_deep1", "cave_deep1"],
	KIND.SEA: ["cave_sea1", "cave_sea1"], KIND.CRYSTAL: ["cave_deep1", "cave_rock1"], KIND.ICE: ["iceberg1", "snow1"],
	KIND.STORM: ["islet_peak1", "cave_rock1"], KIND.MAGMA: ["islet_volcano1", "cave_deep1"]}
var W := 44
var H := 36
var kind := KIND.ROCK
var exits: Array[int] = []   # exit columns along the bottom
var pools := PackedByteArray()
var ice := PackedByteArray()     # 1: slippery floor
var rocks := PackedByteArray()   # 1: blocked but drawn as floor (ice rocks, lava, boulders)
# Storm Peak: band id + 1 per cell; [room, phase, live seconds] per band.
var band := PackedInt32Array()
var bands: Array = []
var band_mats: Array = []
var storm_t := 0.0
const STORM_PERIOD := 2.6
const STORM_BANDS := [[[31], [29], [27, 26]], [[17], [15, 14], [12]], [[12, 13], [15]]]
const STORM_LIVE := [1.0, 1.3, 1.6]
# Caldera Nest: lava cells and boulders (cell -> node), each room's start.
var lava := {}
var boulders := {}
var boulder_start: Array = [[], [], []]
const MAGMA_LAVA := [[28], [15, 12], [13, 14]]
var depth := 0               # 0 the cave you walk into, 1 the floor below
var down := Vector3.ZERO     # pit to the floor below (world), if down_kind > 0
var down_kind := 0           # 0 none, 1 ladder, 2 hole
var up := Vector3.ZERO       # lower floor: ladder back up (world)
static var base_mat: ShaderMaterial   # the island's terrain material (main sets it)
const ORIGIN := Vector3(1000, 0, 1000)
const WALL := 3.2
const LOW := 1.1
const FC := 3                # render samples per metre
const MARGIN := 4            # rock drawn past the cells so no edge shows
const PIT := 3.5
const PX := 1.5 / 16.0

var root: Node3D
var entry: Vector3      # where you appear
var exit_z: float       # walk below this and you leave (inside the lit exit tile; the wall row behind it stops the player at H - 1.3)
var open_cells: PackedByteArray
var pedestal := Vector3.ZERO
const PED_SCALE := 1.0
const PED_ROOM := 5.5   # radius of the pedestal chamber, cells
var ped_cell := -1

func blocked(x: float, z: float) -> bool:
	var i := floori(x - ORIGIN.x)
	var j := floori(z - ORIGIN.z)
	if i < 0 or j < 0 or i >= W or j >= H: return true
	return open_cells[j * W + i] == 0

func cell_of(x: float, z: float) -> Vector2i:
	return Vector2i(floori(x - ORIGIN.x), floori(z - ORIGIN.z))

func is_ice(c: Vector2i) -> bool:
	if ice.is_empty() or c.x < 0 or c.y < 0 or c.x >= W or c.y >= H: return false
	return ice[c.y * W + c.x] == 1

func cell_blocked(c: Vector2i) -> bool:
	if c.x < 0 or c.y < 0 or c.x >= W or c.y >= H: return true
	return open_cells[c.y * W + c.x] == 0

## Exit index the player stands in (below the exit line), or -1.
func exit_at(p: Vector3) -> int:
	if depth > 0 or p.z <= exit_z: return -1
	for e in exits.size():
		if absf(p.x - (ORIGIN.x + exits[e] + 0.5)) < 2.5: return e
	return -1

func entry_for(e: int) -> Vector3:
	return ORIGIN + Vector3(exits[e] + 0.5, 0.1, H - 3.0)

## Wild route at a spot: the deep half and the near half.
func route_at(z: float) -> String:
	return ROUTES[kind][0 if depth > 0 or z < ORIGIN.z + H * 0.4 else 1]

func in_cave(x: float, z: float) -> bool:
	return absf(x - ORIGIN.x - W * 0.5) <= W * 0.5 and absf(z - ORIGIN.z - H * 0.5) <= H * 0.5

var heights := PackedFloat32Array()
var icy := false    # ice walls: icicles, ice spires, frozen rocks

func _init(seed_value: int, strip: int, new_kind := KIND.ROCK, exit_count := 1, floor_depth := 0) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	kind = new_kind
	icy = kind == KIND.ICE or strip == 3
	depth = floor_depth
	if depth > 0: exit_count = 1
	var open := _ice_layout(rng) if kind >= KIND.ICE else _rock_layout(rng, exit_count)
	var ex := exits[0]
	# Keep only what you can reach from the entrance.
	var dist := PackedInt32Array()
	dist.resize(W * H)
	dist.fill(-1)
	var queue: Array[int] = [(H - 2) * W + ex]
	dist[queue[0]] = 0
	var far := queue[0]
	while not queue.is_empty():
		var k: int = queue.pop_front()
		for d in [1, -1, W, -W]:
			var q: int = k + d
			if q >= 0 and q < W * H and (open[q] == 1 or (not rocks.is_empty() and rocks[q] == 1)) and dist[q] < 0:
				dist[q] = dist[k] + 1
				if dist[q] > dist[far]: far = q
				queue.append(q)
	var height := PackedFloat32Array()
	height.resize(W * H)
	for k in W * H:
		if dist[k] < 0: open[k] = 0
	# The Regi pedestal's own round chamber, carved at the far end (pulled
	# in from the edge if need be, a short passage back to the far cell).
	ped_cell = -1
	if depth == 0 and kind < KIND.ICE:
		var fc := Vector2(far % W, far / W)
		var c := Vector2(clampf(fc.x, PED_ROOM + 3, W - PED_ROOM - 4), clampf(fc.y, PED_ROOM + 3, H - PED_ROOM - 10))
		var rn := rng.randf() * 10.0
		for j in range(int(c.y - PED_ROOM - 2), int(c.y + PED_ROOM + 3)):
			for i in range(int(c.x - PED_ROOM - 2), int(c.x + PED_ROOM + 3)):
				var v := Vector2(i + 0.5, j + 0.5) - c
				if v.length() < PED_ROOM + 0.4 * sin(v.angle() * 5.0 + rn):
					var k := j * W + i
					open[k] = 1
					if dist[k] < 0: dist[k] = dist[far]
		if c.distance_to(fc) > 1.0:
			var p := fc
			while p.distance_to(c) > 0.7:
				p = p.move_toward(c, 0.5)
				for dj in range(-1, 2):
					for di in range(-1, 2):
						var k := (int(p.y) + dj) * W + int(p.x) + di
						open[k] = 1
						if dist[k] < 0: dist[k] = dist[far]
		ped_cell = int(c.y) * W + int(c.x)
	# Sea caves: pools of sea water in the wide parts, never on the way
	# from the first exit to the far end or to another exit.
	pools.resize(W * H)
	pools.fill(0)
	if kind == KIND.SEA:
		var keep := {}
		var ends: Array[int] = [far]
		for x in exits: ends.append((H - 2) * W + x)
		for e in ends:
			var k := e
			while dist[k] > 0:
				keep[k] = true
				for d in [1, -1, W, -W]:
					var q: int = k + d
					if q >= 0 and q < W * H and open[q] == 1 and dist[q] == dist[k] - 1:
						k = q
						break
			keep[k] = true
		var pn := FastNoiseLite.new()
		pn.seed = seed_value
		pn.frequency = 0.12
		for j in range(2, H - 8):
			for i in range(2, W - 2):
				var k := j * W + i
				if open[k] == 0 or keep.has(k) or pn.get_noise_2d(i, j) < 0.1: continue
				if ped_cell >= 0 and Vector2(i, j).distance_to(Vector2(ped_cell % W, ped_cell / W)) < PED_ROOM + 2.0: continue
				var wide := true
				for dj in range(-1, 2):
					for di in range(-1, 2):
						if open[(j + dj) * W + i + di] == 0: wide = false
				if wide: pools[k] = 1
		for k in W * H:
			if pools[k] == 1: open[k] = 0
	for k in W * H:
		if open[k] == 1 or pools[k] == 1: continue
		# Walls with open floor just north of them face the camera: keep them low.
		var low := false
		var i := k % W
		var j := k / W
		for dj in range(1, 5):
			if j - dj >= 0 and open[(j - dj) * W + i] == 1: low = true
		height[k] = LOW if low else WALL
	open_cells = open
	# The way down: an open spot well inside, away from the far end (the
	# pedestal), the bottom and any pool.
	if depth == 0 and kind < KIND.ICE and rng.randf() < 0.55:
		var cands: Array[int] = []
		for j in range(3, H - 9):
			for i in range(3, W - 3):
				var k := j * W + i
				if dist[k] < dist[far] * 0.4 or dist[k] > dist[far] * 0.85: continue
				if Vector2(i, j).distance_to(Vector2(far % W, far / W)) < 8.0: continue
				var ok := true
				for dj in range(-3, 4):
					for di in range(-3, 4):
						var q := (j + dj) * W + i + di
						if pools[q] == 1 or (absi(di) <= 1 and absi(dj) <= 1 and open[q] == 0): ok = false
				if ok: cands.append(k)
		if not cands.is_empty():
			var k := cands[rng.randi() % cands.size()]
			down = ORIGIN + Vector3(k % W + 0.5, 0, k / W + 0.5)
			down_kind = 1 if rng.randf() < 0.5 else 2
	if depth > 0: up = ORIGIN + Vector3(ex + 0.5, 0, H - 1.9)
	root = Node3D.new()
	root.position = ORIGIN
	root.add_child(_mesh(open, height, strip, ex, rng))
	if depth == 0: _exit_light()
	root.add_child(_bodies(open, height))
	heights = height
	_decor(open, dist, dist[far], rng, far)
	if kind == KIND.STORM or kind == KIND.MAGMA: _bird_props()
	entry = entry_for(0)
	exit_z = ORIGIN.z + H - 1.6

## The Frozen Spire's cave: a fixed frame of three ice rooms joined by
## rock-floored passages, from the shore exit (left) up and round to the
## summit exit (right). Rocks on the ice are rolled per island and kept only
## if the room is solvable, takes enough slides, and you can never strand
## yourself (from anywhere you can reach, a door is still reachable).
const ICE_ROOMS := [
	# [ice rect, way-in floor cells, way-out floor cells, fewest slides, most]
	[Rect2i(3, 25, 12, 8), [Vector2i(6, 33), Vector2i(7, 33), Vector2i(8, 33)], [Vector2i(11, 24), Vector2i(12, 24)], 3, 5],
	[Rect2i(3, 9, 16, 10), [Vector2i(11, 19), Vector2i(12, 19)], [Vector2i(19, 10), Vector2i(19, 11)], 5, 8],
	[Rect2i(25, 3, 18, 14), [Vector2i(24, 10), Vector2i(24, 11)], [Vector2i(36, 17), Vector2i(37, 17), Vector2i(38, 17)], 7, 12],
]
func _ice_layout(rng: RandomNumberGenerator) -> PackedByteArray:
	W = 46
	H = 42
	var open := PackedByteArray(); open.resize(W * H)
	ice.resize(W * H); ice.fill(0)
	rocks.resize(W * H); rocks.fill(0)
	exits.clear()
	exits.append(8)
	exits.append(38)
	var floor_rect := func(r: Rect2i) -> void:
		for j in range(r.position.y, r.end.y):
			for i in range(r.position.x, r.end.x): open[j * W + i] = 1
	floor_rect.call(Rect2i(6, 33, 3, 9))     # shore passage up to room 1
	floor_rect.call(Rect2i(11, 19, 2, 6))    # room 1 to room 2
	floor_rect.call(Rect2i(19, 10, 6, 2))    # room 2 to room 3
	floor_rect.call(Rect2i(36, 17, 3, 25))   # room 3 down to the summit exit
	floor_rect.call(Rect2i(7, 38, 2, 4))
	floor_rect.call(Rect2i(37, 38, 2, 4))
	if kind != KIND.ICE:
		for room in ICE_ROOMS: floor_rect.call(room[0])
		if kind == KIND.STORM: _storm_rooms(rng)
		if kind == KIND.MAGMA: _magma_rooms(rng, open)
		return open
	for room in ICE_ROOMS:
		var r: Rect2i = room[0]
		floor_rect.call(r)
		for j in range(r.position.y, r.end.y):
			for i in range(r.position.x, r.end.x): ice[j * W + i] = 1
		var count_lo := int(r.get_area() / 14.0)
		var best: PackedByteArray = PackedByteArray()
		for attempt in 4000:
			var trial := PackedByteArray(); trial.resize(W * H)
			var n := rng.randi_range(count_lo, count_lo + 6)
			for q in n:
				var c := Vector2i(rng.randi_range(r.position.x, r.end.x - 1), rng.randi_range(r.position.y, r.end.y - 1))
				trial[c.y * W + c.x] = 1
			var res := _ice_solve(open, trial, r, room[1], room[2])
			if res >= room[3] and res <= room[4]:
				best = trial
				break
			if res >= 1 and best.is_empty(): best = trial   # fallback: solvable at least
		if best.is_empty(): continue
		for k in W * H:
			if best[k] == 1: rocks[k] = 1; open[k] = 0
	return open

func _storm_rooms(rng: RandomNumberGenerator) -> void:
	band.resize(W * H); band.fill(0)
	bands.clear()
	for n in ICE_ROOMS.size():
		var r: Rect2i = ICE_ROOMS[n][0]
		for rows in STORM_BANDS[n]:
			bands.append([n, rng.randf() * STORM_PERIOD, STORM_LIVE[n]])
			for j in rows:
				for i in range(r.position.x, r.end.x): band[j * W + i] = bands.size()

## Band at a cell is striking now (2), about to (1), or quiet (0).
func band_state(c: Vector2i) -> int:
	if band.is_empty() or c.x < 0 or c.y < 0 or c.x >= W or c.y >= H: return 0
	var b := band[c.y * W + c.x]
	if b == 0: return 0
	return _band_phase(b - 1)

func _band_phase(b: int) -> int:
	var t := fmod(storm_t + float(bands[b][1]), STORM_PERIOD)
	if t < float(bands[b][2]): return 2
	if t > STORM_PERIOD - 0.6: return 1
	return 0

## Room a cell is in (its ice/charged/lava room), or -1.
func room_of(c: Vector2i) -> int:
	for n in ICE_ROOMS.size():
		if (ICE_ROOMS[n][0] as Rect2i).has_point(c): return n
	return -1

func _magma_rooms(rng: RandomNumberGenerator, open: PackedByteArray) -> void:
	for n in ICE_ROOMS.size():
		var r: Rect2i = ICE_ROOMS[n][0]
		var col := rng.randi_range(r.position.x + 1, r.end.x - 2)
		var rows: Array = MAGMA_LAVA[n]
		for j in rows:
			for i in range(r.position.x, r.end.x):
				lava[Vector2i(i, j)] = null
				open[j * W + i] = 0
				rocks[j * W + i] = 1
		var starts: Array = []
		if n == 2:
			# Two rows of lava: two boulders down one column.
			starts = [Vector2i(col, 11), Vector2i(col, 9)]
		else:
			# Room 1: two below its lava; room 2: one below each row of lava
			# (the second sits on the strip between, pushed from it).
			for j in rows:
				var gap := 2 if int(j) == int(rows[0]) else 1
				starts.append(Vector2i(rng.randi_range(r.position.x + 1, r.end.x - 2), int(j) + gap))
		boulder_start[n] = starts
		for c in starts:
			boulders[c] = null
			open[c.y * W + c.x] = 0
			rocks[c.y * W + c.x] = 1

## Storm Peak: charged slate with glowing cracks, conductor crystals at the
## ends and lightning across it when live. Caldera Nest: molten lava edged
## with basalt, embers rising. Lava and boulders get bodies (they change).
var band_rects: Array = []     # per band: Rect2 in cells
var band_lights: Array = []
var bolts: MeshInstance3D = null
var bolt_t := 0.0
var crusts := {}               # Caldera Nest: crusted-over lava cells -> node
const LAVA_SH := preload("res://shaders/lava.gdshader")
const CHARGED_SH := preload("res://shaders/charged_rock.gdshader")

func _bird_props() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	if kind == KIND.STORM:
		band_rects.clear()
		band_lights.clear()
		var gem := Props3D.gem_mat(Color(1.0, 0.86, 0.25))
		for b in bands.size():
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			var lo := Vector2(INF, INF)
			var hi := Vector2(-INF, -INF)
			for k in W * H:
				if band[k] != b + 1: continue
				var x := float(k % W)
				var z := float(k / W)
				lo = lo.min(Vector2(x, z)); hi = hi.max(Vector2(x + 1, z + 1))
				for v in [Vector3(x, 0.03, z), Vector3(x + 1, 0.03, z), Vector3(x + 1, 0.03, z + 1), Vector3(x, 0.03, z), Vector3(x + 1, 0.03, z + 1), Vector3(x, 0.03, z + 1)]:
					st.set_normal(Vector3.UP)
					st.add_vertex(v)
			band_rects.append(Rect2(lo, hi - lo))
			var m := ShaderMaterial.new()
			m.shader = CHARGED_SH
			var mi := MeshInstance3D.new()
			mi.mesh = st.commit()
			mi.material_override = m
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(mi)
			band_mats.append(m)
			# Conductor crystals at each end, half in the wall.
			var cz := lo.y + (hi.y - lo.y) * 0.5
			for ex in [lo.x - 0.05, hi.x + 0.05]:
				var cm: Array = Props3D.crystal(1)
				var ci := MeshInstance3D.new()
				ci.mesh = cm[1]
				ci.material_override = gem
				ci.position = Vector3(ex, 0, cz)
				ci.scale = Vector3.ONE * 0.45
				ci.rotation.y = rng.randf() * TAU
				root.add_child(ci)
			var l := OmniLight3D.new()
			l.light_color = Color(1.0, 0.95, 0.6)
			l.omni_range = 6.0
			l.light_energy = 0.0
			l.position = Vector3((lo.x + hi.x) * 0.5, 1.2, cz)
			root.add_child(l)
			band_lights.append(l)
		for n in ICE_ROOMS.size():
			var l := OmniLight3D.new()
			l.light_color = Color(0.75, 0.8, 1.0)
			l.omni_range = 10.0
			l.light_energy = 1.0
			var rc := Vector2((ICE_ROOMS[n][0] as Rect2i).get_center())
			l.position = Vector3(rc.x, 2.5, rc.y)
			root.add_child(l)
		bolts = MeshInstance3D.new()
		bolts.mesh = ImmediateMesh.new()
		var bm := StandardMaterial3D.new()
		bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		bm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		bm.cull_mode = BaseMaterial3D.CULL_DISABLED
		bm.vertex_color_use_as_albedo = true
		bolts.material_override = bm
		bolts.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(bolts)
		tick(0.0)
		return
	var lm := ShaderMaterial.new()
	lm.shader = LAVA_SH
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for c in lava.keys():
		var q := PlaneMesh.new()
		q.size = Vector2(1, 1)
		var mi := MeshInstance3D.new()
		mi.mesh = q
		mi.material_override = lm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = Vector3(c.x + 0.5, 0.03, c.y + 0.5)
		mi.add_child(_cell_body())
		root.add_child(mi)
		lava[c] = mi
		lo = lo.min(Vector2(c)); hi = hi.max(Vector2(c) + Vector2.ONE)
	# Basalt along the channel banks.
	var basalt := Props3D.biome_mat("Volcanic")
	var xfs := [[], [], []]
	for c in lava.keys():
		for dv in [Vector2i(0, 1), Vector2i(0, -1)]:
			if lava.has(c + dv): continue
			for k in 2:
				var p := Vector3(c.x + 0.25 + 0.5 * k + rng.randf_range(-0.12, 0.12), 0.0, c.y + 0.5 + dv.y * 0.5 + rng.randf_range(-0.06, 0.06))
				xfs[rng.randi() % 3].append(Props3D.xf(p, rng.randf_range(0.22, 0.34), rng))
	for v in 3:
		if not xfs[v].is_empty(): Props3D.batch(root, Props3D.boulder(v, "basalt"), basalt, xfs[v], false)
	# Embers rising off the lava.
	if lo.x < INF:
		var em := GPUParticles3D.new()
		em.amount = 70
		em.lifetime = 2.2
		em.position = Vector3((lo.x + hi.x) * 0.5, 0.1, (lo.y + hi.y) * 0.5)
		em.visibility_aabb = AABB(Vector3(-20, -1, -20), Vector3(40, 6, 40))
		var pm := ParticleProcessMaterial.new()
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		pm.emission_box_extents = Vector3((hi.x - lo.x) * 0.5, 0.05, (hi.y - lo.y) * 0.5)
		pm.direction = Vector3(0, 1, 0)
		pm.spread = 20.0
		pm.initial_velocity_min = 0.4
		pm.initial_velocity_max = 1.0
		pm.gravity = Vector3(0, 0.15, 0)
		pm.scale_min = 0.6
		pm.scale_max = 1.2
		var ramp := Gradient.new()
		ramp.set_color(0, Color(1.0, 0.85, 0.3, 1.0))
		ramp.set_color(1, Color(1.0, 0.25, 0.0, 0.0))
		var gt := GradientTexture1D.new()
		gt.gradient = ramp
		pm.color_ramp = gt
		em.process_material = pm
		var qm := QuadMesh.new()
		qm.size = Vector2(0.06, 0.06)
		var qmat := StandardMaterial3D.new()
		qmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		qmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		qmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		qmat.vertex_color_use_as_albedo = true
		qm.material = qmat
		em.draw_pass_1 = qm
		root.add_child(em)
	for n in ICE_ROOMS.size():
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.5, 0.2)
		l.omni_range = 10.0
		l.light_energy = 1.6
		var rc := Vector2((ICE_ROOMS[n][0] as Rect2i).get_center())
		l.position = Vector3(rc.x, 2.5, rc.y)
		root.add_child(l)
	for c in boulders.keys(): boulders[c] = _boulder(c)

func _cell_body() -> StaticBody3D:
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.96, 4, 0.96)
	cs.shape = box
	cs.position = Vector3(0, 2, 0)
	body.add_child(cs)
	return body

## A pushable boulder: round, a cell wide, in this cave's own stone.
func _boulder(c: Vector2i) -> Node3D:
	var node := Node3D.new()
	var mi := MeshInstance3D.new()
	mi.mesh = Props3D.push_boulder(absi(c.x * 7 + c.y * 13) % 3)
	mi.material_override = Props3D.cave_mat(kind)
	mi.scale = Vector3.ONE * 1.3   # the look only; the body stays one cell
	mi.rotation.y = float(absi(c.x * 31 + c.y * 17) % 628) / 100.0
	node.add_child(mi)
	node.position = Vector3(c.x + 0.5, 0, c.y + 0.5)
	node.add_child(_cell_body())
	root.add_child(node)
	return node

## Cave decor in 3D (true), or false to leave it a sprite (the pedestal).
## Three takes of each, picked by place; ice caves swap in ice, sea caves
## moss.
func _props3d(name: String, list: Array, rng: RandomNumberGenerator) -> bool:
	var by: Dictionary = {}   # [mesh, material] -> transforms
	var add := func(mesh: Mesh, m: Material, x: Transform3D):
		var key := [mesh, m]
		if not by.has(key): by[key] = []
		by[key].append(x)
	var stone := Props3D.cave_mat(kind)
	var gem_glow := false
	for p: Vector3 in list:
		var v := absi(int(p.x * 7.0) * 31 + int(p.z * 7.0) * 17) % 3
		var x := Props3D.xf(p, 1.0, rng)
		if name == "rock_ice2":
			for part in Props3D.ice_rock(v): add.call(part[0], Props3D.named_mat(part[1]), Props3D.xf(p, 0.95, rng))
		elif name.begins_with("cave_boulder"):
			if icy:
				for part in Props3D.ice_rock(v): add.call(part[0], Props3D.named_mat(part[1]), Props3D.xf(p, 1.0, rng))
			else:
				add.call(Props3D.boulder(v, "cave"), Props3D.named_mat("mossy") if kind == KIND.SEA else stone, Props3D.xf(p, rng.randf_range(1.4, 1.7), rng))
		elif name == "cave_rocks1":
			for k in 3:
				var q := p + Vector3(rng.randf_range(-0.4, 0.4), 0, rng.randf_range(-0.4, 0.4))
				add.call(Props3D.pebble(k), Props3D.named_mat("mossy") if kind == KIND.SEA else stone, Props3D.xf(q, rng.randf_range(0.3, 0.5), rng))
		elif name.begins_with("cave_stalagmite"):
			if icy: add.call(Props3D.ice_spire(v % 2), Props3D.named_mat("ice"), x)
			elif kind == KIND.SEA: add.call(Props3D.stalagmite(v, true), Props3D.named_mat("mossy"), Props3D.xf(p, 1.3, rng))
			else: add.call(Props3D.stalagmite(v), Props3D.spec_mat("stalagmite", Props3D.sprite_spec("res://assets/cave/cave_stalagmite1.png", 4)), Props3D.xf(p, 1.15, rng))
		elif name == "cave_spike1":
			if icy: add.call(Props3D.ice_spire(1), Props3D.named_mat("ice"), x)
			else: add.call(Props3D.spike(v), Props3D.spec_mat("spike", Props3D.sprite_spec("res://assets/cave/cave_spike1.png", 1)), x)
		elif name == "cave_ladder1":
			add.call(Landmarks3D.mesh("cave_ladder1"), null, Transform3D(Basis(), p))
		elif name.begins_with("cave_crystal"):
			var col: Color = Props3D.GEMS.get(name.trim_prefix("cave_crystal_"), Color(0.8, 0.5, 1))
			var parts: Array = Props3D.crystal(v)
			var cx := Transform3D(x.basis.scaled(Vector3(0.8, 0.5, 0.8)), x.origin)
			if parts[0] != null: add.call(parts[0], stone, cx)
			add.call(parts[1], Props3D.gem_mat(col), cx)
			gem_glow = true
		elif name == "cave1_regipedistal1":
			# One of three designs per cave, stone and glow by cave kind.
			var d := rng.randi() % 3
			add.call(Landmarks3D.pedestal(d, kind), null, Transform3D(Basis().scaled(Vector3.ONE * PED_SCALE), p))
			var body := StaticBody3D.new()
			var cs := CollisionShape3D.new()
			var bs := BoxShape3D.new()
			var fp: Vector2 = Landmarks3D.PED_SIZE[d] * PED_SCALE * 0.85
			bs.size = Vector3(fp.x, 1.4, fp.y)
			cs.shape = bs
			body.position = p + Vector3(0, 0.7, 0)
			body.add_child(cs)
			root.add_child(body)
		else:
			return false
	for key in by:
		Props3D.batch(root, key[0], key[1], by[key])
	return true

## Stalactites (icicles in ice caves) off the tops of walls that face the
## camera: a wall cell with open floor just south of it.
func _hanging(open: PackedByteArray, height: PackedFloat32Array, rng: RandomNumberGenerator) -> void:
	var xfs: Array = []
	for k in W * (H - 1):
		if open[k] == 1 or open[k + W] == 0: continue
		var i := k % W
		var j := k / W
		if height[k] < WALL - 0.1: continue
		if rng.randf() > (0.22 if icy else 0.12): continue
		var v := rng.randi() % 3
		var p := Vector3(i + rng.randf_range(0.2, 0.8), WALL - 0.15, j + 1.0 + 0.12)
		xfs.append([v, Transform3D(Basis(Vector3.UP, rng.randf_range(-0.3, 0.3)).scaled(Vector3.ONE * rng.randf_range(0.6, 1.0)), p)])
	var m := Props3D.named_mat("ice") if icy else Props3D.cave_mat(kind)
	for v in 3:
		var list: Array = xfs.filter(func(e): return e[0] == v).map(func(e): return e[1])
		if not list.is_empty(): Props3D.batch(root, Props3D.hanging(v, icy), m, list, false)

## Storm bands: cracks faint when quiet, brighter as they charge, blazing
## with lightning arcing across when live.
func tick(delta: float) -> void:
	storm_t += delta
	bolt_t -= delta
	var redraw := bolt_t <= 0.0
	if redraw: bolt_t = 0.06
	var im: ImmediateMesh = bolts.mesh if bolts != null else null
	if redraw and im != null: im.clear_surfaces()
	var began := false
	for b in band_mats.size():
		var st := _band_phase(b)
		(band_mats[b] as ShaderMaterial).set_shader_parameter("charge", 0.0 if st == 0 else (0.45 if st == 1 else 1.0))
		if b < band_lights.size():
			(band_lights[b] as OmniLight3D).light_energy = 0.0 if st == 0 else (0.25 if st == 1 else 1.6 + 1.2 * randf())
		if not redraw or im == null or st == 0: continue
		var r: Rect2 = band_rects[b]
		if st == 1 and randf() >= 0.5: continue
		if not began:
			im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
			began = true
		if st == 2:
			var cz := r.get_center().y
			_bolt(im, Vector3(r.position.x, 0.3, cz + randf_range(-0.2, 0.2) * r.size.y), Vector3(r.end.x, 0.3, cz + randf_range(-0.2, 0.2) * r.size.y), r.size.y * 0.22, 0.045)
			if randf() < 0.5: _bolt(im, Vector3(r.position.x, 0.3, cz), Vector3(r.end.x, 0.3, cz), r.size.y * 0.3, 0.025)
		else:
			var x := randf_range(r.position.x, r.end.x - 0.6)
			var z := randf_range(r.position.y, r.end.y)
			_bolt(im, Vector3(x, 0.08, z), Vector3(x + randf_range(0.3, 0.6), 0.08, z + randf_range(-0.2, 0.2)), 0.12, 0.025)
	if began: im.surface_end()

## One jagged bolt from a to b as crossed ribbons (seen from any angle).
func _bolt(im: ImmediateMesh, a: Vector3, b: Vector3, wander: float, w: float) -> void:
	var steps := maxi(3, int(a.distance_to(b) / 0.7))
	var pts: Array[Vector3] = []
	for i in steps + 1:
		var t := float(i) / steps
		var p := a.lerp(b, t)
		if i > 0 and i < steps:
			p += Vector3(0, randf_range(-0.04, 0.06), randf_range(-wander, wander))
		pts.append(p)
	var col := Color(1.0, 0.9, 0.45)
	for i in steps:
		var p0 := pts[i]
		var p1 := pts[i + 1]
		for off in [Vector3(0, w, 0), Vector3(0, 0, w)]:
			for v in [p0 - off, p1 - off, p1 + off, p0 - off, p1 + off, p0 + off]:
				im.surface_set_color(col)
				im.surface_add_vertex(v)

func has_boulder(c: Vector2i) -> bool:
	return boulders.has(c)

## Push the boulder at c one cell along d: onto free floor, or into lava
## (crusting it over: the boulder's gone and the cell is floor).
func push(c: Vector2i, d: Vector2i) -> bool:
	if not boulders.has(c): return false
	var to := c + d
	if to.x < 0 or to.y < 0 or to.x >= W or to.y >= H or boulders.has(to): return false
	var node: Node3D = boulders[c]
	if lava.has(to):
		# The boulder sinks in and the lava crusts over: cooled rock, dim cracks.
		var cm := ShaderMaterial.new()
		cm.shader = LAVA_SH
		cm.set_shader_parameter("cooled", true)
		var ln := lava[to] as MeshInstance3D
		ln.material_override = cm
		for ch in ln.get_children(): ch.queue_free()
		lava.erase(to)
		crusts[to] = ln
		node.queue_free()
		boulders.erase(c)
		_set_floor(c, true)
		_set_floor(to, true)
		return true
	if open_cells[to.y * W + to.x] == 0: return false
	boulders.erase(c)
	boulders[to] = node
	node.position = Vector3(to.x + 0.5, 0, to.y + 0.5)
	_set_floor(c, true)
	_set_floor(to, false)
	return true

func _set_floor(c: Vector2i, walk: bool) -> void:
	open_cells[c.y * W + c.x] = 1 if walk else 0
	rocks[c.y * W + c.x] = 0 if walk else 1

## Room n's boulders back where they started (unless its lava's crossed).
func reset_room(n: int) -> void:
	var r: Rect2i = ICE_ROOMS[n][0]
	var moved := false
	for c in boulders.keys():
		if r.has_point(c) and not c in boulder_start[n]: moved = true
	var used := 0
	for c in boulder_start[n]:
		if not boulders.has(c): used += 1
	if not moved and used == 0: return
	if room_crossed(n): return
	# Lava comes back too where it was filled.
	for c in boulders.keys():
		if r.has_point(c):
			(boulders[c] as Node3D).queue_free()
			boulders.erase(c)
			_set_floor(c, true)
	var lm := ShaderMaterial.new()
	lm.shader = LAVA_SH
	for c in crusts.keys():
		if r.has_point(c):
			(crusts[c] as Node3D).queue_free()
			crusts.erase(c)
	for j in MAGMA_LAVA[n]:
		for i in range(r.position.x, r.end.x):
			var c := Vector2i(i, j)
			if lava.has(c): continue
			var q := PlaneMesh.new()
			q.size = Vector2(1, 1)
			var mi := MeshInstance3D.new()
			mi.mesh = q
			mi.material_override = lm
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.position = Vector3(c.x + 0.5, 0.03, c.y + 0.5)
			mi.add_child(_cell_body())
			root.add_child(mi)
			lava[c] = mi
			_set_floor(c, false)
	for c in boulder_start[n]:
		boulders[c] = _boulder(c)
		_set_floor(c, false)

## Can you walk through room n now (way in to way out)?
func room_crossed(n: int) -> bool:
	var room: Array = ICE_ROOMS[n]
	var r: Rect2i = room[0]
	var seen := {}
	var queue: Array = room[1].duplicate()
	for c in queue: seen[c] = true
	while not queue.is_empty():
		var c: Vector2i = queue.pop_front()
		if c in room[2]: return true
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var q := c + d
			if seen.has(q) or not (r.has_point(q) or q in room[2]): continue
			if open_cells[q.y * W + q.x] == 0: continue
			seen[q] = true
			queue.append(q)
	return false

## Fewest slides through an ice room from a way-in cell to a way-out cell,
## or -1 if impossible or you could get stuck somewhere.
func _ice_solve(open: PackedByteArray, trial: PackedByteArray, r: Rect2i, ins: Array, outs: Array) -> int:
	var dirs := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	var doors := {}
	for c in ins: doors[c] = 0
	for c in outs: doors[c] = 1
	var free := func(c: Vector2i) -> bool:
		if doors.has(c): return true
		if not r.has_point(c): return false
		return trial[c.y * W + c.x] == 0
	# One move from a resting cell: walk along a door's floor, or slide.
	var moves := func(c: Vector2i) -> Array:
		var out: Array = []
		for d: Vector2i in dirs:
			var cur := c + d
			if not free.call(cur): continue
			if doors.has(cur) and doors.has(c):
				out.append(cur)
				continue
			while not doors.has(cur):
				var nx: Vector2i = cur + d
				if not free.call(nx): break
				cur = nx
			out.append(cur)
		return out
	var reach := func(starts: Array) -> Dictionary:
		var seen := {}
		var queue: Array = []
		for c in starts:
			seen[c] = 0
			queue.append(c)
		while not queue.is_empty():
			var c: Vector2i = queue.pop_front()
			for m: Vector2i in moves.call(c):
				if not seen.has(m):
					seen[m] = int(seen[c]) + (0 if doors.has(m) and doors.has(c) else 1)
					queue.append(m)
		return seen
	var from_in: Dictionary = reach.call(ins)
	var best := -1
	for c in outs:
		if from_in.has(c) and (best < 0 or int(from_in[c]) < best): best = int(from_in[c])
	if best < 0: return -1
	var from_out: Dictionary = reach.call(outs)
	if not from_out.has(ins[0]): return -1
	# Nowhere to get stuck: every resting cell reached leads back to a door.
	for start in [from_in, from_out]:
		for c in start:
			if doors.has(c): continue
			var back: Dictionary = reach.call([c])
			var ok := false
			for dc in doors:
				if back.has(dc): ok = true; break
			if not ok: return -1
	return best

## Test: the moves (directions) that take you through ice room n, from its
## first way-in cell to a way-out cell, with the cell each one ends on.
func ice_route(n: int) -> Array:
	var room: Array = ICE_ROOMS[n]
	var r: Rect2i = room[0]
	var doors := {}
	for c in room[1]: doors[c] = 0
	for c in room[2]: doors[c] = 1
	var free := func(c: Vector2i) -> bool:
		if doors.has(c): return true
		return r.has_point(c) and rocks[c.y * W + c.x] == 0
	var start: Vector2i = room[1][0]
	var prev := {start: null}
	var queue: Array = [start]
	var goal = null
	while not queue.is_empty() and goal == null:
		var c: Vector2i = queue.pop_front()
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var cur := c + d
			if not free.call(cur): continue
			if not (doors.has(cur) and doors.has(c)):
				while not doors.has(cur):
					if not free.call(cur + d): break
					cur += d
			if prev.has(cur): continue
			prev[cur] = [c, d]
			if doors.get(cur, 0) == 1:
				goal = cur
				break
			queue.append(cur)
	var out: Array = []
	var at = goal
	while at != null and prev[at] != null:
		out.push_front([prev[at][1], at])
		at = prev[at][0]
	return out

func _rock_layout(rng: RandomNumberGenerator, exit_count: int) -> PackedByteArray:
	W = (114 if kind == KIND.DEEP else 84) + 36 * (exit_count - 1)
	H = 88 if kind == KIND.DEEP else 66
	var open := PackedByteArray()
	open.resize(W * H)
	for k in W * H:
		var i := k % W
		var j := k / W
		open[k] = 1 if i > 1 and j > 1 and i < W - 2 and j < H - 2 and rng.randf() > 0.6 else 0
	for pass_i in 5:
		var next := open.duplicate()
		for j in range(1, H - 1):
			for i in range(1, W - 1):
				var n := 0
				for dj in range(-1, 2):
					for di in range(-1, 2):
						if open[(j + dj) * W + i + di] == 0: n += 1
				next[j * W + i] = 0 if n >= 5 else 1
		open = next
	# A passage up from each exit so the start always opens out, and a
	# winding tunnel joining each exit to the next through the deep part.
	exits.clear()
	for e in exit_count:
		exits.append(int(W * (e + 1) / float(exit_count + 1)))
	var ex := exits[0]
	for x in exits:
		for j in range(H - 8, H - 1):
			for i in range(x - 2, x + 2):
				open[j * W + i] = 1
	# Chambers here and there, joined by winding tunnels: each exit to its
	# nearest chamber, then on from chamber to chamber, a loop or two, and
	# a few dead ends.
	var rooms: Array[Vector2] = []
	for tries in 400:
		if rooms.size() >= int(W * H / 480.0): break
		var c := Vector2(rng.randf_range(5, W - 6), rng.randf_range(5, H - 11))
		var ok := true
		for o in rooms:
			if o.distance_to(c) < 14.0: ok = false
		if ok: rooms.append(c)
	for c in rooms:
		var rad := rng.randf_range(3.2, 5.6)
		var rn := rng.randf() * 10.0
		for j in range(int(c.y - rad - 2), int(c.y + rad + 3)):
			for i in range(int(c.x - rad - 2), int(c.x + rad + 3)):
				if i < 2 or j < 2 or i >= W - 2 or j >= H - 2: continue
				var v := Vector2(i + 0.5, j + 0.5) - c
				var edge := rad * (0.8 + 0.35 * sin(v.angle() * 3.0 + rn) + 0.1 * sin(v.angle() * 7.0 + rn * 2.0))
				if v.length() < edge: open[j * W + i] = 1
	var linked: Array[Vector2] = []
	for x in exits:
		var start := Vector2(x, H - 8)
		var best := 0
		for n in rooms.size():
			if rooms[n].distance_to(start) < rooms[best].distance_to(start): best = n
		if not rooms.is_empty(): _tunnel(open, start, rooms[best], rng)
	# Chain the rooms nearest-first from the first exit.
	var left := rooms.duplicate()
	var at := Vector2(ex, H - 8)
	while not left.is_empty():
		var best := 0
		for n in left.size():
			if left[n].distance_to(at) < left[best].distance_to(at): best = n
		var nxt: Vector2 = left[best]
		left.remove_at(best)
		if at != Vector2(ex, H - 8) or linked.is_empty(): _tunnel(open, at, nxt, rng)
		linked.append(nxt)
		at = nxt
	for loop_i in 2:
		if rooms.size() < 4: break
		var a := rooms[rng.randi() % rooms.size()]
		var b := rooms[rng.randi() % rooms.size()]
		if a.distance_to(b) > 8.0 and a.distance_to(b) < 30.0: _tunnel(open, a, b, rng)
	for dead_i in 3:
		if rooms.is_empty(): break
		var a := rooms[rng.randi() % rooms.size()]
		var b := a + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(9, 18)
		b = b.clamp(Vector2(3, 3), Vector2(W - 4, H - 10))
		_tunnel(open, a, b, rng)
	return open

## Smooth ground over the cells: walls and pools blurred into rounded
## shapes (the island's terrain is built the same way), floors flat at 0 so
## you walk where the cells are open, pits carved where the way down is.
func _mesh(open: PackedByteArray, height: PackedFloat32Array, strip: int, ex: int, rng: RandomNumberGenerator) -> MeshInstance3D:
	var nw := (W + 2 * MARGIN) * FC + 1
	var nh := (H + 2 * MARGIN) * FC + 1
	var wm := PackedFloat32Array(); wm.resize(nw * nh)
	var wh := PackedFloat32Array(); wh.resize(nw * nh)
	var pm := PackedFloat32Array(); pm.resize(nw * nh)
	for fj in nh:
		for fi in nw:
			var x := fi / float(FC) - MARGIN - 0.5
			var z := fj / float(FC) - MARGIN - 0.5
			var i0 := floori(x)
			var j0 := floori(z)
			var fx := x - i0
			var fz := z - j0
			var a := Vector3.ZERO
			for c in 4:
				var ci := i0 + (c & 1)
				var cj := j0 + (c >> 1)
				var w := (fx if c & 1 else 1.0 - fx) * (fz if c >> 1 else 1.0 - fz)
				var wall := 1.0
				var hh := LOW + 0.3 if cj >= H else WALL
				var pool := 0.0
				# Past the bottom, the way out runs on toward daylight.
				if depth == 0 and cj >= H and (ci in exits or ci + 1 in exits): wall = 0.0
				if ci >= 0 and cj >= 0 and ci < W and cj < H:
					var k := cj * W + ci
					wall = 1.0 if open[k] == 0 and pools[k] == 0 and (rocks.is_empty() or rocks[k] == 0) else 0.0
					if depth == 0 and cj == H - 1 and (ci in exits or ci + 1 in exits): wall = 0.0
					hh = height[k]
					pool = float(pools[k])
				a += Vector3(wall, wall * hh, pool) * w
			var q := fj * nw + fi
			wm[q] = a.x; wh[q] = a.y; pm[q] = a.z
	for arr in [wm, wh, pm]: _blur(arr, nw, nh, 3)
	var tn := FastNoiseLite.new()
	tn.seed = rng.randi()
	tn.frequency = 0.25
	var fh := PackedFloat32Array(); fh.resize(nw * nh)
	var dl := down - ORIGIN
	var pit_r := 1.35 if down_kind == 2 else 1.0
	for fj in nh:
		for fi in nw:
			var q := fj * nw + fi
			var m := wm[q]
			var x := fi / float(FC) - MARGIN
			var z := fj / float(FC) - MARGIN
			var h := wh[q] / maxf(m, 0.001) * smoothstep(0.5, 0.85, m)
			# Lumpy rock on the wall tops, small rises in the floor.
			h += (tn.get_noise_2d(x, z) * 0.9 + 0.35) * smoothstep(0.8, 1.0, m)
			h += tn.get_noise_2d(x * 2.0 + 50.0, z * 2.0) * 0.07 * (1.0 - smoothstep(0.25, 0.5, m))
			h -= 1.3 * smoothstep(0.45, 0.85, pm[q])
			if down_kind > 0:
				h -= PIT * (1.0 - smoothstep(pit_r * 0.55, pit_r, Vector2(x - dl.x, z - dl.z).length()))
			fh[q] = h
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	var step := 1.0 / FC
	for fj in nh:
		for fi in nw:
			var q := fj * nw + fi
			verts.append(Vector3(fi * step - MARGIN, fh[q], fj * step - MARGIN))
			# Floor darkens toward the walls.
			var ao := 1.0 - 0.35 * smoothstep(0.12, 0.5, wm[q])
			cols.append(Color(ao, ao, ao))
			var hl := fh[q - 1] if fi > 0 else fh[q]
			var hr := fh[q + 1] if fi < nw - 1 else fh[q]
			var hu := fh[q - nw] if fj > 0 else fh[q]
			var hd := fh[q + nw] if fj < nh - 1 else fh[q]
			normals.append(Vector3(hl - hr, 2.0 * step, hu - hd).normalized())
	for fj in nh - 1:
		for fi in nw - 1:
			var a := fj * nw + fi
			var b := a + 1
			var c := a + nw
			var d := c + 1
			if absf(fh[a] - fh[d]) <= absf(fh[b] - fh[c]): idx.append_array([a, b, d, a, d, c])
			else: idx.append_array([a, b, c, b, d, c])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = cols
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	# Ground kinds per cell: cave floor (two kinds, mixed), dark rock on the
	# wall tops; the wall faces take the island's cliff strip.
	var sz := maxi(W, H) + 2 * MARGIN
	var kinds := PackedByteArray(); kinds.resize(sz * sz * 4)
	for j in range(-MARGIN, sz - MARGIN):
		for i in range(-MARGIN, sz - MARGIN):
			var o := ((j + MARGIN) * sz + i + MARGIN) * 4
			var solid := true
			if i >= 0 and j >= 0 and i < W and j < H:
				var k := j * W + i
				solid = open[k] == 0 and pools[k] == 0 and (rocks.is_empty() or rocks[k] == 0)
			if depth == 0 and j >= H - 1 and (i in exits or i + 1 in exits): solid = false
			kinds[o] = 22 if solid else (21 if rng.randf() < 0.25 else 20)
			if not solid and i >= 0 and j >= 0 and i < W and j < H and not ice.is_empty() and ice[j * W + i] == 1: kinds[o] = IslandGen.G.ICE
			if not solid and lava.has(Vector2i(i, j)): kinds[o] = IslandGen.G.VOLCANO
			kinds[o + 1] = strip
			kinds[o + 2] = 128
			kinds[o + 3] = 255
	var mat: ShaderMaterial = base_mat.duplicate() if base_mat != null else ShaderMaterial.new()
	if base_mat == null: mat.shader = load("res://shaders/terrain.gdshader")
	mat.set_shader_parameter("kind_map", ImageTexture.create_from_image(Image.create_from_data(sz, sz, false, Image.FORMAT_RGBA8, kinds)))
	mat.set_shader_parameter("size", float(sz))
	mat.set_shader_parameter("origin", Vector2(ORIGIN.x - MARGIN, ORIGIN.z - MARGIN))
	mat.set_shader_parameter("use_ao", 1.0)
	# Ice edges exact (where the slide starts must be where the ice shows).
	mat.set_shader_parameter("jitter", 0.0 if kind == KIND.ICE else 0.9)
	mat.set_shader_parameter("sea_sand", 0.0)
	mat.set_shader_parameter("depth_dark", 0.92)
	mat.set_shader_parameter("level_h", WALL)
	mat.set_shader_parameter("shore_y", 0.0)
	var tint: Color = {KIND.ROCK: Color(1, 1, 1), KIND.DEEP: Color(0.72, 0.7, 0.74), KIND.SEA: Color(0.82, 0.92, 1.0), KIND.CRYSTAL: Color(0.92, 0.84, 1.0), KIND.ICE: Color(0.86, 0.95, 1.08),
		KIND.STORM: Color(0.9, 0.92, 1.0), KIND.MAGMA: Color(1.08, 0.86, 0.78)}[kind]
	if depth > 0: tint *= 0.78
	mat.set_shader_parameter("tint", Vector3(tint.r, tint.g, tint.b))
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	# Sea water over the pools.
	if pools.count(1) > 0:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for j in range(1, H - 1):
			for i in range(1, W - 1):
				var near := false
				for dj in range(-1, 2):
					for di in range(-1, 2):
						if pools[(j + dj) * W + i + di] == 1: near = true
				if near: _quad(st, Vector3(i, -0.3, j), Vector3(i + 1, -0.3, j), Vector3(i + 1, -0.3, j + 1), Vector3(i, -0.3, j + 1), Vector2(0, 0), Vector2(1, 1))
		var wm2 := StandardMaterial3D.new()
		wm2.albedo_color = Color(0.12, 0.38, 0.55, 0.72)
		wm2.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		wm2.emission_enabled = true
		wm2.emission = Color(0.04, 0.14, 0.22)
		wm2.roughness = 0.1
		wm2.metallic_specular = 0.9
		st.generate_normals()
		var wmi := MeshInstance3D.new()
		wmi.mesh = st.commit()
		wmi.material_override = wm2
		mi.add_child(wmi)
	return mi

## A winding tunnel from a to b, 2 m wide (sometimes 3).
func _tunnel(open: PackedByteArray, a: Vector2, b: Vector2, rng: RandomNumberGenerator) -> void:
	var p := a
	var head := (b - a).angle()
	var wide := rng.randf() < 0.3
	var wob := rng.randf() * TAU
	for step in int(a.distance_to(b) * 4.0) + 20:
		if p.distance_to(b) < 1.0: break
		var want := (b - p).angle()
		# Meander: pull toward b, plus a slow sway and a little jitter;
		# straight in for the last few metres.
		var pull := 0.12 if p.distance_to(b) > 5.0 else 0.6
		head = lerp_angle(head, want, pull) + sin(step * 0.18 + wob) * 0.22 + rng.randf_range(-0.25, 0.25)
		p += Vector2.from_angle(head)
		p.x = clampf(p.x, 2, W - 3); p.y = clampf(p.y, 2, H - 3)
		for dj in range(-1, 3 if wide else 2):
			for di in range(-1, 3 if wide else 2):
				var q := (int(p.y) + dj) * W + int(p.x) + di
				if q >= 0 and q < W * H: open[q] = 1

## Daylight down each way out: a warm light and a glow on the floor that
## grows toward the open air.
func _exit_light() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for x in exits:
		var l := OmniLight3D.new()
		l.light_color = Color(1, 0.93, 0.78)
		l.light_energy = 2.2
		l.omni_range = 6.5
		l.position = Vector3(x + 0.5, 1.4, H + 0.5)
		root.add_child(l)
		var z0 := H - 3.0
		var z1 := H + MARGIN
		# Three strips across the passage, the middle brightest.
		var xs := [x - 1.2, x - 0.3, x + 1.3, x + 2.2]
		var al := [0.0, 0.7, 0.7, 0.0]
		for n in 3:
			var pts := [Vector3(xs[n], 0.04, z0), Vector3(xs[n + 1], 0.04, z0), Vector3(xs[n + 1], 0.04, z1), Vector3(xs[n], 0.04, z1)]
			var cols := [Color(1, 0.95, 0.8, 0), Color(1, 0.95, 0.8, 0), Color(1, 0.95, 0.8, al[n + 1]), Color(1, 0.95, 0.8, al[n])]
			for v in [0, 1, 2, 0, 2, 3]:
				st.set_color(cols[v])
				st.add_vertex(pts[v])
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)

static func _blur(a: PackedFloat32Array, w: int, h: int, r: int) -> void:
	for pass_i in 2:
		var t := a.duplicate()
		for j in h:
			var acc := 0.0
			for i in range(-r, r + 1): acc += t[j * w + clampi(i, 0, w - 1)]
			for i in w:
				a[j * w + i] = acc / (2 * r + 1)
				acc += t[j * w + mini(i + r + 1, w - 1)] - t[j * w + maxi(i - r, 0)]
		t = a.duplicate()
		for i in w:
			var acc := 0.0
			for j in range(-r, r + 1): acc += t[clampi(j, 0, h - 1) * w + i]
			for j in h:
				a[j * w + i] = acc / (2 * r + 1)
				acc += t[mini(j + r + 1, h - 1) * w + i] - t[maxi(j - r, 0) * w + i]

static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, uv0: Vector2, uv1: Vector2) -> void:
	var uvs := [uv0, Vector2(uv1.x, uv0.y), uv1, Vector2(uv0.x, uv1.y)]
	var pts := [a, b, c, d]
	for n in [0, 1, 2, 0, 2, 3]:
		st.set_uv(uvs[n])
		st.add_vertex(pts[n])

static func _mat(path: String) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = load(path)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 1.0
	return m

func _bodies(open: PackedByteArray, height: PackedFloat32Array) -> StaticBody3D:
	var body := StaticBody3D.new()
	var ground := CollisionShape3D.new()
	var plane := WorldBoundaryShape3D.new()
	ground.shape = plane
	body.add_child(ground)
	for k in W * H:
		if open[k] == 1: continue
		var i := k % W
		var j := k / W
		if lava.has(Vector2i(i, j)) or boulders.has(Vector2i(i, j)): continue
		var edge := false
		for d in [1, -1, W, -W]:
			var q: int = k + d
			if q >= 0 and q < W * H and open[q] == 1: edge = true
		if not edge: continue
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(1, 4, 1)
		cs.shape = box
		cs.position = Vector3(i + 0.5, 2, j + 0.5)
		body.add_child(cs)
	return body

func _decor(open: PackedByteArray, dist: PackedInt32Array, far: int, rng: RandomNumberGenerator, far_cell: int) -> void:
	var spots := {}
	var solid: Array = []   # [position, sprite]
	var lights := 0
	if kind == KIND.ICE:
		# Rocks on the ice, exactly on their cells; pale light here and there.
		var rk: Array = []
		for k in W * H:
			if rocks[k] == 1: rk.append(Vector3(k % W + 0.5, 0, k / W + 0.5))
		if not rk.is_empty(): spots["rock_ice2"] = rk
		for room in ICE_ROOMS:
			var l := OmniLight3D.new()
			l.light_color = Color(0.6, 0.85, 1.0)
			l.omni_range = 9.0
			l.light_energy = 1.4
			var rc: Vector2 = Vector2((room[0] as Rect2i).get_center())
			l.position = Vector3(rc.x, 2.5, rc.y)
			root.add_child(l)
	for k in W * H:
		if open[k] == 0 or dist[k] < 6: continue
		if not ice.is_empty() and ice[k] == 1: continue
		if kind >= KIND.ICE and room_of(Vector2i(k % W, k / W)) >= 0: continue
		var p := Vector3(k % W + 0.5 + rng.randf_range(-0.2, 0.2), 0, k / W + 0.5 + rng.randf_range(-0.2, 0.2))
		if down_kind > 0 and p.distance_to(down - ORIGIN) < 2.4: continue
		if depth > 0 and p.distance_to(up - ORIGIN) < 2.4: continue
		if ped_cell >= 0 and Vector2(p.x, p.z).distance_to(Vector2(ped_cell % W + 0.5, ped_cell / W + 0.5)) < PED_ROOM + 0.5: continue
		var deep := dist[k] > far * 0.6 or kind == KIND.CRYSTAL
		var r := rng.randf()
		var name := ""
		var crystal_odds := 0.05 if kind == KIND.CRYSTAL else 0.06
		var max_lights := 16 if kind == KIND.CRYSTAL else 8
		if deep and r < crystal_odds:
			name = ["cave_crystal_purple", "cave_crystal_green", "cave_crystal_red", "cave_crystal_yellow"][rng.randi() % 4]
			if lights < max_lights and rng.randf() < 0.5:
				var l := OmniLight3D.new()
				l.light_color = {"cave_crystal_purple": Color(0.8, 0.5, 1), "cave_crystal_green": Color(0.5, 1, 0.6),
					"cave_crystal_red": Color(1, 0.45, 0.4), "cave_crystal_yellow": Color(1, 0.9, 0.4)}[name]
				l.omni_range = 4.0
				l.light_energy = 1.2
				l.position = p + Vector3(0, 0.6, 0)
				root.add_child(l)
				lights += 1
		elif r < 0.04: name = "cave_boulder1" if rng.randf() < 0.5 else "cave_boulder2"
		elif r < 0.07: name = "cave_rocks1"
		elif r < 0.09: name = "cave_stalagmite1" if rng.randf() < 0.5 else "cave_stalagmite2"
		elif r < 0.1: name = "cave_spike1"
		if name == "": continue
		# Bird caves' passages are narrow: a solid rock there could shut
		# the way, so only open ground gets one (else loose pebbles).
		if kind >= KIND.ICE and name != "cave_rocks1" and not name.begins_with("cave_crystal"):
			var ci := int(p.x)
			var cj := int(p.z)
			var around := 0
			for dj in [-1, 0, 1]:
				for di in [-1, 0, 1]:
					var q2: int = (cj + dj) * W + ci + di
					if q2 >= 0 and q2 < W * H and open[q2] == 1: around += 1
			if around < 9: name = "cave_rocks1"
		if not spots.has(name): spots[name] = []
		spots[name].append(p)
		# Solid in every cave (bird caves keep decor out of their rooms).
		if name != "cave_rocks1": solid.append([p, "cave:" + name])
	# The Regi pedestal at the far end (top floor only).
	if ped_cell >= 0:
		pedestal = ORIGIN + Vector3(ped_cell % W + 0.5, 0, ped_cell / W + 0.5)
		var pl := OmniLight3D.new()
		pl.light_color = Landmarks3D.PED_GLOW[clampi(kind, 0, 3)]
		pl.omni_range = PED_ROOM + 2.0
		pl.light_energy = 1.3
		pl.position = pedestal - ORIGIN + Vector3(0, 2.2, 0)
		root.add_child(pl)
		spots["cave1_regipedistal1"] = [pedestal - ORIGIN]
	# Ladders: down into the pit, and up from the lower floor.
	if down_kind == 1: spots["cave_ladder1"] = [down - ORIGIN + Vector3(0, -1.3, 0)]
	if depth > 0: spots["cave_ladder1"] = [up - ORIGIN]
	for name in spots:
		if not _props3d(name, spots[name], rng):
			Flora._batch(root, name if name.begins_with("rock_") else "cave:" + name, spots[name], rng)
	_hanging(open, heights, rng)
	var body := StaticBody3D.new()
	for sp in solid:
		var cs := Flora._solid_shape(String(sp[1]))
		cs.position += sp[0]
		body.add_child(cs)
	root.add_child(body)
