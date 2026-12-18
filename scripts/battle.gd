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
var enemy_hud: Dictionary
var player_hud: Dictionary
var back_btn: Button
var popup: Panel
var pop_head: HBoxContainer
var pop_back: Button
var pop_list: VBoxContainer
var quick: Control
var quick_icon: TextureRect
var quick_label: Label
var quick_pick := "POKE BALL"
var fade: ColorRect
const BALLS := ["POKE BALL", "GREAT BALL", "ULTRA BALL", "MASTER BALL", "QUICK BALL", "DUSK BALL", "TIMER BALL", "NET BALL",
	"DIVE BALL", "NEST BALL", "HEAL BALL", "DREAM BALL", "HEAVY BALL", "LURE BALL", "FRIEND BALL", "LOVE BALL",
	"LEVEL BALL", "FAST BALL", "MOON BALL", "PARK BALL", "SAFARI BALL"]
const TYPE_COL := {"NORMAL": Color(0.62, 0.6, 0.5), "FIRE": Color(0.9, 0.42, 0.2), "WATER": Color(0.3, 0.52, 0.9),
	"GRASS": Color(0.4, 0.7, 0.3), "ELECTRIC": Color(0.9, 0.75, 0.15), "ICE": Color(0.45, 0.78, 0.82),
	"FIGHTING": Color(0.72, 0.24, 0.2), "POISON": Color(0.6, 0.3, 0.62), "GROUND": Color(0.78, 0.65, 0.35),
	"FLYING": Color(0.6, 0.55, 0.9), "PSYCHIC": Color(0.92, 0.35, 0.5), "BUG": Color(0.6, 0.68, 0.15),
	"ROCK": Color(0.68, 0.6, 0.3), "GHOST": Color(0.42, 0.35, 0.6), "DRAGON": Color(0.42, 0.25, 0.9),
	"DARK": Color(0.38, 0.3, 0.26), "STEEL": Color(0.62, 0.64, 0.72), "FAIRY": Color(0.88, 0.55, 0.72)}
const INTRO_SH := preload("res://shaders/battle_intro.gdshader")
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
	enemy_hud = _hud(Vector2(0.02, 0.04), false)
	player_hud = _hud(Vector2(0.5, 0.52), true)
	# Bottom: the message box, commands on its right.
	var panel := Panel.new()
	panel.anchor_left = 0.01; panel.anchor_top = 0.735; panel.anchor_right = 0.99; panel.anchor_bottom = 0.985
	panel.add_theme_stylebox_override("panel", _sb(Color(0.11, 0.14, 0.21, 0.96), Color(0.82, 0.86, 0.95), 4, 16))
	box.add_child(panel)
	text = Label.new()
	text.anchor_left = 0.035; text.anchor_top = 0.75; text.anchor_right = 0.5; text.anchor_bottom = 0.97
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	text.add_theme_font_size_override("font_size", 30)
	text.add_theme_color_override("font_color", Color(0.96, 0.97, 1.0))
	box.add_child(text)
	buttons = GridContainer.new()
	buttons.columns = 2
	buttons.add_theme_constant_override("h_separation", 10)
	buttons.add_theme_constant_override("v_separation", 8)
	box.add_child(buttons)
	back_btn = _make_btn("BACK", Color(0.35, 0.38, 0.45), _menu)
	back_btn.anchor_left = 0.835; back_btn.anchor_top = 0.755; back_btn.anchor_right = 0.975; back_btn.anchor_bottom = 0.965
	box.add_child(back_btn)
	_quick_setup()
	var info := _make_btn("i", Color(0.28, 0.42, 0.7), _info, true, 34)
	info.anchor_left = 0.925; info.anchor_top = 0.03; info.anchor_right = 0.982; info.anchor_bottom = 0.13
	box.add_child(info)
	popup = Panel.new()
	popup.anchor_left = 0.17; popup.anchor_top = 0.05; popup.anchor_right = 0.83; popup.anchor_bottom = 0.74
	popup.add_theme_stylebox_override("panel", _sb(Color(0.11, 0.14, 0.21, 0.97), Color(0.82, 0.86, 0.95), 4, 18))
	popup.visible = false
	box.add_child(popup)
	var pv := VBoxContainer.new()
	pv.set_anchors_preset(Control.PRESET_FULL_RECT)
	pv.offset_left = 16; pv.offset_top = 12; pv.offset_right = -16; pv.offset_bottom = -12
	pv.add_theme_constant_override("separation", 10)
	popup.add_child(pv)
	pop_head = HBoxContainer.new()
	pop_head.add_theme_constant_override("separation", 8)
	pv.add_child(pop_head)
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	pv.add_child(sc)
	pop_list = VBoxContainer.new()
	pop_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pop_list.add_theme_constant_override("separation", 6)
	sc.add_child(pop_list)
	# Gen 5-style battle intro (Options: Battle intro).
	fade = ColorRect.new()
	fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fm := ShaderMaterial.new()
	fm.shader = INTRO_SH
	fade.material = fm
	fade.visible = false
	add_child(fade)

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
	enemy_hud.hp = -1.0
	player_hud.hp = -1.0
	if Options.get_value("battle_intro"): await _intro_in()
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
	_menu(false)
	if Options.get_value("battle_intro"): await _intro_out()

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
## Gen 5-style lead-in: two white flashes, then black stripes sweep in.
func _intro_in() -> void:
	busy = true
	fade.visible = true
	var m := fade.material as ShaderMaterial
	m.set_shader_parameter("wipe", 0.0)
	for k in 2:
		m.set_shader_parameter("white", 0.85)
		await get_tree().create_timer(0.09).timeout
		m.set_shader_parameter("white", 0.0)
		await get_tree().create_timer(0.11).timeout
	var tw := create_tween()
	tw.tween_method(func(v: float): m.set_shader_parameter("wipe", v), 0.0, 1.0, 0.55)
	await tw.finished
	await get_tree().create_timer(0.12).timeout

