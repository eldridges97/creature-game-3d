class_name Player
extends CharacterBody3D
## Walks freely; terrace faces are too steep to climb, ramps are not.

const SPEED := 5.0
const RUN := 8.5
const GRAVITY := 25.0

var stick := Vector2.ZERO        # from the touch pad, -1..1
var pad_run := false             # the pad's X button
var speed_mult := 1.0            # debug: fast walk
var noclip := false              # debug: walk through walls (stays on the ground)
var flying := false              # debug: fly over land and sea, 4 m up
var facing := 0                  # 0 down 1 up 2 left 3 right
var face_dir := Vector2(0, 1)
var anim_time := 0.0
var sprite: MeshInstance3D
var mat: ShaderMaterial
var gen: IslandGen
var can_surf := false     # a team member knows Surf
var surfing := false
var riding := false       # Ride: faster on land
var can_climb := false    # a team member knows Rock Climb
var can_waterfall := false  # a team member knows Waterfall
var swimming := false       # no Surf: swimming a short way through deep water
const SWIM_REACH := 6.0     # how far from standing ground you can swim
var climb_path: Array = []  # Rock Climb: points still to reach
var velocity_hint := 0.0   # how fast you moved last frame (ripples)
var climb_push := 0.0       # how long you've walked into a wall
const CLIMB_SPEED := 3.0
var climb_speed := CLIMB_SPEED
var mount: MeshInstance3D   # Fly: the flying Pokémon you ride
var mount_mat: ShaderMaterial
var mount_species := ""
var surf_species := ""      # Surf: the first team member that knows it
var mount_tex_for := ""
var mount_four := false
var cave: Cave               # the cave you're in (main sets it), for ice
var slide := Vector2i.ZERO   # sliding on ice this way (one cell axis)
const SLIDE_SPEED := 7.0
var push_t := 0.0            # leaning on a boulder (Caldera Nest)
var ripple: MeshInstance3D  # rings on the water round you when afloat
const FLY_HEIGHT := 5.0
const RIDER_LIFT := 1.25   # rider sits on the mount's back
const STEP_MAX := 0.3   # steps this high are walked up (cliffs stay walls)
const WADE_MAX := 0.6   # deeper water stops you (Surf comes later)

func _ready() -> void:
	floor_max_angle = deg_to_rad(42.0)
	floor_snap_length = 0.6
	floor_constant_speed = true   # same pace up and down slopes
	var shape := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.32
	cap.height = 1.1
	shape.shape = cap
	shape.position.y = 0.55
	add_child(shape)
	var quad := QuadMesh.new()
	quad.size = Vector2(1.5, 1.5)
	quad.center_offset = Vector3(0, 0.75, 0)
	sprite = MeshInstance3D.new()
	sprite.mesh = quad
	mat = ShaderMaterial.new()
	mat.shader = load("res://shaders/actor.gdshader")
	mat.set_shader_parameter("tex", load("res://assets/player.png"))
	sprite.material_override = mat
	add_child(sprite)

