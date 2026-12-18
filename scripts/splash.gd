class_name Splash
extends Control
## Launch splash, drawn in code: a dawn sea with an island rising out of
## it, the sun coming up behind, stars fading, waves rolling. Covers the
## main menu's island while it builds; progress shows along the bottom.

const STEPS := ["Raising mountains", "Carving rivers", "Planting forests", "Filling the seas", "Waking the wild Pokémon"]

var t := 0.0
var progress := 0.0
var shown := 0.0             # progress as drawn (eased)
var stars: Array = []
var step_label: Label
var title_label: Label

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var r := RandomNumberGenerator.new()
	r.seed = 7
	for i in 90: stars.append(Vector3(r.randf(), r.randf() * 0.5, r.randf() * TAU))
	title_label = _text("Creature Game 3D", 84, Color(1.0, 0.95, 0.82), 16)
	title_label.anchor_top = 0.16
	title_label.anchor_bottom = 0.16
	add_child(title_label)
	var sub := _text("An island world to explore, build and catch in", 26, Color(0.85, 0.9, 1.0, 0.9), 6)
	sub.anchor_top = 0.29
	sub.anchor_bottom = 0.29
	add_child(sub)
	step_label = _text("", 22, Color(0.9, 0.94, 1.0, 0.85), 5)
	step_label.anchor_top = 0.86
	step_label.anchor_bottom = 0.86
	add_child(step_label)

func _text(s: String, size: int, col: Color, outline: int) -> Label:
	var l := Label.new()
	l.text = s
	l.anchor_left = 0.0; l.anchor_right = 1.0
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0.04, 0.05, 0.12))
	l.add_theme_constant_override("outline_size", outline)
	return l

func _process(delta: float) -> void:
	t += delta
	shown = move_toward(shown, progress, delta * 0.6)
	step_label.text = STEPS[mini(int(shown * STEPS.size()), STEPS.size() - 1)] + "." .repeat(1 + int(t * 2.0) % 3)
	queue_redraw()

func _draw() -> void:
	var w := size.x
	var h := size.y
	var hz := h * 0.62                          # horizon
	var dawn := clampf(t / 6.0, 0.0, 1.0)       # the sky warms as it loads
	# Sky: night blue at the top to a warm glow at the horizon.
	var top := Color(0.04, 0.06, 0.16).lerp(Color(0.1, 0.16, 0.34), dawn)
	var low := Color(0.45, 0.25, 0.32).lerp(Color(1.0, 0.62, 0.38), dawn)
	_grad(0.0, hz * 0.55, w, top, top.lerp(low, 0.35))
	_grad(hz * 0.55, hz + 1.0, w, top.lerp(low, 0.35), low)
	# Stars, fading as the sun comes up.
	for s: Vector3 in stars:
		var tw: float = 0.5 + 0.5 * sin(t * 2.0 + s.z)
		var al: float = (1.0 - dawn * 0.8) * (0.35 + 0.65 * tw) * (1.0 - s.y * 1.4)
		if al > 0.02: draw_circle(Vector2(s.x * w, s.y * hz), 1.6 + tw, Color(1, 1, 0.95, al))
	# Sun rising behind the island, with a soft glow.
	var sun := Vector2(w * 0.62, hz + 40.0 - dawn * 150.0)
	for g in 8:
		draw_circle(sun, 70.0 + g * 26.0, Color(1.0, 0.75, 0.45, 0.05))
	draw_circle(sun, 62.0, Color(1.0, 0.88, 0.6))
	# Far island: a volcano-backed ridge, then the near island with a palm.
	draw_colored_polygon(_hills(w, hz, [[0.08, 0.0], [0.2, 0.07], [0.3, 0.05], [0.4, 0.12], [0.47, 0.24], [0.5, 0.25],
		[0.53, 0.23], [0.62, 0.1], [0.72, 0.13], [0.82, 0.04], [0.92, 0.0]], h), Color(0.12, 0.13, 0.24).lerp(Color(0.24, 0.2, 0.32), dawn))
	draw_colored_polygon(_hills(w, hz, [[0.0, 0.0], [0.0, 0.05], [0.1, 0.1], [0.2, 0.08], [0.28, 0.02], [0.36, 0.0]], h), Color(0.06, 0.09, 0.14))
	_palm(Vector2(w * 0.15, hz - h * 0.085), h, 1.0, 0.0)
	_palm(Vector2(w * 0.09, hz - h * 0.07), h, 0.7, 1.7)
	# A few birds drifting across.
	for b in 3:
		var bx := fmod(t * (22.0 + b * 7.0) + b * 260.0, w + 200.0) - 100.0
		var by := hz * (0.45 + b * 0.07) + sin(t * 0.8 + b) * 10.0
		var flap := sin(t * 6.0 + b * 2.0) * 5.0
		draw_polyline(PackedVector2Array([Vector2(bx - 12, by - flap), Vector2(bx, by + 3), Vector2(bx + 12, by - flap)]), Color(0.08, 0.08, 0.15, 0.8), 2.5, true)
	# Sea: deep at the bottom, the sun's path on it, rolling wave lines.
	var sea_top := Color(0.2, 0.24, 0.42).lerp(Color(0.38, 0.4, 0.58), dawn)
	var sea_low := Color(0.03, 0.06, 0.14)
	_grad(hz, h, w, sea_top, sea_low)
	for i in 14:
		var y := hz + 8.0 + i * i * 1.6
		var half := (16.0 + i * 9.0) * (0.7 + 0.3 * sin(t * 3.0 + i))
		draw_rect(Rect2(sun.x - half, y, half * 2.0, 3.0 + i * 0.3), Color(1.0, 0.8, 0.55, 0.5 - i * 0.03))
	for row in 7:
		var y0 := hz + 14.0 + row * row * 7.0
		var pts := PackedVector2Array()
		var amp := 2.0 + row * 1.2
		var x := 0.0
		while x <= w + 20.0:
			pts.append(Vector2(x, y0 + sin(x / (40.0 + row * 14.0) + t * (1.2 + row * 0.15) + row) * amp))
			x += 16.0
		draw_polyline(pts, Color(0.75, 0.85, 1.0, 0.1 + row * 0.03), 1.5 + row * 0.3, true)
	# Progress: a thin bar near the bottom.
	var bw := w * 0.36
	var r := Rect2(w * 0.5 - bw * 0.5, h * 0.93, bw, 6.0)
	draw_rect(r, Color(1, 1, 1, 0.14))
	draw_rect(Rect2(r.position, Vector2(bw * shown, 6.0)), Color(1.0, 0.85, 0.55, 0.9))

