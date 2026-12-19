class_name UIStyle
extends RefCounted
## The game's one menu look (from the battle screens, Champions-style):
## deep purple translucent panels, lighter purple rows and pills, lime for
## what's picked. theme() is set on the window, so every menu gets it.

const BG := Color(0.2, 0.17, 0.48, 0.92)
const ROW := Color(0.3, 0.26, 0.66, 0.92)
const PILL := Color(0.4, 0.36, 0.86)
const FOE := Color(0.62, 0.14, 0.3)
const LIME := Color(0.82, 0.95, 0.22)
const INK := Color(0.12, 0.1, 0.25)
const DIM := Color(0.06, 0.04, 0.16, 0.6)
const TYPE_COL := {"NORMAL": Color(0.62, 0.6, 0.5), "FIRE": Color(0.9, 0.42, 0.2), "WATER": Color(0.3, 0.52, 0.9),
	"GRASS": Color(0.4, 0.7, 0.3), "ELECTRIC": Color(0.9, 0.75, 0.15), "ICE": Color(0.45, 0.78, 0.82),
	"FIGHTING": Color(0.72, 0.24, 0.2), "POISON": Color(0.6, 0.3, 0.62), "GROUND": Color(0.78, 0.65, 0.35),
	"FLYING": Color(0.6, 0.55, 0.9), "PSYCHIC": Color(0.92, 0.35, 0.5), "BUG": Color(0.6, 0.68, 0.15),
	"ROCK": Color(0.68, 0.6, 0.3), "GHOST": Color(0.42, 0.35, 0.6), "DRAGON": Color(0.42, 0.25, 0.9),
	"DARK": Color(0.38, 0.3, 0.26), "STEEL": Color(0.62, 0.64, 0.72), "FAIRY": Color(0.88, 0.55, 0.72)}

static var _theme: Theme

static func sb(bg: Color, border := Color(0, 0, 0, 0), bw := 0, r := 12, margin := 8) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_corner_radius_all(r)
	s.set_content_margin_all(margin)
	s.anti_aliasing = true
	return s

static func theme() -> Theme:
	if _theme != null: return _theme
	var t := Theme.new()
	t.default_font_size = 24
	# Buttons: purple pills, lime when pressed/hovered.
	for cls in ["Button", "OptionButton", "CheckButton", "CheckBox", "MenuButton"]:
		t.set_stylebox("normal", cls, sb(PILL, PILL.lightened(0.25), 2, 16, 10))
		t.set_stylebox("hover", cls, sb(PILL.lightened(0.12), LIME, 2, 16, 10))
		t.set_stylebox("pressed", cls, sb(LIME, Color.WHITE, 2, 16, 10))
		t.set_stylebox("hover_pressed", cls, sb(LIME, Color.WHITE, 2, 16, 10))
		t.set_stylebox("focus", cls, sb(Color(0, 0, 0, 0), LIME, 3, 16, 10))
		t.set_stylebox("disabled", cls, sb(BG.darkened(0.3), PILL.darkened(0.4), 2, 16, 10))
		t.set_color("font_color", cls, Color.WHITE)
		t.set_color("font_hover_color", cls, Color.WHITE)
		t.set_color("font_pressed_color", cls, INK)
		t.set_color("font_hover_pressed_color", cls, INK)
		t.set_color("font_focus_color", cls, Color.WHITE)
		t.set_color("font_disabled_color", cls, Color(1, 1, 1, 0.35))
	t.set_color("font_color", "Label", Color.WHITE)
	for cls in ["Panel", "PanelContainer"]:
		t.set_stylebox("panel", cls, sb(BG, PILL.darkened(0.15), 3, 18, 14))
	# Tabs: lime for the open one.
	t.set_stylebox("tab_selected", "TabContainer", sb(LIME, LIME, 0, 14, 12))
	t.set_stylebox("tab_unselected", "TabContainer", sb(ROW, ROW, 0, 14, 12))
	t.set_stylebox("tab_hovered", "TabContainer", sb(PILL.lightened(0.1), PILL, 0, 14, 12))
	t.set_stylebox("tab_disabled", "TabContainer", sb(BG, BG, 0, 14, 12))
	t.set_stylebox("tab_focus", "TabContainer", sb(Color(0, 0, 0, 0), Color.WHITE, 2, 14, 12))
	t.set_stylebox("panel", "TabContainer", sb(BG, PILL.darkened(0.15), 3, 18, 14))
	t.set_stylebox("tabbar_background", "TabContainer", StyleBoxEmpty.new())
	t.set_color("font_selected_color", "TabContainer", INK)
	t.set_color("font_unselected_color", "TabContainer", Color.WHITE)
	t.set_color("font_hovered_color", "TabContainer", Color.WHITE)
	t.set_constant("side_margin", "TabContainer", 6)
	t.set_constant("tab_separation", "TabBar", 6)
	t.set_stylebox("tab_selected", "TabBar", sb(LIME, LIME, 0, 14, 12))
	t.set_stylebox("tab_unselected", "TabBar", sb(ROW, ROW, 0, 14, 12))
	t.set_stylebox("tab_hovered", "TabBar", sb(PILL.lightened(0.1), PILL, 0, 14, 12))
	t.set_color("font_selected_color", "TabBar", INK)
	t.set_color("font_unselected_color", "TabBar", Color.WHITE)
	# Text fields and lists.
	t.set_stylebox("normal", "LineEdit", sb(Color(0.13, 0.1, 0.32, 0.95), PILL, 2, 12, 10))
	t.set_stylebox("focus", "LineEdit", sb(Color(0.13, 0.1, 0.32, 0.95), LIME, 2, 12, 10))
	t.set_color("font_color", "LineEdit", Color.WHITE)
	t.set_stylebox("panel", "PopupMenu", sb(BG, PILL, 2, 12, 8))
	t.set_stylebox("hover", "PopupMenu", sb(LIME, LIME, 0, 8, 6))
	t.set_color("font_color", "PopupMenu", Color.WHITE)
	t.set_color("font_hover_color", "PopupMenu", INK)
	t.set_stylebox("panel", "PopupPanel", sb(BG, PILL, 2, 12, 8))
	# Scrollbars: slim lime grabber.
	for cls in ["VScrollBar", "HScrollBar"]:
		t.set_stylebox("scroll", cls, sb(Color(0.1, 0.08, 0.26, 0.6), Color(0, 0, 0, 0), 0, 6, 3))
		t.set_stylebox("grabber", cls, sb(PILL.lightened(0.2), Color(0, 0, 0, 0), 0, 6, 3))
		t.set_stylebox("grabber_highlight", cls, sb(LIME, Color(0, 0, 0, 0), 0, 6, 3))
		t.set_stylebox("grabber_pressed", cls, sb(LIME, Color(0, 0, 0, 0), 0, 6, 3))
	t.set_stylebox("background", "ProgressBar", sb(Color(0.13, 0.1, 0.3), Color(0, 0, 0, 0), 0, 8, 0))
	t.set_stylebox("fill", "ProgressBar", sb(LIME, Color(0, 0, 0, 0), 0, 8, 0))
	t.set_stylebox("slider", "HSlider", sb(Color(0.13, 0.1, 0.3), Color(0, 0, 0, 0), 0, 6, 4))
	_theme = t
	return t

