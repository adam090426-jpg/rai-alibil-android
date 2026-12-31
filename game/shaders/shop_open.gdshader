// الدكان الفاتح: جوه غامق وأرفف وبضاعة وضلفتين مفتوحات، فوق باب الدكان المقفول. بيختفي لما يقفل (People.shop_open).
// UV = أحمر وأخضر، UV2.x = أزرق، UV2.y = 1 للضلفة (لون الباب نفسو من لون النسخة)
shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_disabled;
global uniform float w_hour;
global uniform float w_lamps;
uniform bool closed_door = false;      // خامة الباب المقفول (HallShops): بتبان لما المحل يكون قافل بس
varying flat vec3 col;
varying flat float glow;

bool open(float s) {
	float h = w_hour;
	float a = fract(s * 13.7), b = fract(s * 5.3), c = fract(s * 29.1);
	if (c > 0.86) return false;
	if (h < 6.7 + 1.3 * a || h > (c < 0.3 ? 20.0 + b : 17.2 + 1.6 * b)) return false;
	return !(c > 0.62 && h > 12.4 + a * 0.4 && h < 14.4 + 0.6 * b);
}

void vertex() {
	float s = fract(dot(MODEL_MATRIX[3].xz, vec2(0.137, 0.219)));
	col = pow(UV2.y > 0.5 ? COLOR.rgb : vec3(UV, UV2.x), vec3(2.2));
	glow = UV2.y > 0.5 || closed_door ? 0.0 : w_lamps;
	if (open(s) == closed_door) VERTEX = vec3(0.0);
}

void fragment() {
	ALBEDO = col;
	EMISSION = col * vec3(1.0, 0.72, 0.4) * glow * 0.9;
	ROUGHNESS = 1.0;
}
