class_name Landmarks
extends Node
## The old build's landmarks on islands that have room: the Pokémon Mansion
## (its own route and music; built per biome in one of several sizes and
## layouts; its statue's Mega Gengar is off for now) and Unown ruins
## (pillars round a portal that calls an Unown once a day, broken rooms
## behind it in the biome's stone).
## Also Regigigas, who wakes at a cave pedestal once the three Regi are
## caught.

const L := "res://assets/landmark/"

var main: Node
var root: Node3D
var mansion := Rect2()          # footprint, world metres
var ruins := Rect2()
var statue := Vector3.INF
var portal := Vector3.INF
var roof: Node3D
var faces: Array = []          # hall walls S N E W (hide toward the camera inside)
var kit := BuildKit.new()
const FACE_N := [Vector3(0, 0, 1), Vector3(0, 0, -1), Vector3(1, 0, 0), Vector3(-1, 0, 0)]
var beaten := {}                # boss key -> true (saved)
var unown_day := -1
var rng := RandomNumberGenerator.new()

func _ready() -> void:
	rng.randomize()

func _mat(name: String) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = load(L + name + ".png")
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.texture_repeat = true
	m.roughness = 1.0
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	return m

func _box(at: Vector3, size: Vector3, m: Material, parent: Node3D, solid := true) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = Houses.cube(size)
	Houses.capped(mi, m, parent == roof)
	mi.position = at
	parent.add_child(mi)
	if solid: _body(at, size)