## The stripes open again on the battle.
func _intro_out() -> void:
	var m := fade.material as ShaderMaterial
	var tw := create_tween()
	tw.tween_method(func(v: float): m.set_shader_parameter("wipe", v), 1.0, 0.0, 0.4)
	await tw.finished
	fade.visible = false
	busy = false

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
	_hud_set(enemy_hud, wild)
	if safari:
		player_hud.name.text = "Safari Balls %d" % int(main.survival.bag.get("SAFARI BALL", 0))
		player_hud.lv.text = ""
		player_hud.num.text = ""
		player_hud.bar.visible = false
		return
	_hud_set(player_hud, lead)

func _say(s: String) -> void:
	text.text = s

## Main commands: FIGHT, BAG, POKéMON, RUN (Safari: BALL, BAIT, ROCK, RUN).
func _menu(prompt := true) -> void:
	_close_popup()
	_clear_buttons()
	_place_buttons(false)
	if safari:
		_cmd("BALL", Color(0.85, 0.28, 0.25), _safari_ball)
		_cmd("BAIT", Color(0.88, 0.62, 0.2), _safari_throw.bind(true))
		_cmd("ROCK", Color(0.5, 0.52, 0.56), _safari_throw.bind(false))
		_cmd("RUN", Color(0.28, 0.5, 0.85), _run)
	else:
		_cmd("FIGHT", Color(0.85, 0.28, 0.25), _moves)
		_cmd("BAG", Color(0.88, 0.62, 0.2), _bag)
		_cmd("POKéMON", Color(0.3, 0.68, 0.36), _team)
		_cmd("RUN", Color(0.28, 0.5, 0.85), _run, not ctx.has("boss"))
		if prompt: _say("What will %s do?" % _name(lead))
	_quick_refresh()

