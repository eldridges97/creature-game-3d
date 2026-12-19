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
var cloud: Node3D
var main_ref: Node
var gloom_col := Color()
var calmed := false     # the bird's caught: its storm or blizzard is over

func build(g: IslandGen, main: Node) -> void:
	gen = g
	main_ref = main
	rng.seed = g.seed_value + 4242
	if g.spire.x < 0: return
	gloom_col = {"zapdos": Color(0.16, 0.17, 0.24), "articuno": Color(0.42, 0.5, 0.62), "moltres": Color(0.3, 0.17, 0.13)}.get(g.spire_bird, Color())
	match g.spire_bird:
		"zapdos": _storm()
		"articuno": _ice()
		"moltres": _fire(main)

func _y(p: Vector2) -> float:
	return gen.height_at(p.x, p.y)

## The summit hatch (the cave's top mouth), centre of its cell.
func _hatch() -> Vector2:
	for i in gen.caves.size():
		if gen.cave_sys[i] == 1000 and gen.cave_ground[i]: return Vector2(gen.caves[i]) + Vector2(0.5, 0.5)
	return gen.spire

## Clear of the summit's walkway: the hatch, the nest, and the path between.
func _clear_of_path(p: Vector2, wide := 1.6) -> bool:
	var a := _hatch()
	var b := gen.spire_nest
	var ab := b - a
	var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 0.001), 0.0, 1.0)
	return p.distance_to(a + ab * t) > wide and p.distance_to(a) > 3.0 and p.distance_to(b) > 2.6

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
	_storm_cloud()
	_storm_rain()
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
	# The sky darkens as you near the landmark.
	if main_ref != null and gen != null and gen.spire.x >= 0:
		var pl: Node3D = main_ref.player
		var ck = main_ref.clock
		if pl != null and ck != null:
			var live: bool = main_ref.legends == null or main_ref.legends.spire_live()
			if not live and not calmed:
				# Caught: the storm, blizzard or pall clears (the volcano still smokes).
				calmed = true
				for c in get_children():
					if not c.has_meta("weather"): continue
					c.visible = false
					if c is CPUParticles3D: c.emitting = false
				if bolts != null: bolts.clear_surfaces()
				bolts = null
			var d := Vector2(pl.global_position.x, pl.global_position.z).distance_to(gen.spire)
			ck.gloom = 0.0 if calmed else smoothstep(250.0 * gen.spire_scale, 110.0 * gen.spire_scale, d)
			ck.gloom_col = gloom_col
	if cloud != null: cloud.rotation.y += delta * 0.03
	if bolts == null: return
	bolt_t -= delta
	if bolt_t <= 0.0:
		bolt_t = rng.randf_range(1.5, 5.0)
		bolt_live = 0.28
		# Strike the summit crown or a peak, from the cloud.
		var target := gen.spire + Vector2.from_angle(rng.randf() * TAU) * gen.spire_r * 0.8
		if not gen.spire_peaks.is_empty() and rng.randf() < 0.6:
			target = gen.spire_peaks[rng.randi() % gen.spire_peaks.size()][0]
		var top := Vector3(target.x + rng.randf_range(-12, 12), 60.0, target.y + rng.randf_range(-12, 12))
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

