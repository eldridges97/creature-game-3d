class_name Houses
extends Node3D
## House building from the 2D build in 3D: walls, doors, windows and roofs
## in each style snap to the metre grid; step under a roof and the roofs
## lift away so you can see inside (the 3D world's interiors). Furniture
## stands where you put it.

const WALL_H := 2.4
const STYLES := ["SAVANNA", "TUNDRA", "DESERT", "LAKE", "STILT", "SNOW"]
const FURNITURE := {"BED": "house_bed1", "CLOCK": "house_clock1", "COUCH": "house_couch1", "COUCH 2": "house_couch1",
	"COUCH 3": "house_couch1", "COUCH 4": "house_couch1", "COUCH 5": "house_couch1", "PLANT": "house_plant1", "PLANT 2": "house_plant1",
	"SHELF": "house_shelf1", "STOOL": "house_stool1", "TABLE": "house_table1_default", "TRASH CAN": "house_trashcan1",
	"VANITY": "house_vanity1", "VANITY 2": "house_vanity1", "DRESSER": "house_shelf1", "PICHU DOLL": "house_plushpichu",
	"DUSKULL DOLL": "house_plushduskull", "SKITTY DOLL": "house_plushskitty", "JIGGLYPUFF DOLL": "house_plushjigglypuff",
	"CHIMNEY": "chimney1", "INDOOR WINDOW 1": "house_window1", "INDOOR WINDOW 2": "house_window1"}
const FLAT := ["FLOOR", "CARPET 1", "CARPET 2", "CARPET 3", "CARPET 4", "CARPET 5", "CARPET 6", "CARPET 7", "CARPET 8"]

var main: Node
var roofs := Node3D.new()
var cells := {}         # Vector2i -> piece name
var mats := {}
var walls := {}        # Vector2i -> wall meshes (hidden when they block the view inside)
var stubs := {}        # Vector2i -> short wall base shown while the wall is hidden

func _ready() -> void:
	add_child(roofs)

static func handles(name: String) -> bool:
	if name in FURNITURE or name in FLAT: return true
	if name in ["WALL", "ROOF", "DOOR", "WINDOW", "INTERIOR WALL"]: return true
	for s in STYLES:
		if name.begins_with(s + " "): return true
	return false

func _mat(path: String) -> StandardMaterial3D:
	if mats.has(path): return mats[path]
	var m := StandardMaterial3D.new()
	m.albedo_texture = load(path)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.roughness = 1.0
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.texture_repeat = true
	mats[path] = m
	return m

## Style (lower case, "default" for wood) and piece of a build name.
static func split(name: String) -> Array:
	var style := "default"
	var piece := name
	for s in STYLES:
		if name.begins_with(s + " "):
			style = s.to_lower()
			piece = name.trim_prefix(s + " ")
	if name == "INTERIOR WALL": piece = "WALL"
	return [style, piece]

var kit := BuildKit.new()
var wall_kind := {}     # Vector2i -> [style, piece] for walls, windows, doors
var wall_base := {}     # Vector2i -> ground y
var roof_regions: Array = []   # [cells, MeshInstance3D]
var meshes := {}        # key -> ArrayMesh (shared pieces)

const DIRS := [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)]   # E S W N
const PITCH := {"default": 0.85, "savanna": 1.0, "tundra": 0.75, "desert": 0.35, "lake": 1.25, "stilt": 1.0, "snow": 1.2}
const FURN_KIT := {"BED": "bed", "CLOCK": "clock", "COUCH": "couch", "COUCH 2": "couch", "COUCH 3": "couch", "COUCH 4": "couch", "COUCH 5": "couch",
	"PLANT": "plant", "PLANT 2": "plant", "SHELF": "shelf", "STOOL": "stool", "TABLE": "table", "TRASH CAN": "trash", "VANITY": "vanity",
	"VANITY 2": "vanity", "DRESSER": "dresser", "CHIMNEY": "chimney", "INDOOR WINDOW 1": "window", "INDOOR WINDOW 2": "window"}
## Plank houses get the plank take of each piece, log houses the log one,
## mud, reed and adobe houses the woven / clay / stone one.
const TAKE := {"default": 0, "stilt": 0, "tundra": 1, "snow": 1, "savanna": 2, "desert": 2, "lake": 2}
const CLOTH := ["red", "blue", "green", "gold", "cream", "fur", "straw", "red"]

