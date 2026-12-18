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
	phase = fmod(phase + delta / DAY_SECS, 1.0)
	shown = move_toward(shown, progress, delta * 0.6)
	step_label.text = STEPS[mini(int(shown * STEPS.size()), STEPS.size() - 1)] + "." .repeat(1 + int(t * 2.0) % 3)
	queue_redraw()

## Sky colours at night, dawn, day and dusk: [top, horizon, hills].
const SKY := [
	[Color(0.03, 0.05, 0.13), Color(0.12, 0.13, 0.27), Color(0.07, 0.08, 0.16)],
	[Color(0.12, 0.17, 0.36), Color(1.0, 0.6, 0.38), Color(0.22, 0.18, 0.3)],
	[Color(0.3, 0.55, 0.85), Color(0.75, 0.88, 0.98), Color(0.25, 0.38, 0.42)],
	[Color(0.16, 0.12, 0.32), Color(1.0, 0.45, 0.3), Color(0.24, 0.14, 0.24)],
]
const DAY_SECS := 48.0          # one splash day, night to night
static var phase := 0.18        # time of day kept between loading screens (0 night, .5 noon)

func _sky(i: int) -> Color:
	var f := phase * 4.0
	var a := int(floor(f)) % 4
	var k := smoothstep(0.0, 1.0, f - floor(f))
	return (SKY[a][i] as Color).lerp(SKY[(a + 1) % 4][i], k)

func _draw() -> void:
	var w := size.x
	var h := size.y
	var hz := h * 0.62                          # horizon
	var top := _sky(0)
	var low := _sky(1)
	var night := clampf(cos(phase * TAU) * 1.4 + 0.3, 0.0, 1.0)   # 1 at midnight, 0 by day
	_grad(0.0, hz * 0.55, w, top, top.lerp(low, 0.35))
	_grad(hz * 0.55, hz + 1.0, w, top.lerp(low, 0.35), low)
	# Stars, out at night.
	for s: Vector3 in stars:
		var tw: float = 0.5 + 0.5 * sin(t * 2.0 + s.z)
		var al: float = night * (0.35 + 0.65 * tw) * (1.0 - s.y * 1.4)
		if al > 0.02: draw_circle(Vector2(s.x * w, s.y * hz), 1.6 + tw, Color(1, 1, 0.95, al))
	# Sun by day and moon by night, each on an arc over the sea.
	var lights := []
	for body in 2:
		var p := fposmod(phase - 0.2 - body * 0.5, 1.0) / 0.6   # 0..1 while up
		if p > 1.0: continue
		var c := Vector2(lerpf(w * 0.9, w * 0.1, p), hz + 30.0 - sin(p * PI) * hz * 0.72)
		lights.append([c, body])
		if body == 0:
			for g in 8: draw_circle(c, 70.0 + g * 26.0, Color(1.0, 0.78, 0.5, 0.05))
			draw_circle(c, 62.0, Color(1.0, 0.9, 0.62))
		else:
			for g in 5: draw_circle(c, 46.0 + g * 20.0, Color(0.75, 0.82, 1.0, 0.04))
			_crescent(c, 40.0, Vector2(14, -8), 34.0, Color(0.92, 0.94, 1.0))
	# Far island with its volcano, the near island with palms.
	draw_colored_polygon(_hills(w, hz, [[0.08, 0.0], [0.2, 0.07], [0.3, 0.05], [0.4, 0.12], [0.47, 0.24], [0.5, 0.25],
		[0.53, 0.23], [0.62, 0.1], [0.72, 0.13], [0.82, 0.04], [0.92, 0.0]], h), _sky(2))
	var near := _sky(2).darkened(0.55)
	draw_colored_polygon(_hills(w, hz, [[0.0, 0.0], [0.0, 0.05], [0.1, 0.1], [0.2, 0.08], [0.28, 0.02], [0.36, 0.0]], h), near)
	_palm(Vector2(w * 0.15, hz - h * 0.085), h, 1.0, 0.0, near)
	_palm(Vector2(w * 0.09, hz - h * 0.07), h, 0.7, 1.7, near)
	# A few birds drifting across, by day.
	for b in 3:
		var bx := fmod(t * (22.0 + b * 7.0) + b * 260.0, w + 200.0) - 100.0
		var by := hz * (0.45 + b * 0.07) + sin(t * 0.8 + b) * 10.0
		var flap := sin(t * 6.0 + b * 2.0) * 5.0
		draw_polyline(PackedVector2Array([Vector2(bx - 12, by - flap), Vector2(bx, by + 3), Vector2(bx + 12, by - flap)]), Color(0.08, 0.08, 0.15, 0.8 * (1.0 - night)), 2.5, true)
	# Sea: lit from the sky, the sun's or moon's path on it, rolling waves.
	_grad(hz, h, w, low.lerp(top, 0.45).darkened(0.15), top.darkened(0.6))
	for l in lights:
		var c: Vector2 = l[0]
		var col := Color(1.0, 0.8, 0.55) if l[1] == 0 else Color(0.85, 0.9, 1.0)
		var strength := clampf((hz + 30.0 - c.y) / 120.0, 0.0, 1.0)
		for i in 14:
			var y := hz + 8.0 + i * i * 1.6
			var half := (16.0 + i * 9.0) * (0.7 + 0.3 * sin(t * 3.0 + i))
			col.a = (0.5 - i * 0.03) * strength
			draw_rect(Rect2(c.x - half, y, half * 2.0, 3.0 + i * 0.3), col)
	for row in 7:
		var y0 := hz + 14.0 + row * row * 7.0
		var pts := PackedVector2Array()
		var amp := 2.0 + row * 1.2
		var x := 0.0
		while x <= w + 20.0:
			pts.append(Vector2(x, y0 + sin(x / (40.0 + row * 14.0) + t * (1.2 + row * 0.15) + row) * amp))
			x += 16.0
		draw_polyline(pts, Color(0.8, 0.88, 1.0, 0.1 + row * 0.03), 1.5 + row * 0.3, true)
	# Progress: a thin bar near the bottom.
	var bw := w * 0.36
	var r := Rect2(w * 0.5 - bw * 0.5, h * 0.93, bw, 6.0)
	draw_rect(r, Color(1, 1, 1, 0.14))
	draw_rect(Rect2(r.position, Vector2(bw * shown, 6.0)), Color(1.0, 0.85, 0.55, 0.9))

## A crescent: the disc at c minus the disc at c + off, as one polygon.
func _crescent(c: Vector2, r: float, off: Vector2, ri: float, col: Color) -> void:
	var ci := c + off
	var a0 := (-off).angle()
	var pts := PackedVector2Array()
	for k in range(-60, 61):
		var p := c + Vector2.from_angle(a0 + k * PI / 60.0) * r
		if p.distance_to(ci) >= ri: pts.append(p)
	for k in range(60, -61, -1):
		var p := ci + Vector2.from_angle(a0 + k * PI / 60.0) * ri
		if p.distance_to(c) <= r: pts.append(p)
	if pts.size() >= 3: draw_colored_polygon(pts, col)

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
func _palm(base: Vector2, h: float, sc: float, ph: float, col: Color) -> void:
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
