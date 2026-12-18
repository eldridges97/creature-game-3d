shader_type spatial;
render_mode unshaded, cull_front;
// Dark outline for leaves: the leaf shell pushed out, swaying with them.
uniform vec3 col : source_color;
uniform float sway = 0.02;
uniform bool tree = false;
uniform float grow = 0.04;
uniform bool deciduous = false;
global uniform float season;
varying float hide; varying vec3 wpos;
global uniform vec3 player_pos;
float h21(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
void vertex() {
	vec3 b = MODEL_MATRIX[3].xyz;
	float s = length(MODEL_MATRIX[0].xyz);
	// Bare or thinning (winter, leaf drop, buds): no outline shell.
	float local = season + 0.3 * h21(floor(b.xz * 4.0));
	float vs = mod(floor(local), 4.0);
	float f = fract(local);
	hide = deciduous && (vs > 2.5 || (vs > 1.5 && f > 0.4)) ? 1.0 : 0.0;
	float t = TIME * (tree ? 1.1 : 1.6) + b.x * 0.37 + b.z * 0.23;
	float h = max(VERTEX.y, 0.0);
	// Trees bend from the ground as one piece (bark uses the same bend);
	// grass and shrubs flutter.
	float k = tree ? sway * 0.15 * h * h : sway * h;
	VERTEX.x += k * (sin(t) + (tree ? 0.0 : 0.3 * sin(t * 2.3 + VERTEX.y)));
	VERTEX.z += k * 0.6 * sin(t * 0.8 + 1.3);
	VERTEX += NORMAL * grow / max(s, 0.1);
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	if (hide > 0.5) discard;
	vec3 cam = INV_VIEW_MATRIX[3].xyz;
	vec3 seg = cam - player_pos;
	float along = dot(wpos - player_pos, seg) / dot(seg, seg);
	if (along > 0.0 && wpos.y > player_pos.y + 0.6 && length(wpos - player_pos - seg * along) < 2.0) discard;
	ALBEDO = col;
}
