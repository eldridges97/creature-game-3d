class_name Flora
extends RefCounted
## Trees, plants and rocks from the painted build (assets/flora), placed by
## ground layer and climate, drawn as camera-facing sprites in one batch
## per kind. Encounter grass grows in patches as swaying tufts.

const PX := 1.5 / 16.0   # metres per art pixel
const G := IslandGen.G
## Ground layer -> [sprite, chance per m², blocks?]
const RULES := {
	G.MEADOW: [["tree_large1_oak1", 0.003, true], ["tree_oak1", 0.003, true], ["tree_birch1", 0.002, true],
		["maple_tree1", 0.002, true], ["tree3d_ginkgo", 0.0004, true], ["bush2_color", 0.005, true], ["petals_flower1", 0.012, false], ["flower", 0.02, false],
		["rock1_color", 0.0015, true], ["stump_mossy1", 0.0008, true]],
	G.TALL: [["tree_large1_oak1", 0.012, true], ["tree_large1_oak2", 0.012, true], ["tree_oak1", 0.012, true],
		["tree_large1_maple1", 0.008, true], ["tree_large1_birch1", 0.006, true], ["bush2_color", 0.008, true],
		["mushroom_cluster1", 0.002, false], ["mushroom_redcap1", 0.004, false], ["stump_mossy1", 0.002, true], ["plant3d_fern", 0.01, false]],
	G.TAIGA: [["taiga_tree1", 0.03, true], ["tree_spruce2", 0.01, true], ["tree_pine1", 0.01, true], ["tree3d_aspen", 0.004, true], ["plant3d_fern", 0.008, false], ["rock4", 0.003, true]],
	G.SNOW: [["tree_spruce1", 0.012, true], ["rock_ice2", 0.003, true]],
	G.ICE: [["rock_ice2", 0.004, true]],
	G.ALPINE: [["tree_spruce1", 0.008, true], ["tree3d_aspen", 0.002, true], ["flower", 0.03, false], ["rock4", 0.004, true]],
	G.FLOOR: [["rock4", 0.008, true], ["rock1_color", 0.004, true]],
	G.SAVANNA: [["tree_savanna1", 0.0025, true], ["tree3d_baobab", 0.0006, true], ["bush_savanna1", 0.008, true]],
	G.DESERT: [["tree3d_joshua", 0.0008, true], ["cactus2", 0.003, true], ["cactus3", 0.002, true], ["cactus1", 0.003, true], ["aloe_large1", 0.0015, true], ["rock1_color", 0.001, true]],
	G.BADLANDS: [["badlands_rock1", 0.006, true], ["cactus4", 0.002, true]],
	G.VOLCANO: [["rock_volcano1", 0.008, true], ["ash_rock1", 0.004, true]],
	G.ASH: [["ash_tree1", 0.008, true], ["ash_rock1", 0.004, true]],
	G.SWAMP_MUD: [["swamp_tree10", 0.02, true], ["swamp_willowtree1", 0.01, true], ["swamp_roottree1", 0.008, true],
		["swamp_deadtree1", 0.003, true], ["tree3d_cypress", 0.006, true], ["swamp_glowtree1", 0.0015, true], ["swamp_cattail1", 0.02, false], ["mushroom_redcap1", 0.004, false]],
	G.SWAMP_GRASS: [["swamp_tree10", 0.012, true], ["swamp_willowtree1", 0.008, true], ["swamp_cattail1", 0.03, false]],
	G.HAUNTED: [["haunted_tree1", 0.03, true], ["haunted_tree4", 0.01, true], ["grass_mushroom1", 0.01, false], ["mushroom_giant1", 0.0008, true]],
	G.SAND: [["palm_tree2", 0.004, true], ["palm_tree3", 0.003, true]],
	G.SALT: [["salt_rock1", 0.004, true]],
	G.DIRT: [["rock1_color", 0.003, true]],
}
## Warm, wet forest becomes jungle.
const JUNGLE := [["palm_tree4", 0.01, true], ["palm_tree5", 0.008, true], ["jungle_vinetree1", 0.02, true], ["tree3d_banyan", 0.002, true],
	["bamboo1", 0.01, true], ["mushroom_redcap1", 0.003, false]]
## Flower colours (the old game's flower tiles); each patch leans to one.
const FLOWERS := ["flower_yellow1", "flower_blue1", "flower_pink1", "flower_orange1", "alpine_flower1"]
## Everything placed, for gathering: [name, position, multimesh, index].
static var objects: Array = []
## Collision shape per solid position.
static var shapes := {}
const SEASONAL := ["tree_large1_oak1", "tree_large1_oak2", "tree_oak1", "tree_large1_birch1", "tree_birch1",
	"tree_large1_maple1", "maple_tree1", "bush2_color", "tall_tuft", "stump_mossy1", "swamp_tree10", "swamp_willowtree1"]
const MUSHROOM_GROVE := [["mushroom_giant1", 0.02, true], ["mushroom_cluster1", 0.04, false], ["mushroom_redcap1", 0.05, false],
	["grass_mushroom1", 0.05, false], ["stump_mossy1", 0.006, true]]
const FAIRY_FOREST := [["mushroom_giant1", 0.012, true], ["bush2_color", 0.01, true], ["flower", 0.05, false],
	["petals_flower1", 0.04, false], ["mushroom_cluster1", 0.015, false], ["mushroom_redcap1", 0.015, false], ["grass_mushroom1", 0.02, false]]
