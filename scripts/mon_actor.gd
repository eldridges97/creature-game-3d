class_name MonActor
extends Node3D
## A Pokémon walking in the 3D world: a wild one wandering, or your lead
## following you.

var record: Dictionary
var mat: ShaderMaterial
var target := Vector3.ZERO
var wait := 0.0
var anim := 0.0      # metres walked in this stride cycle
const STRIDE := 0.32 # metres per walk frame
var facing := 0      # 0 down 1 up 2 left 3 right
var speed := 1.6
var walk4 := false             # 4 x 4 follower walk sheet
var swims := false             # a water Pokémon, half under the surface
var face_dir := Vector2(0, 1)   # last way walked, in the world
static var cam_yaw := 0.0       # main keeps this in step with the camera

## Which sprite (0 down 1 up 2 left 3 right) shows a world direction from
## where the camera is now.
static func screen_facing(w: Vector2) -> int:
	var c := cos(cam_yaw)
	var s := sin(cam_yaw)
	var sx := w.x * c - w.y * s
	var sy := w.x * s + w.y * c
	if absf(sx) > absf(sy): return 2 if sx < 0 else 3
	return 1 if sy < 0 else 0

func setup(r: Dictionary) -> void:
	record = r
	var quad := QuadMesh.new()
	var mi := MeshInstance3D.new()
	mi.mesh = quad
	mat = ShaderMaterial.new()
	mat.shader = load("res://shaders/mon.gdshader")
	walk4 = use_sheet(mat, quad, r.species)
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	target = position

## Steps toward target; returns true while walking.
## Walk cycle as in the old games: stand, step, stand, step mirrored (the
## other leg) facing toward or away from you; stand, step from the side.
## It runs on distance walked, so feet keep pace with the ground.
var solid := true              # kept out of trees, rocks, walls and up cliffs
static var probe_exclude: Array[RID] = []   # the player (set by main)
static var _probe: SphereShape3D

## Something in the way here: a collider at knee height, or ground rising
## steeper than a cliff's foot from where it stands.
func _blocked(at: Vector3, ground: Callable) -> bool:
	if not is_inside_tree(): return false
	var gy: float = ground.call(at.x, at.z)
	var dist := Vector2(at.x - position.x, at.z - position.z).length()
	if dist > 0.0001 and (gy - position.y) / dist > 1.2: return true
	if _probe == null:
		_probe = SphereShape3D.new()
		_probe.radius = 0.22
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = _probe
	q.transform = Transform3D(Basis(), Vector3(at.x, gy + 0.55, at.z))
	q.exclude = probe_exclude
	return not get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()

func step_to(goal: Vector3, delta: float, ground: Callable) -> bool:
	var d := Vector2(goal.x - position.x, goal.z - position.z)
	var moving := d.length() > 0.15
	var v := Vector2.ZERO
	if moving:
		v = d.normalized() * minf(speed * delta, d.length())
		# Blocked: slide along whichever axis is free, else stop (unless it
		# already stands inside something: then let it walk out).
		if solid and not swims and _blocked(position + Vector3(v.x, 0, v.y), ground) and not _blocked(position, ground):
			if absf(v.x) > 0.001 and not _blocked(position + Vector3(v.x, 0, 0), ground): v = Vector2(v.x, 0)
			elif absf(v.y) > 0.001 and not _blocked(position + Vector3(0, 0, v.y), ground): v = Vector2(0, v.y)
			else: v = Vector2.ZERO
			moving = v != Vector2.ZERO
	if moving:
		position.x += v.x
		position.z += v.y
		face_dir = v
		anim += v.length()
	else:
		anim = 0.0
	facing = screen_facing(face_dir)
	position.y = ground.call(position.x, position.z)
	var phase := int(anim / STRIDE) % 4 if moving else 0
	show_frame(mat, walk4, facing, phase)
	return moving

## Load a species' walk sheet into a material and size its quad: the 4 x 4
## follower sheet when there is one (true), else the old 6-frame strip.
## 64 px frames are 3 m, so every Pokémon keeps its size (bigger sheets,
## bigger quad; feet sit at the same place in each frame).
static func use_sheet(m: ShaderMaterial, quad: QuadMesh, species: String) -> bool:
	var tex := PokemonData.texture(species, "walk")
	var four := tex != null
	if not four: tex = PokemonData.texture(species)
	m.set_shader_parameter("tex", tex)
	m.set_shader_parameter("grid", Vector2(4, 4) if four else Vector2(6, 1))
	var k := (tex.get_height() / 4.0) / 64.0 if four and tex != null else 1.0
	quad.size = Vector2(3.0, 3.0) * k
	quad.center_offset = Vector3(0, 1.3 * k, 0)
	return four

## Show a facing (0 down 1 up 2 left 3 right, on screen) at walk phase 0-3:
## stand, step, stand, other step.
static func show_frame(m: ShaderMaterial, four: bool, face: int, phase: int) -> void:
	if four:
		m.set_shader_parameter("row", [0, 3, 1, 2][face])
		m.set_shader_parameter("frame", phase)
		m.set_shader_parameter("flip", 0.0)
		return
	var flip := face == 3
	if face < 2 and phase == 3: flip = true
	m.set_shader_parameter("frame", [4, 2, 0, 0][face] + (phase % 2))
	m.set_shader_parameter("flip", 1.0 if flip else 0.0)
