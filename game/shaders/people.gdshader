// ناس المدينة: ألفا اللون = نوع الحتة (people.gd). لون النسخة للقماش بس. النفَس ولفّة الراس هنا، من غير عضام.
shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_disabled;

global uniform float w_hour;
global uniform float w_lamps;
uniform float hot = 0.0;       // الصيف: بيسهرو في الحوش
uniform float rain = 0.0;
uniform vec4 when_t[54];       // People.WHEN: 3 لكل مجموعة

varying flat vec3 col;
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

void vertex() {
	float seed = fract(dot(MODEL_MATRIX[3].xz, vec2(0.137, 0.219)));
	float pa = COLOR.a;
	int g = 0;
	for (int i = 0; i < 4 && pa > 1.1; i++) { pa /= 12.0; g++; }
	g += (COLOR.r < 0.0 ? 5 : 0) + (COLOR.g < 0.0 ? 10 : 0) + (COLOR.b < 0.0 ? 20 : 0);
	vec3 cl = abs(COLOR.rgb);
	int part = int(pa * 10.0 + 0.5);
	bool head = part % 2 == 1 && part != 7;
	if (head) part += 1;
	float skin = 0.75 + fract(seed * 7.3) * 0.6;
	if (part >= 10) col = mix(to_linear(cl), cl, 0.18) * (0.72 + 0.28 * smoothstep(0.0, 0.45, VERTEX.y));     // الطرف التحت مغبّر
	else if (part >= 8) col = vec3(0.10, 0.052, 0.024);
	else if (part == 7) { vec3 q = to_linear(cl); col = q * q * 0.26 + 0.006; }
	else if (part >= 6) col = vec3(0.80, 0.77, 0.70);
	else if (part >= 4) col = vec3(0.010, 0.007, 0.005);
	else col = vec3(0.25, 0.125, 0.068) * skin;
	float t = TIME + seed * 40.0;
	if (head) {
		// بيبص يمين وشمال، وبيقيف شوية في كل جهة
		float a = clamp(sin(t * 0.45) * 1.6, -1.0, 1.0) * 0.45 + sin(t * 1.1) * 0.05;
		float c = cos(a), s = sin(a);
		VERTEX.xz = mat2(vec2(c, -s), vec2(s, c)) * VERTEX.xz;
		NORMAL.xz = mat2(vec2(c, -s), vec2(s, c)) * NORMAL.xz;
	}
	if (g == 2 && !head && VERTEX.y > 0.9 && VERTEX.y < 1.25) {      // البايع الواقف بيعرض بضاعتو بيدو
		float w = smoothstep(0.17, 0.25, VERTEX.z) * smoothstep(0.1, 0.6, sin(t * 0.5));
		VERTEX.x += sin(t * 2.2) * 0.12 * w;
		VERTEX.y += (0.10 + 0.07 * sin(t * 2.2 + 1.0)) * w;
		VERTEX.z += 0.06 * w;
	}
	if ((g == 9 || g == 14) && fract(seed * 17.9) < 0.6) {            // أولاد بينطّطو ويلوحو بيديهم
		float j = max(sin(t * (5.0 + fract(seed * 31.0) * 2.0)), 0.0);
		VERTEX.y += j * 0.17;
		float up = smoothstep(0.12, 0.2, abs(VERTEX.x)) * step(0.5, VERTEX.y) * step(VERTEX.y, 1.05);
		VERTEX.y += up * j * 0.12; VERTEX.x += sign(VERTEX.x) * up * j * 0.10;
	}
	if (g == 20) VERTEX.y += abs(sin(TIME * 3.4)) * 0.035;             // الطابور بيدق خطوة واحدة
	float h = VERTEX.y * VERTEX.y;
	VERTEX.x += sin(t * 0.8) * 0.010 * h;
	VERTEX.z += sin(t * 1.7) * 0.005 * h;
	fire = g == 4 ? col * vec3(1.0, 0.42, 0.12) * w_lamps * clamp(NORMAL.z * 0.7 + 0.25, 0.0, 1.0) * (0.55 + 0.08 * sin(TIME * 11.0) * sin(TIME * 3.7)) : vec3(0.0);
	if (!present(g, seed)) VERTEX = vec3(0.0);      // في بيتو هسه: كل المثلثات بتبقى نقطة وما بتترسم
}

void fragment() {
	ALBEDO = col;
	EMISSION = fire;
	ROUGHNESS = 1.0;
}