## A real 3D storm: hundreds of dark cloud puffs in spiral arms round a
## clear eye over the summit, a ragged outer wall, rain falling beneath.
func _storm_cloud() -> void:
	cloud = Node3D.new()
	cloud.position = Vector3(gen.spire.x, 0, gen.spire.y)
	add_child(cloud)
	var xs: Array = []
	var S := gen.spire_scale
	# Low enough for the play camera (which looks down) to see: the storm
	# wheels round the island, the eye open over the peak. Soft billboards
	# overlapping into a mass, not balls.
	for arm in 3:
		var a0 := TAU * arm / 3.0
		for i in 150:
			var t := rng.randf()
			var rad := lerpf(42.0, 125.0, t) * S
			var ang := a0 + log(rad / 20.0) * 2.2 + rng.randf_range(-0.4, 0.4)
			var o := Vector2.from_angle(ang) * (rad + rng.randf_range(-12, 12))
			var w := lerpf(22.0, 38.0, t) * rng.randf_range(0.75, 1.25)
			xs.append(Transform3D(Basis.from_scale(Vector3(w, w * 0.6, 1)), Vector3(o.x, lerpf(52.0, 40.0, t) + rng.randf_range(-5, 5), o.y)))
	for i in 60:
		var o := Vector2.from_angle(TAU * i / 60.0 + rng.randf_range(-0.05, 0.05)) * rng.randf_range(38.0, 48.0) * S
		for k in 3:
			var w := rng.randf_range(18.0, 26.0)
			xs.append(Transform3D(Basis.from_scale(Vector3(w, w * 0.75, 1)), Vector3(o.x, 40.0 + k * 9.0 + rng.randf_range(-2, 2), o.y)))
	cloud.add_child(cloud_bank(xs, Color(0.42, 0.43, 0.5), Color(0.1, 0.11, 0.15), 0.85))

## Soft cloud billboards from transforms (scale = width, height).
static func cloud_bank(xs: Array, top: Color, under: Color, dens: float) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = QuadMesh.new()
	mm.instance_count = xs.size()
	for i in xs.size(): mm.set_instance_transform(i, xs[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/cloud_bb.gdshader")
	m.set_shader_parameter("top_col", top)
	m.set_shader_parameter("under_col", under)
	m.set_shader_parameter("density", dens)
	mmi.material_override = m
	var bb := AABB(xs[0].origin, Vector3.ZERO)
	for x: Transform3D in xs: bb = bb.expand(x.origin)
	mmi.custom_aabb = bb.grow(40.0)
	return mmi

func _storm_rain() -> void:
	var S := gen.spire_scale
	# Rain under the storm.
	var rain := CPUParticles3D.new()
	rain.position = Vector3(0, 42, 0)
	rain.amount = 900
	rain.lifetime = 1.2
	rain.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	rain.emission_box_extents = Vector3(80, 1, 80) * S
	rain.direction = Vector3(0.1, -1, 0)
	rain.spread = 3.0
	rain.initial_velocity_min = 38.0
	rain.initial_velocity_max = 44.0
	rain.gravity = Vector3.ZERO
	var q := QuadMesh.new()
	q.size = Vector2(0.06, 1.6)
	var rm := StandardMaterial3D.new()
	rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rm.albedo_color = Color(0.75, 0.8, 0.9, 0.35)
	rm.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	rm.cull_mode = BaseMaterial3D.CULL_DISABLED
	q.material = rm
	rain.mesh = q
	rain.visibility_aabb = AABB(Vector3(-110, -80, -110), Vector3(220, 90, 220))
	cloud.add_child(rain)
	cloud.set_meta("weather", true)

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
	# The summit: a field of ice spikes and frozen rocks, the walkway from
	# the hatch to the nest left clear.
	var rk := SurfaceTool.new()
	rk.begin(Mesh.PRIMITIVE_TRIANGLES)
	var top_r := gen.spire_r - 1.0
	var placed := 0
	for i in 400:
		if placed >= 110: break
		var p := gen.spire + Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * top_r
		if not _clear_of_path(p): continue
		if p.distance_to(back) < 4.0: continue
		var y := _y(p) - 0.2
		if rng.randf() < 0.72:
			var tilt := Vector3(rng.randf_range(-0.45, 0.45), 0, rng.randf_range(-0.45, 0.45))
			Props3D._crystal_st(st, rng.randf_range(0.25, 0.8), rng.randf_range(1.0, 4.5), tilt, Transform3D(Basis(), Vector3(p.x, y, p.y)))
		else:
			var w := rng.randf_range(0.5, 1.3)
			Props3D._rock_st(rk, rng, 1.0, "block", Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(w, w * 0.7, w)), Vector3(p.x, y + w * 0.3, p.y)), false)
		placed += 1
	rk.generate_normals()
	var rmi := MeshInstance3D.new()
	rmi.mesh = rk.commit()
	rmi.material_override = RockForms.mat(3)
	add_child(rmi)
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
	_ice_arches()
	_snow_clouds()