func _physics_process(delta: float) -> void:
	var dir := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	if Input.is_physical_key_pressed(KEY_A): dir.x -= 1
	if Input.is_physical_key_pressed(KEY_D): dir.x += 1
	if Input.is_physical_key_pressed(KEY_W): dir.y -= 1
	if Input.is_physical_key_pressed(KEY_S): dir.y += 1
	if stick.length() > 0.15: dir = stick
	dir = dir.limit_length(1.0)
	# The stick is screen-relative: up walks away from the camera.
	var cy := cos(MonActor.cam_yaw)
	var sy := sin(MonActor.cam_yaw)
	dir = Vector2(cy, -sy) * dir.x + Vector2(sy, cy) * dir.y
	var running: bool = Input.is_physical_key_pressed(KEY_SHIFT) or pad_run or (Options.get_value("auto_run") and dir.length() > 0.1)
	var speed := (RUN if running else SPEED) * speed_mult
	if riding: speed *= 1.6
	if flying:
		global_position.x += dir.x * speed * 1.6 * delta
		global_position.z += dir.y * speed * 1.6 * delta
		var below := 0.0
		if gen != null and global_position.x >= 0 and global_position.z >= 0 and global_position.x <= IslandGen.SIZE - 1 and global_position.z <= IslandGen.SIZE - 1:
			below = maxf(gen.height_at(global_position.x, global_position.z), 0.0)
		global_position.y = lerpf(global_position.y, below + FLY_HEIGHT, minf(1.0, delta * 3.0))
		velocity = Vector3.ZERO
		surfing = false
		_animate(dir, running, delta)
		_animate_mount(dir, delta)
		return
	if noclip:
		global_position.x += dir.x * speed * delta
		global_position.z += dir.y * speed * delta
		global_position.y = (gen.height_at(global_position.x, global_position.z) if gen != null else 0.0) + 0.1
		velocity = Vector3.ZERO
		_animate(dir, running, delta)
		return
	# Rock Climb: up the face, then onto the top.
	if not climb_path.is_empty():
		var goal: Vector3 = climb_path[0]
		var to := goal - global_position
		var stepv := climb_speed * delta
		if to.length() <= stepv:
			global_position = goal
			climb_path.pop_front()
			if climb_path.is_empty() and gen != null:
				var dw := gen.water_depth(goal.x, goal.z)
				surfing = can_surf and dw > 0.3
				swimming = not surfing and dw > WADE_MAX
		else:
			global_position += to.normalized() * stepv
		velocity = Vector3.ZERO
		if climb_speed == CLIMB_SPEED:
			# Rock Climb: face the wall, hand over hand (quick steps, both
			# legs, a pull up on each).
			_animate(face_dir * 0.5, true, delta * 1.5)
			sprite.position.y = absf(sin(anim_time * 9.8)) * 0.12
		else:
			_animate(Vector2(to.x, to.z) if Vector2(to.x, to.z).length() > 0.05 else face_dir * 0.5, false, delta)
			_surf_visuals(Vector2(to.x, to.z))
		if climb_path.is_empty() and climb_speed == CLIMB_SPEED: sprite.position.y = 0.0
		return
	# Ice: once on it you slide until a rock or wall stops you, or you
	# reach rock floor; standing on ice you can only push off.
	if cave != null and not cave.ice.is_empty():
		if slide != Vector2i.ZERO:
			_slide_step(delta)
			return
		var here := cave.cell_of(global_position.x, global_position.z)
		if cave.is_ice(here):
			_snap_cell(here, Vector2i.ZERO)
			if dir.length() > 0.5:
				var d := _axis(dir)
				if not cave.cell_blocked(here + d): slide = d
			_animate(Vector2.ZERO, false, delta)
			return
	# Surf: float on deep water (never on lava or past the map's edge).
	# Without Surf you can still swim a little: deep water near ground you
	# could stand on (across a channel, a river or a lake's neck).
	if gen != null:
		var ahead := global_position + Vector3(dir.x, 0, dir.y) * 0.6
		var d := gen.water_depth(ahead.x, ahead.z)
		var deep_ahead := d > WADE_MAX and d < 90.0
		if surfing or swimming or (deep_ahead and (can_surf or _swim_ok(ahead.x, ahead.z))):
			if d >= 90.0: dir = Vector2.ZERO
			if not can_surf and deep_ahead and not _swim_ok(ahead.x, ahead.z): dir = Vector2.ZERO
			# Up or down a waterfall: only with Waterfall, along the fall.
			if dir.length() > 0.1 and absf(_surface(ahead.x, ahead.z) - _surface(global_position.x, global_position.z)) > 0.8:
				if can_waterfall and _try_waterfall(dir.normalized()): return
				dir = Vector2.ZERO
			var sp := SPEED * (1.2 if can_surf else 0.6)
			velocity_hint = dir.length() * sp
			global_position.x += dir.x * sp * delta
			global_position.z += dir.y * sp * delta
			var here := gen.water_depth(global_position.x, global_position.z)
			var afloat := here > (0.3 if can_surf else WADE_MAX)
			surfing = afloat and can_surf
			swimming = afloat and not can_surf
			var g := gen.height_at(global_position.x, global_position.z)
			global_position.y = gen.surface_at(global_position.x, global_position.z) - (0.35 if surfing else 0.75) if afloat else g + 0.1
			velocity = Vector3.ZERO
			_animate(dir, false, delta)
			_surf_visuals(dir)
			return
	if surfing or swimming or (mount != null and mount.visible) or (ripple != null and ripple.visible):
		surfing = false
		swimming = false
		_surf_visuals(dir)
	# Waterfall from a river's shallows too (a fall's foot is often wading depth).
	if gen != null and can_waterfall and dir.length() > 0.5 and gen.water_depth(global_position.x, global_position.z) > 0.1:
		var ah := global_position + Vector3(dir.x, 0, dir.y) * 0.6
		if absf(_surface(ah.x, ah.z) - _surface(global_position.x, global_position.z)) > 0.8 and _try_waterfall(dir.normalized()): return
	# Wading slows you down.
	if gen != null and gen.water_depth(global_position.x, global_position.z) > 0.15:
		speed *= 0.55
	velocity.x = dir.x * speed
	velocity.z = dir.y * speed
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	else:
		velocity.y = -0.5
	var before := global_position
	move_and_slide()
	# Keep out of deep water: undo the move, then try each axis alone so the
	# player slides along the shore.
	# (Each try sits on the ground at its own spot; keeping the moved height
	# while stepping back sideways put the player inside a cliff, and they
	# fell through the island.)
	if gen != null and gen.water_depth(global_position.x, global_position.z) > WADE_MAX:
		var after := global_position
		var tries := [Vector2(after.x, before.z), Vector2(before.x, after.z), Vector2(before.x, before.z)]
		for t in tries:
			if gen.water_depth(t.x, t.y) <= WADE_MAX or t == tries[2]:
				var y := before.y if t == tries[2] else maxf(before.y, gen.height_at(t.x, t.y))
				global_position = Vector3(t.x, y, t.y)
				velocity = Vector3.ZERO
				break
	# Small steps up (bumps, roots, stones): step onto them rather than
	# stick. Wading, a shore bank up to 1.3 m (the sea bed can rise that
	# much in one step). Cliffs stay walls.
	if dir.length() > 0.5 and is_on_wall() and Vector2(global_position.x - before.x, global_position.z - before.z).dot(dir.normalized()) < speed * delta * 0.5:
		var wading := gen != null and gen.water_depth(global_position.x, global_position.z) > 0.1
		_step_up(dir.normalized(), 1.3 if wading else STEP_MAX)
	# Rock Climb: walk into a cliff for a moment to climb it.
	if can_climb and gen != null and dir.length() > 0.5 and is_on_wall() and Vector2(global_position.x - before.x, global_position.z - before.z).dot(dir.normalized()) < speed * delta * 0.3:
		climb_push += delta
		if climb_push > 0.3:
			climb_push = 0.0
			_try_climb(dir.normalized())
	else:
		climb_push = 0.0
	# Walked onto ice: start sliding the way you were going.
	if cave != null and not cave.ice.is_empty() and dir.length() > 0.1:
		var c := cave.cell_of(global_position.x, global_position.z)
		if cave.is_ice(c):
			slide = _axis(dir)
			_snap_cell(c, slide)
	# Lean on a boulder for a moment to push it a cell.
	if cave != null and not cave.boulders.is_empty() and dir.length() > 0.5:
		var ax := _axis(dir)
		var ahead := cave.cell_of(global_position.x + ax.x * 0.75, global_position.z + ax.y * 0.75)
		if cave.has_boulder(ahead):
			push_t += delta
			if push_t > 0.25:
				push_t = 0.0
				cave.push(ahead, ax)
		else:
			push_t = 0.0
	# Safety net: never below the ground (rejoin the surface right here).
	if gen != null:
		var ground := gen.height_at(global_position.x, global_position.z)
		if global_position.y < ground - 0.12:
			global_position.y = ground + 0.02
			velocity.y = 0.0
	_animate(dir, running, delta)

