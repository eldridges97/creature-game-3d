class_name BattleScene
extends SubViewportContainer
## The battle field in 3D, like Gen 5: a pad for each Pokémon on the
## ground of where the fight started (biome, cave, sea), trees and rocks
## of that place behind, the sky of the hour, and a camera that sweeps in
## and keeps drifting. The battle sprites stand in it facing the camera.

const MON_SH := preload("res://shaders/battle_mon.gdshader")
const GROUND_SH := preload("res://shaders/battle_ground.gdshader")
const PAD_TOP := 0.115
const PX := 0.03                     # metres per sprite pixel
const ENEMY := Vector3(2.4, 0, -1.5)
const PLAYER := Vector3(-1.4, 0, 3.6)
const CAM := Vector3(-0.6, 2.6, 9.6)
const LOOK := Vector3(0.9, -0.3, 0.6)

## Per biome: ground colours, trees, plants, rock material, water.
const G_GRASS := [Color(0.24, 0.42, 0.18), Color(0.32, 0.53, 0.22), Color(0.42, 0.63, 0.27), Color(0.55, 0.72, 0.33)]
const PLACES := {
	"FOREST": {"g": G_GRASS, "trees": ["oak", "birch", "maple", "oak"], "plants": ["tall_tuft", "flower_yellow1", "bush2_color", "flower_pink1"], "rock": "Forest"},
	"DEEP_FOREST": {"g": [Color(0.14, 0.3, 0.14), Color(0.2, 0.38, 0.17), Color(0.28, 0.47, 0.2), Color(0.37, 0.55, 0.25)], "trees": ["jungle", "bamboo", "oak", "jungle"], "plants": ["tall_tuft", "plant3d_fern", "mushroom_redcap1"], "rock": "Forest"},
	"SAVANNA": {"g": [Color(0.5, 0.48, 0.2), Color(0.62, 0.58, 0.26), Color(0.72, 0.66, 0.32), Color(0.8, 0.74, 0.4)], "trees": ["acacia", "baobab"], "plants": ["tall_tuft", "bush_savanna1"], "rock": "Savanna"},
	"DESERT": {"g": [Color(0.72, 0.56, 0.34), Color(0.8, 0.64, 0.4), Color(0.86, 0.72, 0.48), Color(0.91, 0.8, 0.58)], "trees": ["joshua"], "plants": ["cactus1", "cactus2", "cactus4", "aloe_large1"], "rock": "Desert"},
	"BEACH": {"g": [Color(0.78, 0.7, 0.5), Color(0.85, 0.78, 0.58), Color(0.9, 0.84, 0.66), Color(0.95, 0.9, 0.75)], "trees": ["palm", "palm"], "plants": ["tall_tuft"], "rock": "Beach"},
	"SNOW": {"g": [Color(0.72, 0.78, 0.86), Color(0.82, 0.87, 0.93), Color(0.9, 0.93, 0.97), Color(0.97, 0.98, 1.0)], "trees": ["fir", "spruce", "taiga"], "plants": [], "rock": "Snow"},
	"MOUNTAIN": {"g": [Color(0.4, 0.38, 0.33), Color(0.5, 0.48, 0.41), Color(0.58, 0.56, 0.48), Color(0.66, 0.64, 0.56)], "trees": ["pine", "fir"], "plants": ["alpine_flower1", "tall_tuft"], "rock": "Alpine"},
	"VOLCANO": {"g": [Color(0.18, 0.17, 0.17), Color(0.26, 0.24, 0.24), Color(0.34, 0.31, 0.3), Color(0.44, 0.33, 0.28)], "trees": ["ash", "dead"], "plants": [], "rock": "Volcanic"},
	"WOODED_LAKE": {"g": [Color(0.2, 0.32, 0.17), Color(0.28, 0.4, 0.2), Color(0.36, 0.48, 0.24), Color(0.44, 0.55, 0.3)], "trees": ["willow", "swamp", "roots"], "plants": ["tall_tuft", "mushroom_cluster1"], "rock": "Swamp", "pond": true},
	"RIVER": {"g": G_GRASS, "trees": ["willow", "birch", "oak"], "plants": ["tall_tuft", "flower_blue1"], "rock": "River", "pond": true},
	"OASIS": {"g": [Color(0.72, 0.56, 0.34), Color(0.8, 0.64, 0.4), Color(0.86, 0.72, 0.48), Color(0.91, 0.8, 0.58)], "trees": ["palm"], "plants": ["tall_tuft"], "rock": "Desert", "pond": true},
	"GRAVEYARD": {"g": [Color(0.16, 0.14, 0.2), Color(0.22, 0.2, 0.27), Color(0.29, 0.26, 0.34), Color(0.37, 0.33, 0.42)], "trees": ["haunted", "dead"], "plants": ["mushroom_cluster1"], "rock": "Haunted"},
	"SEA": {"g": [Color(0.12, 0.36, 0.55), Color(0.17, 0.46, 0.64), Color(0.24, 0.56, 0.72), Color(0.36, 0.68, 0.8)], "trees": [], "plants": [], "rock": "Beach", "water": true},
}
const WATER := [Color(0.14, 0.4, 0.58), Color(0.2, 0.5, 0.67), Color(0.28, 0.6, 0.75), Color(0.42, 0.72, 0.84)]

