shader_type canvas_item;
// Battle lead-in: white flash, then black stripes slide in from both
// sides (alternating), slightly slanted. wipe 0..1 covers the screen.
uniform float white = 0.0;
uniform float wipe = 0.0;
void fragment() {
	float n = 14.0;
	float row = floor(UV.y * n);
	float x = mod(row, 2.0) < 1.0 ? UV.x : 1.0 - UV.x;
	x += (fract(UV.y * n) - 0.5) * 0.04;
	float covered = step(x, wipe * 1.08 - 0.02);
	COLOR = mix(vec4(1.0, 1.0, 1.0, white), vec4(0.0, 0.0, 0.0, 1.0), covered);
	if (covered < 0.5 && white <= 0.0) COLOR.a = 0.0;
}
