// وش العدادات قدام السواق (cockpit.gd): كل الأرقام من العربية ذاتها. رسمة واحدة للعدادين.
// UV.x: 0..0.5 السرعة، 0.5..1 لفات المكنة. الصورة: الوشين فوق (432 من 640)، والأرقام 0..9 و R في الصف التحت.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
global uniform float w_day;
global uniform float w_lamps;
uniform sampler2D face : source_color, filter_linear_mipmap, repeat_disable;
uniform vec2 at = vec2(0.0);             // زاوية العقربين (راديان)
uniform ivec3 num = ivec3(-1, -1, 0);    // مئات وعشرات وآحاد (−1 = فاضي)
uniform int gear = 1;                    // 1..5، و10 = لورا
uniform vec2 lamp = vec2(0.0);           // نور العربية، فرامل اليد

float digit(vec2 p, vec2 o, vec2 s, int n, float lod) {
	vec2 q = (p - o) / s + 0.5;
	if (n < 0 || q.x < 0.0 || q.x > 1.0 || q.y < 0.0 || q.y > 1.0) return 0.0;
	return textureLod(face, vec2((float(n) + 0.12 + q.x * 0.76) * 93.0 / 1024.0, (484.0 + q.y * 130.0) / 640.0), lod).r;
}

void fragment() {
	vec2 px = vec2(UV.x * 1024.0, UV.y * 432.0);
	vec3 c = texture(face, vec2(UV.x, px.y / 640.0)).rgb;
	bool left = px.x < 512.0;
	vec2 p = px - vec2(left ? 256.0 : 768.0, 216.0);
	float ink = 0.0;
	float lod = max(log2(fwidth(px.y) * 1.2), 0.0);          // الصورة المصغّرة المناسبة للمسافة: الأرقام بتطلع ناعمة
	if (left) { for (int i = 0; i < 3; i++) ink = max(ink, digit(p, vec2(-43.0 + 43.0 * float(i), 136.0), vec2(43.0, 68.0), num[i], lod)); }
	else ink = digit(p, vec2(0.0, 136.0), vec2(43.0, 68.0), gear, lod);
	c = mix(c, vec3(1.0, 0.80, 0.42), ink);
	// العقرب
	float a = left ? at.x : at.y;
	vec2 d = vec2(cos(a), sin(a));
	float along = dot(p, d), side = abs(dot(p, vec2(-d.y, d.x)));
	float w = mix(7.0, 2.5, clamp(along / 180.0, 0.0, 1.0));
	float aa = fwidth(side) + 0.5;
	c = mix(c, vec3(0.92, 0.24, 0.07), (1.0 - smoothstep(w - aa, w + aa, side)) * step(-34.0, along) * step(along, 182.0));
	c = mix(vec3(0.02), c, smoothstep(17.0, 20.0, length(p)));
	// اللمبات بين العدادين
	vec2 q = px - vec2(512.0, 60.0);
	c = mix(c, vec3(0.10, 0.75, 0.25), lamp.x * (1.0 - smoothstep(17.0, 21.0, length(q))));
	c = mix(c, vec3(0.95, 0.10, 0.05), lamp.y * (1.0 - smoothstep(17.0, 21.0, length(q - vec2(0.0, 312.0)))));
	ALBEDO = c * mix(0.16, 0.85, w_day) + c * w_lamps * 0.65;
}