var vp: SubViewport
var world: Node3D
var cam: Camera3D
var env: Environment
var sun: DirectionalLight3D
var props: Node3D
var enemy: MeshInstance3D
var player: MeshInstance3D
var t := 0.0
var intro := 0.0
var shake := 0.0
var focus := Vector3.ZERO
# Gen 5-style camera shots: the camera eases to a shot and back.
var shot_pos := CAM
var shot_look := LOOK
var shot_goal := 0.0        # 1 = in the shot, 0 = the wide view
var shot_w := 0.0
var shot_speed := 3.0
var weather := "clear"
var fx: Array = []          # weather particles (rebuilt per battle)
var bolt := 0.0
var sky_time := 0.3
var in_cave := false
var terrain := ""
var terrain_node: Node3D
var bolt_wait := 4.0
var rng := RandomNumberGenerator.new()
static var _feet := {}

func _init() -> void:
	stretch = true
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	vp = SubViewport.new()
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_DISABLED
	add_child(vp)
	world = Node3D.new()
	vp.add_child(world)
	var we := WorldEnvironment.new()
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.sky_material = ProceduralSkyMaterial.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.fog_enabled = true
	env.fog_density = 0.012
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	we.environment = env
	world.add_child(we)
	sun = DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 40.0
	sun.rotation_degrees = Vector3(-50, -40, 0)
	world.add_child(sun)
	cam = Camera3D.new()
	cam.fov = 42
	world.add_child(cam)
	enemy = _mon()
	player = _mon()
	for at in [ENEMY, PLAYER]:
		var sh := MeshInstance3D.new()
		var cm := CylinderMesh.new(); cm.top_radius = 0.9; cm.bottom_radius = 0.9; cm.height = 0.01; cm.radial_segments = 16
		sh.mesh = cm
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0, 0, 0, 0.3)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		sh.material_override = m
		sh.position = at + Vector3(0, 0.108, 0)
		sh.scale = Vector3(1.1, 1, 0.55)
		world.add_child(sh)

func _mon() -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = QuadMesh.new()
	var m := ShaderMaterial.new()
	m.shader = MON_SH
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.add_child(mi)
	return mi

## Lowest opaque row of the art (sprites float in their frame; the feet go
## on the pad), as a fraction from the bottom.
static func feet(tex: Texture2D, frame_h: int) -> float:
	var key := tex.resource_path + str(frame_h)
	if _feet.has(key): return _feet[key]
	var f := 0.12
	var img := tex.get_image()
	if img != null:
		if img.is_compressed(): img.decompress()
		# Lowest opaque row over every frame of the sheet.
		var low := -1
		for r in int(img.get_height() / frame_h):
			for y in range(frame_h - 1, low, -1):
				var hit := false
				for x in img.get_width():
					if img.get_pixel(x, r * frame_h + y).a > 0.5:
						hit = true
						break
				if hit:
					low = y
					break
		if low >= 0: f = float(frame_h - 1 - low) / frame_h
	_feet[key] = f
	return f

