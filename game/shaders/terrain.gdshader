// الأرض: لون الرؤوس (من WorldData) + تفاصيل بإحداثيات العالم (ما بتتمطط أبداً) + طبقات حسب نوع الأرض:
//   UV.x  = حشيش ناشف   UV.y  = قاع الخور/الوادي (حصى ورمل)
//   UV2.x = تراب الطريق UV2.y = صخر الجبل
// التفاصيل بتختفي بالبعد (عشان الأفق يكون نضيف وما في «رجفة»). detail=1: نورمال دقيقة + صخر ثلاثي الاتجاه.
shader_type spatial;
render_mode diffuse_lambert, specular_disabled;

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D grain_tex : filter_linear_mipmap, repeat_enable;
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
	float mid_f = 1.0 - smoothstep(fade_start * 2.0, fade_end * 2.2, dist);
	float grass = UV.x;
	float khor = UV.y;
	float path = UV2.x;
	float rock = UV2.y;
	float slope = 1.0 - wnor.y;

	vec3 base = to_linear(COLOR.rgb);
	vec2 p = wpos.xz;
	float big = texture(noise_tex, p * 0.012).r;
	float mid = texture(noise_tex, p * 0.09 + 0.37).r;
	float fine = texture(grain_tex, p * 0.55).r;
	float steep = smoothstep(0.18, 0.5, slope) * float(detail);
	if (steep > 0.01) fine = mix(fine, tri(wpos, wnor, 0.45), steep);
	// الطريق والقاع أنعم شوية
	float fine_amt = 0.22 * (1.0 - path * 0.6);
	float d = 1.0 + (big - 0.5) * 0.26 + (mid - 0.5) * 0.28 * mid_f + (fine - 0.5) * fine_amt * near;
	vec3 col = base * d;
	col = mix(vec3(dot(col, vec3(0.3, 0.59, 0.11))), col, 0.7) * 0.92;

	// حشيش ناشف: خطوط قش في اتجاه الهوا
	float straw = texture(grain_tex, p * vec2(0.9, 0.22) + 0.13).r;
	float straw_m = smoothstep(0.42, 0.7, straw) * grass * near;
	col = mix(col, col * vec3(1.22, 1.14, 0.9), straw_m * 0.55);

	// قاع الخور: رمل فاتح + حصى بمقاسين + تموج خفيف
	if (khor > 0.01) {
		float g1 = smoothstep(0.7, 0.78, texture(grain_tex, p * 0.36 + 0.21).r);
		float g2 = smoothstep(0.74, 0.8, texture(grain_tex, p * 1.3 + 0.7).r);
		float ripple = sin(p.x * 0.55 + p.y * 0.35 + big * 9.0) * 0.5 + 0.5;
		vec3 sand = col * (1.0 + 0.06 * ripple * near);
		sand = mix(sand, sand * vec3(0.72, 0.68, 0.64), g1 * 0.55 * near);
		sand = mix(sand, sand * 1.28, g2 * 0.4 * near);
		col = mix(col, sand, khor);
	}
	// تراب الطريق: حبيبات أفتح
	col = mix(col, col * (1.04 + (fine - 0.5) * 0.12), path * 0.6);

	// حصى صغير عام
	float peb = smoothstep(0.72, 0.8, texture(grain_tex, p * 0.21 + 0.5).r);
	col = mix(col, col * 1.32 + vec3(0.02, 0.015, 0.01), peb * 0.3 * near * (1.0 - khor));
	// الجبال: أغمق ومحببة
	col *= 1.0 - smoothstep(0.15, 0.6, slope) * 0.22 * (0.7 + fine * 0.6);
	col = mix(col, col * vec3(0.95, 0.96, 1.0) * (0.85 + fine * 0.3), rock * 0.5);
	ALBEDO = col;

	// نورمال دقيقة (تراب وحصى) — قريب بس
	if (detail == 1 && near > 0.01) {
		float e = 0.35;
		float h0 = texture(grain_tex, p * 0.55).r;
		float hx = texture(grain_tex, (p + vec2(e, 0.0)) * 0.55).r;
		float hz = texture(grain_tex, (p + vec2(0.0, e)) * 0.55).r;
		float k = (0.9 + khor * 1.2 + rock * 0.8 - path * 0.5) * near;
		vec3 n = normalize(wnor + vec3(h0 - hx, 0.0, h0 - hz) * k);
		NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	}
	ROUGHNESS = 1.0;
}
