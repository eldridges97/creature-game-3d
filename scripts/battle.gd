class_name Battle
extends CanvasLayer
## Wild battles with the 2D build's battle engine and Gen 5 battle art:
## fight with your lead's moves, throw a Poké Ball, or run. Winning gives
## experience (levels, new moves, evolution by level).

var main: Node
var active := false
var wild: Dictionary
var wild_actor: MonActor
var lead: Dictionary
var rng := RandomNumberGenerator.new()
var turn := 1
var busy := false
var box: Control
var text: Label
var enemy_tex: TextureRect
var player_tex: TextureRect
var enemy_bar: Label
var player_bar: Label
var buttons: GridContainer
var ctx := {}             # boss: save key, art: species art, music
var nuz_done := {}        # Nuzlocke: islands whose one encounter is used (saved)
var nuz_blocked := false  # this battle can't be caught (Nuzlocke)
var scene: BattleScene
var field := {}           # battle weather / terrain (moves and abilities, or the sky's)
static var anims := {}    # species -> {front/back: [cols, rows, frames, fps]} (assets/mon/anim.json)
var safari := {}          # no team: bait, rock and Safari Balls (source_safari_rules.gd)
const Safari = preload("res://scripts/source_safari_rules.gd")

func setup(m: Node) -> void:
	main = m
	layer = 5
	rng.randomize()
	box = ColorRect.new()
	(box as ColorRect).color = Color(0, 0, 0, 0)
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.visible = false
	add_child(box)
	scene = BattleScene.new()
	box.add_child(scene)
	if anims.is_empty() and FileAccess.file_exists("res://assets/mon/anim.json"):
		anims = JSON.parse_string(FileAccess.get_file_as_string("res://assets/mon/anim.json"))
	enemy_tex = _sprite(Vector2(0.62, 0.08))
	player_tex = _sprite(Vector2(0.1, 0.34))
	enemy_tex.visible = false
	player_tex.visible = false
	enemy_bar = _label(Vector2(0.03, 0.05))
	player_bar = _label(Vector2(0.66, 0.5))
	var panel := ColorRect.new()
	panel.color = Color(0.16, 0.2, 0.28)
	panel.anchor_top = 0.68; panel.anchor_right = 1.0; panel.anchor_bottom = 1.0
	box.add_child(panel)
	text = Label.new()
	text.anchor_left = 0.03; text.anchor_top = 0.7; text.anchor_right = 0.5; text.anchor_bottom = 0.98
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.add_theme_font_size_override("font_size", 28)
	box.add_child(text)
	buttons = GridContainer.new()
	buttons.columns = 3
	buttons.anchor_left = 0.5; buttons.anchor_top = 0.7; buttons.anchor_right = 0.99; buttons.anchor_bottom = 0.98
	box.add_child(buttons)

func _sprite(at: Vector2) -> TextureRect:
	var t := TextureRect.new()
	t.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	t.anchor_left = at.x; t.anchor_top = at.y; t.anchor_right = at.x + 0.3; t.anchor_bottom = at.y + 0.34
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	box.add_child(t)
	return t

func _label(at: Vector2) -> Label:
	var l := Label.new()
	l.anchor_left = at.x; l.anchor_top = at.y
	l.add_theme_font_size_override("font_size", 30)
	l.add_theme_color_override("font_color", Color(0.1, 0.1, 0.12))
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.97, 0.97, 0.93, 0.85)
	sb.set_corner_radius_all(10)
	sb.set_content_margin_all(10)
	sb.border_color = Color(0.2, 0.22, 0.28)
	sb.set_border_width_all(3)
	l.add_theme_stylebox_override("normal", sb)
	box.add_child(l)
	return l

## Front art: the first frame when the sheet holds two stacked.
static func front(species: String) -> Texture2D:
	var t := PokemonData.texture(species, "front")
	if t != null and t.get_height() >= t.get_width() * 2:
		var a := AtlasTexture.new()
		a.atlas = t
		a.region = Rect2(0, 0, t.get_width(), t.get_width())
		return a
	return t

