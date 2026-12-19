extends Node3D
## Prototype: one generated island with real height, a 3/4 camera, a
## billboard player, touch stick and an FPS readout.

const CAM_OFFSET := Vector3(0, 15.0, 13.0)
const CAM_FOV := 38.0
var cam_yaw := 0.0          # camera turned round the player (swipe), radians
var cam_yaw_to := 0.0
var cam_focus := Vector3.ZERO

## The camera's offset from the player, turned and zoomed.
func cam_off() -> Vector3:
	return CAM_OFFSET.rotated(Vector3.UP, cam_yaw) * zoom

## Swipe on open screen: turn the camera (never in caves, menus or battle).
func turn_camera(dx: float) -> void:
	if cave != null or menu.is_open or debug.is_open or battle.box.visible: return
	cam_yaw_to -= dx * PI * 1.5   # dx as a share of the screen width

var gen: IslandGen
var player: Player
var camera: Camera3D
var world_root: Node3D
var info: Label
var status: Label
var load_layer: CanvasLayer
var load_bar: ProgressBar
var load_text: Label
var build_pending := 0       # frames until the waiting island is built (lets the loading screen draw)
var title: TitleMenu = null    # main menu, until a world is picked
var load_splash: Splash
var wild_calm := 0.0               # no wild battles for a moment after arriving
var edge_note := 0.0          # cooldown on the world-edge message
var edge_wait := false       # held at the crossing line until the next island is ready
var pad: TouchPad
var task_id := -1
var built_chunks: Array = []
var built_water: Array = []
var built_lava: Array = []
var sea_plane: MeshInstance3D
var tide_time := 0.0
var sea_mat: ShaderMaterial
var gen_ms := 0
var build_ms := 0
var seed_value := 0          # this island's seed
var world_seed := 0          # the whole world's
var world_x := 0             # which island of the world grid
var world_y := 0
var save: SaveGame
var landmarks: Landmarks
var legends: Legends
var music: Music
## Background build of the island ahead: {wx, wy, gen, chunks, water, lava, ready}.
var job := {}
var job_task := -1
var shown_region := ""
var keep_waypoints := false
var home_type := ""          # the first island's shape (a test can force it)
var shot_started := false
const GAP := 24.0            # open sea between neighbouring islands, metres
const REGION_NAMES := ["Greenreach", "Emberfall", "Frostmark", "Sunscar", "Tidewild", "Mistvale", "Stonecrest",
	"Duskmoor", "Coralrun", "Highpine", "Ashgrove", "Saltwind", "Thornfield", "Glimmerbay", "Wolfden", "Brightwater"]
## Generation each region's own species come from (national dex ranges).
const GEN_ENDS := [151, 251, 386, 493, 649, 721, 809, 905, 1025]
var type_index := -1
var zoom := 1.0
var sun: DirectionalLight3D
var env_e: Environment
var ui_layer: CanvasLayer
var clock: WorldClock
var survival: Survival
var party: Party
var wild: Wild
var battle: Battle
var menu: GameMenu
var audio: AudioStreamPlayer
var map_tex: ImageTexture
var minimap: TextureRect
var mini_atlas: AtlasTexture
var mini_marker: Control
var mini_zoom_label: Label
var mini_zoom := 0
const MINI_SPANS := [48.0, 128.0, 320.0, 1024.0]   # metres across; tap the minimap to cycle
var waypoints: Array = []
var features: Features
var debug: DebugMenu
var cave: Cave
var cave_cool := 0.0
var cave_fade: ColorRect = null   # black cover for cave doors and floors
var cave_busy := false
var cave_door := Vector3.ZERO
var cave_members: Array[int] = []   # island mouths of this cave, by exit
var cave_n := -1                    # mouth you came in by

func _ready() -> void:
	ThemeDB.get_default_theme().merge_with(UIStyle.theme())   # one menu look everywhere
	if OS.has_feature("mobile"):
		Engine.max_fps = 60  # phones ran at 120 and heated up
	else:
		# PC: full res, vsync to the monitor (165 Hz), physics at the same rate so walking is smooth.
		Engine.max_fps = 0
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED)
		get_viewport().scaling_3d_scale = 1.0
		var hz := DisplayServer.screen_get_refresh_rate()
		if hz > 0.0: Engine.physics_ticks_per_second = clampi(roundi(hz), 60, 240)
		if Options.get_value("fullscreen") and OS.get_environment("PW3D_SHOT") == "" and OS.get_environment("PW3D_TEST") == "":
			set_fullscreen.call_deferred(true)
	if OS.get_environment("PW3D_ZOOM") != "": _set_zoom.call_deferred(float(OS.get_environment("PW3D_ZOOM")))
	if OS.get_environment("PW3D_YAW") != "":
		cam_yaw_to = deg_to_rad(float(OS.get_environment("PW3D_YAW")))
		cam_yaw = cam_yaw_to
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.53, 0.78, 0.92)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.75, 0.80, 0.90)
	e.ambient_light_energy = 0.55
	e.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.environment = e
	env_e = e
	add_child(env)
	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-58, -30, 0)
	sun.light_energy = 0.9
	sun.shadow_enabled = OS.get_environment("PW3D_NOSHADOW") == ""
	sun.directional_shadow_max_distance = 45.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	add_child(sun)
	camera = Camera3D.new()
	camera.fov = CAM_FOV
	add_child(camera)
	var water := MeshInstance3D.new()
	sea_plane = water
	if OS.get_environment("PW3D_NOSEA") != "": water.visible = false
	var plane := PlaneMesh.new()
	plane.size = Vector2(5000, 5000)
	water.mesh = plane
	sea_mat = ShaderMaterial.new()
	sea_mat.shader = load("res://shaders/water.gdshader")
	sea_mat.set_shader_parameter("size", float(IslandGen.SIZE))
	water.material_override = sea_mat
	water.position = Vector3(IslandGen.SIZE * 0.5, 0.0, IslandGen.SIZE * 0.5)
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(water)
	player = Player.new()
	player.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(player)
	_build_ui()
	clock = WorldClock.new()
	add_child(clock)
	clock.setup(env_e, sun, player)
	survival = Survival.new()
	add_child(survival)
	survival.setup(ui_layer, self)
	party = Party.new()
	add_child(party)
	party.setup(ui_layer, self)
	wild = Wild.new()
	wild.main = self
	add_child(wild)
	battle = Battle.new()
	add_child(battle)
	battle.setup(self)
	features = Features.new()
	features.main = self
	add_child(features)
	MonActor.probe_exclude = [player.get_rid()]
	debug = DebugMenu.new()
	add_child(debug)
	debug.setup(self)
	menu = GameMenu.new()
	add_child(menu)
	menu.setup(self)
	audio = AudioStreamPlayer.new()
	add_child(audio)
	minimap = TextureRect.new()
	minimap.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	minimap.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	minimap.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	minimap.position = Vector2(-420, 10)
	minimap.size = Vector2(180, 180)
	mini_atlas = AtlasTexture.new()
	minimap.texture = mini_atlas
	mini_marker = Control.new()
	mini_marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ring := ColorRect.new()
	ring.color = Color.WHITE
	ring.size = Vector2(20, 20)
	ring.position = Vector2(-10, -10)
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var dot := ColorRect.new()
	dot.color = Color(1, 0.25, 0.25)
	dot.size = Vector2(14, 14)
	dot.position = Vector2(-7, -7)
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mini_marker.add_child(ring)
	mini_marker.add_child(dot)
	minimap.add_child(mini_marker)
	mini_zoom_label = Label.new()
	mini_zoom_label.position = Vector2(6, 150)
	mini_zoom_label.add_theme_font_size_override("font_size", 18)
	mini_zoom_label.add_theme_color_override("font_outline_color", Color.BLACK)
	mini_zoom_label.add_theme_constant_override("outline_size", 5)
	mini_zoom_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	minimap.add_child(mini_zoom_label)
	minimap.mouse_filter = Control.MOUSE_FILTER_STOP
	minimap.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			mini_zoom = (mini_zoom + 1) % MINI_SPANS.size()
			minimap.accept_event())
	ui_layer.add_child(minimap)
	apply_options()
	save = SaveGame.new()
	save.main = self
	add_child(save)
	landmarks = Landmarks.new()
	landmarks.main = self
	add_child(landmarks)
	legends = Legends.new()
	legends.main = self
	add_child(legends)
	music = Music.new()
	music.main = self
	add_child(music)
	world_seed = int(Time.get_unix_time_from_system()) % 100000
	var args := OS.get_cmdline_user_args()
	if OS.get_environment("PW3D_SHOT") != "":
		# Shots and tests skip the title: default world, seed from the command line.
		WorldSettings.use({})
		get_tree().create_timer(3.0).timeout.connect(func():
			get_viewport().get_texture().get_image().save_png(OS.get_environment("PW3D_SHOT") + "_loading.png"))
		party.team.append(BattleEngine.make_pokemon("charmander", 8))
		survival.bag["POKE BALL"] = 10
		if args.size() >= 1: world_seed = int(args[0])
		home_type = args[1] if args.size() >= 2 else ""
		_start("")
		return
	_title()

const TITLE_TYPES := ["classic", "jungle", "lakeland", "frozen", "volcanic", "archipelago", "karst", "fjordland", "isles", "atoll", "desert"]

## The main menu over a live island: a random one builds behind the still
## picture, which fades out once it's ready; the camera circles slowly.
func _title() -> void:
	player.process_mode = Node.PROCESS_MODE_DISABLED
	title = TitleMenu.new()
	add_child(title)
	WorldSettings.use({})
	world_seed = randi() % 100000
	home_type = TITLE_TYPES[randi() % TITLE_TYPES.size()]
	var start_time := clock.time
	clock.time = float(randi() % 48) + randf_range(0.3, 0.62)   # a random season, by day
	_title_hud(false)
	_start("")
	title.play.connect(func(i: int):
		SaveGame.slot = i
		var d := save.load_data()
		if d.is_empty():
			title.show_page("slots")
			return
		await _title_idle()
		_close_title()
		save.restore(d)
		_start("", d.pos))
	title.new_world.connect(func(i: int, settings: Dictionary, sd: int):
		SaveGame.slot = i
		SaveGame.wipe(i)
		await _title_idle()
		_close_title()
		clock.time = start_time
		WorldSettings.use(settings)
		world_seed = sd
		home_type = String(settings.get("first_type", ""))
		if home_type == "" and not (settings.get("types", []) as Array).is_empty():
			var ok: Array = settings.types
			home_type = ok[absi(hash([sd, 0, 0, 3])) % ok.size()]
		# As in the old build: you start with a Machop, a sleeping bag and an escape rope.
		party.team.append(BattleEngine.make_pokemon("machop", 5))
		menu.caught["machop"] = 1
		survival.bag["SLEEPING BAG"] = 1
		survival.bag["ESCAPE ROPE"] = 1
		survival._show()
		_start(""))
	title.open_options.connect(func():
		title.visible = false
		menu.open_tab(6))
	menu.closed.connect(func():
		if title != null: title.visible = true)

func _close_title() -> void:
	title.queue_free()
	title = null
	_title_hud(true)
	zoom = float(Options.get_value("zoom"))
	cam_yaw_to = 0.0

## Waits for the title island to finish building before swapping worlds.
func _title_idle() -> void:
	while task_id >= 0 or build_pending > 0: await get_tree().process_frame

func _title_hud(on: bool) -> void:
	ui_layer.visible = on
	pad.get_parent().visible = on
	# Hidden isn't enough: the pad still took taps and keys under the title.
	pad.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED
	player.visible = on

## Loading screen: dark cover, a line of text and a progress bar.
func _build_loading() -> void:
	load_layer = CanvasLayer.new()
	load_layer.layer = 20
	add_child(load_layer)
	var bg := ColorRect.new()
	bg.color = Color(0.06, 0.08, 0.11)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	load_layer.add_child(bg)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.custom_minimum_size = Vector2(620, 0)
	box.position = Vector2(-310, -50)
	box.add_theme_constant_override("separation", 18)
	load_layer.add_child(box)
	load_text = Label.new()
	load_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	load_text.add_theme_font_size_override("font_size", 34)
	box.add_child(load_text)
	load_bar = ProgressBar.new()
	load_bar.custom_minimum_size = Vector2(620, 26)
	load_bar.max_value = 1.0
	load_bar.show_percentage = false
	var back := UIStyle.sb(Color(UIStyle.BG, 0.95), UIStyle.PILL, 2, 10, 0)
	var fill := UIStyle.sb(UIStyle.LIME, Color(0, 0, 0, 0), 0, 8, 0)
	load_bar.add_theme_stylebox_override("background", back)
	load_bar.add_theme_stylebox_override("fill", fill)
	box.add_child(load_bar)
	# The splash scene is the loading screen; its day runs on between loads.
	bg.visible = false
	box.visible = false
	load_splash = Splash.new()
	load_layer.add_child(load_splash)
	load_layer.visible = false

func _loading_update() -> void:
	var on := task_id >= 0 or build_pending > 0 or edge_wait
	if on and not load_layer.visible:
		load_splash.progress = 0.0
		load_splash.shown = 0.0
	load_layer.visible = on
	if not on: return
	var g = job.get("gen") if not job.is_empty() else null
	var frac: float = 1.0 if build_pending > 0 or g == null else g.progress
	if not job.is_empty() and job.get("built", 0) > 0:
		frac = 0.85 + 0.15 * float(job.built) / float(maxi(1, job.total))
	load_bar.value = frac
	load_splash.progress = frac
	if title != null and title.splash != null: title.splash.progress = frac
	load_text.text = "Building island..." if build_pending > 0 else "Generating island..."

func _queue_build() -> void:
	build_pending = 2
	player.process_mode = Node.PROCESS_MODE_DISABLED

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	ui_layer = layer

	info = Label.new()
	info.position = Vector2(12, 8)
	info.add_theme_font_size_override("font_size", 22)
	info.add_theme_color_override("font_outline_color", Color.BLACK)
	info.add_theme_constant_override("outline_size", 6)
	layer.add_child(info)
	status = Label.new()
	status.set_anchors_preset(Control.PRESET_CENTER)
	status.add_theme_font_size_override("font_size", 34)
	status.add_theme_color_override("font_outline_color", Color.BLACK)
	status.add_theme_constant_override("outline_size", 8)
	layer.add_child(status)
	_build_loading()
	# The old build's gamepad (hidden while the game menu is open).
	var pad_layer := CanvasLayer.new()
	pad_layer.layer = 6
	add_child(pad_layer)
	pad = TouchPad.new()
	pad.main = self
	pad.set_anchors_preset(Control.PRESET_FULL_RECT)
	pad_layer.add_child(pad)

