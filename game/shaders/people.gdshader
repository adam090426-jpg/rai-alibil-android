// ناس المدينة: أشكال من بلندر (assets/people) وصورة واحدة لكل الناس. ألفا اللون = نوع الحتة (people.gd). لون النسخة للقماش بس.
// UV2.x = الحتة البتتحرك + وزنها، UV2.y = ارتفاع المفصل (للراس: بُعد الرقبة لقدام). النفَس ولفّة الراس واليد هنا، من غير عضام.
shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_disabled;

global uniform float w_hour;
global uniform float w_lamps;
uniform float hot = 0.0;       // الصيف: بيسهرو في الحوش
uniform float rain = 0.0;
uniform vec4 when_t[54];       // People.WHEN: 3 لكل مجموعة

uniform sampler2D atlas : source_color, filter_linear_mipmap, repeat_disable;

varying flat vec3 tint;
varying flat vec3 print_c;     // نقشة التوب
varying flat vec3 edge_c;      // شريط التوب
varying flat vec3 pat;         // x زهور، y نقط، z = ده توب
varying float dust;
varying vec3 fire;             // نور النار على الناس القاعدين حواليها (وشهم عليها)

// g: 0 حوش واقف، 1 حوش قاعد، 2 بايع، 3 زبون، 4 جنب النار. نفس People.present بالظبط
bool present(int g, float s) {
	if (g == 4) return true;
	float h = w_hour;
	if (g > 4) {
		int k = (g - 5) * 3;
		vec4 p = when_t[k], q = when_t[k + 1], o = when_t[k + 2];
		if (o.y > 0.5 && rain > 0.3) return false;
		float u = fract(s * 13.7), v = fract(s * 5.3);
		if ((h >= p.x + p.y * u && h <= p.z + p.w * v) || (h >= q.x + q.y * u && h <= q.z + q.w * v)) return true;
		return fract(s * 29.1) < o.x;
	}
	float a = fract(s * 13.7), b = fract(s * 5.3), c = fract(s * 29.1);
	if (g == 2) {
		if (h < 6.6 + 1.2 * a || h > (c > 0.86 ? 20.3 : 16.6 + 1.9 * b)) return false;
		return !(c < 0.3 && h > 12.2 + a * 0.5 && h < 14.4 + 0.7 * b);
	}
	if (rain > 0.3) return false;
	if (g == 3) {
		if (h < 7.0 + 1.8 * a || h > (c > 0.88 ? 20.0 : 15.7 + 1.8 * b)) return false;
		return !(c < 0.7 && h > 11.8 + a * 0.7 && h < 14.4 + 0.8 * b);
	}
	if (g == 0) return (h > 5.7 + a && h < 10.6 + b) || (h > 14.8 + 0.5 * a && h < 18.2 + 0.8 * b);
	return (h > 6.0 + a && h < 11.0 + b) || (h > 14.4 + 0.8 * a && h < (hot > 0.5 ? 21.6 + 2.2 * b : 19.6 + 1.6 * b)) || (c < 0.3 && h > 11.0 && h < 15.3);
}