## Show art on a pad. grid/frames for animated sheets (one frame: idles).
func set_mon(which: String, tex: Texture2D, grid := Vector2i(1, 1), frames := 1, fps := 12.0) -> void:
	var mi := enemy if which == "enemy" else player
	mi.visible = tex != null
	if tex == null: return
	var w := tex.get_width() / grid.x
	var h := tex.get_height() / grid.y
	var q := mi.mesh as QuadMesh
	q.size = Vector2(w, h) * PX
	var f := feet(tex, h)
	q.center_offset = Vector3(0, q.size.y * (0.5 - f), 0)
	var m := mi.material_override as ShaderMaterial
	m.set_shader_parameter("tex", tex)
	m.set_shader_parameter("grid", Vector2(grid))
	m.set_shader_parameter("frames", frames)
	m.set_shader_parameter("fps", fps)
	m.set_shader_parameter("idle", 1.0 if frames <= 1 else 0.0)
	m.set_shader_parameter("seed", rng.randf() * 10.0)
	m.set_shader_parameter("sink", 0.0)
	m.set_shader_parameter("flash", 0.0)
	# Stand on the pad's top face (pads are 0.1 tall), never in it.
	mi.position = (ENEMY if which == "enemy" else PLAYER) + Vector3(0, PAD_TOP, 0)

func hit(which: String) -> void:
	var m := (enemy if which == "enemy" else player).material_override as ShaderMaterial
	var tw := create_tween()
	for k in 3:
		tw.tween_callback(func(): m.set_shader_parameter("flash", 0.85))
		tw.tween_interval(0.06)
		tw.tween_callback(func(): m.set_shader_parameter("flash", 0.0))
		tw.tween_interval(0.06)
	shake = 0.25

func faint(which: String) -> void:
	var m := (enemy if which == "enemy" else player).material_override as ShaderMaterial
	create_tween().tween_method(func(v: float): m.set_shader_parameter("sink", v), 0.0, 1.0, 0.6)

## Camera shots. "attack": over the attacker toward its target;
## "hit": punch in on the one hit; "faint": slow push in on it;
## "wide": back to the normal view.
func cam_shot(kind: String, who := "enemy") -> void:
	var me := ENEMY if who == "enemy" else PLAYER
	var other := PLAYER if who == "enemy" else ENEMY
	var up := Vector3(0, 1.0, 0)
	match kind:
		"attack":
			if who == "player":
				# Low, behind the player's shoulder, the foe ahead.
				shot_pos = PLAYER + Vector3(-1.4, 2.2, 5.6)
				shot_look = ENEMY.lerp(PLAYER, 0.5) + up * 0.1
			else:
				# Over the foe's side, looking at it, the player small below.
				shot_pos = ENEMY + Vector3(-2.2, 1.6, 5.0)
				shot_look = ENEMY + up * 0.9 + (other - ENEMY) * 0.12
			shot_speed = 3.2
		"hit":
			var d := (me - CAM).normalized()
			shot_pos = me - d * 5.2 + Vector3(0, 1.5, 0)
			shot_look = me + up
			shot_speed = 6.0
		"faint":
			var d2 := (me - CAM).normalized()
			shot_pos = me - d2 * 5.4 + Vector3(0, 1.4, 0)
			shot_look = me + up * 0.8
			shot_speed = 1.6
		_:
			shot_goal = 0.0
			shot_speed = 2.5
			return
	shot_goal = 1.0