func place(name: String, at: Vector3) -> bool:
	var cell := Vector2i(floori(at.x), floori(at.z))
	if cells.has(cell) and not name in FLAT: return false
	var base: float = main.ground_y(cell.x + 0.5, cell.y + 0.5)
	var c := Vector3(cell.x + 0.5, base, cell.y + 0.5)
	var sp := split(name)
	var style: String = sp[0]
	var piece: String = sp[1]
	match piece:
		"WALL", "WINDOW", "DOOR":
			wall_kind[cell] = [style, piece]
			wall_base[cell] = base
			_wall_mesh(cell)
			for d in DIRS:
				if wall_kind.has(cell + d): _wall_mesh(cell + d)
			if piece != "DOOR": _solid(c + Vector3(0, WALL_H * 0.5, 0), Vector3(1, WALL_H, 1))
		"ROOF":
			cells[cell] = name
			_roofs_rebuild(cell)
			return true
		_:
			if name in FLAT:
				var fm: ArrayMesh
				if name == "FLOOR":
					fm = _shared("floor", func(r): kit.box(r, Vector3(0, 0.02, 0), Vector3(1.0, 0.04, 1.0), kit.mat("freshwood", 0, Vector3.RIGHT)))
				else:
					var n := int(name.trim_prefix("CARPET ")) - 1
					var v: int = TAKE[_near_style(cell)]
					fm = _shared("carpet%d:%d" % [n, v], func(r):
						kit.carpet_col = CLOTH[n % CLOTH.size()]
						kit.f_carpet(r, v)
						for ch in r.get_children(): ch.scale *= 0.55)
				var mi := MeshInstance3D.new()
				mi.mesh = fm
				mi.position = c + Vector3(0, 0.01, 0)
				add_child(mi)
				return true
			if FURN_KIT.has(name):
				var v: int = TAKE[_near_style(cell)]
				if name in ["PLANT 2", "VANITY 2", "INDOOR WINDOW 2"]: v = (v + 1) % 3
				var col: String = ["red", "blue", "green", "gold", "cream"][maxi(0, int(name.trim_prefix("COUCH ")) - 1) if name.begins_with("COUCH ") else 0]
				var item: String = FURN_KIT[name]
				var m := _shared("f:%s:%d:%s" % [item, v, col], func(r):
					kit.couch_col = col
					kit.chimney_base = false
					kit.window_back = false
					kit.call("f_" + item, r, v))
				var mi := MeshInstance3D.new()
				mi.mesh = m
				var sc := 0.7 if item in ["couch", "bed"] else 0.85
				mi.scale = Vector3.ONE * sc
				mi.position = c + (Vector3(0, WALL_H + 0.4, 0) if name == "CHIMNEY" else Vector3.ZERO)
				add_child(mi)
				if name in ["BED", "SHELF", "TABLE", "VANITY", "VANITY 2", "DRESSER", "COUCH", "COUCH 2", "COUCH 3", "COUCH 4", "COUCH 5"]:
					_solid(c + Vector3(0, 0.5, 0), Vector3(0.9, 1.0, 0.9))
			else:
				# The old dolls (no longer made): their sprites, for old saves.
				var t: Texture2D = load("res://assets/house/%s.png" % FURNITURE[name])
				var quad := QuadMesh.new()
				quad.size = Vector2(t.get_width(), t.get_height()) * Flora.PX
				quad.center_offset = Vector3(0, quad.size.y * 0.5, 0)
				var mi := MeshInstance3D.new()
				mi.mesh = quad
				var m := ShaderMaterial.new()
				m.shader = load("res://shaders/sprite.gdshader")
				m.set_shader_parameter("tex", t)
				mi.material_override = m
				mi.position = c
				add_child(mi)
	cells[cell] = name
	return true

func _shared(key: String, f: Callable) -> ArrayMesh:
	if not meshes.has(key):
		kit.rng.seed = hash(key)
		kit.fresh = true
		kit.indoor = key.begins_with("f:") or key.begins_with("carpet") or key == "floor"
		meshes[key] = kit.make(f)
	return meshes[key]

## The style of the nearest wall (furniture matches its house).
func _near_style(cell: Vector2i) -> String:
	var best := "default"
	var bd := 99
	for k in wall_kind:
		var d: int = absi(k.x - cell.x) + absi(k.y - cell.y)
		if d < bd and d <= 8:
			bd = d
			best = wall_kind[k][0]
	return best