## Spray rising off the foot of a fall.
func _mist(f: Array) -> CPUParticles3D:
	var foot: Vector3 = f[1]
	var flow: Vector2 = f[2]
	var hw: float = f[3]
	var drop: float = f[0].y - foot.y
	var p := CPUParticles3D.new()
	p.position = foot + Vector3(flow.x, 0, flow.y) * 0.5 + Vector3(0, 0.1, 0)
	p.amount = int(clampf(hw * drop * 3.0, 8, 60))
	p.lifetime = 1.4
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(hw, 0.05, hw) * Vector3(1, 1, 0.3)
	p.rotation.y = atan2(flow.x, flow.y)
	p.direction = Vector3(0, 1, 0.6)
	p.spread = 35.0
	p.initial_velocity_min = 0.6
	p.initial_velocity_max = 1.6 + drop * 0.08
	p.gravity = Vector3(0, -0.6, 0)
	p.scale_amount_min = 0.3
	p.scale_amount_max = 0.7
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1, 1, 1, 0.45))
	ramp.set_color(1, Color(1, 1, 1, 0.0))
	p.color_ramp = ramp
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	# White puffs, fading by the ramp. A particle with no ramp colour
	# (black) is skipped: those showed as black dots at the falls' feet.
	var m := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = "shader_type spatial;\nrender_mode unshaded, blend_mix, depth_draw_never, cull_disabled;\nuniform sampler2D tex;\nvoid vertex() { MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * length(MODEL_MATRIX[0].xyz), INV_VIEW_MATRIX[1] * length(MODEL_MATRIX[1].xyz), INV_VIEW_MATRIX[2], MODEL_MATRIX[3]); }\nvoid fragment() { if (COLOR.r < 0.5) discard; ALBEDO = vec3(1.0); ALPHA = texture(tex, UV).a * COLOR.a; }\n"
	m.shader = sh
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	for y in 32:
		for x in 32:
			var r := Vector2(x - 15.5, y - 15.5).length() / 16.0
			img.set_pixel(x, y, Color(1, 1, 1, clampf(1.0 - r, 0.0, 1.0) ** 1.5))
	m.set_shader_parameter("tex", ImageTexture.create_from_image(img))
	q.material = m
	p.mesh = q
	return p

static var _puff_mesh: SphereMesh
## v2: mist as soft 3D puffs that billow up, swell, drift with the spray and
## fade. at: where it rises; spread: half extents; power: 0..1 how violent.
func _mist3d(at: Vector3, flow: Vector2, hw: float, drop: float, high := false) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.position = at
	p.rotation.y = atan2(flow.x, flow.y)
	p.amount = int(clampf(hw * (drop + 2.0) * (1.6 if high else 2.4), 10, 70))
	p.lifetime = 1.6 + minf(drop, 20.0) * 0.04
	p.randomness = 0.5
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(hw * 1.1, 0.1, hw * (0.8 if high else 0.5))
	p.direction = Vector3(0, 0.2 if high else 1.0, 1.0 if high else 0.5)
	p.spread = 50.0
	p.initial_velocity_min = 0.4
	p.initial_velocity_max = 1.2 + minf(drop, 20.0) * 0.12
	p.gravity = Vector3(0, -0.25 if high else 0.15, 0)
	p.damping_min = 0.6
	p.damping_max = 1.4
	p.angular_velocity_min = -40.0
	p.angular_velocity_max = 40.0
	p.scale_amount_min = 0.3 + minf(drop, 20.0) * 0.015
	p.scale_amount_max = 0.65 + minf(drop, 20.0) * 0.03
	var sc := Curve.new()
	sc.add_point(Vector2(0, 0.35))
	sc.add_point(Vector2(0.4, 1.0))
	sc.add_point(Vector2(1, 1.5))
	p.scale_amount_curve = sc
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1, 1, 1, 0.0))
	ramp.add_point(0.15, Color(1, 1, 1, 0.32))
	ramp.set_color(ramp.get_point_count() - 1, Color(1, 1, 1, 0.0))
	p.color_ramp = ramp
	if _puff_mesh == null:
		_puff_mesh = SphereMesh.new()
		_puff_mesh.radius = 0.5
		_puff_mesh.height = 0.9
		_puff_mesh.radial_segments = 8
		_puff_mesh.rings = 4
		var m := ShaderMaterial.new()
		var sh := Shader.new()
		# Lit from above, soft at the rim (edge-on faces fade), so each puff
		# reads as a round cloud of spray from any angle.
		sh.code = "shader_type spatial;\nrender_mode blend_mix, depth_draw_never, cull_back, diffuse_lambert, specular_disabled;\nglobal uniform float daylight;\nvoid fragment() { float rim = clamp(dot(NORMAL, VIEW), 0.0, 1.0); ALBEDO = vec3(0.93, 0.97, 1.0); EMISSION = vec3(0.35, 0.38, 0.4) * daylight; ALPHA = COLOR.a * pow(rim, 1.6); }\n"
		m.shader = sh
		_puff_mesh.material = m
	p.mesh = _puff_mesh
	return p

const ZOOM_MIN := 0.45
const ZOOM_MAX := 2.8
const ZOOM_MAX_PC := 20.0   # PC can pull back to a whole-island view

func _set_zoom(z: float) -> void:
	zoom = clampf(z, ZOOM_MIN, ZOOM_MAX if OS.has_feature("mobile") else ZOOM_MAX_PC)

## True (exclusive) fullscreen at the monitor's own resolution and refresh.
func set_fullscreen(on: bool) -> void:
	if OS.has_feature("mobile"): return
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN if on else DisplayServer.WINDOW_MODE_WINDOWED)
	Options.set_value("fullscreen", on)

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_F11 or (event.keycode == KEY_ENTER and event.alt_pressed):
			set_fullscreen(DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN)
			get_viewport().set_input_as_handled()
			return
	if title != null: return   # the title keeps one fixed zoom
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP: _set_zoom(zoom / 1.15)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN: _set_zoom(zoom * 1.15)
	elif event is InputEventMagnifyGesture:
		_set_zoom(zoom / event.factor)

var arrive = null             # where to put the player once built (null: the spawn)

func island_seed(wx: int, wy: int) -> int:
	if wx == 0 and wy == 0: return world_seed
	return absi(hash([world_seed, wx, wy])) % 1000000

func region_of(wx: int, wy: int) -> Vector2i:
	return Vector2i(floori(wx / 2.0), floori(wy / 2.0))

func region_name() -> String:
	var r := region_of(world_x, world_y)
	return REGION_NAMES[absi(hash([world_seed, r.x, r.y])) % REGION_NAMES.size()]

## Which generation's species are this region's own (1-9; home is 1).
func region_gen() -> int:
	var r := region_of(world_x, world_y)
	if r == Vector2i.ZERO: return 1
	return absi(hash([world_seed, r.x, r.y, 7])) % 9 + 1

static func gen_of(species: String) -> int:
	var dex := int(PokemonData.info(species).get("dex", 0))
	for g in GEN_ENDS.size():
		if dex <= GEN_ENDS[g]: return g + 1
	return 9

## Island shape: from its seed, as in the old build ("" lets the generator roll).
## A world with only some types allowed picks one of those per island.
func island_type(wx: int, wy: int) -> String:
	if wx == 0 and wy == 0 and home_type != "": return home_type
	var ok := WorldSettings.allowed_types()
	if ok.size() == IslandGen.TYPES.size(): return ""
	return ok[absi(hash([world_seed, wx, wy, 3])) % ok.size()]

func _start(t: String, at = null) -> void:
	if task_id >= 0: return
	if cave != null: _leave_cave(false)
	player.process_mode = Node.PROCESS_MODE_DISABLED
	arrive = at
	job = {}
	_launch(world_x, world_y, t if t != "" else island_type(world_x, world_y))
	task_id = job_task
	job_task = -1

## Generates an island on a worker thread into `job`.
func _launch(wx: int, wy: int, t: String) -> void:
	var start := Time.get_ticks_msec()
	var n := IslandGen.SIZE / TerrainBuilder.CHUNK
	var j := {"wx": wx, "wy": wy, "gen": IslandGen.new(), "chunks": [], "water": [], "lava": [], "ready": false, "built": 0, "total": n * n}
	job = j
	var s := island_seed(wx, wy)
	job_task = WorkerThreadPool.add_task(func():
		var g: IslandGen = j.gen
		g.generate(s, t)
		# Chunk meshes on all cores (each fills its own slot, in order).
		j.chunks.resize(n * n)
		j.water.resize(n * n)
		j.lava.resize(n * n)
		var lock := Mutex.new()
		var grp := WorkerThreadPool.add_group_task(func(c: int):
			var ch := TerrainBuilder.chunk_arrays(g, c % n, c / n)
			var wa := TerrainBuilder.water_arrays(g, c % n, c / n)
			var la := TerrainBuilder.water_arrays(g, c % n, c / n, true)
			lock.lock()
			j.chunks[c] = ch
			j.water[c] = wa
			j.lava[c] = la
			j.built += 1
			lock.unlock(), n * n)
		WorkerThreadPool.wait_for_group_task_completion(grp)
		gen_ms = Time.get_ticks_msec() - start)

## Surfing near the edge builds the next island in the background; crossing
## into the open sea between them swaps it in where you are.
func _edge_check() -> void:
	if gen == null or cave != null: return
	var p := player.global_position
	var s := float(IslandGen.SIZE)
	# Never past the crossing line: wait there until the next island is ready
	# (fast flying used to outrun it and leave the map).
	var lim := GAP * 0.5 + 0.5
	var held := Vector3(clampf(p.x, -lim, s - 1.0 + lim), p.y, clampf(p.z, -lim, s - 1.0 + lim))
	if held != p:
		player.global_position = held
		p = held
	edge_wait = p.x < -GAP * 0.5 or p.x > s - 1.0 + GAP * 0.5 or p.z < -GAP * 0.5 or p.z > s - 1.0 + GAP * 0.5
	if task_id >= 0 or battle.active: return
	var dir := Vector2i.ZERO
	if p.x < 40.0: dir.x = -1
	elif p.x > s - 41.0: dir.x = 1
	if p.z < 40.0: dir.y = -1
	elif p.z > s - 41.0: dir.y = 1
	# At a corner go the way you are furthest out.
	if dir.x != 0 and dir.y != 0:
		if minf(p.x, s - 1.0 - p.x) < minf(p.z, s - 1.0 - p.z): dir.y = 0
		else: dir.x = 0
	if dir == Vector2i.ZERO or not (player.surfing or player.flying): return
	var want := Vector2i(world_x + dir.x, world_y + dir.y)
	# A sized world ends at its last islands.
	var lim_i: int = WorldSettings.val("size")
	if lim_i > 0 and (absi(want.x) > lim_i or absi(want.y) > lim_i):
		if edge_note <= 0.0: survival.toast("Open sea as far as you can see. This is the edge of the world.")
		edge_note = 8.0
		var hold := GAP * 0.5 - 1.0
		player.global_position = Vector3(clampf(p.x, -hold, s - 1.0 + hold), p.y, clampf(p.z, -hold, s - 1.0 + hold))
		edge_wait = false
		return
	# Finish whatever island is being made first: one made for another edge
	# used to stay "running" forever and block every crossing after it.
	if job_task >= 0 and WorkerThreadPool.is_task_completed(job_task):
		WorkerThreadPool.wait_for_task_completion(job_task)
		job_task = -1
		job.ready = true
	if job.is_empty() or Vector2i(job.wx, job.wy) != want:
		if job_task >= 0: return   # wait for the one running
		_launch(want.x, want.y, island_type(want.x, want.y))
		return
	var crossed := (dir.x < 0 and p.x < -GAP * 0.5) or (dir.x > 0 and p.x > s - 1.0 + GAP * 0.5) 		or (dir.y < 0 and p.z < -GAP * 0.5) or (dir.y > 0 and p.z > s - 1.0 + GAP * 0.5)
	if crossed and job.ready:
		save.save()
		var shift := -Vector3(dir.x, 0, dir.y) * (s - 1.0 + GAP)
		world_x = want.x
		world_y = want.y
		arrive = p + shift
		camera.global_position += shift
		_queue_build()

func _process(delta: float) -> void:
	edge_note -= delta
	wild_calm -= delta
	if player != null: RenderingServer.global_shader_parameter_set("player_pos", player.global_position)
	if task_id >= 0 and WorkerThreadPool.is_task_completed(task_id):
		WorkerThreadPool.wait_for_task_completion(task_id)
		task_id = -1
		job.ready = true
		_queue_build()
	if build_pending > 0:
		build_pending -= 1
		if build_pending == 0: _build_world()
	else:
		_edge_check()
	_loading_update()
	player.stick = pad.value
	player.pad_run = pad.run
	_cave_check(delta)
	# Tide: the sea rises and falls 0.5 m over three minutes.
	tide_time += delta
	var tide := 0.0  # tides off for now: the sea clipped through low ground
	if gen != null: gen.tide = tide
	sea_plane.position.y = tide
	sea_mat.set_shader_parameter("tide", tide)
	if camera != null and player != null:
		# Caves are built to be seen from the south: turn back while inside.
		# A controller's right stick turns it too.
		var rx := Input.get_joy_axis(0, JOY_AXIS_RIGHT_X)
		if absf(rx) > 0.2 and cave == null and not menu.is_open and not battle.box.visible: cam_yaw_to -= rx * delta * 2.5
		if title != null: cam_yaw_to += delta * 0.06   # the title's slow circle
		var want := 0.0 if cave != null else cam_yaw_to
		cam_yaw = lerp_angle(cam_yaw, want, 1.0 - exp(-delta * 14.0))
		MonActor.cam_yaw = cam_yaw
		# Follow a smoothed point and sit exactly at the turned offset from it,
		# so turning swings round cleanly instead of fighting the follow.
		var off := cam_off()
		cam_focus = cam_focus.lerp(player.global_position, minf(1.0, delta * 8.0))
		if cam_focus.distance_to(player.global_position) > 30.0: cam_focus = player.global_position
		camera.global_position = cam_focus + off
		camera.look_at(cam_focus + Vector3(0, 0.6, 0))
		sun.directional_shadow_max_distance = 36.0 * clampf(zoom, 1.0, 4.0)   # just past the far edge of the view
	info.text = ("%d fps  gen %.1fs build %.1fs  %d MB   " % [Engine.get_frames_per_second(), gen_ms / 1000.0, build_ms / 1000.0, int(OS.get_static_memory_usage() / 1048576.0)] if Options.get_value("fps_counter") or OS.get_environment("PW3D_SHOT") != "" else "") + 		"%s island %d, %d   %s%s" % [gen.type_name() if gen else "", world_x, world_y, clock.label(), "   cave" if cave != null else ""]
	if map_tex != null and minimap.visible:
		var pp := player.global_position if cave == null else cave_door
		var span: float = minf(MINI_SPANS[mini_zoom], IslandGen.SIZE)
		var half := span * 0.5
		var c := Vector2(pp.x, pp.z)
		if span < IslandGen.SIZE:
			c = c.clamp(Vector2(half, half), Vector2(IslandGen.SIZE - half, IslandGen.SIZE - half))
		else:
			c = Vector2(IslandGen.SIZE, IslandGen.SIZE) * 0.5
		mini_atlas.region = Rect2(c.x - half, c.y - half, span, span)
		var mp := (Vector2(pp.x, pp.z) - mini_atlas.region.position) / span * minimap.size
		mini_marker.position = mp.clamp(Vector2.ZERO, minimap.size)
		mini_zoom_label.text = "All" if span >= IslandGen.SIZE else "%d m" % int(span)

