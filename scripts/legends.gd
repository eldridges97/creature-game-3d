class_name Legends
extends Node
## Legends at their own landmarks. Articuno: the Frozen Spire (cold
## islands). Its winds keep flyers off until it's caught (fly close and you
## black out); you Surf out and climb the ice cave inside. The cave is open
## all year; Articuno is on the summit nest only in winter, with a whiteout
## round the spire. If it faints or you run, it's back the next day (still
## winter). Caught: the blizzard ends for good, with a message.

const WHITEOUT_R := 70.0    # blizzard (winter, not caught)
const SNOW_R := 140.0       # snowfall seen from further off (winter)
const CALM_R := 45.0        # flurries at the spire out of season
const NOFLY_R := 80.0

var main: Node
var caught := {}            # species -> true: caught at its landmark (saved)
var missed := {}            # species -> day it got away (saved)
var nest: MonActor
var cool := 0.0
var wiping := false

func build(gen: IslandGen, parent: Node3D) -> void:
	nest = null
	if gen.spire.x < 0: return
	var n := gen.spire_nest
	var y := gen.height_at(n.x, n.y)
	nest = MonActor.new()
	parent.add_child(nest)
	nest.position = Vector3(n.x, y, n.y)
	nest.setup(BattleEngine.make_pokemon("articuno", Features.Rare.level("articuno"), RandomNumberGenerator.new()))
	nest.visible = false

func spire_live() -> bool:
	return main.gen != null and main.gen.spire.x >= 0 and not caught.has("articuno")

## Articuno on its nest now.
func articuno_here() -> bool:
	return spire_live() and main.clock.season() == 3 and int(missed.get("articuno", -1)) != int(main.clock.time)

func _process(delta: float) -> void:
	if main == null or main.gen == null or main.player == null: return
	cool -= delta
	if main.cave != null or not spire_live():
		main.clock.forced = ""
		if nest != null: nest.visible = false
		return
	var p: Vector3 = main.player.global_position
	var d := Vector2(p.x, p.z).distance_to(main.gen.spire)
	var winter: bool = main.clock.season() == 3
	if winter and d < WHITEOUT_R: main.clock.forced = "blizzard"
	elif winter and d < SNOW_R: main.clock.forced = "snow"
	elif d < CALM_R: main.clock.forced = "snow"
	else: main.clock.forced = ""
	if main.player.flying and d < NOFLY_R and not wiping: _wipeout()
	if nest == null: return
	nest.visible = articuno_here()
	if nest.visible and not main.battle.active and cool <= 0.0 and p.distance_to(nest.position) < 1.6:
		cool = 3.0
		main.survival.toast("Articuno let out a piercing cry!")
		main.battle.start(BattleEngine.make_pokemon("articuno", Features.Rare.level("articuno"), RandomNumberGenerator.new()), null,
			{"legend": "articuno", "music": "gsc-vs-legendary-beasts"})

## Flying into the spire's winds: the flyer is knocked out of the sky and
## you black out, as if your whole team fainted.
func _wipeout() -> void:
	wiping = true
	var pl = main.player
	var who: String = pl.mount_species.capitalize() if pl.mount_species != "" else "Your Pokémon"
	pl.flying = false
	if pl.mount != null: pl.mount.visible = false
	pl.sprite.position.y = 0.0
	pl.mount_species = ""
	main.survival.toast("The spire's winds tore into %s! You blacked out..." % who)
	main.party.heal_all()
	main.blackout()
	wiping = false

## Battle over at the nest: caught ends the blizzard for good; otherwise
## Articuno is gone until tomorrow.
func battle_done(species: String, got_it: bool) -> void:
	if got_it:
		caught[species] = true
		main.clock.forced = ""
		main.survival.toast("The blizzard round the Frozen Spire has calmed.")
	else:
		missed[species] = int(main.clock.time)
		main.survival.toast("Articuno flew off into the storm... It may return tomorrow.")