const BAMBOO_GROVE := [["bamboo1", 0.14, true]]
const MAPLE_GROVE := [["tree_large1_maple1", 0.025, true], ["maple_tree1", 0.02, true]]
const FLOWER_MEADOW := [["flower", 0.16, false], ["petals_flower1", 0.03, false]]
const BERRY_TREES := ["berrytree_cheri1", "berrytree_pecha1", "berrytree_persim1", "berrytree_rawst1",
	"berrytree_aspear1", "berrytree_chesto1", "berrytree_lum1"]
const TALL_GRASS := {G.MEADOW: 0.25, G.TALL: 0.35, G.SAVANNA: 0.3, G.ALPINE: 0.15, G.TAIGA: 0.15, G.SWAMP_GRASS: 0.3}

static func place(gen: IslandGen, parent: Node3D, seed_value: int) -> int:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var s := IslandGen.SIZE
	var spots := {}
	var solid: Array = []   # [position, sprite name]
	var grass_noise := FastNoiseLite.new()
	grass_noise.seed = seed_value + 77
	grass_noise.frequency = 1.0 / 11.0
	var blossom := FastNoiseLite.new()
	blossom.seed = seed_value + 91
	blossom.frequency = 1.0 / 30.0
	var h := gen.heights
	var reef := FastNoiseLite.new()
	reef.seed = seed_value + 55
	reef.frequency = 1.0 / 14.0
	var flats := {}
	var trees := {}   # cells holding a 3D tree: keep trunks 2 m apart
	for j in range(2, s - 2):
		for i in range(2, s - 2):
			var k := j * s + i
			var wk: int = gen.water_kind[k]
			if wk == 1:
				var depth := -h[k]
				var zn: int = gen.zone[k]
				# Kelp forests: tall seaweed on every other metre (Surf
				# still gets through).
				if zn == IslandGen.ZONE.KELP:
					if (i + j) % 2 == 0 and rng.randf() < 0.35:
						# Kelp grows up to the surface: tops break the water.
						_add(spots, "seaweed%d" % [3, 4][rng.randi() % 2], Vector3(i + rng.randf_range(-0.3, 0.3), maxf(h[k], -0.9), j + rng.randf_range(-0.3, 0.3)))
					continue
				# Mangroves stand in the shallows.
				if zn == IslandGen.ZONE.MANGROVE:
					if depth < 1.0 and rng.randf() < 0.06:
						_add(spots, "mangrove_tree1", Vector3(i + 0.5, h[k], j + 0.5))
					continue
				# Reefs: coral in warm shallows, kelp and weed in cold.
				if depth > 0.4 and depth < 3.5 and reef.get_noise_2d(i, j) > 0.15 and rng.randf() < 0.12:
					var warm := gen.temp[k] > 0.45
					var plant := "coral%d" % rng.randi_range(1, 15) if warm and rng.randf() < 0.8 else "seaweed%d" % ([1, 2, 5, 6] if warm else [1, 2, 3, 4])[rng.randi() % 4]
					_add(spots, plant, Vector3(i + rng.randf_range(-0.4, 0.4), h[k], j + rng.randf_range(-0.4, 0.4)))
				continue
			if wk == 2:
				# Lily pads float on lakes, now and then a lotus.
				if gen.water[k] - h[k] > 0.4 and rng.randf() < 0.05:
					_add(flats, "lotus_flower1" if rng.randf() < 0.1 else "lily_flower1", Vector3(i + rng.randf_range(-0.3, 0.3), gen.water[k] + 0.03, j + rng.randf_range(-0.3, 0.3)))
				continue
			if wk != 0: continue
			if gen.near_cave(i, j): continue
			# Not on cliff faces.
			if absf(h[k + 1] - h[k - 1]) > 0.5 or absf(h[k + s] - h[k - s]) > 0.5: continue
			var g: int = gen.ground_id[k]
			var p := Vector3(i + rng.randf_range(-0.35, 0.35), h[k], j + rng.randf_range(-0.35, 0.35))
			# Stand on the ground as drawn, and not on scree, spires or rims.
			var gy := gen.height_at(p.x, p.z)
			if absf(gen.height_at(p.x + 0.6, p.z) - gen.height_at(p.x - 0.6, p.z)) > 0.45 or absf(gen.height_at(p.x, p.z + 0.6) - gen.height_at(p.x, p.z - 0.6)) > 0.45: continue
			p.y = gy
			# Never standing in a river or lake as drawn.
			if gen.wet_at(p.x, p.z): continue
			# Reeds along lake and river banks.
			if _by_inland_water(gen, i, j) and rng.randf() < 0.25:
				_add(spots, "reed_flower1", p)
				continue
			var rules: Array = RULES.get(g, [])
			if g == G.TALL and gen.temp[k] > 0.66: rules = JUNGLE
			if g == G.MEADOW and blossom.get_noise_2d(i, j) > 0.5 and gen.temp[k] > 0.4:
				rules = [["blossom_tree1", 0.02, true], ["petals_flower1", 0.03, false]]
			if g == G.SAND and gen.moist[k] > 0.7 and gen.temp[k] > 0.55:
				rules = [["mangrove_tree1", 0.02, true]]
			if gen.zone[k] == IslandGen.ZONE.MANGROVE: rules = [["mangrove_tree1", 0.05, true], ["swamp_cattail1", 0.02, false]]
			if gen.zone[k] in [IslandGen.ZONE.VOLCANO_ISLET, IslandGen.ZONE.ROCK_ISLET, IslandGen.ZONE.ICEBERG, IslandGen.ZONE.SPIRE]:
				rules = RULES.get(g, []).filter(func(rr): return not String(rr[0]).contains("tree"))
			match gen.pocket[k]:
				IslandGen.POCKET.FAIRY: rules = FAIRY_FOREST
				IslandGen.POCKET.MUSHROOM: rules = MUSHROOM_GROVE
				IslandGen.POCKET.BAMBOO: rules = BAMBOO_GROVE
				IslandGen.POCKET.MAPLE: rules = MAPLE_GROVE
				IslandGen.POCKET.MEADOW: rules = FLOWER_MEADOW
				IslandGen.POCKET.ORCHARD:
					# Rows of berry trees, room to walk between.
					rules = []
					if i % 4 == 0 and j % 4 == 0:
						var bt: String = BERRY_TREES[absi(i * 7 + j * 13) % BERRY_TREES.size()]
						var bp := Vector3(i + 0.5, gen.height_at(i + 0.5, j + 0.5), j + 0.5)
						_add(spots, bt, bp)
						solid.append([bp, bt])
						continue
			var roll := rng.randf()
			var placed := false
			for r in rules:
				roll -= float(r[1])
				if roll < 0.0:
					if r[0] == "flower":
						var c := int((blossom.get_noise_2d(i * 3.1 + 500.0, j * 3.1) + 1.0) * 2.5) % FLOWERS.size()
						if rng.randf() < 0.2: c = rng.randi() % FLOWERS.size()
						_add(spots, FLOWERS[c], p)
					else:
						if Trees3D.of(String(r[0])) != "":
							var crowded := false
							for dj in range(-2, 3):
								for di in range(-2, 3):
									if trees.has(Vector2i(i + di, j + dj)): crowded = true
							if crowded: break
							trees[Vector2i(i, j)] = true
						var nm := _wood_swap(String(r[0]), g, i, j, seed_value)
						if nm.begins_with("fallen_log_"):
							_add(spots, nm, p)   # boxed along its length when drawn
							placed = true
							break
						_add(spots, nm, p)
						if nm.begins_with("stump_") and nm != "stump_mossy1":
							solid.append([p, "boulder_%d" % (48 if nm.begins_with("stump_roots") else 36)])
							placed = true
							break
					if r[2]: solid.append([p, String(r[0])])
					placed = true
					break
			if not placed and TALL_GRASS.has(g) and grass_noise.get_noise_2d(i, j) > TALL_GRASS[g]:
				for t in 2:
					var tp := Vector3(i + rng.randf_range(-0.5, 0.5), 0.0, j + rng.randf_range(-0.5, 0.5))
					tp.y = gen.height_at(tp.x, tp.z)
					_add(spots, "tall_tuft", tp)
	# Rubble beside cave mouths (as in the 3D games): a few rocks either
	# side of about two in three, never in the way in.
	for n in gen.caves.size():
		var cr := RandomNumberGenerator.new()
		cr.seed = seed_value * 13 + n * 7919
		if cr.randf() < 0.33 or gen.cave_sys[n] == 1000: continue
		var c := Vector2(gen.caves[n]) + Vector2(0.5, 0.5)
		var d := Vector2(gen.cave_dirs[n])
		var side := Vector2(-d.y, d.x)
		var base := gen.heights[gen.caves[n].y * s + gen.caves[n].x]
		var g0 := gen.ground_id[gen.caves[n].y * s + gen.caves[n].x]
		var rock := "rock1_color"
		if g0 == G.VOLCANO: rock = "rock_volcano1"
		elif g0 == G.SNOW or g0 == G.ICE: rock = "rock_ice2"
		elif g0 == G.ALPINE or g0 == G.FLOOR or g0 == G.TAIGA: rock = "rock4"
		for r in cr.randi_range(2, 4):
			var sg := -1.0 if r % 2 == 0 else 1.0
			var along := cr.randf_range(0.4, 1.8) if not gen.cave_ground[n] else -cr.randf_range(0.3, IslandGen.RAMP_LEN)
			var q := c + side * sg * cr.randf_range(1.9, 2.7) + d * along
			var y := gen.height_at(q.x, q.y)
			var want := base if not gen.cave_ground[n] else base
			if absf(y - want) > 0.6 or gen.water_depth(q.x, q.y) > 0.0: continue
			var rp := Vector3(q.x, y, q.y)
			_add(spots, rock, rp)
			solid.append([rp, rock])
	var big: Array = []   # [position, radius, height] for large boulders (not gathered)
	_boulders(gen, seed_value, spots, solid, big)
	_river_stones(gen, seed_value, spots)
	_tree_clusters(gen, seed_value, spots, solid)
	_plant_clusters(gen, seed_value, spots, solid)
	# The 3D trees are big: keep them a crown's width off the landmarks.
	var by_site := func(p: Vector3) -> bool:
		for st in gen.site_rect:
			var rr := Rect2(gen.site_rect[st]).grow(4.0)
			if rr.has_point(Vector2(p.x, p.z)): return true
		return false
	if not gen.sites.is_empty():
		for name: String in spots.keys():
			if Trees3D.of(name) != "": spots[name] = spots[name].filter(func(p: Vector3): return not by_site.call(p))
		solid = solid.filter(func(sp: Array): return Trees3D.of(String(sp[1])) == "" or not by_site.call(sp[0]))
	var count := 0
	objects.clear()
	shapes.clear()
	for name in spots:
		if Trees3D.of(name) != "" or Plants3D.has(name) or Props3D.ROCKS.has(name) or name.begins_with("boulder:") or name.begins_with("fallen_log_") or name.begins_with("stump_") or Props3D.plant(name, 0) != null:
			count += _batch3d(parent, name, spots[name], rng, gen)
			continue
		var mm := _batch(parent, name, spots[name], rng)
		for n in spots[name].size(): objects.append([name, spots[name][n], mm, n])
		count += spots[name].size()
	for name in flats:
		if Props3D.plant(name, 0) != null:
			_batch3d(parent, name, flats[name], rng, gen, false)
			count += flats[name].size()
			continue
		_batch(parent, name, flats[name], rng, true)
		count += flats[name].size()
	# Trunks and rocks block the player.
	var body := StaticBody3D.new()
	for sp in solid:
		var p: Vector3 = sp[0]
		var cs := _solid_shape(String(sp[1]))
		cs.position += p
		body.add_child(cs)
		shapes[p] = cs
	for b in big:
		var cs := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = b[1]
		cyl.height = b[2]
		cs.shape = cyl
		cs.position = b[0] + Vector3(0, b[2] * 0.5, 0)
		body.add_child(cs)
	parent.add_child(body)
	return count