func _build_world() -> void:
	var t0 := Time.get_ticks_msec()
	gen = job.gen
	seed_value = island_seed(job.wx, job.wy)
	built_chunks = job.chunks
	built_water = job.water
	built_lava = job.lava
	job = {}
	if world_root != null: world_root.queue_free()
	features.reset()
	world_root = Node3D.new()
	add_child(world_root)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/terrain.gdshader")
	mat.set_shader_parameter("ground_tex", _ground_layers())
	# Per layer: average colour (rgb) and how much speckle to keep (a);
	# the busiest art is calmed most.
	var calm := PackedFloat32Array()
	calm.resize(24); calm.fill(0.85)
	for id in [7]: calm[id] = 0.4           # badlands
	for id in [2, 6]: calm[id] = 0.6        # rock floor, desert
	for id in [3, 8, 9, 19]: calm[id] = 0.7 # savanna, volcano, ash, salt
	for id in [20, 21]: calm[id] = 0.5      # cave floors
	var li := Image.create(24, 1, false, Image.FORMAT_RGBAF)
	for id in 24:
		var a: Vector3 = _layer_avg[id]
		li.set_pixel(id, 0, Color(a.x, a.y, a.z, calm[id]))
	mat.set_shader_parameter("layer_info", ImageTexture.create_from_image(li))
	mat.set_shader_parameter("strips", load("res://assets/cliff_strips.png"))
	mat.set_shader_parameter("rock_v2", 1.0 if gen.t2 else 0.0)
	mat.set_shader_parameter("size", float(IslandGen.SIZE))
	var kinds := PackedByteArray()
	kinds.resize(IslandGen.SIZE * IslandGen.SIZE * 4)
	for k in IslandGen.SIZE * IslandGen.SIZE:
		kinds[k * 4] = gen.ground_id[k]
		kinds[k * 4 + 1] = gen.strip_id[k]
		kinds[k * 4 + 2] = int(clampf(gen.temp[k], 0.0, 1.0) * 255.0)
		kinds[k * 4 + 3] = 255
	mat.set_shader_parameter("kind_map", ImageTexture.create_from_image(
		Image.create_from_data(IslandGen.SIZE, IslandGen.SIZE, false, Image.FORMAT_RGBA8, kinds)))
	Cave.base_mat = mat
	for arrays in built_chunks:
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = mat
		world_root.add_child(mi)
	built_chunks.clear()
	# Ground height texture: the sea and lakes read their depth from it.
	var img := Image.create_from_data(IslandGen.SIZE, IslandGen.SIZE, false, Image.FORMAT_RF, gen.heights.to_byte_array())
	var ground_tex := ImageTexture.create_from_image(img)
	if gen.t2:
		# v2: the sea reaches as far as the carved ground (river mouths cut
		# below the 1 m map), so it meets the river water instead of
		# stopping short with a hard edge.
		# At the 0.5 m grid itself (a 1 m map drew its shore in steps).
		var F := IslandGen.FS
		var fimg := Image.create_from_data(F, F, false, Image.FORMAT_RF, gen.fine_heights.to_byte_array())
		fimg.convert(Image.FORMAT_RH)
		sea_mat.set_shader_parameter("ground", ImageTexture.create_from_image(fimg))
		sea_mat.set_shader_parameter("res", float(IslandGen.FINE))
	else:
		sea_mat.set_shader_parameter("ground", ground_tex)
	sea_mat.set_shader_parameter("smooth_r", 2.0 if gen.t2 else 0.0)
	var inland := ShaderMaterial.new()
	inland.shader = load("res://shaders/water_inland.gdshader")
	inland.set_shader_parameter("ground", ground_tex)
	inland.set_shader_parameter("size", float(IslandGen.SIZE))
	if gen.t2:
		inland.set_shader_parameter("ground", sea_mat.get_shader_parameter("ground"))   # the 0.5 m ground
		inland.set_shader_parameter("res", float(IslandGen.FINE))
	for arrays in built_water:
		if arrays.is_empty(): continue
		var wmesh := ArrayMesh.new()
		wmesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var wmi := MeshInstance3D.new()
		wmi.mesh = wmesh
		wmi.material_override = inland
		wmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		world_root.add_child(wmi)
	built_water.clear()
	# Rivers, falls included: one strip each (TerrainBuilder.river_arrays).
	var ra := TerrainBuilder.river_arrays(gen) if not gen.t2 else [[]]   # v2: rivers are in the one water sheet
	if not ra[0].is_empty():
		var rmesh := ArrayMesh.new()
		rmesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, ra[0])
		var rmi := MeshInstance3D.new()
		rmi.mesh = rmesh
		var rmat := ShaderMaterial.new()
		rmat.shader = load("res://shaders/river.gdshader")
		rmat.set_shader_parameter("ground", ground_tex)
		rmat.set_shader_parameter("size", float(IslandGen.SIZE))
		rmi.material_override = rmat
		rmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		world_root.add_child(rmi)
	if gen.t2:
		var fall_out: Array = []
		var fa := []   # v2: falls are in the one water sheet; mist at each foot
		for f in gen.falls:
			# As drawn: a fall whose foot was raised to a lake's level is gone.
			var foot_y := gen.surface_at(f[1].x, f[1].z)
			var drop: float = gen.surface_at(f[0].x, f[0].z) - foot_y
			if drop >= 1.5: fall_out.append([Vector3(f[1].x, foot_y, f[1].z), f[2], f[3], drop])
		for mi in fall_out:
			world_root.add_child(_mist3d(mi[0], mi[1], mi[2], mi[3]))
			if mi[3] > 7.0: world_root.add_child(_mist3d(mi[0] + Vector3(0, mi[3] * 0.3, 0), mi[1], mi[2], mi[3], true))
		if not fa.is_empty():
			var fmesh := ArrayMesh.new()
			fmesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, fa)
			var fmi := MeshInstance3D.new()
			fmi.mesh = fmesh
			var fm := ShaderMaterial.new()
			fm.shader = load("res://shaders/fall.gdshader")
			fmi.material_override = fm
			fmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			world_root.add_child(fmi)
	if not gen.t2:
		for f in gen.falls: world_root.add_child(_mist(f))
	var lava := ShaderMaterial.new()
	lava.shader = load("res://shaders/lava.gdshader")
	lava.set_shader_parameter("ground", ground_tex)
	lava.set_shader_parameter("size", float(IslandGen.SIZE))
	for arrays in built_lava:
		if arrays.is_empty(): continue
		var lmesh := ArrayMesh.new()
		lmesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var lmi := MeshInstance3D.new()
		lmi.mesh = lmesh
		lmi.material_override = lava
		lmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		world_root.add_child(lmi)
	print("Lava meshes %d" % world_root.get_children().filter(func(n): return n is MeshInstance3D and n.material_override == lava).size())
	built_lava.clear()
	player.gen = gen
	# One height-map collider for the whole island from the drawn mesh's
	# 0.5 m samples (the 1 m heights let the player sink into cliffs).
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var hm := HeightMapShape3D.new()
	hm.map_width = IslandGen.FS
	hm.map_depth = IslandGen.FS
	hm.map_data = gen.fine_heights
	shape.shape = hm
	shape.scale = Vector3(1.0 / IslandGen.FINE, 1.0, 1.0 / IslandGen.FINE)
	body.position = Vector3((IslandGen.SIZE - 1) * 0.5, 0, (IslandGen.SIZE - 1) * 0.5)
	body.add_child(shape)
	world_root.add_child(body)
	var flora := Flora.place(gen, world_root, seed_value)
	print("Flora %d" % flora)
	clock.island(gen)
	map_tex = MapView.build(gen)
	mini_atlas.atlas = map_tex
	if not keep_waypoints: waypoints.clear()
	keep_waypoints = false
	survival.reset_world(world_root)
	landmarks.build(gen, world_root)
	if gen.t2: print("Rock forms %d" % RockForms.build(gen, world_root))
	var sfx := SpireFx.new()
	world_root.add_child(sfx)
	sfx.build(gen, self)
	legends.build(gen, world_root)
	survival.again.visible = false
	wild.reset(world_root)
	party.changed()
	# Cave mouths against the cliff foot.
	# Each mouth is fixed to its wall, facing out (not turned to the camera).
	for n in gen.caves.size(): world_root.add_child(_cave_mouth(n, mat))
	print("Caves %d %s %s kinds %s systems %s" % [gen.caves.size(), gen.caves, gen.cave_dirs, gen.cave_kinds, gen.cave_sys])
	save.replay()
	var sp := gen.spawn
	if OS.get_environment("PW3D_AT") != "":
		var at := OS.get_environment("PW3D_AT").split(",")
		sp = Vector2(float(at[0]), float(at[1]))
	if arrive != null:
		var a: Vector3 = arrive
		player.global_position = Vector3(a.x, maxf(gen.height_at(a.x, a.z), 0.0) + 0.3, a.z)
	else:
		player.global_position = Vector3(sp.x, gen.height_at(sp.x, sp.y) + 0.3, sp.y)
		cam_focus = player.global_position
		camera.global_position = cam_focus + cam_off()
	arrive = null
	player.velocity = Vector3.ZERO

	player.process_mode = Node.PROCESS_MODE_INHERIT
	wild_calm = 3.0
	if title != null:
		player.process_mode = Node.PROCESS_MODE_DISABLED
		_set_zoom(2.2)
		title.reveal()
	status.text = ""
	build_ms = Time.get_ticks_msec() - t0
	print("Island %s seed %d: gen %d ms, build %d ms" % [gen.type, seed_value, gen_ms, build_ms])
	if OS.get_environment("PW3D_SHOT") != "" and not shot_started:
		shot_started = true
		_shot_run()

var _layers: Texture2DArray

## The painted ground art, one 256 px layer each (128 px squares tiled 2x2).
var _layer_avg := PackedVector3Array()

func _ground_layers() -> Texture2DArray:
	if _layers != null: return _layers
	var images: Array[Image] = []
	var files := Array(DirAccess.get_files_at("res://assets/ground")).filter(func(f): return f.ends_with(".png") or f.ends_with(".png.import"))
	var names := {}
	for f in files: names[f.trim_suffix(".import")] = true
	var sorted := names.keys()
	sorted.sort()
	for f in sorted:
		var img: Image = (load("res://assets/ground/" + f) as Texture2D).get_image()
		if img.is_compressed(): img.decompress()
		img.convert(Image.FORMAT_RGBA8)
		if img.get_width() < 256:
			var big := Image.create(256, 256, false, Image.FORMAT_RGBA8)
			for oy in range(0, 256, img.get_height()):
				for ox in range(0, 256, img.get_width()):
					big.blit_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i(ox, oy))
			img = big
		images.append(img)
		var acc := Vector3.ZERO
		for yy in range(0, img.get_height(), 4):
			for xx in range(0, img.get_width(), 4):
				var c := img.get_pixel(xx, yy)
				acc += Vector3(c.r, c.g, c.b)
		_layer_avg.append(acc / float((img.get_height() / 4) * (img.get_width() / 4)))
	while _layer_avg.size() < 24: _layer_avg.append(Vector3(0.5, 0.5, 0.5))
	_layers = Texture2DArray.new()
	_layers.create_from_images(images)
	return _layers

func CraftingData_REGI() -> Dictionary:
	return preload("res://scripts/crafting_data.gd").REGI_RECIPES[1]

func apply_options() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(0.001, Options.get_value("sound") / 100.0)))
	audio.volume_db = linear_to_db(maxf(0.001, Options.get_value("cries") / 100.0))
	minimap.visible = Options.get_value("minimap")
	Engine.time_scale = Options.get_value("game_speed")
	info.visible = true

func cry(species: String) -> void:
	var path := "res://assets/cries/%s.ogg" % PokemonData.canonical_species(species)
	if ResourceLoader.exists(path):
		audio.stream = load(path)
		audio.play()

func sfx(name: String) -> void:
	var path := "res://assets/sounds/%s.ogg" % name
	if ResourceLoader.exists(path):
		var p := AudioStreamPlayer.new()
		p.stream = load(path)
		add_child(p)
		p.play()
		p.finished.connect(p.queue_free)

func blackout() -> void:
	if cave != null: _leave_cave(false)
	var sp := gen.spawn
	player.gen = gen
	player.global_position = Vector3(sp.x, gen.height_at(sp.x, sp.y) + 0.3, sp.y)

func ground_y(x: float, z: float) -> float:
	return 0.0 if cave != null else gen.height_at(x, z)

func _cave_check(delta: float) -> void:
	cave_cool -= delta
	if gen == null or player.process_mode == Node.PROCESS_MODE_DISABLED or player.flying: return
	var p := player.global_position
	if cave != null:
		if cave_busy: return
		if cave_cool <= 0.0 and cave.down_kind > 0 and Vector2(p.x - cave.down.x, p.z - cave.down.z).length() < 0.6:
			_cave_fade(_cave_floor.bind(1))
			return
		if cave_cool <= 0.0 and cave.depth > 0 and Vector2(p.x - cave.up.x, p.z - cave.up.z).length() < 0.6:
			_cave_fade(_cave_floor.bind(0))
			return
		var e := cave.exit_at(p)
		if e >= 0 and cave_cool <= 0.0: _cave_fade(_leave_cave.bind(true, cave_members[e] if e < cave_members.size() else -1))
		return
	if cave_cool > 0.0 or cave_busy: return
	for n in gen.caves.size():
		var w: Vector2 = gen.cave_spots(n)[1]
		if Vector2(p.x - w.x, p.z - w.y).length() < 0.6:
			_cave_fade(_enter_cave.bind(n))
			return

## Fade to black, swap (cave in/out, floor change), fade back: no camera swing
## or pop on screen.
func _cave_fade(swap: Callable) -> void:
	cave_busy = true
	if cave_fade == null:
		var cl := CanvasLayer.new()
		cl.layer = 20
		add_child(cl)
		cave_fade = ColorRect.new()
		cave_fade.color = Color.BLACK
		cave_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
		cave_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cl.add_child(cave_fade)
	cave_fade.modulate.a = 0.0
	cave_fade.visible = true
	player.process_mode = Node.PROCESS_MODE_DISABLED
	var was := cave
	var tw := create_tween()
	tw.tween_property(cave_fade, "modulate:a", 1.0, 0.18)
	await tw.finished
	if cave == was: swap.call()   # unless something else moved us meanwhile
	player.process_mode = Node.PROCESS_MODE_INHERIT
	for f in 3: await get_tree().process_frame   # let the new place draw once
	tw = create_tween()
	tw.tween_property(cave_fade, "modulate:a", 0.0, 0.3)
	await tw.finished
	cave_fade.visible = false
	cave_busy = false

## Camera straight to its resting spot (yaw and follow), no easing.
func _cam_snap() -> void:
	cam_yaw = 0.0 if cave != null else cam_yaw_to
	MonActor.cam_yaw = cam_yaw
	cam_focus = player.global_position
	camera.global_position = cam_focus + cam_off()
	camera.look_at(cam_focus + Vector3(0, 0.6, 0))

func _enter_cave(n: int) -> void:
	var c: Vector2i = gen.caves[n]
	var strip: int = gen.strip_id[c.y * IslandGen.SIZE + c.x]
	cave_members = gen.cave_members(n)
	cave_n = n
	cave = _make_cave(0)
	player.cave = cave
	player.slide = Vector2i.ZERO
	add_child(cave.root)
	cave_door = gen.cave_spots(n)[2]
	world_root.visible = false
	sea_plane.visible = false
	player.gen = null
	player.global_position = cave.entry_for(maxi(cave_members.find(n), 0))
	_cam_snap()
	clock.in_cave = true
	cave_cool = 1.0
	wild.reset(cave.root)
	survival.stations.append(["PEDESTAL", cave.pedestal])

