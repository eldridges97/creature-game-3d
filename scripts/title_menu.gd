class_name TitleMenu
extends CanvasLayer
## Main menu: Continue, Worlds (5 save slots), Options, Quit. A slot's New
## World page has a name, a seed and a difficulty; Custom opens the full
## list of world settings (WorldSettings).

signal play(slot: int)
signal new_world(slot: int, settings: Dictionary, seed: int)
signal open_options

const GOLD := Color(1.0, 0.92, 0.66)
const DIFF := {
	"easy": "Lower wild levels, easier catches, more EXP.",
	"normal": "The game as it is meant to be played.",
	"hard": "Tougher wild Pokémon, harder catches, less EXP.",
	"custom": "Pick every setting yourself.",
}

var pages := {}
var target := 1                  # slot the New World page fills
var name_edit: LineEdit
var seed_edit: LineEdit
var diff := "normal"
var diff_btns := {}
var diff_help: Label
var custom := {}                 # settings on the Custom page
var type_checks := {}
var first_pick: OptionButton
var note: Label
var armed := -1                  # slot whose Delete was pressed once
var splash: Splash              # covers the menu until its island is built

func _ready() -> void:
	layer = 30
	# Darker on the left, where the buttons sit.
	var g := Gradient.new()
	g.set_color(0, Color(0.03, 0.05, 0.09, 0.62))
	g.set_color(1, Color(0.03, 0.05, 0.09, 0.12))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.width = 64
	gt.height = 4
	var shade := TextureRect.new()
	shade.texture = gt
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	show_page("main")
	splash = Splash.new()
	add_child(splash)
	# Title look check: PW3D_TITLESHOT = png path (page via PW3D_TITLEPAGE).
	if OS.get_environment("PW3D_TITLESHOT") != "":
		splash.queue_free()
		splash = null
		if OS.get_environment("PW3D_TITLEPAGE") != "": show_page(OS.get_environment("PW3D_TITLEPAGE"))
		for f in 90: await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png(OS.get_environment("PW3D_TITLESHOT"))
		get_tree().quit()

## The live island is ready: finish the bar, hold a moment, fade the splash.
func reveal() -> void:
	if splash == null: return
	splash.progress = 1.0
	var s := splash
	splash = null
	var tw := create_tween()
	tw.tween_interval(maxf(0.6, 2.5 - s.t))
	tw.tween_property(s, "modulate:a", 0.0, 1.2)
	tw.tween_callback(s.queue_free)

# ---------------------------------------------------------------- bits

func _label(text: String, size: int, col := Color.WHITE, outline := 6) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0.05, 0.07, 0.1))
	l.add_theme_constant_override("outline_size", outline)
	return l

func _button(text: String, w := 420, h := 74, fs := 32) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(w, h)
	b.add_theme_font_size_override("font_size", fs)
	return b

func _panel(alpha := 0.86) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UIStyle.sb(Color(UIStyle.BG, alpha), UIStyle.PILL.darkened(0.15), 3, 18, 16))
	return p

func _page(title: String) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 40; v.offset_right = -40; v.offset_top = 18; v.offset_bottom = -18
	v.add_theme_constant_override("separation", 12)
	v.add_child(_label(title, 48, Color(1.0, 0.96, 0.84), 12))
	return v

func _bar(v: VBoxContainer, back_to: String) -> HBoxContainer:
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 20)
	v.add_child(bar)
	var back := _button("Back", 200)
	back.pressed.connect(func(): show_page(back_to))
	bar.add_child(back)
	return bar

func show_page(n: String) -> void:
	for k in pages: pages[k].queue_free()
	pages.clear()
	var p: Control = call("_page_" + n)
	pages[n] = p
	add_child(p)
	if splash != null: move_child(splash, -1)

# ---------------------------------------------------------------- main