## FIGHT: the lead's moves, by type colour, with PP.
func _moves() -> void:
	_close_popup()
	_clear_buttons()
	_place_buttons(true)
	quick.visible = false
	var pp: Dictionary = lead.get("pp", {}) if typeof(lead.get("pp")) == TYPE_DICTIONARY else {}
	var any := false
	for mv in lead.moves: if int(pp.get(mv, 1)) > 0: any = true
	for mv in lead.moves:
		var info := PokemonData.move_info(String(mv))
		var ty := String(info.get("type", "NORMAL")).to_upper()
		var left := int(pp.get(mv, -1))
		var sub := ty + ("   PP %d/%d" % [left, int(info.get("pp", left))] if left >= 0 else "")
		_cmd(String(mv).replace("_", " ").capitalize() + "\n" + sub, TYPE_COL.get(ty, Color(0.5, 0.5, 0.55)), _fight.bind(mv), left != 0 or not any, 22)
	for k in 4 - lead.moves.size(): _cmd("-", Color(0.3, 0.32, 0.38), func(): pass, false)

## BAG: Medicine and Poké Balls pockets.
func _bag(pocket := "med") -> void:
	_open_popup("BAG")
	_tab("Medicine", pocket == "med", _bag.bind("med"))
	_tab("Poké Balls", pocket == "balls", _bag.bind("balls"))
	var bag: Dictionary = main.survival.bag
	var n := 0
	if pocket == "balls":
		for ball in BALLS:
			if int(bag.get(ball, 0)) <= 0: continue
			n += 1
			_row(_item_icon(ball), "%s" % ball.capitalize(), "x%d" % int(bag[ball]), func(): _close_popup(); _ball(ball))
	else:
		for item in bag:
			if not main.menu.ITEM_RULES.has(item) or int(bag[item]) <= 0: continue
			n += 1
			_row(_item_icon(item), String(item).capitalize(), "x%d" % int(bag[item]), _team.bind(item))
	if n == 0: _row(null, "Nothing here.", "", Callable())

## POKéMON: the team. With an item: pick who gets it; else switch.
func _team(item := "") -> void:
	_open_popup("USE %s ON" % item if item != "" else "POKéMON")
	for p in main.party.team:
		var hp := "HP %d/%d" % [p.hp, p.max_hp] + ("  " + String(p.status) if String(p.get("status", "")) != "" else "")
		var label := "%s  Lv%d" % [_name(p), p.level]
		var cb := Callable()
		if item != "": cb = _use_item.bind(item, p)
		elif p == lead: label += "   (in battle)"
		elif p.hp <= 0: label += "   (fainted)"
		else: cb = _switch.bind(p)
		_row(_cropped(front(p.species)), label, hp, cb, float(p.hp) / maxf(1.0, float(p.max_hp)))

func _use_item(item: String, target: Dictionary) -> void:
	var msg: String = main.menu.use_item(target, item)
	if msg.begins_with("It won't"):
		_say(msg)
		return
	_close_popup()
	busy = true
	main.survival.take(item)
	await _pause(msg)
	await _enemy_turn()

## Swap the lead for another; the foe gets a free attack.
func _switch(p: Dictionary) -> void:
	_close_popup()
	busy = true
	var out := BattleEngine.switch_out_message(lead)
	BattleEngine.reset_battle_state(lead)
	await _pause("%s, come back!" % _name(lead) + ("\n" + out if out != "" else ""))
	main.party.team.erase(p)
	main.party.team.push_front(p)
	lead = p
	scene.cam_shot("wide")
	_show_mon("player", lead.species)
	main.cry(lead.species)
	await _pause("Go, %s!" % _name(lead))
	var sm := BattleEngine.switch_in_message(lead, [wild], field)
	var tm := _surge(lead)
	_field_changed()
	if sm != "" or tm != "": await _pause((sm + " " + tm).strip_edges())
	main.party.changed()
	await _enemy_turn()

## Battle info: the field (weather, terrain, turns left), each side's
## stat changes and timed effects, and the lead's moves explained.
const STAGE_NAMES := {"attack": "Attack", "defense": "Defense", "sp_attack": "Sp. Atk", "sp_defense": "Sp. Def",
	"speed": "Speed", "accuracy": "Accuracy", "evasion": "Evasion"}
