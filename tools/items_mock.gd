extends SceneTree
## Mock-up: the 3D things you build in the open, 3 takes each, lit like
## the game. OUT=path.png
const ITEMS := ["campfire", "torch", "chest", "fence", "grave", "statue", "kiln", "sapling"]

func _init() -> void:
	await process_frame
	var w := Node3D.new(); get_root().add_child(w)
	var env := WorldEnvironment.new(); env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR; env.environment.background_color = Color(0.55, 0.72, 0.85)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.environment.ambient_light_color = Color(1, 1, 1); env.environment.ambient_light_energy = 0.9
	w.add_child(env)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-55, -35, 0); sun.shadow_enabled = true; w.add_child(sun)
	var g := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(80, 80); g.mesh = pm
	var gm := StandardMaterial3D.new(); gm.albedo_color = Color(0.33, 0.52, 0.25); g.material_override = gm; w.add_child(g)
	var k := BuildKit.new()
	k.fresh = true
	for i in ITEMS.size():
		for v in 3:
			k.rng.seed = i * 10 + v
			var it: String = ITEMS[i]
			var m := k.make(func(r):
				if it == "fence":
					var a := Node3D.new(); r.add_child(a); k.i_fence(a, v, [true, false, true, false])
					for sx in [-1, 1]:
						var b := Node3D.new(); b.position = Vector3(sx, 0, 0); r.add_child(b); k.i_fence(b, v, [true, false, true, false])
				else: k.call("i_" + it, r, v))
			var mi := MeshInstance3D.new(); mi.mesh = m
			mi.position = Vector3(((i % 2) * 3 + v - 2.5) * 2.0 + (i % 2) * 0.8 - 0.4, 0, (i / 2) * 2.3 - 3.4)
			w.add_child(mi)
	var cam := Camera3D.new(); cam.fov = 40; w.add_child(cam)
	cam.look_at_from_position(Vector3(0, 9.5, 9.0), Vector3(0, 0.2, 0.3))
	for f in 8: await process_frame
	get_root().get_texture().get_image().save_png(OS.get_environment("OUT"))
	quit()