vec3 to_linear(vec3 c) {
	return mix(pow((c + 0.055) / 1.055, vec3(2.4)), c / 12.92, step(c, vec3(0.04045)));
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

// a موجبة = لقدام، حوالين محور x على ارتفاع y0
void turn(inout vec3 p, inout vec3 n, float y0, float a) {
	float c = cos(a), s = sin(a);
	p.y -= y0;
	p.yz = vec2(p.y * c + p.z * s, p.z * c - p.y * s);
	p.y += y0;
	n.yz = vec2(n.y * c + n.z * s, n.z * c - n.y * s);
}

void vertex() {
	float seed = fract(dot(MODEL_MATRIX[3].xz, vec2(0.137, 0.219)));
	float pa = COLOR.a;
	int g = 0;
	for (int i = 0; i < 4 && pa > 1.1; i++) { pa /= 12.0; g++; }
	g += (COLOR.r < 0.0 ? 5 : 0) + (COLOR.g < 0.0 ? 10 : 0) + (COLOR.b < 0.0 ? 20 : 0);
	vec3 cl = abs(COLOR.rgb);
	int part = int(pa * 10.0 + 0.5);
	int tag = int(UV2.x);
	float wt = clamp(fract(UV2.x) / 0.98, 0.0, 1.0);
	pat = vec3(0.0); dust = 1.0;
	if (part >= 8) {
		tint = mix(to_linear(cl), cl, 0.12);
		dust = 0.74 + 0.26 * smoothstep(0.0, 0.45, VERTEX.y);      // الطرف التحت مغبّر
		if (part < 10) { vec3 a0, a1, a2; tobe(cl, seed, tint, a0, a1, a2); pat = a0; print_c = a1; edge_c = a2; }
	}
	else if (part == 7) { vec3 q = to_linear(cl); tint = q * q * 0.26 + 0.010; }
	else if (part >= 6) tint = vec3(0.86, 0.83, 0.77);
	else if (part >= 4) tint = vec3(1.0);
	else tint = vec3(1.05, 1.0, 0.97) * (0.66 + fract(seed * 7.3) * 0.62);
	float t = TIME + seed * 40.0;
	if (tag == 9) {
		// بيبص يمين وشمال، وبيقيف شوية في كل جهة
		float a = (clamp(sin(t * 0.45) * 1.6, -1.0, 1.0) * 0.45 + sin(t * 1.1) * 0.05) * wt;
		float c = cos(a), s = sin(a);
		mat2 r = mat2(vec2(c, -s), vec2(s, c));
		VERTEX.z -= UV2.y; VERTEX.xz = r * VERTEX.xz; VERTEX.z += UV2.y;
		NORMAL.xz = r * NORMAL.xz;
	} else if (tag == 3 || tag == 4) {
		if (g == 2) {                                                 // البايع الواقف بيعرض بضاعتو بيدو المرفوعة
			float w = smoothstep(0.08, 0.24, VERTEX.z) * wt * smoothstep(0.1, 0.6, sin(t * 0.5));
			VERTEX.x += sin(t * 2.2) * 0.10 * w;
			VERTEX.y += (0.06 + 0.05 * sin(t * 2.2 + 1.0)) * w;
		}
		if ((g == 9 || g == 14) && fract(seed * 17.9) < 0.6) turn(VERTEX, NORMAL, UV2.y, wt * max(sin(t * (5.0 + fract(seed * 31.0) * 2.0)), 0.0) * 1.5);
	}
	if ((g == 9 || g == 14) && fract(seed * 17.9) < 0.6) VERTEX.y += max(sin(t * (5.0 + fract(seed * 31.0) * 2.0)), 0.0) * 0.17;      // أولاد بينطّطو ويلوحو بيديهم
	if (g == 20) VERTEX.y += abs(sin(TIME * 3.4)) * 0.035;             // الطابور بيدق خطوة واحدة
	float h = VERTEX.y * VERTEX.y;
	VERTEX.x += sin(t * 0.8) * 0.010 * h;
	VERTEX.z += sin(t * 1.7) * 0.005 * h;
	fire = g == 4 ? vec3(1.0, 0.42, 0.12) * w_lamps * clamp(NORMAL.z * 0.7 + 0.25, 0.0, 1.0) * (0.55 + 0.08 * sin(TIME * 11.0) * sin(TIME * 3.7)) : vec3(0.0);
	if (!present(g, seed)) VERTEX = vec3(0.0);      // في بيتو هسه: كل المثلثات بتبقى نقطة وما بتترسم
}

void fragment() {
	vec3 t = texture(atlas, UV).rgb;
	if (pat.z > 0.5) {
		float e = min(t.g, t.b);
		vec3 c = mix(tint, print_c, clamp((t.g - e) * pat.x + (t.b - e) * pat.y, 0.0, 1.0));
		ALBEDO = mix(c, edge_c, e) * t.r * dust;
	} else ALBEDO = tint * t * dust;
	EMISSION = ALBEDO * fire;
	ROUGHNESS = 1.0;
}