func start(record: Dictionary, actor: MonActor, context := {}) -> void:
	# Close any menu first: a battle under one could never be left.
	if main.menu.is_open: main.menu.toggle()
	if main.debug.is_open: main.debug.toggle()
	ctx = context
	# Nuzlocke: only the first wild encounter on each island may be caught.
	nuz_blocked = false
	if WorldSettings.val("nuzlocke") and not ctx.has("boss") and not ctx.has("legend"):
		var k: String = main.save.key()
		nuz_blocked = nuz_done.has(k)
		nuz_done[k] = true
	lead = main.party.lead()
	safari = {}
	if lead.is_empty():
		if not main.party.team.is_empty() or ctx.has("boss"):
			if actor != null: actor.queue_free()
			return
		# No Pokémon at all: the old Safari-style encounter.
		safari = Safari.begin(int(PokemonData.info(record.species).get("catch_rate", 45)))
	active = true
	if ctx.has("boss"):
		record.max_hp = int(record.max_hp) * 3
		record.hp = record.max_hp
	var track := "wild_battle"
	if record.species.begins_with("regi"): track = "regi_battle1" if record.species != "regigigas" else "gigas_battle1"
	elif ctx.has("boss") or Features.Rare.HABITATS.has(record.species): track = "gsc-vs-legendary-beasts"
	main.music.battle(String(ctx.get("music", track)))
	wild = record
	wild_actor = actor
	if actor != null: actor.visible = false
	main.menu.seen[PokemonData.canonical_species(wild.species)] = 1
	main.cry(wild.species)
	turn = 1
	main.player.process_mode = Node.PROCESS_MODE_DISABLED
	box.visible = true
	main.get_viewport().disable_3d = true
	var place: String = "SEA" if main.player.get("surfing") else main.features.biome_at(main.player.global_position.x, main.player.global_position.z)
	if OS.get_environment("PW3D_PLACE") != "": place = OS.get_environment("PW3D_PLACE")
	var ck := int(main.cave.kind) if main.cave != null else -1
	if OS.get_environment("PW3D_CAVEKIND") != "": ck = int(OS.get_environment("PW3D_CAVEKIND"))
	scene.build(place, main.clock.time, ck, rng.randi(), main.clock.weather)
	_show_mon("enemy", String(ctx.get("art", wild.species)))
	if safari: scene.set_mon("player", null)
	else: _show_mon("player", lead.species)
	# The sky's weather carries into battle (rain, sand, snow); abilities
	# like Drizzle take over as the Pokémon come out.
	field = {}
	var sky_w: String = {"rain": "RAIN", "storm": "RAIN", "sandstorm": "SANDSTORM", "snow": "SNOW", "blizzard": "SNOW"}.get(main.clock.weather, "")
	if sky_w != "" and main.cave == null:
		field.weather = sky_w
		field.weather_turns = 999
	var intro := ("%s attacks!" if ctx.has("boss") else "A wild %s appeared!") % (("MEGA " if ctx.has("art") else "") + _name(wild))
	var msgs := []
	for pk in [wild] + ([] if safari else [lead]):
		var m := BattleEngine.switch_in_message(pk, [lead] if pk == wild else [wild], field)
		if m != "": msgs.append(m)
		var t := _surge(pk)
		if t != "": msgs.append(t)
	_field_changed()
	_say(intro + ("\n" + " ".join(msgs) if msgs else ""))
	_refresh()
	_menu()

const SURGES := {"ELECTRIC SURGE": "ELECTRIC", "GRASSY SURGE": "GRASSY", "MISTY SURGE": "MISTY", "PSYCHIC SURGE": "PSYCHIC"}
const TERRAIN_MOVES := {"ELECTRIC TERRAIN": "ELECTRIC", "GRASSY TERRAIN": "GRASSY", "MISTY TERRAIN": "MISTY", "PSYCHIC TERRAIN": "PSYCHIC"}

