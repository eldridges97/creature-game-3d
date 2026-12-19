class_name IslandGen
extends RefCounted
## Island as data: a height map in metres, water, and a ground colour per
## sample. No tiles. Island types, shapes and climate follow the old 2D
## generator (island_noise_generator.gd); terraces, lakes and rivers are new.

const SIZE := 1024         # samples per side, 1 m apart
const W := SIZE / 512.0    # island size against the first 512 m islands
const FEAT := 3.0          # lakes and rivers against the first islands
const LEVEL_H := 2.0       # metres per terrace level
const CLIFF_W := 0.5       # horizontal width of a cliff face, metres
const LEVELS := 20.0
const LV := LEVELS / 5.0     # level thresholds below were tuned at 5 levels
const LAPSE := 0.010 / LV    # colder per metre up (tuned when peaks were ~10 m)       # raw height 1.0 = this many levels
const SHORE_Y := 0.35      # flat lowland height above the sea
const FINE := 2            # render samples per metre
const FS := (SIZE - 1) * FINE + 1
const NO_WATER := -1000.0

const TYPES := ["classic", "volcanic", "frozen", "desert", "jungle", "lakeland",
	"archipelago", "isles", "twin", "hotspot", "arc", "atoll", "caldera",
	"fjordland", "karst", "barrier",
	# Combined: the first part's landmass with the second part's features.
	"archipelago+atoll", "isles+karst", "jungle+karst", "hotspot+atoll",
	"archipelago+volcanic", "frozen+fjordland", "desert+barrier", "twin+volcanic",
	"lakeland+fjordland", "classic+barrier", "isles+atoll"]
const TEMP_BIAS := {"frozen": -0.35, "desert": 0.20, "jungle": 0.15, "volcanic": 0.10,
	"hotspot": 0.12, "arc": -0.22, "atoll": 0.20, "fjordland": -0.30, "karst": 0.15}
const MOIST_BIAS := {"desert": -0.15, "jungle": 0.20, "lakeland": 0.15, "volcanic": -0.05,
	"hotspot": 0.10, "atoll": 0.10, "fjordland": 0.30, "karst": 0.25, "barrier": 0.15}
const LAKES := {"lakeland": 7, "classic": 2, "jungle": 2, "frozen": 2, "volcanic": 1,
	"isles": 2, "twin": 2, "fjordland": 2, "karst": 1, "barrier": 2, "hotspot": 1}
const RIVERS := {"classic": 3, "lakeland": 4, "jungle": 5, "frozen": 2, "volcanic": 2,
	"desert": 1, "isles": 3, "twin": 3, "hotspot": 3, "fjordland": 3, "karst": 3,
	"barrier": 3, "caldera": 2, "archipelago": 3}

var seed_value := 0
var roll := PackedFloat32Array()        # gentle rise and fall of the flats, metres
var _edge_t: FastNoiseLite                # fine jitter on climate so biome edges interfinger
var _edge_m: FastNoiseLite
var steps := PackedByteArray()          # levels per cliff, per cell (see _terrace)
## Terrain v2 (default; PW3D_T2=0 turns it off): rolling walkable slopes; cliffs only where the land
## is too steep to walk or in rugged outcrops. cliffy: 0 slope .. 1 cliff.
var t2 := false
## World 3D-first (default; PW3D_W3=0 for the old terraces): one continuous height field
## (no terraces), natural cliffs where the rock is, water from the flood pass
## on that ground. Uses the v2 code paths downstream.
var w3 := false
var cliffy := PackedFloat32Array()
var progress := 0.0                   # 0..0.85 while generating (read by the loading screen)
var type := "classic"
var parts := PackedStringArray(["classic"])   # a combined type's pieces
var base := "classic"                         # the piece that sets the landmass
var rng := RandomNumberGenerator.new()
# Coarse grid (collision, climate, water), SIZE * SIZE.
var levels := PackedFloat32Array()    # raw height in levels
var grads := PackedFloat32Array()
var heights := PackedFloat32Array()   # ground y in metres after carving
var carve := PackedFloat32Array()     # metres removed by lakes and rivers
var water := PackedFloat32Array()     # water surface y, or NO_WATER
var flow := PackedVector2Array()       # river current per cell, m/s-ish (0 elsewhere)
var water_kind := PackedByteArray()   # 0 none, 1 sea, 2 lake, 3 river, 4 lava
var tide := 0.0                       # sea level now (main moves it)
var colors := PackedColorArray()
var ground_id := PackedByteArray()    # painted ground art layer (assets/ground)
var strip_id := PackedByteArray()     # cliff strip row (assets/cliff_strips.png)
## Forest and meadow pockets (old game's): 0 none, see POCKET.
var pocket := PackedByteArray()
var tower := PackedByteArray()   # 1 where a karst tower was raised
enum POCKET { NONE, MUSHROOM, BAMBOO, MAPLE, ORCHARD, MEADOW, FAIRY }
## Old game's other biomes, per cell (0 none): islets offshore, trenches,
## kelp forests, mangrove coasts.
var zone := PackedByteArray()
enum ZONE { NONE, SANDBAR, ROCK_ISLET, VOLCANO_ISLET, ICEBERG, TRENCH, KELP, MANGROVE, SPIRE }
const ZONE_ROUTES := ["", "sandbar1", "islet_peak1", "islet_volcano1", "iceberg1", "trench1", "kelp1", "mangrove1", "iceberg1"]
## Articuno's Frozen Spire (cold islands): a sheer ice pillar out at sea on a
## low ice shelf, floes round it. Too tall to Rock Climb; a cave from the
## shore climbs inside to a mouth on the summit, where the nest is.
var spire := Vector2(-1, -1)
## Which bird's landmark: articuno (Frozen Spire, cold islands), moltres
## (Caldera Nest, volcanic islands) or zapdos (Storm Peak, the rest).
var spire_bird := ""
var spire_reach := 15.0   # no Rock Climb this close to the centre
var spire_nest := Vector2(-1, -1)
var spire_r := 11.0
const SPIRE_TOP := 30.0
const SPIRE_SHELF := 24.0
var _spire_noise: FastNoiseLite
var _floes: Array = []
## Each bird's landmark has its own shape round the summit core:
## zapdos a cluster of needle peaks and sea stacks, articuno tiered glacier
## shelves, moltres a jagged cone with lava gullies. [centre, radius, height].
var spire_peaks: Array = []
var spire_land := Vector2.DOWN   # towards the nearest land: the cave side, kept clear
var spire_lava: Array = []       # moltres: lava flows [source centre, angle, start radius]
var _ridge: FastNoiseLite
## The landmark is its own island: lobes [centre, radius, stretch, angle],
## and big rock masses rising out of it besides the summit core
## [centre, radius, height]. spire_scale: 1 full size, less where the sea
## had no room.
var spire_isle: Array = []
var spire_massifs: Array = []
var spire_scale := 1.0
var spire_pools: Array = []      # moltres: lava pools [centre, radius]
const SPIRE_WIN := 125
const MANGROVE_TYPES := ["jungle", "lakeland", "archipelago", "classic", "isles"]
const POCKETS := {POCKET.FAIRY: 1, POCKET.MEADOW: 3, POCKET.MUSHROOM: 2, POCKET.BAMBOO: 2, POCKET.ORCHARD: 2, POCKET.MAPLE: 2}
const POCKETS_BY_TYPE := {"jungle": {POCKET.BAMBOO: 3, POCKET.MUSHROOM: 3, POCKET.FAIRY: 2},
	"lakeland": {POCKET.MUSHROOM: 3, POCKET.FAIRY: 2}}
var temp := PackedFloat32Array()
var moist := PackedFloat32Array()
# Render grid, FINE samples per metre.
var fine_heights := PackedFloat32Array()
var fine_colors := PackedColorArray()
var fine_water := PackedFloat32Array()  # inland water surface or NO_WATER
var fine_lava := PackedByteArray()      # 1 where that surface is lava
var spawn := Vector2.ZERO
var caves: Array[Vector2i] = []
var cave_dirs: Array[Vector2i] = []      # each mouth faces this way (out of the cliff)
var cave_kinds: Array[int] = []          # Cave.KIND per mouth
var cave_sys: Array[int] = []            # mouths with the same id share one cave
var mouth_orig: Array = []                # per mouth: {fine index: height before the cut}
var cave_tops: Array[float] = []         # cliff height above each mouth
var cave_face: Array[float] = []         # cliff mouths: how far in (m, along -dir) the rock face stands
var cave_ground: Array[bool] = []        # true: a ramp down into flat ground, not a cliff mouth
const RAMP := 2.2                        # how far a ground entrance goes down
const RAMP_LEN := 3.8
var sites := {}                   # landmark name -> centre cell
var site_rect := {}               # landmark name -> Rect2i it covers (cells)
var site_plan := {}               # landmark name -> its build plan (style, size, ...)   # cave mouths: open cell at the foot of a cliff
var lake_count := 0
## Waterfalls: [top centre Vector3, bottom centre Vector3, flow Vector2, half width].
var falls: Array = []
var river_ends: Array = []   # [end cell Vector2, into a lake?] (tests)
var river_count := 0
# Landmass plan (relative to the grid centre, metres).
var centers: Array[Vector2] = []
## Atoll rings: [centre, radius, band width x, mouth angle, mouth half-angle (0 none)].
var atolls := []
var radii: Array[float] = []
var bumps: Array[float] = []
var climate_axis := Vector2.ZERO

func _noise(offset: int, frequency: float, octaves: int) -> FastNoiseLite:
	var n := FastNoiseLite.new()
	n.seed = seed_value + offset * 7919
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = frequency
	n.fractal_type = FastNoiseLite.FRACTAL_FBM
	n.fractal_octaves = octaves
	return n

func generate(new_seed: int, new_type := "") -> void:
	progress = 0.0
	seed_value = new_seed
	rng.seed = new_seed
	t2 = OS.get_environment("PW3D_T2") == "1"   # old terraces by default (v2 untuned for phones); PW3D_T2=1 for v2
	w3 = OS.get_environment("PW3D_W3") != "0"   # the 3D-first world; PW3D_W3=0 for the old terraces
	if w3: t2 = true
	type = new_type if new_type != "" else TYPES[rng.randi() % TYPES.size()]
	parts = type.split("+")
	base = parts[0]
	var n := SIZE * SIZE
	levels.resize(n); grads.resize(n); heights.resize(n); carve.resize(n)
	water.resize(n); temp.resize(n); moist.resize(n); colors.resize(n)
	carve.fill(0.0)
	water.fill(NO_WATER)
	water_kind.resize(n); water_kind.fill(0)
	flow.resize(n); flow.fill(Vector2.ZERO)
	zone.resize(n); zone.fill(0)
	falls.clear()
	river_ends.clear()
	_plan()
	progress = 0.02
	_fields()
	progress = 0.25
	for part in parts:
		match part:
			"fjordland": _fjords()
			"karst": _karst_towers()
			"barrier": _barrier_islands()
	_islets()
	_trenches()
	_spire_plan()
	_mesas()
	_valleys()
	_terrace()
	_spire_shape(false)
	progress = 0.35
	_lakes()
	progress = 0.38
	_lava()
	progress = 0.39
	if w3: _w3_water()
	else: _hydro()
	progress = 0.42
	for k in n:
		# Lake or river water can't stand above the sea where the ground is
		# at sea level (it hovered there as a sheet with falls round it).
		if (water_kind[k] == 2 or water_kind[k] == 3) and heights[k] < 0.05 and water[k] < 0.5:
			if w3: heights[k] = minf(heights[k], -0.2)   # the river runs on into the sea
			water_kind[k] = 0
			water[k] = NO_WATER
		if water_kind[k] == 0 and heights[k] < 0.0:
			water[k] = 0.0
			water_kind[k] = 1
	_edge_t = _noise(21, 1.0 / 11.0, 3)
	_edge_m = _noise(22, 1.0 / 13.0, 3)
	_paint()
	progress = 0.52
	_ground()
	_glaciers()
	_mudflats()
	_salt_pans()
	_mangroves()
	_kelp()
	_pockets()
	progress = 0.60
	_body_colours()
	_dry_shallows()
	_fine()
	_spire_shape(true)
	if OS.get_environment("PW3D_NOSLOPES") == "": _slopes()
	progress = 0.80
	_pick_spawn()
	progress = 0.83
	_caves()
	_sites()
	if not w3: _water_field()   # w3: the water is whole from the start
	progress = 0.85

# --- Landmass plans -------------------------------------------------------

## True if the island is this type or combines it.
## Runs fn(r0, r1) on row bands across worker threads. fn fills and returns
## its own arrays for rows r0..r1; band results are joined in order, slot by
## slot, so the output is the same as one pass.
func _par_rows(fn: Callable) -> Array:
	var bands := 16
	var out := []
	out.resize(bands)
	var lock := Mutex.new()
	var task := WorkerThreadPool.add_group_task(func(b: int):
		var r: Array = fn.call(SIZE * b / bands, SIZE * (b + 1) / bands)
		lock.lock()
		out[b] = r
		lock.unlock(), bands)
	WorkerThreadPool.wait_for_group_task_completion(task)
	var res := []
	for slot in out[0].size():
		var a = out[0][slot]
		for b in range(1, bands): a.append_array(out[b][slot])
		res.append(a)
	return res

func has(t: String) -> bool:
	return t in parts

func is_volcanic() -> bool:
	return has("volcanic") or has("hotspot") or has("arc")

## Name to show: "Archipelago & Atoll".
func type_name() -> String:
	var names := PackedStringArray()
	for part in parts: names.append(part.capitalize())
	return " & ".join(names)

## Sum of a per-type table over the pieces (biases), or the largest (counts).
func _sum(table: Dictionary) -> float:
	var t := 0.0
	for part in parts: t += float(table.get(part, 0.0))
	return t

func _most(table: Dictionary, fallback: float) -> float:
	var t := -INF
	for part in parts: t = maxf(t, float(table.get(part, fallback)))
	return t

func _plan() -> void:
	var s := float(SIZE)
	centers.clear(); radii.clear(); bumps.clear(); atolls.clear()
	var bump := 0.9 if base in ["volcanic", "hotspot", "arc"] else 0.35
	match base:
		"archipelago":
			_scatter(rng.randi_range(6, 9), s * 0.06, s * 0.12, s * 0.36)
		"isles":
			_scatter(rng.randi_range(3, 4), s * 0.10, s * 0.14, s * 0.42)
		"twin":
			var axis := Vector2.from_angle(rng.randf() * TAU)
			_add(axis * s * 0.2, s * 0.19, 0.35)
			_add(-axis * s * 0.2, s * 0.18, 0.35)
			climate_axis = axis
		"hotspot":
			# Youngest island first: biggest, with a tall volcano; older ones
			# worn down behind it along the chain.
			var dir := Vector2.from_angle(rng.randf() * TAU)
			var r := s * 0.16
			var p := -dir * s * 0.28
			for i in 5:
				_add(p, r, 1.0 - i * 0.22)
				p += dir * (r + r * 0.72 + 10.0)
				r *= 0.72
		"arc":
			var start := rng.randf() * TAU
			var count := rng.randi_range(6, 8)
			for i in count:
				var a := start + (float(i) / (count - 1) - 0.5) * 2.2
				_add(Vector2.from_angle(a) * s * 0.30 - Vector2.from_angle(start) * s * 0.12, s * rng.randf_range(0.05, 0.085), 0.9)
		"atoll":
			_atoll_plan(s)
		"caldera":
			_add(Vector2.ZERO, s * 0.34, 0.0)
		"barrier":
			_add(Vector2.ZERO, s * 0.28, bump)
		_:
			_add(Vector2.ZERO, s * 0.36, bump)
	# A volcanic second piece: the biggest island (or two) grows a volcano.
	if is_volcanic() and not base in ["volcanic", "hotspot", "arc"]:
		var order := range(centers.size())
		order.sort_custom(func(a, b): return radii[a] > radii[b])
		for o in order.slice(0, 2 if centers.size() > 3 else 1): bumps[o] = 0.9

## Atolls vary: one big ring or two or three smaller ones, bands narrow to
## wide, some with an open mouth, and a few high islands in or beside them.
func _atoll_plan(s: float) -> void:
	var count := 1 if rng.randf() < 0.5 else (2 if rng.randf() < 0.7 else 3)
	var main_r := s * (0.34 if count == 1 else (0.24 if count == 2 else 0.2))
	var main_c := Vector2.ZERO if count == 1 else Vector2.from_angle(rng.randf() * TAU) * s * 0.1
	_add(main_c, main_r, 0.0)
	var mk := func(c: Vector2, r: float) -> void:
		var mouth := rng.randf_range(0.3, 0.9) if rng.randf() < 0.65 else 0.0
		atolls.append([c, r, rng.randf_range(1.4, 3.6), rng.randf() * TAU, mouth])
	mk.call(main_c, main_r)
	var tries := 0
	while atolls.size() < count and tries < 300:
		tries += 1
		var r := s * rng.randf_range(0.1, 0.16)
		var c := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.0, s * 0.42 - r)
		var ok := true
		for a in atolls:
			if c.distance_to(a[0]) < r + a[1] + 24.0: ok = false
		if ok: mk.call(c, r)
	# High islands: in a lagoon or out by a reef.
	var isl := rng.randi_range(0, 3)
	tries = 0
	while centers.size() < isl + 1 and tries < 300:
		tries += 1
		var a: Array = atolls[rng.randi() % atolls.size()]
		var r := s * rng.randf_range(0.025, 0.05)
		var inside := rng.randf() < 0.6
		var c: Vector2 = a[0] + Vector2.from_angle(rng.randf() * TAU) * (rng.randf_range(0.0, a[1] * 0.8 * 0.8 - 12.0 - r) if inside else a[1] + rng.randf_range(20.0, 45.0) + r)
		if c.length() + r > s * 0.45: continue
		var ok := true
		for i in range(1, centers.size()):
			if c.distance_to(centers[i]) < r + radii[i] + 12.0: ok = false
		for b in atolls:
			# Clear of every ring's band.
			if absf(c.distance_to(b[0]) - b[1] * 0.8) < r + 8.0 * b[2] + 6.0: ok = false
		if ok: _add(c, r, 0.35)

func _add(c: Vector2, r: float, b: float) -> void:
	centers.append(c); radii.append(r); bumps.append(b)

func _scatter(count: int, rmin: float, rmax: float, spread: float) -> void:
	var tries := 0
	while centers.size() < count and tries < 400:
		tries += 1
		var r := rng.randf_range(rmin, rmax)
		var c := Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * (spread - r)
		var ok := true
		for i in centers.size():
			if c.distance_to(centers[i]) < r + radii[i] + 12.0:
				ok = false
				break
		if ok:
			_add(c, r, 0.35 if r > rmin * 1.4 else 0.15)

# --- Height and climate ---------------------------------------------------

func _fields() -> void:
	var r_mean := 0.0
	for r in radii: r_mean += r
	r_mean /= radii.size()
	var r_all := float(SIZE) * 0.36
	var height_noise := _noise(1, 1.0 / (r_all * 0.5), 5)
	var warp_x := _noise(2, 1.0 / (r_mean * 0.9), 2)
	var warp_y := _noise(3, 1.0 / (r_mean * 0.9), 2)
	var moist_noise := _noise(4, 1.0 / (r_all * 0.9), 3)
	var temp_noise := _noise(5, 1.0 / r_all, 2)
	var gap_noise := _noise(7, 1.0 / 14.0, 1)
	var dry_dir := Vector2.from_angle(rng.randf() * TAU)
	var warm_dir := Vector2.from_angle(rng.randf() * TAU)
	var pull := 0.15
	if climate_axis != Vector2.ZERO:
		warm_dir = climate_axis
		dry_dir = -climate_axis
		pull = 0.40
	var amplitude := 0.55 if has("volcanic") else 0.45
	var tb := _sum(TEMP_BIAS)
	var mb := _sum(MOIST_BIAS)
	var half := SIZE * 0.5
	var warp := r_mean * (0.30 if centers.size() == 1 else 0.20)
	var breach := rng.randf() * TAU
	var atoll2 := has("atoll")
	var res := _par_rows(func(r0: int, r1: int) -> Array:
		var lv := PackedFloat32Array()
		var mo := PackedFloat32Array()
		var te := PackedFloat32Array()
		lv.resize((r1 - r0) * SIZE)
		mo.resize((r1 - r0) * SIZE)
		te.resize((r1 - r0) * SIZE)
		for j in range(r0, r1):
			for i in SIZE:
				var x := float(i) - half
				var y := float(j) - half
				var wx := x + warp_x.get_noise_2d(x, y) * warp
				var wy := y + warp_y.get_noise_2d(x, y) * warp
				var e := height_noise.get_noise_2d(wx, wy)
				var lk := (j - r0) * SIZE + i
				var h: float
				if base == "atoll":
					h = -1.0
					for a in atolls: h = maxf(h, _atoll(Vector2(wx, wy) - a[0], a[1], e, gap_noise, a[2], a[3], a[4]))
					# High islands in or beside the lagoons.
					for c in range(1, centers.size()):
						var q := Vector2(wx, wy).distance_to(centers[c]) / radii[c]
						if q < 1.8:
							var core := maxf(0.0, 1.0 - q / 0.5)
							h = maxf(h, 0.55 * (1.0 - q * q) + 0.2 * e + bumps[c] * core * core)
				elif base == "caldera":
					h = _caldera(Vector2(wx, wy), radii[0], e, breach)
				else:
					var q := INF
					var nearest := 0
					for c in centers.size():
						var qc := Vector2(wx, wy).distance_to(centers[c]) / radii[c]
						if qc < q:
							q = qc
							nearest = c
					var shape := 1.0 - q * q
					var core := maxf(0.0, 1.0 - Vector2(x, y).distance_to(centers[nearest]) / (radii[nearest] * 0.45))
					# Small islands: less noise and a lower sea cut, so the sea does
					# not swallow them.
					var small := clampf(1.0 - radii[nearest] / (SIZE * 0.3), 0.0, 1.0)
					h = 0.6 * shape + amplitude * (1.0 - 0.4 * small) * e - 0.15 + 0.12 * small + bumps[nearest] * core * core
					# An atoll second piece: a reef ring of islets round the lot,
					# with a shallow lagoon inside.
					if atoll2:
						var ring := _atoll(Vector2(wx, wy), SIZE * 0.42, e, gap_noise)
						if ring > 0.0: h = maxf(h, ring)
						elif ring > -0.06 and h < 0.0: h = maxf(h, -0.12)
				lv[lk] = h * LEVELS
				mo[lk] = clampf(0.5 + 0.55 * moist_noise.get_noise_2d(x, y) + 0.22 * (x * dry_dir.x + y * dry_dir.y) / r_all + mb, 0.0, 1.0)
				te[lk] = clampf(0.5 + 0.45 * temp_noise.get_noise_2d(x, y) + pull * (x * warm_dir.x + y * warm_dir.y) / r_all + tb, 0.0, 1.0)
		return [lv, mo, te])
	levels = res[0]
	moist = res[1]
	temp = res[2]

## An atoll: a low ring of sandy islets round a shallow lagoon, broken by
## passes.
func _atoll(p: Vector2, r: float, e: float, gap_noise: FastNoiseLite, wide := 1.0, mouth_at := 0.0, mouth := 0.0) -> float:
	var d := p.length()
	var ring := r * 0.8
	var width := (5.0 + 3.0 * e) * wide
	var across := (d - ring) / width
	var land := 0.16 - across * across * 0.16
	# Passes: wide bands break less often.
	if gap_noise.get_noise_2d(p.x, p.y) > 0.35 + 0.08 * (wide - 1.0):
		land -= 0.2
	# An open mouth: a wide gap of wavering edges into the lagoon.
	if mouth > 0.0 and absf(angle_difference(p.angle(), mouth_at)) < mouth * (1.0 + 0.25 * e):
		land = minf(land, -0.08)
	var lagoon := -0.05 if d < ring else -0.05 - (d - ring) / r * 0.6
	return maxf(land, lagoon)