## A rock arch over the passage cut into the cliff: its face takes the
## island's cliff rock and its top the ground above (same terrain shader),
## with darkness inside.
func _cave_mouth(n: int, mat: Material) -> Node3D:
	if not gen.cave_ground[n]: return _cliff_mouth(n)
	var node := Node3D.new()
	var c := Vector2(gen.caves[n]) + Vector2(0.5, 0.5)
	var d := Vector2(gen.cave_dirs[n])
	var side := Vector2(-d.y, d.x)
	var h: float = gen.heights[gen.caves[n].y * IslandGen.SIZE + gen.caves[n].x]
	var top: float = maxf(gen.cave_tops[n] - 0.08, h + 2.0)
	var t0 := 0.7
	# A ground entrance: the arch stands at the foot of the ramp, its top
	# level with the ground.
	if gen.cave_ground[n]:
		top = h - 0.04
		h -= IslandGen.RAMP
		t0 = IslandGen.RAMP_LEN - 0.3
	var t1 := t0 + 2.2
	var at := func(s: float, t: float, y: float) -> Vector3:
		var p := c + side * s - d * t
		return Vector3(p.x, y, p.y)
	var open_y := func(s: float) -> float:
		var u := absf(s) / 0.95
		return h - 0.4 if u >= 1.0 else minf(h + 0.7 + 1.0 * sqrt(1.0 - u * u), top - 0.45)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var out := Vector3(d.x, 0, d.y)
	# Flush with the land, as in the 3D games: the rock the mouth was cut
	# from comes back as terrain (same heights, colours and material), so
	# the cliff top or the ground over a ground entrance runs on unbroken.
	# Only the face gets a hole: a slightly arched opening with a thin rim.
	var orig: Dictionary = gen.mouth_orig[n] if n < gen.mouth_orig.size() else {}
	var FS := IslandGen.FS
	var F := float(IslandGen.FINE)
	var arch_top := minf(h + 2.0, top - 0.35)
	var arch := func(sv: float) -> float:
		var u := absf(sv) / 0.95
		if u >= 1.0: return h - 0.4
		return minf(h + 1.45 + (arch_top - h - 1.45) * sqrt(1.0 - u * u), arch_top)
	var keep := func(k: int) -> bool:
		if not orig.has(k): return false
		var v := Vector2(k % FS, k / FS) / F - c
		var tv := -v.dot(d)
		if gen.cave_ground[n]: return false
		return float(orig[k]) >= arch_top + 0.2 and tv >= -0.2
	var hy := func(k: int) -> float:
		return float(orig[k]) if orig.has(k) else gen.fine_heights[k]
	for k in orig:
		var i := int(k) % FS
		var j := int(k) / FS
		var corners := [k, k + 1, k + FS, k + FS + 1]
		var ok := true
		for q in corners:
			if not keep.call(q): ok = false
		if not ok: continue
		var pts: Array[Vector3] = []
		var cols := []
		for q in corners:
			pts.append(Vector3(float(q % FS) / F, float(hy.call(q)) + 0.01, float(q / FS) / F))
			cols.append(gen.fine_colors[q])
		var e1: Vector3 = pts[2] - pts[0]
		var e2: Vector3 = pts[1] - pts[0]
		var nrm := e1.cross(e2).normalized()
		if nrm.y < 0.0: nrm = -nrm
		for v in [0, 1, 3, 0, 3, 2]:
			st.set_normal(nrm)
			st.set_color(cols[v])
			st.add_vertex(pts[v])
	# The face: per column, from the opening (or the floor beside it) up to
	# where the rebuilt rock starts.
	var cols_n := 24
	var face_at := func(sv: float) -> Vector2:   # (t, height) of the rock's front edge
		var t := -0.6
		while t < 3.0:
			var p := c + side * sv - d * t
			var k := int(round(p.y * F)) * FS + int(round(p.x * F))
			if keep.call(k): return Vector2(t, hy.call(k))
			t += 0.25
		# Ground entrance: the wall's top is the ground just past it.
		var g := c + side * sv - d * (t0 + 0.6)
		return Vector2(t0, gen.height_at(g.x, g.y) + 0.02)
	var rimc := gen.fine_colors[int(round(c.y * F)) * FS + int(round(c.x * F))]
	# A ground entrance: the pit's own rock end is the wall; just the dark
	# arch on it (anything built there stood out of the ground).
	var half := 1.45
	if gen.cave_ground[n]: cols_n = 0
	for q in cols_n:
		var s0 := -half + 2.0 * half * q / cols_n
		var s1 := -half + 2.0 * half * (q + 1) / cols_n
		var a0: Vector2 = face_at.call(s0)
		var a1: Vector2 = face_at.call(s1)
		var y0: float = arch.call(s0)
		var y1: float = arch.call(s1)
		var p: Array[Vector3] = [at.call(s0, a0.x, y0), at.call(s1, a1.x, y1), at.call(s1, a1.x, a1.y), at.call(s0, a0.x, a0.y)]
		_mouth_quad(st, p[0], p[1], p[2], p[3], out, [rimc, rimc, rimc, rimc])
		# Ceiling of the opening, back into the dark.
		if y0 > h or y1 > h:
			var deep := 0.06 if gen.cave_ground[n] else 2.2
			_mouth_quad(st, p[0], p[1], at.call(s1, a1.x + deep, y1), at.call(s0, a0.x + deep, y0), Vector3.DOWN, [rimc, rimc, rimc, rimc])
			# Rim: a thin lip of rock standing out round the arch (cliffs).
			if gen.cave_ground[n]: continue
			var o := out * 0.14
			_mouth_quad(st, p[0] + o, p[1] + o, p[1] + o + Vector3(0, 0.28, 0), p[0] + o + Vector3(0, 0.28, 0), out, [rimc, rimc, rimc, rimc])
			_mouth_quad(st, p[0], p[1], p[1] + o, p[0] + o, Vector3.DOWN, [rimc, rimc, rimc, rimc])
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	node.add_child(mi)
	# Darkness: a black back wall and floor fading in from the opening.
	var dk := SurfaceTool.new()
	dk.begin(Mesh.PRIMITIVE_TRIANGLES)
	var black := Color(0, 0, 0, 1)
	var clear := Color(0, 0, 0, 0)
	var back := t0 + (0.08 if gen.cave_ground[n] else 1.6)
	if gen.cave_ground[n]:
		var wall_t := func(sv: float) -> float:
			var t := t0 - 0.5
			while t < t0 + 1.5:
				var g := c + side * sv - d * t
				if gen.height_at(g.x, g.y) > h + 1.0: return t
				t += 0.05
			return t0
		for q in 16:
			var s0 := -0.95 + 1.9 * q / 16.0
			var s1 := -0.95 + 1.9 * (q + 1) / 16.0
			var w0: float = wall_t.call(s0) - 0.06
			var w1: float = wall_t.call(s1) - 0.06
			_mouth_quad(dk, at.call(s0, w0, h - 0.2), at.call(s1, w1, h - 0.2), at.call(s1, w1, arch.call(s1)), at.call(s0, w0, arch.call(s0)), out, [black, black, black, black])
	else:
		_mouth_quad(dk, at.call(-1.0, back, h - 0.2), at.call(1.0, back, h - 0.2), at.call(1.0, back, minf(h + 1.8, arch_top)), at.call(-1.0, back, minf(h + 1.8, arch_top)), out, [black, black, black, black])
	_mouth_quad(dk, at.call(-1.0, t0 - 0.3, h + 0.03), at.call(1.0, t0 - 0.3, h + 0.03), at.call(1.0, back, h + 0.03), at.call(-1.0, back, h + 0.03), Vector3.UP, [clear, clear, black, black])
	var dmi := MeshInstance3D.new()
	dmi.mesh = dk.commit()
	var dm := StandardMaterial3D.new()
	dm.vertex_color_use_as_albedo = true
	dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dm.cull_mode = BaseMaterial3D.CULL_DISABLED
	dmi.material_override = dm
	dmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(dmi)
	return node

const STRIP_ROCK := ["Forest", "Desert", "Swamp", "Snow", "Forest", "Badlands", "Volcanic", "Forest"]

## A cliff mouth: the cliff stays whole; a ring of chunky rocks (the cliff's
## own rock) frames a dark arched opening set on its face.
func _cliff_mouth(n: int) -> Node3D:
	var node := Node3D.new()
	var c := Vector2(gen.caves[n]) + Vector2(0.5, 0.5)
	var d := Vector2(gen.cave_dirs[n])
	var side := Vector2(-d.y, d.x)
	var h: float = gen.heights[gen.caves[n].y * IslandGen.SIZE + gen.caves[n].x]
	var f: float = gen.cave_face[n]
	var at := func(sv: float, t: float, y: float) -> Vector3:
		var p := c + side * sv - d * t
		return Vector3(p.x, y, p.y)
	var out := Vector3(d.x, 0, d.y)
	var back: Vector2i = gen.caves[n] - gen.cave_dirs[n] * 3
	var strip := clampi(gen.strip_id[back.y * IslandGen.SIZE + back.x], 0, STRIP_ROCK.size() - 1)
	var rock_m := Props3D.biome_mat(STRIP_ROCK[strip])
	if gen.cave_kinds[n] == Cave.KIND.ICE: rock_m = Props3D.named_mat("ice")
	# Opening: 1.7 m wide, 2.1 m high, round-topped.
	var hw := 0.85
	var oh := 2.1
	var edge := func(a: float) -> Vector2:   # a: 0 right foot .. PI left foot
		var e := Vector2(cos(a) * hw, 0.0)
		e.y = (oh - hw) + sin(a) * hw if a > 0.0 and a < PI else 0.0
		return e
	var dk := SurfaceTool.new()
	dk.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ctr: Vector3 = at.call(0.0, f - 0.02, h + 0.9)
	var ring: Array[Vector3] = []
	ring.append(at.call(hw, f - 0.02, h - 0.3))
	for k in 17:
		var a := PI * k / 16.0
		ring.append(at.call(cos(a) * hw, f - 0.02, h + (oh - hw) + sin(a) * hw))
	ring.append(at.call(-hw, f - 0.02, h - 0.3))
	ring.append(ring[0])   # close along the floor
	for k in ring.size() - 1:
		for tri in [[ctr, ring[k], ring[k + 1]], [ctr, ring[k + 1], ring[k]]]:
			for v in tri:
				dk.set_normal(out)
				dk.set_color(Color.BLACK)
				dk.add_vertex(v)
	# Floor going dark into the opening.
	var fl := [at.call(-hw, f - 0.55, h + 0.03), at.call(hw, f - 0.55, h + 0.03), at.call(hw, f - 0.02, h + 0.03), at.call(-hw, f - 0.02, h + 0.03)]
	var fc := [Color(0, 0, 0, 0), Color(0, 0, 0, 0), Color(0, 0, 0, 0.9), Color(0, 0, 0, 0.9)]
	for tri in [[0, 1, 2], [0, 2, 3], [0, 2, 1], [0, 3, 2]]:
		for v in tri:
			dk.set_normal(Vector3.UP)
			dk.set_color(fc[v])
			dk.add_vertex(fl[v])
	var dmi := MeshInstance3D.new()
	dmi.mesh = dk.commit()
	var dm := StandardMaterial3D.new()
	dm.vertex_color_use_as_albedo = true
	dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dmi.material_override = dm
	dmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(dmi)
	# The frame: rocks along the opening's edge, half sunk in the cliff.
	var rng := RandomNumberGenerator.new()
	rng.seed = gen.seed_value * 31 + n
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var count := 11
	for k in count:
		var a := PI * k / float(count - 1)
		var e: Vector2 = edge.call(a)
		var nrm2 := Vector2(cos(a), sin(a)) if a > 0.05 and a < PI - 0.05 else Vector2(signf(cos(a)), 0.0)
		var rad := 0.42 + (0.08 if absf(a - PI * 0.5) < 0.5 else 0.0)
		var sv := e.x + nrm2.x * rad
		var y := h + e.y + nrm2.y * rad
		if k == 0 or k == count - 1: y = h + 0.25
		var w := rng.randf_range(0.8, 1.05) * (1.15 if absf(a - PI * 0.5) < 0.4 else 1.0)
		var b := Basis(Vector3.UP, rng.randf() * TAU).rotated(out.cross(Vector3.UP).normalized(), rng.randf_range(-0.3, 0.3))
		Props3D._rock_st(st, rng, w, "block", Transform3D(b, at.call(sv, f - 0.12, y - w * 0.3)))
	# Feet: a second rock low down each side, and one sitting on the lintel.
	for sgn in [-1.0, 1.0]:
		var w := rng.randf_range(0.7, 0.95)
		Props3D._rock_st(st, rng, w, "boulder", Transform3D(Basis(Vector3.UP, rng.randf() * TAU), at.call(sgn * (hw + 0.85), f - 0.05, h - 0.1)))
	Props3D._rock_st(st, rng, 1.1, "slab", Transform3D(Basis(Vector3.UP, rng.randf() * TAU), at.call(rng.randf_range(-0.3, 0.3), f + 0.05, h + oh + 0.35)))
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = rock_m
	node.add_child(mi)
	return node

## A quad drawn both ways round (the arch is seen from any camera angle).
static func _mouth_quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, e: Vector3, nrm: Vector3, cols := []) -> void:
	var pts := [a, b, c, e]
	for order in [[0, 1, 2, 0, 2, 3], [0, 2, 1, 0, 3, 2]]:
		for v in order:
			st.set_normal(nrm)
			if not cols.is_empty(): st.set_color(cols[v])
			else: st.set_color(Color.WHITE)
			st.add_vertex(pts[v])

func _make_cave(floor_depth: int) -> Cave:
	var c: Vector2i = gen.caves[cave_n]
	var strip: int = gen.strip_id[c.y * IslandGen.SIZE + c.x]
	var sd := seed_value * 7 + gen.cave_sys[cave_n]
	# Grey mountain stone inside, basalt on volcanic rock.
	var rock: int = {Cave.KIND.ICE: 3, Cave.KIND.STORM: 7, Cave.KIND.MAGMA: 6}.get(gen.cave_kinds[cave_n], 6 if strip == 6 else 7)
	return Cave.new(sd if floor_depth == 0 else sd * 31 + 1, rock, gen.cave_kinds[cave_n], cave_members.size(), floor_depth)

## Down the pit or ladder (1), or back up the ladder (0).
func _cave_floor(to_depth: int) -> void:
	cave.root.queue_free()
	survival.stations = survival.stations.filter(func(s): return s[0] != "PEDESTAL")
	cave = _make_cave(to_depth)
	player.cave = cave
	add_child(cave.root)
	var at := cave.entry_for(0)
	if to_depth == 0:
		# Beside the pit, on open floor.
		for a8 in 8:
			var q := cave.down + Vector3.FORWARD.rotated(Vector3.UP, -PI / 2 + TAU * a8 / 8.0) * 1.9
			if not cave.blocked(q.x, q.z):
				at = q + Vector3(0, 0.1, 0)
				break
		survival.stations.append(["PEDESTAL", cave.pedestal])
	player.global_position = at
	player.velocity = Vector3.ZERO
	_cam_snap()
	wild.reset(cave.root)
	cave_cool = 1.2

func _leave_cave(back: bool, out_of := -1) -> void:
	if out_of >= 0: cave_door = gen.cave_spots(out_of)[2]
	cave.root.queue_free()
	cave = null
	player.cave = null
	player.slide = Vector2i.ZERO
	survival.stations = survival.stations.filter(func(s): return s[0] != "PEDESTAL")
	if world_root != null: wild.reset(world_root)
	clock.in_cave = false
	sea_plane.visible = true
	if world_root != null: world_root.visible = true
	if back:
		player.gen = gen
		player.global_position = cave_door
	_cam_snap()
	cave_cool = 1.5