## A wall cell joins the walls beside it: half-runs from the middle toward
## each neighbour (a post where they meet), or one straight run.
func _wall_mesh(cell: Vector2i) -> void:
	var style: String = wall_kind[cell][0]
	var piece: String = wall_kind[cell][1]
	var mask := 0
	for i in 4:
		if wall_kind.has(cell + DIRS[i]): mask |= 1 << i
	var key := "w:%s:%s:%d:%d" % [style, piece, mask, absi(hash(cell)) % 3]
	var full := _shared(key, func(r): _wall_parts(r, style, piece, mask, WALL_H))
	var stub := _shared(key + ":stub", func(r): _wall_parts(r, style, "WALL" if piece != "DOOR" else "DOOR", mask, 0.3))
	if walls.has(cell):
		for mi in walls[cell]:
			if is_instance_valid(mi): mi.queue_free()
		if stubs.has(cell) and is_instance_valid(stubs[cell]): stubs[cell].queue_free()
	var at := Vector3(cell.x + 0.5, wall_base[cell], cell.y + 0.5)
	var a := MeshInstance3D.new()
	a.mesh = full
	a.position = at
	add_child(a)
	var b := MeshInstance3D.new()
	b.mesh = stub
	b.position = at
	b.visible = false
	add_child(b)
	walls[cell] = [a]
	stubs[cell] = b

func _wall_parts(r: Node3D, style: String, piece: String, mask: int, top: float) -> void:
	var along_x := (mask & 5) != 0 or (mask & 10) == 0
	if piece != "WALL" or mask in [0, 5, 10]:
		var f := kit.side(r, Vector3(0, 0, 0), 0.0 if along_x else 90.0)
		var holes: Array = []
		if piece == "DOOR": holes = [[-0.38, 0.38, 0.0, minf(1.95, top)]]
		elif piece == "WINDOW" and top > 1.0: holes = [[-0.3, 0.3, 1.0, 1.6]]
		_run(f, style, -0.5, 0.5, top, holes)
		if piece == "DOOR" and top > 1.0: kit.door(f, Vector3(-0.38, 0.0, 0.05), 0.76, 1.9, -20, "freshwood" if style != "tundra" else "bark")
		if piece == "WINDOW" and top > 1.0:
			kit.box(f, Vector3(0, 1.3, 0), Vector3(0.6, 0.6, 0.03), kit.mat("glass", 6))
			kit.box(f, Vector3(0, 0.98, 0.0), Vector3(0.75, 0.06, 0.2), kit.mat("freshwood", 0, Vector3.RIGHT))
		return
	for i in 4:
		if mask & (1 << i):
			var d: Vector2i = DIRS[i]
			var f := kit.side(r, Vector3.ZERO, rad_to_deg(-atan2(float(d.y), float(d.x))))
			_run(f, style, -0.08, 0.5, top, [])
	if style in ["default", "stilt", "lake"]:
		kit.box(r, Vector3(0, top * 0.5 + 0.03, 0), Vector3(0.14, top + 0.06, 0.14), kit.mat("bark" if style == "lake" else "darkwood"))