## A caldera: a ring of high, steep crater walls round a flooded crater,
## broken on one side where the sea came in.
func _caldera(p: Vector2, r: float, e: float, breach: float) -> float:
	var d := p.length() / r
	var wall := 1.0 - absf(d - 0.62) / 0.30
	var h := -0.35 + maxf(0.0, wall) * (0.85 + 0.25 * e)
	if d > 0.62:
		h = maxf(h, 0.45 * (1.0 - (d - 0.6) / 0.45) + 0.2 * e)
		h = minf(h, 0.3 - (d - 0.95) * 2.5)
	# The breach: a channel of wavering width (metres), not a straight wedge.
	var gap := absf(angle_difference(p.angle(), breach))
	if gap < 1.2 and d < 1.15:
		var side := p.length() * sin(gap)
		var width := r * (0.06 + 0.05 * e) * (1.0 + 0.5 * sin(d * 9.0 + e * 3.0))
		var cut := smoothstep(width + 10.0, width, side)
		h = lerpf(h, minf(h, -0.2), cut)
	return h

## Fjords: long, narrow sea inlets winding in from the coast, walled by
## the terraces on both sides.
func _fjords() -> void:
	var count := rng.randi_range(6, 9)
	for f in count:
		var a := rng.randf() * TAU
		var p := Vector2(SIZE, SIZE) * 0.5 + Vector2.from_angle(a) * float(SIZE) * 0.45
		var heading := a + PI
		var length := int(rng.randi_range(70, 120) * W)
		var width := rng.randf_range(3.0, 5.0) * W
		for step in length:
			heading += rng.randf_range(-0.12, 0.12)
			p += Vector2.from_angle(heading)
			var w := width * (1.0 - float(step) / length * 0.6)
			_stamp_min(p, w + 2.0, func(d: float) -> float: return -2.0 + 2.2 * smoothstep(w * 0.6, w + 2.0, d))

## Karst: steep limestone towers, many standing in the sea.
func _karst_towers() -> void:
	var before := levels.duplicate()
	tower.resize(SIZE * SIZE)
	tower.fill(0)
	_karst_raise()
	for k in SIZE * SIZE:
		if levels[k] > before[k] + 0.5 * LV: tower[k] = 1

func _karst_raise() -> void:
	var count := int(rng.randi_range(30, 45) * W * W)
	var rough := _noise(15, 1.0 / 9.0, 3)
	for t in count:
		var p := Vector2(SIZE, SIZE) * 0.5 + Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * float(SIZE) * 0.44
		var r := rng.randf_range(3.0, 7.0) * W
		var top := rng.randf_range(2.6, 5.5) * LV
		# Only from land or shallow water (towers out in deep sea looked
		# unnatural).
		var pk := clampi(int(p.y), 0, SIZE - 1) * SIZE + clampi(int(p.x), 0, SIZE - 1)
		if levels[pk] < -0.6: continue
		# A few overlapping lobes with ragged, uneven sides, not one cylinder.
		for lobe in rng.randi_range(1, 3):
			var c := p + Vector2.from_angle(rng.randf() * TAU) * r * rng.randf_range(0.0, 0.7)
			_plateau(c, r * rng.randf_range(0.6, 1.0), top - rng.randf_range(0.0, 1.5) * LV, 2.0, rough, rng.randf_range(1.0, 1.6), rng.randf() * TAU, 0.45)

## Mesas and buttes: flat-topped rock with sheer, ragged sides on dry, warm
## ground (many on desert islands, a few anywhere it is dry).
func _mesas() -> void:
	var want := int(round((6.0 if has("desert") else 1.5) * W * W))
	var rough := _noise(16, 1.0 / 22.0, 3)
	var placed := 0
	for n in 600:
		if placed >= want: break
		var c := Vector2(rng.randi_range(40, SIZE - 41), rng.randi_range(40, SIZE - 41))
		var k := int(c.y) * SIZE + int(c.x)
		if levels[k] < 0.8 or levels[k] > LEVELS * 0.55 or temp[k] < 0.55 or moist[k] > 0.42: continue
		var r := rng.randf_range(6.0, 26.0) * W * (0.5 if rng.randf() < 0.4 else 1.0)
		_plateau(c, r, levels[k] + rng.randf_range(1.5, 4.0) * LV, 2.5, rough, rng.randf_range(1.0, 2.2), rng.randf() * TAU, 0.35)
		placed += 1

## Raises ground to a flat top inside a ragged outline: radius r (stretched
## along `ang`), sides falling over `edge` metres.
func _plateau(c: Vector2, r: float, top: float, edge: float, n: FastNoiseLite, stretch: float, ang: float, ragged: float) -> void:
	var reach := r * stretch * (1.0 + ragged) + edge + 1.0
	for j in range(maxi(0, int(c.y - reach)), mini(SIZE, int(c.y + reach) + 2)):
		for i in range(maxi(0, int(c.x - reach)), mini(SIZE, int(c.x + reach) + 2)):
			var d := (Vector2(i, j) - c).rotated(-ang)
			d.x /= stretch
			var q := d.length() - r * (1.0 + ragged * n.get_noise_2d(i, j))
			if q > edge: continue
			var k := j * SIZE + i
			var v := top if q <= 0.0 else lerpf(top, levels[k], smoothstep(0.0, edge, q))
			levels[k] = maxf(levels[k], v)

## Barrier islands: long low sandy strips offshore, parallel to the coast.
func _barrier_islands() -> void:
	var count := rng.randi_range(3, 5)
	var ring := radii[0] + 22.0 * W
	for b in count:
		var a0 := rng.randf() * TAU
		var arc := rng.randf_range(0.35, 0.6)
		var steps := int(80 * W)
		for step in steps:
			var a := a0 + arc * step / float(steps - 1)
			var p := Vector2(SIZE, SIZE) * 0.5 + Vector2.from_angle(a) * (ring + sin(step * 0.15 / W) * 3.0 * W)
			var w := 3.5 * W * sin(PI * step / float(steps - 1)) + 0.5
			_stamp_max(p, w + 2.0, func(d: float) -> float: return 0.9 * (1.0 - d / (w + 2.0)) - 0.3)

func _stamp_min(p: Vector2, reach: float, f: Callable) -> void:
	for j in range(maxi(0, int(p.y - reach)), mini(SIZE, int(p.y + reach) + 2)):
		for i in range(maxi(0, int(p.x - reach)), mini(SIZE, int(p.x + reach) + 2)):
			var d := Vector2(i, j).distance_to(p)
			if d <= reach:
				var k := j * SIZE + i
				levels[k] = minf(levels[k], f.call(d))

func _stamp_max(p: Vector2, reach: float, f: Callable) -> void:
	for j in range(maxi(0, int(p.y - reach)), mini(SIZE, int(p.y + reach) + 2)):
		for i in range(maxi(0, int(p.x - reach)), mini(SIZE, int(p.x + reach) + 2)):
			var d := Vector2(i, j).distance_to(p)
			if d <= reach:
				var k := j * SIZE + i
				levels[k] = maxf(levels[k], f.call(d))

## Erosion: winding valleys cut into the high ground, deeper the higher it
## is (never down to the shore), so plateaus break into spurs, mesas and
## buttes instead of rising in even rings.
func _valleys() -> void:
	var vn := _noise(18, 1.0 / (110.0 * W), 3)
	var wx := _noise(19, 1.0 / (200.0 * W), 2)
	var wy := _noise(20, 1.0 / (200.0 * W), 2)
	for j in SIZE:
		for i in SIZE:
			var k := j * SIZE + i
			if levels[k] <= 1.0: continue
			var x := i + wx.get_noise_2d(i, j) * 60.0 * W
			var y := j + wy.get_noise_2d(i, j) * 60.0 * W
			var r := pow(1.0 - absf(vn.get_noise_2d(x, y)), 7.0)
			levels[k] -= r * minf(levels[k] - 1.0, LEVELS * 0.5) * 0.6

# --- Terraces -------------------------------------------------------------

var _ramp_noise: FastNoiseLite

## Flat terraces with steep faces CLIFF_W metres wide wherever the level
## changes; where the ramp noise is high the ground slopes instead, so each
## terrace has walkable ways up. Contours follow the smooth noise, so no
## grid stair-steps.
func _terrace() -> void:
	_ramp_noise = _noise(6, 1.0 / 28.0, 2)
	# How many levels each cliff spans: 1 (the old 2 m steps) in the lowlands,
	# up to 4 (8 m faces with wide flats between) in rugged country, in big
	# patches so whole areas read as stepped hills, tall bluffs or plateaus.
	var step_noise := _noise(14, 1.0 / (220.0 * W), 2)
	steps = _par_rows(func(r0: int, r1: int) -> Array:
		var st := PackedByteArray()
		st.resize((r1 - r0) * SIZE)
		for j in range(r0, r1):
			for i in SIZE:
				var k := j * SIZE + i
				var v := step_noise.get_noise_2d(i, j) * 0.9 + clampf(levels[k] / LEVELS, 0.0, 1.0) * 0.9 - 0.15
				st[k - r0 * SIZE] = 1 if v < 0.1 or levels[k] < 1.5 else (2 if v < 0.35 else (3 if v < 0.6 else 4))
		return [st])[0]
	for j in SIZE:
		for i in SIZE:
			var k := j * SIZE + i
			var gx := levels[k + 1] - levels[k - 1] if i > 0 and i < SIZE - 1 else 0.0
			var gy := levels[k + SIZE] - levels[k - SIZE] if j > 0 and j < SIZE - 1 else 0.0
			grads[k] = maxf(0.002, Vector2(gx, gy).length() * 0.5)
	# Smooth the slope (5 m box): it sets each cliff's width, and per-metre
	# noise in it moved the foot back and forth, a sawtooth along diagonal
	# cliffs.
	for pass_i in 2:
		var src := grads.duplicate()
		var stride := 1 if pass_i == 0 else SIZE
		for j in range(2, SIZE - 2):
			for i in range(2, SIZE - 2):
				var k := j * SIZE + i
				grads[k] = (src[k - 2 * stride] + src[k - stride] + src[k] + src[k + stride] + src[k + 2 * stride]) * 0.2
	cliffy.resize(SIZE * SIZE)
	cliffy.fill(1.0)
	if t2:
		# Cliffs where it's too steep to walk, plus rugged outcrops on hill
		# sides; everything else is open slope.
		var cn := _noise(23, 1.0 / (130.0 * W), 3)
		for k in SIZE * SIZE:
			var g := grads[k]
			var lv := levels[k]
			var i := k % SIZE
			var j := k / SIZE
			var rug := smoothstep(0.3, 0.55, cn.get_noise_2d(i, j) + clampf(lv / LEVELS, 0.0, 1.0) * 0.3)
			var c := maxf(smoothstep(0.22, 0.34, g), rug * smoothstep(0.06, 0.12, g))
			if lv < 0.6 and g < 0.3: c = 0.0
			cliffy[k] = c
		# Spread a little (3 m) so outcrops have clean edges, not speckle.
		for pass_i in 2:
			var src := cliffy.duplicate()
			var stride := 1 if pass_i == 0 else SIZE
			for j in range(1, SIZE - 1):
				for i in range(1, SIZE - 1):
					var k := j * SIZE + i
					cliffy[k] = (src[k - stride] + src[k] + src[k + stride]) / 3.0
	# Flats are never quite level: a slow rise and fall of up to ~0.6 m.
	var roll_noise := _noise(17, 1.0 / 45.0, 2)
	if w3:
		_w3_heights(roll_noise)
		return
	var rh := _par_rows(func(r0: int, r1: int) -> Array:
		var ro := PackedFloat32Array()
		var he := PackedFloat32Array()
		ro.resize((r1 - r0) * SIZE)
		he.resize((r1 - r0) * SIZE)
		for j in range(r0, r1):
			for i in SIZE:
				var k := j * SIZE + i
				var r := roll_noise.get_noise_2d(i, j) * 0.9 * smoothstep(0.3, 1.2, levels[k])
				ro[k - r0 * SIZE] = r
				he[k - r0 * SIZE] = _shape(levels[k], grads[k], _ramp_noise.get_noise_2d(i, j), steps[k], cliffy[k]) + ro[k - r0 * SIZE]   # stored (32-bit) roll, as before
		return [ro, he])
	roll = rh[0]
	heights = rh[1]

## W3: the ground as one continuous surface. Height rises smoothly with the
## landmass field; high ground gets ridges; in rugged country (patches) the
## rock breaks into cliffs and ledges: a soft step curve whose step height,
## sharpness and position wander, so cliffs meander, fade out and break into
## outcrops instead of ringing every hill. Everything stays connected: no
## terraces, no level grid.
func _w3_heights(roll_noise: FastNoiseLite) -> void:
	var ridge_n := _noise(31, 1.0 / (70.0 * W), 4)
	var rug_n := _noise(23, 1.0 / (130.0 * W), 3)
	var step_n := _noise(32, 1.0 / (90.0 * W), 2)
	var warp_n := _noise(33, 1.0 / (35.0 * W), 2)
	var sharp_n := _noise(34, 1.0 / (60.0 * W), 2)
	var rh := _par_rows(func(r0: int, r1: int) -> Array:
		var ro := PackedFloat32Array()
		var he := PackedFloat32Array()
		var cl := PackedFloat32Array()
		ro.resize((r1 - r0) * SIZE)
		he.resize((r1 - r0) * SIZE)
		cl.resize((r1 - r0) * SIZE)
		for j in range(r0, r1):
			for i in SIZE:
				var k := j * SIZE + i
				var lk := k - r0 * SIZE
				var h := levels[k]
				var r := roll_noise.get_noise_2d(i, j) * 0.9 * smoothstep(0.3, 1.2, h)
				ro[lk] = r
				if h <= 0.0:
					he[lk] = h * 3.0
					continue
				var hn := clampf(h / LEVELS, 0.0, 1.0)
				var y := SHORE_Y * smoothstep(0.0, 0.25, h) + h * LEVEL_H * 0.95
				# Ridges and spurs on the high ground.
				var rg := 1.0 - absf(ridge_n.get_noise_2d(i, j))
				y += rg * rg * rg * 9.0 * smoothstep(0.35, 0.9, hn)
				# Rock: soft steps where the country is rugged.
				var rug := smoothstep(0.25, 0.55, rug_n.get_noise_2d(i, j) + hn * 0.35) * smoothstep(0.3, 1.5, h)
				if rug > 0.0:
					var st := lerpf(4.0, 10.0, step_n.get_noise_2d(i, j) * 0.5 + 0.5)
					var off := warp_n.get_noise_2d(i, j) * st * 0.35
					var yw := (y + off) / st
					var f := floorf(yw)
					var x := yw - f
					var sk := lerpf(3.0, 10.0, sharp_n.get_noise_2d(i, j) * 0.5 + 0.5)
					var sig := 0.5 + 0.5 * tanh(sk * (x - 0.5)) / tanh(sk * 0.5)
					y = lerpf(y, (f + sig) * st - off, rug)
					cl[lk] = rug * smoothstep(5.0, 8.0, sk)
				he[lk] = y + r
		return [ro, he, cl])
	roll = rh[0]
	heights = rh[1]
	cliffy = rh[2]
	steps.fill(1)

func _shape(h: float, grad: float, ramp_n: float, st: int = 1, cl := 1.0) -> float:
	if h <= 0.0:
		return h * 3.0
	if t2 and cl < 0.999:
		# Open slope: soft benches (flatter shelves, steeper between) so hills
		# have shape, never steep enough to need climbing.
		var fr := fposmod(h, 1.0)
		var soft := h - fr + lerpf(fr, smoothstep(0.0, 1.0, fr), 0.5)
		var smooth_y := SHORE_Y * smoothstep(0.0, 0.25, h) + (soft - 0.5 * smoothstep(0.0, 1.0, h)) * LEVEL_H
		if cl <= 0.001: return smooth_y
		var cliff_y := _shape_cliff(h, grad, ramp_n, st)
		return lerpf(smooth_y, cliff_y, smoothstep(0.25, 0.75, cl))
	return _shape_cliff(h, grad, ramp_n, st)

func _shape_cliff(h: float, grad: float, ramp_n: float, st: int) -> float:
	var sf := float(st)
	var hs := h / sf
	var w := clampf(grad / sf * CLIFF_W, 0.01, 1.0)
	w = lerpf(w, 1.0, smoothstep(0.48, 0.62, ramp_n))
	var f := floorf(hs)
	var x := hs - f
	# The lower third of each drop is a scree apron spreading out from the
	# cliff's foot (concave), the rest the sheer face.
	var w2 := minf(1.0, w * 4.0 + 0.08)
	var scree := pow(smoothstep(1.0 - w2, 1.0 - w * 0.6, x), 1.8)
	var t := (f + 0.35 * scree + 0.65 * smoothstep(1.0 - w, 1.0, x)) * sf
	return SHORE_Y * smoothstep(0.0, 0.25, h) + t * LEVEL_H

func _lower(k: int, y: float) -> void:
	if y < heights[k]:
		carve[k] += heights[k] - y
		heights[k] = y

# --- Lakes ----------------------------------------------------------------

## Lakes sit in a terrace: the water is a little below the rim, the bed
## deepens towards the middle.
func _lakes() -> void:
	var want: int = int(round(_most(LAKES, 0) * W))
	var lake_noise := _noise(8, 1.0 / (9.0 * FEAT), 2)
	var seeds: Array[Vector2i] = []
	var tries := 0
	while seeds.size() < want and tries < 600:
		tries += 1
		var c := Vector2i(rng.randi_range(24, SIZE - 25), rng.randi_range(24, SIZE - 25))
		var k := c.y * SIZE + c.x
		var lv := levels[k]
		if lv < 0.6 or lv > LEVELS * 0.8 or water_kind[k] != 0 or zone[k] == ZONE.SPIRE:
			continue
		var far := true
		for s in seeds:
			if Vector2(s).distance_to(Vector2(c)) < (45.0 + 40.0 * FEAT) * W * 0.5: far = false
		if not far: continue
		# The whole basin must stay on this terrace and away from the sea.
		var r := rng.randf_range(6.0, 12.0) * FEAT * (1.3 if has("lakeland") else 1.0)
		var f := floorf(lv)
		var ok := true
		for a in 16:
			var p := Vector2(c) + Vector2.from_angle(a * TAU / 16.0) * (r + 3.0)
			var pk := int(p.y) * SIZE + int(p.x)
			if levels[pk] < 0.3 or (floorf(levels[pk]) < f and not w3):
				ok = false
				break
		if not ok: continue
		seeds.append(c)
		var cells := []
		var rim := INF
		var reach := int(r * 1.5) + 2
		for j in range(c.y - reach, c.y + reach + 1):
			for i in range(c.x - reach, c.x + reach + 1):
				var d := Vector2(i, j).distance_to(Vector2(c))
				var wob := r * (1.0 + 0.4 * lake_noise.get_noise_2d(i, j))
				var m := 1.0 - d / wob
				var ck := j * SIZE + i
				if m > 0.0 and floorf(levels[ck]) >= f:
					cells.append([ck, m])
				elif m > -0.25:
					# Lower ground inside the radius counts too, so the water
					# never hangs over a terrace edge.
					rim = minf(rim, heights[ck])
		var surface := minf(rim, heights[k]) - 0.3
		if w3:
			# A soft-sided hollow: banks slope up from the water (a cut to
			# the level's edge left sheer walls round it). The flood pass
			# finds the real level.
			surface = heights[k] - 0.5
			var rw := mini(int(r * 1.4) + 16, mini(mini(c.x, c.y), mini(SIZE - 1 - c.x, SIZE - 1 - c.y)))
			for j in range(c.y - rw, c.y + rw + 1):
				for i in range(c.x - rw, c.x + rw + 1):
					var d := Vector2(i, j).distance_to(Vector2(c))
					var wob := r * (1.0 + 0.4 * lake_noise.get_noise_2d(i, j))
					var out := d - wob   # metres past the shore
					var ck := j * SIZE + i
					if heights[ck] < 0.0: continue
					if out < 0.0: _lower(ck, surface - 0.25 - 2.2 * pow(-out / wob, 0.6))
					else: _lower(ck, surface + 0.3 + out * 0.45)
			continue
		for cell in cells:
			var ck: int = cell[0]
			var m: float = cell[1]
			_lower(ck, surface - 0.25 - 2.2 * pow(m, 0.6))
			water[ck] = surface
			water_kind[ck] = 2
	lake_count = seeds.size()

# --- Lava -----------------------------------------------------------------

## Volcanoes hold a pool of lava in the summit, a little below the rim.
func _lava() -> void:
	if not is_volcanic(): return
	var wob := _noise(13, 1.0 / 6.0, 2)
	var half := SIZE * 0.5
	for c in centers.size():
		if bumps[c] < 0.7: continue
		var centre := centers[c] + Vector2(half, half)
		var peak := Vector2i(centre)
		var reach := int(radii[c] * 0.35)
		for j in range(peak.y - reach, peak.y + reach + 1):
			for i in range(peak.x - reach, peak.x + reach + 1):
				if i < 0 or j < 0 or i >= SIZE or j >= SIZE: continue
				if heights[j * SIZE + i] > heights[peak.y * SIZE + peak.x]: peak = Vector2i(i, j)
		var top := heights[peak.y * SIZE + peak.x]
		if top < LEVEL_H * 2.0: continue
		var r := clampf(radii[c] * 0.12, 4.0 * W, 9.0 * W)
		# The lava sits below the lowest point of the rim round the pool, so
		# it lies in a crater instead of standing above the slope.
		var rim := top
		for a in 48:
			var q := Vector2(peak) + Vector2.from_angle(TAU * a / 48.0) * (r * 1.4 + 1.0)
			rim = minf(rim, heights[clampi(int(q.y), 0, SIZE - 1) * SIZE + clampi(int(q.x), 0, SIZE - 1)])
		var surface := rim - 0.5
		for j in range(peak.y - int(r * 1.5), peak.y + int(r * 1.5) + 1):
			for i in range(peak.x - int(r * 1.5), peak.x + int(r * 1.5) + 1):
				if i < 0 or j < 0 or i >= SIZE or j >= SIZE: continue
				var m := 1.0 - Vector2(i, j).distance_to(Vector2(peak)) / (r * (1.0 + 0.35 * wob.get_noise_2d(i, j)))
				if m <= 0.0: continue
				var k := j * SIZE + i
				# Only on the summit itself: past its rim the slope drops
				# away and the lava hung down the cliffs like a curtain.
				if heights[k] < surface + 0.1: continue
				_lower(k, surface - 0.3 - 0.8 * m)
				water[k] = surface
				water_kind[k] = 4
		# The crater's inner wall: a sloped bowl round the pool, so no rock
		# needles stand between the lava and the rim.
		for j in range(peak.y - int(r * 2.2), peak.y + int(r * 2.2) + 1):
			for i in range(peak.x - int(r * 2.2), peak.x + int(r * 2.2) + 1):
				if i < 0 or j < 0 or i >= SIZE or j >= SIZE: continue
				var k := j * SIZE + i
				if water_kind[k] == 4: continue
				var dd := Vector2(i, j).distance_to(Vector2(peak)) - r * (1.0 + 0.35 * wob.get_noise_2d(i, j))
				if dd > r * 1.1: continue
				_lower(k, surface + 0.4 + maxf(dd, 0.0) * 1.3)

# --- Rivers ---------------------------------------------------------------

func _sample(arr: PackedFloat32Array, p: Vector2) -> float:
	var i := clampi(int(p.x), 0, SIZE - 2)
	var j := clampi(int(p.y), 0, SIZE - 2)
	var tx := clampf(p.x - i, 0.0, 1.0)
	var ty := clampf(p.y - j, 0.0, 1.0)
	var k := j * SIZE + i
	return lerpf(lerpf(arr[k], arr[k + 1], tx), lerpf(arr[k + SIZE], arr[k + SIZE + 1], tx), ty)