const EFFECT_NAMES := {"reflect_turns": "Reflect", "light_screen_turns": "Light Screen", "aurora_veil_turns": "Aurora Veil",
	"safeguard_turns": "Safeguard", "mist_turns": "Mist", "taunt_turns": "Taunted", "encore_turns": "Encore",
	"disabled_turns": "A move is disabled", "confuse_turns": "Confused", "trap_turns": "Trapped", "yawn_turns": "Drowsy",
	"wish_turns": "Wish", "future_sight_turns": "Future Sight", "destiny_bond_turns": "Destiny Bond",
	"locked_turns": "Locked into its move", "syrup_turns": "Syrup Bomb", "bide_turns": "Biding"}
static var move_desc := {}

func _info(tab := "field") -> void:
	if move_desc.is_empty() and FileAccess.file_exists("res://data/move_desc.json"):
		move_desc = JSON.parse_string(FileAccess.get_file_as_string("res://data/move_desc.json"))
	_open_popup("BATTLE INFO")
	_tab("Field", tab == "field", _info.bind("field"))
	if not safari: _tab("Moves", tab == "moves", _info.bind("moves"))
	if tab == "moves":
		var pp: Dictionary = lead.get("pp", {}) if typeof(lead.get("pp")) == TYPE_DICTIONARY else {}
		for mv in lead.moves:
			var m := PokemonData.move_info(String(mv))
			var bits := [String(m.get("type", "?")), String(m.get("category", "")).capitalize()]
			if int(m.get("power", 0)) > 1: bits.append("Power %d" % int(m.power))
			bits.append("Accuracy %s" % (str(int(m.accuracy)) + "%" if int(m.get("accuracy", 0)) > 0 else "—"))
			if pp.has(mv): bits.append("PP %d/%d" % [int(pp[mv]), int(m.get("pp", 0))])
			_text_row(String(mv).replace("_", " ").capitalize() + "    " + "  ·  ".join(bits),
				String(move_desc.get(String(mv), "")), TYPE_COL.get(String(m.get("type", "")).to_upper(), Color(0.5, 0.5, 0.55)))
		return
	var w := String(field.get("weather", ""))
	var wn: String = {"RAIN": "Rain", "SUN": "Harsh sunlight", "SANDSTORM": "Sandstorm", "HAIL": "Hail", "SNOW": "Snow"}.get(w, "Clear")
	var wt := int(field.get("weather_turns", 0))
	var wdesc: String = {"RAIN": "Water moves +50%, Fire moves -50%. Thunder never misses.",
		"SUN": "Fire moves +50%, Water moves -50%. Solar Beam needs no charge.",
		"SANDSTORM": "Hurts all but Rock, Ground and Steel types each turn. Rock types get +50% Sp. Def.",
		"HAIL": "Hurts all but Ice types each turn.", "SNOW": "Ice types get +50% Defense."}.get(w, "No weather effects.")
	_text_row("Weather: " + wn + ("" if w == "" else ("  (from the sky)" if wt > 50 else "  (%d turn%s left)" % [wt, "" if wt == 1 else "s"])), wdesc, Color(0.3, 0.5, 0.8))
	var tr := String(field.get("terrain", ""))
	if tr != "":
		var tt := int(field.get("terrain_turns", 0))
		var tdesc: String = {"ELECTRIC": "Electric moves +30%.",
			"GRASSY": "Grass moves +20%; Pokémon heal a little each turn.",
			"MISTY": "Dragon moves -50%.",
			"PSYCHIC": "Psychic moves +30%."}.get(tr, "")
		_text_row("Terrain: %s  (%d turn%s left)" % [tr.capitalize(), tt, "" if tt == 1 else "s"], tdesc, TYPE_COL.get({"ELECTRIC": "ELECTRIC", "GRASSY": "GRASS", "MISTY": "FAIRY", "PSYCHIC": "PSYCHIC"}[tr], Color.GRAY))
	else: _text_row("Terrain: None", "", Color(0.4, 0.42, 0.48))
	var sides := [["Wild " + _name(wild), wild]]
	if not safari: sides.append(["Your " + _name(lead), lead])
	for sd in sides:
		var pk: Dictionary = sd[1]
		var lines := []
		var st := String(pk.get("status", ""))
		if st != "": lines.append("Status: " + st.capitalize())
		var stages: Dictionary = pk.get("stages", {}) if typeof(pk.get("stages")) == TYPE_DICTIONARY else {}
		var ch := []
		for k in STAGE_NAMES:
			var v := int(stages.get(k, 0))
			if v != 0: ch.append("%s %s%d" % [STAGE_NAMES[k], "+" if v > 0 else "", v])
		lines.append("Stats: " + (", ".join(ch) if ch else "no changes"))
		var vol: Dictionary = pk.get("volatile", {}) if typeof(pk.get("volatile")) == TYPE_DICTIONARY else {}
		var fx := []
		for k in EFFECT_NAMES:
			var n := int(vol.get(k, 0))
			if n > 0: fx.append("%s (%d turn%s)" % [EFFECT_NAMES[k], n, "" if n == 1 else "s"])
		var flags := {"leech_seed": "Leech Seed", "substitute_hp": "Substitute", "focus_energy": "Focus Energy",
			"cursed": "Cursed", "nightmare": "Nightmare", "attract": "In love", "salt_cure": "Salt Cure",
			"tar_shot": "Tar Shot", "charged": "Charged", "flash_fire": "Flash Fire", "laser_focus": "Laser Focus",
			"mean_look": "Can't escape", "octolock": "Octolocked", "foresight": "Identified", "lock_on": "Locked on"}
		for k in flags:
			if vol.get(k) and not (typeof(vol[k]) in [TYPE_INT, TYPE_FLOAT] and float(vol[k]) <= 0.0): fx.append(flags[k])
		if int(vol.get("perish_count", 0)) > 0: fx.append("Perish count %d" % int(vol.perish_count))
		if fx: lines.append("Effects: " + ", ".join(fx))
		_text_row(String(sd[0]) + "  Lv%d   HP %d/%d" % [pk.level, pk.hp, pk.max_hp], "\n".join(lines), Color(0.3, 0.6, 0.4) if pk == lead else Color(0.7, 0.35, 0.3))

