// ناس بيمشوا (walkers.gd، والأشكال من بلندر: assets/people/walk_*.res). كل الحركة هنا: رجلين وركب ويدين وطرف الجلابية.
// UV2.x = الحتة البتتحرك (WalkMesh) + وزنها، UV2.y = ارتفاع المفصل: كتف، ركبة، حوض (للجلابية)، وللراس بُعد الرقبة لقدام.
// INSTANCE_CUSTOM: x = الخطوة (زاوية)، y = 1 ماشي، 0 واقف، -1 واقف وبيتكلم، -2 يدينو فوق بيلقّط (orchard_crew.gd)، z = بذرة، w = شايل شنو (1 كيس/قفة، 2 شنطة مدرسة، 3 قفة مانجو على الراس بس، 4 كرتونة على راس العتّال) + السلام × 0.45
shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_disabled;

uniform sampler2D atlas : source_color, filter_linear_mipmap, repeat_disable;
uniform bool tobe_on = false;      // لابسة توب: بترفع يدها شوية بس وتهز راسها (القماش لازق في الدراع وكان بيتمطّ)

varying flat vec3 tint;
varying flat vec3 print_c;
varying flat vec3 edge_c;
varying flat vec3 pat;
varying float dust;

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

// توب: لونو من النسخة، ونقشتو من بذرة الزول (سادة، زهور، نقط). التياب البيضا سادة بشريط خفيف
void tobe(vec3 cl, float seed, vec3 base, out vec3 pt, out vec3 pr, out vec3 ed) {
	float white = step(2.6, cl.r + cl.g + cl.b);
	float k = fract(seed * 23.3), m = fract(seed * 41.9);
	pt = vec3(k > 0.30 && k < 0.72 ? 0.85 : 0.0, k >= 0.72 ? 0.80 : (k > 0.55 ? 0.5 : 0.0), 1.0);
	pt.xy *= 1.0 - white;
	float light = dot(cl, vec3(0.35, 0.5, 0.15));
	pr = light > 0.55 ? base * base * 0.35 : mix(vec3(0.80, 0.72, 0.52), vec3(0.75, 0.76, 0.74), step(0.5, m));
	ed = white > 0.5 ? base * 0.72 : (m < 0.4 ? vec3(0.55, 0.33, 0.07) : (m < 0.7 ? vec3(0.72, 0.68, 0.58) : base * 0.25));
}