func _page_main() -> Control:
	var page := Control.new()
	page.set_anchors_preset(Control.PRESET_FULL_RECT)
	var col := VBoxContainer.new()
	col.position = Vector2(80, 60)
	col.add_theme_constant_override("separation", 16)
	page.add_child(col)
	col.add_child(_label("Creature Game 3D", 72, Color(1.0, 0.96, 0.84), 14))
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 30)
	col.add_child(gap)
	var last := SaveGame.last_slot()
	if last > 0:
		var cont := _button("Continue")
		cont.pressed.connect(func(): play.emit(last))
		col.add_child(cont)
		col.add_child(_label("   " + _line(SaveGame.peek(last), last), 22, Color(0.8, 0.86, 0.92), 5))
	var w := _button("Worlds")
	w.pressed.connect(func(): show_page("slots"))
	col.add_child(w)
	var op := _button("Options")
	op.pressed.connect(func(): open_options.emit())
	col.add_child(op)
	if not OS.has_feature("mobile"):
		var q := _button("Quit")
		q.pressed.connect(func(): get_tree().quit())
		col.add_child(q)
	return page

func _line(s: Dictionary, i: int) -> String:
	var nm := String(s.get("name", ""))
	return "%s · %s · %s day %d · %s Lv %d" % [nm if nm != "" else "World %d" % i, s.get("island", "?"),
		s.get("season", ""), int(s.get("day", 1)), s.get("lead", "?"), int(s.get("lv", 0))]

# ---------------------------------------------------------------- slots

func _page_slots() -> Control:
	var v := _page("Worlds")
	for i in range(1, SaveGame.SLOTS + 1):
		var s := SaveGame.peek(i)
		var p := _panel()
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		p.add_child(row)
		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(info)
		if s.is_empty():
			info.add_child(_label("Slot %d  ·  Empty" % i, 26, Color(0.75, 0.8, 0.86), 4))
			var nb := _button("New World", 240, 56, 26)
			nb.pressed.connect(func(): _new(i))
			row.add_child(nb)
		else:
			info.add_child(_label(_line(s, i), 24, Color.WHITE, 4))
			info.add_child(_label("Seed %d · %s" % [int(s.seed), WorldSettings.tags(s.world)], 19, Color(0.72, 0.78, 0.86), 3))
			var del := _button("Sure?" if armed == i else "Delete", 150, 56, 24)
			del.pressed.connect(func():
				if armed == i:
					SaveGame.wipe(i)
					armed = -1
				else: armed = i
				show_page("slots"))
			row.add_child(del)
			var pb := _button("Play", 160, 56, 26)
			pb.pressed.connect(func(): play.emit(i))
			row.add_child(pb)
		v.add_child(p)
	var fill := Control.new()
	fill.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(fill)
	_bar(v, "main")
	return v

# ---------------------------------------------------------------- new world

func _new(i: int) -> void:
	target = i
	diff = "normal"
	custom = WorldSettings.make("normal")
	custom["_seed"] = ""
	show_page("new")

func _page_new() -> Control:
	var v := _page("New World  ·  Slot %d" % target)
	var p := _panel()
	p.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(p)
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 30)
	g.add_theme_constant_override("v_separation", 22)
	p.add_child(g)
	g.add_child(_label("Name", 28, Color.WHITE, 4))
	name_edit = LineEdit.new()
	name_edit.text = String(custom.get("name", ""))
	name_edit.placeholder_text = "World %d" % target
	name_edit.custom_minimum_size = Vector2(520, 58)
	name_edit.add_theme_font_size_override("font_size", 26)
	name_edit.max_length = 24
	g.add_child(name_edit)
	g.add_child(_label("Seed", 28, Color.WHITE, 4))
	var sr := HBoxContainer.new()
	seed_edit = LineEdit.new()
	seed_edit.text = String(custom.get("_seed", ""))
	seed_edit.placeholder_text = "random"
	seed_edit.custom_minimum_size = Vector2(200, 58)
	seed_edit.add_theme_font_size_override("font_size", 26)
	seed_edit.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER
	sr.add_child(seed_edit)
	var dice := _button("Roll", 100, 58, 24)
	dice.pressed.connect(func(): seed_edit.text = str(randi() % 100000))
	sr.add_child(dice)
	g.add_child(sr)
	g.add_child(_label("Difficulty", 28, Color.WHITE, 4))
	var dv := VBoxContainer.new()
	var dr := HBoxContainer.new()
	dr.add_theme_constant_override("separation", 10)
	dv.add_child(dr)
	diff_btns.clear()
	for d in DIFF:
		var b := _button(String(d).capitalize(), 170, 62, 26)
		b.toggle_mode = true
		b.button_pressed = d == diff
		b.pressed.connect(func(): _pick_diff(d))
		diff_btns[d] = b
		dr.add_child(b)
	diff_help = _label(DIFF[diff], 21, Color(0.75, 0.82, 0.9), 3)
	dv.add_child(diff_help)
	g.add_child(dv)
	var bar := _bar(v, "slots")
	note = _label("", 22, Color(1.0, 0.75, 0.55), 5)
	note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bar.add_child(note)
	if diff == "custom":
		var edit := _button("Edit Custom", 240)
		edit.pressed.connect(func(): _keep_name(); show_page("custom"))
		bar.add_child(edit)
	var go := _button("Create World", 300)
	go.pressed.connect(_create)
	bar.add_child(go)
	return v

