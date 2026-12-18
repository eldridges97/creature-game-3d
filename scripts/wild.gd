class_name Wild
extends Node
## Wild Pokémon from the 2D build's route lists, by the ground they stand
## on: they appear out of sight around you, wander, and go when you move far
## off. Walk into one to battle it. Water Pokémon swim in the sea, lakes and
## rivers, half under the surface; surf or wade into one to battle it.

const MAX := 12
const NEAR := 10.0
const FAR := 34.0
## Ground layer -> route (IslandGen.G order).
const ROUTES := {0: ["meadow1", "forest1"], 1: ["beach1", "beach2"], 2: ["mountain1"], 3: ["savanna1", "savanna2"],
	4: ["forest1", "maple1"], 5: ["mountain1", "badlands1"], 6: ["desert1", "sand_pit1"], 7: ["badlands1"],
	8: ["volcano1"], 9: ["ash_field1"], 10: ["snow1"], 11: ["glacier1", "iceberg1"], 12: ["swamp1", "mangrove1"],
	13: ["swamp1"], 14: ["alpine1"], 15: ["taiga1"], 16: ["graveyard_haunted1", "graveyard1"], 17: ["mudflat1"],
	18: ["meadow1"], 19: ["salt_flat1"]}

var main: Node
var root: Node3D
var mons: Array[MonActor] = []
var rng := RandomNumberGenerator.new()
var tick := 0.0
var repel := 0.0

func reset(parent: Node3D) -> void:
	mons.clear()
	if root != null and is_instance_valid(root): root.queue_free()
	root = Node3D.new()
	parent.add_child(root)
	rng.randomize()

func _process(delta: float) -> void:
	# Menus open: everything wild holds still (one walking up started a
	# battle under the debug menu and locked both).
	if root == null or not is_instance_valid(root) or main.battle.active or main.menu.is_open or main.debug.is_open: return
	var p: Vector3 = main.player.global_position
	tick -= delta
	if tick <= 0.0:
		tick = 0.2 if mons.size() < 6 else 0.7
		for m in mons.duplicate():
			if Vector2(m.position.x - p.x, m.position.z - p.z).length() > FAR + 6.0:
				mons.erase(m)
				m.queue_free()
		repel -= 0.7
		if mons.size() < int(MAX * float(WorldSettings.val("spawns"))) and repel <= 0.0 and not main.debug.flags.get("no_wild", false): _spawn(p)
	for m in mons:
		m.wait -= delta
		var floor_y: Callable = _swim_y if m.swims else main.ground_y
		if m.wait <= 0.0 and not m.step_to(m.target, delta, floor_y):
			m.wait = rng.randf_range(1.0, 4.0)
			var t := m.position + Vector3(rng.randf_range(-4, 4), 0, rng.randf_range(-4, 4))
			if (m.swims and _swimmable(t.x, t.z)) or (not m.swims and _walkable(t.x, t.z)): m.target = t
		elif m.wait > 0.0:
			m.step_to(m.position, delta, floor_y)
		if Vector2(m.position.x - p.x, m.position.z - p.z).length() < 0.9 and not main.menu.is_open and not main.player.flying and main.title == null and main.wild_calm <= 0.0 and main.task_id < 0 and main.build_pending == 0:
			mons.erase(m)
			main.battle.start(m.record, m)
			return

var _wild_pool: Array = []

## Every species some route can spawn (randomized worlds draw from these).
func _all_wild() -> Array:
	if _wild_pool.is_empty():
		var seen := {}
		for r in SourceRouteData.ALLOWED_POKEMON:
			for s in SourceRouteData.ALLOWED_POKEMON[r]:
				if not seen.has(s) and PokemonData.texture(s) != null and not Features.Rare.HABITATS.has(s): seen[s] = true
		_wild_pool = seen.keys()
		_wild_pool.sort()
	return _wild_pool

func _walkable(x: float, z: float) -> bool:
	if main.cave != null: return true
	var g: IslandGen = main.gen
	if x < 1 or z < 1 or x > IslandGen.SIZE - 2 or z > IslandGen.SIZE - 2: return false
	if g.water_depth(x, z) > 0.2: return false
	# Nothing wild on a legend's spire (the nest is the bird's alone).
	if g.spire.x >= 0 and Vector2(x, z).distance_to(g.spire) < g.spire_reach + 4.0: return false
	return absf(g.height_at(x + 0.5, z) - g.height_at(x - 0.5, z)) < 0.6 and absf(g.height_at(x, z + 0.5) - g.height_at(x, z - 0.5)) < 0.6

## Deep enough water to swim in (sea, lake or river, never lava).
func _swimmable(x: float, z: float) -> bool:
	if main.cave != null: return false
	if x < 1 or z < 1 or x > IslandGen.SIZE - 2 or z > IslandGen.SIZE - 2: return false
	var k := int(z) * IslandGen.SIZE + int(x)
	var wk: int = main.gen.water_kind[k]
	return wk >= 1 and wk <= 3 and main.gen.water_depth(x, z) > 0.45

