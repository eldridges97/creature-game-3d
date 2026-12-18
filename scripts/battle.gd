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
var side_tab: Button
var msg_panel: Panel
var status_root: Control
var status_mine := true
var status_pick := 0
var move_card: Control
var move_pick := 0
# Champions-style colours.
const CH_BG := Color(0.2, 0.17, 0.48, 0.9)
const CH_ROW := Color(0.3, 0.26, 0.66, 0.92)
const CH_PILL := Color(0.4, 0.36, 0.86)
const CH_FOE := Color(0.62, 0.14, 0.3)
const CH_LIME := Color(0.82, 0.95, 0.22)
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
	msg_panel = panel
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
	# Side tab: the Champions-style status screen.
	side_tab = _make_btn("I\nN\nF\nO", CH_PILL, func(): _status_screen(false), true, 22)
	side_tab.anchor_left = 0.955; side_tab.anchor_top = 0.14; side_tab.anchor_right = 1.0; side_tab.anchor_bottom = 0.43
	for st in ["normal", "hover", "pressed", "focus", "disabled"]:
		var sb := side_tab.get_theme_stylebox(st) as StyleBoxFlat
		sb.corner_radius_top_right = 0; sb.corner_radius_bottom_right = 0
		sb.set_content_margin_all(2)
	box.add_child(side_tab)
	status_root = Control.new()
	status_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	status_root.visible = false
	box.add_child(status_root)
	move_card = Control.new()
	move_card.set_anchors_preset(Control.PRESET_FULL_RECT)
	move_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	move_card.visible = false
	box.add_child(move_card)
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
	move_card.visible = false
	buttons.visible = true
	player_hud.panel.visible = true
	side_tab.visible = true
	msg_panel.visible = true
	if status_root.visible: _close_status()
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