## A hill outline along the horizon: points are [x, height] as screen fractions.
func _hills(w: float, hz: float, pts: Array, h: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	out.append(Vector2(pts[0][0] * w, hz + 2.0))
	for p in pts: out.append(Vector2(p[0] * w, hz - p[1] * h))
	out.append(Vector2(pts[-1][0] * w, hz + 2.0))
	return out

## A vertical colour ramp, drawn as one smooth quad.
func _grad(y0: float, y1: float, w: float, a: Color, b: Color) -> void:
	draw_polygon(PackedVector2Array([Vector2(0, y0), Vector2(w, y0), Vector2(w, y1), Vector2(0, y1)]),
		PackedColorArray([a, a, b, b]))

## A palm in silhouette: a leaning, tapering trunk and drooping leaf
## fronds with notched edges, swaying a little.
func _palm(base: Vector2, h: float, sc: float, ph: float) -> void:
	var col := Color(0.05, 0.08, 0.12)
	var tall := h * 0.2 * sc
	var top := base + Vector2(tall * 0.25, -tall)
	var sway := sin(t * 1.1 + ph) * tall * 0.02
	top.x += sway
	var left := PackedVector2Array()
	var right := PackedVector2Array()
	for i in 11:
		var k := i / 10.0
		var c := base.lerp(top, k) + Vector2(sin(k * PI) * tall * 0.12 - k * k * sway * 0.5, 0)
		var half := lerpf(tall * 0.035, tall * 0.018, k)
		left.append(c - Vector2(half, 0))
		right.append(c + Vector2(half, 0))
	right.reverse()
	left.append_array(right)
	draw_colored_polygon(left, col)
	for f in 8:
		var ang := -PI * 0.5 + (f - 3.5) * 0.42 + sin(t * 1.3 + f + ph) * 0.05
		var dir := Vector2(cos(ang), sin(ang))
		var side := signf(dir.x) if absf(dir.x) > 0.05 else 1.0
		var spine := PackedVector2Array()
		var n := 9
		for i in n:
			var k := float(i) / (n - 1)
			# Out from the crown, arching over and drooping at the tip.
			spine.append(top + dir * tall * 0.55 * k + Vector2(0, k * k * tall * 0.42) + Vector2(side * k * tall * 0.08, 0))
		var up := PackedVector2Array()
		var dn := PackedVector2Array()
		for i in n:
			var k := float(i) / (n - 1)
			var tng := (spine[mini(i + 1, n - 1)] - spine[maxi(i - 1, 0)]).normalized()
			var nrm := Vector2(-tng.y, tng.x)
			var wd := tall * 0.05 * sin(k * PI) * (0.75 if i % 2 == 0 else 1.0)   # notched leaflets
			up.append(spine[i] + nrm * wd)
			dn.append(spine[i] - nrm * wd * 0.6)
		dn.reverse()
		up.append_array(dn)
		draw_colored_polygon(up, col)
	draw_circle(top + Vector2(0, tall * 0.02), tall * 0.035, col)
