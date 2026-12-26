// ناس بيمشوا (walkers.gd، والأشكال من walk_mesh.gd). كل الحركة هنا: رجلين وركب ويدين وطرف الجلابية.
// INSTANCE_CUSTOM: x = الخطوة (زاوية)، y = 1 ماشي، 0 واقف، -1 واقف وبيتكلم، z = بذرة، w = شايل شنو (1 كيس/قفة، 2 شنطة مدرسة)
shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_disabled;

varying flat vec3 col;

vec3 to_linear(vec3 c) {
	return mix(pow((c + 0.055) / 1.055, vec3(2.4)), c / 12.92, step(c, vec3(0.04045)));
}

// a موجبة = لقدام، حوالين محور x على ارتفاع y0
void turn(inout vec3 p, inout vec3 n, float y0, float a) {
	float c = cos(a), s = sin(a);
	p.y -= y0;
	p.yz = vec2(p.y * c + p.z * s, p.z * c - p.y * s);
	p.y += y0;
	n.yz = vec2(n.y * c + n.z * s, n.z * c - n.y * s);
}

void vertex() {
	int tag = int(UV2.x + 0.5);
	int part = int(COLOR.a * 10.0 + 0.5);
	bool head = part % 2 == 1 && part != 7;
	if (head) part += 1;
	float seed = INSTANCE_CUSTOM.z;
	float ph = INSTANCE_CUSTOM.x;
	float am = max(INSTANCE_CUSTOM.y, 0.0);
	float talk = max(-INSTANCE_CUSTOM.y, 0.0);
	int load = int(INSTANCE_CUSTOM.w + 0.5);
	float t = TIME + seed * 40.0;

	if (part >= 10) col = mix(to_linear(COLOR.rgb), COLOR.rgb, 0.18) * (0.74 + 0.26 * smoothstep(0.1, 0.6, VERTEX.y));
	else if (part >= 8) col = vec3(0.13, 0.07, 0.03);
	else if (part == 7) col = mix(vec3(0.028, 0.034, 0.055), vec3(0.10, 0.082, 0.055), step(0.55, fract(seed * 5.7)));
	else if (part >= 6) col = vec3(0.80, 0.77, 0.70);
	else if (part >= 4) col = vec3(0.010, 0.007, 0.005);
	else col = vec3(0.25, 0.125, 0.068) * (0.75 + fract(seed * 7.3) * 0.6);
	if (tag == 5) col = mix(vec3(0.62, 0.62, 0.6), vec3(0.03, 0.10, 0.30), step(0.5, fract(seed * 11.0)));
	if (tag == 8) col = mix(vec3(0.02, 0.03, 0.09), vec3(0.22, 0.03, 0.03), step(0.6, fract(seed * 3.1)));

	float left = sin(ph);
	if (tag == 1 || tag == 2) {
		float p2 = tag == 1 ? ph : ph + PI;
		float bend = max(cos(p2), 0.0) * 0.85 * am;                       // الركبة بتنتني وهي ماشة لقدام
		if (VERTEX.y < 0.5) turn(VERTEX, NORMAL, 0.46, -bend * smoothstep(0.52, 0.42, VERTEX.y));
		turn(VERTEX, NORMAL, 0.88, (sin(p2) * 0.42 + max(cos(p2), 0.0) * 0.10) * am);
	} else if (tag == 7) {
		float k = 0.42 * am * max(0.88 - VERTEX.y, 0.0);
		float s = mix(-left, left, smoothstep(-0.13, 0.13, VERTEX.x));
		VERTEX.z += s * k * 0.85;
		VERTEX.y += abs(s) * k * 0.08;
	} else if (tag >= 3 && tag <= 5) {
		float s = tag == 3 ? -left : left;
		float a = s * 0.38 * am * (load == 1 && tag != 3 ? 0.35 : 1.0) + 0.05 * sin(t * 0.9);
		if (tag == 4) a += talk * (0.75 + 0.3 * sin(t * 2.3) * smoothstep(-0.2, 0.5, sin(t * 0.6)));
		turn(VERTEX, NORMAL, UV2.y, a);
		if (tag == 5 && load != 1) VERTEX = vec3(0.0);
	} else if (tag == 6 && load != 1) VERTEX = vec3(0.0);
	else if (tag == 8 && load != 2) VERTEX = vec3(0.0);

	if (head) {
		float a = (clamp(sin(t * 0.45) * 1.6, -1.0, 1.0) * 0.45 + sin(t * 1.1) * 0.05) * (1.0 - 0.55 * am) * (load == 1 && tag == 0 && am > 0.5 ? 0.5 : 1.0);
		float c = cos(a), s = sin(a);
		VERTEX.xz = mat2(vec2(c, -s), vec2(s, c)) * VERTEX.xz;
		NORMAL.xz = mat2(vec2(c, -s), vec2(s, c)) * NORMAL.xz;
	}
	if (tag != 1 && tag != 2) VERTEX.y -= abs(left) * 0.03 * am;
	VERTEX.z += am * 0.03 * max(VERTEX.y - 0.9, 0.0);                      // مايل لقدام شعرة
	float h = VERTEX.y * VERTEX.y * (1.0 - am);
	VERTEX.x += sin(t * 0.8) * 0.010 * h + am * cos(ph) * 0.012 * VERTEX.y;
	VERTEX.z += sin(t * 1.7) * 0.005 * h;
}

void fragment() { ALBEDO = col; ROUGHNESS = 1.0; }
