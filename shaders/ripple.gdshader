shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
// Rings spreading on the water round a swimmer or surfer.
uniform float moving = 0.0;
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = 0.0;
	for (int i = 0; i < 2; i++) {
		float t = fract(TIME * (0.55 + moving * 0.5) + float(i) * 0.5);
		float ring = 0.25 + t * 0.7;
		a += smoothstep(0.07, 0.0, abs(r - ring)) * (1.0 - t);
	}
	ALBEDO = vec3(0.92, 0.97, 1.0);
	ALPHA = clamp(a, 0.0, 1.0) * 0.6 * smoothstep(1.0, 0.85, r);
}