## A swimmer sits half under the surface, bobbing.
func _swim_y(x: float, z: float) -> float:
	var g: IslandGen = main.gen
	var t := Time.get_ticks_msec() / 1000.0
	return g.height_at(x, z) + g.water_depth(x, z) - 0.5 + sin(t * 2.2 + x * 0.7 + z) * 0.05

## Water route for a spot, as the 2D build's water areas.
func _water_route(x: float, z: float) -> String:
	var g: IslandGen = main.gen
	var k := int(z) * IslandGen.SIZE + int(x)
	var d := g.water_depth(x, z)
	var zn: int = g.zone[k]
	if g.water_kind[k] == 1 and zn in [IslandGen.ZONE.TRENCH, IslandGen.ZONE.KELP, IslandGen.ZONE.MANGROVE]:
		return IslandGen.ZONE_ROUTES[zn]
	match g.water_kind[k]:
		1:
			if d > 8.0: return "trench1" if rng.randf() < 0.4 else "ocean1"
			if d < 1.6: return "shallows1" if rng.randf() < 0.6 else "beach2_water"
			if g.temp[k] > 0.45 and d < 3.5: return "kelp1"
			return "sea1"
		3: return "river1"
	# Lakes: oasis pools in the dry, tarns up high, wooded lakes elsewhere.
	if g.moist[k] < 0.35 and g.temp[k] > 0.55: return "oasis_pond1"
	if g.heights[k] > IslandGen.LEVELS * IslandGen.LEVEL_H * 0.4: return "mountain1_water1"
	return "wooded_lake_water1"

func _spawn(p: Vector3) -> void:
	for attempt in 6:
		var a := rng.randf() * TAU
		var r := rng.randf_range(NEAR, FAR)
		var x := p.x + cos(a) * r
		var z := p.z + sin(a) * r
		var swim := _swimmable(x, z)
		# At most 5 swimmers, so coasts still have land Pokémon about.
		if swim and mons.filter(func(m): return m.swims).size() >= 5: continue
		if not swim:
			if not _walkable(x, z): continue
			if main.cave == null and main.gen.water_depth(x, z) > 0.05: continue
		var route := ""
		if swim:
			route = _water_route(x, z)
		elif main.cave != null:
			if not main.cave.in_cave(x, z): continue
			if main.cave.blocked(x, z): continue
			route = main.cave.route_at(z)
		elif main.landmarks.area(Vector3(x, 0, z)) != "":
			route = "pkmnmansion1" if main.landmarks.area(Vector3(x, 0, z)) == "mansion" else "ruins1_inner"
			if route == "pkmnmansion1" and main.clock.is_night(): route = "graveyard_haunted1"
		else:
			var k := int(z) * IslandGen.SIZE + int(x)
			var g: int = main.gen.ground_id[k]
			var routes: Array = ROUTES.get(g, ["meadow1"])
			route = routes[rng.randi() % routes.size()]
			if g == 4 and main.gen.temp[k] > 0.66: route = ["deep_forest", "bamboo_grove1", "mushroom_forest1"][rng.randi() % 3]
			var pk: int = main.gen.pocket[k]
			if pk > 0: route = ["", "mushroom_forest1", "bamboo_grove1", "maple1", "orchard1", "meadow1", "fairy_forest1"][pk]
			var zn: int = main.gen.zone[k]
			if zn > 0: route = IslandGen.ZONE_ROUTES[zn]
		var pool: Array = SourceRouteData.ALLOWED_POKEMON.get(route, []).duplicate()
		pool.append_array(SourceRouteData.EXTRA_POKEMON.get(route, []))
		var night: bool = main.clock.is_night()
		pool = pool.filter(func(s): return PokemonData.texture(s) != null and not (night and s in SourceRouteData.DAY_POKEMON) and not (not night and s in SourceRouteData.NIGHT_POKEMON))
		if pool.is_empty(): continue
		var species: String = pool[rng.randi() % pool.size()]
		species = WorldSettings.swap(species, main.world_seed, _all_wild())
		var level := clampi(3 + int(maxf(main.ground_y(x, z), 0.0) * 1.2) + rng.randi_range(-1, 3), 2, 40)
		if swim: level = clampi(8 + int(minf(main.gen.water_depth(x, z), 12.0) * 2.0) + rng.randi_range(-2, 3), 4, 40)
		level = clampi(roundi(level * float(WorldSettings.val("wild_level"))), 2, 100)
		var legend: String = "" if swim else main.features.legend_for(x, z)
		if legend != "":
			species = legend
			level = Features.Rare.level(legend)
		var m := MonActor.new()
		root.add_child(m)
		m.swims = swim
		m.position = Vector3(x, _swim_y(x, z) if swim else main.ground_y(x, z), z)
		m.setup(BattleEngine.make_pokemon(species, level, rng))
		mons.append(m)
		return