## A row card (lighter purple), optionally picked (lime).
static func card(picked := false) -> StyleBoxFlat:
	return sb(LIME if picked else ROW, Color.WHITE if picked else ROW.lightened(0.15), 2 if picked else 1, 12, 10)

static func label(text: String, size := 24, col := Color.WHITE) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	return l

## The type's round symbol.
static func type_icon(ty: String, px := 32) -> TextureRect:
	var r := TextureRect.new()
	var path := "res://assets/types/%s.png" % ty.to_lower()
	r.texture = load(path) if ResourceLoader.exists(path) else null
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.custom_minimum_size = Vector2(px, px)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r

## A type chip: symbol plus name on the type's colour.
static func type_chip(ty: String) -> PanelContainer:
	var c: Color = TYPE_COL.get(ty.to_upper(), Color.GRAY)
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", sb(c.darkened(0.25), c, 2, 14, 3))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 4)
	p.add_child(h)
	h.add_child(type_icon(ty, 26))
	var l := label(ty.to_upper(), 16)
	l.custom_minimum_size = Vector2(70, 0)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	h.add_child(l)
	return p

## An HP bar (green / yellow / red).
static func hp_bar(frac: float, w := 160, h := 14) -> Panel:
	var bg := Panel.new()
	bg.custom_minimum_size = Vector2(w, h)
	bg.add_theme_stylebox_override("panel", sb(Color(0.12, 0.1, 0.26), Color(0, 0, 0, 0), 0, 7, 0))
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frac = clampf(frac, 0.0, 1.0)
	if frac > 0.0:
		var f := Panel.new()
		var col := Color(0.3, 0.85, 0.4) if frac > 0.5 else (Color(0.95, 0.78, 0.15) if frac > 0.2 else Color(0.92, 0.27, 0.22))
		f.add_theme_stylebox_override("panel", sb(col, Color(0, 0, 0, 0), 0, 6, 0))
		f.anchor_bottom = 1.0; f.anchor_right = frac
		f.offset_left = 2; f.offset_top = 2; f.offset_bottom = -2; f.offset_right = -2
		f.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bg.add_child(f)
	return bg

## Art trimmed to its pixels so icons fill their box.
static func cropped(t: Texture2D) -> Texture2D:
	if t == null: return null
	var img := t.get_image()
	if img == null: return t
	if img.is_compressed(): img.decompress()
	var r := img.get_used_rect()
	if r.size.x <= 0: return t
	var a := AtlasTexture.new()
	a.atlas = t
	a.region = Rect2(r)
	return a

static func item_icon(item: String) -> Texture2D:
	var path := "res://assets/items/%s.png" % item.replace(" ", "_").to_lower()
	return load(path) if ResourceLoader.exists(path) else null
