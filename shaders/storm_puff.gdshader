shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, specular_disabled;
// Storm Peak cloud puffs: dark, heavier underneath, soft at the rim.
global uniform float daylight;
varying vec3 wp;
float hash(vec3 p) { p = fract(p * 0.3183 + 0.1); p *= 17.0; return fract(p.x * p.y * p.z * (p.x + p.y + p.z)); }
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float rim = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float up = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y;
	float n = 0.5 + 0.5 * sin(wp.x * 0.13 + wp.z * 0.11) * sin(wp.y * 0.3 + wp.x * 0.05);
	vec3 col = mix(vec3(0.1, 0.11, 0.15), vec3(0.36, 0.37, 0.44), smoothstep(-0.6, 0.8, up)) * (0.85 + 0.3 * n);
	ALBEDO = col * (0.5 + 0.5 * daylight);
	ALPHA = smoothstep(0.05, 0.6, rim) * 0.82 * smoothstep(8.0, 30.0, length(VERTEX));   // fade out round the camera
}
