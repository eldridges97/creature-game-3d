class_name Cave
extends RefCounted
## A cave behind a cliff mouth: winding cellular-automaton chambers built as
## blocks (floor, rock walls in the island's cliff strip, low walls on the
## camera side so they never hide you), boulders and stalagmites, crystals
## glowing in the far end. Built far from the island; the lit entrance at
## the bottom leads back out.
## Kinds (old game's caves): rock, deep (bigger, darker), sea (pools of sea
## water), crystal (crystals glowing all through). A cave system has two or
## more lit exits along the bottom, each leading out of its own mouth.

enum KIND { ROCK, DEEP, SEA, CRYSTAL }
const ROUTES := {KIND.ROCK: ["cave_deep1", "cave_rock1"], KIND.DEEP: ["cave_deep1", "cave_deep1"],
	KIND.SEA: ["cave_sea1", "cave_sea1"], KIND.CRYSTAL: ["cave_deep1", "cave_rock1"]}
var W := 44
var H := 36
var kind := KIND.ROCK
var exits: Array[int] = []   # exit columns along the bottom
var pools := PackedByteArray()
const ORIGIN := Vector3(1000, 0, 1000)
const WALL := 3.2
const LOW := 0.7
const PX := 1.5 / 16.0

var root: Node3D
var entry: Vector3      # where you appear
var exit_z: float       # walk below this and you leave (inside the lit exit tile; the wall row behind it stops the player at H - 1.3)
var open_cells: PackedByteArray
var pedestal := Vector3.ZERO

func blocked(x: float, z: float) -> bool:
	var i := int(x - ORIGIN.x)
	var j := int(z - ORIGIN.z)
	if i < 0 or j < 0 or i >= W or j >= H: return true
	return open_cells[j * W + i] == 0

## Exit index the player stands in (below the exit line), or -1.
func exit_at(p: Vector3) -> int:
	if p.z <= exit_z: return -1
	for e in exits.size():
		if absf(p.x - (ORIGIN.x + exits[e] + 0.5)) < 2.5: return e
	return -1

func entry_for(e: int) -> Vector3:
	return ORIGIN + Vector3(exits[e] + 0.5, 0.1, H - 3.0)

## Wild route at a spot: the deep half and the near half.
func route_at(z: float) -> String:
	return ROUTES[kind][0 if z < ORIGIN.z + H * 0.4 else 1]

func in_cave(x: float, z: float) -> bool:
	return absf(x - ORIGIN.x - W * 0.5) <= W * 0.5 and absf(z - ORIGIN.z - H * 0.5) <= H * 0.5

func _init(seed_value: int, strip: int, new_kind := KIND.ROCK, exit_count := 1) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	kind = new_kind
	W = (60 if kind == KIND.DEEP else 44) + 22 * (exit_count - 1)
	H = 46 if kind == KIND.DEEP else 36
	var open := PackedByteArray()
	open.resize(W * H)
	for k in W * H:
		var i := k % W
		var j := k / W
		open[k] = 1 if i > 1 and j > 1 and i < W - 2 and j < H - 2 and rng.randf() > 0.44 else 0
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
			for i in range(x - 1, x + 1):
				open[j * W + i] = 1
	for e in range(1, exits.size()):
		var a := Vector2(exits[e - 1], H - 8)
		var b := Vector2(exits[e], H - 8)
		var mid := Vector2((a.x + b.x) * 0.5 + rng.randf_range(-4, 4), rng.randf_range(5, H * 0.45))
		for leg in [[a, mid], [mid, b]]:
			var p: Vector2 = leg[0]
			var target: Vector2 = leg[1]
			for step in 400:
				if p.distance_to(target) < 1.0: break
				var dir := (target - p).normalized().rotated(rng.randf_range(-0.9, 0.9))
				p += dir
				p.x = clampf(p.x, 2, W - 3); p.y = clampf(p.y, 2, H - 3)
				for dj in range(-1, 1):
					for di in range(-1, 1):
						open[(int(p.y) + dj) * W + int(p.x) + di] = 1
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
			if q >= 0 and q < W * H and open[q] == 1 and dist[q] < 0:
				dist[q] = dist[k] + 1
				if dist[q] > dist[far]: far = q
				queue.append(q)
	var height := PackedFloat32Array()
	height.resize(W * H)
	for k in W * H:
		if dist[k] < 0: open[k] = 0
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
	root = Node3D.new()
	root.position = ORIGIN
	root.add_child(_mesh(open, height, strip, ex, rng))
	root.add_child(_bodies(open, height))
	_decor(open, dist, dist[far], rng, far)
	entry = entry_for(0)
	exit_z = ORIGIN.z + H - 1.6