void vertex() {
	int tag = int(UV2.x);
	float wt = clamp(fract(UV2.x) / 0.98, 0.0, 1.0);
	int part = int(COLOR.a * 10.0 + 0.5);
	float seed = INSTANCE_CUSTOM.z;
	float ph = INSTANCE_CUSTOM.x;
	float am = max(INSTANCE_CUSTOM.y, 0.0);
	float fell = clamp(-INSTANCE_CUSTOM.y - 3.0, 0.0, 1.0);          // وقع (gunfight.gd): -3 لحدي -4
	float pick = step(1.5, -INSTANCE_CUSTOM.y) * step(-2.5, INSTANCE_CUSTOM.y);
	float talk = max(-INSTANCE_CUSTOM.y, 0.0) * step(-1.5, INSTANCE_CUSTOM.y);
	int load = int(INSTANCE_CUSTOM.w + 0.5);
	float wave = clamp((INSTANCE_CUSTOM.w - floor(INSTANCE_CUSTOM.w + 0.02)) / 0.45, 0.0, 1.0);      // رافع يدو يسلّم
	float t = TIME + seed * 40.0;

	pat = vec3(0.0); dust = 1.0;
	if (part >= 8) {
		tint = mix(to_linear(COLOR.rgb), COLOR.rgb, 0.12);
		dust = 0.76 + 0.24 * smoothstep(0.1, 0.6, VERTEX.y);
		if (part < 10) { vec3 a0, a1, a2; tobe(COLOR.rgb, seed, tint, a0, a1, a2); pat = a0; print_c = a1; edge_c = a2; }
	}
	else if (part == 7) tint = mix(vec3(0.034, 0.041, 0.066), vec3(0.12, 0.098, 0.066), step(0.55, fract(seed * 5.7)));
	else if (part >= 6) tint = vec3(0.86, 0.83, 0.77);
	else if (part >= 4) tint = vec3(1.0);
	else tint = vec3(1.05, 1.0, 0.97) * (0.66 + fract(seed * 7.3) * 0.62);
	if (tag == 5) tint = mix(vec3(0.72, 0.72, 0.70), vec3(0.04, 0.13, 0.36), step(0.5, fract(seed * 11.0)));
	if (tag == 8) tint = mix(vec3(0.03, 0.045, 0.13), vec3(0.28, 0.04, 0.04), step(0.6, fract(seed * 3.1)));

	if (tag == 6 && load == 3 && UV.y < 0.1875) tint = vec3(0.74, 0.38, 0.07);            // غطا القفة = لون المانجو

	float left = sin(ph);
	float down = 1.0;
	if (tag == 1 || tag == 2) {
		float p2 = tag == 1 ? ph : ph + PI;
		float knee = UV2.y, hip = UV2.y * 1.79;
		float bend = max(cos(p2), 0.0) * 0.85 * am + fell * (tag == 1 ? 0.60 : 0.15);                       // الركبة بتنتني وهي ماشة لقدام
		if (VERTEX.y < knee * 1.12) turn(VERTEX, NORMAL, knee, -bend * smoothstep(knee * 1.12, knee * 0.90, VERTEX.y));
		turn(VERTEX, NORMAL, hip, ((sin(p2) * 0.42 + max(cos(p2), 0.0) * 0.10) * am + fell * (tag == 1 ? 0.16 : 0.0)) * wt);
		down = 1.0 - wt;
	} else if (tag == 7) {
		float k = 0.40 * am * max(UV2.y - VERTEX.y, 0.0);
		float s = mix(-left, left, smoothstep(-0.13, 0.13, VERTEX.x));
		s = mix(min(s, -abs(left) - 0.26 * max(-sin(ph * 2.0), 0.0)), max(s, abs(left) * 0.9), smoothstep(-0.10, 0.10, VERTEX.z));      // قدام مع الرجل القدام، وورا مع الورا
		VERTEX.z += s * k;
		VERTEX.y += abs(s) * k * 0.08;
	} else if (tag >= 3 && tag <= 5) {
		float s = tag == 3 ? -left : left;
		float a = s * 0.38 * am * (load == 1 && tag != 3 ? 0.35 : 1.0) + 0.05 * sin(t * 0.9);
		if (tag == 4) a += talk * (0.75 + 0.3 * sin(t * 2.3) * smoothstep(-0.2, 0.5, sin(t * 0.6)));
		if (tag == 3) a = mix(a, tobe_on ? 0.62 + 0.05 * sin(t * 5.0) : 2.35 + 0.16 * sin(t * 9.0), smoothstep(0.0, 1.0, wave));
		a = mix(a, (tag == 3 ? 2.45 : 2.1) + 0.42 * sin(t * 1.3 + (tag == 3 ? 0.0 : 2.4)) + 0.10 * sin(t * 4.1), pick);
		if (load == 4) a = (tag == 3 ? 2.62 : 2.55) + 0.03 * sin(t * 1.7);                     // ماسك الكرتونة فوق
		a = mix(a, tag == 3 ? 2.85 : 0.12, fell);
		turn(VERTEX, NORMAL, UV2.y, a * wt);
		if (tag == 5 && load != 1) VERTEX = vec3(0.0);
	} else if (tag == 6 && load != 1 && load != 3) VERTEX = vec3(0.0);
	else if (tag == 8 && load != 2) VERTEX = vec3(0.0);
	else if (tag == 10 && load != 4) VERTEX = vec3(0.0);
	else if (tag == 9) {
		float a = (clamp(sin(t * 0.45) * 1.6, -1.0, 1.0) * 0.45 + sin(t * 1.1) * 0.05) * (1.0 - 0.55 * am) * wt;
		float c = cos(a), s = sin(a);
		mat2 r = mat2(vec2(c, -s), vec2(s, c));
		VERTEX.z -= UV2.y; VERTEX.xz = r * VERTEX.xz; VERTEX.z += UV2.y;
		NORMAL.xz = r * NORMAL.xz;
		if (tobe_on) turn(VERTEX, NORMAL, 1.38, wave * wt * (0.13 + 0.13 * sin(t * 5.0)));
	}
	VERTEX.y -= abs(left) * 0.03 * am * down;
	VERTEX.z += am * 0.03 * max(VERTEX.y - 0.9, 0.0);                      // مايل لقدام شعرة
	float h = VERTEX.y * VERTEX.y * (1.0 - am) * (1.0 - fell);
	VERTEX.x += sin(t * 0.8) * 0.010 * h + am * cos(ph) * 0.012 * VERTEX.y;
	VERTEX.z += sin(t * 1.7) * 0.005 * h;
}

void fragment() {
	vec3 t = texture(atlas, UV).rgb;
	if (pat.z > 0.5) {
		float e = min(t.g, t.b);
		vec3 c = mix(tint, print_c, clamp((t.g - e) * pat.x + (t.b - e) * pat.y, 0.0, 1.0));
		ALBEDO = mix(c, edge_c, e) * t.r * dust;
	} else ALBEDO = tint * t * dust;
	ROUGHNESS = 1.0;
}
