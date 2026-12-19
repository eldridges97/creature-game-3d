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
			var d := Vector2(pl.global_position.x, pl.global_position.z).distance_to(gen.spire)
			ck.gloom = smoothstep(250.0 * gen.spire_scale, 110.0 * gen.spire_scale, d)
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
	add_child(cloud_bank(xs, Color(0.95, 0.97, 1.0), Color(0.58, 0.64, 0.74), 0.7))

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
		var wob := rng.randf() * 10.0
		while d < d0 + 80.0:
			var c := src + dir * d + side * sin(d * 0.12 + wob) * 2.5
			var y := _y(c)
			if y < 0.05: break
			var w := 1.0 + 1.6 * clampf((d - d0) / 40.0, 0.0, 1.0)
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
	# Smoke from the crater: dark puffs billowing up and drifting.
	var p := CPUParticles3D.new()
	p.position = Vector3(gen.spire.x, 24.0, gen.spire.y)
	p.amount = 70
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
	p.scale_amount_min = 3.0
	p.scale_amount_max = 5.0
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
	for q in gen.spire_pools:
		_pool(q[0], q[1], float(q[2]) + 0.35, bub)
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

func _pool(c: Vector2, r: float, y: float, mat: Material) -> void:
	var disc := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = r + 0.3
	cyl.bottom_radius = r + 0.3
	cyl.height = 0.1
	cyl.radial_segments = 24
	disc.mesh = cyl
	disc.material_override = mat
	disc.position = Vector3(c.x, y, c.y)
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(disc)
	# No walking into it.
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = r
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