## A list entry with a coloured title and wrapped text under it.
func _text_row(title: String, body: String, col: Color) -> void:
	var pc := PanelContainer.new()
	var sb := _sb(Color(0.18, 0.21, 0.29), col, 0, 12)
	sb.border_width_left = 8
	sb.set_content_margin_all(12)
	pc.add_theme_stylebox_override("panel", sb)
	pop_list.add_child(pc)
	var vb := VBoxContainer.new()
	pc.add_child(vb)
	var t := Label.new()
	t.text = title
	t.add_theme_font_size_override("font_size", 24)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(t)
	if body != "":
		var b := Label.new()
		b.text = body
		b.add_theme_font_size_override("font_size", 21)
		b.add_theme_color_override("font_color", Color(0.82, 0.85, 0.92))
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vb.add_child(b)

## --- UI parts ---------------------------------------------------------

func _sb(bg: Color, border: Color, bw := 3, r := 12) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(r)
	sb.set_content_margin_all(8)
	return sb

func _make_btn(label: String, col: Color, cb: Callable, enabled := true, size := 30) -> Button:
	var b := Button.new()
	b.text = label
	b.add_theme_font_size_override("font_size", size)
	b.add_theme_color_override("font_color", Color.WHITE)
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_pressed_color", Color.WHITE)
	b.add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.4))
	b.add_theme_color_override("font_outline_color", col.darkened(0.6))
	b.add_theme_constant_override("outline_size", 6)
	b.add_theme_stylebox_override("normal", _sb(col, col.lightened(0.35), 3, 14))
	b.add_theme_stylebox_override("hover", _sb(col.lightened(0.1), Color.WHITE, 3, 14))
	b.add_theme_stylebox_override("pressed", _sb(col.darkened(0.2), Color.WHITE, 3, 14))
	b.add_theme_stylebox_override("focus", _sb(Color(0, 0, 0, 0), Color.WHITE, 3, 14))
	b.add_theme_stylebox_override("disabled", _sb(col.darkened(0.55), col.darkened(0.3), 3, 14))
	if size < 26:
		for st in ["normal", "hover", "pressed", "focus", "disabled"]:
			(b.get_theme_stylebox(st) as StyleBoxFlat).set_content_margin_all(3)
	b.disabled = not enabled
	b.pressed.connect(func(): if not busy: cb.call())
	return b