## Test: every cave gets a shot inside; a cave system is left by another
## exit and must land at that exit's mouth.
func _test_caves(prefix: String) -> void:
	# Every cave: a shot inside; a cave system: out the other exit
	# lands at the other mouth.
	if cave != null: _leave_cave(true)
	for n in gen.caves.size():
		# The mouth from outside, camera turned to face it.
		var dd: Vector2i = gen.cave_dirs[n]
		cam_yaw_to = atan2(float(dd.x), float(dd.y))
		player.global_position = gen.cave_spots(n)[2] + Vector3(dd.x, 0, dd.y) * (3.5 if gen.cave_ground[n] else 1.2)
		cave_cool = 3.0
		cam_focus = player.global_position
		camera.global_position = cam_focus + cam_off()
		for f in 40: await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png(prefix + "_mouth%d.png" % n)
		# Walk in like a player: away from the camera, into the mouth.
		cam_yaw = cam_yaw_to
		cave_cool = 0.0
		Input.action_press("ui_up")
		for f in 900:
			await get_tree().process_frame
			if cave != null and not cave_busy: break
		Input.action_release("ui_up")
		print("TEST cave ", n, " ground ", gen.cave_ground[n], " walked in ", cave != null, " at ", player.global_position, " want ", gen.cave_spots(n)[1])
		if cave != null: _leave_cave(true)
		cam_yaw_to = 0.0
		cam_yaw = 0.0
		for f in 20: await get_tree().process_frame
		_enter_cave(n)
		for f in 120: await get_tree().process_frame
		print("TEST cave ", n, " kind ", cave.kind, " fps ", Engine.get_frames_per_second(), " draws ", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), " prims ", Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME), " frame ms ", Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0)
		for f in 30: await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png(prefix + "_cave%d_exit.png" % n)
		player.global_position += Vector3(0, 0, -6)
		cam_focus = player.global_position
		camera.global_position = cam_focus + cam_off()
		for f in 20: await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png(prefix + "_cave%d.png" % n)
		if cave.down_kind > 0:
			var dk := cave.down_kind
			player.global_position = cave.down + Vector3(0, 0.1, 0)
			cave_cool = 0.0
			for f in 10: await get_tree().process_frame
			var low := cave.depth
			for f in 20: await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(prefix + "_cave%d_low.png" % n)
			player.global_position = cave.up + Vector3(0, 0.1, 0)
			cave_cool = 0.0
			for f in 10: await get_tree().process_frame
			print("TEST cave ", n, " down kind ", dk, " reached floor ", low, " back up ", cave.depth == 0, " beside pit ", Vector2(player.global_position.x - cave.down.x, player.global_position.z - cave.down.z).length())
			player.global_position = cave.down + Vector3(0, 0, 3)
			cam_focus = player.global_position
			camera.global_position = cam_focus + cam_off()
			for f in 20: await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(prefix + "_cave%d_pit.png" % n)
			player.global_position = cave.entry_for(0)
		var mem := cave_members.duplicate()
		var other := -1
		if mem.size() > 1:
			var e := (mem.find(n) + 1) % mem.size()
			player.global_position = cave.entry_for(e)
			cave_cool = 0.0
			Input.action_press("ui_down")
			for f in 900:
				await get_tree().process_frame
				if cave == null and not cave_busy: break
			Input.action_release("ui_down")
			other = mem[e]
		if cave != null: _leave_cave(true)
		var door: Vector3 = gen.cave_spots(other if other >= 0 else n)[2]
		print("TEST cave ", n, " kind ", gen.cave_kinds[n], " exits ", mem.size(), " out at mouth ", other, " near door ", player.global_position.distance_to(door) < 2.0)
		cave_cool = 2.0
		print("TEST cave pos ", player.global_position)

## Screen stick value that walks the world direction w.
func _pad_for(w: Vector2) -> Vector2:
	var sy := sin(MonActor.cam_yaw)
	var cy := cos(MonActor.cam_yaw)
	return Vector2(w.x * cy - w.y * sy, w.x * sy + w.y * cy)

func _cell_go(c: Vector2i) -> void:
	player.global_position = Cave.ORIGIN + Vector3(c.x + 0.5, 0.05, c.y + 0.5)
	player.velocity = Vector3.ZERO
	for f in 3: await get_tree().physics_frame

## Storm Peak: a live band throws you back; room 1 crossed on foot by
## waiting at each band for it to go quiet.
func _test_storm() -> void:
	var r0: Rect2i = Cave.ICE_ROOMS[0][0]
	var col := 7
	var start: Vector2i = Cave.ICE_ROOMS[0][1][0]
	# Zap: stand on the first band while it strikes.
	var bc := Vector2i(col, 31)
	while cave.band_state(bc) != 2: await get_tree().physics_frame
	await _cell_go(bc)
	for f in 3: await get_tree().process_frame
	print("TEST storm zap back ", cave.cell_of(player.global_position.x, player.global_position.z) == start)
	# Cross room 1 northward: before each band, wait for it to go quiet.
	await _cell_go(start)
	var ok := true
	var row := start.y
	while row > r0.position.y:
		var nxt := row - 1
		if cave.band_state(Vector2i(col, nxt)) != 0 or cave.band_state(Vector2i(col, nxt - 1)) != 0:
			pad.value = Vector2.ZERO
			for f in 400:
				await get_tree().physics_frame
				var t := fmod(cave.storm_t + float(cave.bands[maxi(cave.band[nxt * cave.W + col], cave.band[(nxt - 1) * cave.W + col]) - 1][1]), Cave.STORM_PERIOD)
				if cave.band_state(Vector2i(col, nxt)) == 0 and cave.band_state(Vector2i(col, nxt - 1)) == 0 and t < Cave.STORM_PERIOD - 1.0: break
		pad.value = Vector2(0, -1)
		var goal := Cave.ORIGIN.z + nxt + 0.5
		for f in 200:
			await get_tree().physics_frame
			if player.global_position.z <= goal: break
		pad.value = Vector2.ZERO
		player.global_position.x = Cave.ORIGIN.x + col + 0.5
		var here := cave.cell_of(player.global_position.x, player.global_position.z)
		if here.y > nxt:
			ok = false
			print("TEST storm stuck at ", here, " want row ", nxt)
			break
		row = here.y
	print("TEST storm room 1 crossed ", ok, " at ", cave.cell_of(player.global_position.x, player.global_position.z))

## Caldera Nest: every boulder pushed into its lava with the pad, each room
## then crossable; a stray push is undone at the room's way in.
func _test_magma() -> void:
	# Reset: shove room 1's boulder sideways, step into the way in.
	var b0: Vector2i = cave.boulder_start[0][0]
	await _cell_go(b0 + Vector2i(-1, 0))
	pad.value = Vector2(1, 0)
	for f in 60: await get_tree().physics_frame
	pad.value = Vector2.ZERO
	var moved := not cave.boulders.has(b0)
	await _cell_go(Cave.ICE_ROOMS[0][1][0])
	for f in 5: await get_tree().process_frame
	print("TEST magma stray push ", moved, " reset ", cave.boulders.has(b0))
	for n in Cave.ICE_ROOMS.size():
		var down := n == 2
		var d := Vector2i(0, 1) if down else Vector2i(0, -1)
		for b: Vector2i in cave.boulder_start[n]:
			await _cell_go(b - d)
			pad.value = Vector2(d)
			for f in 400:
				await get_tree().physics_frame
				if not cave.boulders.has(cave.cell_of(player.global_position.x + d.x * 0.75, player.global_position.z + d.y * 0.75)) and not _boulder_on(b, d): break
			pad.value = Vector2.ZERO
		print("TEST magma room ", n, " crossed ", cave.room_crossed(n), " boulders left ", cave.boulders.size())

## Any boulder still on the line from b along d (test helper).
func _boulder_on(b: Vector2i, d: Vector2i) -> bool:
	for t in 8:
		if cave.boulders.has(b + d * t): return true
	return false

## Test: the Frozen Spire. Each ice room played with the pad (slides must
## stop where the solver says), out the summit exit, flying in blacks you
## out, Articuno on the nest in winter, and the blizzard ends once caught.
## Test: a wild Pokémon and the player each walked straight at a tree and a
## rock; neither may end up inside it.
func _test_phys() -> void:
	debug.flags["no_wild"] = true
	var calm := func() -> void:
		if battle.active: battle._end(false)
	get_tree().physics_frame.connect(calm)
	var done := {}
	for p: Vector3 in Flora.shapes.keys():
		var nm := ""
		for o in Flora.objects:
			if o[1] == p: nm = o[0]
		var kind := "tree" if nm.contains("tree") else ("rock" if nm.contains("rock") else "")
		if kind == "" or done.has(kind) or p.distance_to(player.global_position) > 300.0: continue
		var r: float = (Flora.shapes[p].shape as CylinderShape3D).radius
		var flat := true
		for a in 8:
			var q := Vector2(p.x, p.z) + Vector2.from_angle(a * TAU / 8) * 2.5
			if absf(gen.height_at(q.x, q.y) - p.y) > 0.3 or gen.water_depth(q.x, q.y) > 0.0: flat = false
		if not flat: continue
		done[kind] = true
		# A wild one walks from 2.5 m west to 2.5 m east.
		var m := MonActor.new()
		wild.root.add_child(m)
		m.setup(BattleEngine.make_pokemon("rattata", 5))
		m.position = Vector3(p.x - 2.5, p.y, p.z + 0.05)
		var closest := 99.0
		for f in 240:
			await get_tree().process_frame
			m.step_to(Vector3(p.x + 2.5, p.y, p.z + 0.05), 1.0 / 60.0, ground_y)
			closest = minf(closest, Vector2(m.position.x - p.x, m.position.z - p.z).length())
		print("TEST phys mon vs ", nm, " r ", snappedf(r, 0.01), " closest ", snappedf(closest, 0.01), " ended x ", snappedf(m.position.x - p.x, 0.01))
		m.queue_free()
		# The player walks into it from the west.
		player.global_position = Vector3(p.x - 2.0, p.y + 0.2, p.z + 0.05)
		cam_yaw = 0.0
		cam_yaw_to = 0.0
		pad.value = _pad_for(Vector2(1, 0))
		var pc := 99.0
		for f in 120:
			await get_tree().physics_frame
			pc = minf(pc, Vector2(player.global_position.x - p.x, player.global_position.z - p.z).length())
		pad.value = Vector2.ZERO
		print("TEST phys player vs ", nm, " closest ", snappedf(pc, 0.01), " (r ", snappedf(r + 0.32, 0.01), " apart at touch)")
		if done.size() == 2: break

func _test_spire() -> void:
	if gen.spire.x < 0:
		print("TEST spire none")
		return
	var sn := gen.cave_sys.find(1000)
	print("TEST spire at ", gen.spire, " mouths ", sn, " ", gen.cave_members(sn))
	if OS.get_environment("PW3D_NOWILD") != "": debug.flags["no_wild"] = true
	_enter_cave(sn)
	MonActor.cam_yaw = 0.0
	cam_yaw = 0.0
	cam_yaw_to = 0.0
	# Wild battles would stop the slides: end them as they start.
	var calm := func() -> void:
		if battle.active and not battle.ctx.has("legend"): battle._end(false)
	get_tree().physics_frame.connect(calm)
	if OS.get_environment("PW3D_PROF") != "":
		for rep in 2:
			var t3 := Time.get_ticks_usec()
			var w3 := 0
			for f in 30:
				var t2 := Time.get_ticks_usec()
				await get_tree().process_frame
				w3 = maxi(w3, Time.get_ticks_usec() - t2)
				if Time.get_ticks_usec() - t2 > 100000: print("PROF long frame ", f, " ms ", (Time.get_ticks_usec() - t2) / 1000.0, " proc ", Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, " phys ", Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, " nav ", Performance.get_monitor(Performance.TIME_NAVIGATION_PROCESS) * 1000.0)
			print("PROF entry ", rep, " worst ms ", w3 / 1000.0)
			_leave_cave(false)
			for f in 30: await get_tree().process_frame
			_enter_cave(sn)
		for i in 12:
			var t1 := Time.get_ticks_usec()
			var worst := 0
			for f in 20:
				var t2 := Time.get_ticks_usec()
				await get_tree().process_frame
				worst = maxi(worst, Time.get_ticks_usec() - t2)
			print("PROF t ", i, " avg ms ", (Time.get_ticks_usec() - t1) / 20000.0, " worst ms ", worst / 1000.0, " bodies ", Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS), " pairs ", Performance.get_monitor(Performance.PHYSICS_3D_COLLISION_PAIRS))
	for f in 120: await get_tree().process_frame
	print("TEST spire cave fps ", Engine.get_frames_per_second(), " draws ", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), " prims ", Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME), " objs ", Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME), " frame ms ", Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, " phys ms ", Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0)
	if OS.get_environment("PW3D_PROF") != "":
		for ch in get_children():
			if not (ch is Node) or ch == player: continue
			var was: int = ch.process_mode
			ch.process_mode = Node.PROCESS_MODE_DISABLED
			for f in 90: await get_tree().process_frame
			print("PROF off ", ch.name, " ", ch.get_class(), " fps ", Engine.get_frames_per_second())
			ch.process_mode = was
		var t0 := Time.get_ticks_usec()
		for f in 60: await get_tree().process_frame
		print("PROF base fps ", Engine.get_frames_per_second(), " avg ms ", (Time.get_ticks_usec() - t0) / 60000.0)
		get_tree().quit()
		return
	print("TEST spire cave kind ", cave.kind, " bands ", cave.bands.size(), " boulders ", cave.boulders.size(), " lava ", cave.lava.size())
	if cave.kind == Cave.KIND.STORM: await _test_storm()
	if cave.kind == Cave.KIND.MAGMA: await _test_magma()
	for n in (Cave.ICE_ROOMS.size() if cave.kind == Cave.KIND.ICE else 0):
		var route := cave.ice_route(n)
		var dc: Vector2i = Cave.ICE_ROOMS[n][1][0]
		player.global_position = Cave.ORIGIN + Vector3(dc.x + 0.5, 0.05, dc.y + 0.5)
		player.slide = Vector2i.ZERO
		for f in 5: await get_tree().physics_frame
		var ok := not route.is_empty()
		for step in route:
			var d: Vector2i = step[0]
			pad.value = Vector2(d)
			for f in 40:
				await get_tree().physics_frame
				if player.slide != Vector2i.ZERO: break
			pad.value = Vector2.ZERO
			for f in 600:
				await get_tree().physics_frame
				if player.slide == Vector2i.ZERO: break
			# Walking along a door's floor: settle on the cell.
			var at := cave.cell_of(player.global_position.x, player.global_position.z)
			if at != step[1]:
				var want: Vector2i = step[1]
				if not cave.is_ice(at) and not cave.is_ice(want):
					player.global_position = Cave.ORIGIN + Vector3(want.x + 0.5, 0.05, want.y + 0.5)
					continue
				print("TEST spire room ", n, " slide ", d, " ended ", at, " want ", want)
				ok = false
				break
		print("TEST spire room ", n, " moves ", route.size(), " solved ", ok)
	# Out the summit exit.
	var e := gen.cave_members(sn).size() - 1
	player.global_position = cave.entry_for(e) + Vector3(0, 0, 1.0)
	pad.value = Vector2(0, 1)
	for f in 600:
		await get_tree().physics_frame
		if cave == null and not cave_busy: break
	pad.value = Vector2.ZERO
	var p := player.global_position
	print("TEST spire out ", cave == null, " at height ", snappedf(p.y, 0.1), " summit ", Vector2(p.x, p.z).distance_to(gen.spire) < gen.spire_r)
	# Nest: winter only.
	for f in 30: await get_tree().process_frame
	get_tree().physics_frame.disconnect(calm)
	wild.mons.map(func(m): m.queue_free())
	wild.mons.clear()
	if battle.active: battle._end(false)
	print("TEST spire nest ", gen.spire_bird, " season ", clock.season(), " here ", legends.bird_here(), " weather ", clock.weather)
	if legends.bird_here():
		player.global_position = legends.nest.position + Vector3(0.8, 0.2, 0)
		for f in 30: await get_tree().process_frame
		print("TEST spire battle ", battle.active, " ", battle.ctx)
		if battle.active:
			battle._end(false)
			print("TEST spire fled: back today ", legends.articuno_here())
			legends.missed.clear()
			player.global_position = legends.nest.position + Vector3(0.8, 0.2, 0)
			legends.cool = 0.0
			for f in 30: await get_tree().process_frame
			battle._end(true, true)
			for f in 30: await get_tree().process_frame
			print("TEST spire caught ", legends.caught, " weather ", clock.weather, " forced '", clock.forced, "'")
			legends.caught.clear()
	# Fly in: knocked out, back at the spawn.
	var far := gen.spire + Vector2(120, 0)
	player.global_position = Vector3(far.x, 6, far.y)
	player.take_off("pidgeot")
	for f in 600:
		player.global_position.x -= 0.4
		await get_tree().physics_frame
		if not player.flying: break
	p = player.global_position
	print("TEST spire fly: flying ", player.flying, " at spawn ", Vector2(p.x, p.z).distance_to(gen.spawn) < 3.0)