## The New World page's fields survive a trip to the Custom page.
func _keep_name() -> void:
	if not is_instance_valid(name_edit) or not name_edit.is_inside_tree(): return
	custom["name"] = name_edit.text.strip_edges()
	custom["_seed"] = seed_edit.text

func _pick_diff(d: String) -> void:
	_keep_name()
	if d == "custom":
		if diff != "custom":
			var keep := {"name": custom.get("name", ""), "_seed": custom.get("_seed", "")}
			custom = WorldSettings.make(diff)
			custom.merge(keep, true)
		diff = "custom"
		show_page("custom")
		return
	diff = d
	for k in diff_btns: diff_btns[k].button_pressed = k == d
	diff_help.text = DIFF[d]

func _create() -> void:
	_keep_name()
	var s: Dictionary = custom.duplicate(true) if diff == "custom" else WorldSettings.make(diff)
	s.name = custom.get("name", "")
	s.difficulty = diff
	var sd := String(custom.get("_seed", "")).strip_edges()
	s.erase("_seed")
	if diff == "custom" and (s.types as Array).is_empty():
		note.text = "Pick at least one island type."
		return
	if (s.types as Array).size() == IslandGen.TYPES.size(): s.types = []
	if s.first_type != "" and not (s.types as Array).is_empty() and not s.first_type in s.types: s.first_type = ""
	new_world.emit(target, s, int(sd) if sd.is_valid_int() else randi() % 100000)

# ---------------------------------------------------------------- custom

func _page_custom() -> Control:
	var v := _page("Custom World")
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(sc)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 10)
	sc.add_child(list)
	if (custom.types as Array).is_empty(): custom.types = IslandGen.TYPES.duplicate()

	_head(list, "World")
	_choice(list, "World size", "How many islands there are", "size", [["Small (3x3)", 1], ["Medium (5x5)", 2], ["Large (9x9)", 4], ["Endless", 0]])
	first_pick = OptionButton.new()
	first_pick.add_theme_font_size_override("font_size", 24)
	first_pick.get_popup().add_theme_font_size_override("font_size", 24)
	first_pick.item_selected.connect(func(i: int): custom.first_type = _first_items()[i][1])
	_fill_first()
	_row(list, "First island", "The island you start on", first_pick)
	_types(list)
	_toggle(list, "Structures", "Unown ruins and the legendary birds' landmarks", "structures")
	_choice(list, "Weather", "How often weather comes", "weather", [["Normal", "normal"], ["Less", "less"], ["Off", "off"]])
	_choice(list, "Seasons", "A fixed season keeps away the birds of other seasons", "seasons",
		[["12 days each", "cycle"], ["24 days each", "long"], ["Always spring", "spring"], ["Always summer", "summer"], ["Always autumn", "autumn"], ["Always winter", "winter"]])

	_head(list, "Pokémon")
	_toggle(list, "Legendaries", "Roaming legends, the birds, Regigigas", "legendaries")
	_choice(list, "Wild Pokémon", "How many roam at once", "spawns", [["Few", 0.5], ["Normal", 1.0], ["Many", 1.6]])
	_toggle(list, "Randomized", "Every wild species is swapped for another, the same way all world", "random_wild")
	_choice(list, "Shiny odds", "Chance a wild Pokémon is shiny", "shiny", [["1 in 4096", 4096], ["1 in 512", 512], ["1 in 256", 256], ["1 in 64", 64], ["1 in 16", 16]])
	_choice(list, "Wild levels", "Multiplier on wild levels", "wild_level", _rates([0.5, 0.75, 0.8, 1.0, 1.25, 1.5, 2.0]))
	_choice(list, "Catch rate", "Multiplier on catch chance", "catch", _rates([0.5, 0.75, 1.0, 1.5, 2.0, 3.0]))
	_choice(list, "EXP rate", "Multiplier on EXP from battles", "exp", _rates([0.5, 0.75, 1.0, 1.5, 2.0, 3.0]))

	_head(list, "Rules")
	_toggle(list, "Nuzlocke", "Catch only the first wild Pokémon on each island. Fainted Pokémon are gone for good", "nuzlocke")
	_toggle(list, "Hardcore", "If your whole team faints, the world is deleted", "hardcore")

	var bar := _bar(v, "new")
	note = _label("", 22, Color(1.0, 0.75, 0.55), 5)
	note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bar.add_child(note)
	var go := _button("Create World", 300)
	go.pressed.connect(_create)
	bar.add_child(go)
	return v