## Build the field for where the battle starts.
func build(place: String, time: float, cave_kind := -1, seed_value := 0, sky_weather := "clear") -> void:
	rng.seed = seed_value
	if props != null: props.queue_free()
	props = Node3D.new()
	world.add_child(props)
	var cave := cave_kind >= 0
	var p: Dictionary = PLACES.get(place, PLACES.FOREST)
	var gcols: Array = p.g
	if cave:
		var cs: Array = Props3D.CAVES[clampi(cave_kind, 0, Props3D.CAVES.size() - 1)]
		gcols = [cs[0], cs[1], cs[2], cs[3]]
	# Ground and pads.
	_ground(Vector3(0, 0, -20), Vector2(140, 110), WATER if p.get("water", false) else gcols, p.get("water", false))
	if p.get("pond", false): _ground(Vector3(rng.randf_range(-8, 8), 0.03, -14), Vector2(18, 7), WATER, true)
	for at in [ENEMY, PLAYER]:
		var lite: Array = []
		for c in gcols: lite.append((c as Color).lerp(Color.WHITE, 0.18))
		var dark: Array = []
		for c in gcols: dark.append((c as Color).darkened(0.35))
		_pad(at, 2.0, 0.08, dark)
		_pad(at, 1.8, 0.1, lite)
	sky_time = time
	in_cave = cave
	weather = "clear" if cave else sky_weather
	_sky()
	set_terrain("")
	# The place behind and round the field.
	if cave: _cave(cave_kind)
	else:
		var trees: Array = p.trees
		var plants: Array = p.plants
		for i in 46:
			var at := _spot(trees.is_empty())
			if at == Vector3.INF: continue
			var d := Vector2(at.x, at.z).length()
			if not trees.is_empty() and d > 9.0 and rng.randf() < 0.65:
				var tm := Trees3D.tree(trees[rng.randi() % trees.size()], rng.randi() % 3)
				_put(tm, at, rng.randf_range(0.9, 1.3), null)
			elif rng.randf() < 0.5 and not plants.is_empty():
				var pn: String = plants[rng.randi() % plants.size()]
				_put(Plants3D.mesh(pn, rng.randi() % 3), at, Plants3D.size(pn), null)
			else:
				_put(Props3D.boulder(rng.randi() % 3, p.rock + str(i % 3)), at, rng.randf_range(0.8, 2.2), Props3D.biome_mat(p.rock))
		# Grass and flowers round the pads (sway with the wind).
		for k in 14:
			if plants.is_empty(): break
			var small: Array = plants.filter(func(n): return not (n in Plants3D.BLOCKS or n.begins_with("cactus") or n == "aloe_large1"))
			if small.is_empty(): break
			var pn: String = small[rng.randi() % small.size()]
			var c: Vector3 = [ENEMY, PLAYER][k % 2]
			var a := rng.randf() * TAU
			var at := c + Vector3(cos(a), 0, sin(a)) * rng.randf_range(2.6, 3.8)
			if at.z > c.z - 1.0 or _in_view(at): continue   # behind the pads, never over a sprite
			_put(Plants3D.mesh(pn, rng.randi() % 3), at, Plants3D.size(pn) * 0.8, null)
	intro = 1.0
	focus = Vector3.ZERO
	shot_goal = 0.0; shot_w = 0.0