## Ice arches standing out of the sea off the coast, the sea flowing under.
func _ice_arches() -> void:
	var made := 0
	for t in 60:
		if made >= 2: break
		var dir := Vector2.from_angle(rng.randf() * TAU)
		if dir.dot(gen.spire_land) > 0.3: continue
		# Walk out to the coast.
		var d := 20.0
		while d < 140.0 and _y(gen.spire + dir * d) > 0.0: d += 1.0
		if d >= 140.0: continue
		var coast := gen.spire + dir * d
		var side := Vector2(-dir.y, dir.x) * (1.0 if rng.randf() < 0.5 else -1.0)
		var a := coast + dir * 2.0
		var b := a + (dir * 0.5 + side).normalized() * rng.randf_range(13.0, 18.0)
		if _y(b) > -0.5: continue
		_arch(Vector3(a.x, -2.0, a.y), Vector3(b.x, -2.5, b.y), rng.randf_range(10.0, 14.0))
		made += 1

func _arch(a: Vector3, b: Vector3, hgt: float) -> void:
	# Carved from chunky ice blocks: broad flared feet, a thick sagging span,
	# slabs and shards sticking out, all overlapping into one mass.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 22
	for i in n + 1:
		var t := float(i) / n
		var c := a.lerp(b, t) + Vector3.UP * (sin(t * PI) * hgt + 1.0)
		var foot := pow(absf(t - 0.5) * 2.0, 3.0)
		var w := lerpf(2.6, 5.0, foot) * rng.randf_range(0.85, 1.15)
		var xf := Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(w, w * rng.randf_range(0.8, 1.1), w)), c)
		Props3D._rock_st(st, rng, 1.0, "block", xf, false)
		# Feet go down into the sea in a pile.
		if foot > 0.4:
			for k in 2:
				var down := c + Vector3(rng.randf_range(-2, 2), -float(k + 1) * 3.0, rng.randf_range(-2, 2))
				Props3D._rock_st(st, rng, 1.0, "block", Transform3D(Basis().scaled(Vector3.ONE * w * 1.2), down), false)
	st.generate_normals()
	var mesh := st.commit()
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = RockForms.mat(3)
	add_child(mi)
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	cs.shape = mesh.create_trimesh_shape()
	body.add_child(cs)
	add_child(body)