# --- Water from rain ---------------------------------

## Water found by letting rain run over the land: every cell drains to a
## neighbour on the way down to the sea (priority flood), hollows fill to
## where they spill and become lakes, and rivers follow the drainage from
## high ground to a lake or the sea. A lake with a river in leaves by a river
## from its spill point. Each lake and river is one body with one colour.
const water2 := true   # rivers as strips, lakes by body (see _hydro)
var body_id := PackedInt32Array()      # water body per coarse cell, -1 none
var body_swamp: Array[bool] = []       # per body: dark swamp water
## Per river: {pts: PackedVector2Array every 0.5 m, s: water level per point,
## w: half width per point, body: body id}.
var river_runs: Array = []

func _hydro() -> void:
	var n := SIZE * SIZE
	for k in n:
		if water_kind[k] == 2 or water_kind[k] == 3:
			water_kind[k] = 0
			water[k] = NO_WATER
	body_id.resize(n)
	body_id.fill(-1)
	body_swamp.clear()
	river_runs.clear()
	lake_count = 0
	river_count = 0
	# 1. Drainage. Flood up from the sea, the map edge and lava (water that
	# reaches lava is gone): each cell's fill is the lowest level water there
	# could stand at, and recv the neighbour it drains to.
	var fill := PackedFloat32Array()
	fill.resize(n)
	fill.fill(INF)
	var recv := PackedInt32Array()
	recv.resize(n)
	recv.fill(-1)
	var order := PackedInt32Array()
	const STEP := 0.02
	var lo := 1e9
	var hi := -1e9
	for k in n:
		lo = minf(lo, heights[k])
		hi = maxf(hi, heights[k])
	lo = minf(lo, 0.0)
	var nb := int((hi - lo) / STEP) + 2
	var buckets: Array[PackedInt32Array] = []
	buckets.resize(nb)
	for b in nb: buckets[b] = PackedInt32Array()
	for k in n:
		var i := k % SIZE
		var j := k / SIZE
		if heights[k] < 0.0 or water_kind[k] == 4 or i == 0 or j == 0 or i == SIZE - 1 or j == SIZE - 1:
			fill[k] = maxf(heights[k], 0.0)
			buckets[int((fill[k] - lo) / STEP)].append(k)
	var offs := [1, -1, SIZE, -SIZE]
	for b in nb:
		var q: PackedInt32Array = buckets[b]
		var idx := 0
		while idx < q.size():
			var k: int = q[idx]
			idx += 1
			order.append(k)
			var f := fill[k]
			var i := k % SIZE
			for o in offs:
				var m: int = k + o
				if m < 0 or m >= n: continue
				if (o == 1 and i == SIZE - 1) or (o == -1 and i == 0): continue
				if fill[m] != INF: continue
				var fm := maxf(heights[m], f)
				fill[m] = fm
				recv[m] = k
				var bm := maxi(int((fm - lo) / STEP), b)
				if bm == b: q.append(m)
				else: buckets[bm].append(m)
		buckets[b] = PackedInt32Array()
	# 2. Lakes: hollows that hold water to their spill level. Hollows next to
	# lava (a crater) drain into it instead.
	var seen := PackedByteArray()
	seen.resize(n)
	var lake_level := {}
	for k0 in n:
		if seen[k0] == 1 or fill[k0] - heights[k0] < 0.05 or heights[k0] < 0.0 or water_kind[k0] == 4:
			continue
		if zone[k0] == ZONE.SPIRE: continue   # the landmark keeps its own shape (a crater is no lake)
		var comp := PackedInt32Array([k0])
		seen[k0] = 1
		var ci := 0
		var deep := 0.0
		var lava := false
		while ci < comp.size():
			var k: int = comp[ci]
			ci += 1
			deep = maxf(deep, fill[k] - heights[k])
			var i := k % SIZE
			for o in offs:
				var m: int = k + o
				if m < 0 or m >= n or seen[m] == 1: continue
				if (o == 1 and i == SIZE - 1) or (o == -1 and i == 0): continue
				if water_kind[m] == 4: lava = true
				if fill[m] - heights[m] < 0.05 or heights[m] < 0.0 or water_kind[m] == 4: continue
				# One lake is one level: hollows filling to another level
				# beside it are their own (joined, the lake stood above its
				# spill point and hung over the land and river below).
				if absf(fill[m] - fill[k0]) > 0.01: continue
				seen[m] = 1
				comp.append(m)
		if lava: continue
		# v2: only real basins hold water (rolling ground left shallow hollows
		# everywhere that filled into swampy pools); the rest fill in.
		if comp.size() < 40 or deep < (2.5 if t2 else 0.9) or (t2 and comp.size() > 2500):
			if deep < 0.4: continue
			for k in comp:
				carve[k] -= fill[k] - heights[k]
				heights[k] = fill[k]
			continue
		var w := fill[k0] - 0.2
		var id := body_swamp.size()
		body_swamp.append(false)
		lake_level[id] = w
		lake_count += 1
		for k in comp:
			if w > heights[k] + 0.02:
				water[k] = w
				water_kind[k] = 2
				body_id[k] = id
	# 3. Rivers down the drainage from high ground; a lake fed by one leaves
	# by its spill point.
	var want: int = int(round(_most(RIVERS, 1) * W))
	var heads: Array[int] = []
	var tries := 0
	while heads.size() < want and tries < 400:
		tries += 1
		var c := Vector2i(rng.randi_range(20, SIZE - 21), rng.randi_range(20, SIZE - 21))
		var k := c.y * SIZE + c.x
		if levels[k] < LEVELS * (0.45 if tries < 200 else 0.2) or water_kind[k] != 0 or zone[k] == ZONE.SPIRE: continue
		var far := true
		for h in heads:
			if Vector2(h % SIZE, h / SIZE).distance_to(Vector2(c)) < 50.0 * FEAT: far = false
		if not far: continue
		if _river_from(k, recv, lake_level, 30): heads.append(k)
	# River cells at a lake's own level beside it are the lake (the river
	# runs out into it there; they showed as a hole at a fall's foot).
	for pass_n in 4:
		for k in range(SIZE + 1, n - SIZE - 1):
			if water_kind[k] != 3: continue
			for o in offs:
				var m: int = k + o
				if water_kind[m] == 2 and absf(water[k] - water[m]) <= 0.15:
					water_kind[k] = 2
					water[k] = water[m]
					body_id[k] = body_id[m]
					flow[k] = Vector2.ZERO
					break
	# A lake beside a lower river (another river's channel cut its shore):
	# the shore comes back as a rim, so the lake doesn't hang over it.
	# Also wherever any neighbour (diagonals too) is lower land, sea or a
	# lower river: repeated until no lake edge hangs.
	var offs8 := [1, -1, SIZE, -SIZE, SIZE + 1, SIZE - 1, -SIZE + 1, -SIZE - 1]
	for rim_pass in 6:
		var rim := []
		for k in range(SIZE + 1, n - SIZE - 1):
			if water_kind[k] != 2: continue
			for o in offs8:
				var m: int = k + o
				if water_kind[m] == 2: continue
				var top: float = heights[m] if water_kind[m] == 0 else water[m]
				if top < water[k] - 0.1:
					rim.append(k)
					break
		if rim.is_empty(): break
		for k in rim:
			water_kind[k] = 0
			heights[k] = maxf(heights[k], water[k] + 0.15)
			water[k] = NO_WATER
			body_id[k] = -1

## One river from cell k down the drainage. Ends in the sea, a lake (then the
## lake's outflow follows), lava, or where it meets another river.
## W3 water: one priority flood over the ground. The filled surface is the
## water level everywhere: a lake sits at its spill height (less a little),
## a river follows the flow tree down, its level never rising and ending at
## the level of whatever it runs into (lake, river, sea). Big catchments
## become rivers, wider downstream. One pass, so every join matches.
func _w3_water() -> void:
	var n := SIZE * SIZE
	const D := 0.35   # water below the ground it runs over
	for k in n:
		if water_kind[k] == 2 or water_kind[k] == 3:
			water_kind[k] = 0
			water[k] = NO_WATER
	body_id.resize(n)
	body_id.fill(-1)
	flow.resize(n)
	flow.fill(Vector2.ZERO)
	body_swamp.clear()
	river_runs.clear()
	river_ends.clear()
	falls.clear()
	lake_count = 0
	river_count = 0
	var fill := PackedFloat32Array()
	fill.resize(n)
	fill.fill(INF)
	var recv := PackedInt32Array()
	recv.resize(n)
	recv.fill(-1)
	var order := PackedInt32Array()
	const STEP := 0.02
	var lo := 0.0
	var hi := -1e9
	for k in n:
		lo = minf(lo, heights[k])
		hi = maxf(hi, heights[k])
	var nb := int((hi - lo) / STEP) + 2
	var buckets: Array[PackedInt32Array] = []
	buckets.resize(nb)
	for b in nb: buckets[b] = PackedInt32Array()
	for k in n:
		var i := k % SIZE
		var j := k / SIZE
		if heights[k] < 0.0 or water_kind[k] == 4 or i == 0 or j == 0 or i == SIZE - 1 or j == SIZE - 1:
			fill[k] = maxf(heights[k], 0.0)
			buckets[int((fill[k] - lo) / STEP)].append(k)
	var offs := [1, -1, SIZE, -SIZE]
	for b in nb:
		var q: PackedInt32Array = buckets[b]
		var idx := 0
		while idx < q.size():
			var k: int = q[idx]
			idx += 1
			order.append(k)
			var f := fill[k]
			var i := k % SIZE
			for o: int in offs:
				var m: int = k + o
				if m < 0 or m >= n: continue
				if (o == 1 and i == SIZE - 1) or (o == -1 and i == 0): continue
				if fill[m] != INF: continue
				var fm := maxf(heights[m], f)
				fill[m] = fm
				recv[m] = k
				var bm := maxi(int((fm - lo) / STEP), b)
				if bm == b: q.append(m)
				else: buckets[bm].append(m)
		buckets[b] = PackedInt32Array()
	# Lakes: big deep hollows hold water; small ones fill in (no puddles).
	var seen := PackedByteArray()
	seen.resize(n)
	var lake_lv := PackedFloat32Array()   # per cell, NO_WATER if none
	lake_lv.resize(n)
	lake_lv.fill(NO_WATER)
	for k0 in n:
		if seen[k0] == 1 or fill[k0] - heights[k0] < 0.05 or heights[k0] < 0.0 or water_kind[k0] == 4: continue
		var comp := PackedInt32Array([k0])
		seen[k0] = 1
		var ci := 0
		var deep := 0.0
		var spire_in := false
		while ci < comp.size():
			var k: int = comp[ci]
			ci += 1
			deep = maxf(deep, fill[k] - heights[k])
			if zone[k] == ZONE.SPIRE: spire_in = true
			var i := k % SIZE
			for o: int in offs:
				var m: int = k + o
				if m < 0 or m >= n or seen[m] == 1: continue
				if (o == 1 and i == SIZE - 1) or (o == -1 and i == 0): continue
				if fill[m] - heights[m] < 0.05 or heights[m] < 0.0 or water_kind[m] == 4: continue
				if absf(fill[m] - fill[k0]) > 0.01: continue
				seen[m] = 1
				comp.append(m)
		if spire_in: continue   # the landmark keeps its own shape
		if comp.size() < 60 or deep < 1.0:
			for k in comp:
				carve[k] -= fill[k] - heights[k]
				heights[k] = fill[k]
			continue
		var lv := fill[k0] - D
		var id := body_swamp.size()
		body_swamp.append(false)
		lake_count += 1
		for k in comp:
			lake_lv[k] = lv
			if lv > heights[k] + 0.02:
				water[k] = lv
				water_kind[k] = 2
				body_id[k] = id
	# Lake beds shelve down away from the shore (a hollow 1 m deep read as
	# a pale puddle): distance in from the shore, up to 2.5 m deeper.
	var dist := PackedInt32Array()
	dist.resize(n)
	var front := PackedInt32Array()
	for k in n:
		if water_kind[k] != 2: continue
		var i := k % SIZE
		if i == 0 or i == SIZE - 1 or k < SIZE or k >= n - SIZE: continue
		for o: int in offs:
			if water_kind[k + o] != 2:
				dist[k] = 1
				front.append(k)
				break
	var fi_ := 0
	while fi_ < front.size():
		var k := front[fi_]
		fi_ += 1
		if dist[k] >= 8: continue
		for o: int in offs:
			var m := k + o
			if m < 0 or m >= n or water_kind[m] != 2 or dist[m] != 0: continue
			dist[m] = dist[k] + 1
			front.append(m)
	for k in n:
		if water_kind[k] == 2:
			var dd := float(dist[k]) if dist[k] > 0 else 8.0
			_lower(k, minf(heights[k], water[k] - 0.3 - 2.5 * smoothstep(1.0, 8.0, dd)))
	# Flow: each cell's catchment, summed down the flood tree.
	var acc := PackedFloat32Array()
	acc.resize(n)
	for k in n: acc[k] = 1.0 if heights[k] >= 0.0 else 0.0
	for a in range(order.size() - 1, -1, -1):
		var k := order[a]
		if recv[k] >= 0: acc[recv[k]] += acc[k]
	var is_out := func(k: int) -> bool:
		return k < 0 or heights[k] < 0.0 or water_kind[k] == 4 or water_kind[k] == 2
	# Threshold: the largest catchment that still gives this island its rivers.
	var want := maxi(1, int(round(_most(RIVERS, 1) * W)))
	var A := 1800.0
	for t: float in [24000.0, 16000.0, 11000.0, 8000.0, 6000.0, 4500.0, 3200.0, 2400.0, 1800.0]:
		var mouths := 0
		for k in n:
			if acc[k] >= t and not is_out.call(k) and is_out.call(recv[k]): mouths += 1
		A = t
		if mouths >= want: break
	# Then reach further up: rivers start in the hills (and fall off the
	# rock steps there), not halfway down.
	A *= 0.4
	# River levels, downstream first (flood order): never above the ground
	# less D, never below the water it runs into.
	var lev := PackedFloat32Array()
	lev.resize(n)
	lev.fill(NO_WATER)
	for k in order:
		if acc[k] < A or is_out.call(k) or zone[k] == ZONE.SPIRE: continue
		var r := recv[k]
		var down := 0.0
		if r >= 0:
			if water_kind[r] == 2: down = water[r]
			elif lev[r] > NO_WATER + 1.0: down = lev[r]
			elif heights[r] < 0.0: down = 0.0
			elif water_kind[r] == 4: down = heights[r]
			else: down = fill[r] - D
		lev[k] = maxf(fill[k] - D, down)
	# Runs: from each head (no river flows into it) down to the water it
	# joins; the joining point is kept so the run ends inside that water.
	var ups := PackedInt32Array()
	ups.resize(n)
	for k in n:
		if lev[k] > NO_WATER + 1.0 and recv[k] >= 0 and lev[recv[k]] > NO_WATER + 1.0: ups[recv[k]] += 1
	var taken := PackedByteArray()
	taken.resize(n)
	var heads: Array = []
	for k in n:
		if lev[k] > NO_WATER + 1.0 and ups[k] == 0: heads.append(k)
	heads.sort_custom(func(a, b): return acc[a] > acc[b])
	var stamp := {}   # cell -> [d / w, level, flow dir, run id]
	for h0 in heads:
		var cells := PackedInt32Array()
		var k: int = h0
		while k >= 0 and lev[k] > NO_WATER + 1.0 and taken[k] == 0:
			cells.append(k)
			taken[k] = 1
			k = recv[k]
		var into_lake := k >= 0 and water_kind[k] == 2
		if k >= 0: cells.append(k)   # the water it joins
		if cells.size() < 6: continue
		var m := cells.size()
		var raw := PackedVector2Array()
		var sv := PackedFloat32Array()
		var wv := PackedFloat32Array()
		for c in cells:
			raw.append(Vector2(c % SIZE + 0.5, c / SIZE + 0.5))
			var l := lev[c]
			if l <= NO_WATER + 1.0: l = water[c] if water_kind[c] == 2 else maxf(water[c], 0.0)
			sv.append(l)
			wv.append(clampf(0.9 + 1.3 * sqrt(acc[c] / A), 1.0, 3.6))
		# Smooth the line (the flood tree walks in 1 m stair steps); ends stay.
		var pts := raw.duplicate()
		for pass_n in 3:
			var nx := pts.duplicate()
			for a in range(1, m - 1): nx[a] = (pts[a - 1] + pts[a] * 2.0 + pts[a + 1]) * 0.25
			pts = nx
		for a in range(m - 2, -1, -1): sv[a] = maxf(sv[a], sv[a + 1])   # never uphill
		var id := body_swamp.size()
		body_swamp.append(false)
		var run_id := river_runs.size()
		for a in m - 1:
			var w := wv[a]
			var p := pts[a]
			var fd := (pts[mini(a + 1, m - 1)] - pts[maxi(a - 1, 0)]).normalized()
			var rr := int(ceil(w + 1.6))
			for dj in range(-rr, rr + 1):
				for di in range(-rr, rr + 1):
					var ci := int(p.x) + di
					var cj := int(p.y) + dj
					if ci < 1 or cj < 1 or ci >= SIZE - 1 or cj >= SIZE - 1: continue
					var ck := cj * SIZE + ci
					var e := Vector2(ci + 0.5, cj + 0.5).distance_to(p) / w
					if e > 1.0 + 1.6 / w: continue
					var old = stamp.get(ck)
					# A bigger river (cut first) keeps its own water: a branch
					# ends in it, it doesn't take over the join.
					if old != null and old[0] <= 1.0 and old[3] != id: continue
					if old == null or e < old[0]: stamp[ck] = [e, sv[a], fd, id]
		river_runs.append({"pts": pts, "s": sv, "w": wv, "body": id, "falls": [], "spring": true})
		river_ends.append([pts[m - 1], into_lake])
		river_count += 1
		# Falls (mist, climbing): each steep stretch, 0.3 m or more in all.
		var q0 := 1
		while q0 < m:
			if sv[q0 - 1] - sv[q0] < 0.06:
				q0 += 1
				continue
			var a0 := q0 - 1
			while q0 < m and sv[q0 - 1] - sv[q0] >= 0.06: q0 += 1
			var b0 := q0 - 1
			if sv[a0] - sv[b0] < 0.3: continue
			falls.append([Vector3(pts[a0].x, sv[a0], pts[a0].y), Vector3(pts[b0].x, sv[b0], pts[b0].y), (pts[b0] - pts[a0]).normalized(), wv[a0]])
	# A branch's end carried on down until it's inside the other river's
	# water (that river's line is smoothed, so the join cell can fall short).
	for r in river_runs:
		var pts: PackedVector2Array = r.pts
		var sv: PackedFloat32Array = r.s
		var wv: PackedFloat32Array = r.w
		var e := pts[pts.size() - 1]
		var k := int(e.y) * SIZE + int(e.x)
		for step_n in 16:
			var st = stamp.get(k)
			if is_out.call(k) or (st != null and st[0] <= 1.0 and st[3] != r.body): break
			k = recv[k]
			if k < 0: break
			var l := sv[sv.size() - 1]
			if lev[k] > NO_WATER + 1.0: l = minf(l, lev[k])
			pts.append(Vector2(k % SIZE + 0.5, k / SIZE + 0.5))
			sv.append(l)
			wv.append(wv[wv.size() - 1])
		r.pts = pts
		r.s = sv
		r.w = wv
	for a in river_ends.size(): river_ends[a][0] = river_runs[a].pts[river_runs[a].pts.size() - 1]
	# Cut the channels: bed under the water, banks eased to just above it.
	for ck: int in stamp:
		if water_kind[ck] == 1 or water_kind[ck] == 2 or water_kind[ck] == 4 or zone[ck] == ZONE.SPIRE: continue
		var st: Array = stamp[ck]
		var e: float = st[0]
		var l: float = st[1]
		if e <= 1.0:
			var bed := l - 0.25 - 0.6 * (1.0 - e * e)
			_lower(ck, bed)
			if heights[ck] < bed - 0.6 and heights[ck] > 0.0: heights[ck] = bed - 0.6   # no pits under it
			water[ck] = l
			water_kind[ck] = 3
			body_id[ck] = st[3]
			flow[ck] = st[2] * (0.4 + 0.6 * (1.0 - e))
		else:
			# Bank: low ground brought up to hold the water, high ground
			# worn down toward it (a tall wall stays: a gorge).
			var top := l + 0.12 + (e - 1.0) * 0.5
			if heights[ck] < top and heights[ck] > l - 1.5 and heights[ck] > 0.0:
				carve[ck] -= top - heights[ck]
				heights[ck] = top
			elif heights[ck] > top and heights[ck] < top + 1.2:
				_lower(ck, lerpf(heights[ck], top, 0.6))