## Rocks and boulders in 3D: three shapes per kind, picked by place;
## each still an object (gathered like the sprites). Boulder spot names are
## "boulder:<biome>:<shape>:<scale>".
static func _batch3d(parent: Node3D, name: String, list: Array, rng: RandomNumberGenerator, gen: IslandGen, gather := true) -> int:
	# Grouped by shape (from place) and, for rocks, the stone of the ground
	# they sit on.
	var groups := {}
	for p: Vector3 in list:
		var v := absi(int(p.x * 3.0) * 7 + int(p.z * 3.0) * 13) % 3
		var b := ""
		if not name.begins_with("boulder:") and Props3D.ROCKS.has(name):
			var gi := clampi(int(p.z), 0, IslandGen.SIZE - 1) * IslandGen.SIZE + clampi(int(p.x), 0, IslandGen.SIZE - 1)
			b = Props3D.biome_of(gen.ground_id[gi])
		# 20 m chunks: a batch is drawn whole if any of it shows, and the
		# camera sees ~40 m.
		var key := "%d:%s:%d,%d" % [v, b, int(p.x / 20.0), int(p.z / 20.0)]
		if not groups.has(key): groups[key] = []
		groups[key].append(p)
	for key: String in groups:
		var v := int(key.get_slice(":", 0))
		var b := key.get_slice(":", 1)
		var mesh: Mesh
		var m: Material = null
		var sc := 1.0
		if Trees3D.of(name) != "":
			mesh = Trees3D.mesh_for(name, v)
			sc = Trees3D.size_of(name)
		elif Plants3D.has(name):
			mesh = Plants3D.mesh(name, v)
			sc = Plants3D.size(name)
		elif Props3D.plant(name, v) != null:
			mesh = Props3D.plant(name, v)
		elif name.begins_with("fallen_log_"):
			mesh = Props3D.log_mesh(name.trim_prefix("fallen_log_"))
		elif name.begins_with("stump_"):
			mesh = Props3D.stump_mesh("mossy" if name == "stump_mossy1" else name.trim_prefix("stump_"))
		elif name.begins_with("boulder:"):
			var parts := name.split(":")
			m = Props3D.biome_mat(parts[1])
			mesh = Props3D.pebble(v) if parts[2] == "p" else Props3D.boulder(int(parts[2]), parts[1] + str(v))
			sc = float(parts[3])
		else:
			mesh = Props3D.rock(name, v)
			m = Props3D.biome_mat(b) if b != "" else Props3D.rock_mat(name)
		if Trees3D.of(name) != "" or Plants3D.has(name): m = null
		var xfs: Array = []
		for p in groups[key]: xfs.append(Props3D.xf(p, sc * rng.randf_range(0.9, 1.1), rng))
		var shade := sc > 0.8 and Props3D.plant(name, 0) == null and (not Plants3D.has(name) or name in Plants3D.BLOCKS)
		var mm := Props3D.batch(parent, mesh, m, xfs, shade)
		if gather:
			for n in groups[key].size(): objects.append([name, groups[key][n], mm, n])
		if name.begins_with("fallen_log_"):
			# A box the length of the log, turned with it.
			var body := StaticBody3D.new()
			var lr := Props3D.log_size(name.trim_prefix("fallen_log_"))
			for n in groups[key].size():
				var x: Transform3D = xfs[n]
				var cs := CollisionShape3D.new()
				var bx := BoxShape3D.new()
				bx.size = Vector3(lr.x, lr.y * 1.8, lr.y * 1.8)
				cs.shape = bx
				cs.transform = Transform3D(x.basis.orthonormalized(), x.origin + Vector3(0, lr.y * 0.9, 0))
				body.add_child(cs)
				shapes[groups[key][n]] = cs
			parent.add_child(body)
	return list.size()