func _cmd(label: String, col: Color, cb: Callable, enabled := true, size := 30) -> void:
	var b := _make_btn(label, col, cb, enabled, size)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.size_flags_vertical = Control.SIZE_EXPAND_FILL
	buttons.add_child(b)

func _clear_buttons() -> void:
	for c in buttons.get_children():
		buttons.remove_child(c)
		c.queue_free()

## Commands sit right of the message; moves take the whole box.
func _place_buttons(wide: bool) -> void:
	buttons.anchor_left = 0.03 if wide else 0.52
	buttons.anchor_right = 0.82 if wide else 0.975
	buttons.anchor_top = 0.755; buttons.anchor_bottom = 0.97
	text.visible = not wide
	back_btn.visible = wide

func _open_popup(title: String) -> void:
	popup.visible = true
	quick.visible = false
	for c in pop_head.get_children(): c.queue_free()
	for c in pop_list.get_children(): c.queue_free()
	var t := Label.new()
	t.text = title
	t.add_theme_font_size_override("font_size", 30)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pop_head.add_child(t)
	pop_back = _make_btn("BACK", Color(0.35, 0.38, 0.45), _menu, true, 24)
	pop_back.custom_minimum_size = Vector2(130, 50)
	pop_head.add_child(pop_back)

func _close_popup() -> void:
	popup.visible = false

func _tab(label: String, on: bool, cb: Callable) -> void:
	var b := _make_btn(label, Color(0.3, 0.45, 0.75) if on else Color(0.24, 0.27, 0.34), cb, true, 24)
	b.custom_minimum_size = Vector2(170, 50)
	pop_head.add_child(b)
	pop_head.move_child(pop_back, -1)

## One list row: icon, name, right text; optional HP fraction bar.
func _row(icon: Texture2D, label: String, right: String, cb: Callable, hp := -1.0) -> void:
	var b := Button.new()
	b.custom_minimum_size = Vector2(0, 74)
	b.disabled = not cb.is_valid()
	b.add_theme_stylebox_override("normal", _sb(Color(0.2, 0.24, 0.32), Color(0.4, 0.45, 0.55), 2, 12))
	b.add_theme_stylebox_override("hover", _sb(Color(0.26, 0.31, 0.42), Color(0.9, 0.92, 1.0), 2, 12))
	b.add_theme_stylebox_override("pressed", _sb(Color(0.3, 0.38, 0.55), Color.WHITE, 2, 12))
	b.add_theme_stylebox_override("disabled", _sb(Color(0.16, 0.18, 0.24), Color(0.28, 0.3, 0.36), 2, 12))
	b.add_theme_stylebox_override("focus", _sb(Color(0, 0, 0, 0), Color.WHITE, 2, 12))
	if cb.is_valid(): b.pressed.connect(func(): if not busy: cb.call())
	pop_list.add_child(b)
	var hb := HBoxContainer.new()
	hb.set_anchors_preset(Control.PRESET_FULL_RECT)
	hb.offset_left = 10; hb.offset_right = -14
	hb.add_theme_constant_override("separation", 14)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(hb)
	var ic := TextureRect.new()
	ic.texture = icon
	ic.custom_minimum_size = Vector2(64, 64)
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(ic)
	var l := Label.new()
	l.text = label
	l.add_theme_font_size_override("font_size", 26)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.size_flags_vertical = Control.SIZE_FILL
	if b.disabled: l.modulate = Color(1, 1, 1, 0.5)
	hb.add_child(l)
	if hp >= 0.0:
		var bar := _hp_bar(Vector2(170, 14))
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		hb.add_child(bar)
		_set_bar(bar, hp)
	var r := Label.new()
	r.text = right
	r.add_theme_font_size_override("font_size", 24)
	r.size_flags_vertical = Control.SIZE_FILL
	r.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	r.custom_minimum_size = Vector2(130, 0)
	r.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(r)