## FIGHT (Champions-style): move pills on the right with PP and how
## well they hit the foe; the picked move's card on the left (category,
## power, accuracy, what it does). Tap a move to read it, tap again to use.
func _moves(pick := -1) -> void:
	if move_desc.is_empty() and FileAccess.file_exists("res://data/move_desc.json"):
		move_desc = JSON.parse_string(FileAccess.get_file_as_string("res://data/move_desc.json"))
	_close_popup()
	_clear_buttons()
	buttons.visible = false
	text.visible = false
	back_btn.visible = false
	quick.visible = false
	side_tab.visible = false
	msg_panel.visible = false
	player_hud.panel.visible = false
	if pick >= 0: move_pick = pick
	move_pick = clampi(move_pick, 0, maxi(0, lead.moves.size() - 1))
	for c in move_card.get_children(): c.queue_free()
	move_card.visible = true
	move_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pp: Dictionary = lead.get("pp", {}) if typeof(lead.get("pp")) == TYPE_DICTIONARY else {}
	var any := false
	for mv in lead.moves: if int(pp.get(mv, 1)) > 0: any = true
	var foe_types := BattleEngine._battle_types(wild)
	for i in lead.moves.size():
		var mv: String = lead.moves[i]
		var info := PokemonData.move_info(mv)
		var ty := String(info.get("type", "NORMAL")).to_upper()
		var col: Color = TYPE_COL.get(ty, Color(0.5, 0.5, 0.55))
		var left := int(pp.get(mv, -1))
		var usable := left != 0 or not any
		var on: bool = i == move_pick
		var pill := Button.new()
		pill.anchor_left = 0.6 if not on else 0.575; pill.anchor_right = 0.985
		pill.anchor_top = 0.345 + i * 0.118; pill.anchor_bottom = pill.anchor_top + 0.106
		var sb := _sb(CH_LIME if on else CH_BG, Color.WHITE if on else CH_PILL, 3, 30)
		sb.skew = Vector2(0.25, 0)
		for st in ["normal", "hover", "pressed", "focus"]: pill.add_theme_stylebox_override(st, sb)
		pill.add_theme_stylebox_override("disabled", _sb(Color(0.15, 0.13, 0.3, 0.8), CH_PILL.darkened(0.4), 3, 30))
		pill.disabled = not usable
		pill.pressed.connect(func():
			if busy: return
			if move_pick == i: _fight(mv)
			else: _moves(i))
		move_card.add_child(pill)
		var chip := _type_icon(ty)
		chip.anchor_top = 0.1; chip.anchor_bottom = 0.9; chip.anchor_left = 0.03; chip.anchor_right = 0.03
		chip.offset_right = 52
		pill.add_child(chip)
		var dark := Color(0.12, 0.1, 0.25) if on else Color.WHITE
		var nm := _lbl(mv.replace("_", " ").capitalize(), 26, dark)
		nm.position = Vector2(66, 2)
		pill.add_child(nm)
		var eff := ""
		if int(info.get("power", 0)) > 0 or String(info.get("category", "")) != "STATUS":
			var m := BattleEngine.effectiveness(ty, foe_types)
			eff = "No effect" if m == 0.0 else ("Not very effective" if m < 1.0 else ("Effective" if m == 1.0 else ("Super effective" if m < 4.0 else "Extremely effective")))
		if eff != "":
			var el := _lbl("◆ " + eff, 17, dark if on else (Color(1, 0.75, 0.4) if eff.begins_with("Super") or eff.begins_with("Ext") else Color(0.78, 0.8, 0.95)))
			el.position = Vector2(68, 36)
			pill.add_child(el)
		if left >= 0:
			var pl := _lbl("%d/%d" % [left, int(info.get("pp", left))], 22, dark)
			pl.anchor_left = 1.0; pl.anchor_right = 1.0; pl.offset_left = -110; pl.offset_right = -20; pl.offset_top = 14
			pl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			pill.add_child(pl)
	var back := _make_btn("BACK", CH_PILL, _leave_moves, true, 22)
	back.anchor_left = 0.82; back.anchor_right = 0.985; back.anchor_top = 0.82; back.anchor_bottom = 0.9
	if lead.moves.size() > 4: back.visible = false
	move_card.add_child(back)
	# The picked move's card, over the message box.
	if lead.moves.is_empty(): return
	var mv2: String = lead.moves[move_pick]
	var inf := PokemonData.move_info(mv2)
	var card := Panel.new()
	card.add_theme_stylebox_override("panel", _sb(CH_BG, CH_PILL, 3, 16))
	card.anchor_left = 0.01; card.anchor_right = 0.56; card.anchor_top = 0.62; card.anchor_bottom = 0.985
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	move_card.add_child(card)
	var mty := String(inf.get("type", "NORMAL")).to_upper()
	var mi := _type_icon(mty)
	mi.anchor_left = 0.03; mi.anchor_top = 0.44; mi.offset_right = 40; mi.offset_bottom = 40
	card.add_child(mi)
	var mn := _lbl(mv2.replace("_", " ").capitalize() + "   " + mty.capitalize(), 22, Color.WHITE)
	mn.anchor_left = 0.03; mn.anchor_top = 0.44; mn.offset_left = 50; mn.offset_top = 6
	card.add_child(mn)
	var cells := [["Category", String(inf.get("category", "")).capitalize()], ["Power", str(int(inf.power)) if int(inf.get("power", 0)) > 1 else "—"],
		["Accuracy", str(int(inf.accuracy)) if int(inf.get("accuracy", 0)) > 0 else "—"]]
	for k in 3:
		var hd := Panel.new()
		hd.add_theme_stylebox_override("panel", _sb(CH_PILL, CH_PILL, 0, 10))
		hd.anchor_left = 0.02 + k * 0.327; hd.anchor_right = hd.anchor_left + 0.31; hd.anchor_top = 0.06; hd.anchor_bottom = 0.22
		hd.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(hd)
		var hl := _lbl(cells[k][0], 18, Color.WHITE)
		hl.set_anchors_preset(Control.PRESET_FULL_RECT); hl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; hl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		hd.add_child(hl)
		var vl := _lbl(cells[k][1], 24, Color.WHITE)
		vl.anchor_left = hd.anchor_left; vl.anchor_right = hd.anchor_right; vl.anchor_top = 0.23; vl.anchor_bottom = 0.4
		vl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		card.add_child(vl)
	var d := _lbl(String(move_desc.get(mv2, "")) + "\n(Tap the move again to use it.)", 21, Color(0.9, 0.9, 1.0))
	d.anchor_left = 0.03; d.anchor_right = 0.97; d.anchor_top = 0.62; d.anchor_bottom = 0.98
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	card.add_child(d)