## Low pale snow cloud drifting round the glacier and its masses.
func _snow_clouds() -> void:
	var xs: Array = []
	var S := gen.spire_scale
	for i in 140:
		var ang := rng.randf() * TAU
		var rad := rng.randf_range(35.0, 110.0) * S
		var o := gen.spire + Vector2.from_angle(ang) * rad
		var w := rng.randf_range(16.0, 30.0)
		xs.append(Transform3D(Basis.from_scale(Vector3(w, w * 0.55, 1)), Vector3(o.x, rng.randf_range(26.0, 40.0), o.y)))
	for ms in gen.spire_massifs:
		for k in 14:
			var o: Vector2 = ms[0] + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(6.0, 16.0)
			var w := rng.randf_range(10.0, 18.0)
			xs.append(Transform3D(Basis.from_scale(Vector3(w, w * 0.5, 1)), Vector3(o.x, float(ms[2]) * rng.randf_range(0.55, 0.9), o.y)))
	var sb := cloud_bank(xs, Color(0.95, 0.97, 1.0), Color(0.58, 0.64, 0.74), 0.7)
	sb.set_meta("weather", true)
	add_child(sb)
	# The blizzard: snow driven sideways on a howling wind across the island.
	var sn := CPUParticles3D.new()
	sn.position = Vector3(gen.spire.x, 18.0, gen.spire.y)
	sn.amount = 1400
	sn.lifetime = 2.2
	sn.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	sn.emission_box_extents = Vector3(90, 16, 90) * gen.spire_scale
	sn.direction = Vector3(1, -0.25, 0.35)
	sn.spread = 10.0
	sn.initial_velocity_min = 16.0
	sn.initial_velocity_max = 24.0
	sn.gravity = Vector3(0, -2.0, 0)
	var sq := QuadMesh.new()
	sq.size = Vector2(0.5, 0.12)
	var smm := StandardMaterial3D.new()
	smm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smm.albedo_color = Color(1, 1, 1, 0.75)
	smm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	sq.material = smm
	sn.mesh = sq
	sn.visibility_aabb = AABB(Vector3(-130, -30, -130), Vector3(260, 60, 260))
	sn.set_meta("weather", true)
	add_child(sn)
	# Drifting snow haze low over the ice, streaming the same way.
	var hz := CPUParticles3D.new()
	hz.position = Vector3(gen.spire.x, 6.0, gen.spire.y)
	hz.amount = 50
	hz.lifetime = 6.0
	hz.preprocess = 6.0
	hz.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	hz.emission_box_extents = Vector3(70, 6, 70) * gen.spire_scale
	hz.direction = Vector3(1, 0, 0.35)
	hz.spread = 5.0
	hz.initial_velocity_min = 10.0
	hz.initial_velocity_max = 14.0
	hz.gravity = Vector3.ZERO
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1, 1, 1, 0))
	ramp.add_point(0.3, Color(1, 1, 1, 0.55))
	ramp.set_color(ramp.get_point_count() - 1, Color(1, 1, 1, 0))
	hz.color_ramp = ramp
	var hq := QuadMesh.new()
	hq.size = Vector2(16, 6)
	var hm := ShaderMaterial.new()
	hm.shader = load("res://shaders/cloud_bb.gdshader")
	hm.set_shader_parameter("top_col", Color(1, 1, 1))
	hm.set_shader_parameter("under_col", Color(0.8, 0.85, 0.92))
	hm.set_shader_parameter("density", 0.6)
	hq.material = hm
	hz.mesh = hq
	hz.visibility_aabb = AABB(Vector3(-130, -20, -130), Vector3(260, 40, 260))
	hz.set_meta("weather", true)
	add_child(hz)

## Aurora curtains over the glacier: faint by day, bright at night.
func _aurora() -> void:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/aurora.gdshader")
	for i in 3:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var a0 := rng.randf() * TAU
		var rad := rng.randf_range(50.0, 90.0)
		var n := 40
		for k in n:
			var t0 := float(k) / n
			var t1 := float(k + 1) / n
			var p0 := gen.spire + Vector2.from_angle(a0 + t0 * 1.6) * (rad + sin(t0 * 9.0) * 8.0)
			var p1 := gen.spire + Vector2.from_angle(a0 + t1 * 1.6) * (rad + sin(t1 * 9.0) * 8.0)
			var lo := 62.0 + i * 6.0
			var hi := lo + 26.0
			st.set_uv(Vector2(t0 * 6.0 + i, 0)); st.add_vertex(Vector3(p0.x, lo, p0.y))
			st.set_uv(Vector2(t1 * 6.0 + i, 0)); st.add_vertex(Vector3(p1.x, lo, p1.y))
			st.set_uv(Vector2(t1 * 6.0 + i, 1)); st.add_vertex(Vector3(p1.x, hi, p1.y))
			st.set_uv(Vector2(t0 * 6.0 + i, 0)); st.add_vertex(Vector3(p0.x, lo, p0.y))
			st.set_uv(Vector2(t1 * 6.0 + i, 1)); st.add_vertex(Vector3(p1.x, hi, p1.y))
			st.set_uv(Vector2(t0 * 6.0 + i, 1)); st.add_vertex(Vector3(p0.x, hi, p0.y))
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)