## Art trimmed to its pixels (so list icons fill their box).
static func _cropped(t: Texture2D) -> Texture2D:
	if t == null: return null
	var img := t.get_image()
	if img == null: return t
	if img.is_compressed(): img.decompress()
	var r := img.get_used_rect()
	if r.size.x <= 0: return t
	var a := AtlasTexture.new()
	a.atlas = t if not t is AtlasTexture else (t as AtlasTexture).atlas
	a.region = Rect2(r.position + (Vector2i((t as AtlasTexture).region.position) if t is AtlasTexture else Vector2i.ZERO), r.size)
	return a

static func _item_icon(item: String) -> Texture2D:
	var path := "res://assets/items/%s.png" % item.replace(" ", "_").to_lower()
	return load(path) if ResourceLoader.exists(path) else null

## A name plate with an HP bar (the player's also shows the numbers).
func _hud(at: Vector2, mine: bool) -> Dictionary:
	var p := Panel.new()
	p.anchor_left = at.x; p.anchor_top = at.y
	p.anchor_right = at.x + 0.31; p.anchor_bottom = at.y + (0.17 if mine else 0.125)
	p.add_theme_stylebox_override("panel", _sb(Color(0.97, 0.97, 0.93, 0.92), Color(0.2, 0.22, 0.28), 3, 14))
	box.add_child(p)
	var nm := Label.new()
	nm.position = Vector2(16, 6)
	nm.add_theme_font_size_override("font_size", 28)
	nm.add_theme_color_override("font_color", Color(0.1, 0.1, 0.12))
	p.add_child(nm)
	var lv := Label.new()
	lv.anchor_left = 1.0; lv.anchor_right = 1.0
	lv.offset_left = -130; lv.offset_right = -16; lv.offset_top = 6
	lv.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	lv.add_theme_font_size_override("font_size", 26)
	lv.add_theme_color_override("font_color", Color(0.1, 0.1, 0.12))
	p.add_child(lv)
	var hl := Label.new()
	hl.text = "HP"
	hl.position = Vector2(16, 48)
	hl.add_theme_font_size_override("font_size", 20)
	hl.add_theme_color_override("font_color", Color(0.85, 0.55, 0.1))
	p.add_child(hl)
	var bar := _hp_bar(Vector2(0, 14))
	bar.anchor_right = 1.0
	bar.offset_left = 56; bar.offset_right = -18; bar.offset_top = 56; bar.offset_bottom = 70
	p.add_child(bar)
	var num := Label.new()
	num.anchor_left = 1.0; num.anchor_right = 1.0
	num.offset_left = -200; num.offset_right = -18; num.offset_top = 74
	num.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	num.add_theme_font_size_override("font_size", 24)
	num.add_theme_color_override("font_color", Color(0.1, 0.1, 0.12))
	num.visible = mine
	p.add_child(num)
	return {"panel": p, "name": nm, "lv": lv, "bar": bar, "num": num, "hp": -1.0}

func _hp_bar(sz: Vector2) -> Panel:
	var bg := Panel.new()
	bg.custom_minimum_size = sz
	bg.add_theme_stylebox_override("panel", _sb(Color(0.22, 0.24, 0.28), Color(0.22, 0.24, 0.28), 0, 7))
	var fill := Panel.new()
	fill.name = "fill"
	fill.anchor_bottom = 1.0
	fill.offset_left = 2; fill.offset_top = 2; fill.offset_bottom = -2
	bg.add_child(fill)
	return bg

func _set_bar(bar: Panel, f: float) -> void:
	var fill := bar.get_node("fill") as Panel
	f = clampf(f, 0.0, 1.0)
	fill.anchor_right = f
	fill.offset_right = -2 if f > 0.0 else 0
	var col := Color(0.3, 0.8, 0.35) if f > 0.5 else (Color(0.95, 0.75, 0.15) if f > 0.2 else Color(0.9, 0.25, 0.2))
	fill.add_theme_stylebox_override("panel", _sb(col, col, 0, 5))
	fill.visible = f > 0.0