## Up, across, then down onto the step, all tested against the colliders
## first; false (and no move) if there's no room or no floor to land on.
func _step_up(d: Vector2, rise: float) -> bool:
	var t := global_transform
	var fwd := Vector3(d.x, 0, d.y) * (0.6 if rise > 0.5 else 0.35)
	if test_move(t, Vector3(0, rise, 0)): return false
	var up := t.translated(Vector3(0, rise, 0))
	if test_move(up, fwd): return false
	var over := up.translated(fwd)
	var col := KinematicCollision3D.new()
	if not test_move(over, Vector3(0, -rise - 0.15, 0), col): return false
	var land := over.origin + col.get_travel()
	if land.y - t.origin.y < 0.03: return false
	if col.get_normal().angle_to(Vector3.UP) > floor_max_angle and rise <= 0.5: return false
	if gen != null and gen.water_depth(land.x, land.z) > WADE_MAX: return false
	global_position = land
	velocity.y = 0.0
	return true

static func _axis(d: Vector2) -> Vector2i:
	if absf(d.x) > absf(d.y): return Vector2i(1 if d.x > 0 else -1, 0)
	return Vector2i(0, 1 if d.y > 0 else -1)

## Onto the cell's centre line across the slide (both ways when standing).
func _snap_cell(c: Vector2i, along: Vector2i) -> void:
	var centre := Vector2(c) + Vector2(cave.ORIGIN.x, cave.ORIGIN.z) + Vector2(0.5, 0.5)
	if along.x == 0: global_position.x = centre.x
	if along.y == 0: global_position.z = centre.y
	global_position.y = 0.02
	velocity = Vector3.ZERO

