class_name WorldClock
extends Node
## Day and night, seasons and weather, as the old game ran them: a day
## lasts 24 minutes, a season 12 days, and the last 2 days of each season
## blend into the next in quarter-day steps. Weather follows the ground
## you're on: rain, storm, snow, blizzard, sandstorm, fog, petals, ashfall,
## leaves or clear.

const DAY_LEN := 1440.0
const SEASON_DAYS := 12
const TRANSITION_DAYS := 2
const BLEND_STEPS := 8
const KINDS := ["clear", "rain", "storm", "snow", "blizzard", "sandstorm", "fog", "petals", "ashfall", "leaves"]
const SEASONS := ["Spring", "Summer", "Autumn", "Winter"]

var env: Environment
var sun: DirectionalLight3D
var lamp: OmniLight3D
var time := 0.3          # days since start; .25 sunrise, .75 sunset
var weather := "clear"
var gloom := 0.0              # 0..1 near a legend's landmark (SpireFx)
var gloom_col := Color()
var forced := ""          # a legend's own weather where you stand (Legends sets it)
var _forced_on := false
var weather_left := 150.0
var wet := 0.0
var cold := 0.5          # island's mean temperature, 0..1
var arid := 0.5
var in_cave := false
var flash := 0.0         # Flash: a bigger, brighter light
var rain: CPUParticles3D
var snow: CPUParticles3D
var sand: CPUParticles3D
var petals: CPUParticles3D
var leaves: CPUParticles3D
var ash: CPUParticles3D
var gen: IslandGen
var player_node: Node3D
var fog_amount := 0.0      # fades in and out instead of popping
var bolt := 0.0            # lightning flash
var bolt_wait := 6.0
var check_left := 4.0
var rng := RandomNumberGenerator.new()

func setup(e: Environment, s: DirectionalLight3D, player: Node3D) -> void:
	env = e
	sun = s
	lamp = OmniLight3D.new()
	lamp.light_color = Color(1.0, 0.85, 0.6)
	lamp.omni_range = 7.0
	lamp.position = Vector3(0, 1.4, 0)
	player.add_child(lamp)
	rain = _particles(Color(0.75, 0.85, 1.0, 0.8), Vector2(0.03, 0.5), 700, -38.0, 0.9)
	snow = _particles(Color(1, 1, 1), Vector2(0.09, 0.09), 600, -2.5, 6.0)
	sand = _particles(Color(0.86, 0.74, 0.5, 0.75), Vector2(0.06, 0.06), 700, -1.0, 2.5)
	sand.direction = Vector3(1, -0.1, 0.2)
	sand.initial_velocity_min = 9.0
	sand.initial_velocity_max = 13.0
	sand.position = Vector3(-14, 3, -4)
	sand.emission_box_extents = Vector3(2, 4, 16)
	petals = _particles(Color(1.0, 0.72, 0.82), Vector2(0.09, 0.07), 90, -0.6, 8.0)
	leaves = _particles(Color(0.9, 0.52, 0.2), Vector2(0.1, 0.08), 80, -0.8, 8.0)
	ash = _particles(Color(0.4, 0.38, 0.38, 0.85), Vector2(0.07, 0.07), 300, -0.9, 7.0)
	player_node = player
	for p in [rain, snow, sand, petals, leaves, ash]: player.add_child(p)
	rng.randomize()
	for v in [["PW3D_TIME", "time"], ["PW3D_WEATHER", "weather"]]:
		if OS.get_environment(v[0]) != "":
			set(v[1], float(OS.get_environment(v[0])) if v[1] == "time" else OS.get_environment(v[0]))
			if v[1] == "weather": weather_left = 9999.0

func island(g: IslandGen) -> void:
	gen = g
	var t := 0.0
	var m := 0.0
	var n := 0
	for k in range(0, gen.temp.size(), 37):
		if gen.water_kind[k] == 0:
			t += gen.temp[k]; m += gen.moist[k]; n += 1
	cold = 1.0 - t / maxf(n, 1)
	arid = 1.0 - m / maxf(n, 1)