# --- Caldera Nest --------------------------------------------------------------

func _fire(main: Node) -> void:
	var lava := ShaderMaterial.new()
	lava.shader = load("res://shaders/lava.gdshader")
	for lf in gen.spire_lava:
		var src: Vector2 = lf[0]
		var dir := Vector2.from_angle(float(lf[1]))
		var side := Vector2(-dir.y, dir.x)
		var v := PackedVector3Array()
		var idx := PackedInt32Array()
		var d: float = lf[2]
		var d0 := d
		var rows := 0
		var foot := Vector3.ZERO
		while d < d0 + 80.0:
			var c := src + dir * d + side * gen.lava_wobble(lf, d)
			var y := _y(c)
			if y < 0.05: break
			var w := 1.0 + 1.6 * clampf((d - d0) / 40.0, 0.0, 1.0)
			# Five across, each hugging the gully floor but never climbing its
			# sides (no twisted sheets).
			for e in 5:
				var p := c + side * w * (float(e) - 2.0) * 0.5
				v.append(Vector3(p.x, clampf(_y(p), y - 0.3, y + 0.25) + 0.08, p.y))
			if rows > 0:
				var b := (rows - 1) * 5
				for e in 4: idx.append_array([b + e, b + e + 1, b + e + 6, b + e, b + e + 6, b + e + 5])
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
		# Steam where it meets the sea, a glow along the flow.
		add_child(main._mist3d(foot, dir, 2.0, 9.0))
		add_child(main._mist3d(foot, dir, 2.0, 9.0, true))
		var gl := OmniLight3D.new()
		gl.light_color = Color(1.0, 0.42, 0.12)
		gl.omni_range = 14.0
		gl.light_energy = 1.4
		var mid := src + dir * (d0 + d) * 0.5
		gl.position = Vector3(mid.x, _y(mid) + 3.0, mid.y)
		add_child(gl)
	# Heavy smoke from the crater and the vent: thick billows rising, lit
	# orange from below, spreading into a dark pall downwind.
	# From a fissure in the crater's back wall, clear of the nest and the
	# camera above it.
	var fis := gen.spire - gen.spire_land * (gen.spire_r + 1.5)
	_plume(Vector3(fis.x, _y(fis) + 2.0, fis.y), 1.0)
	for ms in gen.spire_massifs:
		var c: Vector2 = ms[0]
		_plume(Vector3(c.x, _y(c) + 1.0, c.y), 0.6)
	var xs: Array = []
	var wind := -gen.spire_land.rotated(0.4)   # drifts out to sea, away from the way in
	for i in 90:
		var t := rng.randf()
		var o := gen.spire + wind * t * 110.0 + Vector2(-wind.y, wind.x) * rng.randf_range(-1, 1) * (12.0 + t * 30.0)
		var w := rng.randf_range(22.0, 36.0) * (0.7 + t * 0.6)
		xs.append(Transform3D(Basis.from_scale(Vector3(w, w * 0.6, 1)), Vector3(o.x, 52.0 + t * 10.0 + rng.randf_range(-4, 4), o.y)))
	var pall := cloud_bank(xs, Color(0.3, 0.27, 0.27), Color(0.09, 0.07, 0.07), 0.6)
	pall.set_meta("weather", true)
	add_child(pall)
	# Embers rising from the crater and the vent.
	for src in [gen.spire] + gen.spire_massifs.map(func(m): return m[0]):
		var em := CPUParticles3D.new()
		em.position = Vector3(src.x, _y(src) + 1.0, src.y)
		em.amount = 60
		em.lifetime = 3.0
		em.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		em.emission_sphere_radius = 4.0
		em.direction = Vector3.UP
		em.spread = 25.0
		em.initial_velocity_min = 3.0
		em.initial_velocity_max = 7.0
		em.gravity = Vector3(0.5, -1.0, 0)
		var eq := QuadMesh.new()
		eq.size = Vector2(0.18, 0.18)
		var emm := StandardMaterial3D.new()
		emm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		emm.albedo_color = Color(1.0, 0.55, 0.15)
		emm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		eq.material = emm
		em.mesh = eq
		add_child(em)
	# Lava pools: bubbling, with a glow and bubbles rising and popping.
	var bub := ShaderMaterial.new()
	bub.shader = lava.shader
	bub.set_shader_parameter("bubbles", true)
	_crater_lava(bub)
	for q in gen.spire_pools:
		_pool(q, float(q[2]) + 0.35, bub)
	# The vent's crater holds a lava pool.
	for ms in gen.spire_massifs:
		var c: Vector2 = ms[0]
		var pool := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = float(ms[1]) * 0.75
		cyl.bottom_radius = float(ms[1]) * 0.75
		cyl.height = 0.2
		cyl.radial_segments = 20
		pool.mesh = cyl
		pool.material_override = bub
		pool.position = Vector3(c.x, _y(c) + 0.5, c.y)
		add_child(pool)
	var glow := OmniLight3D.new()
	glow.light_color = Color(1.0, 0.45, 0.15)
	glow.omni_range = 22.0
	glow.light_energy = 2.0
	glow.position = Vector3(gen.spire.x, 27.0, gen.spire.y)
	add_child(glow)

