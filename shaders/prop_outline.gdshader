shader_type spatial;
render_mode unshaded, cull_front;
// Dark pixel-art outline for 3D props: a shell pushed out from the
// prop's middle (face normals would split it into gaps).
uniform vec3 col : source_color;
uniform float grow = 0.03;
uniform float tree_sway = 0.0;
void vertex() {
	float s = length(MODEL_MATRIX[0].xyz);
	float th = max(VERTEX.y, 0.0);
	VERTEX += normalize(VERTEX - vec3(0.0, 0.12, 0.0) + NORMAL * 0.001) * grow / max(s, 0.1);
	if (tree_sway > 0.0) {   // tree bark: bend with the tree
		vec3 tb = MODEL_MATRIX[3].xyz;
		float tt = TIME * 1.1 + tb.x * 0.37 + tb.z * 0.23;
		float k = tree_sway * 0.15 * th * th;
		VERTEX.x += k * sin(tt);
		VERTEX.z += k * 0.6 * sin(tt * 0.8 + 1.3);
	}
}
void fragment() { ALBEDO = col; }