## One run of wall from x0 to x1 (frame's +x), facing +z, in the style.
func _run(f: Node3D, style: String, x0: float, x1: float, top: float, holes: Array) -> void:
	match style:
		"savanna": kit.mud_wall(f, x0, x1, top, [] if holes.is_empty() or holes[0][2] > 0.1 else [holes[0][0], holes[0][3], holes[0][1]], "mud")
		"desert": kit.mud_wall(f, x0, x1, top, [] if holes.is_empty() or holes[0][2] > 0.1 else [holes[0][0], holes[0][3], holes[0][1]], "adobe", Color(0.62, 0.36, 0.22))
		"tundra": kit.log_wall(f, x0 + 0.25, x1 - 0.25, top, holes, 0.0)
		"snow": kit.stone_wall(f, x0, x1, top, holes, "stone", 0.0)
		"lake":
			var segs := [[x0, x1]]
			if not holes.is_empty(): segs = [[x0, holes[0][0]], [holes[0][1], x1]]
			for sg in segs:
				if sg[1] - sg[0] > 0.02: kit.box(f, Vector3((sg[0] + sg[1]) * 0.5, top * 0.5, 0), Vector3(sg[1] - sg[0], top, 0.1), kit.mat("reed", 5, Vector3.UP, 0, 0, Color(0.3, 0.22, 0.12)))
			if not holes.is_empty() and holes[0][2] > 0.1:
				kit.box(f, Vector3(0, holes[0][2] * 0.5, 0), Vector3(holes[0][1] - holes[0][0], holes[0][2], 0.1), kit.mat("reed", 5, Vector3.UP, 0, 0, Color(0.3, 0.22, 0.12)))
				kit.box(f, Vector3(0, (holes[0][3] + top) * 0.5, 0), Vector3(holes[0][1] - holes[0][0], top - holes[0][3], 0.1), kit.mat("reed", 5, Vector3.UP, 0, 0, Color(0.3, 0.22, 0.12)))
			if top > 1.0:
				for y in [0.4, 1.5]: kit.cyl(f, Vector3((x0 + x1) * 0.5, y, 0.07), 0.035, x1 - x0, kit.mat("bark"), Vector3(0, 0, 90))
		_: kit.plank_wall(f, x0, x1, top, holes, "freshwood" if style == "default" else "wood")

# ---- roofs: one pitched roof over each patch of joined roof cells ----------

func _roofs_rebuild(cell: Vector2i) -> void:
	# The patch this cell belongs to (joining any it touches) is rebuilt.
	var patch := {}
	var todo: Array[Vector2i] = [cell]
	while not todo.is_empty():
		var c: Vector2i = todo.pop_back()
		if patch.has(c) or not cells.has(c) or not String(cells[c]).ends_with("ROOF"): continue
		patch[c] = true
		for d in DIRS: todo.append(c + d)
	for i in range(roof_regions.size() - 1, -1, -1):
		var rr: Array = roof_regions[i]
		for c in rr[0]:
			if patch.has(c):
				if is_instance_valid(rr[1]): rr[1].queue_free()
				roof_regions.remove_at(i)
				break
	var mi := MeshInstance3D.new()
	mi.mesh = _roof_mesh(patch)
	roofs.add_child(mi)
	roof_regions.append([patch.keys(), mi])