## Boulders by biome: alone (small, medium or large; round, split or a
## tor) or in clusters with pebbles of the same stone. Own random stream,
## so the rest of the island's layout (and saved gathering) is unchanged.
## Stones in shallow rivers, tops poking out of the water (not solid: you
## wade and surf past them). Not on rapids or falls.
static func _river_stones(gen: IslandGen, seed_value: int, spots: Dictionary) -> void:
	if not gen.water2: return
	var s := IslandGen.SIZE
	var r := RandomNumberGenerator.new()
	r.seed = seed_value * 41 + 1777
	for j in range(2, s - 2):
		for i in range(2, s - 2):
			if gen.water_kind[j * s + i] != 3: continue
			if r.randf() > 0.07: continue
			var x := i + r.randf_range(0.1, 0.9)
			var z := j + r.randf_range(0.1, 0.9)
			var d := gen.water_depth(x, z)
			if d < 0.05 or d > 0.7: continue
			var sf := gen.surface_at(x, z)
			if absf(gen.surface_at(x + 1.0, z) - sf) > 0.25 or absf(gen.surface_at(x, z + 1.0) - sf) > 0.25: continue
			# B0 is ~0.48 m tall at scale 1: size it so 0.1-0.35 m shows.
			var sc := snappedf(clampf((d + r.randf_range(0.1, 0.35)) / 0.48, 0.8, 2.4), 0.2)
			var name := "boulder:River:%s:%.1f" % ["p" if r.randf() < 0.35 else "0", sc]
			if not spots.has(name): spots[name] = []
			spots[name].append(Vector3(x, gen.height_at(x, z) - 0.04, z))
			# Now and then a smaller one beside it.
			if r.randf() < 0.3:
				var n2 := "boulder:River:p:%.1f" % maxf(0.8, sc - 0.6)
				if not spots.has(n2): spots[n2] = []
				spots[n2].append(Vector3(x + r.randf_range(-0.7, 0.7), gen.height_at(x, z) - 0.04, z + r.randf_range(-0.7, 0.7)))

