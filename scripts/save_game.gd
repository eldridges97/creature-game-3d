class_name SaveGame
extends Node
## One save file: the world seed and which island you're on, where you
## stand, team, boxes, eggs, bag, Pokédex, time and weather, plus a log per
## island of what changed there (gathered, built, planted) that is replayed
## when the island is built again. Saves every 30 s, on island change and
## when the app goes to the background.

const OLD_PATH := "user://save3d.dat"   # before slots: becomes slot 1
const SLOTS := 5
const VERSION := 1

static var slot := 1

var main: Node
var islands := {}        # "x,y" -> Array of events
var timer := 0.0
var loading := false     # replaying: don't log again

static func path(i := slot) -> String:
	return "user://save3d_%d.dat" % i

static func exists(i := slot) -> bool:
	if FileAccess.file_exists(OLD_PATH) and not FileAccess.file_exists(path(1)):
		DirAccess.rename_absolute(ProjectSettings.globalize_path(OLD_PATH), ProjectSettings.globalize_path(path(1)))
	return FileAccess.file_exists(path(i))

static func wipe(i := slot) -> void:
	if exists(i): DirAccess.remove_absolute(ProjectSettings.globalize_path(path(i)))

## Slot list info without loading the world: {} for an empty slot.
static func peek(i: int) -> Dictionary:
	if not exists(i): return {}
	var f := FileAccess.open(path(i), FileAccess.READ)
	if f == null: return {}
	var d = f.get_var()
	if not d is Dictionary: return {}
	var s: Dictionary = d.get("summary", {})
	s["world"] = d.get("world", {})
	s["seed"] = d.get("world_seed", 0)
	return s

## The slot played last, or 0.
static func last_slot() -> int:
	var best := 0
	var t := -1.0
	for i in range(1, SLOTS + 1):
		var s := peek(i)
		if not s.is_empty() and float(s.get("played", 0.0)) > t:
			t = float(s.get("played", 0.0))
			best = i
	return best

func key() -> String:
	return "%d,%d" % [main.world_x, main.world_y]

func log_event(e: Array) -> void:
	if loading or main.cave != null: return
	if not islands.has(key()): islands[key()] = []
	islands[key()].append(e)

func save() -> void:
	if main.gen == null or main.party.team.is_empty() or OS.get_environment("PW3D_SHOT") != "": return
	var p: Vector3 = main.player.global_position if main.cave == null else main.cave_door
	var d := {"v": VERSION, "world_seed": main.world_seed, "home_type": main.home_type, "wx": main.world_x, "wy": main.world_y,
		"pos": p, "team": main.party.team, "boxed": main.party.boxed, "eggs": main.party.eggs,
		"bag": main.survival.bag, "seen": main.menu.seen, "caught": main.menu.caught,
		"time": main.clock.time, "weather": main.clock.weather, "weather_left": main.clock.weather_left,
		"islands": islands, "waypoints": main.waypoints, "can_surf": main.player.can_surf,
		"bosses": main.landmarks.beaten, "legends": main.legends.caught, "legend_missed": main.legends.missed,
		"world": WorldSettings.cur, "nuz_done": main.battle.nuz_done, "summary": summary()}
	var f := FileAccess.open(path(), FileAccess.WRITE)
	if f == null: return
	f.store_var(d)

func summary() -> Dictionary:
	var lead: Dictionary = main.party.team[0] if not main.party.team.is_empty() else {}
	return {"name": String(WorldSettings.val("name")), "island": main.gen.type.replace("+", " + ").capitalize(),
		"wx": main.world_x, "wy": main.world_y, "season": WorldClock.SEASONS[main.clock.season()], "day": int(main.clock.time) + 1,
		"lead": PokemonData.battle_display_name(String(lead.get("species", ""))).capitalize(), "lv": int(lead.get("level", 0)),
		"played": Time.get_unix_time_from_system()}

func load_data() -> Dictionary:
	var f := FileAccess.open(path(), FileAccess.READ)
	if f == null: return {}
	var d = f.get_var()
	return d if d is Dictionary and int(d.get("v", 0)) == VERSION else {}

## Puts a loaded save back (before the island is built).
func restore(d: Dictionary) -> void:
	main.world_seed = int(d.world_seed)
	main.home_type = String(d.get("home_type", ""))
	main.world_x = int(d.wx)
	main.world_y = int(d.wy)
	main.party.team = d.team
	main.party.boxed = d.boxed
	main.party.eggs = d.eggs
	main.survival.bag = d.bag
	main.menu.seen = d.seen
	main.menu.caught = d.caught
	main.clock.time = float(d.time)
	main.clock.weather = String(d.weather)
	main.clock.weather_left = float(d.weather_left)
	main.waypoints = d.get("waypoints", [])
	main.keep_waypoints = true
	main.landmarks.beaten = d.get("bosses", {})
	main.legends.caught = d.get("legends", {})
	main.legends.missed = d.get("legend_missed", {})
	WorldSettings.use(d.get("world", {}))
	main.battle.nuz_done = d.get("nuz_done", {})
	islands = d.islands
	main.survival._show()

## Replays this island's changes once it is built.
func replay() -> void:
	loading = true
	for e in islands.get(key(), []):
		match String(e[0]):
			"take": Flora.take(e[1], 0.05)
			"place": main.survival.place_named(e[1], e[2])
			"house": main.survival.houses.place(e[1], e[2])
			"plant": main.features.sapling(e[1], float(e[2]))
	loading = false

func _process(delta: float) -> void:
	timer += delta
	if timer > 30.0 and not main.battle.active:
		timer = 0.0
		save()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		if main != null and main.gen != null: save()