func _roof_mesh(patch: Dictionary) -> ArrayMesh:
	var lo := Vector2i(1 << 30, 1 << 30)
	var hi := -lo
	var by := {}
	var walls_in := false
	for c in patch:
		lo = Vector2i(mini(lo.x, c.x), mini(lo.y, c.y))
		hi = Vector2i(maxi(hi.x, c.x), maxi(hi.y, c.y))
		var st: String = split(cells[c])[0]
		by[st] = by.get(st, 0) + 1
		if wall_kind.has(c): walls_in = true
	var style: String = by.keys()[0]
	for st in by: if by[st] > by[style]: style = st
	var ridge_x := (hi.x - lo.x) >= (hi.y - lo.y)
	var pc := (lo.y + hi.y + 1) * 0.5 if ridge_x else (lo.x + hi.x + 1) * 0.5
	var half := ((hi.y - lo.y + 1) if ridge_x else (hi.x - lo.x + 1)) * 0.5
	var wl := -0.5 if walls_in else 0.5
	var hw := maxf(half + wl, 0.5)
	var rise: float = hw * PITCH.get(style, 0.9)
	var cc := Vector2((lo.x + hi.x + 1) * 0.5, (lo.y + hi.y + 1) * 0.5)
	var base: float = main.ground_y(cc.x, cc.y) + WALL_H + 0.08
	var hgt := func(x: float, z: float) -> float:
		var d := absf((z if ridge_x else x) - pc)
		return base + rise * (1.0 - d / hw)
	var ext := 0.35 + (0.0 if walls_in else 0.5)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var gst := SurfaceTool.new()
	gst.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tri := func(t: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, up: bool) -> void:
		var n := (c - a).cross(b - a)
		if (n.y < 0.0) == up: var tmp := b; b = c; c = tmp
		t.set_normal(-(b - a).cross(c - a).normalized())
		t.add_vertex(a); t.add_vertex(b); t.add_vertex(c)
	for c in patch:
		var x0 := float(c.x); var x1: float = c.x + 1.0; var z0 := float(c.y); var z1: float = c.y + 1.0
		if not patch.has(c + Vector2i(-1, 0)): x0 -= ext
		if not patch.has(c + Vector2i(1, 0)): x1 += ext
		if not patch.has(c + Vector2i(0, -1)): z0 -= ext
		if not patch.has(c + Vector2i(0, 1)): z1 += ext
		# Split at the ridge so the peak stays sharp.
		var cuts := [[x0, x1, z0, z1]]
		if ridge_x and pc > z0 and pc < z1: cuts = [[x0, x1, z0, pc], [x0, x1, pc, z1]]
		elif not ridge_x and pc > x0 and pc < x1: cuts = [[x0, pc, z0, z1], [pc, x1, z0, z1]]
		for q in cuts:
			var p := [Vector3(q[0], 0, q[2]), Vector3(q[1], 0, q[2]), Vector3(q[1], 0, q[3]), Vector3(q[0], 0, q[3])]
			for k in 4: p[k].y = hgt.call(p[k].x, p[k].z)
			var b := []
			for k in 4: b.append(p[k] - Vector3(0, 0.14, 0))
			tri.call(st, p[0], p[1], p[2], true); tri.call(st, p[0], p[2], p[3], true)
			tri.call(st, b[0], b[2], b[1], false); tri.call(st, b[0], b[3], b[2], false)
		# Rim and gable ends on the patch's outer sides.
		for i in 4:
			var d: Vector2i = DIRS[i]
			if patch.has(c + d): continue
			var e0: Vector3; var e1: Vector3
			match i:
				0: e0 = Vector3(x1, 0, z0); e1 = Vector3(x1, 0, z1)
				1: e0 = Vector3(x0, 0, z1); e1 = Vector3(x1, 0, z1)
				2: e0 = Vector3(x0, 0, z0); e1 = Vector3(x0, 0, z1)
				3: e0 = Vector3(x0, 0, z0); e1 = Vector3(x1, 0, z0)
			e0.y = hgt.call(e0.x, e0.z); e1.y = hgt.call(e1.x, e1.z)
			var out := Vector3(d.x, 0, d.y)
			st.set_normal(out)
			for v in [e0, e1, e1 - Vector3(0, 0.14, 0), e0, e1 - Vector3(0, 0.14, 0), e0 - Vector3(0, 0.14, 0)]: st.add_vertex(v)
			# Gable: the end walls (across the ridge) close up to the roof.
			var end := (i == 0 or i == 2) if ridge_x else (i == 1 or i == 3)
			if end:
				var g0 := e0 - out * (ext - wl); var g1 := e1 - out * (ext - wl)
				var along := Vector3(0, 0, 1) if ridge_x else Vector3(1, 0, 0)
				if not patch.has(c + Vector2i(along.x, along.z)): g1 += along * 0.5
				if not patch.has(c - Vector2i(along.x, along.z)): g0 -= along * 0.5
				var y0 := base - 0.1
				var t0: float = hgt.call(g0.x, g0.z) - 0.1; var t1: float = hgt.call(g1.x, g1.z) - 0.1
				if t0 > y0 or t1 > y0:
					gst.set_normal(out)
					var a := Vector3(g0.x, y0, g0.z); var b2 := Vector3(g1.x, y0, g1.z)
					var a2 := Vector3(g0.x, maxf(t0, y0), g0.z); var b3 := Vector3(g1.x, maxf(t1, y0), g1.z)
					for v in [a, b2, b3, a, b3, a2]: gst.add_vertex(v)
					gst.set_normal(-out)
					for v in [a, b3, b2, a, a2, b3]: gst.add_vertex(v)
	var pal: Dictionary = {"default": ["freshwood", 0], "savanna": ["thatch", 3], "tundra": ["turf", 7], "desert": ["oldthatch", 3],
		"lake": ["thatch", 3], "stilt": ["thatch", 3], "snow": ["freshwood", 0]}
	var gpal: Dictionary = {"default": ["freshwood", 0], "savanna": ["mud", 2], "tundra": ["bark", 0], "desert": ["adobe", 2],
		"lake": ["reed", 5], "stilt": ["wood", 0], "snow": ["darkwood", 0]}
	kit.fresh = true
	kit.indoor = false
	var r := Node3D.new()
	var rm := MeshInstance3D.new()
	rm.mesh = st.commit()
	rm.material_override = kit.mat(pal[style][0], pal[style][1], Vector3.ZERO, 0.0, 0.75 if style == "snow" else 0.0)
	r.add_child(rm)
	var gm := MeshInstance3D.new()
	gm.mesh = gst.commit()
	gm.material_override = kit.mat(gpal[style][0], gpal[style][1], Vector3.UP if gpal[style][1] != 0 else Vector3.RIGHT)
	if gm.mesh.get_surface_count() > 0: r.add_child(gm)
	var m := BuildKit.bake(r)
	r.free()
	return m