func _particles(c: Color, size: Vector2, amount: int, gravity: float, life: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	var q := QuadMesh.new()
	q.size = size
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = c
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	q.material = m
	p.mesh = q
	p.amount = amount
	p.lifetime = life
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(16, 0.5, 16)
	p.position = Vector3(0, 14, -4)
	p.direction = Vector3(0.15, -1, 0)
	p.spread = 4.0
	p.initial_velocity_min = absf(gravity) * 0.3
	p.initial_velocity_max = absf(gravity) * 0.4
	p.gravity = Vector3(0, gravity, 0)
	p.local_coords = false
	p.emitting = false
	return p

func is_night() -> bool:
	var f := fmod(time, 1.0)
	return f < 0.22 or f > 0.78

func season() -> int:
	if OS.get_environment("PW3D_SEASON") != "": return int(OS.get_environment("PW3D_SEASON"))
	var fixed := ["spring", "summer", "autumn", "winter"].find(String(WorldSettings.val("seasons")))
	if fixed >= 0: return fixed
	return int(floor(time / season_days())) % 4

## Days per season: 12, or 24 for long seasons.
func season_days() -> float:
	return SEASON_DAYS * (2.0 if WorldSettings.val("seasons") == "long" else 1.0)

## Season as a number for the shaders: whole in a season, stepping up by
## eighths through its last two days towards the next one.
func season_blend() -> float:
	if OS.get_environment("PW3D_SEASON") != "": return float(OS.get_environment("PW3D_SEASON"))
	if ["spring", "summer", "autumn", "winter"].has(String(WorldSettings.val("seasons"))): return float(season())
	var into := fmod(time, season_days())
	var t := clampf((into - (season_days() - TRANSITION_DAYS)) / TRANSITION_DAYS, 0.0, 1.0)
	return float(season()) + floor(t * BLEND_STEPS) / BLEND_STEPS

func label() -> String:
	var hour := int(fmod(time, 1.0) * 24.0)
	return "%s day %d  %02d:00  %s" % [SEASONS[season()], int(time) + 1, hour, weather]

func _process(delta: float) -> void:
	if env == null: return
	time += delta / DAY_LEN
	weather_left -= delta
	if forced != "":
		weather = forced
		_forced_on = true
	elif _forced_on:
		_forced_on = false
		_roll()
	if weather_left <= 0.0 and forced == "": _roll()
	RenderingServer.global_shader_parameter_set("season", season_blend())
	# Weather that doesn't suit where you've walked to rolls again.
	check_left -= delta
	if check_left <= 0.0:
		check_left = 4.0
		if weather_left < 9000.0 and forced == "" and not weather in _allowed(): _roll()
	# Sun: up from .25 to .75, highest at noon.
	var f := fmod(time, 1.0)
	var elev := sin((f - 0.25) * TAU)
	var day := clampf(elev * 3.0 + 0.35, 0.0, 1.0)
	var dusk := clampf(1.0 - absf(elev) * 4.0, 0.0, 1.0)
	var cloud0: float = {"clear": 0.0, "cloudy": 0.5, "rain": 0.45, "storm": 0.65, "snow": 0.45, "blizzard": 0.6, "sandstorm": 0.4, "fog": 0.35, "petals": 0.0, "ashfall": 0.45, "leaves": 0.1}.get(weather, 0.0)
	var cloud := maxf(cloud0, gloom * 0.7)
	wet = move_toward(wet, 1.0 if weather in ["rain", "storm"] else 0.0, delta * 0.05)
	fog_amount = move_toward(fog_amount, {"fog": 1.0, "blizzard": 0.7, "sandstorm": 0.6, "ashfall": 0.35}.get(weather, 0.0), delta * 0.05)
	# Storm: lightning now and then.
	bolt = maxf(bolt - delta * 4.0, 0.0)
	if weather == "storm" and not in_cave:
		bolt_wait -= delta
		if bolt_wait <= 0.0:
			bolt = 1.0
			bolt_wait = rng.randf_range(5.0, 14.0)
	RenderingServer.global_shader_parameter_set("wetness", wet)
	if in_cave:
		sun.light_energy = 0.0
		env.ambient_light_color = Color(0.35, 0.3, 0.4)
		env.ambient_light_energy = 0.25
		env.background_color = Color(0.02, 0.02, 0.03)
		env.fog_enabled = false
		lamp.light_energy = 1.6 + flash
		lamp.omni_range = 9.0 + flash * 8.0
		RenderingServer.global_shader_parameter_set("daylight", 0.4)
		for p in [rain, snow, sand, petals, leaves, ash]: p.emitting = false
		return
	sun.rotation_degrees = Vector3(-15.0 - 50.0 * maxf(elev, 0.0), -30.0 + (f - 0.5) * 120.0, 0)
	sun.light_energy = 0.9 * day * (1.0 - cloud)
	sun.light_color = Color(1, 1, 1).lerp(Color(1.0, 0.62, 0.38), dusk)
	var night_amb := Color(0.25, 0.32, 0.6)
	env.ambient_light_color = night_amb.lerp(Color(0.75, 0.80, 0.90), day).lerp(Color(1.0, 0.7, 0.55), dusk * 0.4)
	env.ambient_light_energy = lerpf(0.3, 0.55, day) * (1.0 + cloud * 0.4)
	var sky := Color(0.04, 0.06, 0.16).lerp(Color(0.53, 0.78, 0.92), day).lerp(Color(0.95, 0.55, 0.4), dusk * 0.5)
	env.background_color = sky.lerp(Color(0.55, 0.58, 0.62) * day + Color(0.05, 0.05, 0.08), cloud)
	RenderingServer.global_shader_parameter_set("daylight", lerpf(0.35, 1.0, day) * (1.0 - cloud * 0.3))
	lamp.light_energy = (1.0 - day) * (1.4 + flash)
	lamp.omni_range = 7.0 + flash * 6.0
	if bolt > 0.0:
		env.ambient_light_energy += bolt * 1.5
		env.background_color = env.background_color.lerp(Color(0.9, 0.92, 1.0), bolt * 0.6)
	# Near a legend's landmark the sky darkens to its colour.
	if gloom > 0.0: env.background_color = env.background_color.lerp(gloom_col * maxf(day, 0.4), gloom * 0.75)
	var fog_col: Color = Color(0.82, 0.7, 0.48) if weather == "sandstorm" else (Color(0.45, 0.42, 0.42) if weather == "ashfall" else env.background_color)
	if gloom > 0.05 and fog_amount < 0.3:
		fog_col = env.background_color
	env.fog_enabled = fog_amount > 0.01 or gloom > 0.05
	env.fog_light_color = fog_col * maxf(day, 0.3)
	env.fog_density = maxf(0.045 * fog_amount, 0.0012 * gloom)
	rain.emitting = weather in ["rain", "storm"]
	snow.emitting = weather in ["snow", "blizzard"]
	snow.direction = Vector3(1.0, -0.6, 0) if weather == "blizzard" else Vector3(0.15, -1, 0)
	snow.initial_velocity_max = 8.0 if weather == "blizzard" else 1.0
	sand.emitting = weather == "sandstorm"
	petals.emitting = weather == "petals"
	leaves.emitting = weather == "leaves"
	ash.emitting = weather == "ashfall"

## The ground under the player, grouped as the old weather picked by.
func _here() -> String:
	if gen == null or player_node == null: return "green"
	var x := clampi(int(player_node.global_position.x), 0, IslandGen.SIZE - 1)
	var z := clampi(int(player_node.global_position.z), 0, IslandGen.SIZE - 1)
	var g := gen.ground_id[z * IslandGen.SIZE + x]
	match g:
		IslandGen.G.DESERT, IslandGen.G.BADLANDS, IslandGen.G.SALT: return "desert"
		IslandGen.G.VOLCANO, IslandGen.G.ASH: return "volcano"
		IslandGen.G.SNOW, IslandGen.G.ICE, IslandGen.G.ALPINE, IslandGen.G.TAIGA, IslandGen.G.FLOOR: return "cold"
		IslandGen.G.TALL, IslandGen.G.HAUNTED: return "woods"
		IslandGen.G.SAND, IslandGen.G.MUDFLAT: return "beach"
		IslandGen.G.SWAMP_MUD, IslandGen.G.SWAMP_GRASS: return "swamp"
		IslandGen.G.SAVANNA: return "savanna"
	return "green"

## Weathers that can happen on the current ground in this season.
func _allowed() -> Array:
	var s := season()
	var here := _here()
	var ok := ["clear", "cloudy"]
	match here:
		"desert": ok.append_array(["sandstorm"])
		"volcano": ok.append_array(["ashfall"])
		"cold": ok.append_array(["snow", "blizzard", "fog"])
		_:
			ok.append_array(["rain", "storm", "fog"])
			if s == 3 and cold > 0.35: ok.append_array(["snow"])
			if s == 0 and here in ["green", "woods"]: ok.append("petals")
			if s == 2 and here in ["green", "woods", "swamp"]: ok.append("leaves")
	return ok

func _roll() -> void:
	weather_left = rng.randf_range(240.0, 480.0)
	if not Options.get_value("weather_events") or WorldSettings.val("weather") == "off":
		weather = "clear"
		return
	var ok := _allowed()
	var here := _here()
	var w := {"clear": 3.0 if WorldSettings.val("weather") == "less" else 1.0, "rain": 0.35 * (1.0 - arid * 0.8), "storm": 0.1 * (1.0 - arid * 0.8),
		"fog": 0.15 if here in ["swamp", "woods", "cold"] else 0.07, "snow": 0.35, "blizzard": 0.12,
		"sandstorm": 0.35, "ashfall": 0.45, "petals": 0.25, "leaves": 0.3, "cloudy": 0.12 if here == "desert" else 0.4}
	var total := 0.0
	for k in ok: total += float(w.get(k, 0.0))
	var r := rng.randf() * total
	for k in ok:
		r -= float(w.get(k, 0.0))
		if r <= 0.0:
			weather = k
			return
	weather = "clear"