## Sky, light and weather for the hour; called again when a move or
## ability changes the weather mid-battle.
func _sky() -> void:
	var f := fmod(sky_time, 1.0)
	var night := f < 0.22 or f > 0.78
	var dusk := not night and (f < 0.3 or f > 0.7)
	var cave := in_cave
	var sky := env.sky.sky_material as ProceduralSkyMaterial
	var top := Color(0.28, 0.52, 0.86); var hor := Color(0.72, 0.84, 0.95)
	if dusk: top = Color(0.35, 0.38, 0.62); hor = Color(0.98, 0.62, 0.42)
	if night: top = Color(0.03, 0.05, 0.14); hor = Color(0.1, 0.14, 0.28)
	if cave: top = Color(0.02, 0.02, 0.03); hor = Color(0.05, 0.05, 0.07)
	# Weather: clouds dim the sky, fog and dust close in; harsh sun glares.
	var cloud: float = {"cloudy": 0.4, "rain": 0.45, "storm": 0.65, "snow": 0.4, "hail": 0.5, "blizzard": 0.6, "sandstorm": 0.35, "fog": 0.35, "ashfall": 0.45}.get(weather, 0.0)
	if cave: cloud *= 0.3
	var grey := Color(0.5, 0.52, 0.56) if not night else Color(0.06, 0.07, 0.1)
	if weather == "sandstorm": grey = Color(0.82, 0.68, 0.45)
	if weather == "ashfall": grey = Color(0.4, 0.37, 0.36)
	top = top.lerp(grey.darkened(0.15), cloud); hor = hor.lerp(grey, cloud)
	if weather == "sun" and not cave:
		top = top.lerp(Color(0.3, 0.6, 1.0), 0.5); hor = hor.lerp(Color(1.0, 0.86, 0.55), 0.55)
	sky.sky_top_color = top; sky.sky_horizon_color = hor
	sky.ground_horizon_color = hor; sky.ground_bottom_color = hor.darkened(0.4)
	env.fog_density = 0.012 + {"fog": 0.03, "blizzard": 0.022, "sandstorm": 0.02, "ashfall": 0.012, "rain": 0.006, "storm": 0.01, "hail": 0.008}.get(weather, 0.0)
	env.fog_light_color = hor
	env.ambient_light_color = Color(1, 1, 1) if not (night or cave) else Color(0.45, 0.5, 0.7)
	env.ambient_light_energy = 0.75 if not (night or cave) else 0.55
	sun.light_energy = 1.0 if not (night or cave) else 0.25
	sun.light_color = Color(1, 0.85, 0.7) if dusk else (Color(0.6, 0.7, 1.0) if night else Color(1, 1, 1))
	sun.light_energy *= 1.0 - cloud * 0.6
	if weather == "sun":
		sun.light_energy = 1.6 if not night else 0.9
		sun.light_color = Color(1.0, 0.9, 0.7)
		env.ambient_light_color = Color(1.0, 0.92, 0.8)
		env.ambient_light_energy = maxf(env.ambient_light_energy, 0.8)
	_weather_fx()

## Battle weather from a move or ability ("RAIN", "SUN", "SANDSTORM",
## "HAIL", "SNOW", or "" for the sky's own).
func set_weather(battle_w: String, sky_weather: String) -> void:
	weather = {"RAIN": "rain", "SUN": "sun", "SANDSTORM": "sandstorm", "HAIL": "hail", "SNOW": "snow"}.get(battle_w, "clear" if in_cave else sky_weather)
	_sky()

## Terrain from a move or ability: the field glows and motes rise.
func set_terrain(kind: String) -> void:
	terrain = kind
	if terrain_node != null: terrain_node.queue_free()
	terrain_node = null
	if kind == "": return
	var col: Color = {"ELECTRIC": Color(1.0, 0.9, 0.25), "GRASSY": Color(0.35, 0.85, 0.3), "MISTY": Color(1.0, 0.65, 0.85), "PSYCHIC": Color(0.7, 0.4, 1.0)}.get(kind, Color.WHITE)
	terrain_node = Node3D.new()
	world.add_child(terrain_node)
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new(); pm.size = Vector2(16, 12)
	mi.mesh = pm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(col, 0.28)
	mi.material_override = m
	mi.position = Vector3(0.5, 0.16, 1.0)
	terrain_node.add_child(mi)
	var p := CPUParticles3D.new()
	var q := QuadMesh.new(); q.size = Vector2(0.12, 0.12)
	var qm := StandardMaterial3D.new()
	qm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	qm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	qm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	qm.albedo_color = Color(col, 0.85)
	q.material = qm
	p.mesh = q
	p.amount = 80
	p.lifetime = 2.5
	p.preprocess = 2.5
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(7, 0.1, 5)
	p.position = Vector3(0.5, 0.2, 1.0)
	p.direction = Vector3.UP
	p.spread = 15.0
	p.gravity = Vector3.ZERO
	p.initial_velocity_min = 0.6
	p.initial_velocity_max = 1.4
	terrain_node.add_child(p)