## A box whose art repeats once per metre across and every 1.2 m up
## (BoxMesh squeezes one picture over all six faces, which looked stripy).
## Sides are surface 0; top and bottom surface 1 (a plain dark cap, so
## wall tops don't repeat the wall art).
static var cap: StandardMaterial3D

static func cube(size: Vector3) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var sides := SurfaceTool.new()
	var tops := SurfaceTool.new()
	sides.begin(Mesh.PRIMITIVE_TRIANGLES)
	tops.begin(Mesh.PRIMITIVE_TRIANGLES)
	var h := size * 0.5
	# normal, right, up for each face
	for f in [[Vector3.BACK, Vector3.RIGHT, Vector3.UP], [Vector3.FORWARD, Vector3.LEFT, Vector3.UP],
			[Vector3.RIGHT, Vector3.FORWARD, Vector3.UP], [Vector3.LEFT, Vector3.BACK, Vector3.UP],
			[Vector3.UP, Vector3.RIGHT, Vector3.FORWARD], [Vector3.DOWN, Vector3.RIGHT, Vector3.BACK]]:
		var n: Vector3 = f[0]
		var r: Vector3 = f[1]
		var u: Vector3 = f[2]
		var c := n * h
		var rw := absf(r.dot(size))
		var uh := absf(u.dot(size))
		var vs := 1.2 if absf(n.y) < 0.5 else 1.0
		var pts := [c - r * rw * 0.5 - u * uh * 0.5, c + r * rw * 0.5 - u * uh * 0.5, c + r * rw * 0.5 + u * uh * 0.5, c - r * rw * 0.5 + u * uh * 0.5]
		var uvs := [Vector2(0, uh / vs), Vector2(rw, uh / vs), Vector2(rw, 0), Vector2(0, 0)]
		var st: SurfaceTool = sides if absf(n.y) < 0.5 else tops
		for q in [0, 2, 1, 0, 3, 2]:
			st.set_normal(n)
			st.set_uv(uvs[q])
			st.add_vertex(pts[q])
	sides.commit(mesh)
	tops.commit(mesh)
	return mesh

static func capped(mi: MeshInstance3D, m: Material, roof := false) -> void:
	mi.material_override = null
	mi.set_surface_override_material(0, m)
	if cap == null:
		cap = StandardMaterial3D.new()
		cap.albedo_color = Color(0.2, 0.18, 0.22)
		cap.roughness = 1.0
	mi.set_surface_override_material(1, m if roof else cap)

func _box(at: Vector3, size: Vector3, m: Material, parent: Node3D) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = cube(size)
	capped(mi, m, parent == roofs)
	mi.position = at
	parent.add_child(mi)
	return mi

func _solid(at: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	cs.shape = box
	body.position = at
	body.add_child(cs)
	add_child(body)

func _process(_d: float) -> void:
	if main == null or main.player == null: return
	var p: Vector3 = main.player.global_position
	var inside := false
	for dz in range(-1, 1):
		var k := Vector2i(floori(p.x), floori(p.z) + dz)
		if cells.has(k) and String(cells[k]).ends_with("ROOF"): inside = true
	roofs.visible = not inside
	# Inside, walls between you and the camera go see-through too.
	var to_cam := Vector3.ZERO
	if inside and main.camera != null:
		to_cam = main.camera.global_position - p
		to_cam.y = 0.0
		to_cam = to_cam.normalized()
	for k in walls:
		var d := Vector3(k.x + 0.5 - p.x, 0.0, k.y + 0.5 - p.z)
		var fade := inside and d.length() < 6.0 and d.dot(to_cam) > 0.25
		for mi in walls[k]:
			if is_instance_valid(mi): mi.visible = not fade
		if stubs.has(k) and is_instance_valid(stubs[k]): stubs[k].visible = fade