func _river_from(k0: int, recv: PackedInt32Array, lake_level: Dictionary, min_len: int, feeder := -1) -> bool:
	var cells := PackedInt32Array()
	var k := k0
	var into_lake := -1
	var own := body_id[k0] if water_kind[k0] == 2 else -1
	while k >= 0:
		cells.append(k)
		if heights[k] < 0.0 or water_kind[k] == 1 or water_kind[k] == 4: break
		# Back into the lake it leaves (over a neck to another lobe): on through.
		if water_kind[k] == 2 and body_id[k] == own:
			k = recv[k]
			continue
		if water_kind[k] == 2 and cells.size() > 1:
			into_lake = body_id[k]
			break
		# Joins another river (not the one feeding its lake: a lake that
		# spills beside where it's fed stopped its outflow there, in mid-air).
		if water_kind[k] == 3 and cells.size() > 1 and body_id[k] != feeder: break
		k = recv[k]
	if cells.size() < min_len: return false
	# Smooth the cell chain (two passes of a 5 cell average) and set points
	# every half metre.
	var raw := PackedVector2Array()
	for c in cells: raw.append(Vector2(c % SIZE + 0.5, c / SIZE + 0.5))
	for pass_n in 2:
		var sm := raw.duplicate()
		for q in range(2, raw.size() - 2):
			sm[q] = (raw[q - 2] + raw[q - 1] + raw[q] + raw[q + 1] + raw[q + 2]) * 0.2
		raw = sm
	var pts := PackedVector2Array([raw[0]])
	for q in range(1, raw.size()):
		var a := raw[q - 1]
		var b := raw[q]
		var steps := maxi(1, int(ceil(a.distance_to(b) / 0.5)))
		for t in range(1, steps + 1): pts.append(a.lerp(b, float(t) / steps))
	# Level: never uphill, never under the sea, at a lake's level inside it.
	var s := PackedFloat32Array()
	var ws := PackedFloat32Array()
	var level := INF
	var start_lake := body_id[cells[0]] if water_kind[cells[0]] == 2 else -1
	for q in pts.size():
		var p := pts[q]
		var pk := int(p.y) * SIZE + int(p.x)
		# Inside a lake the level is the lake's (its bed is far below).
		if water_kind[pk] == 2 and lake_level.has(body_id[pk]): level = minf(level, lake_level[body_id[pk]])
		else: level = maxf(minf(level, _sample(heights, p) - 0.15), 0.0)
		s.append(level)
		ws.append(minf(1.4 + q * 0.5 * 0.02, 3.5 * FEAT))
	# Graded: a river wears terrace lips down and fills their feet (up to
	# 1.2 m each way, averaged over 6 m), so a run of steps is rapids, not
	# a stair of glassy blocks. Still never uphill (both bounds fall too).
	# Flowing into a lake it never drops below the lake (the shore's
	# sampled height dips toward the lake bed).
	if into_lake >= 0 and lake_level.has(into_lake):
		for q in s.size(): s[q] = maxf(s[q], lake_level[into_lake])
	var graded := PackedFloat32Array()
	graded.resize(s.size())
	var since_lake := 99
	for q in s.size():
		var sum := 0.0
		var cnt := 0
		for z in range(maxi(q - 12, 0), mini(q + 13, s.size())):
			sum += s[z]
			cnt += 1
		var pk := int(pts[q].y) * SIZE + int(pts[q].x)
		if water_kind[pk] == 2: since_lake = 0
		else: since_lake += 1
		# In a lake, and for 4 m out of one, the level stays (smoothing
		# lowered it under the lake's lip, leaving the lake hanging).
		graded[q] = s[q] if since_lake < 8 else clampf(sum / cnt, s[q] - 1.2, s[q] + 1.2)
	s = graded
	# Falls (2.5 m or more): the level leaves the lip flat, drops steeply
	# and levels out into the river below, one smooth curve (the channel is
	# cut to it, and the strip drawn along it).
	var fall_runs: Array = []
	var f0 := 1
	while f0 < s.size():
		if s[f0 - 1] - s[f0] < 0.06:
			f0 += 1
			continue
		var fa := f0 - 1
		while f0 < s.size() and s[f0 - 1] - s[f0] >= 0.06: f0 += 1
		var fb := mini(f0, s.size() - 1)
		if s[fa] - s[fb] < 2.5: continue
		# v2: a long steep run down a hillside is a cascade (rapids on the
		# ground), not a fall; only a near-sheer drop pours as a sheet.
		if t2 and (s[fa] - s[fb]) / maxf((fb - fa) * 0.5, 0.5) < 1.0: continue
		fall_runs.append([fa, fb])
		for z in range(fa + 1, fb):
			s[z] = s[fa] - (s[fa] - s[fb]) * fall_v(float(z - fa) / (fb - fa))
	# Off a sea cliff: the river keeps the cliff top to its very edge and
	# pours down the open face (cut into the cliff, it fell inside a slot
	# where it couldn't be seen). The face itself isn't cut.
	var sea_fall := Vector2i(-1, -1)
	var last := cells[cells.size() - 1]
	if not fall_runs.is_empty() and (heights[last] < 0.0 or water_kind[last] == 1):
		# The run that reaches the end and starts highest (runs can overlap).
		var fa: int = fall_runs[fall_runs.size() - 1][0]
		var fb: int = fall_runs[fall_runs.size() - 1][1]
		for fr2 in fall_runs:
			if fr2[1] >= s.size() - 6 and fr2[0] < fa: fa = fr2[0]
		if fb >= s.size() - 6:
			var top := s[fa]
			var edge := fa
			for z in range(fa, fb):
				if _sample(heights, pts[z]) >= top - 0.4: edge = z
			for z in range(fa, edge + 1): s[z] = top
			fb = mini(fb, s.size() - 1)
			for z in range(edge + 1, fb):
				s[z] = top - (top - s[fb]) * fall_v(float(z - edge) / maxf(fb - edge, 1))
			fall_runs[fall_runs.size() - 1] = [edge, fb]
			sea_fall = Vector2i(edge, fb)
	var id := body_swamp.size()
	body_swamp.append(false)
	river_count += 1
	# Channel: cells nearest each point take its level.
	var best := {}
	for q in pts.size():
		if q > sea_fall.x and sea_fall.x >= 0: break   # the face stays rock
		var p := pts[q]
		var w := ws[q]
		for j in range(int(p.y - w) - 1, int(p.y + w) + 2):
			for i in range(int(p.x - w) - 1, int(p.x + w) + 2):
				if i < 1 or j < 1 or i >= SIZE - 1 or j >= SIZE - 1: continue
				var d := Vector2(i + 0.5, j + 0.5).distance_to(p)
				if d > w: continue
				var ck := j * SIZE + i
				if water_kind[ck] == 2 or water_kind[ck] == 1 or water_kind[ck] == 4: continue
				if not best.has(ck) or d < best[ck][0]:
					best[ck] = [d, q]
	# Banks: a gentle slope up from the water's edge (0.7 m a metre, 4 m
	# out), worn down where the land stood higher (no slot walls) and built
	# up where it sat lower (no water hanging over a slope beside it).
	var bank := {}
	var bank_hi := {}
	# v2: a valley, not a canal: banks reach 10 m out at a walkable slope.
	var reach := 10.0 if t2 else 4.0
	var rise := 0.4 if t2 else 0.7
	for q in range(0, pts.size(), 2):
		if q > sea_fall.x and sea_fall.x >= 0: break
		var p := pts[q]
		var w := ws[q]
		for j in range(int(p.y - w - reach) - 1, int(p.y + w + reach) + 2):
			for i in range(int(p.x - w - reach) - 1, int(p.x + w + reach) + 2):
				if i < 1 or j < 1 or i >= SIZE - 1 or j >= SIZE - 1: continue
				var d := Vector2(i + 0.5, j + 0.5).distance_to(p)
				if d <= w or d > w + reach: continue
				var ck := j * SIZE + i
				if best.has(ck) or water_kind[ck] != 0: continue
				var slope_y := s[q] + 0.12 + (d - w) * rise * ((1.0 + 0.6 * smoothstep(reach * 0.5, reach, d - w)) if t2 else 1.0)
				bank_hi[ck] = minf(bank_hi.get(ck, INF), slope_y)
				if d <= w + 2.0: bank[ck] = maxf(bank.get(ck, -INF), s[q] + 0.12)
	for ck in bank_hi:
		var top: float = bank_hi[ck]
		# Never below a lake beside it (it would hang over the cut).
		for dj in range(-2, 3):
			for di in range(-2, 3):
				var m: int = ck + dj * SIZE + di
				if m >= 0 and m < SIZE * SIZE and water_kind[m] == 2: top = maxf(top, water[m] + 0.12)
		# Only low banks are worn down; a tall cliff keeps its gorge wall
		# (cutting into it left needles of rock).
		if heights[ck] > top and (heights[ck] < top + 1.5 or (t2 and cliffy[ck] < 0.5)): _lower(ck, top)
	for ck in bank:
		var want: float = bank[ck]
		# Not out of the sea floor (it rose into a pale ramp at a mouth).
		if heights[ck] < want and heights[ck] > want - 1.2 and heights[ck] > 0.0:
			carve[ck] -= want - heights[ck]
			heights[ck] = want
	for ck in best:
		var d: float = best[ck][0]
		var q: int = best[ck][1]
		var w := ws[q]
		var bed := s[q] - 0.15 - 0.45 * (1.0 - (d / w) * (d / w))
		if bed > heights[ck] and heights[ck] > 0.0:
			# Filled foot of a step: gravel built up under the water.
			carve[ck] -= bed - heights[ck]
			heights[ck] = bed
		else:
			_lower(ck, bed)
		water[ck] = s[q]
		water_kind[ck] = 3
		body_id[ck] = id
		var fd := pts[mini(q + 1, pts.size() - 1)] - pts[maxi(q - 1, 0)]
		flow[ck] = fd.normalized() * (0.4 + 0.6 * (1.0 - d / w)) if fd != Vector2.ZERO else Vector2.ZERO
	# Falls (mist, sounds, tests): each steep run, 0.3 m or more in all.
	var q0 := 1
	while q0 < pts.size():
		if s[q0 - 1] - s[q0] < 0.06:
			q0 += 1
			continue
		var a := q0 - 1
		while q0 < pts.size() and s[q0 - 1] - s[q0] >= 0.06: q0 += 1
		var b := q0 - 1
		if s[a] - s[b] < 0.3: continue
		var fl := (pts[b] - pts[a]).normalized()
		falls.append([Vector3(pts[a].x, s[a], pts[a].y), Vector3(pts[b].x, s[b], pts[b].y), fl, ws[a]])
	river_runs.append({"pts": pts, "s": s, "w": ws, "body": id, "falls": fall_runs,
		"spring": water_kind[clampi(int(pts[0].y), 0, SIZE - 1) * SIZE + clampi(int(pts[0].x), 0, SIZE - 1)] != 2})
	river_ends.append([pts[pts.size() - 1], into_lake >= 0])
	# A fed lake spills out: a new river from its lowest way out.
	if into_lake >= 0 and not lake_level.has(-1 - into_lake):
		lake_level[-1 - into_lake] = true
		var e := cells[cells.size() - 1]
		while e >= 0 and water_kind[e] == 2: e = recv[e]
		if e >= 0:
			# Start one cell back inside the lake so the river leaves its edge.
			var back := cells[cells.size() - 1]
			while recv[back] != e and recv[back] >= 0: back = recv[back]
			_river_from(back, recv, lake_level, 6, id)
	return true

## v2: one water surface. Rivers join the fine water grid (lakes are already
## in it) at their own level, the ground is cut below them and banked just
## above them beside, and each river runs on into whatever it ends in. The
## mesh from the grid (TerrainBuilder.water_arrays) is one sheet: rivers,
## lakes and mouths share edges, and a fall is simply where it drops. Runs
## last, after everything else that shapes the fine ground.
func _water_field() -> void:
	if not t2: return
	var nw := NO_WATER + 1.0
	var n := FS * FS
	var bd := PackedFloat32Array()
	bd.resize(n)
	bd.fill(INF)
	var blev := PackedFloat32Array()
	blev.resize(n)
	# Lakes that touch at levels under 1 m apart become one lake at the lower
	# level (lowering never floods; the higher one's shallows go dry).
	var comp := PackedInt32Array()
	comp.resize(n)
	comp.fill(-1)
	var stack := PackedInt32Array()
	var members := PackedInt32Array()
	for k0 in n:
		if comp[k0] >= 0 or fine_water[k0] <= nw: continue
		comp[k0] = k0
		stack.clear()
		members.clear()
		stack.append(k0)
		var lo := fine_water[k0]
		var mixed := false
		while not stack.is_empty():
			var k := stack[stack.size() - 1]
			stack.remove_at(stack.size() - 1)
			members.append(k)
			var a := fine_water[k]
			var fi := k % FS
			for o in [1, -1, FS, -FS]:
				var q: int = k + o
				if q < 0 or q >= n or comp[q] >= 0: continue
				if (o == 1 and fi == FS - 1) or (o == -1 and fi == 0): continue
				var b := fine_water[q]
				if b <= nw or absf(a - b) >= 1.0: continue
				comp[q] = k0
				stack.append(q)
				if absf(a - b) > 0.01: mixed = true
				lo = minf(lo, b)
		if not mixed: continue
		for k in members:
			if fine_heights[k] >= lo - 0.05: fine_water[k] = NO_WATER
			else: fine_water[k] = lo
	# Lakes still touching at bigger differences: the higher one's edge cell
	# becomes a low rim just above it, so each keeps its own shore instead
	# of a wall of water joining them.
	var rim: Array[int] = []
	for fj in range(1, FS - 1):
		for fi in range(1, FS - 1):
			var k := fj * FS + fi
			var a := fine_water[k]
			if a <= nw: continue
			for o in [1, -1, FS, -FS]:
				var b := fine_water[k + o]
				if b > nw and b < a - 0.1:
					rim.append(k)
					break
	# A metre wide, not half: a half-metre ridge drew as a dark line.
	var rim_set := {}
	for k in rim: rim_set[k] = true
	for k in rim:
		for o in [1, -1, FS, -FS]:
			var q: int = k + o
			if not rim_set.has(q) and fine_water[q] > nw and absf(fine_water[q] - fine_water[k]) < 0.05: rim_set[q] = true
	rim.assign(rim_set.keys())
	for k in rim:
		fine_heights[k] = maxf(fine_heights[k], fine_water[k] + 0.05)
		fine_water[k] = NO_WATER
	var is_lake := PackedByteArray()
	is_lake.resize(n)
	var is_rim := PackedByteArray()
	is_rim.resize(n)
	for k in rim: is_rim[k] = 1
	for k in n:
		if fine_water[k] > nw: is_lake[k] = 1
	for ri in river_runs.size():
		_sheer_falls(river_runs[ri])
		_lake_outlet(river_runs[ri])
		_extend_mouth(river_runs[ri])
		var run: Dictionary = river_runs[ri]
		var pts: PackedVector2Array = run.pts
		var s: PackedFloat32Array = run.s
		var ws: PackedFloat32Array = run.w
		# Each segment: the level runs smoothly along it (nearest point's
		# level alone made 1 cm stairs that showed as crinkled facets).
		for q in pts.size() - 1:
			var a := pts[q] * FINE
			var b := pts[q + 1] * FINE
			var ab := b - a
			var l2 := maxf(ab.length_squared(), 1e-6)
			var hw: float = ws[q]
			var r := (hw + 1.5) * FINE
			var lo := a.min(b) - Vector2(r, r)
			var hi := a.max(b) + Vector2(r, r)
			for fj in range(maxi(0, int(lo.y)), mini(FS, int(hi.y) + 2)):
				for fi in range(maxi(0, int(lo.x)), mini(FS, int(hi.x) + 2)):
					var f := Vector2(fi, fj)
					var t := clampf((f - a).dot(ab) / l2, 0.0, 1.0)
					var rel := f.distance_to(a + ab * t) / FINE / hw
					var k := fj * FS + fi
					if rel < bd[k]:
						bd[k] = rel
						blev[k] = lerpf(s[q], s[q + 1], t)
	# Smooth the level across the channel (two passes over river samples):
	# where two segments' reach met, levels differed by a hair.
	for pass_n in 2:
		var sm := blev.duplicate()
		for k in range(FS + 1, n - FS - 1):
			if bd[k] > 1.5: continue
			var sum := blev[k]
			var cnt := 1.0
			for o in [1, -1, FS, -FS]:
				if bd[k + o] <= 1.5 and absf(blev[k + o] - blev[k]) < 0.3:   # not across a fall's drop
					sum += blev[k + o]
					cnt += 1.0
			sm[k] = sum / cnt
		blev = sm
	for k in n:
		var rel := bd[k]
		if rel == INF: continue
		var lev := blev[k]
		if fine_water[k] > nw:
			# A lake keeps its own level where the river runs into it (levels
			# match); its shore is cut below that so the two meet. A river
			# skirting a lake at another level takes the cells it runs on.
			if rel > 1.0 or absf(fine_water[k] - lev) <= 0.3:
				if rel <= 1.0: fine_heights[k] = minf(fine_heights[k], fine_water[k] - 0.15)
				continue
			is_lake[k] = 0
		if rel <= 1.0:
			fine_water[k] = lev
			var bed := lev - 0.15 - 0.45 * (1.0 - rel * rel)
			if fine_heights[k] > bed: fine_heights[k] = bed
		elif rel <= 1.5 and lev > 0.15 and fine_water[k] <= nw:
			# Bank: just above the water, so its edge tucks under ground
			# instead of hanging over lower land.
			if fine_heights[k] < lev + 0.05 and fine_heights[k] > lev - 2.0: fine_heights[k] = lev + 0.05
	# A river beside a lake (not running into it) at another level: the
	# lake's edge cell becomes a rim just above both, so the river keeps its
	# whole width and neither hangs a wall of water over the other.
	var rim2 := {}
	for fj in range(1, FS - 1):
		for fi in range(1, FS - 1):
			var k := fj * FS + fi
			if is_lake[k] == 0 or bd[k] <= 1.0: continue   # never across a river's own path
			var a := fine_water[k]
			if a <= nw: continue
			var top := a
			for o in [1, -1, FS, -FS]:
				var b := fine_water[k + o]
				if b > nw and is_lake[k + o] == 0 and absf(a - b) > 0.3: top = maxf(top, b)
			if top > a or rim2.has(k): rim2[k] = top
			elif top == a:
				for o in [1, -1, FS, -FS]:
					var b := fine_water[k + o]
					if b > nw and is_lake[k + o] == 0 and a - b > 0.3:
						rim2[k] = a
						break
	for k in rim2.keys():
		for o in [1, -1, FS, -FS]:
			var q: int = k + o
			if not rim2.has(q) and is_lake[q] == 1 and bd[q] > 1.0 and fine_water[q] > nw and absf(fine_water[q] - fine_water[k]) < 0.05: rim2[q] = rim2[k]
	for k in rim2:
		fine_heights[k] = maxf(fine_heights[k], float(rim2[k]) + 0.05)
		fine_water[k] = NO_WATER
	_coarse_from_fine()

## The level the water is drawn at here (a lake's fine level can differ from
## its coarse one by most of a metre).
## Nearby, not just here: the edge cell itself may be a dry rim.
func _drawn_level(p: Vector2, k: int) -> float:
	var ci := int(round(p.x * FINE))
	var cj := int(round(p.y * FINE))
	# The nearest wet sample (not the highest: a river entering the lower of
	# two lakes was raised to the upper one).
	var best := NO_WATER
	var bd := INF
	for fj in range(maxi(cj - 4, 0), mini(cj + 5, FS)):
		for fi in range(maxi(ci - 4, 0), mini(ci + 5, FS)):
			var w := fine_water[fj * FS + fi]
			var d := float((fi - ci) * (fi - ci) + (fj - cj) * (fj - cj))
			if w > NO_WATER + 1.0 and d < bd:
				bd = d
				best = w
	return best if best > NO_WATER + 1.0 else water[k]

## A fall drops at its lip, not down a long chute: along each drop of
## 1.5 m or more the water keeps the top level while the ground under it is
## still up there, then is at the foot's level from there on (the bed is cut
## down to it: a plunge gorge below the lip).
func _sheer_falls(run: Dictionary) -> void:
	var pts: PackedVector2Array = run.pts
	var s: PackedFloat32Array = run.s
	var q0 := 1
	while q0 < s.size():
		if s[q0 - 1] - s[q0] < 0.06:
			q0 += 1
			continue
		var a := q0 - 1
		while q0 < s.size() and s[q0 - 1] - s[q0] >= 0.06: q0 += 1
		var b := q0 - 1
		var top := s[a]
		var foot := s[b]
		if top - foot < 1.5: continue
		var lip := a
		for q in range(a + 1, b):
			if height_at(pts[q].x, pts[q].y) >= top - 0.6: lip = q
			else: break
		for q in range(a + 1, b):
			s[q] = top if q <= lip else foot
	run.s = s

## A river leaving a lake starts at the lake's level and eases down from
## it (it began up to a metre lower: a wall of water at the outlet).
func _lake_outlet(run: Dictionary) -> void:
	var pts: PackedVector2Array = run.pts
	var s: PackedFloat32Array = run.s
	if pts.size() < 2: return
	var lake := -INF
	for q in mini(pts.size(), 12):
		var k := clampi(int(round(pts[q].y)), 0, SIZE - 1) * SIZE + clampi(int(round(pts[q].x)), 0, SIZE - 1)
		if water_kind[k] == 2: lake = maxf(lake, _drawn_level(pts[q], k))
	if lake == -INF: return
	var cap := lake
	for q in s.size():
		if s[q] >= cap: break
		s[q] = cap
		cap -= 0.08
	run.s = s

## Coarse levels follow the drawn water (lilies, encounters, spawn checks).
func _coarse_from_fine() -> void:
	var nw := NO_WATER + 1.0
	for j in SIZE:
		for i in SIZE:
			var k := j * SIZE + i
			if water_kind[k] != 2 and water_kind[k] != 3: continue
			var fw := fine_water[j * FINE * FS + i * FINE]
			if fw > nw: water[k] = fw

## Carry a river on past its last point until it's inside the sea, lake or
## river it ends in: each step heads for the lowest ground ahead (so it
## finds the water even when that isn't straight on), its level easing down
## to that water's, never uphill. _water_field cuts its bed, so the surfaces
## meet.
func _extend_mouth(run: Dictionary) -> void:
	var pts: PackedVector2Array = run.pts
	var s: PackedFloat32Array = run.s
	var ws: PackedFloat32Array = run.w
	var own: int = run.body
	var m := pts.size()
	if m < 3: return
	var e := pts[m - 1]
	var dir := (e - pts[maxi(m - 7, 0)]).normalized()
	# What it runs into: the first other water ahead (sea, lake or river).
	var target := -1.0
	var kind := 0
	for i in range(0, 25):
		var q := e + dir * 0.5 * i
		if q.x < 1 or q.y < 1 or q.x >= SIZE - 1 or q.y >= SIZE - 1: break
		var k := int(q.y) * SIZE + int(q.x)
		if heights[k] < 0.0 or water_kind[k] == 1:
			target = 0.0
			kind = 1
			break
		if water_kind[k] == 2 or (water_kind[k] == 3 and body_id[k] != own):
			target = _drawn_level(q, k)
			kind = water_kind[k]
			break
	if target < 0.0:
		target = 0.0   # nothing ahead: make for the sea, downhill
		kind = 1
	target = maxf(target, 0.0)
	for q in range(m - 1, -1, -1):   # never end below what it runs into
		if s[q] >= target: break
		s[q] = target
	var lvl := s[m - 1]
	var p := e
	var inside := 0
	for i in 60:
		if _inside_water(p, kind, own, target): inside += 1
		else: inside = 0
		if inside >= 3: break
		var best := p + dir * 0.5
		var bh := INF
		for a in [0.0, -0.35, 0.35, -0.7, 0.7, -1.05, 1.05]:
			var c := p + dir.rotated(a) * 0.5
			if c.x < 1 or c.y < 1 or c.x >= SIZE - 1 or c.y >= SIZE - 1: continue
			var h := height_at(c.x, c.y) + absf(a) * 0.15   # straight on when it's a tie
			if h < bh:
				bh = h
				best = c
		if bh == INF: break
		dir = (best - p).normalized()
		p = best
		lvl = maxf(target, lvl - 0.25)
		pts.append(p)
		s.append(lvl)
		ws.append(ws[m - 1])
	if kind == 1:
		# Over ground at or below sea level the river IS the sea: its level is
		# 0 from the first such point on, easing up from there going upstream
		# (it stood a metre above the sea over the beach, a sheet with an edge).
		var q0 := -1
		for q in pts.size():
			if height_at(pts[q].x, pts[q].y) < 0.05:
				q0 = q
				break
		if q0 >= 0:
			for q in range(q0, s.size()): s[q] = 0.0
			var cap := 0.0
			for q in range(q0 - 1, -1, -1):
				cap += 0.1
				if s[q] <= cap: break
				s[q] = cap
	run.pts = pts
	run.s = s
	run.w = ws

func _inside_water(p: Vector2, kind: int, own: int, target: float) -> bool:
	var k := int(p.y) * SIZE + int(p.x)
	if kind == 1: return height_at(p.x, p.y) < -0.3
	if kind == 2: return water_kind[k] == 2
	return water_kind[k] == 3 and body_id[k] != own and absf(water[k] - target) < 0.3

## A fall's shape: share of the drop done at share h of the way across.
## Inverse of h(v) = (sqrt(v) + 1 - sqrt(1 - v)) / 2, which leaves the lip
## level, is steep in the middle and comes out level at the foot.
static func fall_v(h: float) -> float:
	var lo := 0.0
	var hi := 1.0
	for it in 22:
		var v := (lo + hi) * 0.5
		if (sqrt(v) + 1.0 - sqrt(1.0 - v)) * 0.5 < h: lo = v
		else: hi = v
	return (lo + hi) * 0.5

## Swamp water: a body is dark and green all through when swamp ground lines
## a good share of its shore.
func _body_colours() -> void:
	var tot := PackedInt32Array()
	var sw := PackedInt32Array()
	tot.resize(body_swamp.size())
	sw.resize(body_swamp.size())
	for k in SIZE * SIZE:
		var b := body_id[k]
		if b < 0: continue
		for o in [3, -3, 3 * SIZE, -3 * SIZE]:
			var q: int = k + o
			if q < 0 or q >= SIZE * SIZE or water_kind[q] != 0: continue
			tot[b] += 1
			if ground_id[q] == G.SWAMP_MUD or ground_id[q] == G.SWAMP_GRASS: sw[b] += 1
	for b in body_swamp.size():
		body_swamp[b] = tot[b] > 0 and float(sw[b]) / tot[b] > 0.3