func _particles(col: Color, size: Vector2, amount: int, dir: Vector3, speed: float, life: float, stretch := 1.0) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	var q := QuadMesh.new(); q.size = size
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES if stretch <= 1.0 else BaseMaterial3D.BILLBOARD_FIXED_Y
	m.albedo_color = col
	q.material = m
	p.mesh = q
	p.amount = amount
	p.lifetime = life
	p.preprocess = life
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(13, 0.5, 6)
	p.position = Vector3(0.5, 9, -1.5)
	p.direction = dir
	p.spread = 6.0
	p.gravity = Vector3.ZERO
	p.initial_velocity_min = speed * 0.8
	p.initial_velocity_max = speed * 1.2
	world.add_child(p)
	fx.append(p)
	return p

func _weather_fx() -> void:
	for p in fx: if is_instance_valid(p): p.queue_free()
	fx.clear()
	match weather:
		"rain": _particles(Color(0.75, 0.82, 0.95, 0.5), Vector2(0.02, 0.35), 500, Vector3(0.1, -1, 0), 16.0, 0.7, 2.0)
		"storm": _particles(Color(0.75, 0.82, 0.95, 0.55), Vector2(0.025, 0.4), 900, Vector3(0.35, -1, 0), 22.0, 0.55, 2.0)
		"snow": _particles(Color(1, 1, 1, 0.9), Vector2(0.09, 0.09), 350, Vector3(0.15, -1, 0), 1.4, 7.0)
		"hail": _particles(Color(0.92, 0.96, 1.0, 0.95), Vector2(0.13, 0.13), 400, Vector3(0.2, -1, 0), 12.0, 1.0)
		"sun": _particles(Color(1.0, 0.95, 0.7, 0.35), Vector2(0.06, 0.06), 60, Vector3(0, -1, 0), 0.4, 10.0)
		"blizzard": _particles(Color(1, 1, 1, 0.85), Vector2(0.1, 0.1), 900, Vector3(1.0, -0.5, 0), 9.0, 2.0)
		"sandstorm": _particles(Color(0.85, 0.7, 0.45, 0.6), Vector2(0.08, 0.08), 900, Vector3(1.0, -0.1, 0), 10.0, 2.0)
		"ashfall": _particles(Color(0.35, 0.33, 0.33, 0.8), Vector2(0.07, 0.07), 300, Vector3(0.2, -1, 0), 1.2, 8.0)
		"petals": _particles(Color(1.0, 0.7, 0.82, 0.95), Vector2(0.1, 0.07), 120, Vector3(0.5, -1, 0), 1.0, 9.0)
		"leaves": _particles(Color(0.85, 0.5, 0.15, 0.95), Vector2(0.12, 0.09), 90, Vector3(0.6, -1, 0), 1.2, 8.0)
	if weather in ["sandstorm", "blizzard"]:
		for p in fx: p.emission_box_extents = Vector3(14, 4, 6); p.position = Vector3(-10, 3, -1.5)

## True when something here would stand between the camera and a Pokémon.
func _in_view(at: Vector3) -> bool:
	var p := Vector2(at.x, at.z)
	for mon in [ENEMY, PLAYER]:
		var a := Vector2(CAM.x, CAM.z)
		var b := Vector2(mon.x, mon.z)
		var t := clampf((p - a).dot(b - a) / (b - a).length_squared(), 0.0, 1.2)
		if p.distance_to(a.lerp(b, t)) < 2.6: return true
	return false

func _spot(sea: bool) -> Vector3:
	for k in 12:
		var at := Vector3(rng.randf_range(-26, 26), 0, rng.randf_range(-34, 3))
		if sea: at = Vector3(rng.randf_range(-40, 40), 0, rng.randf_range(-60, -25))
		if at.z > -11 and absf(at.x) < 13.0: continue    # keep the field and view open
		if at.distance_to(ENEMY) < 4.0: continue
		return at
	return Vector3.INF

