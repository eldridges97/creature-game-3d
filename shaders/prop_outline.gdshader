shader_type spatial;
render_mode unshaded, cull_front;
// Dark pixel-art outline for 3D props: a shell pushed out from the
// prop's middle (face normals would split it into gaps).
uniform vec3 col : source_color;
uniform float grow = 0.03;
void vertex() {
	float s = length(MODEL_MATRIX[0].xyz);
	VERTEX += normalize(VERTEX - vec3(0.0, 0.12, 0.0) + NORMAL * 0.001) * grow / max(s, 0.1);
}
void fragment() { ALBEDO = col; }