## Test: ride up the tallest waterfall (with and without Waterfall), then
## swim out to sea without Surf.
func _test_water() -> void:
	var from := Vector3(gen.spawn.x, gen.height_at(gen.spawn.x, gen.spawn.y) + 0.1, gen.spawn.y)
	player.can_climb = false
	if not gen.falls.is_empty():
		var fs := gen.falls.duplicate()
		fs.sort_custom(func(x, y): return x[0].y - x[1].y > y[0].y - y[1].y)
		var f: Array = fs[0]
		var flow: Vector2 = f[2]
		for wf in [false, true]:
			var at: Vector2 = Vector2(f[1].x, f[1].z) + flow * 1.5
			player.global_position = Vector3(at.x, gen.height_at(at.x, at.y) + gen.water_depth(at.x, at.y) - 0.35, at.y)
			player.can_surf = true
			player.surfing = true
			player.can_waterfall = wf
			pad.value = _pad_for(-flow)
			for i in 1200: await get_tree().physics_frame
			pad.value = Vector2.ZERO
			print("TEST waterfall ", wf, " foot ", snappedf(f[1].y, 0.1), " top ", snappedf(f[0].y, 0.1), " now ", snappedf(player.global_position.y, 0.1), " surfing ", player.surfing)
	else:
		print("TEST waterfall none on this island")
	# Swim: from the spawn straight out to the nearest open sea.
	player.can_surf = false
	player.can_waterfall = false
	player.climb_path.clear()
	player.surfing = false
	var best := Vector2.ZERO
	for r in range(4, 200, 2):
		for a in 32:
			var q := Vector2(from.x, from.z) + Vector2.from_angle(a * TAU / 32.0) * r
			if gen.water_depth(q.x, q.y) > 3.0:
				best = Vector2.from_angle(a * TAU / 32.0)
				break
		if best != Vector2.ZERO: break
	player.global_position = from
	pad.value = _pad_for(best)
	var far := 0.0
	for i in 900:
		await get_tree().physics_frame
		if player.swimming: far = maxf(far, gen.water_depth(player.global_position.x, player.global_position.z))
	pad.value = Vector2.ZERO
	print("TEST swim dir ", best, " end depth ", snappedf(gen.water_depth(player.global_position.x, player.global_position.z), 0.1), " deepest ", snappedf(far, 0.1), " swimming ", player.swimming, " out ", snappedf(Vector2(player.global_position.x - from.x, player.global_position.z - from.z).length(), 0.1), " m")
	player.global_position = from

## Test: walk into the nearest 2-8 m cliff with Rock Climb on.
func _test_climb(from: Vector3, stop_at := 0) -> void:
	# Rock Climb: walk into the nearest 2-8 m cliff.
	var cl := Vector3.ZERO
	var cd := Vector2.ZERO
	for r in range(4, 120, 2):
		for a8 in 16:
			var dd := Vector2.from_angle(a8 * TAU / 16.0)
			var c := Vector2(from.x, from.z) + Vector2.from_angle(a8 * 0.7 + r) * r
			var h0 := gen.height_at(c.x, c.y)
			var h1 := gen.height_at(c.x + dd.x * 3.0, c.y + dd.y * 3.0)
			var h2 := gen.height_at(c.x + dd.x * 4.0, c.y + dd.y * 4.0)
			if h1 - h0 > 1.6 and h1 - h0 < 8.0 and absf(h2 - h1) < 0.3 and gen.water_depth(c.x, c.y) == 0.0 and absf(gen.height_at(c.x - dd.x, c.y - dd.y) - h0) < 0.3:
				cl = Vector3(c.x, h0 + 0.1, c.y)
				cd = dd
				break
		if cl != Vector3.ZERO: break
	if cl != Vector3.ZERO:
		player.global_position = cl
		player.can_climb = true
		var sy := sin(MonActor.cam_yaw)
		var cy := cos(MonActor.cam_yaw)
		pad.value = Vector2(cd.x * cy - cd.y * sy, cd.x * sy + cd.y * cy)
		var y0 := player.global_position.y
		for f in 300:
			await get_tree().physics_frame
			if stop_at > 0 and not player.climb_path.is_empty():
				for g in stop_at: await get_tree().physics_frame
				cam_focus = player.global_position
				player.set_physics_process(false)
				return
		pad.value = Vector2.ZERO
		print("TEST climb from ", snappedf(y0, 0.1), " to ", snappedf(player.global_position.y, 0.1), " at ", cl.round(), " dir ", cd)
	else:
		print("TEST climb no cliff found")

