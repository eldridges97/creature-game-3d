shader_type spatial;
render_mode cull_disabled, depth_draw_opaque, skip_vertex_transform;
// Billboard sprite standing on its base point (trees, actors). Faces the
// camera fully, like Gen 5's overworld sprites.

uniform sampler2D tex : source_color, filter_nearest;
uniform float sway = 0.0;
uniform bool seasonal = false;
global uniform float season;
varying float vseason;
float h21(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }

void vertex() {
	vec3 base = MODEL_MATRIX[3].xyz;
	float sx = length(MODEL_MATRIX[0].xyz);
	float sy = length(MODEL_MATRIX[1].xyz);
	// Transition days: each plant turns on its own day.
	vseason = mod(floor(season) + step(h21(floor(base.xz * 4.0)), fract(season)), 4.0);
	vec3 right = INV_VIEW_MATRIX[0].xyz;
	vec3 up = INV_VIEW_MATRIX[1].xyz;
	vec3 world = base + right * VERTEX.x * sx + up * VERTEX.y * sy;
	// Grass and reeds lean in the wind, tops only.
	world += right * sway * VERTEX.y * sin(TIME * 2.0 + base.x * 0.7 + base.z * 0.3);
	vec3 v = (VIEW_MATRIX * vec4(world, 1.0)).xyz;
	// Slide toward the camera along the view ray (same spot on screen), more
	// at the top, so trees and grass don't cut into slopes behind them.
	float push = 0.2 + 0.3 * max(VERTEX.y, 0.0) * sy;
	VERTEX = v * max(1.0 - push / max(length(v), 0.5), 0.2);
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	vec4 c = texture(tex, UV);
	if (c.a < 0.9) discard;
	vec3 col = c.rgb;
	if (seasonal && col.g > col.r && col.g > col.b) {
		if (vseason > 1.5 && vseason < 2.5) col = mix(col, vec3(col.g * 1.05, col.g * 0.62, col.b * 0.4), 0.75);
		else if (vseason > 2.5) col = mix(col, vec3(0.9, 0.94, 1.0) * (0.75 + col.g * 0.4), 0.6);
	}
	ALBEDO = col;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
