// خامة البيوت والحيطان والخشب والقماش: لون الرؤوس × لون النسخة + ملمس طين حقيقي (detail_wall.png).
// الإسقاط بإحداثيات الجسم نفسه (متر)، فالملمس ما بيتمطط مع الحيطان الطويلة وما بيزحلق مع الحيوانات.
shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_disabled;

uniform sampler2D detail_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0);
uniform float amount = 1.0;       // قوة الملمس
uniform float cracks = 1.0;       // 0 = قماش أو شعر (من غير تشققات)
uniform float grime = 1.0;        // تراب تحت الحيطة

global uniform float w_wet;

varying vec3 lp;                  // مكان النقطة في الجسم بالمتر
varying vec3 ln;
varying vec2 off;
varying flat vec3 mx;
varying flat vec3 my;
varying flat vec3 mz;

vec3 to_linear(vec3 c) {
	return mix(pow((c + 0.055) / 1.055, vec3(2.4)), c / 12.92, step(c, vec3(0.04045)));
}

void vertex() {
	vec3 s = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	lp = VERTEX * s;
	ln = NORMAL;
	mx = MODEL_MATRIX[0].xyz / s.x; my = MODEL_MATRIX[1].xyz / s.y; mz = MODEL_MATRIX[2].xyz / s.z;
	off = fract(MODEL_MATRIX[3].xz * 0.137);
}

void fragment() {
	vec3 a = abs(ln);
	vec2 uv;
	vec3 tx;
	vec3 ty;
	if (a.y > a.x && a.y > a.z) { uv = lp.xz; tx = vec3(1.0, 0.0, 0.0); ty = vec3(0.0, 0.0, 1.0); }
	else if (a.x > a.z) { uv = vec2(lp.z, -lp.y); tx = vec3(0.0, 0.0, 1.0); ty = vec3(0.0, -1.0, 0.0); }
	else { uv = vec2(lp.x, -lp.y); tx = vec3(1.0, 0.0, 0.0); ty = vec3(0.0, -1.0, 0.0); }
	vec4 t = texture(detail_tex, uv * 0.36 + off);
	float near = (1.0 - smoothstep(25.0, 90.0, length(VERTEX))) * amount;
	vec3 c = to_linear(COLOR.rgb) * tint;
	c = mix(c, COLOR.rgb * tint, 0.6) * 0.9;
	c = mix(vec3(dot(c, vec3(0.3, 0.59, 0.11))), c, 0.82);
	c *= 1.0 + (t.r + t.g * 0.2 * (1.0 - cracks) - 0.5) * 1.15 * mix(0.45, 1.0, near) * amount;
	// تراب وطين مرشوش تحت، وحد متعرّج
	float low = 1.0 - smoothstep(0.1, 0.95 + (t.r - 0.5) * 1.6, lp.y);
	c = mix(c, c * vec3(0.70, 0.56, 0.45), low * 0.75 * grime * step(a.y, 0.7));
	c *= 1.0 - w_wet * (0.12 + 0.22 * smoothstep(0.42, 0.62, t.r + a.y * 0.2));      // مبلول: أغمق، وببقع
	ALBEDO = c;
	ROUGHNESS = 1.0;
	vec2 n2 = (t.ba - 0.5) * 1.1 * near * mix(1.0 - t.g, 1.0, cracks);
	// ميل النورمال: اتجاهات الجسم (بدون تكبير) → الكاميرا
	mat3 m = mat3(mx, my, mz);   // من vertex() عشان MultiMesh: هناك بس فيها دوران النسخة
	NORMAL = normalize(NORMAL + mat3(VIEW_MATRIX) * (m * (tx * n2.x + ty * n2.y)));
}