## Bars slide to the new HP.
func _hud_set(h: Dictionary, p: Dictionary) -> void:
	var f := float(p.hp) / maxf(1.0, float(p.max_hp))
	var from: float = h.hp if float(h.hp) >= 0.0 else f
	h.hp = f
	var st := String(p.get("status", ""))
	h.name.text = _name(p) + ("  " + st.substr(0, 3) if st != "" else "")
	h.lv.text = "Lv%d" % int(p.level)
	h.num.text = "%d / %d" % [p.hp, p.max_hp]
	h.bar.visible = true
	if absf(from - f) < 0.001: _set_bar(h.bar, f)
	else: create_tween().tween_method(func(v: float): _set_bar(h.bar, v), from, f, 0.5)

## --- Quick ball (like Scarlet/Violet): throw the picked ball in one
## tap; arrows pick another ball you carry.
func _quick_setup() -> void:
	quick = Panel.new()
	quick.anchor_left = 0.84; quick.anchor_top = 0.46; quick.anchor_right = 0.985; quick.anchor_bottom = 0.735
	(quick as Panel).add_theme_stylebox_override("panel", _sb(Color(0.11, 0.14, 0.21, 0.9), Color(0.82, 0.86, 0.95), 3, 22))
	box.add_child(quick)
	var throw := Button.new()
	throw.flat = true
	throw.anchor_left = 0.22; throw.anchor_right = 0.78; throw.anchor_top = 0.04; throw.anchor_bottom = 0.72
	throw.pressed.connect(func(): if not busy and not safari: _ball(quick_pick))
	quick.add_child(throw)
	quick_icon = TextureRect.new()
	quick_icon.set_anchors_preset(Control.PRESET_FULL_RECT)
	quick_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	quick_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	quick_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	quick_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	throw.add_child(quick_icon)
	quick_label = Label.new()
	quick_label.anchor_left = 0.0; quick_label.anchor_right = 1.0; quick_label.anchor_top = 0.7; quick_label.anchor_bottom = 0.98
	quick_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	quick_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	quick_label.add_theme_font_size_override("font_size", 20)
	quick_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	quick.add_child(quick_label)
	for d in [-1, 1]:
		var a := Button.new()
		a.text = "◀" if d < 0 else "▶"
		a.flat = true
		a.add_theme_font_size_override("font_size", 30)
		a.anchor_top = 0.1; a.anchor_bottom = 0.7
		a.anchor_left = 0.0 if d < 0 else 0.76
		a.anchor_right = 0.24 if d < 0 else 1.0
		a.pressed.connect(func(): if not busy: _quick_cycle(d))
		quick.add_child(a)

func _quick_balls() -> Array:
	var have := []
	for b in BALLS:
		if b != "SAFARI BALL" and int(main.survival.bag.get(b, 0)) > 0: have.append(b)
	return have

func _quick_cycle(d: int) -> void:
	var have := _quick_balls()
	if have.is_empty(): return
	var i := have.find(quick_pick)
	quick_pick = have[posmod(i + d, have.size())]
	_quick_refresh()

func _quick_refresh() -> void:
	var have := _quick_balls()
	quick.visible = not safari and not have.is_empty() and not popup.visible
	if have.is_empty(): return
	if not quick_pick in have: quick_pick = have[0]
	quick_icon.texture = _item_icon(quick_pick)
	quick_label.text = "%s x%d" % [quick_pick.capitalize().replace(" Ball", ""), int(main.survival.bag.get(quick_pick, 0))]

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
	scene.cam_shot("attack", "enemy")
	await get_tree().create_timer(0.45).timeout
	var hp0 := int(lead.hp)
	var r := BattleEngine.use_move(wild, lead, ai.get("move", "TACKLE"), rng, field)
	if int(lead.hp) < hp0:
		scene.cam_shot("hit", "player")
		scene.hit("player")
	await _pause(String(r.get("message", "")))
	scene.cam_shot("wide")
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