func _leave_moves() -> void:
	move_card.visible = false
	player_hud.panel.visible = true
	buttons.visible = true
	_menu()

## The type's round symbol.
func _type_icon(ty: String) -> TextureRect:
	var r := TextureRect.new()
	var path := "res://assets/types/%s.png" % ty.to_lower()
	r.texture = load(path) if ResourceLoader.exists(path) else null
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r

func _lbl(t: String, size: int, col: Color) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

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

const EFFECT_DESC := {"Reflect": "Halves damage from physical moves.", "Light Screen": "Halves damage from special moves.",
	"Aurora Veil": "Halves damage from physical and special moves.", "Safeguard": "Protects from status conditions.",
	"Mist": "Stats can't be lowered by the foe.", "Taunted": "Can only use damaging moves.", "Encore": "Must repeat its last move.",
	"A move is disabled": "One of its moves can't be used.", "Confused": "May hurt itself instead of attacking.",
	"Trapped": "Can't escape and takes damage each turn.", "Drowsy": "Will fall asleep at the end of next turn.",
	"Wish": "Will restore HP soon.", "Future Sight": "A psychic attack will strike soon.", "Destiny Bond": "If it faints, the attacker faints too.",
	"Locked into its move": "Keeps using the same move, then gets confused.", "Syrup Bomb": "Speed drops each turn.",
	"Biding": "Storing energy to strike back.", "Leech Seed": "Loses HP each turn to the seeder.", "Substitute": "A decoy takes the hits.",
	"Focus Energy": "Critical hits are more likely.", "Cursed": "Loses 1/4 of its HP each turn.", "Nightmare": "Loses HP each turn while asleep.",
	"In love": "Often too infatuated to attack.", "Salt Cure": "Loses HP each turn.", "Tar Shot": "Fire moves hit it harder.",
	"Charged": "Its next Electric move is stronger.", "Flash Fire": "Its Fire moves are stronger.", "Laser Focus": "Its next hit will be critical.",
	"Can't escape": "It can't flee or switch out.", "Octolocked": "Can't escape; Defense and Sp. Def drop each turn.",
	"Identified": "Ghost immunities are ignored.", "Locked on": "Its next move will surely hit.",
	"BURN": "Loses HP each turn; physical moves are weaker.", "POISON": "Loses HP each turn.", "TOXIC": "Loses more HP every turn.",
	"PARALYSIS": "Speed is halved and it may not be able to move.", "SLEEP": "Can't move until it wakes up.", "FREEZE": "Can't move until it thaws."}