func _pool(q: Array, y: float, mat: Material) -> void:
	var c: Vector2 = q[0]
	var r: float = q[1]
	# A ragged disc matching the basin's edge.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 40
	for k in n:
		var a0 := TAU * k / n
		var a1 := TAU * (k + 1) / n
		st.add_vertex(Vector3(c.x, y, c.y))
		st.add_vertex(Vector3(c.x + cos(a1) * (gen.pool_r(q, a1) + 0.3), y, c.y + sin(a1) * (gen.pool_r(q, a1) + 0.3)))
		st.add_vertex(Vector3(c.x + cos(a0) * (gen.pool_r(q, a0) + 0.3), y, c.y + sin(a0) * (gen.pool_r(q, a0) + 0.3)))
	st.generate_normals()
	var disc := MeshInstance3D.new()
	disc.mesh = st.commit()
	disc.material_override = mat
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(disc)
	# No walking into it.
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = r * 0.8
	sh.height = 3.0
	cs.shape = sh
	body.position = Vector3(c.x, y + 1.0, c.y)
	body.add_child(cs)
	add_child(body)
	var gl := OmniLight3D.new()
	gl.light_color = Color(1.0, 0.45, 0.12)
	gl.omni_range = r * 2.5 + 4.0
	gl.light_energy = 1.5
	gl.position = Vector3(c.x, y + 2.0, c.y)
	add_child(gl)
	# Blobs of lava heaved up and dropping back.
	var p := CPUParticles3D.new()
	p.position = Vector3(c.x, y + 0.1, c.y)
	p.amount = int(4 + r * 2)
	p.lifetime = 1.2
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = r * 0.8
	p.direction = Vector3.UP
	p.spread = 20.0
	p.initial_velocity_min = 1.5
	p.initial_velocity_max = 3.5
	p.gravity = Vector3(0, -6.0, 0)
	p.scale_amount_min = 0.15
	p.scale_amount_max = 0.35
	var sm := SphereMesh.new()
	sm.radius = 0.5
	sm.height = 1.0
	sm.radial_segments = 6
	sm.rings = 3
	var bm := StandardMaterial3D.new()
	bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bm.albedo_color = Color(1.0, 0.55, 0.12)
	sm.material = bm
	p.mesh = sm
	add_child(p)
	# Heat haze: a little smoke off the surface.
	var sp: Node3D = main_ref._mist3d(Vector3(c.x, y, c.y), Vector2.ZERO, r * 0.6, 3.0)
	add_child(sp)

