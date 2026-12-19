class_name SpireFx
extends Node3D
## The bird landmarks' 3D dressing over their landform (IslandGen.spire_*):
## Storm Peak black needles, a storm wheeling overhead and lightning on the
## peaks; Frozen Spire a crystal spire on the summit and ice shards on the
## tiers; Caldera Nest lava down its gullies into steaming sea and a smoke
## plume from the crater.

var gen: IslandGen
var bolts: ImmediateMesh
var bolt_mi: MeshInstance3D
var flash: OmniLight3D
var bolt_t := 0.0
var bolt_live := 0.0
var bolt_path: Array = []
var rng := RandomNumberGenerator.new()
var cloud: MeshInstance3D

func build(g: IslandGen, main: Node) -> void:
	gen = g
	rng.seed = g.seed_value + 4242
	if g.spire.x < 0: return
	match g.spire_bird:
		"zapdos": _storm()
		"articuno": _ice()
		"moltres": _fire(main)

func _y(p: Vector2) -> float:
	return gen.height_at(p.x, p.y)

# --- Storm Peak --------------------------------------------------------------

func _storm() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# A black needle on every peak, finishing the cone to a sharp tip.
	for q in gen.spire_peaks:
		var c: Vector2 = q[0]
		var top := _y(c)
		var r: float = q[1] * 0.5
		var h: float = q[2] * 0.55 + 2.0
		Props3D._cone_st(st, rng, r, h, 6, 6, 0.28, 0.12, Transform3D(Basis(Vector3.UP, rng.randf() * TAU), Vector3(c.x, top - h * 0.3, c.y)))
		# A second, thinner spike beside the big ones.
		if q[2] > 12.0:
			var o := c + Vector2.from_angle(rng.randf() * TAU) * r * 0.9
			Props3D._cone_st(st, rng, r * 0.5, h * 0.6, 5, 5, 0.3, 0.2, Transform3D(Basis(), Vector3(o.x, _y(o) - 1.0, o.y)))
	# Needles crowning each outer mass.
	for ms in gen.spire_massifs:
		for i in 5:
			var c: Vector2 = ms[0] + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.0, float(ms[1]))
			Props3D._cone_st(st, rng, rng.randf_range(1.2, 2.4), rng.randf_range(5.0, 10.0), 6, 6, 0.28, 0.12, Transform3D(Basis(), Vector3(c.x, _y(c) - 1.5, c.y)))
	# Crown spikes round the summit.
	for a in 9:
		var ang := TAU * a / 9.0 + rng.randf_range(-0.2, 0.2)
		var dir := Vector2.from_angle(ang)
		if dir.dot(gen.spire_land) > 0.7: continue
		var c := gen.spire + dir * (gen.spire_r - 0.6)
		Props3D._cone_st(st, rng, rng.randf_range(0.8, 1.4), rng.randf_range(3.0, 6.0), 5, 5, 0.3, 0.15, Transform3D(Basis(), Vector3(c.x, _y(c) - 0.5, c.y)))
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = RockForms.mat(6)
	add_child(mi)
	bolts = ImmediateMesh.new()
	bolt_mi = MeshInstance3D.new()
	bolt_mi.mesh = bolts
	var bm := StandardMaterial3D.new()
	bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bm.albedo_color = Color(1.0, 0.95, 0.6)
	bm.cull_mode = BaseMaterial3D.CULL_DISABLED
	bolt_mi.material_override = bm
	bolt_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(bolt_mi)
	flash = OmniLight3D.new()
	flash.light_color = Color(1.0, 0.95, 0.7)
	flash.omni_range = 60.0
	flash.light_energy = 0.0
	add_child(flash)
	bolt_t = 1.0