static func _boulders(gen: IslandGen, seed_value: int, spots: Dictionary, solid: Array, big: Array) -> void:
	var s := IslandGen.SIZE
	var br := RandomNumberGenerator.new()
	br.seed = seed_value * 31 + 4441
	var taken := {}
	for sp in solid: taken[Vector2i(int(sp[0].x), int(sp[0].z))] = true
	var free := func(x: float, z: float, r: float) -> bool:
		for dz in range(-ceili(r), ceili(r) + 1):
			for dx in range(-ceili(r), ceili(r) + 1):
				if taken.has(Vector2i(int(x) + dx, int(z) + dz)): return false
		return true
	var ok := func(x: float, z: float, r: float) -> bool:
		if x < 3 or z < 3 or x > s - 3 or z > s - 3: return false
		if gen.water_depth(x, z) > 0.0 or gen.wet_at(x, z) or gen.near_cave(int(x), int(z)): return false
		var y := gen.height_at(x, z)
		for d in [Vector2(r, 0), Vector2(-r, 0), Vector2(0, r), Vector2(0, -r)]:
			if absf(gen.height_at(x + d.x, z + d.y) - y) > 0.35 + r * 0.25: return false
		return true
	var put := func(name: String, x: float, z: float, scale: float, solid_r: float) -> void:
		var p := Vector3(x, gen.height_at(x, z) - scale * 0.06, z)
		if not spots.has(name): spots[name] = []
		spots[name].append(p)
		if solid_r <= 0.0: return
		if scale >= 3.0:
			big.append([p, solid_r, scale * 0.75])
		else:
			var r := solid_r
			solid.append([p, "boulder_%d" % int(r * 100.0)])
		taken[Vector2i(int(x), int(z))] = true
	for j in range(3, s - 3, 2):
		for i in range(3, s - 3, 2):
			var k := j * s + i
			if gen.water_kind[k] != 0: continue
			var biome := Props3D.biome_of(gen.ground_id[k])
			if biome == "": continue
			if gen.zone[k] == IslandGen.ZONE.SPIRE: continue
			var roll := br.randf()
			var x := i + br.randf_range(0.2, 1.8)
			var z := j + br.randf_range(0.2, 1.8)
			if roll < 0.006:
				# A lone boulder.
				var sz: float = [1.4, 2.2, 3.2][br.randi() % 3]
				var shape := br.randi() % 3
				if not ok.call(x, z, sz * 0.5) or not free.call(x, z, sz * 0.5 + 0.5): continue
				put.call("boulder:%s:%d:%.1f" % [biome, shape, sz], x, z, sz, sz * 0.42)
			elif roll < 0.0075:
				_cluster(biome, x, z, br, ok, free, put)