func _body(at: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size
	cs.shape = b
	body.position = at
	body.add_child(cs)
	root.add_child(body)

func _sprite(name: String, at: Vector3, solid := false, stone := "") -> void:
	# 3D model where there is one (all of them now); the sprite otherwise.
	var m3 := Landmarks3D.mesh(name, rng.randi() % 2, stone)
	if m3 != null:
		var mi3 := MeshInstance3D.new()
		mi3.mesh = m3
		mi3.position = at
		# Turned a little, never side-on to the room it stands in.
		mi3.rotation.y = rng.randf_range(-0.25, 0.25) if name.begins_with("ruins1_pillar") else 0.0
		root.add_child(mi3)
		if solid: _body(at + Vector3(0, 0.6, 0), Vector3(0.9, 1.2, 0.9))
		return
	var t: Texture2D = load(L + name + ".png")
	var quad := QuadMesh.new()
	quad.size = Vector2(t.get_width(), t.get_height()) * Flora.PX
	quad.center_offset = Vector3(0, quad.size.y * 0.5, 0)
	var mi := MeshInstance3D.new()
	mi.mesh = quad
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/sprite.gdshader")
	m.set_shader_parameter("tex", t)
	mi.material_override = m
	mi.position = at
	root.add_child(mi)
	if solid: _body(at + Vector3(0, 0.6, 0), Vector3(0.8, 1.2, 0.8))

func _floor(name: String, rect: Rect2, y: float) -> void:
	var q := PlaneMesh.new()
	q.size = rect.size
	var mi := MeshInstance3D.new()
	mi.mesh = q
	var m := _mat(name)
	m.uv1_scale = Vector3(rect.size.x / 1.5, rect.size.y / 1.5, 1)
	mi.material_override = m
	mi.position = Vector3(rect.get_center().x, y + 0.03, rect.get_center().y)
	root.add_child(mi)

func build(gen: IslandGen, parent: Node3D) -> void:
	root = Node3D.new()
	parent.add_child(root)
	mansion = Rect2()
	ruins = Rect2()
	statue = Vector3.INF
	portal = Vector3.INF
	roof = null
	faces.clear()
	if gen.sites.has("mansion"): _mansion(gen, gen.sites.mansion)
	if gen.sites.has("ruins"): _ruins(gen, gen.sites.ruins)

func _baked(n: Node3D, at: Vector3, parent: Node3D, solid := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = BuildKit.bake(n)
	n.free()
	mi.position = at
	parent.add_child(mi)
	if solid and mi.mesh.get_surface_count() > 0:
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		cs.shape = mi.mesh.create_trimesh_shape()
		body.add_child(cs)
		body.position = at
		root.add_child(body)
	return mi

func _mansion(gen: IslandGen, c: Vector2i) -> void:
	var plan: Array = gen.site_plan.get("mansion", ["temperate", 0, "block"])
	var y := gen.height_at(c.x + 0.5, c.y + 0.5)
	var at := Vector3(c.x + 0.5, y, c.y + 0.5)
	kit.rng.seed = gen.seed_value * 31 + c.x * 977 + c.y
	kit.fresh = false
	kit.indoor = false
	var d: Dictionary = kit.manor_game(plan[0], plan[1], plan[2])
	var hall: Rect2 = d.hall
	mansion = Rect2(hall.position + Vector2(at.x, at.z), hall.size)
	roof = Node3D.new()
	root.add_child(roof)
	_baked(d.low, at, root)
	_baked(d.decor, at, root, false)
	_baked(d.up, at, roof)
	faces.clear()
	for f in d.faces: faces.append(_baked(f, at, root))
	# The statue stays (cold and silent: no Mega Gengar for now).
	statue = at + d.statue
	_sprite("pkmnmansion_statue1", statue, true)

func _ruins(gen: IslandGen, c: Vector2i) -> void:
	var plan: Array = gen.site_plan.get("ruins", ["temperate", 2])
	var y := gen.height_at(c.x + 0.5, c.y + 0.5)
	var at := Vector3(c.x + 0.5, y, c.y + 0.5)
	kit.rng.seed = gen.seed_value * 17 + c.x * 613 + c.y
	kit.fresh = false
	kit.indoor = false
	var rooms: int = plan[1]
	var stones: Array = BuildKit.RUIN_STONES[plan[0]]
	var stone: String = stones[kit.rng.randi() % stones.size()]
	if rooms > 0:
		var d: Dictionary = kit.ruin_game(plan[0], rooms, stone)
		var span: float = d.span
		var back := Vector3(0, 0, -(span * 0.4 + 6.0))
		_baked(d.solid, at + back, root)
		_baked(d.decor, at + back, root, false)
	# Worn ground round the portal ring.
	var ring := Node3D.new()
	kit.base_dirt(ring, Vector2(5.2, 5.2), BuildKit.RUIN[plan[0]].base)
	_baked(ring, at, root, false)
	var rb := IslandGen.ruin_box(plan[1])
	ruins = Rect2(c.x + rb.position.x, c.y + rb.position.y, rb.size.x, rb.size.y - 4)
	for n in 10:
		var a := TAU * n / 10.0
		var p := Vector3(c.x + 0.5 + cos(a) * 3.6, y, c.y + 0.5 + sin(a) * 3.6)
		if rooms > 0 and sin(a) < -0.5: continue   # open toward the rooms
		_sprite("ruins1_pillar1_broken" if rng.randf() < 0.35 else "ruins1_pillar1", p, true, stone)
	portal = Vector3(c.x + 0.5, y, c.y + 0.5)
	# The portal: a ring of carved stones round a glowing pool of letters.
	var pr := Node3D.new()
	var stn := kit.mat(stone, 1, Vector3.UP, 0.2)
	for k in 10:
		var a2 := TAU * k / 10.0
		kit.box(pr, Vector3(cos(a2) * 0.95, 0.06, sin(a2) * 0.95), Vector3(0.42, 0.12, 0.3), stn, Vector3(0, -rad_to_deg(a2) + 90.0, 0))
		if k % 2 == 0: kit.box(pr, Vector3(cos(a2) * 0.95, 0.125, sin(a2) * 0.95), Vector3(0.1, 0.01, 0.1), kit.mat("dark", 6), Vector3(0, -rad_to_deg(a2), 0))
	kit.cyl(pr, Vector3(0, 0.03, 0), 0.8, 0.04, kit.mat("dark", 6), Vector3.ZERO, -1.0, 16)
	kit.cyl(pr, Vector3(0, 0.05, 0), 0.62, 0.03, kit.mat("glowcyan", 6), Vector3.ZERO, -1.0, 16)
	_baked(pr, Vector3(c.x + 0.5, y, c.y + 0.5), root, false)
	var gl := OmniLight3D.new()
	gl.light_color = Color(0.5, 0.85, 1.0)
	gl.omni_range = 4.0
	gl.light_energy = 0.8
	gl.position = Vector3(c.x + 0.5, y + 0.8, c.y + 0.5)
	root.add_child(gl)
	_sprite("ruins_statue1", Vector3(c.x + 0.5, y, c.y - 2.4), true, stone)

## Where the player is, for spawns and music: "mansion", "ruins" or "".
func area(p: Vector3) -> String:
	if mansion.has_point(Vector2(p.x, p.z)): return "mansion"
	if ruins.has_point(Vector2(p.x, p.z)): return "ruins"
	return ""

func _process(_d: float) -> void:
	if roof != null and main.player != null:
		var p: Vector3 = main.player.global_position
		var inside := area(p) == "mansion"
		roof.visible = not inside
		var to_cam := Vector3.ZERO
		if inside and main.camera != null:
			to_cam = main.camera.global_position - p
			to_cam.y = 0.0
			to_cam = to_cam.normalized()
		for i in faces.size():
			if is_instance_valid(faces[i]): faces[i].visible = not inside or FACE_N[i].dot(to_cam) < 0.3

func _boss(species: String, level: int, key: String, art := "") -> void:
	var p := BattleEngine.make_pokemon(species, level, rng)
	main.battle.start(p, null, {"boss": key, "art": art})

## A at a landmark. True if something happened.
func act(f: Vector3) -> bool:
	var me: Vector3 = main.player.global_position
	# Mega Gengar is off for now: the statue just stands there.
	if statue != Vector3.INF and me.distance_to(statue) < 1.8:
		main.survival.toast("A cold, silent statue.")
		return true
	if portal != Vector3.INF and Vector2(me.x - portal.x, me.z - portal.z).length() < 1.5:
		var day := int(main.clock.time)
		if day == unown_day:
			main.survival.toast("The portal is quiet. Come back tomorrow.")
			return true
		unown_day = day
		var forms := PokemonData.all_species().filter(func(s): return s.begins_with("unown_") and PokemonData.texture(s, "front") != null)
		main.survival.toast("The portal hums with strange letters!")
		main.battle.start(BattleEngine.make_pokemon(forms[rng.randi() % forms.size()], rng.randi_range(20, 35), rng), null, {"music": "unown1"})
		return true
	# Regigigas at a cave pedestal once the three Regi are caught.
	if main.cave != null and main.survival.near_station("PEDESTAL"):
		var c: Dictionary = main.menu.caught
		if c.has("regirock") and c.has("regice") and c.has("registeel") and not c.has("regigigas"):
			main.survival.toast("The three Regi call out... Regigigas wakes!")
			_boss("regigigas", 70, "regigigas")
			return true
	return false