## The Champions-style status screen (side tab): one Pokémon at a time
## (tabs at the top swap yours and the foe) with HP, types, ability and
## item, stat changes as pips with the multiplier; on the right every
## active status and effect, field ones included, with turns left.
func _status_screen(foe: bool, pick := 0) -> void:
	if busy: return
	status_mine = not foe
	if safari: status_mine = false
	status_pick = pick
	for c in status_root.get_children(): c.queue_free()
	status_root.visible = true
	side_tab.visible = false
	quick.visible = false
	for n in [msg_panel, buttons, text, back_btn]: n.visible = false
	var pk: Dictionary = lead if status_mine else wild
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.02, 0.1, 0.45)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	status_root.add_child(dim)
	# Tabs: yours (purple) and the foe (red).
	for k in 2:
		if k == 0 and safari: continue
		var mine := k == 0
		var p2: Dictionary = lead if mine else wild
		var on := mine == status_mine
		var tb := Button.new()
		tb.anchor_left = 0.25 + k * 0.25; tb.anchor_right = tb.anchor_left + 0.25; tb.anchor_top = 0.015; tb.anchor_bottom = 0.12
		var base := CH_PILL if mine else CH_FOE
		var sb := _sb(base if on else base.darkened(0.45), CH_LIME if on else base.darkened(0.2), 3, 18)
		for st in ["normal", "hover", "pressed", "focus"]: tb.add_theme_stylebox_override(st, sb)
		tb.pressed.connect(_status_screen.bind(not mine))
		status_root.add_child(tb)
		var ic := TextureRect.new()
		ic.texture = _cropped(front(p2.species))
		ic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.set_anchors_preset(Control.PRESET_FULL_RECT)
		ic.offset_top = 6; ic.offset_bottom = -6
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tb.add_child(ic)
	var frame := Panel.new()
	frame.add_theme_stylebox_override("panel", _sb(CH_BG, CH_PILL.darkened(0.2), 3, 18))
	frame.anchor_left = 0.03; frame.anchor_right = 0.97; frame.anchor_top = 0.14; frame.anchor_bottom = 0.86
	status_root.add_child(frame)
	# Left: the card.
	var card := Panel.new()
	card.add_theme_stylebox_override("panel", _sb(CH_ROW, CH_ROW, 0, 12))
	card.anchor_left = 0.2; card.anchor_right = 0.47; card.anchor_top = 0.04; card.anchor_bottom = 0.4
	frame.add_child(card)
	var art := TextureRect.new()
	art.texture = _cropped(front(pk.species))
	art.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.anchor_left = 0.01; art.anchor_right = 0.19; art.anchor_top = 0.06; art.anchor_bottom = 0.38
	frame.add_child(art)
	var nm := _lbl(_name(pk) + "   Lv%d" % int(pk.level), 26, Color.WHITE)
	nm.position = Vector2(14, 6)
	card.add_child(nm)
	var bar := _hp_bar(Vector2(0, 18))
	bar.anchor_right = 0.55; bar.offset_left = 14; bar.offset_top = 46; bar.offset_bottom = 64
	card.add_child(bar)
	_set_bar(bar, float(pk.hp) / maxf(1.0, float(pk.max_hp)))
	var hp := _lbl(("%d/%d" % [pk.hp, pk.max_hp]) if status_mine else ("%d%%" % ceili(100.0 * pk.hp / maxf(1.0, float(pk.max_hp)))), 22, Color.WHITE)
	hp.anchor_left = 0.58; hp.anchor_right = 0.97; hp.offset_top = 40
	hp.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	card.add_child(hp)
	var types := BattleEngine._battle_types(pk)
	for k in types.size():
		var ty := String(types[k]).to_upper()
		var c: Color = TYPE_COL.get(ty, Color.GRAY)
		var chip := Panel.new()
		chip.add_theme_stylebox_override("panel", _sb(c.darkened(0.25), c, 2, 16))
		chip.anchor_left = 0.05 + k * 0.47; chip.anchor_right = chip.anchor_left + 0.43; chip.offset_top = 74; chip.offset_bottom = 108
		card.add_child(chip)
		var ti := _type_icon(ty)
		ti.offset_left = 2; ti.offset_top = 1; ti.offset_right = 34; ti.offset_bottom = 33
		chip.add_child(ti)
		var tl := _lbl(ty, 18, Color.WHITE)
		tl.set_anchors_preset(Control.PRESET_FULL_RECT); tl.offset_left = 30
		tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; tl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		chip.add_child(tl)
	var abil := String(pk.get("ability", ""))
	if abil != "":
		var ab := _lbl("Ability   " + abil.capitalize(), 20, Color.WHITE)
		ab.position = Vector2(16, 114)
		card.add_child(ab)
	var it := String(pk.get("held_item", ""))
	var il := _lbl("Item   " + (it.capitalize() if it != "" else "None"), 20, Color.WHITE)
	il.position = Vector2(16, 142 if abil != "" else 118)
	card.add_child(il)
	# Left: stat changes.
	var stages: Dictionary = pk.get("stages", {}) if typeof(pk.get("stages")) == TYPE_DICTIONARY else {}
	var rows := [["Attack", "attack"], ["Defense", "defense"], ["Sp. Atk", "sp_attack"], ["Sp. Def", "sp_defense"], ["Speed", "speed"], ["", ""], ["Accuracy", "accuracy"], ["Evasiveness", "evasion"]]
	var y := 0.44
	for r in rows:
		if r[0] == "":
			y += 0.025
			continue
		var row := Panel.new()
		row.add_theme_stylebox_override("panel", _sb(CH_ROW, CH_ROW, 0, 6))
		row.anchor_left = 0.02; row.anchor_right = 0.47; row.anchor_top = y; row.anchor_bottom = y + 0.064
		frame.add_child(row)
		var v := int(stages.get(r[1], 0))
		var l := _lbl(r[0], 21, Color.WHITE)
		l.position = Vector2(14, 3)
		row.add_child(l)
		var pips := ""
		for k in 6: pips += ("▲" if v > k else ("▼" if -v > k else "•")) + " "
		var pl := _lbl(pips, 20, Color(0.4, 0.95, 0.75) if v > 0 else (Color(1.0, 0.4, 0.45) if v < 0 else Color(0.75, 0.75, 0.9)))
		pl.anchor_left = 0.36; pl.offset_top = 3
		row.add_child(pl)
		var acc: bool = r[1] in ["accuracy", "evasion"]
		var mult := (3.0 + maxi(v, 0)) / (3.0 - mini(v, 0)) if acc else (2.0 + maxi(v, 0)) / (2.0 - mini(v, 0))
		var ml := _lbl("×%.1f" % mult if mult >= 1.0 else "×%.2f" % mult, 20, Color(0.55, 0.95, 1.0) if v != 0 else Color.WHITE)
		ml.anchor_left = 1.0; ml.anchor_right = 1.0; ml.offset_left = -100; ml.offset_right = -14; ml.offset_top = 3
		ml.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(ml)
		y += 0.07
	# Right: active statuses and effects, with turns left.
	var hd := Panel.new()
	hd.add_theme_stylebox_override("panel", _sb(CH_PILL, CH_PILL, 0, 16))
	hd.anchor_left = 0.5; hd.anchor_right = 0.97; hd.anchor_top = 0.04; hd.anchor_bottom = 0.12
	frame.add_child(hd)
	var hl := _lbl("Active Statuses & Effects", 22, Color.WHITE)
	hl.set_anchors_preset(Control.PRESET_FULL_RECT); hl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; hl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hd.add_child(hl)
	var fx := _effects(pk)
	var list := Panel.new()
	list.add_theme_stylebox_override("panel", _sb(Color(0.13, 0.1, 0.32, 0.8), Color(0, 0, 0, 0), 0, 10))
	list.anchor_left = 0.5; list.anchor_right = 0.97; list.anchor_top = 0.14; list.anchor_bottom = 0.66
	frame.add_child(list)
	if fx.is_empty():
		var none := _lbl("None", 24, Color.WHITE)
		none.set_anchors_preset(Control.PRESET_FULL_RECT); none.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; none.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		list.add_child(none)
	status_pick = clampi(status_pick, 0, maxi(0, fx.size() - 1))
	for k in mini(fx.size(), 6):
		var e: Array = fx[k]
		var on := k == status_pick
		var rb := Button.new()
		var sb := _sb(CH_LIME if on else CH_ROW, CH_LIME if on else CH_ROW, 0, 8)
		for st in ["normal", "hover", "pressed", "focus"]: rb.add_theme_stylebox_override(st, sb)
		rb.anchor_left = 0.02; rb.anchor_right = 0.98; rb.anchor_top = 0.03 + k * 0.16; rb.anchor_bottom = rb.anchor_top + 0.14
		rb.pressed.connect(_status_screen.bind(not status_mine, k))
		list.add_child(rb)
		var dark := Color(0.12, 0.1, 0.25) if on else Color.WHITE
		var el := _lbl(String(e[0]), 22, dark)
		el.position = Vector2(16, 4)
		rb.add_child(el)
		if String(e[1]) != "":
			var tlab := _lbl("◷  " + String(e[1]), 21, dark)
			tlab.anchor_left = 1.0; tlab.anchor_right = 1.0; tlab.offset_left = -190; tlab.offset_right = -16; tlab.offset_top = 4
			tlab.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			rb.add_child(tlab)
	var desc := _lbl(String(fx[status_pick][2]) if not fx.is_empty() else "", 21, Color(0.92, 0.92, 1.0))
	desc.anchor_left = 0.51; desc.anchor_right = 0.96; desc.anchor_top = 0.7; desc.anchor_bottom = 0.97
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	frame.add_child(desc)
	var line := ColorRect.new()
	line.color = Color(1, 1, 1, 0.35)
	line.anchor_left = 0.5; line.anchor_right = 0.97; line.anchor_top = 0.68; line.anchor_bottom = 0.68; line.offset_bottom = 2
	frame.add_child(line)
	var back := _make_btn("BACK", CH_PILL, _close_status, true, 24)
	back.anchor_left = 0.78; back.anchor_right = 0.97; back.anchor_top = 0.875; back.anchor_bottom = 0.965
	status_root.add_child(back)