## True where inland water covers this point as drawn.
func wet_at(x: float, z: float) -> bool:
	var fi := clampi(int(round(x * FINE)), 0, FS - 1)
	var fj := clampi(int(round(z * FINE)), 0, FS - 1)
	var f := fj * FS + fi
	if water2 and not t2 and water_kind[clampi(int(z), 0, SIZE - 1) * SIZE + clampi(int(x), 0, SIZE - 1)] == 3: return true
	return fine_water[f] > fine_heights[f] - 0.05

# --- Colour ---------------------------------------------------------------

const SAND := Color(0.93, 0.85, 0.62)
const GRASS := Color(0.45, 0.72, 0.33)
const FOREST := Color(0.27, 0.52, 0.27)
const JUNGLE := Color(0.20, 0.47, 0.24)
const DESERT := Color(0.89, 0.74, 0.47)
const SNOW := Color(0.93, 0.95, 0.98)
const TUNDRA := Color(0.62, 0.70, 0.58)
const ASH := Color(0.36, 0.33, 0.33)
const BED := Color(0.62, 0.58, 0.46)
const SEABED := Color(0.80, 0.78, 0.62)

func _paint() -> void:
	for k in SIZE * SIZE:
		var h := levels[k]
		var y := heights[k]
		if water_kind[k] == 1:
			colors[k] = SEABED.lerp(Color(0.45, 0.55, 0.50), clampf(-y / 6.0, 0.0, 1.0))
			continue
		if water_kind[k] >= 2:
			colors[k] = BED
			continue
		var t := temp[k] - y * LAPSE + 0.05 * _edge_t.get_noise_2d(k % SIZE, k / SIZE)
		var m := moist[k] + 0.07 * _edge_m.get_noise_2d(k % SIZE, k / SIZE)
		var col := GRASS
		col = col.lerp(FOREST, smoothstep(0.55, 0.70, m))
		col = col.lerp(JUNGLE, smoothstep(0.62, 0.75, t) * smoothstep(0.6, 0.75, m))
		col = col.lerp(DESERT, smoothstep(0.58, 0.70, t) * (1.0 - smoothstep(0.30, 0.40, m)))
		col = col.lerp(TUNDRA, 1.0 - smoothstep(0.22, 0.32, t))
		col = col.lerp(SNOW, 1.0 - smoothstep(0.10, 0.18, t))
		if is_volcanic():
			col = col.lerp(ASH, smoothstep(4.0 * LV, 6.0 * LV, h))
		if base == "atoll":
			col = col.lerp(SAND, 0.55)
		col = col.lerp(SAND, 1.0 - smoothstep(0.15, 0.30, h))
		if carve[k] > 0.05 and not t2:
			col = col.lerp(BED, 0.5)
		colors[k] = col

# --- Painted ground art -----------------------------------------------------

## Layers in assets/ground (file number = id).
enum G { MEADOW, SAND, FLOOR, SAVANNA, TALL, DIRT, DESERT, BADLANDS, VOLCANO,
	ASH, SNOW, ICE, SWAMP_MUD, SWAMP_GRASS, ALPINE, TAIGA, HAUNTED, MUDFLAT, PATH, SALT }
## Cliff strip rows: 0 forest, 1 sandstone, 2 swamp, 3 ice, 4 sea cliff,
## 5 badlands, 6 basalt, 7 mountain stone (the painted build's Gemini strips).

## Which painted ground each metre gets, and which rock its cliff faces
## show, from the same climate as the colours (the painter's kinds).
func _ground() -> void:
	ground_id.resize(SIZE * SIZE)
	strip_id.resize(SIZE * SIZE)
	var patch := _noise(11, 1.0 / 9.0, 2)
	var volcanic := is_volcanic()
	var desert := has("desert")
	var karst := has("karst")
	# Haunted woods: a few dark patches inside the forest.
	var haunt := _noise(12, 1.0 / 40.0, 2)
	# Cliff rock is picked by the highest ground nearby (8 m blocks, spread
	# one block), so a whole face, foot to lip, keeps the rock of its top.
	var nb := SIZE / 8
	var bm := PackedFloat32Array()
	bm.resize(nb * nb)
	bm.fill(-100.0)
	for j in SIZE:
		for i in SIZE:
			var b := (j / 8) * nb + i / 8
			bm[b] = maxf(bm[b], levels[j * SIZE + i])
	var bx := PackedFloat32Array()
	bx.resize(nb * nb)
	for bj in nb:
		for bi in nb:
			var v := -100.0
			for dj in range(maxi(bj - 1, 0), mini(bj + 2, nb)):
				for di in range(maxi(bi - 1, 0), mini(bi + 2, nb)):
					v = maxf(v, bm[dj * nb + di])
			bx[bj * nb + bi] = v
	var gs := _par_rows(func(r0: int, r1: int) -> Array:
		var gi := PackedByteArray()
		var si := PackedByteArray()
		gi.resize((r1 - r0) * SIZE)
		si.resize((r1 - r0) * SIZE)
		for j in range(r0, r1):
			for i in SIZE:
				var k := j * SIZE + i
				var h := levels[k]
				var g := G.MEADOW
				var t := 0.0
				var m := 0.0
				var n := 0.0
				if water_kind[k] != 1:
					t = temp[k] - heights[k] * LAPSE + 0.05 * _edge_t.get_noise_2d(i, j)
					m = moist[k] + 0.07 * _edge_m.get_noise_2d(i, j)
					n = patch.get_noise_2d(i, j)
				if water_kind[k] == 1:
					g = G.SAND
				elif water_kind[k] >= 2 or (carve[k] > 0.3 and not t2):
					g = G.MUDFLAT
				elif h < 0.3:
					g = G.SNOW if t < 0.18 else (G.SALT if desert and n > 0.3 else G.SAND)
				elif volcanic and h > LEVELS * 0.85:
					# Crater rim: warm rock and ash even on a cold island.
					g = G.VOLCANO if n > -0.2 else G.ASH
				elif t < 0.14:
					g = G.ICE if n > 0.55 else G.SNOW
				elif t < 0.27:
					g = G.TAIGA
				elif volcanic and h > LEVELS * 0.75:
					g = G.VOLCANO if n > -0.2 else G.ASH
				elif volcanic and h > LEVELS * 0.6:
					g = G.ASH
				elif t > 0.55 and m < 0.42 and h > LEVELS * 0.45:
					# Dry high ground (mesa and butte tops): red rock and sand.
					g = G.BADLANDS if n > -0.55 else G.DESERT
				elif h > LEVELS * 0.72:
					g = G.FLOOR
				elif h > LEVELS * 0.6:
					g = G.ALPINE
				elif t > 0.6 and m < 0.36:
					g = G.BADLANDS if h > 1.6 * LV and n > 0.1 else G.DESERT
				elif t > 0.58 and m < 0.48:
					g = G.SAVANNA
				elif m > 0.74 and h < 1.6 * LV:
					g = G.SWAMP_MUD if n > 0.25 else G.SWAMP_GRASS
				elif m > 0.58:
					g = G.HAUNTED if haunt.get_noise_2d(i, j) > 0.5 and t < 0.55 else G.TALL
				elif n > 0.62:
					g = G.DIRT
				if karst and h > 2.0 * LV and tower[k] == 1: g = G.FLOOR
				# Desert islands: savanna turns to dunes (old game's).
				if desert and g == G.SAVANNA: g = G.DESERT
				# Islets keep their own ground.
				match zone[k]:
					ZONE.SANDBAR: if water_kind[k] == 0: g = G.SAND
					ZONE.ROCK_ISLET: if water_kind[k] == 0 and h > 0.3: g = G.FLOOR
					ZONE.VOLCANO_ISLET: if water_kind[k] == 0 and h > 0.3: g = G.VOLCANO if n > -0.1 else G.ASH
					ZONE.ICEBERG: if water_kind[k] == 0: g = G.ICE if n > -0.3 else G.SNOW
					ZONE.SPIRE: if water_kind[k] == 0:
						match spire_bird:
							"articuno": g = G.SNOW if h > 0.4 or n < 0.3 else G.ICE
							"zapdos": g = G.ASH if n > 0.25 else G.FLOOR
							_: g = G.ASH if h > 20.0 or n > 0.1 else G.VOLCANO
				gi[k - r0 * SIZE] = g
				# Cliff rock from the smooth climate only (no patch noise), so one
				# face keeps one rock instead of alternating stripes of two.
				var h_top := bx[(j / 8) * nb + i / 8]
				var t0 := temp[k] - h_top * LEVEL_H * LAPSE
				var m0 := moist[k]
				var s := 0
				h = h_top
				# Water cells too: their channel walls showed forest earth in
				# deserts and on volcanoes.
				if volcanic and h > LEVELS * 0.6: s = 6
				elif t0 < 0.16: s = 3
				elif karst and h > 2.0 * LV and tower[k] == 1: s = 7
				elif t0 > 0.55 and m0 < 0.42 and h > LEVELS * 0.45: s = 5
				elif h > LEVELS * 0.6 or t0 < 0.27: s = 7
				elif t0 > 0.6 and m0 < 0.36: s = 5 if h > 1.6 * LV else 1
				elif t0 > 0.58 and m0 < 0.48: s = 1
				elif m0 > 0.74 and h < 1.6 * LV: s = 2
				if s == 0 and h < 1.6 * LV:
					# Sea 6 m off on any side (was _near_sea; inline for speed).
					if (i >= 6 and water_kind[k - 6] == 1) or (i < SIZE - 6 and water_kind[k + 6] == 1) or (j >= 6 and water_kind[k - 6 * SIZE] == 1) or (j < SIZE - 6 and water_kind[k + 6 * SIZE] == 1): s = 4
				if zone[k] == ZONE.SPIRE: s = 3 if spire_bird == "articuno" else 6   # ice / black rock faces
				si[k - r0 * SIZE] = s
		return [gi, si])
	ground_id = gs[0]
	strip_id = gs[1]
	if spire.x >= 0:
		for k in SIZE * SIZE:
			if zone[k] == ZONE.SPIRE: strip_id[k] = {"articuno": 3, "zapdos": 6, "moltres": 8}[spire_bird]   # 8: obsidian (v2 rock only); zapdos bare dark rock, no moss

## Glaciers (old game's): on cold islands, two or three tongues of blue
## ice flowing from the snowy heights down to the sea.
func _glaciers() -> void:
	var cold := 0
	for k in range(0, SIZE * SIZE, 97):
		if ground_id[k] == G.SNOW or ground_id[k] == G.ICE: cold += 1
	if cold < 60: return
	var want := 3 if has("frozen") else 2
	var made := 0
	for n in 400:
		if made >= want: break
		var c := Vector2i(rng.randi_range(40, SIZE - 41), rng.randi_range(40, SIZE - 41))
		var k := c.y * SIZE + c.x
		if ground_id[k] != G.SNOW or levels[k] < LEVELS * 0.4: continue
		# Flow outward from the island's middle, bending downhill, to the sea.
		var mid := Vector2(SIZE, SIZE) * 0.5
		var best_c := 0
		for ci in centers.size():
			if (Vector2(c) - mid).distance_to(centers[ci]) < (Vector2(c) - mid).distance_to(centers[best_c]): best_c = ci
		var dir := ((Vector2(c) - mid) - centers[best_c]).normalized()
		if dir == Vector2.ZERO: dir = Vector2.RIGHT
		var path: Array[Vector2i] = [c]
		var fp := Vector2(c)
		var reached := false
		for step in 700:
			var here := Vector2i(fp)
			var gx := levels[here.y * SIZE + mini(here.x + 2, SIZE - 1)] - levels[here.y * SIZE + maxi(here.x - 2, 0)]
			var gy := levels[mini(here.y + 2, SIZE - 1) * SIZE + here.x] - levels[maxi(here.y - 2, 0) * SIZE + here.x]
			var down := -Vector2(gx, gy)
			if down.length() > 0.001: dir = (dir * 0.85 + down.normalized() * 0.15).normalized()
			fp += dir
			if fp.x < 3 or fp.y < 3 or fp.x > SIZE - 4 or fp.y > SIZE - 4: break
			path.append(Vector2i(fp))
			if levels[int(fp.y) * SIZE + int(fp.x)] < 0.0:
				reached = true
				break
		if not reached or path.size() < 25: continue
		var wide := rng.randf_range(3.0, 6.0) * W
		var wob := rng.randf() * 10.0
		for idx in path.size():
			var q := path[idx]
			var w := wide * (0.55 + 0.45 * sin(PI * float(idx) / path.size())) * (1.0 + 0.2 * sin(idx * 0.3 + wob))
			for j in range(maxi(0, int(q.y - w)), mini(SIZE, int(q.y + w) + 1)):
				for i in range(maxi(0, int(q.x - w)), mini(SIZE, int(q.x + w) + 1)):
					if Vector2(i, j).distance_to(Vector2(q)) > w: continue
					var kk := j * SIZE + i
					if water_kind[kk] == 0: ground_id[kk] = G.ICE
		made += 1

## Tidal mudflats (old game's): one or two wide beaches turned to wet mud.
func _mudflats() -> void:
	if has("frozen") or has("desert"): return
	var made := 0
	for n in 300:
		if made >= 2: break
		var c := Vector2i(rng.randi_range(30, SIZE - 31), rng.randi_range(30, SIZE - 31))
		var k := c.y * SIZE + c.x
		if ground_id[k] != G.SAND or water_kind[k] != 0 or not _near_sea(c.x, c.y): continue
		var r := rng.randf_range(10.0, 16.0) * W
		var sand := 0
		for d in [Vector2i(8, 0), Vector2i(-8, 0), Vector2i(0, 8), Vector2i(0, -8)]:
			var q: Vector2i = c + d
			if ground_id[q.y * SIZE + q.x] == G.SAND: sand += 1
		if sand < 2: continue
		var edge := _noise(30 + made, 1.0 / 7.0, 2)
		for j in range(maxi(0, int(c.y - r * 1.4)), mini(SIZE, int(c.y + r * 1.4) + 1)):
			for i in range(maxi(0, int(c.x - r * 1.4)), mini(SIZE, int(c.x + r * 1.4) + 1)):
				var kk := j * SIZE + i
				if ground_id[kk] != G.SAND or water_kind[kk] != 0: continue
				if Vector2(i, j).distance_to(Vector2(c)) < r * (1.0 + 0.4 * edge.get_noise_2d(i, j)):
					ground_id[kk] = G.MUDFLAT
		made += 1

## Pockets (old game's): small groves and meadows inside green ground.
## Mushroom groves and bamboo want deep forest; maples, berry orchards and
## flower meadows want open green. Kinds take turns, kept apart.
func _pockets() -> void:
	pocket.resize(SIZE * SIZE)
	pocket.fill(0)
	if has("frozen"): return
	var counts := POCKETS.duplicate()
	for part in parts: counts.merge(POCKETS_BY_TYPE.get(part, {}), true)
	var scale := W * W
	for kind in counts: counts[kind] = int(round(counts[kind] * scale))
	var placed: Array[Vector2] = []
	var edge := _noise(40, 1.0 / 8.0, 2)
	var spacing := 30.0 * W
	var progressed := true
	while progressed:
		progressed = false
		for kind in counts:
			if counts[kind] <= 0: continue
			for n in 120:
				var c := Vector2(rng.randi_range(40, SIZE - 41), rng.randi_range(40, SIZE - 41))
				var k := int(c.y) * SIZE + int(c.x)
				var g := ground_id[k]
				var deep: bool = kind == POCKET.MUSHROOM or kind == POCKET.BAMBOO or kind == POCKET.FAIRY
				if deep and g != G.TALL: continue
				if not deep and g != G.MEADOW: continue
				if kind == POCKET.BAMBOO and temp[k] < 0.5: continue
				var near := false
				for q in placed:
					if q.distance_to(c) < spacing: near = true; break
				if near: continue
				var r := rng.randf_range(9.0, 14.0) * (2.0 if kind == POCKET.FAIRY else 1.0)
				for j in range(int(c.y - r * 1.5), int(c.y + r * 1.5) + 1):
					for i in range(int(c.x - r * 1.5), int(c.x + r * 1.5) + 1):
						var kk := j * SIZE + i
						if water_kind[kk] != 0 or ground_id[kk] != g: continue
						if Vector2(i, j).distance_to(c) < r * (1.0 + 0.35 * edge.get_noise_2d(i, j)):
							pocket[kk] = kind
				placed.append(c)
				counts[kind] -= 1
				progressed = true
				break

## Islets offshore (old game's): sandbars, rock islets, small volcanoes on
## warm or volcanic islands, icebergs on cold ones. Each its own route.
func _islets() -> void:
	var cold := _sum(TEMP_BIAS) < -0.15
	var kinds: Array = [ZONE.SANDBAR, ZONE.ROCK_ISLET]
	if is_volcanic() or _sum(TEMP_BIAS) > 0.1: kinds.append(ZONE.VOLCANO_ISLET)
	if cold: kinds = [ZONE.ICEBERG, ZONE.ICEBERG, ZONE.ROCK_ISLET]
	var want := rng.randi_range(2, 4)
	var made := 0
	var placed: Array[Vector2] = []
	for n in 600:
		if made >= want: break
		var c := Vector2(rng.randi_range(60, SIZE - 61), rng.randi_range(60, SIZE - 61))
		var k := int(c.y) * SIZE + int(c.x)
		if levels[k] > -1.0 or levels[k] < -LEVELS * 0.5: continue
		# Open sea all round (no land within 40 m).
		var clear := true
		for a8 in 12:
			var q := c + Vector2.from_angle(TAU * a8 / 12.0) * 40.0
			if q.x < 0 or q.y < 0 or q.x >= SIZE or q.y >= SIZE or levels[int(q.y) * SIZE + int(q.x)] > -0.3: clear = false; break
		if not clear: continue
		var far := true
		for q in placed:
			if q.distance_to(c) < 90.0: far = false; break
		if not far: continue
		var kind: int = kinds[rng.randi() % kinds.size()]
		var r := rng.randf_range(8.0, 15.0) * (1.6 if rng.randf() < 0.35 else 1.0)
		var top := 0.5
		match kind:
			ZONE.ROCK_ISLET: top = rng.randf_range(1.4, 2.4) * LV
			ZONE.VOLCANO_ISLET: top = rng.randf_range(3.0, 4.5) * LV
			ZONE.ICEBERG: top = rng.randf_range(0.7, 1.2) * LV
		var edge := _noise(50 + made, 1.0 / 6.0, 2)
		var reach := r * 1.5
		for j in range(maxi(0, int(c.y - reach)), mini(SIZE, int(c.y + reach) + 1)):
			for i in range(maxi(0, int(c.x - reach)), mini(SIZE, int(c.x + reach) + 1)):
				var kk := j * SIZE + i
				var d := Vector2(i, j).distance_to(c) / (r * (1.0 + 0.3 * edge.get_noise_2d(i, j)))
				if d > 1.4: continue
				var v: float
				if kind == ZONE.SANDBAR:
					v = 0.45 - d * d * 0.6
				elif kind == ZONE.ICEBERG:
					# A flat-topped slab with sheer sides.
					v = top if d < 0.85 else lerpf(top, -1.0, smoothstep(0.85, 1.05, d))
				elif kind == ZONE.VOLCANO_ISLET:
					# A cone with a shallow crater.
					v = top * (1.0 - d) + 0.3 - (top * 0.35 if d < 0.22 else 0.0)
				else:
					v = top * clampf(1.15 - d, 0.0, 1.0) + 0.3 * (1.0 - d)
				v = maxf(v, levels[kk])
				if v > levels[kk]:
					levels[kk] = v
				if d < 1.2: zone[kk] = kind
		placed.append(c)
		made += 1

## Ocean trenches (old game's): winding bands of deep, dark water out at sea.
func _trenches() -> void:
	var made := 0
	for n in 200:
		if made >= 2: break
		var c := Vector2(rng.randi_range(40, SIZE - 41), rng.randi_range(40, SIZE - 41))
		if levels[int(c.y) * SIZE + int(c.x)] > -1.5: continue
		var heading := rng.randf() * TAU
		var length := rng.randi_range(160, 320)
		var w := rng.randf_range(6.0, 10.0)
		var p := c
		var cut := 0
		for step in length:
			heading += rng.randf_range(-0.06, 0.06)
			p += Vector2.from_angle(heading)
			if p.x < 10 or p.y < 10 or p.x > SIZE - 11 or p.y > SIZE - 11: break
			var pk := int(p.y) * SIZE + int(p.x)
			# Stay well off the land.
			if levels[pk] > -1.2: heading += PI * 0.5; continue
			var ww := w * (0.7 + 0.3 * sin(step * 0.05))
			for j in range(int(p.y - ww - 3), int(p.y + ww + 4)):
				for i in range(int(p.x - ww - 3), int(p.x + ww + 4)):
					if i < 0 or j < 0 or i >= SIZE or j >= SIZE: continue
					var kk := j * SIZE + i
					var d := Vector2(i, j).distance_to(p)
					if d > ww + 3.0 or levels[kk] > -1.0: continue
					levels[kk] = minf(levels[kk], lerpf(-LEVELS * 0.45, levels[kk], smoothstep(ww * 0.5, ww + 3.0, d)))
					if d < ww: zone[kk] = ZONE.TRENCH
			cut += 1
		if cut > 60: made += 1

## Kelp forests (old game's): patches of sea a few metres off the coast,
## thick with tall seaweed.
func _kelp() -> void:
	var made := 0
	for n in 400:
		if made >= 3: break
		var c := Vector2i(rng.randi_range(30, SIZE - 31), rng.randi_range(30, SIZE - 31))
		var k := c.y * SIZE + c.x
		if water_kind[k] != 1 or heights[k] > -1.2 or heights[k] < -3.2: continue
		if not _land_within(c, 18): continue
		var r := rng.randf_range(12.0, 18.0)
		for j in range(c.y - int(r), c.y + int(r) + 1):
			for i in range(c.x - int(r), c.x + int(r) + 1):
				var kk := j * SIZE + i
				if water_kind[kk] == 1 and heights[kk] < -0.9 and heights[kk] > -3.8 and Vector2(i, j).distance_to(Vector2(c)) < r and zone[kk] == 0:
					zone[kk] = ZONE.KELP
		made += 1

func _land_within(c: Vector2i, reach: int) -> bool:
	for a8 in 16:
		var q := Vector2(c) + Vector2.from_angle(TAU * a8 / 16.0) * reach
		if q.x < 0 or q.y < 0 or q.x >= SIZE or q.y >= SIZE: continue
		if water_kind[int(q.y) * SIZE + int(q.x)] == 0: return true
	return false

## Mangroves (old game's): stretches of wooded coast where trees stand in
## the shallows and the beach behind turns to mud.
func _mangroves() -> void:
	var ok := false
	for part in parts: if part in MANGROVE_TYPES: ok = true
	if not ok: return
	var made := 0
	for n in 400:
		if made >= 3: break
		var c := Vector2i(rng.randi_range(30, SIZE - 31), rng.randi_range(30, SIZE - 31))
		var k := c.y * SIZE + c.x
		if ground_id[k] != G.SAND or water_kind[k] != 0 or temp[k] < 0.45 or moist[k] < 0.45: continue
		if not _near_sea(c.x, c.y): continue
		var r := rng.randf_range(14.0, 22.0)
		for j in range(c.y - int(r), c.y + int(r) + 1):
			for i in range(c.x - int(r), c.x + int(r) + 1):
				var kk := j * SIZE + i
				if Vector2(i, j).distance_to(Vector2(c)) > r: continue
				if water_kind[kk] == 1 and heights[kk] > -1.2:
					zone[kk] = ZONE.MANGROVE
				elif water_kind[kk] == 0 and ground_id[kk] == G.SAND:
					zone[kk] = ZONE.MANGROVE
					ground_id[kk] = G.SWAMP_MUD
		made += 1