## Boulder and rock combos: split and tor boulders with pebbles of the
## first kind around them, laid out by biome.
static func _cluster(biome: String, x: float, z: float, br: RandomNumberGenerator, ok: Callable, free: Callable, put: Callable) -> void:
	if not ok.call(x, z, 2.2) or not free.call(x, z, 3.5): return
	var peb := func(px: float, pz: float, sc: float):
		put.call("boulder:%s:p:%.2f" % [biome, sc], px, pz, sc, 0.0)
	var a := br.randf() * TAU
	var dir := Vector2(cos(a), sin(a))
	match biome:
		"Desert", "Badlands", "Alpine", "Savanna":
			# Scree: a big split boulder trailing smaller ones downhill.
			put.call("boulder:%s:1:3.2" % biome, x, z, 3.2, 1.3)
			for n in 7:
				var q := Vector2(x, z) + dir * (2.0 + n * 0.6) + Vector2(-dir.y, dir.x) * br.randf_range(-0.5, 0.5)
				if n < 2 and ok.call(q.x, q.y, 0.4): put.call("boulder:%s:0:1.4" % biome, q.x, q.y, 1.4, 0.55)
				elif ok.call(q.x, q.y, 0.2): peb.call(q.x, q.y, br.randf_range(0.35, 0.7) * (1.0 - n * 0.08))
		"Volcanic", "Haunted":
			# A tor with fallen slabs and rubble at its foot.
			put.call("boulder:%s:2:3.2" % biome, x, z, 3.2, 1.3)
			for n in 2:
				var q := Vector2(x, z) + Vector2.from_angle(a + n * 2.2) * 2.4
				if ok.call(q.x, q.y, 0.5): put.call("boulder:%s:1:1.4" % biome, q.x, q.y, 1.4, 0.55)
			for n in 6:
				var q := Vector2(x, z) + Vector2.from_angle(br.randf() * TAU) * br.randf_range(1.9, 3.2)
				if ok.call(q.x, q.y, 0.2): peb.call(q.x, q.y, br.randf_range(0.3, 0.6))
		"Beach", "Salt", "Snow":
			# A leaning pair with small stones between.
			put.call("boulder:%s:0:2.2" % biome, x, z, 2.2, 0.9)
			var q := Vector2(x, z) + dir * 2.3
			if ok.call(q.x, q.y, 0.6): put.call("boulder:%s:2:2.2" % biome, q.x, q.y, 2.2, 0.9)
			for n in 4:
				var m := Vector2(x, z) + dir * br.randf_range(0.5, 1.0) + Vector2(-dir.y, dir.x) * br.randf_range(-0.9, 0.9)
				if ok.call(m.x, m.y, 0.2): peb.call(m.x, m.y, br.randf_range(0.3, 0.5))
		"Swamp":
			# Half-sunk boulders, a few, low in the mud.
			for n in 3:
				var q := Vector2(x, z) + Vector2.from_angle(a + n * 2.1) * br.randf_range(1.0, 2.2)
				if ok.call(q.x, q.y, 0.5): put.call("boulder:%s:%d:2.2" % [biome, n % 2], q.x, q.y - 0.0, 2.2, 0.85)
		_:
			# A ring of pebbles round one big boulder (Meadow, Forest), or
			# a field of medium ones.
			if br.randf() < 0.5:
				put.call("boulder:%s:%d:3.2" % [biome, br.randi() % 3], x, z, 3.2, 1.3)
				for n in 8:
					var q := Vector2(x, z) + Vector2.from_angle(n * TAU / 8.0 + br.randf_range(-0.3, 0.3)) * br.randf_range(2.2, 2.8)
					if ok.call(q.x, q.y, 0.2): peb.call(q.x, q.y, br.randf_range(0.3, 0.55))
			else:
				for n in 4:
					var q := Vector2(x, z) + Vector2(br.randf_range(-3.0, 3.0), br.randf_range(-3.0, 3.0))
					if ok.call(q.x, q.y, 0.5) and free.call(q.x, q.y, 0.6): put.call("boulder:%s:%d:2.2" % [biome, br.randi() % 3], q.x, q.y, 2.2, 0.9)

## Groves: tree clusters by ground (Trees3D.CLUSTERS), own random stream so
## nothing else moves. Only on open, flat, dry ground clear of other solids.
const GROVES := {G.MEADOW: ["oak_grove", "birch_stand", "maple_ring", "mixed_edge"], G.TALL: ["oak_grove", "mixed_edge", "maple_ring"],
	G.TAIGA: ["spruce_clump", "aspen_grove", "redwood_grove"], G.SNOW: ["fir_line"], G.ALPINE: ["fir_line", "aspen_grove"],
	G.SAND: ["palm_trio"], G.SWAMP_MUD: ["cypress_knees", "dead_snag"], G.SWAMP_GRASS: ["cypress_knees"], G.ASH: ["dead_snag"]}