func _process(delta: float) -> void:
	if bolts == null: return
	bolt_t -= delta
	if bolt_t <= 0.0:
		bolt_t = rng.randf_range(1.5, 5.0)
		bolt_live = 0.28
		# Strike the summit crown or a peak, from the cloud.
		var target := gen.spire + Vector2.from_angle(rng.randf() * TAU) * gen.spire_r * 0.8
		if not gen.spire_peaks.is_empty() and rng.randf() < 0.6:
			target = gen.spire_peaks[rng.randi() % gen.spire_peaks.size()][0]
		var top := Vector3(target.x + rng.randf_range(-12, 12), 57.0, target.y + rng.randf_range(-12, 12))
		var foot := Vector3(target.x, _y(target) + 1.0, target.y)
		bolt_path = [top]
		var n := 14
		for i in range(1, n):
			var t := float(i) / n
			bolt_path.append(top.lerp(foot, t) + Vector3(rng.randf_range(-1.6, 1.6), 0, rng.randf_range(-1.6, 1.6)) * (1.0 - t * 0.6))
		bolt_path.append(foot)
		flash.position = foot + Vector3(0, 4, 0)
	bolts.clear_surfaces()
	if bolt_live > 0.0:
		bolt_live -= delta
		flash.light_energy = 6.0 * clampf(bolt_live / 0.28, 0.0, 1.0)
		if bolt_live > 0.06 or fmod(bolt_live, 0.04) < 0.02:
			bolts.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
			for i in bolt_path.size() - 1:
				var a: Vector3 = bolt_path[i]
				var b: Vector3 = bolt_path[i + 1]
				for side in [Vector3(0.18, 0, 0), Vector3(0, 0, 0.18)]:
					bolts.surface_add_vertex(a - side)
					bolts.surface_add_vertex(a + side)
					bolts.surface_add_vertex(b + side)
					bolts.surface_add_vertex(a - side)
					bolts.surface_add_vertex(b + side)
					bolts.surface_add_vertex(b - side)
			bolts.surface_end()
	else:
		flash.light_energy = 0.0
	if cloud != null: cloud.rotation.y += delta * 0.05

# --- Frozen Spire --------------------------------------------------------------

func _ice() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# The crystal spire: one great shard and its cluster on the summit's far
	# side, away from the cave ramp and the nest.
	var back := gen.spire - gen.spire_land * (gen.spire_r * 0.35)
	var y0 := _y(back) - 1.0
	Props3D._crystal_st(st, 3.4, 22.0, Vector3.ZERO, Transform3D(Basis(Vector3.UP, rng.randf() * TAU), Vector3(back.x, y0, back.y)))
	for i in 6:
		var o := back + Vector2.from_angle(TAU * i / 6.0 + rng.randf_range(-0.3, 0.3)) * rng.randf_range(2.0, 3.6)
		var tilt := Vector3(rng.randf_range(-0.35, 0.35), 0, rng.randf_range(-0.35, 0.35))
		Props3D._crystal_st(st, rng.randf_range(1.0, 1.9), rng.randf_range(6.0, 13.0), tilt, Transform3D(Basis(), Vector3(o.x, y0, o.y)))
	# Shards along the tier edges and on the ice peaks.
	var masses: Array = [[gen.spire, gen.spire_r]]
	for ms in gen.spire_massifs: masses.append([ms[0], ms[1]])
	for i in 90:
		var mm: Array = masses[rng.randi() % masses.size()]
		var dir := Vector2.from_angle(rng.randf() * TAU)
		var c: Vector2 = mm[0] + dir * rng.randf_range(float(mm[1]) + 1.0, float(mm[1]) + 22.0 * gen.spire_scale)
		if (c - gen.spire).normalized().dot(gen.spire_land) > 0.75 and c.distance_to(gen.spire) < 50.0: continue
		if _y(c) < 1.0: continue
		var tilt := Vector3(dir.x, 0, dir.y).cross(Vector3.UP) * rng.randf_range(-0.4, 0.4)
		Props3D._crystal_st(st, rng.randf_range(0.4, 1.1), rng.randf_range(1.5, 5.0), tilt, Transform3D(Basis(), Vector3(c.x, _y(c) - 0.3, c.y)))
	# A great shard on each outer mass too.
	for ms in gen.spire_massifs:
		var c: Vector2 = ms[0]
		Props3D._crystal_st(st, float(ms[1]) * 0.35, float(ms[2]) * 0.6, Vector3(rng.randf_range(-0.15, 0.15), 0, rng.randf_range(-0.15, 0.15)), Transform3D(Basis(Vector3.UP, rng.randf() * TAU), Vector3(c.x, _y(c) - 1.0, c.y)))
	for q in gen.spire_peaks:
		var c: Vector2 = q[0]
		Props3D._crystal_st(st, q[1] * 0.4, q[2] * 0.7 + 2.0, Vector3(rng.randf_range(-0.2, 0.2), 0, rng.randf_range(-0.2, 0.2)), Transform3D(Basis(), Vector3(c.x, _y(c) - q[2] * 0.4, c.y)))
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = Props3D.gem_mat(Color(0.62, 0.86, 1.0))
	add_child(mi)