## Salt flats (old game's): one or two white salt pans in open desert.
func _salt_pans() -> void:
	var made := 0
	var want := 2 if has("desert") else 1
	for n in 400:
		if made >= want: break
		var c := Vector2i(rng.randi_range(40, SIZE - 41), rng.randi_range(40, SIZE - 41))
		var k := c.y * SIZE + c.x
		if ground_id[k] != G.DESERT: continue
		var rx := rng.randf_range(12.0, 22.0)
		var ry := rng.randf_range(16.0, 28.0)
		var edge := _noise(60 + made, 1.0 / 6.0, 2)
		var hk := heights[k]
		for j in range(c.y - int(ry * 1.3), c.y + int(ry * 1.3) + 1):
			for i in range(c.x - int(rx * 1.3), c.x + int(rx * 1.3) + 1):
				var kk := j * SIZE + i
				var d := Vector2((i - c.x) / rx, (j - c.y) / ry).length()
				if d < 1.0 + 0.25 * edge.get_noise_2d(i, j) and ground_id[kk] == G.DESERT and absf(heights[kk] - hk) < 1.0:
					ground_id[kk] = G.SALT
		made += 1

func _near_sea(i: int, j: int) -> bool:
	for d in [Vector2i(6, 0), Vector2i(-6, 0), Vector2i(0, 6), Vector2i(0, -6)]:
		var q: Vector2i = Vector2i(i, j) + d
		if q.x >= 0 and q.y >= 0 and q.x < SIZE and q.y < SIZE and water_kind[q.y * SIZE + q.x] == 1:
			return true
	return false

# --- Render grid ----------------------------------------------------------

## Sea only a hand deep and well away from open water (a strip along a
## cliff foot, a dip behind the beach) is dry sand: drawn, it was a white
## band of foam inland.
func _dry_shallows() -> void:
	var reach := PackedInt32Array()
	reach.resize(SIZE * SIZE)
	reach.fill(-1)
	var queue: Array[int] = []
	# Deep sea is reach 0; the search starts only from its edge (cells
	# inside it have no shallow neighbour to reach).
	for k in SIZE * SIZE:
		if water_kind[k] == 1 and heights[k] < -0.6:
			reach[k] = 0
	for j in range(1, SIZE - 1):
		for i in range(1, SIZE - 1):
			var k := j * SIZE + i
			if reach[k] != 0: continue
			if reach[k + 1] != 0 or reach[k - 1] != 0 or reach[k + SIZE] != 0 or reach[k - SIZE] != 0:
				queue.append(k)
	var head := 0
	while head < queue.size():
		var k: int = queue[head]
		head += 1
		if reach[k] >= 6: continue
		for d in [1, -1, SIZE, -SIZE]:
			var q: int = k + d
			if q >= 0 and q < SIZE * SIZE and water_kind[q] == 1 and reach[q] < 0:
				reach[q] = reach[k] + 1
				queue.append(q)
	for k in SIZE * SIZE:
		if water_kind[k] == 1 and reach[k] < 0 and heights[k] > -0.4:
			water_kind[k] = 0
			heights[k] = 0.25
			if ground_id[k] != G.SAND and ground_id[k] != G.MUDFLAT: ground_id[k] = G.SAND

## FINE samples per metre: levels, gradient, carving and colour are
## interpolated and the terrace shape applied again at this detail, so cliff
## faces are half a metre wide.
func _fine() -> void:
	# Row bands on worker threads (each fills its own arrays; joined in
	# order, so the result is the same as one pass).
	var bands := 16
	_fine_out.resize(bands)
	var task := WorkerThreadPool.add_group_task(_fine_band.bind(bands), bands)
	WorkerThreadPool.wait_for_group_task_completion(task)
	fine_heights = PackedFloat32Array()
	fine_colors = PackedColorArray()
	fine_water = PackedFloat32Array()
	fine_lava = PackedByteArray()
	for b in bands:
		var o: Array = _fine_out[b]
		fine_heights.append_array(o[0])
		fine_colors.append_array(o[1])
		fine_water.append_array(o[2])
		fine_lava.append_array(o[3])
	_fine_out.clear()
	if t2 and not w3: _jag_faces()   # w3: the rock has its own shape
	_bank_lips()

var _prejag := PackedFloat32Array()

## v2: the plain face back round each cave mouth (the jagged one stood out
## in front of the opening and blocked the way in), easing out over 7 m.
func _unjag_caves() -> void:
	if _prejag.is_empty(): return
	for c in caves:
		var cx := (c.x + 0.5) * FINE
		var cy := (c.y + 0.5) * FINE
		var r := 7.0 * FINE
		for fj in range(maxi(0, int(cy - r)), mini(FS, int(cy + r) + 1)):
			for fi in range(maxi(0, int(cx - r)), mini(FS, int(cx + r) + 1)):
				var d := Vector2(fi - cx, fj - cy).length() / FINE
				var k := fj * FS + fi
				fine_heights[k] = lerpf(fine_heights[k], _prejag[k], smoothstep(7.0, 4.0, d))
	_prejag = PackedFloat32Array()

## v2: rock faces broken up: buttresses, gullies and ledges. Heights on steep
## samples get noise, clamped to the local foot and lip, so the face's
## outline juts in and out without spikes above the top.
func _jag_faces() -> void:
	var s := FS
	var src := fine_heights.duplicate()
	_prejag = src
	var big := _noise(24, 1.0 / 5.0, 2)
	var small := _noise(25, 1.0 / 1.5, 2)
	var huge := _noise(26, 1.0 / 13.0, 2)
	var r := 6   # 3 m window
	for fj in range(r, s - r):
		for fi in range(r, s - r):
			var k := fj * s + fi
			var h := src[k]
			var d := maxf(maxf(absf(src[k + 1] - h), absf(src[k - 1] - h)), maxf(absf(src[k + s] - h), absf(src[k - s] - h)))
			if d < 0.5 or fine_water[k] > NO_WATER + 1.0: continue
			var lo := h
			var hi := h
			for dj in range(-r, r + 1):
				for di in range(-r, r + 1):
					var v := src[k + dj * s + di]
					lo = minf(lo, v)
					hi = maxf(hi, v)
			if hi - lo < 1.5: continue
			var x := fi * 0.5
			var y := fj * 0.5
			var n := huge.get_noise_2d(x, y) * 0.5 + big.get_noise_2d(x, y) * 0.35 + small.get_noise_2d(x, y) * 0.25
			# Lip left alone: pulled down round one sample it left needles.
			var w := smoothstep(0.5, 1.2, d) * (1.0 - smoothstep(0.65, 0.9, (h - lo) / (hi - lo)))
			fine_heights[k] = clampf(h + n * (hi - lo) * 0.8 * w, lo + 0.05, hi - 0.05)

## A dry point lower than the water next to it gets a bank just above the
## water: without one the lake's edge hung in the air over the low ground.
## Big drops (cliffs, falls) are left alone: a tall lip turned into rock.
func _bank_lips() -> void:
	var s := FS
	var n := fine_water.size()
	var nw := NO_WATER + 1.0
	var top := {}   # dry point -> highest water beside it
	for q in n:
		var w := fine_water[q]
		if w <= nw or fine_lava[q] != 0: continue
		var x := q % s
		for d: int in [1, -1, s, -s]:
			var k := q + d
			if k < 0 or k >= n or (d == 1 and x == s - 1) or (d == -1 and x == 0): continue
			if fine_water[k] > nw: continue
			if w > top.get(k, -INF): top[k] = w
	for k: int in top:
		var t: float = top[k]
		if fine_heights[k] < t + 0.03 and fine_heights[k] > t - 0.9: fine_heights[k] = t + 0.04

static func _cr(a: float, b: float, c: float, d: float, t: float) -> float:
	return b + 0.5 * t * (c - a + t * (2.0 * a - 5.0 * b + 4.0 * c - d + t * (3.0 * (b - c) + d - a)))

var _fine_out: Array = []
var _fine_lock := Mutex.new()

func _fine_band(b: int, bands: int) -> void:
	var r0 := FS * b / bands
	var r1 := FS * (b + 1) / bands
	var bh := PackedFloat32Array()
	var bc := PackedColorArray()
	var bw := PackedFloat32Array()
	var bl := PackedByteArray()
	bh.resize((r1 - r0) * FS)
	bc.resize((r1 - r0) * FS)
	bw.resize((r1 - r0) * FS)
	bl.resize((r1 - r0) * FS)
	var inv := 1.0 / FINE
	var col := PackedFloat32Array()   # w3: the coarse heights already curved to this row
	col.resize(SIZE)
	for fj in range(r0, r1):
		var y := fj * inv
		var j0 := mini(int(y), SIZE - 2)
		var ty := y - j0
		if w3:
			# Catmull-Rom down each coarse column to this row (then across,
			# per sample): a smooth surface through the heights, no 1 m facets.
			var ja := maxi(j0 - 1, 0) * SIZE
			var jb := j0 * SIZE
			var jc := (j0 + 1) * SIZE
			var jd := mini(j0 + 2, SIZE - 1) * SIZE
			for i in SIZE:
				col[i] = _cr(heights[ja + i], heights[jb + i], heights[jc + i], heights[jd + i], ty)
		for fi in FS:
			var x := fi * inv
			var i0 := mini(int(x), SIZE - 2)
			var tx := x - i0
			var k := j0 * SIZE + i0
			var w0 := (1.0 - tx) * (1.0 - ty)
			var w1 := tx * (1.0 - ty)
			var w2 := (1.0 - tx) * ty
			var w3 := tx * ty
			var k1 := k + 1
			var k2 := k + SIZE
			var k3 := k + SIZE + 1
			var h := levels[k] * w0 + levels[k1] * w1 + levels[k2] * w2 + levels[k3] * w3
			var cv := carve[k] * w0 + carve[k1] * w1 + carve[k2] * w2 + carve[k3] * w3
			var rl := roll[k] * w0 + roll[k1] * w1 + roll[k2] * w2 + roll[k3] * w3
			var fk := (fj - r0) * FS + fi
			if self.w3:   # (the local w3 here is a corner weight)
				var c0 := col[maxi(i0 - 1, 0)]
				var c1 := col[i0]
				var c2 := col[i0 + 1]
				var c3 := col[mini(i0 + 2, SIZE - 1)]
				var fhw := _cr(c0, c1, c2, c3, tx)
				var lo := minf(minf(heights[k], heights[k1]), minf(heights[k2], heights[k3])) - 0.3
				var hi := maxf(maxf(heights[k], heights[k1]), maxf(heights[k2], heights[k3])) + 0.3
				fhw = clampf(fhw, lo, hi)
				bc[fk] = colors[k] * w0 + colors[k1] * w1 + colors[k2] * w2 + colors[k3] * w3
				# Level from the wet corners, weighted (across a fall it slopes
				# with the drop instead of hanging at the top's level).
				var lw := 0.0
				var lsum := 0.0
				var cw := [w0, w1, w2, w3]
				var ck4 := [k, k1, k2, k3]
				for a4 in 4:
					var kk: int = ck4[a4]
					if water_kind[kk] == 2 or water_kind[kk] == 3:
						var ww4: float = cw[a4] + 0.001
						lw += ww4
						lsum += water[kk] * ww4
				var lvl := lsum / lw if lw > 0.0 else NO_WATER
				# A lake's shore is where the ground meets its level, not the
				# edge of its 1 m cells.
				bw[fk] = lvl if lvl > NO_WATER + 1.0 and fhw < lvl - 0.02 else NO_WATER
				bl[fk] = 1 if water_kind[k] == 4 or water_kind[k1] == 4 or water_kind[k2] == 4 or water_kind[k3] == 4 else 0
				bh[fk] = fhw
				continue
			var sh: float
			if h <= 0.0:
				sh = h * 3.0   # _shape below sea level (no noise or cliff needed)
			else:
				var g := grads[k] * w0 + grads[k1] * w1 + grads[k2] * w2 + grads[k3] * w3
				# Where the corners differ in steps per cliff, blend their shapes
				# (the nearest cell's alone drew 1 m stairs along the border).
				var rn := _ramp_noise.get_noise_2d(x, y)
				var s0 := steps[k]
				var cl := cliffy[k] * w0 + cliffy[k1] * w1 + cliffy[k2] * w2 + cliffy[k3] * w3
				if s0 == steps[k1] and s0 == steps[k2] and s0 == steps[k3]:
					sh = _shape(h, g, rn, s0, cl)
				else:
					sh = _shape(h, g, rn, s0, cl) * w0 + _shape(h, g, rn, steps[k1], cl) * w1 + _shape(h, g, rn, steps[k2], cl) * w2 + _shape(h, g, rn, steps[k3], cl) * w3
			var fh := sh + rl - cv
			bc[fk] = colors[k] * w0 + colors[k1] * w1 + colors[k2] * w2 + colors[k3] * w3
			var q0 := water_kind[k]
			var q1 := water_kind[k1]
			var q2 := water_kind[k2]
			var q3 := water_kind[k3]
			if q0 == 1 and q1 == 1 and q2 == 1 and q3 == 1:
				# Open sea: no inland water, lava or dry-land floor.
				bh[fk] = fh
				bw[fk] = NO_WATER
				bl[fk] = 0
				continue
			var wy := 0.0
			var ww := 0.0
			# Lakes only (rivers are strips): a lake stays flat to its edge
			# (mixing in river levels sloped it down into the channel).
			if q0 == 2: wy += water[k] * w0; ww += w0
			if q1 == 2: wy += water[k1] * w1; ww += w1
			if q2 == 2: wy += water[k2] * w2; ww += w2
			if q3 == 2: wy += water[k3] * w3; ww += w3
			var fw := wy / ww if ww > 0.0 else NO_WATER
			bw[fk] = fw
			# Mostly under a lake or river: keep the bed below the surface so
			# no ground pokes through the shallows.
			if ww > 0.7:
				fh = minf(fh, fw - 0.12)
			bl[fk] = 1 if q0 == 4 or q1 == 4 or q2 == 4 or q3 == 4 else 0
			# Dry land all round never dips under the sea (the sea showed
			# through as a white band at some cliff feet).
			if q0 == 0 and q1 == 0 and q2 == 0 and q3 == 0 and heights[k] > 0.2:
				fh = maxf(fh, 0.08)
			bh[fk] = fh
	_fine_lock.lock()
	_fine_out[b] = [bh, bc, bw, bl]
	_fine_lock.unlock()

## Up to three cave mouths at the foot of tall cliffs, facing any way, on
## rocky, snowy or volcanic ground, far apart.
func _caves() -> void:
	caves.clear()
	cave_dirs.clear()
	cave_kinds.clear()
	cave_sys.clear()
	cave_tops.clear()
	cave_face.clear()
	mouth_orig.clear()
	cave_ground.clear()
	var face := {}
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value + 404
	var picks: Array = []
	for j in range(6, SIZE - 6, 2):
		for i in range(6, SIZE - 6, 2):
			var k := j * SIZE + i
			if water_kind[k] != 0 or zone[k] == ZONE.SPIRE: continue
			var g := ground_id[k]
			if g in [G.SAND, G.SWAMP_MUD, G.SWAMP_GRASS, G.MUDFLAT, G.SALT]: continue
			var h := heights[k]
			var need := LEVEL_H * 0.9
			# d points out of the cliff: open level ground that way and to
			# the sides, a tall wall behind.
			for d in [Vector2i(0, 1), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, -1)]:
				var dk: int = d.y * SIZE + d.x
				var sk: int = d.x * SIZE + d.y
				if water_kind[k + dk] != 0: continue
				# w3: no ground is dead level; gentle is enough (a pad is cut).
				var tl := 0.9 if w3 else 0.3
				if absf(heights[k + sk] - h) > tl or absf(heights[k - sk] - h) > tl or absf(heights[k + dk] - h) > tl: continue
				# Reachable: gentle ground for a few metres out front.
				if absf(heights[k + 2 * dk] - h) > (1.4 if w3 else 0.45) or absf(heights[k + 3 * dk] - h) > (2.0 if w3 else 0.8) or water_kind[k + 2 * dk] != 0: continue
				if heights[k - 2 * dk] - h < need or heights[k - 2 * dk + sk] - h < need or heights[k - 2 * dk - sk] - h < need or heights[k - 3 * dk] - h < need: continue
				picks.append(Vector2i(i, j))
				face[Vector2i(i, j)] = d
				break
	# Shuffle with this island's own rng (Array.shuffle() used the global one,
	# so caves moved every time the island was built), rocky ground first.
	for n in range(picks.size() - 1, 0, -1):
		var m := rng.randi_range(0, n)
		var t = picks[n]
		picks[n] = picks[m]
		picks[m] = t
	var rocky := [G.FLOOR, G.ALPINE, G.SNOW, G.VOLCANO, G.ASH, G.BADLANDS, G.DIRT, G.TAIGA]
	var first := picks.filter(func(a): return ground_id[a.y * SIZE + a.x] in rocky)
	first.append_array(picks.filter(func(a): return not ground_id[a.y * SIZE + a.x] in rocky))
	picks = first
	for p in picks:
		var ok := true
		for c in caves:
			if c.distance_to(p) < 70: ok = false
		if ok:
			caves.append(p)
			cave_dirs.append(face[p])
			cave_ground.append(false)
		if caves.size() >= 3: break
	# One ground entrance: a ramp down into open flat dry ground.
	var flat: Array[Vector2i] = []
	for j in range(12, SIZE - 12, 4):
		for i in range(12, SIZE - 12, 4):
			var k := j * SIZE + i
			if water_kind[k] != 0 or heights[k] < RAMP + 0.6 or zone[k] == ZONE.SPIRE: continue
			if ground_id[k] in [G.SAND, G.SWAMP_MUD, G.SWAMP_GRASS, G.MUDFLAT, G.SALT, G.ICE, G.PATH]: continue
			var ok := true
			for dj in range(-6, 7, 2):
				for di in range(-6, 7, 2):
					var q := (j + dj) * SIZE + i + di
					if water_kind[q] != 0 or absf(heights[q] - heights[k]) > (1.0 if w3 else 0.3): ok = false
			if ok: flat.append(Vector2i(i, j))
	for n in range(flat.size() - 1, 0, -1):
		var m := rng.randi_range(0, n)
		var t = flat[n]
		flat[n] = flat[m]
		flat[m] = t
	for p in flat:
		var ok := true
		for c in caves:
			if c.distance_to(p) < 70: ok = false
		if not ok: continue
		caves.append(p)
		cave_dirs.append([Vector2i(0, 1), Vector2i(0, 1), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, -1)][rng.randi() % 5])
		cave_ground.append(true)
		break
	if w3:
		# Level pads at the mouths (continuous ground is never flat).
		for n in caves.size():
			var c := Vector2(caves[n]) + Vector2(0.5, 0.5)
			var h := heights[caves[n].y * SIZE + caves[n].x]
			if cave_ground[n]:
				_w3_pad(c, Vector2(cave_dirs[n]), h, -7.0, 7.0, 7.0)
			else:
				_w3_pad(c, Vector2(cave_dirs[n]), h, -0.5, 5.0, 3.0)
	# Kinds: sea caves by the sea, then deep or crystal caves now and then.
	for c in caves:
		var sea := false
		for a8 in 8:
			var q := Vector2(c) + Vector2.from_angle(TAU * a8 / 8.0) * 10.0
			if q.x >= 0 and q.y >= 0 and q.x < SIZE and q.y < SIZE and water_kind[int(q.y) * SIZE + int(q.x)] == 1: sea = true
		var r := rng.randf()
		cave_kinds.append(Cave.KIND.SEA if sea else (Cave.KIND.CRYSTAL if r < 0.25 else (Cave.KIND.DEEP if r < 0.5 else Cave.KIND.ROCK)))
		cave_sys.append(cave_sys.size())
	# A cave system: the two nearest mouths (within 250 m) share one cave.
	var best := INF
	var pair := Vector2i(-1, -1)
	for a in caves.size():
		for b in range(a + 1, caves.size()):
			var d := Vector2(caves[a]).distance_to(Vector2(caves[b]))
			if d < best: best = d; pair = Vector2i(a, b)
	if pair.x >= 0 and best < 250.0:
		cave_sys[pair.y] = cave_sys[pair.x]
		if cave_kinds[pair.y] == Cave.KIND.SEA: cave_kinds[pair.x] = Cave.KIND.SEA
		cave_kinds[pair.y] = cave_kinds[pair.x]
	if t2: _unjag_caves()
	if spire.x >= 0: _spire_mouths()
	_mouths()

## W3: level the ground to h over a box (t along d from t0 to t1, half
## width hw), easing back over 3 m; nothing behind t0 (the cliff) moves.
## Fine and coarse heights both.
func _w3_pad(c: Vector2, d: Vector2, h: float, t0: float, t1: float, hw: float) -> void:
	var side := Vector2(-d.y, d.x)
	var m := 3.0
	var r := maxf(absf(t0), absf(t1)) + hw + m
	var wgt := func(p: Vector2) -> float:
		var v := p - c
		var t := v.dot(d)
		if t < t0: return 0.0
		var e := Vector2(maxf(t - t1, 0.0), maxf(absf(v.dot(side)) - hw, 0.0)).length()
		return smoothstep(m, 0.0, e)
	for fj in range(maxi(0, int((c.y - r) * FINE)), mini(FS, int((c.y + r) * FINE) + 1)):
		for fi in range(maxi(0, int((c.x - r) * FINE)), mini(FS, int((c.x + r) * FINE) + 1)):
			var k := fj * FS + fi
			if fine_water[k] > NO_WATER + 1.0: continue
			var w: float = wgt.call(Vector2(fi, fj) / FINE)
			if w > 0.0: fine_heights[k] = lerpf(fine_heights[k], h, w)
	for j in range(maxi(0, int(c.y - r)), mini(SIZE, int(c.y + r) + 1)):
		for i in range(maxi(0, int(c.x - r)), mini(SIZE, int(c.x + r) + 1)):
			var k := j * SIZE + i
			if water_kind[k] != 0: continue
			var w: float = wgt.call(Vector2(i, j))
			if w > 0.0: heights[k] = lerpf(heights[k], h, w)

