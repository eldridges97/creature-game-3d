shader_type spatial;
render_mode cull_back, specular_disabled;
// Tree leaves (and needles, fronds): flat colour bands from a fixed sun in
// leafy pixel clumps, one palette per season; they sway with height. Trees
// that drop their leaves thin out over late autumn, stand bare in winter
// and leaf out again early in spring, each clump on its own day.

uniform vec3 pal[12] : source_color;   // spring, summer, autumn x dark, mid, light, hi
uniform vec3 accent : source_color = vec3(1.0);
uniform bool deciduous = false;
uniform bool evergreen_snow = false;   // conifers: snow on the tiers in winter
uniform float sway = 0.02;
uniform bool tree = false;             // whole-tree bend, matching the bark
uniform float dots = 0.0;              // fruit / blossom / glow specks (0-1 of clumps)
uniform bool glow = false;             // specks shine (glow trees)
global uniform float season;
const vec3 SUN = vec3(-0.45, 0.8, 0.4);
varying vec3 wn; varying vec3 lp; varying vec3 ln; varying float vseason; varying float vfrac; varying vec3 base; varying vec3 wpos;
global uniform vec3 player_pos;

float h21(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float h31(vec3 p) { return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453); }
vec2 h22(vec2 p) { return fract(sin(vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)))) * 43758.5453); }
vec3 vor(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p);
	float d1 = 9.0; float d2 = 9.0; float id = 0.0;
	for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
		vec2 g = vec2(float(x), float(y));
		vec2 o = h22(i + g);
		float d = length(g + o - f);
		if (d < d1) { d2 = d1; d1 = d; id = h21(i + g); } else if (d < d2) { d2 = d; }
	}
	return vec3(d1, d2, id);
}

void vertex() {
	base = MODEL_MATRIX[3].xyz;
	float s = length(MODEL_MATRIX[0].xyz);
	lp = VERTEX * s;
	ln = NORMAL;
	float t = TIME * (tree ? 1.1 : 1.6) + base.x * 0.37 + base.z * 0.23;
	float h = max(VERTEX.y, 0.0);
	// Trees bend from the ground as one piece (bark uses the same bend);
	// grass and shrubs flutter.
	float k = tree ? sway * 0.15 * h * h : sway * h;
	VERTEX.x += k * (sin(t) + (tree ? 0.0 : 0.3 * sin(t * 2.3 + VERTEX.y)));
	VERTEX.z += k * 0.6 * sin(t * 0.8 + 1.3);
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// Each tree runs a little ahead of the calendar (up to 0.3 of a
	// season): the clock holds whole numbers and ramps over the last days.
	float local = season + 0.3 * h21(floor(base.xz * 4.0));
	vseason = mod(floor(local), 4.0);
	vfrac = fract(local);
}

void fragment() {
	// Leaves between the camera and the player open up (dithered hole).
	vec3 cam = INV_VIEW_MATRIX[3].xyz;
	vec3 seg = cam - player_pos;
	float along = dot(wpos - player_pos, seg) / dot(seg, seg);
	if (along > 0.0 && wpos.y > player_pos.y + 0.6) {
		float off = length(wpos - player_pos - seg * along);
		float hole = 1.0 - smoothstep(1.4, 2.4, off);
		vec2 sp = floor(FRAGCOORD.xy * 0.5);
		if (hole > fract(sin(dot(sp, vec2(12.9898, 78.233))) * 43758.5453) * 0.999) discard;
	}
	vec3 a = abs(ln);
	vec2 uv = a.y > a.x && a.y > a.z ? lp.xz : (a.x > a.z ? lp.zy : lp.xy);
	vec2 px = floor(uv * 10.67) + 0.5;
	vec3 cl = vor(px / 3.5);
	// Clump id from the 3D spot (half-metre cells): leaf drop and specks.
	float clump = h31(floor(lp * 2.0) + floor(base));
	int si = vseason < 0.5 ? 0 : (vseason < 1.5 ? 1 : (vseason < 2.5 ? 2 : (deciduous ? 0 : (evergreen_snow ? 1 : 2))));   // winter: grass and shrubs go to straw under snow
	if (deciduous) {
		// Late autumn: clumps fall one by one; winter bare; buds come back
		// clump by clump at winter's end, in spring green.
		if (vseason > 2.5 && (vfrac < 0.55 || clump > (vfrac - 0.55) * 2.3)) discard;
		if (vseason > 1.5 && vseason < 2.5 && vfrac > 0.4 && clump < (vfrac - 0.4) * 1.7) discard;
	}
	float d = dot(wn, normalize(SUN)) + (cl.z - 0.5) * 0.45;
	int band = d > 0.65 ? 3 : (d > 0.2 ? 2 : (d > -0.3 ? 1 : 0));
	if (cl.y - cl.x < 0.12) band = max(band - 1, 0);   // shade between clumps
	vec3 c = pal[si * 4 + band];
	if (h21(px) > 0.92) c = pal[si * 4 + max(band - 1, 0)];
	if (dots > 0.0 && cl.z > 1.0 - dots && cl.x < 0.32) c = accent;
	// Snow in patches on the tops only, so the green still shows.
	if (vseason > 2.5 && (evergreen_snow || !deciduous) && wn.y + (cl.z - 0.5) * 0.5 > 0.6 && clump > 0.15)
		c = band >= 2 ? vec3(0.94, 0.96, 1.0) : vec3(0.74, 0.8, 0.9);
	ALBEDO = c * 0.8;
	if (glow && dots > 0.0 && cl.z > 1.0 - dots && cl.x < 0.32) EMISSION = accent * 1.2;
}

void light() {
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * 0.42;
}