func _rates(a: Array) -> Array:
	return a.map(func(x): return ["x%s" % x, x])

func _first_items() -> Array:
	var items := [["Random", ""]]
	for t: String in custom.types: items.append([_tname(t), t])
	return items

func _fill_first() -> void:
	if not custom.first_type in custom.types: custom.first_type = ""
	var items := _first_items()
	first_pick.clear()
	for it in items: first_pick.add_item(String(it[0]))
	first_pick.selected = maxi(0, items.map(func(it): return it[1]).find(custom.first_type))

func _tname(t: String) -> String:
	return t.replace("+", " + ").capitalize()

func _head(list: VBoxContainer, t: String) -> void:
	list.add_child(_label(t, 34, GOLD, 6))

func _row(list: VBoxContainer, title: String, help: String, ctl: Control) -> void:
	var p := _panel(0.8)
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", 16)
	p.add_child(r)
	var lb := VBoxContainer.new()
	lb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lb.add_child(_label(title, 26, Color.WHITE, 4))
	var h := _label(help, 18, Color(0.7, 0.76, 0.84), 3)
	h.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lb.add_child(h)
	r.add_child(lb)
	ctl.custom_minimum_size = Vector2(maxf(ctl.custom_minimum_size.x, 280), 56)
	ctl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	r.add_child(ctl)
	list.add_child(p)

func _choice(list: VBoxContainer, title: String, help: String, key: String, items: Array) -> void:
	var o := OptionButton.new()
	o.add_theme_font_size_override("font_size", 24)
	o.get_popup().add_theme_font_size_override("font_size", 26)
	for it in items: o.add_item(String(it[0]))
	o.selected = maxi(0, items.map(func(it): return it[1]).find(custom.get(key)))
	o.item_selected.connect(func(i: int): custom[key] = items[i][1])
	_row(list, title, help, o)

func _toggle(list: VBoxContainer, title: String, help: String, key: String) -> void:
	var c := CheckButton.new()
	c.button_pressed = bool(custom.get(key))
	c.text = "On" if c.button_pressed else "Off"
	c.add_theme_font_size_override("font_size", 24)
	c.toggled.connect(func(on: bool):
		custom[key] = on
		c.text = "On" if on else "Off")
	_row(list, title, help, c)

## The island types the world may roll, as a grid of checkboxes.
func _types(list: VBoxContainer) -> void:
	var p := _panel(0.8)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	p.add_child(v)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	var lb := VBoxContainer.new()
	lb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lb.add_child(_label("Island types", 26, Color.WHITE, 4))
	lb.add_child(_label("Only the ticked types generate", 18, Color(0.7, 0.76, 0.84), 3))
	top.add_child(lb)
	for a in [["All", true], ["None", false]]:
		var b := _button(a[0], 110, 52, 22)
		b.pressed.connect(func():
			for t in type_checks: type_checks[t].set_pressed_no_signal(a[1])
			_types_changed())
		top.add_child(b)
	v.add_child(top)
	var g := GridContainer.new()
	g.columns = 3
	g.add_theme_constant_override("h_separation", 18)
	v.add_child(g)
	type_checks.clear()
	for t: String in IslandGen.TYPES:
		var c := CheckBox.new()
		c.text = _tname(t)
		c.add_theme_font_size_override("font_size", 21)
		c.custom_minimum_size = Vector2(370, 44)
		c.button_pressed = t in custom.types
		c.toggled.connect(func(_on: bool): _types_changed())
		type_checks[t] = c
		g.add_child(c)
	list.add_child(p)

func _types_changed() -> void:
	custom.types = IslandGen.TYPES.filter(func(t): return type_checks[t].button_pressed)
	_fill_first()
