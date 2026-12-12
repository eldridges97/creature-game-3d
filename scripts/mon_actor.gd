class_name MonActor
extends Node3D
## A Pokémon walking in the 3D world: a wild one wandering, or your lead
## following you.

var record: Dictionary
var mat: ShaderMaterial
var target := Vector3.ZERO
var wait := 0.0
var anim := 0.0
var facing := 0      # 0 down 1 up 2 left 3 right
var speed := 1.6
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
	quad.size = Vector2(3.0, 3.0)
	quad.center_offset = Vector3(0, 1.3, 0)
	var mi := MeshInstance3D.new()
	mi.mesh = quad
	mat = ShaderMaterial.new()
	mat.shader = load("res://shaders/mon.gdshader")
	mat.set_shader_parameter("tex", PokemonData.texture(r.species))
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	target = position

## Steps toward target; returns true while walking.
func step_to(goal: Vector3, delta: float, ground: Callable) -> bool:
	var d := Vector2(goal.x - position.x, goal.z - position.z)
	var moving := d.length() > 0.15
	if moving:
		var v := d.normalized() * minf(speed * delta, d.length())
		position.x += v.x
		position.z += v.y
		face_dir = d
		anim += delta
	facing = screen_facing(face_dir)
	position.y = ground.call(position.x, position.z)
	var f: int = [4, 2, 0, 0][facing] + (int(anim / 0.2) % 2 if moving else 0)
	mat.set_shader_parameter("frame", f)
	mat.set_shader_parameter("flip", 1.0 if facing == 3 else 0.0)
	return moving
