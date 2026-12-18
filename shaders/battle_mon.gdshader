shader_type spatial;
render_mode cull_disabled, unshaded, depth_draw_opaque, skip_vertex_transform;
// Battle sprite standing in the 3D battle scene: faces the camera (upright),
// feet on its pad. A sheet of frames plays in order (grid cols x rows,
// `frames` used); one frame gets a Gen 5-like idle (breathe and sway).
uniform sampler2D tex : source_color, filter_nearest;
uniform vec2 grid = vec2(1.0, 1.0);
uniform int frames = 1;
uniform float fps = 12.0;
uniform float idle = 1.0;     // breathing strength (single-frame art)
uniform float flash = 0.0;    // hit: white
uniform float sink = 0.0;     // faint: slides down into the pad, 0..1
uniform float seed = 0.0;
uniform float flip = 0.0;
varying float vy;
void vertex() {
	vec3 base = MODEL_MATRIX[3].xyz;
	vec3 right = normalize(vec3(INV_VIEW_MATRIX[0].x, 0.0, INV_VIEW_MATRIX[0].z));
	float t = TIME * 2.2 + seed;
	float h = max(VERTEX.y, 0.0);
	float sy = 1.0 + idle * 0.035 * sin(t);
	float sx = 1.0 - idle * 0.018 * sin(t);
	float lean = idle * 0.03 * sin(t * 0.5 + 1.0) * h;
	vec3 world = base + right * (VERTEX.x * sx + lean) + vec3(0.0, VERTEX.y * sy - sink * 2.5, 0.0);
	VERTEX = (VIEW_MATRIX * vec4(world, 1.0)).xyz;
	NORMAL = vec3(0.0, 0.0, 1.0);
	vy = VERTEX.y;
}
void fragment() {
	int f = frames > 1 ? int(mod(floor(TIME * fps + seed * 7.0), float(frames))) : 0;
	vec2 cell = vec2(float(f % int(grid.x)), float(f / int(grid.x)));
	float u = mix(UV.x, 1.0 - UV.x, flip);
	vec4 c = texture(tex, (cell + vec2(u, UV.y)) / grid);
	if (c.a < 0.5) discard;
	if (sink > 0.0 && UV.y > 1.0 - sink) discard;
	ALBEDO = mix(c.rgb, vec3(1.0), flash);
}