## Terrain-setting ability on switch-in: message, or "".
func _surge(pk: Dictionary) -> String:
	var ab := String(pk.get("ability", ""))
	if not SURGES.has(ab): return ""
	field.terrain = SURGES[ab]
	field.terrain_turns = 5
	return "%s's %s covered the field!" % [_name(pk), ab]

## Show the field's weather and terrain in the 3D scene.
func _field_changed() -> void:
	scene.set_weather(String(field.get("weather", "")), main.clock.weather)
	if String(field.get("terrain", "")) != scene.terrain: scene.set_terrain(String(field.get("terrain", "")))

## End of a turn: weather and terrain wear off.
func _field_tick() -> void:
	for k in ["weather", "terrain"]:
		if String(field.get(k, "")) == "": continue
		field[k + "_turns"] = int(field.get(k + "_turns", 5)) - 1
		if int(field[k + "_turns"]) <= 0:
			var was := String(field[k])
			field[k] = ""
			_field_changed()
			var end_msg: String = {"RAIN": "The rain stopped.", "SUN": "The sunlight faded.", "SANDSTORM": "The sandstorm subsided.",
				"HAIL": "The hail stopped.", "SNOW": "The snow stopped."}.get(was, "The terrain returned to normal.")
			await _pause(end_msg)

## Art on a pad: the animated Gen 5 sheet where there is one, else the
## still (which breathes).
func _show_mon(which: String, species: String) -> void:
	var side := "front" if which == "enemy" else "back"
	var sp := PokemonData.source_species(species)
	var a = anims.get(sp, {}).get(side)
	var path := "res://assets/mon/%s/%s_anim.png" % [sp, side]
	if a != null and ResourceLoader.exists(path):
		scene.set_mon(which, load(path), Vector2i(int(a[0]), int(a[1])), int(a[2]), float(a[3]) * 1.5)
	else:
		scene.set_mon(which, front(species) if which == "enemy" else PokemonData.texture(species, "back"))

func _name(p: Dictionary) -> String:
	return PokemonData.battle_display_name(p.species)

func _refresh() -> void:
	enemy_bar.text = "%s  Lv%d\nHP %d/%d %s" % [_name(wild), wild.level, wild.hp, wild.max_hp, wild.status]
	if safari:
		player_bar.text = "Safari Balls %d" % int(main.survival.bag.get("SAFARI BALL", 0))
		return
	player_bar.text = "%s  Lv%d\nHP %d/%d %s" % [_name(lead), lead.level, lead.hp, lead.max_hp, lead.status]

func _say(s: String) -> void:
	text.text = s

func _menu() -> void:
	for c in buttons.get_children(): c.queue_free()
	if safari:
		_button("Ball", _safari_ball)
		_button("Bait", _safari_throw.bind(true))
		_button("Rock", _safari_throw.bind(false))
		_button("Run", _run)
		return
	for mv in lead.moves:
		_button(String(mv).capitalize(), _fight.bind(mv))
	_button("Bag", _bag)
	if not ctx.has("boss"): _button("Run", _run)

func _bag() -> void:
	for c in buttons.get_children(): c.queue_free()
	var bag: Dictionary = main.survival.bag
	for item in bag:
		if item.ends_with(" BALL"): _button("%s x%d" % [item.capitalize(), bag[item]], _ball.bind(item))
		elif main.menu.ITEM_RULES.has(item): _button("%s x%d" % [item.capitalize(), bag[item]], _item.bind(item))
	_button("Back", _menu)

func _item(item: String) -> void:
	var msg: String = main.menu.use_item(lead, item)
	if msg.begins_with("It won't"):
		_say(msg)
		return
	busy = true
	main.survival.take(item)
	await _pause(msg)
	await _enemy_turn()

func _button(label: String, cb: Callable) -> void:
	var b := Button.new()
	b.text = label
	b.add_theme_font_size_override("font_size", 24)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.size_flags_vertical = Control.SIZE_EXPAND_FILL
	b.pressed.connect(func(): if not busy: cb.call())
	buttons.add_child(b)

func _pause(s: String) -> void:
	_say(s)
	_refresh()
	await get_tree().create_timer(1.1).timeout