func _slide_step(delta: float) -> void:
	var c := cave.cell_of(global_position.x, global_position.z)
	var centre := Vector2(c) + Vector2(cave.ORIGIN.x, cave.ORIGIN.z) + Vector2(0.5, 0.5)
	var past := (Vector2(global_position.x, global_position.z) - centre).dot(Vector2(slide))
	# At this cell's centre: stop on rock floor, or before a rock or wall.
	if past >= 0.0 and (not cave.is_ice(c) or cave.cell_blocked(c + slide)):
		slide = Vector2i.ZERO
		_snap_cell(c, Vector2i.ZERO)
		return
	var stepv := SLIDE_SPEED * delta
	if past < 0.0 and past + stepv > 0.0 and (not cave.is_ice(c) or cave.cell_blocked(c + slide)):
		stepv = -past
	global_position.x += slide.x * stepv
	global_position.z += slide.y * stepv
	global_position.y = 0.02
	velocity = Vector3.ZERO
	face_dir = Vector2(slide)
	facing = 2 if slide.x < 0 else (3 if slide.x > 0 else (1 if slide.y < 0 else 0))
	_animate(Vector2.ZERO, false, delta)

func _animate(dir: Vector2, running: bool, delta: float) -> void:
	var moving := dir.length() > 0.1
	if moving:
		# facing stays a world direction (what's in front for actions); the
		# sprite shows that direction as seen from the camera.
		if absf(dir.x) > absf(dir.y): facing = 2 if dir.x < 0 else 3
		else: facing = 1 if dir.y < 0 else 0
		face_dir = dir
		anim_time += delta * (1.6 if running else 1.0)
	else:
		anim_time = 0.0
	var step := int(anim_time / 0.16) % 2 == 1
	var shown := MonActor.screen_facing(face_dir)
	var frame := shown + (4 if step else 0)
	mat.set_shader_parameter("frame", frame)
	mat.set_shader_parameter("flip", 1.0 if step and shown < 2 and int(anim_time / 0.32) % 2 == 1 else 0.0)

## Fly: ride a flying Pokémon over land and sea (old game: the mount is drawn
## under the rider, in front when facing down).
func take_off(species: String) -> void:
	_ensure_mount()
	mount_species = species
	mount_four = MonActor.use_sheet(mount_mat, mount.mesh, species)
	mount_tex_for = species
	mount.visible = true
	mount.position.y = -0.55
	sprite.position.y = RIDER_LIFT
	flying = true
	surfing = false

func _ensure_mount() -> void:
	if mount == null:
		var quad := QuadMesh.new()
		quad.size = Vector2(3.0, 3.0)
		quad.center_offset = Vector3(0, 1.3, 0)
		mount = MeshInstance3D.new()
		mount.mesh = quad
		mount_mat = ShaderMaterial.new()
		mount_mat.shader = load("res://shaders/mon.gdshader")
		mount.material_override = mount_mat
		mount.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		add_child(mount)

## Land on the ground below; false (still flying) over deep water without Surf,
## lava, or off the island.
func can_land() -> bool:
	if gen == null: return false
	var p := global_position
	var d := gen.water_depth(p.x, p.z)
	if d >= 90.0: return false
	return d <= WADE_MAX or can_surf

func land() -> bool:
	if not can_land(): return false
	var p := global_position
	var deep := gen.water_depth(p.x, p.z) > WADE_MAX
	flying = false
	surfing = deep
	global_position.y = gen.height_at(p.x, p.z) + (0.0 if deep else 0.1)
	velocity = Vector3.ZERO
	if mount != null: mount.visible = false
	sprite.position.y = 0.0
	mount_species = ""
	return true

## Surf: ride your Water Pokémon, half in the water (as in the old game).
func _surf_visuals(dir: Vector2) -> void:
	var on := surfing and surf_species != ""
	if on:
		_ensure_mount()
		if mount_tex_for != surf_species:
			mount_four = MonActor.use_sheet(mount_mat, mount.mesh, surf_species)
			mount_tex_for = surf_species
		mount.visible = true
		_animate_mount(dir, 0.0)
	elif mount != null and mount.visible and not flying:
		mount.visible = false
		sprite.position.y = 0.0
		mount_tex_for = ""
	_ripples()