func _close_status() -> void:
	status_root.visible = false
	side_tab.visible = true
	msg_panel.visible = true
	buttons.visible = true
	_place_buttons(false)
	_quick_refresh()

## Everything active for one Pokémon: [name, turns text, description].
func _effects(pk: Dictionary) -> Array:
	var out := []
	var w := String(field.get("weather", ""))
	if w != "":
		var wt := int(field.get("weather_turns", 0))
		out.append([{"RAIN": "Rain", "SUN": "Harsh sunlight", "SANDSTORM": "Sandstorm", "HAIL": "Hail", "SNOW": "Snow"}.get(w, w.capitalize()),
			"Sky" if wt > 50 else "%d/5" % wt,
			{"RAIN": "Boosts Water moves by 50% and weakens Fire moves by 50%. Thunder never misses.",
			"SUN": "Boosts Fire moves by 50% and weakens Water moves by 50%. Solar Beam needs no charge.",
			"SANDSTORM": "Hurts all but Rock, Ground and Steel types each turn. Rock types get 50% more Sp. Def.",
			"HAIL": "Hurts all but Ice types each turn.", "SNOW": "Ice types get 50% more Defense."}.get(w, "")])
	var tr := String(field.get("terrain", ""))
	if tr != "":
		out.append([tr.capitalize() + " Terrain", "%d/5" % int(field.get("terrain_turns", 0)),
			{"ELECTRIC": "Boosts Electric moves by 30%.", "GRASSY": "Boosts Grass moves by 20%; Pokémon heal a little each turn.",
			"MISTY": "Weakens Dragon moves by 50%.", "PSYCHIC": "Boosts Psychic moves by 30%."}.get(tr, "")])
	var st := String(pk.get("status", ""))
	if st != "": out.append([{"BURN": "Burned", "POISON": "Poisoned", "TOXIC": "Badly poisoned", "PARALYSIS": "Paralyzed", "SLEEP": "Asleep", "FREEZE": "Frozen"}.get(st, st.capitalize()), "", EFFECT_DESC.get(st, "")])
	var vol: Dictionary = pk.get("volatile", {}) if typeof(pk.get("volatile")) == TYPE_DICTIONARY else {}
	for k in EFFECT_NAMES:
		var n := int(vol.get(k, 0))
		if n > 0:
			var nm: String = EFFECT_NAMES[k]
			out.append([nm, "%d turn%s" % [n, "" if n == 1 else "s"], EFFECT_DESC.get(nm, "")])
	var flags := {"leech_seed": "Leech Seed", "substitute_hp": "Substitute", "focus_energy": "Focus Energy",
		"cursed": "Cursed", "nightmare": "Nightmare", "attract": "In love", "salt_cure": "Salt Cure",
		"tar_shot": "Tar Shot", "charged": "Charged", "flash_fire": "Flash Fire", "laser_focus": "Laser Focus",
		"mean_look": "Can't escape", "octolock": "Octolocked", "foresight": "Identified", "lock_on": "Locked on"}
	for k in flags:
		if vol.get(k) and not (typeof(vol[k]) in [TYPE_INT, TYPE_FLOAT] and float(vol[k]) <= 0.0):
			out.append([flags[k], "", EFFECT_DESC.get(flags[k], "")])
	if int(vol.get("perish_count", 0)) > 0:
		out.append(["Perish Song", "%d" % int(vol.perish_count), "Faints when the count reaches 0."])
	return out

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
	move_card.visible = false
	side_tab.visible = true
	msg_panel.visible = true
	player_hud.panel.visible = true
	buttons.visible = true
	_place_buttons(false)
	_clear_buttons()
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