func _fight(mv: String) -> void:
	busy = true
	var ai := BattleEngine.choose_ai_action(wild, [lead], [], {}, rng)
	var enemy_move: String = ai.get("move", "TACKLE")
	var first := BattleEngine.player_moves_first(lead, mv, wild, enemy_move, rng)
	var order := [[lead, wild, mv], [wild, lead, enemy_move]]
	if not first: order.reverse()
	for o in order:
		if o[0].hp <= 0 or o[1].hp <= 0: continue
		var hp0: int = int(o[1].hp)
		var atk_side := "enemy" if o[0] == wild else "player"
		var def_side := "player" if o[0] == wild else "enemy"
		scene.cam_shot("attack", atk_side)
		await get_tree().create_timer(0.45).timeout
		var r := BattleEngine.use_move(o[0], o[1], o[2], rng, field)
		if int(o[1].hp) < hp0:
			scene.cam_shot("hit", def_side)
			scene.hit(def_side)
		if String(r.get("weather", "")) != "" and bool(r.get("executed", true)):
			field.weather = r.weather
			field.weather_turns = 5
			_field_changed()
		if TERRAIN_MOVES.has(String(o[2]).to_upper()) and bool(r.get("executed", true)):
			field.terrain = TERRAIN_MOVES[String(o[2]).to_upper()]
			field.terrain_turns = 5
			_field_changed()
		await _pause(String(r.get("message", "")))
		if r.get("effectiveness", 1.0) > 1.0: await _pause("It's super effective!")
		elif r.get("effectiveness", 1.0) < 1.0 and r.get("effectiveness", 1.0) > 0.0: await _pause("It's not very effective...")
		scene.cam_shot("wide")
	for p in [lead, wild]:
		if p.hp > 0:
			var m := BattleEngine.end_turn(p, field, wild if p == lead else lead, rng)
			if m != "": await _pause(m)
	await _field_tick()
	turn += 1
	await _after()

func _after() -> void:
	if wild.hp <= 0:
		scene.cam_shot("faint", "enemy")
		scene.faint("enemy")
		await _pause("The wild %s fainted!" % _name(wild))
		var exp := maxi(1, roundi(BattleEngine.experience_reward(wild) * float(WorldSettings.val("exp"))))
		await _pause("%s gained %d EXP." % [_name(lead), exp])
		main.sfx("xp-gain1")
		for m in BattleEngine.grant_experience(lead, exp):
			if "grew to" in m: main.sfx("xp-levelup1")
			await _pause(m)
		main.party.changed()
		_end(true)
		return
	if lead.hp <= 0:
		scene.cam_shot("faint", "player")
		scene.faint("player")
		await _pause("%s fainted!" % _name(lead))
		var next: Dictionary = main.party.lead()
		if next.is_empty():
			if WorldSettings.val("hardcore"):
				await _pause("Your whole team has fallen. In hardcore, this world is lost.")
				SaveGame.wipe()
				main.get_tree().reload_current_scene()
				return
			await _pause("You have no Pokémon left... You rushed back to safety.")
			if not WorldSettings.val("nuzlocke"): main.party.heal_all()
			main.blackout()
			_end(false)
			return
		lead = next
		scene.cam_shot("wide")
		_show_mon("player", lead.species)
		await _pause("Go, %s!" % _name(lead))
		var sm := BattleEngine.switch_in_message(lead, [wild], field)
		var tm := _surge(lead)
		_field_changed()
		if sm != "" or tm != "": await _pause((sm + " " + tm).strip_edges())
	busy = false
	_menu()

func _nuz_says_no() -> bool:
	if not nuz_blocked: return false
	_say("Nuzlocke: you already had this island's encounter.")
	return true