func _animate_mount(dir: Vector2, delta: float) -> void:
	if mount == null or not mount.visible: return
	var shown := MonActor.screen_facing(face_dir)
	var flap := int(Time.get_ticks_msec() / (140 if dir.length() > 0.1 else 260)) % 4
	MonActor.show_frame(mount_mat, mount_four, shown, flap)
	# In front of the rider facing the camera, behind otherwise.
	mount_mat.set_shader_parameter("nudge", 0.75 if shown == 0 else 0.2)
	var bob := sin(Time.get_ticks_msec() * 0.004) * 0.08
	if flying:
		mount.position.y = -0.55 + bob
		sprite.position.y = RIDER_LIFT + bob
	else:
		# Surf: the mount floats with its middle at the surface.
		mount.position.y = -0.95 + bob * 0.5
		sprite.position.y = 0.45 + bob * 0.5

## Rock Climb: find the top of the cliff ahead (a flat, dry spot 1-24 m up
## within 6 m) and set the path: up the face, then onto the top.
func _try_climb(d: Vector2) -> void:
	var p := global_position
	# The Frozen Spire's ice won't take a hold.
	if gen.spire.x >= 0 and Vector2(p.x, p.z).distance_to(gen.spire) < gen.spire_reach: return
	var base := gen.height_at(p.x, p.z)
	var s := 0.5
	while s <= 6.0:
		var q := Vector2(p.x, p.z) + d * s
		var h := gen.height_at(q.x, q.y)
		var h2 := gen.height_at(q.x + d.x * 0.6, q.y + d.y * 0.6)
		if h - base > 1.0 and absf(h2 - h) < 0.3:
			# Not up a waterfall (that's Waterfall's job) or out of water.
			if h - base > 24.0 or gen.water_depth(q.x + d.x * 0.6, q.y + d.y * 0.6) > 0.05 or gen.water_depth(p.x, p.z) > 0.05: return
			var top := Vector2(q.x + d.x * 0.6, q.y + d.y * 0.6)
			var ty := gen.height_at(top.x, top.y) + 0.05
			climb_speed = CLIMB_SPEED
			climb_path = [Vector3(q.x - d.x * 0.25, ty + 0.3, q.y - d.y * 0.25), Vector3(top.x, ty, top.y)]
			face_dir = d
			return
		s += 0.25

## Water surface here (ground where dry).
func _surface(x: float, z: float) -> float:
	return gen.surface_at(x, z)

## Ground you could stand on (dry or wading depth) within SWIM_REACH.
func _swim_ok(x: float, z: float) -> bool:
	if x < 2.0 or z < 2.0 or x > IslandGen.SIZE - 3 or z > IslandGen.SIZE - 3: return false
	for r: float in [2.0, 4.0, SWIM_REACH]:
		for a in 16:
			var q := Vector2(x, z) + Vector2.from_angle(a * TAU / 16.0) * r
			if gen.water_depth(q.x, q.y) <= WADE_MAX: return true
	return false

## Waterfall: ride up (or down) the nearest fall you're heading into.
func _try_waterfall(d: Vector2) -> bool:
	var p := Vector2(global_position.x, global_position.z)
	for f in gen.falls:
		var top: Vector3 = f[0]
		var foot: Vector3 = f[1]
		var flow: Vector2 = f[2]
		var reach: float = f[3] + 2.5
		var up := d.dot(-flow) > 0.5 and Vector2(foot.x, foot.z).distance_to(p) < reach + 1.5
		var down := d.dot(flow) > 0.5 and Vector2(top.x, top.z).distance_to(p) < reach
		if not (up or down): continue
		var a := foot if up else top
		var b := top if up else foot
		var past := Vector2(b.x, b.z) + (-flow if up else flow) * 1.5
		var py := gen.height_at(past.x, past.y) + maxf(gen.water_depth(past.x, past.y) - 0.35, 0.1)
		climb_speed = 6.0
		climb_path = [Vector3(a.x, a.y - 0.35, a.z), Vector3(b.x, b.y - 0.35, b.z), Vector3(past.x, py, past.y)]
		face_dir = d
		return true
	return false

func _ripples() -> void:
	var on := (surfing or swimming) and gen != null
	if on and ripple == null:
		var q := QuadMesh.new()
		q.size = Vector2(2.4, 2.4)
		q.orientation = PlaneMesh.FACE_Y
		ripple = MeshInstance3D.new()
		ripple.mesh = q
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/ripple.gdshader")
		ripple.material_override = m
		ripple.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(ripple)
	if ripple == null: return
	ripple.visible = on
	if on:
		# At the surface (you sit 0.35 m in on Surf, 0.75 m swimming).
		ripple.position.y = (0.35 if surfing else 0.75) + 0.02
		(ripple.material_override as ShaderMaterial).set_shader_parameter("moving", 1.0 if velocity_hint > 0.1 else 0.0)