## Test hook: PW3D_SHOT=<prefix> saves screenshots after the island is built
## (at the spawn, at a cliff, and an overview), then quits.
func _shot_run() -> void:
	var prefix := OS.get_environment("PW3D_SHOT")
	for f in 40: await get_tree().process_frame
	if OS.get_environment("PW3D_FRAMES") != "":
		# Mock-up frames: no HUD, raw RGB per frame (run with --fixed-fps).
		for c in get_children():
			if c is CanvasLayer: c.visible = false
		minimap.visible = false
		if OS.get_environment("PW3D_FALL") != "" and not gen.falls.is_empty():
			var fs := gen.falls.duplicate()
			fs.sort_custom(func(x, y): return x[0].y - x[1].y > y[0].y - y[1].y)
			var fl: Array = fs[clampi(int(OS.get_environment("PW3D_FALL")), 0, fs.size() - 1)]
			var fd: Vector2 = fl[2]
			var back := float(OS.get_environment("PW3D_BACK")) if OS.get_environment("PW3D_BACK") != "" else 6.0
			var fat := Vector2(fl[1].x, fl[1].z) + fd * back
			player.global_position = Vector3(fat.x, gen.height_at(fat.x, fat.y) + 0.2, fat.y)
			cam_yaw_to = atan2(fd.x, fd.y) + deg_to_rad(float(OS.get_environment("PW3D_YAW")) if OS.get_environment("PW3D_YAW") != "" else 0.0)
			cam_yaw = cam_yaw_to
			cam_focus = player.global_position
			print("FALL drop ", fl[0].y - fl[1].y, " at ", fat)
		if OS.get_environment("PW3D_RIVER") != "" and not gen.river_runs.is_empty():
			var rr: Dictionary = gen.river_runs[clampi(int(OS.get_environment("PW3D_RIVER")), 0, gen.river_runs.size() - 1)]
			var rp: PackedVector2Array = rr.pts
			var mp := rp[int(rp.size() * 0.55)]
			var md := (rp[mini(int(rp.size() * 0.55) + 4, rp.size() - 1)] - mp).normalized()
			var side := Vector2(-md.y, md.x) * 7.0
			player.global_position = Vector3(mp.x + side.x, gen.height_at(mp.x + side.x, mp.y + side.y) + 0.2, mp.y + side.y)
			cam_yaw_to = atan2(md.x, md.y) + deg_to_rad(float(OS.get_environment("PW3D_YAW")) if OS.get_environment("PW3D_YAW") != "" else 0.0)
			cam_yaw = cam_yaw_to
			cam_focus = player.global_position
			print("RIVER at ", mp)
		var pose := OS.get_environment("PW3D_POSE")
		if pose == "surf" or pose == "swim":
			var sp0 := Vector2(player.global_position.x, player.global_position.z)
			var spot := sp0
			for r in range(2, 200):
				for a in 24:
					var q := sp0 + Vector2.from_angle(a * TAU / 24.0) * r
					if gen.water_depth(q.x, q.y) > (1.5 if pose == "surf" else 0.8) and (pose == "surf" or player._swim_ok(q.x, q.y)):
						spot = q
						break
				if spot != sp0: break
			player.can_surf = pose == "surf"
			player.surf_species = "lapras" if pose == "surf" else ""
			player.global_position = Vector3(spot.x, gen.height_at(spot.x, spot.y) + gen.water_depth(spot.x, spot.y) - 0.4, spot.y)
			player.surfing = pose == "surf"
			player.swimming = pose == "swim"
			cam_focus = player.global_position
			pad.value = Vector2(0.3, 0.0)
			for f in 20: await get_tree().physics_frame
			pad.value = Vector2.ZERO
		if pose == "climb":
			await _test_climb(player.global_position, 40)
		# Frozen Spire: "cave" inside at room n (PW3D_ROOM), "nest" on the summit.
		var sv := OS.get_environment("PW3D_SPIRE")
		if sv != "" and gen.spire.x >= 0:
			var sn := gen.cave_sys.find(1000)
			if sv == "cave":
				_enter_cave(sn)
				var room: Array = Cave.ICE_ROOMS[int(OS.get_environment("PW3D_ROOM")) if OS.get_environment("PW3D_ROOM") != "" else 0]
				var dc: Vector2i = room[1][0]
				player.global_position = Cave.ORIGIN + Vector3(dc.x + 0.5, 0.05, dc.y + 0.5)
			elif sv == "nest":
				var nn := gen.spire_nest + (gen.spire - gen.spire_nest).normalized() * 3.0
				player.global_position = Vector3(nn.x, gen.height_at(nn.x, nn.y) + 0.2, nn.y)
			cam_focus = player.global_position
			camera.global_position = cam_focus + cam_off()
		# At a landmark: PW3D_SITE = mansion (outside), hall (inside) or ruins.
		var site := OS.get_environment("PW3D_SITE")
		if site != "":
			print("SITES ", gen.sites)
			if site == "mansion" and gen.sites.has("mansion"):
				player.global_position = Vector3(gen.sites.mansion.x + 0.5, gen.height_at(gen.sites.mansion.x, gen.sites.mansion.y) + 0.3, gen.sites.mansion.y + 9.0)
			elif site == "hall" and landmarks.statue != Vector3.INF:
				player.global_position = landmarks.statue + Vector3(0, 0.3, 2.5)
			elif site == "ruins" and landmarks.portal != Vector3.INF:
				player.global_position = landmarks.portal + Vector3(0, 0.3, 1.5)
			cam_focus = player.global_position
			camera.global_position = cam_focus + cam_off()
		# The game menu on one tab (menu look checks): PW3D_MENU = tab index.
		if OS.get_environment("PW3D_MENU") != "":
			for it in ["POKE BALL", "GREAT BALL", "POTION", "SUPER POTION", "REVIVE", "ORAN BERRY", "FIRE STONE", "RARE CANDY", "ESCAPE ROPE"]: survival.bag[it] = 3
			if party.team.size() < 3:
				party.team.append(BattleEngine.make_pokemon("pikachu", 12))
				party.team.append(BattleEngine.make_pokemon("lapras", 20))
				party.team[1].hp = 9
			for sp in ["bulbasaur", "charmander", "squirtle", "pikachu", "lapras", "gengar", "eevee", "dragonite", "mewtwo", "tyrantrum"]: menu.seen[sp] = 1; menu.caught[sp] = 1
			menu.open_tab(int(OS.get_environment("PW3D_MENU")))
			menu.visible = true
			for f in 30: await get_tree().process_frame
			# Swipe check: drag a finger up the list, see it scroll and press nothing.
			if OS.get_environment("PW3D_SWIPE") != "":
				var opts: bool = Options.get_value("minimap")
				var sc := menu.tabs.get_child(menu.tabs.current_tab) as ScrollContainer
				var before := sc.scroll_vertical
				var ev := func(ie: InputEvent): Input.parse_input_event(ie); await get_tree().process_frame
				var at := Vector2(1160, 390)   # on a toggle button
				var dn := InputEventMouseButton.new()
				dn.button_index = MOUSE_BUTTON_LEFT; dn.pressed = true; dn.position = at; dn.global_position = at
				await ev.call(dn)
				for k in 12:
					var mv := InputEventMouseMotion.new()
					at.y -= 25
					mv.position = at; mv.global_position = at; mv.button_mask = MOUSE_BUTTON_MASK_LEFT; mv.relative = Vector2(0, -25)
					await ev.call(mv)
				var up := InputEventMouseButton.new()
				up.button_index = MOUSE_BUTTON_LEFT; up.pressed = false; up.position = at; up.global_position = at
				await ev.call(up)
				for f in 5: await get_tree().process_frame
				print("SWIPE scroll ", before, " -> ", sc.scroll_vertical, " toggled ", Options.get_value("minimap") != opts)
				# A plain tap still works (on Minimap's button, wherever it is now).
				var tap := Vector2(1160, 390 - sc.scroll_vertical)
				var was: bool = Options.get_value("minimap")
				for pr in [true, false]:
					var tb := InputEventMouseButton.new()
					tb.button_index = MOUSE_BUTTON_LEFT; tb.pressed = pr; tb.position = tap; tb.global_position = tap
					await ev.call(tb)
				for f in 5: await get_tree().process_frame
				print("TAP toggled ", Options.get_value("minimap") != was)
		# A battle on the spot (battle screen checks): PW3D_BATTLE = species.
		if OS.get_environment("PW3D_BATTLE") != "":
			if OS.get_environment("PW3D_TIME") != "": clock.time = float(OS.get_environment("PW3D_TIME"))
			if OS.get_environment("PW3D_WEATHER") != "": clock.weather = OS.get_environment("PW3D_WEATHER")
			if OS.get_environment("PW3D_INTRO") != "": Options.values["battle_intro"] = true
			battle.start(BattleEngine.make_pokemon(OS.get_environment("PW3D_BATTLE"), 20), null)
			battle.visible = true
			for f in 150: await get_tree().process_frame
			if OS.get_environment("PW3D_INTRO") != "": await get_tree().create_timer(float(OS.get_environment("PW3D_INTRO"))).timeout
			var bm := OS.get_environment("PW3D_BMENU")
			if bm != "":
				for it in ["POKE BALL", "GREAT BALL", "ULTRA BALL", "QUICK BALL", "POTION", "SUPER POTION", "FULL HEAL", "REVIVE"]: survival.bag[it] = 3
				if party.team.size() < 3:
					party.team.append(BattleEngine.make_pokemon("pikachu", 12))
					party.team.append(BattleEngine.make_pokemon("lapras", 20))
				battle._menu()
				match bm:
					"moves": battle._moves()
					"bag": battle._bag()
					"balls": battle._bag("balls")
					"team": battle._team()
					"info", "moveinfo", "foeinfo":
						battle.field = {"weather": "RAIN", "weather_turns": 3, "terrain": "GRASSY", "terrain_turns": 4}
						battle.lead.stages.attack = 2; battle.wild.stages.speed = -1
						battle.wild.volatile["confuse_turns"] = 2; battle.lead.volatile["reflect_turns"] = 4
						if bm == "moveinfo": battle._moves()
						else: battle._status_screen(bm == "foeinfo")
				for f in 20: await get_tree().process_frame
			var cs := OS.get_environment("PW3D_CAMSHOT").split(":")
			if cs[0] != "":
				battle.scene.cam_shot(cs[0], cs[1] if cs.size() > 1 else "enemy")
				for f in 90: await get_tree().process_frame
		# A house of each style in a row (build checks).
		if OS.get_environment("PW3D_HOUSES") != "":
			var styles := ["", "SAVANNA ", "TUNDRA ", "DESERT ", "LAKE ", "STILT ", "SNOW "]
			var o0 := player.global_position + Vector3(-24, 0, -9)
			for si in styles.size():
				var o := o0 + Vector3(si * 8, 0, 0)
				for dz in range(0, 5):
					for dx in range(0, 6):
						var edge := dx == 0 or dz == 0 or dx == 5 or dz == 4
						var at := o + Vector3(dx, 0, dz)
						if edge:
							var pc := "DOOR" if dz == 4 and dx == 3 else ("WINDOW" if (dz == 4 and dx == 1) or (dx == 5 and dz == 2) else "WALL")
							survival.houses.place(styles[si] + pc, at)
						else:
							survival.houses.place(styles[si] + "ROOF", at)
			# Build items: two of each, a fence run with a corner, a sapling.
			var bo := o0 + Vector3(0, 0, -7)
			var names := ["CAMPFIRE", "TORCH", "STORAGE BOX", "STATUE", "GRAVE", "KILN", "FLOWERS"]
			for ni in names.size():
				var rr := {"name": names[ni], "solid": true}
				for k in 2: survival._place(rr, bo + Vector3(ni * 2.2 + k * 1.1, 0, k * 1.3))
			var fr := {"name": "FENCE", "solid": true}
			for k in 5: survival._place(fr, bo + Vector3(k, 0, 4))
			for k in 3: survival._place(fr, bo + Vector3(4, 0, 4 - k - 1))
			features.sapling(bo + Vector3(8, 0, 4), 1e9)
			var fo := o0 + Vector3(8 * 7, 0, 0)
			var items := ["BED", "TABLE", "STOOL", "SHELF", "COUCH 2", "CLOCK", "PLANT", "TRASH CAN", "CARPET 3", "VANITY", "DRESSER", "FLOOR"]
			for ii in items.size(): survival.houses.place(items[ii], fo + Vector3((ii % 4) * 1.6, 0, (ii / 4) * 1.6))
			player.global_position = o0 + Vector3(float(OS.get_environment("PW3D_HOUSES")), 0.3, float(OS.get_environment("PW3D_HZZ")) if OS.get_environment("PW3D_HZZ") != "" else 7.0)
			zoom = float(OS.get_environment("PW3D_HZ")) if OS.get_environment("PW3D_HZ") != "" else 0.55
			cam_focus = player.global_position
			camera.global_position = cam_focus + cam_off()
		# Outside cave n's mouth, camera facing it (entrance checks): PW3D_MOUTH = n.
		if OS.get_environment("PW3D_MOUTH") != "":
			var mn := int(OS.get_environment("PW3D_MOUTH")) % gen.caves.size()
			var dd: Vector2 = Vector2(gen.cave_dirs[mn])
			var door: Vector3 = gen.cave_spots(mn)[2]
			var q := Vector2(door.x, door.z) + dd * 1.5
			player.global_position = Vector3(q.x, gen.height_at(q.x, q.y) + 0.1, q.y)
			cam_yaw_to = atan2(dd.x, dd.y) + deg_to_rad(float(OS.get_environment("PW3D_YAW")) if OS.get_environment("PW3D_YAW") != "" else 0.0)
			cam_yaw = cam_yaw_to
			MonActor.cam_yaw = cam_yaw
			print("MOUTH ", mn, " of ", gen.caves.size(), " ground ", gen.cave_ground[mn], " dir ", dd)
			cam_focus = player.global_position
			camera.global_position = cam_focus + cam_off()
		# Inside cave n, a few steps in, for prop checks.
		if OS.get_environment("PW3D_INCAVE") != "":
			_enter_cave(int(OS.get_environment("PW3D_INCAVE")) % gen.caves.size())
			for f in 10: await get_tree().process_frame
			player.global_position += Vector3(0, 0, -float(OS.get_environment("PW3D_IN")) if OS.get_environment("PW3D_IN") != "" else -5.0)
			print("INCAVE kind ", cave.kind)
			if OS.get_environment("PW3D_PED") != "" and cave.pedestal != Vector3.ZERO:
				player.global_position = cave.pedestal + Vector3(0, 0.3, 4.2)
				cam_focus = player.global_position
				camera.global_position = cam_focus + cam_off()
				for f in 20: await get_tree().process_frame
				get_viewport().get_texture().get_image().save_png(OS.get_environment("PW3D_PED"))
				print("PED shot kind ", cave.kind)
			cam_focus = player.global_position
			camera.global_position = cam_focus + cam_off()
		# Stand near the nth object whose name has PW3D_NEAR in it (prop checks).
		if OS.get_environment("PW3D_NEAR") != "":
			var want := OS.get_environment("PW3D_NEAR")
			var nth := int(OS.get_environment("PW3D_NTH")) if OS.get_environment("PW3D_NTH") != "" else 0
			var found: Array = Flora.objects.filter(func(o): return String(o[0]).contains(want))
			print("NEAR ", want, " count ", found.size())
			if not found.is_empty():
				var o: Array = found[nth % found.size()]
				var q: Vector3 = o[1] + Vector3(0, 0, 3.5)
				player.global_position = Vector3(q.x, gen.height_at(q.x, q.z) + 0.2, q.z)
				print("NEAR at ", o[0], " ", o[1])
				cam_focus = player.global_position
				camera.global_position = cam_focus + cam_off()
		if OS.get_environment("PW3D_FLYER") != "":
			player.take_off(OS.get_environment("PW3D_FLYER"))
			player.face_dir = Vector2(float(OS.get_environment("PW3D_FX")) if OS.get_environment("PW3D_FX") != "" else 0.0, 1.0)
			for f in 60: await get_tree().process_frame
		for f in 20: await get_tree().process_frame
		for f in int(OS.get_environment("PW3D_FRAMES")):
			await RenderingServer.frame_post_draw
			var im := get_viewport().get_texture().get_image()
			im.convert(Image.FORMAT_RGB8)
			if f == 0:
				im.save_png(prefix + "_still.png")
				print("STILL prims ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), " draws ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
			var fa := FileAccess.open(prefix + "_%03d.bin" % f, FileAccess.WRITE)
			fa.store_buffer(im.get_data())
			fa.close()
		print("FRAMES ", get_viewport().get_texture().get_size(), " prims ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), " draws ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " objs ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME))
		get_tree().quit()
		return
	get_viewport().get_texture().get_image().save_png(prefix + "_spawn.png")
	if OS.get_environment("PW3D_PHYSTEST") != "":
		await _test_phys()
		get_tree().quit()
		return
	if OS.get_environment("PW3D_WADETEST") != "":
		# Walk east from PW3D_AT (a shore step) and report how far you got.
		var w0 := player.global_position
		pad.value = _pad_for(Vector2(1, 0))
		for f in 240: await get_tree().physics_frame
		pad.value = Vector2.ZERO
		print("TEST wade from ", w0, " to ", player.global_position, " moved ", snappedf(Vector2(player.global_position.x - w0.x, player.global_position.z - w0.z).length(), 0.1))
		get_tree().quit()
		return
	if OS.get_environment("PW3D_SPIRETEST") != "":
		await _test_spire()
		get_tree().quit()
		return
	if OS.get_environment("PW3D_WATERTEST") != "":
		await _test_water()
		get_tree().quit()
		return
	if OS.get_environment("PW3D_CLIMBTEST") != "":
		await _test_climb(player.global_position)
		get_tree().quit()
		return
	if OS.get_environment("PW3D_CAVETEST") != "":
		if OS.get_environment("PW3D_CAVETEST") != "2": await _test_caves(prefix)
		player.global_position = Vector3(gen.spawn.x, gen.height_at(gen.spawn.x, gen.spawn.y) + 0.3, gen.spawn.y)
		cam_focus = player.global_position
		for f in 400: await get_tree().process_frame
		print("TEST after caves fps ", Engine.get_frames_per_second(), " wild ", wild.mons.size())
		get_tree().quit()
		return
	if OS.get_environment("PW3D_TEST") != "":
		# Pad: hold the stick right with one finger, tap A and RB with others.
		var from := player.global_position
		var z0 := zoom
		var tch := func(i: int, at: Vector2, down: bool):
			var ev := InputEventScreenTouch.new()
			ev.index = i; ev.position = at; ev.pressed = down
			Input.parse_input_event(ev)
		var sr := pad.rect_of("LeftStick")
		tch.call(0, sr.get_center() + Vector2(sr.size.x * 0.45, 0), true)
		for f in 20: await get_tree().process_frame
		tch.call(1, pad.rect_of("A").get_center(), true)
		for f in 5: await get_tree().process_frame
		tch.call(1, pad.rect_of("A").get_center(), false)
		tch.call(2, pad.rect_of("R1").get_center(), true)
		for f in 5: await get_tree().process_frame
		tch.call(2, pad.rect_of("R1").get_center(), false)
		for f in 20: await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png(prefix + "_pad.png")
		tch.call(0, sr.get_center(), false)
		print("TEST pad moved x ", snappedf(player.global_position.x - from.x, 0.1), " zoom ", z0, "->", zoom, " stick ", pad.value)
		# Minimap: tap twice to zoom out to 320 m, shoot it, tap twice more back.
		var mc := minimap.get_global_rect().get_center()
		for n in 2:
			tch.call(7, mc, true); await get_tree().process_frame
			tch.call(7, mc, false); await get_tree().process_frame
		for f in 5: await get_tree().process_frame
		print("TEST minimap zoom ", mini_zoom, " ", mini_zoom_label.text)
		get_viewport().get_texture().get_image().save_png(prefix + "_minimap.png")
		for n in 2:
			tch.call(7, mc, true); await get_tree().process_frame
			tch.call(7, mc, false); await get_tree().process_frame
		# Swipe on open screen turns the camera; then stick-up walks away from it.
		var sw := Vector2(get_viewport().get_visible_rect().size.x * 0.5, 120)
		tch.call(9, sw, true)
		await get_tree().process_frame
		for n in 12:
			pad._drag(9, sw + Vector2(-16.0 * (n + 1), 0))
			await get_tree().process_frame
		tch.call(9, sw + Vector2(-192, 0), false)
		for f in 40: await get_tree().process_frame
		var from2 := player.global_position
		var fwd := -Vector2(cam_off().x, cam_off().z).normalized()
		player.stick = Vector2(0, -1)
		pad.value = Vector2(0, -1)
		for f in 30: await get_tree().physics_frame
		pad.value = Vector2.ZERO
		var moved2 := Vector2(player.global_position.x - from2.x, player.global_position.z - from2.z)
		get_viewport().get_texture().get_image().save_png(prefix + "_turned.png")
		print("TEST swipe yaw ", snappedf(rad_to_deg(cam_yaw), 1), " walk along view ", snappedf(moved2.normalized().dot(fwd), 0.01))
		cam_yaw_to = 0.0
		for f in 30: await get_tree().process_frame
		# Sinking: walk into cliffs from many spots; the feet must stay on the drawn ground.
		var worst := 0.0
		var worst_at := Vector3.ZERO
		var trng := RandomNumberGenerator.new()
		trng.seed = 5
		for n in 24:
			var q := Vector2(trng.randf_range(20, IslandGen.SIZE - 20), trng.randf_range(20, IslandGen.SIZE - 20))
			if gen.water_depth(q.x, q.y) > 0.0: continue
			player.global_position = Vector3(q.x, gen.height_at(q.x, q.y) + 0.05, q.y)
			player.velocity = Vector3.ZERO
			pad.value = Vector2.from_angle(trng.randf() * TAU)
			pad.run = true
			for f in 90:
				await get_tree().physics_frame
				var gp := player.global_position
				var d := gen.height_at(gp.x, gp.z) - gp.y
				if gen.water_depth(gp.x, gp.z) <= 0.0 and d > worst:
					worst = d
					worst_at = gp
		pad.value = Vector2.ZERO
		pad.run = false
		print("TEST sink worst ", snappedf(worst, 0.01), " m at ", worst_at.round())
		# Fly: up over the land, out over the sea.
		player.global_position = from
		player.take_off("pidgeot")
		pad.value = Vector2(-1, 0)
		for f in 60: await get_tree().physics_frame
		var fp := player.global_position
		print("TEST fly height above ground ", snappedf(fp.y - maxf(gen.height_at(fp.x, fp.z), 0.0), 0.1), " mount ", player.mount.visible)
		pad.value = Vector2.ZERO
		player.global_position = from + Vector3(0, 5, 0)
		print("TEST fly land ", player.land(), " flying ", player.flying, " mount ", player.mount.visible)
		player.global_position = from
		await _test_climb(from)
		var surf_was := player.can_surf
		await _test_water()
		player.can_surf = surf_was
		player.surfing = false
		player.swimming = false
		player.global_position = from
		# Test tools: hold Start, shoot each tab, try a few buttons.
		var st := pad.rect_of("Start").get_center()
		tch.call(3, st, true)
		await get_tree().create_timer(0.8).timeout
		tch.call(3, st, false)
		for f in 5: await get_tree().process_frame
		print("TEST debug open ", debug.is_open, " menu ", menu.is_open)
		for t in 4:
			debug.tabs.current_tab = t
			for f in 8: await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(prefix + "_debug%d.png" % t)
		debug._to_biome("DESERT"); print("TEST debug ", debug.status.text)
		debug._set_time(0.9); print("TEST debug night ", clock.is_night())
		debug._field_team(); print("TEST debug ", debug.status.text)
		debug._lead_levels(); print("TEST debug ", debug.status.text)
		debug.toggle()
		debug._fight("mewtwo", 70); print("TEST debug battle ", battle.active, " ", battle.wild.species)
		battle._end(false)
		party.team = [BattleEngine.make_pokemon("charmander", 8)]
		party.changed()
		clock.time = 0.3
		player.global_position = from
		# Landmarks, bosses, Unown, Safari.
		print("TEST sites ", gen.sites, " region ", region_name(), " gen ", region_gen())
		var shoot := func(name: String, at: Vector3):
			player.global_position = at
			cam_focus = at
			camera.global_position = cam_focus + cam_off()
			for f in 30: await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(prefix + "_" + name + ".png")
		if gen.sites.has("mansion"):
			await shoot.call("mansion_out", Vector3(gen.sites.mansion.x + 0.5, gen.height_at(gen.sites.mansion.x, gen.sites.mansion.y) + 0.3, gen.sites.mansion.y + 11.0))
			await shoot.call("mansion_in", landmarks.statue + Vector3(0, 0.3, 1.2))
			print("TEST mansion ", gen.site_plan.mansion, " in ", landmarks.area(player.global_position), " walls shown ", landmarks.faces.filter(func(f): return f.visible).size())
		if gen.sites.has("ruins"):
			await shoot.call("ruins", landmarks.portal + Vector3(0, 0.3, 0.5))
			landmarks.act(Vector3.ZERO)
			print("TEST unown ", battle.active, " ", battle.wild.get("species", ""))
			if battle.active: battle._end(false)
		var keep: Array = party.team
		party.team = []
		battle.start(BattleEngine.make_pokemon("pidgey", 4), null)
		print("TEST safari ", battle.active, " ", battle.safari)
		await battle._safari_throw(true)
		print("TEST safari after bait ", battle.text.text, " active ", battle.active)
		if battle.active: battle._end(false)
		party.team = keep
		# Save, island swap west and back, replay of a gathered object.
		player.global_position = Vector3(gen.spawn.x, gen.height_at(gen.spawn.x, gen.spawn.y) + 0.3, gen.spawn.y)
		var before := Flora.objects.size()
		Flora.take(Flora.objects[0][1], 0.05)
		save.log_event(["take", Flora.last_pos])
		var hops := [[Vector2i(-1, 0), Vector3(-6, 0, 160), Vector3(-14, 0, 160)], [Vector2i(0, 0), Vector3(IslandGen.SIZE + 5, 0, 160), Vector3(IslandGen.SIZE + 13, 0, 160)]]
		# Start an island for the south edge, then head west before it is done.
		player.can_surf = true
		player.surfing = true
		player.global_position = Vector3(160, 0, IslandGen.SIZE + 5)
		var ts := Time.get_ticks_msec()
		while job_task < 0 and Time.get_ticks_msec() - ts < 3000: await get_tree().process_frame
		for h in hops:
			player.can_surf = true
			player.surfing = true
			player.global_position = h[1]
			var t0 := Time.get_ticks_msec()
			while job_task < 0 and Time.get_ticks_msec() - t0 < 3000: await get_tree().process_frame
			while (job_task >= 0 or job.is_empty() or Vector2i(job.wx, job.wy) != h[0]) and Time.get_ticks_msec() - t0 < 40000: await get_tree().process_frame
			player.global_position = h[2]
			player.surfing = true
			for f in 30:
				await get_tree().process_frame
				if Vector2i(world_x, world_y) == h[0] and build_pending == 0: break
			print("TEST hop to ", Vector2i(world_x, world_y), " want ", h[0], " type ", gen.type, " at ", player.global_position.round(), " region ", region_name(), " ", Time.get_ticks_msec() - t0, " ms")
			for f in 20: await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(prefix + "_hop%d.png" % h[0].x)
		print("TEST replay objects ", before, " -> ", Flora.objects.size(), " (want ", before - 1, ")")
		OS.set_environment("PW3D_SHOT", "")
		save.save()
		OS.set_environment("PW3D_SHOT", prefix)
		var back := save.load_data()
		print("TEST save ", not back.is_empty(), " team ", back.get("team", []).size(), " islands ", back.get("islands", {}).keys())
		SaveGame.wipe()
		# Gather: stand by the nearest few objects and act on them.
		var got := 0
		for n in 12:
			if Flora.objects.is_empty(): break
			var best: Array = Flora.objects[0]
			for o in Flora.objects:
				if o[1].distance_to(player.global_position) < best[1].distance_to(player.global_position) and not o[0].begins_with("petals"): best = o
			player.global_position = best[1] + Vector3(0, 0.3, -1.0)
			player.facing = 0
			survival.act()
			got += 1
		survival.bag["LOG"] = survival.bag.get("LOG", 0) + 4
		survival.bag["GRASS"] = survival.bag.get("GRASS", 0) + 3
		var by_name := func(n: String) -> Dictionary:
			for r in survival.recipes():
				if r.name == n: return r
			return {}
		survival.craft(by_name.call("CAMPFIRE"))
		survival.craft(by_name.call("TORCH"))
		survival.give("RED APRICORN", 2)
		survival.give("CHARCOAL", 2); survival.give("HARD STONE", 2)
		survival.craft(by_name.call("POKE BALL"))
		survival.craft(by_name.call("LEVEL BALL"))
		player.global_position += Vector3(1.5, 0, 0)
		survival.craft(by_name.call("KILN"))
		survival.give("METAL COAT", 1)
		survival.craft(by_name.call("GREAT BALL"))
		print("TEST recipes here ", survival.recipes().size(), " bag ", survival.bag, " stations ", survival.stations.size())
		survival.give("POTION", 1); survival.give("FIRE STONE", 1)
		party.team[0].hp = 3
		menu.pending_item = "POTION"; menu._use_on(0)
		print("TEST potion -> hp ", party.team[0].hp, " | ", status.text)
		var vul := BattleEngine.make_pokemon("vulpix", 10)
		party.team.append(vul)
		menu.pending_item = "FIRE STONE"; menu._use_on(1)
		print("TEST stone -> ", party.team[1].species, " | ", status.text)
		party.team.append(BattleEngine.make_pokemon("blastoise", 30)); party.changed()
		print("TEST field ", menu.field_moves(), " surf ", player.can_surf)
		# House: a ring of walls with a door, roofed over.
		survival.give("LOG", 60); survival.give("GRASS", 60)
		var house_at := player.global_position + Vector3(3, 0, 0)
		for dz in range(-2, 3):
			for dx in range(-2, 3):
				var edge := absi(dx) == 2 or absi(dz) == 2
				var piece := "DOOR" if dx == 0 and dz == 2 else ("WALL" if edge else "")
				if piece != "": survival.houses.place(piece, house_at + Vector3(dx, 0, dz))
		for dz in range(-2, 3):
			for dx in range(-2, 3):
				survival.houses.cells.erase(Vector2i(floori(house_at.x + dx), floori(house_at.z + dz)))
				survival.houses.place("ROOF", house_at + Vector3(dx, 0, dz))
		survival.houses.place("BED", house_at + Vector3(-1, 0, -1))
		print("TEST house cells ", survival.houses.cells.size())
		cam_focus = player.global_position
		camera.global_position = cam_focus + cam_off()
		for f in 10: await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png(prefix + "_house.png")
		var was := player.global_position
		player.global_position = Vector3(house_at.x, ground_y(house_at.x, house_at.z) + 0.1, house_at.z)
		cam_focus = player.global_position
		camera.global_position = cam_focus + cam_off()
		for f in 10: await get_tree().process_frame
		var faded := 0
		for k in survival.houses.walls:
			for mi in survival.houses.walls[k]:
				if not mi.visible: faded += 1
		print("TEST house inside roofs ", survival.houses.roofs.visible, " faded walls ", faded)
		get_viewport().get_texture().get_image().save_png(prefix + "_house_in.png")
		player.global_position = was
		cam_focus = was
		var legends := 0
		for n in 3000:
			if features.legend_for(player.global_position.x, player.global_position.z) != "": legends += 1
		print("TEST legend rolls hit ", legends, "/3000 biome ", features.biome_at(player.global_position.x, player.global_position.z))
		survival.give("HELIX FOSSIL")
		features.revive("HELIX FOSSIL")
		print("TEST fossil ", status.text)
		party.team.append(BattleEngine.make_pokemon("diglett", 10)); party.changed()
		features.dig(player.global_position)
		print("TEST dig ", status.text)
		survival.give("MIRACLE SEED")
		features.plant("MIRACLE SEED", player.global_position + Vector3(-2, 0, 0))
		print("TEST saplings ", features.saplings.size())
		survival.give("HARD STONE", 47); survival.give("SPELL TAG")
		features.wake_regi(CraftingData_REGI())
		print("TEST regi battle ", battle.active, " ", battle.wild.get("species", ""))
		if battle.active: battle._end(false)
		menu.toggle()
		for t in [0, 5, 6]:
			menu.tabs.current_tab = t
			menu.refresh()
			for f in 6: await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(prefix + "_menu%d.png" % t)
		menu.toggle()
		cam_focus = player.global_position
		camera.global_position = cam_focus + cam_off()
		for f in 20: await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png(prefix + "_craft.png")
		if not gen.caves.is_empty():
			player.global_position = gen.cave_spots(0)[2] + Vector3(gen.cave_dirs[0].x, 0, gen.cave_dirs[0].y) * 0.4
			cam_focus = player.global_position
			camera.global_position = cam_focus + cam_off()
			for f in 20: await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(prefix + "_mouth.png")
			_enter_cave(0)
			for f in 40: await get_tree().process_frame
			player.global_position += Vector3(0, 0, -5)
			cam_focus = player.global_position
			camera.global_position = cam_focus + cam_off()
			for f in 20: await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(prefix + "_cave.png")
			print("TEST cave y ", player.global_position)
			# Walk south out of the cave like a player would.
			for f in 30: await get_tree().process_frame
			Input.action_press("ui_down")
			for f in 900:
				await get_tree().process_frame
				if cave == null and not cave_busy: break
			Input.action_release("ui_down")
			print("TEST walked out ", cave == null, " at ", player.global_position)
			await _test_caves(prefix)
			if cave != null: _leave_cave(true)
		# Surf out to sea: water Pokémon swim up around you.
		var swim_back := player.global_position
		var sea_at := Vector3.INF
		for r in range(20, 500, 6):
			for a8 in 16:
				var q := Vector2(gen.spawn) + Vector2.from_angle(TAU * a8 / 16.0) * r
				if q.x < 2 or q.y < 2 or q.x > IslandGen.SIZE - 3 or q.y > IslandGen.SIZE - 3: continue
				var qk := int(q.y) * IslandGen.SIZE + int(q.x)
				if gen.water_kind[qk] == 1 and gen.water_depth(q.x, q.y) > 1.5 and gen.water_depth(q.x, q.y) < 5.0:
					sea_at = Vector3(q.x, 0, q.y)
					break
			if sea_at != Vector3.INF: break
		if sea_at != Vector3.INF:
			for m in wild.mons: m.queue_free()
			wild.mons.clear()
			player.can_surf = true
			player.surfing = true
			player.global_position = Vector3(sea_at.x, 0.0, sea_at.z)
			cam_focus = player.global_position
			for f in 400: await get_tree().process_frame
			var sw2 := wild.mons.filter(func(m): return m.swims)
			get_viewport().get_texture().get_image().save_png(prefix + "_swim.png")
			print("TEST swimmers ", sw2.size(), " of ", wild.mons.size(), " ", sw2.map(func(m): return m.record.species))
			player.surfing = false
			player.global_position = swim_back
			cam_focus = swim_back
		# Wild Pokémon around, then a battle: one attack and a ball.
		for f in 200: await get_tree().process_frame
		print("TEST wild ", wild.mons.size(), " ", wild.mons.map(func(m): return "%s L%d" % [m.record.species, m.record.level]))
		var near := player.global_position
		if not wild.mons.is_empty():
			var m: MonActor = wild.mons[0]
			player.global_position = m.position + Vector3(0, 0.2, 3)
			cam_focus = player.global_position
			camera.global_position = cam_focus + cam_off()
			for f in 15: await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(prefix + "_wild.png")
			wild.mons.erase(m)
			battle.start(m.record, m)
			for f in 10: await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(prefix + "_battle.png")
			await battle._fight(battle.lead.moves[0])
			print("TEST after fight: wild hp ", battle.wild.hp, " lead hp ", battle.lead.hp, " active ", battle.active)
			if battle.active: await battle._ball()
			print("TEST team ", party.team.map(func(p): return "%s L%d %d/%d" % [p.species, p.level, p.hp, p.max_hp]), " balls ", survival.bag.get("POKE BALL"))
		player.process_mode = Node.PROCESS_MODE_DISABLED
		set_process(false)
		get_tree().quit()
		return
	# Walk-free teleport to the steepest spot near the centre.
	var best := 0.0
	var at := gen.spawn
	var s := IslandGen.SIZE
	for j in range(40, s - 40, 3):
		for i in range(40, s - 40, 3):
			var k := j * s + i
			var d := absf(gen.heights[k + s] - gen.heights[k - s]) + absf(gen.heights[k + 1] - gen.heights[k - 1])
			if d > best and gen.heights[k] > 3.0:
				best = d
				at = Vector2(i, j)
	player.global_position = Vector3(at.x, gen.height_at(at.x, at.y + 3) + 0.2, at.y + 3)
	cam_focus = player.global_position
	camera.global_position = cam_focus + cam_off()
	# Walk up against the wall, so the shot shows the sprite at its foot.
	pad.value = Vector2(0, -1)
	for f in 50: await get_tree().physics_frame
	pad.value = Vector2.ZERO
	for f in 40: await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(prefix + "_cliff.png")
	# Falls: the tallest, one into the sea, one onto a gentle drop.
	print("TEST falls ", gen.falls.size(), " rivers ", gen.river_count, " lakes ", gen.lake_count, " ends ", gen.river_ends.size(), " river cells ", Array(gen.water_kind).count(3), " lake cells ", Array(gen.water_kind).count(2))
	var picks := []
	var by_drop := gen.falls.duplicate()
	by_drop.sort_custom(func(x, y): return x[0].y - x[1].y > y[0].y - y[1].y)
	if not by_drop.is_empty(): picks.append(["fall", by_drop[0]])
	for f in by_drop:
		if f[1].y < 0.05: picks.append(["fall_sea", f]); break
	if by_drop.size() > 2: picks.append(["fall_small", by_drop[by_drop.size() / 2]])
	for pk in picks:
		var f: Array = pk[1]
		var foot: Vector3 = f[1]
		var flow: Vector2 = f[2]
		var fat := Vector2(foot.x, foot.z) + flow * 5.0
		player.global_position = Vector3(fat.x, gen.height_at(fat.x, fat.y) + 0.2, fat.y)
		cam_yaw = atan2(flow.x, flow.y)
		cam_yaw_to = cam_yaw
		cam_focus = player.global_position
		camera.global_position = cam_focus + cam_off()
		for fr in 30: await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png(prefix + "_" + pk[0] + ".png")
		print("TEST ", pk[0], " drop ", snappedf(f[0].y - f[1].y, 0.1), " at ", Vector2i(fat))
	# River mouths: one at the sea, one into a lake.
	var mouths := {}
	for e in gen.river_ends:
		var key: String = "river_lake" if e[1] else "river_sea"
		if not mouths.has(key): mouths[key] = e[0]
	for key in mouths:
		var m: Vector2 = mouths[key]
		player.global_position = Vector3(m.x, gen.height_at(m.x, m.y) + 0.2, m.y + 6.0)
		cam_focus = player.global_position
		camera.global_position = cam_focus + cam_off()
		for fr in 30: await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png(prefix + "_" + key + ".png")
		print("TEST ", key, " at ", Vector2i(m))
	cam_yaw = 0.0
	cam_yaw_to = 0.0
	player.process_mode = Node.PROCESS_MODE_DISABLED
	set_process(false)
	camera.global_position = Vector3(s * 0.5, 300, s * 0.5 + 260)
	camera.look_at(Vector3(s * 0.5, 0, s * 0.5))
	camera.far = 1000
	for f in 20: await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(prefix + "_overview.png")
	get_tree().quit()