# --- Caldera Nest --------------------------------------------------------------

func _fire(main: Node) -> void:
	var lava := ShaderMaterial.new()
	lava.shader = load("res://shaders/lava.gdshader")
	for a: float in gen.spire_lava:
		var dir := Vector2.from_angle(a)
		var side := Vector2(-dir.y, dir.x)
		var v := PackedVector3Array()
		var idx := PackedInt32Array()
		var d := gen.spire_r + 0.5
		var rows := 0
		var foot := Vector3.ZERO
		while d < gen.spire_r + 45.0 * gen.spire_scale:
			var c := gen.spire + dir * d
			var y := _y(c)
			if y < 0.05: break
			var w := 0.7 + 0.5 * (d - gen.spire_r) / 24.0
			for e in 3:
				var p := c + side * w * float(e - 1)
				v.append(Vector3(p.x, maxf(_y(p), y) + 0.07, p.y))
			if rows > 0:
				var b := (rows - 1) * 3
				for e in 2: idx.append_array([b + e, b + e + 1, b + e + 4, b + e, b + e + 4, b + e + 3])
			rows += 1
			foot = Vector3(c.x, 0.1, c.y)
			d += 0.5
		if rows < 2: continue
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_INDEX] = idx
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		var mi := MeshInstance3D.new()
		mi.mesh = am
		mi.material_override = lava
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		# Steam where it meets the sea.
		add_child(main._mist3d(foot, dir, 1.2, 6.0))
	# Smoke from the crater: dark puffs billowing up and drifting.
	var p := CPUParticles3D.new()
	p.position = Vector3(gen.spire.x, 24.0, gen.spire.y)
	p.amount = 40
	p.lifetime = 7.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = gen.spire_r * 0.5
	p.direction = Vector3(0.15, 1, 0)
	p.spread = 18.0
	p.initial_velocity_min = 2.5
	p.initial_velocity_max = 4.5
	p.gravity = Vector3(0.4, 0.3, 0.1)
	p.damping_min = 0.2
	p.damping_max = 0.5
	p.angular_velocity_min = -30.0
	p.angular_velocity_max = 30.0
	p.scale_amount_min = 2.0
	p.scale_amount_max = 3.5
	var sc := Curve.new()
	sc.add_point(Vector2(0, 0.4))
	sc.add_point(Vector2(1, 2.6))
	p.scale_amount_curve = sc
	var ramp := Gradient.new()
	ramp.set_color(0, Color(0.95, 0.45, 0.15, 0.0))
	ramp.add_point(0.08, Color(0.55, 0.35, 0.28, 0.7))
	ramp.add_point(0.4, Color(0.28, 0.26, 0.27, 0.55))
	ramp.set_color(ramp.get_point_count() - 1, Color(0.3, 0.3, 0.32, 0.0))
	p.color_ramp = ramp
	var sm := SphereMesh.new()
	sm.radius = 0.5
	sm.height = 0.9
	sm.radial_segments = 8
	sm.rings = 4
	var m := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = "shader_type spatial;\nrender_mode blend_mix, depth_draw_never, cull_back, specular_disabled;\nvoid fragment() { float rim = clamp(dot(NORMAL, VIEW), 0.0, 1.0); ALBEDO = COLOR.rgb; ALPHA = COLOR.a * pow(rim, 1.4); }\n"
	m.shader = sh
	sm.material = m
	p.mesh = sm
	add_child(p)
	var glow := OmniLight3D.new()
	glow.light_color = Color(1.0, 0.45, 0.15)
	glow.omni_range = 22.0
	glow.light_energy = 2.0
	glow.position = Vector3(gen.spire.x, 27.0, gen.spire.y)
	add_child(glow)