## Cut a passage into the cliff behind each mouth, floor level with the
## ground outside, so the cave opens into the rock (main roofs it over).
func _mouths() -> void:
	for n in caves.size():
		var c := Vector2(caves[n]) + Vector2(0.5, 0.5)
		var d := Vector2(cave_dirs[n])
		var side := Vector2(-d.y, d.x)
		var h := heights[caves[n].y * SIZE + caves[n].x]
		# The cliff top just behind the face (the lower of two samples, so
		# the roof never stands proud of it).
		var top := INF
		for t in [2, 3]:
			var q: Vector2i = caves[n] - cave_dirs[n] * int(t)
			top = minf(top, heights[q.y * SIZE + q.x])
		if cave_ground[n]: top = h
		cave_tops.append(top)
		# Worn floor: grass wears to earth, snow to bare rock; sand, earth
		# and rock stay as they are. The shader dithers the edge into the
		# ground around, as with any border.
		var wear := {G.MEADOW: G.DIRT, G.TALL: G.DIRT, G.SAVANNA: G.DIRT, G.ALPINE: G.DIRT, G.TAIGA: G.DIRT,
			G.HAUNTED: G.DIRT, G.SWAMP_GRASS: G.SWAMP_MUD, G.SNOW: G.FLOOR}
		# Ground entrance: the ramp, short of the arch (its roof shows the
		# ground above). Cliff mouth: a worn patch on the way in (the cells
		# further in also hold the cliff top).
		# Cliff mouth: the cut and the arch show the cliff's own rock (the
		# foot cell could carry another strip, and the arch took it).
		# Cliff mouth: the cliff is left whole (a rock arch stands against it).
		var t_a := 0.0 if cave_ground[n] else -2.5
		var t_b := RAMP_LEN - 0.6 if cave_ground[n] else 0.4
		for cj in range(caves[n].y - 7, caves[n].y + 8):
			for ci in range(caves[n].x - 7, caves[n].x + 8):
				var v := Vector2(ci + 0.5, cj + 0.5) - c
				var t := -v.dot(d)
				if t < t_a or t > t_b or absf(v.dot(side)) > 1.3: continue
				var gk := cj * SIZE + ci
				if cave_kinds[n] == Cave.KIND.ICE: ground_id[gk] = G.ICE
				elif wear.has(ground_id[gk]): ground_id[gk] = wear[ground_id[gk]]
		var orig := {}   # fine index -> height before the cut (main rebuilds the roof from it)
		cave_face.append(_face_t(c, d, side, h) if not cave_ground[n] else 0.0)
		var f0 := Vector2i(((c - Vector2(6, 6)) * FINE).floor())
		for fj in range(f0.y, f0.y + 12 * FINE + 1):
			for fi in range(f0.x, f0.x + 12 * FINE + 1):
				if fi < 0 or fj < 0 or fi >= FS or fj >= FS: continue
				var v := Vector2(fi, fj) / float(FINE) - c
				var t := -v.dot(d)
				var s := absf(v.dot(side))
				var k := fj * FS + fi
				if cave_ground[n]:
					# A ramp down to the opening, rock either side.
					var u := clampf((t + 0.5) / (RAMP_LEN - 0.2), 0.0, 1.0)
					var y := h - RAMP * lerpf(u, u * u * (3.0 - 2.0 * u), 0.5)
					# Runs on under the arch (main roofs it) so the opening stays open.
					# Ends at a wall just past the opening: the ground above stays
					# whole (no roof to rebuild; a roof slab never sat flush).
					var wg := (1.0 - smoothstep(1.0, 1.5, s)) * (1.0 - smoothstep(RAMP_LEN - 0.15, RAMP_LEN + 0.05, t))
					if wg > 0.0:
						if not orig.has(k): orig[k] = fine_heights[k]
						fine_heights[k] = minf(fine_heights[k], lerpf(fine_heights[k], y, wg))
					continue
		mouth_orig.append(orig)

## How far in from the mouth cell's centre the cliff face stands, at its
## front-most across the opening (any height up to the arch top).
func _face_t(c: Vector2, d: Vector2, side: Vector2, h: float) -> float:
	var best := 3.0
	for si in 9:
		var sv := -1.1 + 2.2 * si / 8.0
		for y: float in [h + 0.6, h + 1.2, h + 1.8, h + 2.3]:
			var t := -0.6
			while t < 3.0:
				var p := c + side * sv - d * t
				if height_at(p.x, p.y) > y: break
				t += 0.05
			best = minf(best, t)
	return best

## Mouths sharing cave n's cave, in exit order (n's own among them).
func cave_members(n: int) -> Array[int]:
	var out: Array[int] = []
	for m in caves.size():
		if cave_sys[m] == cave_sys[n]: out.append(m)
	return out

## Cave n's mouth: [mouth spot against the wall, way in, door outside].
func cave_spots(n: int) -> Array:
	var c := Vector2(caves[n]) + Vector2(0.5, 0.5)
	var d := Vector2(cave_dirs[n])
	var y := heights[caves[n].y * SIZE + caves[n].x]
	if cave_ground[n]:
		var t := RAMP_LEN + 0.1
		return [Vector3(c.x - d.x * t, y - RAMP, c.y - d.y * t), Vector2(c.x - d.x * (t - 0.3), c.y - d.y * (t - 0.3)), Vector3(c.x + d.x * 0.7, y + 0.2, c.y + d.y * 0.7)]
	# The way in: at the foot of the rock face, inside the arch.
	var f: float = cave_face[n] if n < cave_face.size() else 0.0
	return [Vector3(c.x - d.x * (f - 0.3), y, c.y - d.y * (f - 0.3)), Vector2(c.x - d.x * (f - 0.45), c.y - d.y * (f - 0.45)), Vector3(c.x + d.x * 0.7, y + 0.2, c.y + d.y * 0.7)]

func near_cave(i: int, j: int) -> bool:
	for c in caves:
		if absi(c.x - i) <= 2 and absi(c.y - j) <= 2: return true
	for n in caves.size():
		if cave_ground[n] and absi(caves[n].x - i) <= 6 and absi(caves[n].y - j) <= 6: return true
	for s in site_rect:
		if site_rect[s].grow(1).has_point(Vector2i(i, j)): return true
	return false

## Flat open ground for the landmarks: the mansion (about two islands in
## five; no Mega Gengar) and Unown ruins (one in two). Each fits its
## biome; the mansion's size and layout shrink until the ground fits.
const MANOR_W := [9.0, 12.0, 15.0]
const MANOR_D := [6.0, 7.0, 8.0]
const MANOR_LAYOUTS := ["block", "L", "T", "U", "tower", "wings"]

## Cells (x0, x1, z0, z1) a manor plan covers round its centre.
static func manor_box(size: int, layout: String) -> Rect2i:
	var w: float = MANOR_W[size] * 0.5
	var d: float = MANOR_D[size] * 0.5
	var x0 := -w; var x1 := w; var z0 := -d - 0.5; var z1 := d + 2.6
	match layout:
		"wings": x0 -= 4.8; x1 += 4.8
		"tower": x0 -= 3.4
		"L", "U": z1 = d + 6.0
		"T": z0 = -d - 6.0
	return Rect2i(floori(x0) - 1, floori(z0) - 1, ceili(x1 - x0) + 3, ceili(z1 - z0) + 3)

## Cells a ruin covers: the room row behind (north of) the Unown portal.
static func ruin_box(rooms: int) -> Rect2i:
	if rooms == 0: return Rect2i(-5, -5, 11, 11)
	var span := 4.0 + rooms * 3.0
	var hx := maxf(span * 0.5 + 1.5, 5.0)
	return Rect2i(-ceili(hx), -ceili(span * 0.4 + 6.0 + span * 0.45 + 1.5), ceili(hx) * 2 + 1, ceili(span * 0.85 + 7.5 + 5.0) + 1)

func _site_style(k: int, ruin: bool) -> String:
	var g := ground_at(k)
	if ruin and is_volcanic(): return "volcanic"
	match g:
		"cold": return "snow"
		"desert": return "desert"
		"forest": return ("jungle" if temp[k] > 0.55 else "temperate") if ruin else ("swamp" if moist[k] > 0.7 else "temperate")
		"beach": return "jungle" if ruin else "tropical"
	if not ruin and temp[k] > 0.62: return "tropical"
	return "temperate"

func _sites() -> void:
	site_rect.clear()
	site_plan.clear()
	var mansion_roll := rng.randf()
	var picks := []
	if mansion_roll < 0.4 and WorldSettings.val("structures"):
		var size := rng.randi() % 3
		var layout: String = MANOR_LAYOUTS[rng.randi() % MANOR_LAYOUTS.size()]
		# Biggest first, then smaller, then a plain block.
		var tries := []
		for sz in range(size, -1, -1): tries.append(["mansion", manor_box(sz, layout), [sz, layout]])
		if layout != "block": tries.append(["mansion", manor_box(0, "block"), [0, "block"]])
		picks.append(tries)
	if rng.randf() < 0.5 and WorldSettings.val("structures"):
		var rooms := rng.randi_range(2, 3)
		picks.append([["ruins", ruin_box(rooms), [rooms]], ["ruins", ruin_box(2), [2]], ["ruins", ruin_box(0), [0]]])
	for tries in picks:
		for p in tries:
			var name: String = p[0]
			var bx: Rect2i = p[1]
			var found: Array[Vector2i] = []
			for j in range(14, SIZE - 14, 3):
				for i in range(14, SIZE - 14, 3):
					var k := j * SIZE + i
					if levels[k] < 0.35 or water_kind[k] != 0 or Vector2(i, j).distance_to(spawn) < 45.0: continue
					if i + bx.position.x - 6 < 1 or j + bx.position.y - 6 < 1 or i + bx.end.x + 6 >= SIZE - 1 or j + bx.end.y + 6 >= SIZE - 1: continue
					# Flat footprint, and gentle ground all round it so it's easy
					# to walk up to and into (no cliffs or slopes at the door).
					var ok := true
					for dj in range(bx.position.y - 5, bx.end.y + 5):
						for di in range(bx.position.x - 5, bx.end.x + 5):
							var q := k + dj * SIZE + di
							var inner: bool = dj >= bx.position.y and dj < bx.end.y and di >= bx.position.x and di < bx.end.x
							if absf(heights[q] - heights[k]) > ((0.45 if name == "ruins" else 0.25) if inner else 0.7) or (inner and water_kind[q] != 0):
								ok = false
								break
						if not ok: break
					if not ok: continue
					for c in caves:
						if Vector2(c).distance_to(Vector2(i, j)) < 14.0 + bx.size.length() * 0.5: ok = false
					for s in site_rect:
						if Rect2i(site_rect[s]).grow(8).intersects(Rect2i(bx.position + Vector2i(i, j), bx.size)): ok = false
					if ok: found.append(Vector2i(i, j))
			if found.is_empty(): continue
			var at := found[rng.randi() % found.size()]
			sites[name] = at
			site_rect[name] = Rect2i(bx.position + at, bx.size)
			var k := at.y * SIZE + at.x
			site_plan[name] = [_site_style(k, name == "ruins")] + p[2]
			_flatten_site(site_rect[name], Vector2(at) + Vector2(0.5, 0.5))
			break

## Levels the ground under a site to its centre's height, easing back to
## the land over 4 m round it (the floors and dirt clipped the terrain).
func _flatten_site(r: Rect2i, c: Vector2) -> void:
	var y := height_at(c.x, c.y)
	var m := 4.0
	var rf := Rect2(r)
	for fj in range(maxi(0, int((rf.position.y - m) * FINE)), mini(FS, int((rf.end.y + m) * FINE) + 1)):
		for fi in range(maxi(0, int((rf.position.x - m) * FINE)), mini(FS, int((rf.end.x + m) * FINE) + 1)):
			var p := Vector2(fi, fj) / FINE
			var dx := maxf(maxf(rf.position.x - p.x, p.x - rf.end.x), 0.0)
			var dy := maxf(maxf(rf.position.y - p.y, p.y - rf.end.y), 0.0)
			var t := smoothstep(m, 0.0, Vector2(dx, dy).length())
			var k := fj * FS + fi
			if fine_water[k] > NO_WATER + 1.0: continue
			fine_heights[k] = lerpf(fine_heights[k], y, t)

# --- Articuno's Frozen Spire ----------------------------------------------

func _spire_plan() -> void:
	spire = Vector2(-1, -1)
	spire_nest = Vector2(-1, -1)
	_floes.clear()
	# The bird landmarks are structures and legendaries both.
	if not WorldSettings.val("structures") or not WorldSettings.val("legendaries"): return
	spire_bird = "articuno" if _sum(TEMP_BIAS) <= -0.15 else ("moltres" if is_volcanic() else "zapdos")
	if OS.get_environment("PW3D_BIRD") != "": spire_bird = OS.get_environment("PW3D_BIRD")
	spire_r = {"articuno": 11.0, "zapdos": 10.0, "moltres": 9.0}[spire_bird]
	spire_reach = {"articuno": 34.0, "zapdos": 34.0, "moltres": 36.0}[spire_bird]   # the whole landform: no climbing round the puzzle
	var r := RandomNumberGenerator.new()
	r.seed = seed_value + 9091 + {"articuno": 0, "zapdos": 3111, "moltres": 7457}.get(spire_bird, 0)
	_spire_noise = _noise(93, 1.0 / 7.0, 2)
	var lv := func(q: Vector2) -> float:
		if q.x < 0 or q.y < 0 or q.x >= SIZE or q.y >= SIZE: return -10.0
		return levels[int(q.y) * SIZE + int(q.x)]
	for sc: float in [1.0, 0.8, 0.62]:
		if spire.x >= 0: break
		var edge := int(SPIRE_WIN * sc) + 10
		for n in 2500:
			var c := Vector2(r.randi_range(edge, SIZE - edge - 1), r.randi_range(edge, SIZE - edge - 1))
			if lv.call(c) > -1.0: continue
			var ok := true
			# Out in open sea, not in an atoll's lagoon.
			for at in atolls:
				if base == "atoll" and c.distance_to(at[0] + Vector2(SIZE, SIZE) * 0.5) < at[1] + 110.0 * sc: ok = false
			for a in 20:
				for rad: float in [20.0, 45.0, 70.0, 95.0, 120.0, 145.0]:
					var q := c + Vector2.from_angle(TAU * a / 20.0) * rad * sc
					if q.x < 1 or q.y < 1 or q.x >= SIZE - 1 or q.y >= SIZE - 1: continue   # the world's edge is open sea
					if lv.call(q) > -0.3 or zone[int(q.y) * SIZE + int(q.x)] != 0: ok = false
			if not ok: continue
			# Land in sight (surfable), not right beside it.
			var near := false
			for a in 24:
				for rad: float in [175.0, 210.0, 250.0, 290.0]:
					if lv.call(c + Vector2.from_angle(TAU * a / 24.0) * rad * sc) > 0.3: near = true
			if near:
				spire = c
				spire_scale = sc
				break
	if spire.x < 0: return
	# Which way the land is (the cave mouth faces it; that side stays a
	# clean face down to the shelf so the way in can be reached).
	var bestl := INF
	for a in 48:
		var dir := Vector2.from_angle(TAU * a / 48.0)
		for rad in range(30, 260, 10):
			if lv.call(spire + dir * rad) > 0.3:
				if rad < bestl:
					bestl = rad
					spire_land = dir
				break
	# Snap to the axis the mouth will use.
	spire_land = Vector2(signf(spire_land.x), 0) if absf(spire_land.x) > absf(spire_land.y) else Vector2(0, signf(spire_land.y))
	if spire_land == Vector2.ZERO: spire_land = Vector2.DOWN
	_ridge = _noise(94, 1.0 / 5.0, 3)
	_ridge.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	spire_peaks.clear()
	spire_lava.clear()
	spire_isle.clear()
	spire_massifs.clear()
	spire_pools.clear()
	var S := spire_scale
	spire_reach *= S
	# The island, each bird its own build. Lobes: [centre, radius, stretch,
	# angle, coast raggedness].
	var away := func() -> Vector2:
		for t in 40:
			var dd := Vector2.from_angle(r.randf() * TAU)
			if dd.dot(spire_land) < 0.4: return dd
		return -spire_land
	match spire_bird:
		"zapdos":
			# A shattered crescent: a long spine and rocky fingers with deep
			# inlets between, peaks on the fingers.
			var spine := r.randf() * TAU
			spire_isle.append([spire, r.randf_range(34.0, 42.0) * S, r.randf_range(1.9, 2.5), spine, 0.34])
			for t in r.randi_range(3, 5):
				var dir: Vector2 = away.call()
				var lc := spire + dir * r.randf_range(38.0, 60.0) * S
				spire_isle.append([lc, r.randf_range(13.0, 22.0) * S, r.randf_range(1.8, 2.8), dir.angle() + r.randf_range(-0.5, 0.5), 0.36])
				if t < 3: spire_massifs.append([lc, r.randf_range(4.5, 7.0) * S, r.randf_range(32.0, 46.0)])
		"articuno":
			# A broad ice cap with smooth shelf edges, one big glacier mass
			# off the summit and a smaller one.
			spire_isle.append([spire + Vector2.from_angle(r.randf() * TAU) * 6.0 * S, r.randf_range(46.0, 56.0) * S, r.randf_range(1.2, 1.5), r.randf() * TAU, 0.2])
			for t in 2:
				var dir: Vector2 = away.call()
				var lc := spire + dir * r.randf_range(48.0, 62.0) * S
				spire_isle.append([lc, r.randf_range(26.0, 34.0) * S, r.randf_range(1.0, 1.3), r.randf() * TAU, 0.15])
				spire_massifs.append([lc, r.randf_range(6.0, 8.0) * S, r.randf_range(26.0, 33.0) if t == 0 else r.randf_range(17.0, 23.0)])
		_:
			# A round cone whose lava flows have built deltas out to sea, and
			# a smaller vent on its flank with flows of its own.
			for t in 120:
				if spire_lava.size() >= 5: break
				var a := r.randf() * TAU
				if Vector2.from_angle(a).dot(spire_land) > 0.5: continue
				var ok := true
				for b in spire_lava:
					if absf(angle_difference(a, float(b[1]))) < 0.75: ok = false
				if ok: spire_lava.append([spire, a, spire_r + 0.5, r.randf() * TAU])
			spire_isle.append([spire, r.randf_range(36.0, 42.0) * S, r.randf_range(1.0, 1.12), r.randf() * TAU, 0.2])
			for lf in spire_lava:
				var dir := Vector2.from_angle(float(lf[1]))
				if r.randf() < 0.35: continue   # not every flow has built land
				spire_isle.append([spire + dir * r.randf_range(32.0, 50.0) * S, r.randf_range(10.0, 22.0) * S, r.randf_range(1.2, 2.2), float(lf[1]) + r.randf_range(-0.3, 0.3), 0.32])
			var vd: Vector2 = away.call()
			var vc := spire + vd * r.randf_range(50.0, 60.0) * S
			spire_isle.append([vc, r.randf_range(26.0, 32.0) * S, r.randf_range(1.0, 1.3), r.randf() * TAU, 0.22])
			spire_massifs.append([vc, r.randf_range(4.0, 5.5) * S, r.randf_range(18.0, 24.0)])
			for t in 2:
				spire_lava.append([vc, vd.angle() + r.randf_range(-1.3, 1.3), 4.0 * S, r.randf() * TAU])
	var want_peaks: int = {"zapdos": 24, "articuno": 22, "moltres": 22}[spire_bird]
	for t in 1200:
		if spire_peaks.size() >= want_peaks: break
		# Round a mass (core or outer), or out along the coast as stacks.
		var stack := r.randf() < 0.4
		var anchor := spire
		var ar := spire_r
		if not spire_massifs.is_empty() and r.randf() < 0.45:
			var m: Array = spire_massifs[r.randi() % spire_massifs.size()]
			anchor = m[0]
			ar = m[1]
		var dir := Vector2.from_angle(r.randf() * TAU)
		var c := anchor + dir * (r.randf_range(ar + 2.0, ar + 14.0 * S) if not stack else r.randf_range(45.0, 85.0) * S)
		if (c - spire).normalized().dot(spire_land) > 0.8 and c.distance_to(spire) < 60.0 * S: continue   # the cave side stays open
		if stack and _spire_isle_m(c) > 0.25: continue
		var pr := r.randf_range(2.5, 6.0) * S if not stack else r.randf_range(1.6, 3.6) * S
		var ph := r.randf_range(10.0, 24.0) if not stack else r.randf_range(4.0, 14.0)
		if spire_bird == "zapdos": ph *= 1.8
		if spire_bird == "articuno":
			pr *= 0.8
			ph *= 0.7
		var ok := true
		for q in spire_peaks:
			if c.distance_to(q[0]) < (pr + float(q[1])) * 0.6: ok = false
		if ok: spire_peaks.append([c, pr, ph])
	if spire_bird == "moltres":
		# Lava pools in basins on the flanks and lowland.
		for t in 600:
			if spire_pools.size() >= 9: break
			var c := spire + Vector2.from_angle(r.randf() * TAU) * r.randf_range(spire_r + 7.0, 75.0) * S
			var pr := r.randf_range(2.5, 5.5) * S
			if _spire_isle_m(c) < 0.2: continue
			if (c - spire).normalized().dot(spire_land) > 0.6 and c.distance_to(spire) < 50.0 * S: continue
			var ok := true
			for q in spire_peaks:
				if c.distance_to(q[0]) < float(q[1]) + pr + 3.0: ok = false
			for q in spire_pools:
				if c.distance_to(q[0]) < float(q[1]) + pr + 8.0: ok = false
			for ms in spire_massifs:
				if c.distance_to(ms[0]) < float(ms[1]) + pr + 2.0: ok = false
			if not ok: continue
			var fl := _spire_h(c) - 0.8
			if fl < 0.8: continue
			spire_pools.append([c, pr, fl])
	for f in (7 if spire_bird == "articuno" else 0):
		var a := TAU * f / 7.0 + r.randf_range(-0.3, 0.3)
		_floes.append([spire + Vector2.from_angle(a) * r.randf_range(78.0, 100.0) * spire_scale, r.randf_range(2.5, 5.5)])
	var win := int(SPIRE_WIN * spire_scale)
	for j in range(maxi(1, int(spire.y) - win), mini(SIZE - 1, int(spire.y) + win + 1)):
		for i in range(maxi(1, int(spire.x) - win), mini(SIZE - 1, int(spire.x) + win + 1)):
			var k := j * SIZE + i
			var h := _spire_h(Vector2(i, j))
			if h < -2.9 and _spire_isle_m(Vector2(i, j)) < -0.25: continue
			if levels[k] > -0.6 and h < 0.5: continue   # never cut into the world's own land
			zone[k] = ZONE.SPIRE
			levels[k] = h / LEVEL_H if h > 0.0 else h / 3.0

## A lava flow's sideways wander at distance along from its source.
func lava_wobble(lf: Array, along: float) -> float:
	return sin(along * 0.12 + float(lf[3])) * 2.5 + sin(along * 0.31 + float(lf[3]) * 2.0) * 0.8

## A lava pool's ragged edge: radius toward angle ang.
func pool_r(q: Array, ang: float) -> float:
	var c: Vector2 = q[0]
	return float(q[1]) * (1.0 + 0.28 * _spire_noise.get_noise_2d(cos(ang) * 5.0 + c.x, sin(ang) * 5.0 + c.y))

## How far inside the landmark's island a point is: 0 at the coast, 1 at a
## lobe's heart, below 0 out at sea.
func _spire_isle_m(p: Vector2) -> float:
	var m := -9.0
	for l in spire_isle:
		var q: Vector2 = (p - l[0]).rotated(-float(l[3]))
		q.x /= float(l[2])
		var ang := atan2(q.y, q.x)
		var rag: float = l[4] if l.size() > 4 else 0.22
		var rr: float = l[1] * (1.0 + rag * _spire_noise.get_noise_2d(cos(ang) * 9.0 + float(l[1]), sin(ang) * 9.0) + 0.08 * _spire_noise.get_noise_2d(p.x * 2.0, p.y * 2.0))
		m = maxf(m, 1.0 - q.length() / rr)
	return m

## One rock mass: c centre, r0 its top's radius, hm its height, in the
## bird's style. open: 1 where it must stay clear (the cave side).
func _mass(p: Vector2, c: Vector2, r0: float, hm: float, rg: float, open: float) -> float:
	var d := p.distance_to(c)
	var S := spire_scale
	match spire_bird:
		"zapdos":
			# Ridges and gullies falling from a ragged crest.
			var to := (p - c) / maxf(d, 0.001)
			var reach := r0 * 0.9 + 22.0 * S * (0.45 + 1.1 * (_spire_noise.get_noise_2d(to.x * 40.0 + c.x, to.y * 40.0) * 0.5 + 0.5))
			if d < r0: return hm * (0.85 + 0.3 * rg)
			var x := (d - r0) / reach
			if x >= 1.0: return -9.0
			# Steep, then a ragged skirt: buttresses and gullies.
			return hm * pow(1.0 - x, 1.5) * (0.55 + 0.65 * rg) * (1.0 - open)
		"articuno":
			# Glacier tiers stepping up to the top, sheer faces between.
			var to := (p - c) / maxf(d, 0.001)
			var h := -9.0
			var steps := [[r0 + 34.0 * S, 0.1], [r0 + 25.0 * S, 0.3], [r0 + 17.0 * S, 0.52], [r0 + 9.0 * S, 0.76], [r0, 1.0]]
			for t in steps:
				# Each shelf leans its own way and has a ragged, lobed edge.
				var lean := Vector2.from_angle(float(t[1]) * 37.0 + c.x) * float(t[0]) * 0.22
				var q := p - lean * (1.0 - float(t[1]))
				var dq := q.distance_to(c)
				var tq := (q - c) / maxf(dq, 0.001)
				var tr: float = t[0] * (1.0 + 0.22 * _spire_noise.get_noise_2d(tq.x * 11.0 + t[1] * 50.0, tq.y * 11.0 + c.y))
				d = dq
				if d < tr + 0.6:
					var th: float = hm * float(t[1]) + 0.6 * (rg - 0.5)
					th = lerpf(th, 0.6, open)
					h = maxf(h, lerpf(th, -3.0, smoothstep(tr - 0.2, tr + 0.6, d)))
			return h
		_:
			# Moltres: a broad jagged cone.
			var base := r0 + r0 * 0.3 + 26.0 * S
			if d >= base: return -9.0
			if d < r0: return hm * 0.95 - 3.0 * smoothstep(r0 * 0.85, r0 * 0.4, d)   # a vent's crater
			var x := (d - r0) / (base - r0)
			return lerpf(hm * pow(1.0 - x, 1.7) * (0.82 + 0.3 * rg), -9.0, open)

