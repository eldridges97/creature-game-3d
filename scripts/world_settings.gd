class_name WorldSettings
extends RefCounted
## Per-world settings, picked on the New World page and kept in the save.
## A difficulty preset sets the rates; Custom opens every row. Static so the
## island generator (on its thread), battles and spawns can all read them.

const DEFAULTS := {
	"name": "", "difficulty": "normal",
	# World
	"size": 0,               # islands from home each way; 0 = endless
	"types": [],             # island types allowed; empty = all
	"first_type": "",        # "" = random (from the allowed)
	"structures": true,      # Unown ruins, legendary bird landmarks
	"weather": "normal",     # normal | less | off
	"seasons": "cycle",      # cycle | long | spring | summer | autumn | winter
	# Pokémon
	"legendaries": true,
	"spawns": 1.0,           # how many wild roam at once (x12)
	"random_wild": false,    # every species swapped for a random one, per world
	"shiny": 256,            # 1 in this
	"wild_level": 1.0,
	"catch": 1.0,
	"exp": 1.0,
	# Rules
	"nuzlocke": false,       # first encounter per island only; fainted are gone
	"hardcore": false,       # whole team down: the world is deleted
}
const PRESETS := {
	"easy": {"wild_level": 0.8, "catch": 1.5, "exp": 1.5},
	"normal": {},
	"hard": {"wild_level": 1.25, "catch": 0.75, "exp": 0.75},
}
const SIZES := {"Small (3x3)": 1, "Medium (5x5)": 2, "Large (9x9)": 4, "Endless": 0}

static var cur := {}

static func make(difficulty: String) -> Dictionary:
	var d := DEFAULTS.duplicate(true)
	d.difficulty = difficulty
	d.merge(PRESETS.get(difficulty, {}), true)
	return d

static func use(d: Dictionary) -> void:
	cur = DEFAULTS.duplicate(true)
	cur.merge(d, true)

static func val(k: String):
	return cur.get(k, DEFAULTS.get(k))

## Island types this world may roll.
static func allowed_types() -> Array:
	var t: Array = val("types")
	return IslandGen.TYPES if t.is_empty() else t

## A world-fixed swap for a wild species (randomized spawns).
static func swap(species: String, seed: int, pool: Array) -> String:
	if not val("random_wild") or pool.is_empty(): return species
	return pool[absi(hash([seed, species])) % pool.size()]

## Short line for the slot list: "Hard · Nuzlocke".
static func tags(d: Dictionary) -> String:
	var t := [String(d.get("difficulty", "normal")).capitalize()]
	if d.get("nuzlocke", false): t.append("Nuzlocke")
	if d.get("hardcore", false): t.append("Hardcore")
	if d.get("random_wild", false): t.append("Randomized")
	return " · ".join(t)