func _put(mesh: Mesh, at: Vector3, sc: float, mat: Material) -> void:
	if mesh == null: return
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	if mat != null: mi.material_override = mat
	mi.position = at
	mi.rotation.y = rng.randf() * TAU
	mi.scale = Vector3.ONE * sc
	props.add_child(mi)

func _ground(at: Vector3, size: Vector2, cols: Array, water: bool) -> void:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new(); pm.size = size
	mi.mesh = pm
	var m := ShaderMaterial.new(); m.shader = GROUND_SH
	for k in 4: m.set_shader_parameter("c%d" % k, cols[k])
	m.set_shader_parameter("water", 1.0 if water else 0.0)
	mi.material_override = m
	mi.position = at
	props.add_child(mi)

func _pad(at: Vector3, r: float, h: float, cols: Array) -> void:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new(); cm.top_radius = r; cm.bottom_radius = r; cm.height = h; cm.radial_segments = 28
	mi.mesh = cm
	var m := ShaderMaterial.new(); m.shader = GROUND_SH
	for k in 4: m.set_shader_parameter("c%d" % k, cols[k])
	mi.material_override = m
	mi.position = at + Vector3(0, h * 0.5, 0)
	mi.scale = Vector3(1.25, 1, 0.7)
	props.add_child(mi)

## A cave: rock walls closing in, stalagmites, dark, a lamp on the field.
func _cave(kind: int) -> void:
	var mat := Props3D.cave_mat(kind)
	for i in 34:
		var a := rng.randf_range(-PI * 0.95, -PI * 0.05)
		var d := rng.randf_range(13.0, 22.0)
		_put(Props3D.boulder(rng.randi() % 3, "cave%d" % (i % 3)), Vector3(cos(a) * d, -0.5, sin(a) * d * 0.9 - 2.0), rng.randf_range(3.5, 6.0), mat)
	for i in 14:
		var at := _spot(false)
		if at == Vector3.INF or Vector2(at.x, at.z).length() > 16.0: continue
		_put(Props3D.stalagmite(rng.randi() % 3), at, rng.randf_range(1.0, 1.8), mat)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.85, 0.65)
	l.omni_range = 16.0
	l.light_energy = 1.6
	l.position = Vector3(0.5, 4.5, 3.0)
	props.add_child(l)

func _process(delta: float) -> void:
	if not is_visible_in_tree(): return
	t += delta
	intro = maxf(intro - delta * 0.8, 0.0)
	shake = maxf(shake - delta, 0.0)
	# Sweep in from a close look at the foe, then drift round slowly.
	var e := intro * intro * (3.0 - 2.0 * intro)
	var yaw := sin(t * 0.22) * 0.07 + e * 0.35
	var pos := LOOK + (CAM - LOOK).rotated(Vector3.UP, yaw) * (1.0 - e * 0.45) + Vector3(0, sin(t * 0.31) * 0.15, 0)
	var look := LOOK.lerp(ENEMY + Vector3(0, 1.2, 0), e * 0.7) + focus
	shot_w = move_toward(shot_w, shot_goal, delta * shot_speed)
	if shot_w > 0.0:
		var k := shot_w * shot_w * (3.0 - 2.0 * shot_w)
		var drift := Vector3(sin(t * 0.4) * 0.12, sin(t * 0.31) * 0.06, 0)
		pos = pos.lerp(shot_pos + drift, k)
		look = look.lerp(shot_look, k)
	if shake > 0.0: pos += Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), 0) * shake * 0.25
	# Storm lightning: the sky flashes now and then.
	if weather == "storm":
		bolt_wait -= delta
		if bolt_wait <= 0.0:
			bolt = 1.0
			bolt_wait = rng.randf_range(3.0, 8.0)
		bolt = maxf(bolt - delta * 3.0, 0.0)
		env.background_energy_multiplier = 1.0 + bolt * 2.5
		env.ambient_light_energy = 0.55 + bolt * 1.5
	elif env.background_energy_multiplier != 1.0: env.background_energy_multiplier = 1.0
	cam.look_at_from_position(pos, look)