## Ground height of the landmark island (metres): its own coast and low
## rocky ground, the summit core, the rock masses and peaks.
func _spire_h(p: Vector2) -> float:
	var h := _spire_core(p)
	if spire_isle.is_empty(): return h
	var d := p.distance_to(spire)
	var to := (p - spire) / maxf(d, 0.001)
	var open := smoothstep(0.75, 0.92, to.dot(spire_land)) * smoothstep(60.0 * spire_scale, 40.0 * spire_scale, d)   # the cave side
	var rg := _ridge.get_noise_2d(p.x, p.y) * 0.5 + 0.5      # ridged 0..1
	if spire_bird == "zapdos": rg = _ridge.get_noise_2d(p.x * 0.45, p.y * 0.45) * 0.5 + 0.5   # broad ridges, not busy spikes
	var nz := _spire_noise.get_noise_2d(p.x, p.y)
	# The island itself: beach, then low ground rising in rocky swells.
	var m := _spire_isle_m(p)
	var isle := lerpf(-3.0, 0.55 + 0.1 * nz, smoothstep(-0.05, 0.06, m))
	if m > 0.06: isle += 2.6 * smoothstep(0.06, 0.6, m) * (0.35 + 0.65 * rg) * (1.0 - open)
	h = maxf(h, isle)
	var main_h: float = {"zapdos": 31.0, "articuno": 24.0, "moltres": 25.0}[spire_bird]
	if d > spire_r - 0.5: h = maxf(h, _mass(p, spire, spire_r, main_h, rg, open))
	for ms in spire_massifs:
		h = maxf(h, _mass(p, ms[0], ms[1], ms[2], rg, 0.0))
	if spire_bird == "moltres":
		# Lava gullies down the main cone, and a crown of black peaks round
		# the crater.
		for lf in spire_lava:
			var lc: Vector2 = lf[0]
			var ldir := Vector2.from_angle(float(lf[1]))
			var along := (p - lc).dot(ldir)
			if along < float(lf[2]) + 0.5: continue
			var ad := absf(ldir.cross(p - lc) - lava_wobble(lf, along))
			if h > 0.6: h -= 1.6 * smoothstep(2.8, 0.6, ad)
		if d > spire_r - 1.0 and d < spire_r + 3.5:
			h = maxf(h, 26.0 + 5.0 * pow(rg, 1.5) * smoothstep(spire_r - 1.0, spire_r + 0.5, d) * smoothstep(spire_r + 3.5, spire_r + 1.5, d))
	# Lava pool basins: a flat floor and a low rim, so none spills downhill.
	for q in spire_pools:
		var qd := p.distance_to(q[0])
		if qd > float(q[1]) * 1.3 + 3.0: continue
		var qr := pool_r(q, (p - q[0]).angle())
		var fl: float = q[2]
		if qd < qr: h = fl
		elif qd < qr + 1.0: h = fl + 0.7
		elif qd < qr + 3.0: h = lerpf(fl + 0.7, h, smoothstep(qr + 1.0, qr + 3.0, qd))
	# Peaks and sea stacks: sharp cones, ragged by the ridge noise.
	for q in spire_peaks:
		var qd := p.distance_to(q[0])
		var qr: float = q[1] * (1.0 + 0.25 * nz)
		if qd < qr:
			var x := qd / qr
			h = maxf(h, float(q[2]) * pow(1.0 - x, 0.85 if spire_bird != "articuno" else 0.5) * (0.8 + 0.35 * rg))
	return h

func _spire_core(p: Vector2) -> float:
	var nz := _spire_noise.get_noise_2d(p.x, p.y)
	var d := p.distance_to(spire)
	var rc := spire_r * (1.0 + 0.16 * nz)
	var h := -3.0   # the island round it is _spire_h's
	for f in _floes:
		var fd: float = p.distance_to(f[0]) / (float(f[1]) * (1.0 + 0.25 * nz))
		if fd < 1.2: h = maxf(h, lerpf(0.4, -3.0, smoothstep(0.85, 1.15, fd)))
	if spire_bird == "moltres":
		# A steep cone, crater rim at 26 m round a flat ash floor at 23 m.
		var base := rc + 11.0 * (1.0 + 0.1 * nz)
		if d < base:
			var cone := lerpf(26.0, 0.6, pow(clampf((d - rc) / (base - rc), 0.0, 1.0), 0.8))
			if d < rc: cone = lerpf(23.0, 26.0, smoothstep(rc - 2.5, rc - 0.5, d))
			h = maxf(h, cone)
		return h
	if d < rc + 0.8:
		var top := (SPIRE_TOP if spire_bird == "articuno" else 34.0) + 0.12 * nz
		# Storm Peak: a jagged crown of rock round a flat summit.
		if spire_bird == "zapdos" and d > 6.5: top += 2.8 * absf(_spire_noise.get_noise_2d(p.x * 3.0, p.y * 3.0)) * smoothstep(6.5, 7.5, d)
		h = lerpf(top, h, smoothstep(rc - 0.15, rc + 0.8, d))
	return h

## Coarse heights after the terraces, or the fine ones (the shape is its
## own, not terraced).
func _spire_shape(fine: bool) -> void:
	if spire.x < 0: return
	if not fine:
		var win := int(SPIRE_WIN * spire_scale)
		for j in range(maxi(1, int(spire.y) - win), mini(SIZE - 1, int(spire.y) + win + 1)):
			for i in range(maxi(1, int(spire.x) - win), mini(SIZE - 1, int(spire.x) + win + 1)):
				var k := j * SIZE + i
				if zone[k] != ZONE.SPIRE: continue
				heights[k] = _spire_h(Vector2(i, j))
				roll[k] = 0.0
		return
	var fw := int(SPIRE_WIN * spire_scale)
	for fj in range(maxi(1, int(spire.y) - fw) * FINE, mini(SIZE - 1, int(spire.y) + fw + 1) * FINE):
		for fi in range(maxi(1, int(spire.x) - fw) * FINE, mini(SIZE - 1, int(spire.x) + fw + 1) * FINE):
			var p := Vector2(fi, fj) / float(FINE)
			if zone[int(p.y) * SIZE + int(p.x)] != ZONE.SPIRE: continue
			fine_heights[fj * FS + fi] = _spire_h(p)

## The spire's two mouths, one cave: at the foot facing the nearest land,
## and a ramp down from the summit. The nest sits to one side up top.
func _spire_mouths() -> void:
	var to_land := spire_land
	var d := Vector2i(signi(int(round(to_land.x))), 0) if absf(to_land.x) > absf(to_land.y) else Vector2i(0, signi(int(round(to_land.y))))
	if d == Vector2i.ZERO: d = Vector2i(0, 1)
	# Foot of the face: the first low cell out from the centre.
	var foot := Vector2i(spire)
	for t in range(0, 30):
		var q := Vector2i(spire) + d * t
		if heights[q.y * SIZE + q.x] < 0.9:
			foot = q
			break
	var sys := 1000
	var kind: int = {"articuno": Cave.KIND.ICE, "zapdos": Cave.KIND.STORM, "moltres": Cave.KIND.MAGMA}[spire_bird]
	caves.append(foot)
	cave_dirs.append(d)
	cave_ground.append(false)
	cave_kinds.append(kind)
	cave_sys.append(sys)
	var top := Vector2i(spire) + d * 2
	caves.append(top)
	cave_dirs.append(d)
	cave_ground.append(true)
	cave_kinds.append(kind)
	cave_sys.append(sys)
	var side := Vector2(-d.y, d.x)
	spire_nest = spire + side * 5.5

# --- Walkable slopes --------------------------------------------------------

const SLOPE_GAP := 30.0     # metres between worn slopes along the cliffs
const SLOPE_GRADE := 0.55   # rise per metre (about 29 degrees; the player walks up to 42)
var slopes: Array = []      # [top Vector2, foot Vector2] per slope

## Worn slopes up the terrace cliffs: every SLOPE_GAP metres or so a cliff
## gets a gully worn down its face, so every terrace has a way up nearby.
func _slopes() -> void:
	slopes.clear()
	var r := RandomNumberGenerator.new()
	r.seed = hash(seed_value) + 77
	var cands := PackedInt32Array()
	for j in range(8, SIZE - 8, 2):
		for i in range(8, SIZE - 8, 2):
			var k := j * SIZE + i
			if water_kind[k] != 0 or heights[k] < 0.6 or zone[k] == ZONE.SPIRE: continue
			if heights[k] - minf(minf(heights[k + 2], heights[k - 2]), minf(heights[k + 2 * SIZE], heights[k - 2 * SIZE])) >= 1.5:
				cands.append(k)
	# Random order, then keep sites far enough apart (16 m buckets).
	for a in range(cands.size() - 1, 0, -1):
		var b := r.randi_range(0, a)
		var tmp := cands[a]; cands[a] = cands[b]; cands[b] = tmp
	var taken := {}
	for k in cands:
		var i := k % SIZE
		var j := k / SIZE
		var bx := i / 16
		var by := j / 16
		var near := false
		for dy in range(-2, 3):
			for dx in range(-2, 3):
				for p in taken.get(Vector2i(bx + dx, by + dy), []):
					if p.distance_to(Vector2(i, j)) < SLOPE_GAP: near = true
		if near: continue
		var sl := _slope_at(i, j)
		if sl.is_empty(): continue
		taken[Vector2i(bx, by)] = taken.get(Vector2i(bx, by), []) + [Vector2(i, j)]
		slopes.append(sl)
		_cut_slope(sl[0], sl[1], sl[2], sl[3])

## The way down from a lip cell: [top, foot, top height, foot height] or [].
func _slope_at(i: int, j: int) -> Array:
	var h0 := heights[j * SIZE + i]
	# Downhill: the lowest of 16 directions 3 m out.
	var best := Vector2.ZERO
	var low := h0
	for a in 16:
		var d := Vector2.from_angle(a * TAU / 16.0)
		var q := Vector2(i, j) + d * 3.0
		var hq := _h_at(q)
		if hq < low: low = hq; best = d
	if best == Vector2.ZERO: return []
	# Back onto the upper flat and out to the foot.
	var top := Vector2(i, j)
	for n in 6:
		var q := top - best
		if _h_at(q) < _h_at(top) + 0.25 and _h_at(q) > _h_at(top) - 0.25: top = q
		else: break
	var foot := Vector2(i, j)
	for n in 16:
		var q := foot + best
		if _h_at(q) < _h_at(foot) - 0.08: foot = q
		else: break
	var ht := _h_at(top)
	var hf := _h_at(foot)
	var drop := ht - hf
	if drop < 1.2 or drop > 10.0: return []
	# The worn slope runs drop / SLOPE_GRADE metres, centred on the cliff.
	var run := top.distance_to(foot)
	var extra := maxf(drop / SLOPE_GRADE - run, 0.0) * 0.5
	top -= best * extra
	foot += best * extra
	ht = _h_at(top)
	hf = _h_at(foot)
	if ht - hf < 1.0 or (ht - hf) / top.distance_to(foot) > 0.7: return []
	# Dry, on the island, nothing in the way.
	var len := top.distance_to(foot)
	for n in int(len) + 3:
		var c := top + best * (n - 1.0)
		for side in [-3.0, 0.0, 3.0]:
			var q: Vector2 = c + Vector2(-best.y, best.x) * side
			var qi := int(round(q.x))
			var qj := int(round(q.y))
			if qi < 2 or qj < 2 or qi >= SIZE - 2 or qj >= SIZE - 2: return []
			var k := qj * SIZE + qi
			if water_kind[k] != 0 or heights[k] < 0.3: return []
	return [top, foot, ht, hf]

func _h_at(p: Vector2) -> float:
	return heights[clampi(int(round(p.y)), 0, SIZE - 1) * SIZE + clampi(int(round(p.x)), 0, SIZE - 1)]

## Lay the slope into the drawn heights: an even grade (eased at both ends)
## 2.6 m wide, blending out to the ground either side.
func _cut_slope(top: Vector2, foot: Vector2, ht: float, hf: float) -> void:
	var d := (foot - top).normalized()
	var side := Vector2(-d.y, d.x)
	var len := top.distance_to(foot)
	var lo := Vector2(minf(top.x, foot.x), minf(top.y, foot.y)) - Vector2(4, 4)
	var hi := Vector2(maxf(top.x, foot.x), maxf(top.y, foot.y)) + Vector2(4, 4)
	for fj in range(maxi(0, int(lo.y * FINE)), mini(FS, int(hi.y * FINE) + 1)):
		for fi in range(maxi(0, int(lo.x * FINE)), mini(FS, int(hi.x * FINE) + 1)):
			var p := Vector2(fi, fj) / float(FINE)
			var t := (p - top).dot(d)
			var s := absf((p - top).dot(side))
			if t < -1.0 or t > len + 1.0 or s > 2.6: continue
			var u := clampf(t / len, 0.0, 1.0)
			var y := lerpf(ht, hf, lerpf(u, u * u * (3.0 - 2.0 * u), 0.4))
			var w := (1.0 - smoothstep(1.3, 2.6, s)) * (1.0 - smoothstep(len, len + 1.0, t)) * (1.0 - smoothstep(0.0, 1.0, -t))
			var fk := fj * FS + fi
			if fine_water[fk] > NO_WATER + 1.0: continue
			fine_heights[fk] = lerpf(fine_heights[fk], y, w)
	# A worn path up the middle (grass to earth, snow to rock), so a slope
	# reads from a distance.
	var wear := {G.MEADOW: G.DIRT, G.TALL: G.DIRT, G.SAVANNA: G.DIRT, G.ALPINE: G.DIRT, G.TAIGA: G.DIRT,
		G.HAUNTED: G.DIRT, G.SWAMP_GRASS: G.SWAMP_MUD, G.SNOW: G.FLOOR}
	for j in range(maxi(0, int(lo.y)), mini(SIZE, int(hi.y) + 1)):
		for i in range(maxi(0, int(lo.x)), mini(SIZE, int(hi.x) + 1)):
			var v := Vector2(i, j) - top
			var t := v.dot(d)
			if t < -0.5 or t > len + 0.5 or absf(v.dot(side)) > 0.75: continue
			var gk := j * SIZE + i
			if wear.has(ground_id[gk]): ground_id[gk] = wear[ground_id[gk]]
	# Coarse heights follow (spawn, caves and placement read them).
	for j in range(maxi(0, int(lo.y)), mini(SIZE, int(hi.y) + 1)):
		for i in range(maxi(0, int(lo.x)), mini(SIZE, int(hi.x) + 1)):
			heights[j * SIZE + i] = fine_heights[j * FINE * FS + i * FINE]

func _pick_spawn() -> void:
	var main := centers[0] + Vector2(SIZE, SIZE) * 0.5
	spawn = main
	# Strict first; looser if the island has no such ground (an arc island
	# fell back to its centre, inside the volcano's lava).
	# Never on a patch you can't walk out of (an islet in a deep inlet, a
	# ledge ringed by cliffs): ban it and look again.
	var banned := {}
	# Never on a legendary bird's spire (its top is flat open ground).
	if spire.x >= 0:
		var rr := int(spire_reach + 12.0)
		for j in range(int(spire.y) - rr, int(spire.y) + rr + 1):
			for i in range(int(spire.x) - rr, int(spire.x) + rr + 1):
				if i >= 0 and j >= 0 and i < SIZE and j < SIZE and Vector2(i, j).distance_to(spire) <= rr: banned[j * SIZE + i] = true
	var best_pick := spawn
	var best_room := -1
	for pass_ in [[0.4, 0.9, 0.3], [0.3, 3.0, 0.6], [0.2, LEVELS, 1.2]]:
		for tries in 6:
			if not _spawn_pass(main, pass_[0], pass_[1], pass_[2], banned): break
			var room := _walk_room(spawn, 4000)
			if room.size() >= 4000: return
			if room.size() > best_room:
				best_room = room.size()
				best_pick = spawn
			for k in room: banned[k] = true
	# Nothing roomy: the roomiest pick found.
	spawn = best_pick

## Cells reachable on foot and back from p (1 m steps, rise 0.9 m at most,
## wading 0.6 m deep at most), up to limit.
func _walk_room(p: Vector2, limit: int) -> Array:
	var st := int(p.y) * SIZE + int(p.x)
	var seen := {st: true}
	var q := [st]
	var at := 0
	while at < q.size() and q.size() < limit:
		var k: int = q[at]
		at += 1
		var i := k % SIZE
		for o in [1, -1, SIZE, -SIZE]:
			var m: int = k + o
			if m < 0 or m >= SIZE * SIZE or seen.has(m): continue
			if (o == 1 and i == SIZE - 1) or (o == -1 and i == 0): continue
			var mx := float(m % SIZE)
			var mz := float(m / SIZE)
			if absf(height_at(mx, mz) - height_at(float(i), float(k / SIZE))) > 0.9: continue
			if water_depth(mx, mz) > 0.6: continue
			# Half way too (a 0.5 m sea channel between two cells).
			if water_depth((mx + i) * 0.5, (mz + k / SIZE) * 0.5) > 0.6: continue
			seen[m] = true
			q.append(m)
	return q

func _spawn_pass(main: Vector2, lo: float, hi: float, tol: float, banned := {}) -> bool:
	var best := INF
	for j in range(8, SIZE - 8):
		for i in range(8, SIZE - 8):
			var k := j * SIZE + i
			var h := levels[k]
			if h < lo or h > hi or water_kind[k] != 0 or heights[k] < 0.2 or banned.has(k) or zone[k] == ZONE.SPIRE:
				continue
			var d := Vector2(i, j).distance_to(main)
			if d >= best: continue
			# Open, flat ground all round (not a pit or a ledge).
			var flat := true
			for dj in range(-4, 5, 2):
				for di in range(-4, 5, 2):
					var kk := k + dj * SIZE + di
					if absf(heights[kk] - heights[k]) > tol or water_kind[kk] != 0:
						flat = false
			# Well clear of lava (the crater bowl round a pool).
			if flat:
				for dj in range(-40, 41, 8):
					for di in range(-40, 41, 8):
						var lk := clampi(j + dj, 0, SIZE - 1) * SIZE + clampi(i + di, 0, SIZE - 1)
						if water_kind[lk] == 4: flat = false
			if flat:
				best = d
				spawn = Vector2(i, j)
	return best < INF

## Lowest of the four ground samples round a point: anything below this is
## under the island.
func height_min(x: float, z: float) -> float:
	if fine_heights.is_empty():
		var i := clampi(int(x), 0, SIZE - 2)
		var j := clampi(int(z), 0, SIZE - 2)
		var k := j * SIZE + i
		return minf(minf(heights[k], heights[k + 1]), minf(heights[k + SIZE], heights[k + SIZE + 1]))
	var fi := clampi(int(x * FINE), 0, FS - 2)
	var fj := clampi(int(z * FINE), 0, FS - 2)
	var f := fj * FS + fi
	return minf(minf(fine_heights[f], fine_heights[f + 1]), minf(fine_heights[f + FS], fine_heights[f + FS + 1]))

## Ground height as drawn: the render mesh's 0.5 m samples (the coarse 1 m
## heights differ from it at cliffs, which let the player sink into them).
func height_at(x: float, z: float) -> float:
	if fine_heights.is_empty():
		return heights[clampi(int(round(z)), 0, SIZE - 1) * SIZE + clampi(int(round(x)), 0, SIZE - 1)]
	var fx := clampf(x * FINE, 0.0, FS - 1.001)
	var fz := clampf(z * FINE, 0.0, FS - 1.001)
	var fi := int(fx)
	var fj := int(fz)
	var tx := fx - fi
	var tz := fz - fj
	var f := fj * FS + fi
	# Same triangle split as TerrainBuilder: along the flatter diagonal.
	var h0 := fine_heights[f]
	var h1 := fine_heights[f + 1]
	var h2 := fine_heights[f + FS]
	var h3 := fine_heights[f + FS + 1]
	if absf(h0 - h3) <= absf(h1 - h2):
		if tx >= tz: return h0 + (h1 - h0) * tx + (h3 - h1) * tz
		return h0 + (h3 - h2) * tx + (h2 - h0) * tz
	if tx + tz <= 1.0: return h0 + (h1 - h0) * tx + (h2 - h0) * tz
	return h3 + (h2 - h3) * (1.0 - tx) + (h1 - h3) * (1.0 - tz)

## Depth of water at a point (0 on dry ground; deep beyond the map).
func water_depth(x: float, z: float) -> float:
	# Past the edge the open sea goes on (to the next island).
	if x < 0 or z < 0 or x > SIZE - 1 or z > SIZE - 1:
		var e := clampi(int(round(z)), 0, SIZE - 1) * SIZE + clampi(int(round(x)), 0, SIZE - 1)
		return maxf(0.0, tide - heights[e]) if water_kind[e] == 1 else 0.0
	var k := clampi(int(round(z)), 0, SIZE - 1) * SIZE + clampi(int(round(x)), 0, SIZE - 1)
	if water_kind[k] == 0: return 0.0
	if water_kind[k] == 4: return 99.0   # lava
	return maxf(0.0, surface_at(x, z) - height_at(x, z))

## The water's own surface here (sea: the tide; lake or river: its level),
## or the ground where dry. (Ground + water_depth mixed the fine ground
## with the coarse depth: at some shores it jumped a metre between steps
## and the player was stopped as if at a waterfall.)
func surface_at(x: float, z: float) -> float:
	var g := height_at(x, z)
	if x < 0 or z < 0 or x > SIZE - 1 or z > SIZE - 1: return maxf(g, tide)
	var k := clampi(int(round(z)), 0, SIZE - 1) * SIZE + clampi(int(round(x)), 0, SIZE - 1)
	if t2:
		# v2: the water as drawn (rivers, mouths and lakes all live in the
		# fine grid now).
		var fw := fine_water[clampi(int(round(z * FINE)), 0, FS - 1) * FS + clampi(int(round(x * FINE)), 0, FS - 1)]
		if fw > NO_WATER + 1.0: return maxf(g, fw)
		if int(water_kind[k]) == 1: return maxf(g, tide + water[k])
		return g
	match int(water_kind[k]):
		1: return maxf(g, tide + water[k])
		2, 3: return maxf(g, water[k])
	return g

## Ground kind for props: "" none.
func ground_at(k: int) -> String:
	if water_kind[k] != 0 or (carve[k] > 0.05 and not t2): return ""
	var h := levels[k]
	if h < 0.0: return ""
	if h < 0.3: return "beach" if temp[k] > 0.5 else ""
	var t := temp[k] - heights[k] * LAPSE
	var m := moist[k]
	if t < 0.25: return "cold"
	if m > 0.58: return "forest"
	if t > 0.6 and m < 0.38: return "desert"
	return "grass"