## A column of thick smoke billows: soft cloud quads that rise, swell and
## drift, glowing orange low down.
func _plume(at: Vector3, size: float) -> void:
	var p := CPUParticles3D.new()
	p.position = at
	p.amount = int(46 * size) + 10
	p.lifetime = 12.0
	p.preprocess = 12.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 4.0 * size
	var wd := -gen.spire_land.rotated(0.4) * 0.15
	p.direction = Vector3(wd.x, 1, wd.y)
	p.spread = 12.0
	p.initial_velocity_min = 2.6
	p.initial_velocity_max = 3.6
	p.gravity = Vector3(wd.x * 2.5, 0.05, wd.y * 2.5)
	p.damping_min = 0.05
	p.damping_max = 0.12
	p.scale_amount_min = 0.8
	p.scale_amount_max = 1.2
	var sc := Curve.new()
	sc.add_point(Vector2(0, 0.35))
	sc.add_point(Vector2(0.4, 1.0))
	sc.add_point(Vector2(1, 1.9))
	p.scale_amount_curve = sc
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1.0, 0.5, 0.2, 0.0))
	ramp.add_point(0.06, Color(1.0, 0.55, 0.3, 0.95))
	ramp.add_point(0.22, Color(0.55, 0.5, 0.5, 1.0))
	ramp.set_color(ramp.get_point_count() - 1, Color(0.6, 0.58, 0.6, 0.0))
	p.color_ramp = ramp
	var q := QuadMesh.new()
	q.size = Vector2(14, 11) * size
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/cloud_bb.gdshader")
	m.set_shader_parameter("top_col", Color(0.42, 0.39, 0.39))
	m.set_shader_parameter("under_col", Color(0.12, 0.1, 0.1))
	m.set_shader_parameter("density", 0.95)
	q.material = m
	p.mesh = q
	p.visibility_aabb = AABB(Vector3(-60, -10, -60), Vector3(120, 90, 120))
	add_child(p)

## The crater floor is a lake of lava round Moltres's nest, a rock walkway
## from the hatch the only way across.
func _crater_lava(mat: Material) -> void:
	var cell := 0.5
	var rr := gen.spire_r - 2.0
	var floor_y := _y(gen.spire_nest)
	var y := floor_y + 0.12
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var body := StaticBody3D.new()
	add_child(body)
	var n := int(rr / cell)
	for j in range(-n, n + 1):
		var run0 := -9999
		for i in range(-n, n + 2):
			var p := gen.spire + Vector2(i, j) * cell
			var lava := i <= n and p.distance_to(gen.spire) < rr and _clear_of_path(p, 1.5) and absf(_y(p) - floor_y) < 0.6
			if lava:
				var x0 := p.x - cell * 0.5
				var z0 := p.y - cell * 0.5
				st.add_vertex(Vector3(x0, y, z0)); st.add_vertex(Vector3(x0 + cell, y, z0)); st.add_vertex(Vector3(x0 + cell, y, z0 + cell))
				st.add_vertex(Vector3(x0, y, z0)); st.add_vertex(Vector3(x0 + cell, y, z0 + cell)); st.add_vertex(Vector3(x0, y, z0 + cell))
				if run0 == -9999: run0 = i
			elif run0 != -9999:
				# A wall along each run of lava cells: no stepping in.
				var cs := CollisionShape3D.new()
				var bx := BoxShape3D.new()
				bx.size = Vector3((i - run0) * cell, 3.0, cell)
				cs.shape = bx
				cs.position = Vector3(gen.spire.x + ((run0 + i - 1) * 0.5) * cell, floor_y + 1.5, gen.spire.y + j * cell)
				body.add_child(cs)
				run0 = -9999
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	var gl := OmniLight3D.new()
	gl.light_color = Color(1.0, 0.45, 0.12)
	gl.omni_range = rr * 2.0
	gl.light_energy = 1.6
	gl.position = Vector3(gen.spire.x, floor_y + 3.0, gen.spire.y)
	add_child(gl)
