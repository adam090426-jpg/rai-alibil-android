// زنك مموّج لسقوف البيوت والدكاكين: لون النسخة + تمويج وألواح وصدا بالمتر الحقيقي (ما بيتمطط مع مقاس السقف).
// التمويج بيختفي بالبعد (15–45 م) عشان ما يرجف. من بعيد: لون وبقع ألواح بس.
shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_disabled;

uniform sampler2D detail_tex : filter_linear_mipmap, repeat_enable;

uniform sampler2D photo_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 sky_tint = vec3(0.50, 0.55, 0.60);
global uniform float w_wet;

varying vec2 lp;              // مكان النقطة في اللوح بالمتر (x عرض، z مع الميلة)
varying float top;
varying flat vec3 mx;
varying flat float seed;

vec3 to_linear(vec3 c) {
	return mix(pow((c + 0.055) / 1.055, vec3(2.4)), c / 12.92, step(c, vec3(0.04045)));
}

void vertex() {
	float sx = length(MODEL_MATRIX[0].xyz);
	lp = VERTEX.xz * vec2(sx, length(MODEL_MATRIX[2].xyz));
	mx = MODEL_MATRIX[0].xyz / sx;
	top = step(0.5, abs(NORMAL.y));
	seed = fract(dot(MODEL_MATRIX[3].xz, vec2(0.137, 0.219)));
}

void fragment() {
	float d = length(VERTEX);
	float near = (1.0 - smoothstep(15.0, 45.0, d)) * top;
	vec3 c = mix(to_linear(COLOR.rgb), COLOR.rgb, 0.45);
	// كل لوح 0.9 م ليهو درجة، والصدا نازل مع الميلة
	float sheet = fract(sin(floor(lp.x / 0.9) * 12.9 + seed * 78.2) * 437.5);
	float n = texture(detail_tex, vec2(lp.x * 0.23 + seed, lp.y * 0.07 + seed * 3.0)).r;
	c *= 0.86 + sheet * 0.2 + (n - 0.5) * 0.35;
	c = mix(c, vec3(0.30, 0.17, 0.10), smoothstep(0.60, 0.80, n + (sheet - 0.5) * 0.22) * 0.55);
	c *= 1.0 + (texture(photo_tex, vec2(lp.x * 0.42 + seed, lp.y * 0.21 + seed * 3.0)).a - 0.5) * 0.9 * top;
	float w = lp.x * 33.0;                   // موجة كل 19 سم
	c *= 1.0 + sin(w) * 0.13 * near;
	// مبلول: بيغمق وبيلمع بلون السما من الزوايا الواطية
	float f = 1.0 - abs(dot(normalize(VERTEX), NORMAL));
	c = mix(c * (1.0 - w_wet * 0.25), sky_tint, f * f * f * 0.65 * w_wet * top);
	ALBEDO = c;
	ROUGHNESS = 1.0;
	NORMAL = normalize(NORMAL + mat3(VIEW_MATRIX) * mx * cos(w) * 0.32 * near);
}
