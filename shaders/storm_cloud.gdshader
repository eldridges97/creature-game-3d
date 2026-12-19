shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled;
// Storm Peak: a dark wheel of cloud spiralling into a bright eye.
float hash(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
float vnoise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
void fragment() {
	vec2 c = UV * 2.0 - 1.0;
	float r = length(c);
	float a = atan(c.y, c.x);
	// Spiral arms: angle bent by radius.
	float sw = a + r * 5.0 - TIME * 0.15;
	float arms = vnoise(vec2(sw * 2.0, r * 6.0)) * 0.6 + vnoise(vec2(sw * 5.0, r * 14.0 - TIME * 0.3)) * 0.4;
	float dens = smoothstep(0.25, 0.7, arms) * smoothstep(1.0, 0.55, r) * smoothstep(0.05, 0.25, r);
	vec3 col = mix(vec3(0.16, 0.17, 0.22), vec3(0.42, 0.42, 0.48), arms);
	// The eye glows faintly gold.
	col = mix(col, vec3(0.95, 0.85, 0.5), smoothstep(0.25, 0.05, r) * 0.6);
	ALBEDO = col;
	ALPHA = clamp(dens * 0.85 + smoothstep(0.25, 0.08, r) * 0.25, 0.0, 0.9);
}