func _mesh(open: PackedByteArray, height: PackedFloat32Array, strip: int, ex: int, rng: RandomNumberGenerator) -> MeshInstance3D:
	var floors := [SurfaceTool.new(), SurfaceTool.new(), SurfaceTool.new()]
	var walls := SurfaceTool.new()
	var tops := SurfaceTool.new()
	var water := SurfaceTool.new()
	for st in floors + [walls, tops, water]: st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var v0 := strip * 40.0 / 320.0
	var v1 := (strip * 40.0 + 40.0) / 320.0
	for j in H:
		for i in W:
			var k := j * W + i
			var y := height[k]
			if pools[k] == 1:
				_quad(water, Vector3(i, -0.08, j), Vector3(i + 1, -0.08, j), Vector3(i + 1, -0.08, j + 1), Vector3(i, -0.08, j + 1), Vector2(0, 0), Vector2(1, 1))
				continue
			var st: SurfaceTool = tops if y > 0.0 else floors[2 if (i in exits and j == H - 2) else (1 if rng.randf() < 0.2 else 0)]
			_quad(st, Vector3(i, y, j), Vector3(i + 1, y, j), Vector3(i + 1, y, j + 1), Vector3(i, y, j + 1), Vector2(0, 0), Vector2(1, 1))
			# Side faces up to each higher neighbour.
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var ni: int = i + d.x
				var nj: int = j + d.y
				var nh := WALL if ni < 0 or nj < 0 or ni >= W or nj >= H else height[nj * W + ni]
				if nh <= y: continue
				var a: Vector3
				var b: Vector3
				if d.x == 1: a = Vector3(i + 1, 0, j + 1); b = Vector3(i + 1, 0, j)
				elif d.x == -1: a = Vector3(i, 0, j); b = Vector3(i, 0, j + 1)
				elif d.y == 1: a = Vector3(i, 0, j + 1); b = Vector3(i + 1, 0, j + 1)
				else: a = Vector3(i + 1, 0, j); b = Vector3(i, 0, j)
				var u := float(i + j) * 16.0 / 128.0
				var vt := v0 + (v1 - v0) * (1.0 - (nh - y) / WALL) if nh < WALL else v0
				_quad(walls, a + Vector3(0, nh, 0), b + Vector3(0, nh, 0), b + Vector3(0, y, 0), a + Vector3(0, y, 0), Vector2(u, vt), Vector2(u + 0.125, v1))
	var mesh := ArrayMesh.new()
	var mats := [_mat("res://assets/cave/cave1_floor1.png"), _mat("res://assets/cave/cave1_floor2.png"), _mat("res://assets/cave/cave1_entrance1.png"),
		_mat("res://assets/cliff_strips.png"), null]
	var top := _mat("res://assets/cave/cave1_floor2.png")
	top.albedo_color = Color(0.3, 0.26, 0.27)
	top.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mats[4] = top
	# Kind tints: deep caves darker, crystal caves a touch violet, sea caves
	# cool and damp.
	var tint: Color = {KIND.ROCK: Color(1, 1, 1), KIND.DEEP: Color(0.72, 0.7, 0.74), KIND.SEA: Color(0.82, 0.92, 1.0), KIND.CRYSTAL: Color(0.92, 0.84, 1.0)}[kind]
	for n in 2: mats[n].albedo_color = tint
	mats[3].albedo_color = tint
	var wm := StandardMaterial3D.new()
	wm.albedo_color = Color(0.12, 0.38, 0.55, 0.88)
	wm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wm.emission_enabled = true
	wm.emission = Color(0.05, 0.18, 0.28)
	wm.roughness = 0.15
	wm.metallic_specular = 0.8
	mats.append(wm)
	var list := floors + [walls, tops, water]
	for n in list.size():
		var st: SurfaceTool = list[n]
		if n == 5 and pools.count(1) == 0: continue
		st.generate_normals()
		st.commit(mesh)
		mesh.surface_set_material(mesh.get_surface_count() - 1, mats[n])
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	return mi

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
	var solid: Array[Vector3] = []
	var lights := 0
	for k in W * H:
		if open[k] == 0 or dist[k] < 6: continue
		var p := Vector3(k % W + 0.5 + rng.randf_range(-0.2, 0.2), 0, k / W + 0.5 + rng.randf_range(-0.2, 0.2))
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
		if not spots.has(name): spots[name] = []
		spots[name].append(p)
		if name != "cave_rocks1": solid.append(p)
	# The Regi pedestal at the far end.
	pedestal = ORIGIN + Vector3(far_cell % W + 0.5, 0, far_cell / W + 0.5)
	spots["cave1_regipedistal1"] = [pedestal - ORIGIN]
	for name in spots:
		Flora._batch(root, "cave:" + name, spots[name], rng)
	var body := StaticBody3D.new()
	for p in solid:
		var cs := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = 0.35
		cyl.height = 2.0
		cs.shape = cyl
		cs.position = p + Vector3(0, 1, 0)
		body.add_child(cs)
	root.add_child(body)
