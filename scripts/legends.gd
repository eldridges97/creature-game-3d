class_name Legends
extends Node
## The legendary birds at their landmarks, one per island: Articuno's
## Frozen Spire (cold islands, winter), Zapdos's Storm Peak (summer),
## Moltres's Caldera Nest (volcanic islands, spring). Their winds keep
## flyers off until the bird's caught (fly close and you black out); you
## Surf out and climb the cave inside. The cave is open all year; the bird
## is on the summit nest only in its season, with its weather round the
## landmark. Faint it or run and it's back next day; catch it and its
## weather ends for good, with a message.

const BIRDS := {
	"articuno": {"season": 3, "near": "blizzard", "far": "snow", "calm": "snow", "place": "Frozen Spire",
		"wipe": "The spire's freezing winds tore into %s!", "gone": "The blizzard round the Frozen Spire has calmed."},
	"zapdos": {"season": 1, "near": "storm", "far": "rain", "calm": "", "place": "Storm Peak",
		"wipe": "Lightning struck %s out of the sky!", "gone": "The storm over Storm Peak has passed."},
	"moltres": {"season": 0, "near": "ashfall", "far": "ashfall", "calm": "", "place": "Caldera Nest",
		"wipe": "Searing updrafts flung %s from the sky!", "gone": "The fires of the Caldera Nest have died down."},
}
const NEAR_R := 70.0
const FAR_R := 140.0
const CALM_R := 45.0
const NOFLY_R := 80.0

var main: Node
var caught := {}            # species -> true: caught at its landmark (saved)
var missed := {}            # species -> day it got away (saved)
var nest: MonActor
var cool := 0.0
var last_cell := Vector2i(-99, -99)

func build(gen: IslandGen, parent: Node3D) -> void:
	nest = null
	if gen.spire.x < 0: return
	var n := gen.spire_nest
	nest = MonActor.new()
	parent.add_child(nest)
	nest.position = Vector3(n.x, gen.height_at(n.x, n.y), n.y)
	nest.setup(BattleEngine.make_pokemon(gen.spire_bird, Features.Rare.level(gen.spire_bird), RandomNumberGenerator.new()))
	nest.visible = false

func bird() -> String:
	return main.gen.spire_bird if main.gen != null and main.gen.spire.x >= 0 else ""

func spire_live() -> bool:
	return bird() != "" and not caught.has(bird())

## The bird on its nest now.
func bird_here() -> bool:
	return spire_live() and main.clock.season() == int(BIRDS[bird()].season) and int(missed.get(bird(), -1)) != int(main.clock.time)

func articuno_here() -> bool:
	return bird_here()

func _process(delta: float) -> void:
	if main == null or main.gen == null or main.player == null: return
	cool -= delta
	if main.cave != null:
		main.clock.forced = ""
		_cave_puzzles(delta)
		return
	if not spire_live():
		main.clock.forced = ""
		if nest != null: nest.visible = false
		return
	var b: Dictionary = BIRDS[bird()]
	var p: Vector3 = main.player.global_position
	# Radii grow with the landmark island (the old ones fit a lone pillar).
	var d: float = Vector2(p.x, p.z).distance_to(main.gen.spire) / (1.6 * main.gen.spire_scale)
	var on: bool = main.clock.season() == int(b.season)
	if on and d < NEAR_R: main.clock.forced = b.near
	elif on and d < FAR_R: main.clock.forced = b.far
	elif d < CALM_R: main.clock.forced = b.calm
	else: main.clock.forced = ""
	if main.player.flying and d < NOFLY_R: _wipeout(b)
	if nest == null: return
	nest.visible = bird_here()
	# Stand in place like a wild one does (bobs and faces the camera).
	if nest.visible: nest.step_to(nest.position, delta, main.ground_y)
	if nest.visible and not main.battle.active and cool <= 0.0 and p.distance_to(nest.position) < 1.6:
		cool = 3.0
		main.survival.toast("%s let out a piercing cry!" % bird().capitalize())
		main.battle.start(BattleEngine.make_pokemon(bird(), Features.Rare.level(bird()), RandomNumberGenerator.new()), null,
			{"legend": bird(), "music": "gsc-vs-legendary-beasts"})

## Storm Peak's bands throw you back to the room's way in; Caldera Nest
## rooms reset when you step back out through their way in.
func _cave_puzzles(delta: float) -> void:
	var cave: Cave = main.cave
	if cave.kind != Cave.KIND.STORM and cave.kind != Cave.KIND.MAGMA: return
	var p: Vector3 = main.player.global_position
	var c := cave.cell_of(p.x, p.z)
	if cave.kind == Cave.KIND.STORM:
		cave.tick(delta)
		if cave.band_state(c) == 2 and not main.battle.active:
			var n := cave.room_of(c)
			var back: Vector2i = Cave.ICE_ROOMS[n][1][0]
			main.player.global_position = Cave.ORIGIN + Vector3(back.x + 0.5, 0.05, back.y + 0.5)
			main.player.velocity = Vector3.ZERO
			main.survival.toast("Zap! The charged rock threw you back.")
		return
	if c == last_cell: return
	last_cell = c
	for n in Cave.ICE_ROOMS.size():
		if c in Cave.ICE_ROOMS[n][1]: cave.reset_room(n)

## Flying into the bird's weather: the flyer is knocked out of the sky and
## you black out, as if your whole team fainted.
func _wipeout(b: Dictionary) -> void:
	var pl = main.player
	var who: String = pl.mount_species.capitalize() if pl.mount_species != "" else "your Pokémon"
	pl.flying = false
	if pl.mount != null: pl.mount.visible = false
	pl.sprite.position.y = 0.0
	pl.mount_species = ""
	main.survival.toast((String(b.wipe) % who) + " You blacked out...")
	main.party.heal_all()
	main.blackout()

## Battle over at the nest: caught ends its weather for good; otherwise
## it's gone until tomorrow.
func battle_done(species: String, got_it: bool) -> void:
	if got_it:
		caught[species] = true
		main.clock.forced = ""
		main.survival.toast(String(BIRDS[species].gone))
	else:
		missed[species] = int(main.clock.time)
		main.survival.toast("%s flew off... It may return tomorrow." % species.capitalize())