static func _tree_clusters(gen: IslandGen, seed_value: int, spots: Dictionary, solid: Array) -> void:
	var s := IslandGen.SIZE
	var cr := RandomNumberGenerator.new()
	cr.seed = seed_value * 17 + 9001
	var taken := {}
	for sp in solid: taken[Vector2i(int(sp[0].x), int(sp[0].z))] = true
	for j in range(8, s - 8, 6):
		for i in range(8, s - 8, 6):
			var k := j * s + i
			var g: int = gen.ground_id[k]
			if not GROVES.has(g) or gen.water_kind[k] != 0 or cr.randf() > 0.012: continue
			if gen.zone[k] in [IslandGen.ZONE.VOLCANO_ISLET, IslandGen.ZONE.ROCK_ISLET, IslandGen.ZONE.ICEBERG, IslandGen.ZONE.SPIRE]: continue
			if gen.pocket[k] != 0: continue
			var list: Array = GROVES[g]
			var cname: String = list[cr.randi() % list.size()]
			if g == G.TALL and gen.temp[k] > 0.66: cname = "bamboo_thicket"
			for t: Array in Trees3D.cluster(cname, cr.randi()):
				var q := Vector3(i + 0.5, 0, j + 0.5) + (t[2] as Vector3)
				var qi := Vector2i(int(q.x), int(q.z))
				if qi.x < 3 or qi.y < 3 or qi.x >= s - 3 or qi.y >= s - 3: continue
				var qk := qi.y * s + qi.x
				if gen.water_kind[qk] != 0 or gen.near_cave(qi.x, qi.y) or gen.wet_at(q.x, q.z): continue
				if absf(gen.height_at(q.x + 0.8, q.z) - gen.height_at(q.x - 0.8, q.z)) > 0.45 or absf(gen.height_at(q.x, q.z + 0.8) - gen.height_at(q.x, q.z - 0.8)) > 0.45: continue
				var near := false
				for dj in range(-1, 2):
					for di in range(-1, 2):
						if taken.has(qi + Vector2i(di, dj)): near = true
				if near: continue
				q.y = gen.height_at(q.x, q.z)
				var nm := "tree3d_" + String(t[0])
				_add(spots, nm, q)
				solid.append([q, nm])
				taken[qi] = true

## Small-plant patches by ground (Plants3D.CLUSTERS), own random stream.
const PATCHES := {G.MEADOW: ["wildflowers", "poppy_patch", "violet_patch", "grass_meadow", "hedge", "berry_bushes"],
	G.TALL: ["fern_bed", "shroom_patch", "fairy_ring", "berry_bushes"], G.TAIGA: ["fern_bed", "shroom_patch", "berry_bushes"],
	G.HAUNTED: ["glowcaps", "fairy_ring"], G.SWAMP_MUD: ["glowcaps", "fern_bed"], G.SWAMP_GRASS: ["fern_bed", "glowcaps"],
	G.DESERT: ["cactus_garden"], G.ALPINE: ["violet_patch", "wildflowers"], G.SAVANNA: ["grass_meadow"]}

static func _plant_clusters(gen: IslandGen, seed_value: int, spots: Dictionary, solid: Array) -> void:
	var s := IslandGen.SIZE
	var pr := RandomNumberGenerator.new()
	pr.seed = seed_value * 23 + 3301
	var taken := {}
	for sp in solid: taken[Vector2i(int(sp[0].x), int(sp[0].z))] = true
	for j in range(6, s - 6, 5):
		for i in range(6, s - 6, 5):
			var k := j * s + i
			var g: int = gen.ground_id[k]
			if not PATCHES.has(g) or gen.water_kind[k] != 0 or pr.randf() > 0.02: continue
			if gen.pocket[k] != 0: continue
			var list: Array = PATCHES[g]
			var cname: String = list[pr.randi() % list.size()]
			for t: Array in Plants3D.cluster(cname, pr.randi()):
				var q := Vector3(i + 0.5, 0, j + 0.5) + (t[1] as Vector3)
				var qi := Vector2i(int(q.x), int(q.z))
				if qi.x < 3 or qi.y < 3 or qi.x >= s - 3 or qi.y >= s - 3: continue
				var qk := qi.y * s + qi.x
				if gen.water_kind[qk] != 0 or gen.near_cave(qi.x, qi.y) or gen.wet_at(q.x, q.z) or taken.has(qi): continue
				if absf(gen.height_at(q.x + 0.6, q.z) - gen.height_at(q.x - 0.6, q.z)) > 0.45 or absf(gen.height_at(q.x, q.z + 0.6) - gen.height_at(q.x, q.z - 0.6)) > 0.45: continue
				q.y = gen.height_at(q.x, q.z)
				var nm: String = t[0]
				_add(spots, nm, q)
				if nm in Plants3D.BLOCKS:
					solid.append([q, nm])
					taken[qi] = true

## As in the old game: some forest trees lie fallen (4.5%), stand as big
## rooted stumps (1.5%) or were cut to stumps (5%), by the tree's kind.
## Hashed from the spot, so nothing else on the island moves.
static func _wood_swap(name: String, g: int, i: int, j: int, seed_value: int) -> String:
	if not (name.contains("oak") or name.contains("birch") or name.contains("maple") or name.contains("spruce") or name.contains("pine") or name.contains("taiga")):
		return name
	var wr := float(absi(hash(Vector3i(i, j, seed_value))) % 10000) / 10000.0
	var pick := absi(hash(Vector3i(j, i, seed_value + 7))) % 4
	var kind := "birch" if name.contains("birch") else ("spruce" if name.contains("spruce") or name.contains("pine") or name.contains("taiga") else "oak")
	if wr < 0.045:
		if kind == "birch": return "fallen_log_birch"
		if kind == "spruce": return "fallen_log_taiga"
		return "fallen_log_" + ["oak", "mossy_hollow", "long", "broken"][pick]
	if wr < 0.06: return "stump_roots_taiga" if g == G.TAIGA or kind == "spruce" else "stump_roots"
	if wr < 0.11:
		if kind == "spruce": return "stump_spruce" if pick < 3 else "stump_snapped"
		if kind == "birch": return "stump_birch"
		return "stump_" + ["oak", "mossy", "snapped", "oak"][pick]
	return name

