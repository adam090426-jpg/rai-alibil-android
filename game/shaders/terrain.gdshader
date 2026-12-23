// الأرض: لون الرؤوس (من WorldData) + تفاصيل بإحداثيات العالم (ما بتتمطط أبداً) + طبقات حسب نوع الأرض:
//   UV.x  = حشيش ناشف   UV.y  = قاع الخور/الوادي (حصى ورمل)
//   UV2.x = تراب الطريق UV2.y = صخر الجبل
// التفاصيل بتختفي بالبعد (عشان الأفق يكون نضيف وما في «رجفة»). detail=1: صخر ثلاثي الاتجاه للمنحدرات.
shader_type spatial;
render_mode diffuse_lambert, specular_disabled;

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D grain_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D ground_tex : filter_linear_mipmap, repeat_enable;   // detail_ground.png: سطوع، حصى، نورمال
uniform int detail = 1;
uniform float fade_start = 35.0;
uniform float fade_end = 140.0;

varying vec3 wpos;
varying vec3 wnor;

vec3 to_linear(vec3 c) {
	return mix(pow((c + 0.055) / 1.055, vec3(2.4)), c / 12.92, step(c, vec3(0.04045)));
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnor = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

// صخر: إسقاط من 3 اتجاهات عشان المنحدرات ما تتمطط
float tri(vec3 p, vec3 n, float s) {
	vec3 w = pow(abs(n), vec3(4.0));
	w /= (w.x + w.y + w.z);
	return texture(grain_tex, p.zy * s).r * w.x + texture(grain_tex, p.xz * s).r * w.y + texture(grain_tex, p.xy * s).r * w.z;
}

void fragment() {
	float dist = length(VERTEX);
	float near = 1.0 - smoothstep(fade_start, fade_end, dist);        // 1 قريب، 0 بعيد
	float grass = UV.x;
	float khor = UV.y;
	float path = UV2.x;
	float rock = UV2.y;
	float slope = 1.0 - wnor.y;

	vec3 base = to_linear(COLOR.rgb);
	vec2 p = wpos.xz;
	float big = texture(noise_tex, p * 0.011).r;
	float mid = texture(noise_tex, p * 0.083 + 0.37).r;
	// الملمس الحقيقي بمقاسين ملفوفين (عشان التكرار ما يبين): 2.6 م و 9 م
	vec4 a = texture(ground_tex, p * 0.385);
	vec4 b = texture(ground_tex, vec2(p.x * 0.8 - p.y * 0.6, p.x * 0.6 + p.y * 0.8) * 0.111);
	float fine = a.r;
	float steep = smoothstep(0.18, 0.5, slope) * float(detail);
	if (steep > 0.01) fine = mix(fine, tri(wpos, wnor, 0.45), steep);

	// لون التربة: مناطق رمل فاتح ومناطق طين، من غير برتقالي صارخ
	vec3 col = mix(vec3(dot(base, vec3(0.3, 0.59, 0.11))), base, 0.60) * vec3(1.20, 1.20, 1.30);
	col *= mix(vec3(0.86, 0.84, 0.84), vec3(1.14, 1.12, 1.06), smoothstep(0.32, 0.68, big * 0.6 + mid * 0.4));
	float amt = 1.0 - path * 0.35;
	col *= 1.0 + (b.r - 0.5) * (1.0 - b.g) * 0.6 * mix(0.4, 1.0, near) * amt + (fine - 0.5) * 1.0 * near * amt;
	// حصى: رمادي وبني، أكتر في بقع معيّنة، وفي الخور والجبل
	float where = clamp(smoothstep(0.5, 0.66, mid) + khor * 0.8 + rock * 0.8, 0.0, 1.0) * (1.0 - path * 0.8);
	float peb = a.g * where * near;
	col = mix(col, vec3(0.30, 0.235, 0.18) * (0.55 + fine * 1.1), peb * 0.85);
	float peb2 = b.g * max(khor, rock) * mix(0.4, 1.0, near);
	col = mix(col, vec3(0.33, 0.28, 0.23) * (0.5 + b.r), peb2 * 0.7);

	// حشيش ناشف: قش على الأرض
	float straw_m = smoothstep(0.44, 0.66, b.r * 0.6 + mid * 0.4) * grass;
	col = mix(col, vec3(0.42, 0.32, 0.15) * (0.55 + fine * 0.9), straw_m * 0.5);

	// قاع الخور: رمل فاتح وتموج خفيف
	if (khor > 0.01) {
		float ripple = sin(p.x * 0.55 + p.y * 0.35 + big * 9.0) * 0.5 + 0.5;
		col = mix(col, col * (1.06 + 0.1 * ripple * near), khor);
	}
	// الجبال: أغمق ومحببة
	col *= 1.0 - smoothstep(0.15, 0.6, slope) * 0.22 * (0.7 + fine * 0.6);
	col = mix(col, col * vec3(0.95, 0.96, 1.0) * (0.85 + fine * 0.3), rock * 0.5);
	ALBEDO = col;

	// نورمال من نفس الصورة (من غير قراءة زيادة): الحبيبات والحصى بتمسك الضوء
	if (near > 0.01) {
		vec2 nb = b.ba - 0.5;
		nb = vec2(nb.x * 0.8 + nb.y * 0.6, -nb.x * 0.6 + nb.y * 0.8);
		vec2 n2 = ((a.ba - 0.5) * (0.7 + where * 0.7) + nb * (1.0 - b.g) * 0.5) * near * (1.0 - path * 0.4);
		NORMAL = normalize((VIEW_MATRIX * vec4(normalize(wnor + vec3(n2.x, 0.0, n2.y)), 0.0)).xyz);
	}
	ROUGHNESS = 1.0;
}