func _ball(ball := "POKE BALL") -> void:
	if _nuz_says_no(): return
	if not main.survival.take(ball):
		_say("No %s left. Craft balls from apricorns at a campfire." % ball.capitalize())
		return
	busy = true
	await _pause("You threw a %s!" % ball)
	var night: bool = main.clock.is_night() or main.cave != null
	var rate := SourceBattleRules.ball_rate(wild, lead, ball, {"turn": turn, "night": night, "dark": night,
		"surfing": main.player.surfing, "fishing": wild_actor == null})
	if ball == "MASTER BALL": rate = 255
	var threshold := SourceBattleRules.catch_threshold(wild, rate)
	if ball != "MASTER BALL": threshold = mini(255, roundi(threshold * float(WorldSettings.val("catch"))))
	if rng.randi_range(0, 255) <= threshold:
		main.sfx("catch_fanfare")
		main.menu.caught[PokemonData.canonical_species(wild.species)] = 1
		wild["pokeball"] = ball
		await _pause("Gotcha! %s was caught!" % _name(wild))
		await _pause(main.party.add(wild))
		_end(true, true)
		return
	await _pause("Oh no! It broke free!")
	await _enemy_turn()

func _enemy_turn() -> void:
	var ai := BattleEngine.choose_ai_action(wild, [lead], [], {}, rng)
	var r := BattleEngine.use_move(wild, lead, ai.get("move", "TACKLE"), rng)
	await _pause(String(r.get("message", "")))
	turn += 1
	await _after()

func _safari_throw(bait: bool) -> void:
	busy = true
	if bait: Safari.bait(safari, rng.randi_range(1, 5))
	else: Safari.rock(safari, rng.randi_range(1, 5))
	await _pause("You threw %s!" % ("some bait" if bait else "a rock"))
	await _safari_turn()

func _safari_ball() -> void:
	if _nuz_says_no(): return
	var ball := "SAFARI BALL" if int(main.survival.bag.get("SAFARI BALL", 0)) > 0 else "POKE BALL"
	if not main.survival.take(ball):
		_say("No balls left! Craft some, or run.")
		return
	busy = true
	await _pause("You threw a %s!" % ball.capitalize())
	var shakes := Safari.catch_outcome(int(safari.rate), 0, rng.randi_range(0, 255))
	if shakes < 0:
		main.sfx("catch_fanfare")
		main.menu.caught[PokemonData.canonical_species(wild.species)] = 1
		wild["pokeball"] = ball
		await _pause("Gotcha! %s was caught!" % _name(wild))
		await _pause(main.party.add(wild))
		_end(true, true)
		return
	await _pause(["It broke free!", "Aww! It appeared to be caught!", "Aargh! Almost had it!", "Shoot! It was so close too!"][clampi(shakes, 0, 3)])
	await _safari_turn()

func _safari_turn() -> void:
	var mood := Safari.mood(safari)
	if mood != "": await _pause("The wild %s is %s!" % [_name(wild), mood])
	var speed := int((wild.get("stats", {}) as Dictionary).get("speed", 50))
	if rng.randi_range(0, 255) < Safari.flee_threshold(speed, safari):
		await _pause("The wild %s ran away!" % _name(wild))
		_end(false)
		return
	busy = false
	_menu()

func _run() -> void:
	busy = true
	await _pause("Got away safely!")
	if wild_actor != null and is_instance_valid(wild_actor):
		wild_actor.visible = true
		wild_actor.position += (wild_actor.position - main.player.global_position).normalized() * 3.0
		main.wild.mons.append(wild_actor)
		wild_actor = null
	_end(false)

func _end(won: bool, got := false) -> void:
	if ctx.has("boss") and won: main.landmarks.beaten[ctx.boss] = true
	if ctx.has("legend"): main.legends.battle_done(String(ctx.legend), got)
	main.music.battle("")
	if wild_actor != null and is_instance_valid(wild_actor): wild_actor.queue_free()
	wild_actor = null
	box.visible = false
	main.get_viewport().disable_3d = false
	busy = false
	active = false
	main.player.process_mode = Node.PROCESS_MODE_INHERIT
	# Nuzlocke: the fainted are gone for good.
	if WorldSettings.val("nuzlocke"):
		for p in main.party.team.duplicate():
			if int(p.hp) <= 0:
				main.party.team.erase(p)
				main.survival.toast("%s is gone for good." % PokemonData.battle_display_name(p.species))
	main.party.changed()