static var _solid_cache := {}

## A collider sized to the sprite: trees block at the trunk only, rocks and
## bushes about as wide as they're drawn, as tall as they stand.
static func _solid_shape(name: String) -> CollisionShape3D:
	if not _solid_cache.has(name) and Trees3D.of(name) != "":
		var tc := CylinderShape3D.new()
		tc.radius = Trees3D.TRUNK[Trees3D.of(name)] * Trees3D.size_of(name) * 0.9
		tc.height = 3.0
		_solid_cache[name] = tc
	if not _solid_cache.has(name) and name.begins_with("boulder_"):
		var cyl := CylinderShape3D.new()
		cyl.radius = float(name.trim_prefix("boulder_")) / 100.0
		cyl.height = cyl.radius * 2.2
		_solid_cache[name] = cyl
	if not _solid_cache.has(name):
		var path := "res://assets/cave/%s.png" % name.trim_prefix("cave:") if name.begins_with("cave:") else "res://assets/flora/%s.png" % name
		var tex: Texture2D = load(path) if ResourceLoader.exists(path) else null
		var sz := Vector2(1.0, 2.0) if tex == null else Vector2(tex.get_width(), tex.get_height()) * PX
		var trunk := name.contains("mushroom_giant") or name.contains("tree") or name.contains("palm") or name.contains("bamboo") or name.contains("cactus")
		var r := clampf(sz.x * (0.1 if trunk else 0.36), 0.18, 0.35 if trunk else 0.95)
		var hgt := clampf(sz.y * (1.0 if trunk else 0.8), 0.5, 3.0)
		var cyl := CylinderShape3D.new()
		cyl.radius = r
		cyl.height = hgt
		_solid_cache[name] = cyl
	var cs := CollisionShape3D.new()
	cs.shape = _solid_cache[name]
	cs.position = Vector3(0, (cs.shape as CylinderShape3D).height * 0.5, 0)
	return cs

static func _by_inland_water(gen: IslandGen, i: int, j: int) -> bool:
	var s := IslandGen.SIZE
	for d in [1, -1, s, -s]:
		if gen.water_kind[j * s + i + d] >= 2: return true
	return false

static func _add(spots: Dictionary, name: String, p: Vector3) -> void:
	if not spots.has(name): spots[name] = []
	spots[name].append(p)

static func _batch(parent: Node3D, name: String, list: Array, rng: RandomNumberGenerator, flat := false) -> MultiMesh:
	var path := "res://assets/cave/%s.png" % name.trim_prefix("cave:") if name.begins_with("cave:") else "res://assets/flora/%s.png" % name
	var tex: Texture2D = load(path)
	if tex == null: return null
	if OS.get_environment("PW3D_SPRITES") != "": print("SPRITE ", name, " ", list.size())
	var size := Vector2(tex.get_width(), tex.get_height()) * PX
	var quad := QuadMesh.new()
	quad.size = size
	if flat:
		quad.orientation = PlaneMesh.FACE_Y
	else:
		quad.center_offset = Vector3(0, size.y * 0.5, 0)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = quad
	mm.instance_count = list.size()
	for n in list.size():
		var sc := rng.randf_range(0.92, 1.1)
		mm.set_instance_transform(n, Transform3D(Basis.from_scale(Vector3(sc, sc, sc)), list[n]))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/sprite_flat.gdshader" if flat else "res://shaders/sprite.gdshader")
	m.set_shader_parameter("tex", tex)
	if not flat:
		m.set_shader_parameter("sway", 0.06 if name == "tall_tuft" or name.begins_with("reed") or name.begins_with("seaweed") else 0.0)
		m.set_shader_parameter("seasonal", name in SEASONAL)
	mmi.material_override = m
	if size.y < 1.0 or flat:
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mmi)
	return mm

## A grown tree (from a planted sapling), gatherable like the rest.
static func grow_tree(parent: Node3D, p: Vector3, name: String) -> void:
	var mm: MultiMesh
	if Trees3D.of(name) != "":
		var gr := RandomNumberGenerator.new()
		mm = Props3D.batch(parent, Trees3D.mesh_for(name, absi(int(p.x * 3.0) * 7 + int(p.z * 3.0) * 13) % 3), null, [Props3D.xf(p, Trees3D.size_of(name), gr)])
	else:
		mm = _batch(parent, name, [p], RandomNumberGenerator.new())
	objects.append([name, p, mm, 0])
	var body := StaticBody3D.new()
	var cs := _solid_shape(name)
	cs.position += p
	body.add_child(cs)
	parent.add_child(body)
	shapes[p] = cs

## Removes the object nearest to p (within reach); returns its name or "".
static var last_pos := Vector3.ZERO   # where take() found its object

static func take(p: Vector3, reach: float) -> String:
	var best := -1
	var bd := reach
	for n in objects.size():
		var o: Array = objects[n]
		if o[2] == null: continue
		var d := Vector2(o[1].x - p.x, o[1].z - p.z).length()
		if d < bd:
			bd = d
			best = n
	if best < 0: return ""
	var o: Array = objects[best]
	o[2].set_instance_transform(o[3], Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), o[1]))
	if shapes.has(o[1]):
		shapes[o[1]].queue_free()
		shapes.erase(o[1])
	objects.remove_at(best)
	last_pos = o[1]
	return o[0]
