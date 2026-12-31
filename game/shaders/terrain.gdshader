// الأرض: لون الرؤوس (من WorldData) + تفاصيل بإحداثيات العالم (ما بتتمطط أبداً) + طبقات حسب نوع الأرض:
//   UV.x  = حشيش ناشف   UV.y  = قاع الخور/الوادي (حصى ورمل)
//   UV2.x = تراب الطريق UV2.y = صخر الجبل
//   UV.y فوق الـ 1 = وسط الخور (الموية بتجري هناك)، وتحت الصفر = حوض الحفير
//   COLOR.a = وين الحشيش ممكن يقوم (0 = تراب مدقوق: حيشان وسوق وفريق)
// الفصول والبلل من WorldClock (w_green و w_wet). عند w_green = 0.42 الشكل هو القديم بالظبط.
// التفاصيل بتختفي بالبعد (عشان الأفق يكون نضيف وما في «رجفة»). detail=1: صخر ثلاثي الاتجاه للمنحدرات.
shader_type spatial;
render_mode diffuse_lambert, specular_disabled;

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D grain_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D ground_tex : filter_linear_mipmap, repeat_enable;   // detail_ground.png: سطوع، حصى، نورمال
uniform sampler2D soil_tex : filter_linear_mipmap_anisotropic, repeat_enable;   // صورة تربة حقيقية، ألفا = العلو
uniform sampler2D cover_tex : filter_linear_mipmap_anisotropic, repeat_enable;                // أحمر نور العشب، أخضر علوه، أزرق القش، ألفا وين القش
uniform vec3 soil_avg = vec3(0.1935, 0.1208, 0.0564);   // متوسط لون صورة التربة (خطي)
uniform int detail = 1;
uniform float fade_start = 35.0;
uniform float fade_end = 140.0;
// weather.gd و world_builder.gd بيغيّروهم
uniform vec3 sky_tint = vec3(0.50, 0.55, 0.60);   // لون السما في الموية
uniform float rain = 0.0;
uniform float pond = 0.6;                          // عمق حافة موية الحفير (0 فوق، 1 القاع)
global uniform float w_green;
global uniform float w_wet;

varying vec3 wpos;
varying vec3 wnor;
varying float sea2;     // أرض مفتوحة (ما مدقوقة)
varying vec4 sea;       // حشيش أخضر، قش الشتا، برك، موية الخور

vec3 to_linear(vec3 c) {
	return mix(pow((c + 0.055) / 1.055, vec3(2.4)), c / 12.92, step(c, vec3(0.04045)));
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnor = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	// كل حساب الفصول هنا (النقاط قليلة)، والبكسل بياخد النتيجة جاهزة
	float slope = 1.0 - wnor.y;
	float open = COLOR.a * (1.0 - UV2.x * 0.9) * (1.0 - min(abs(UV.y), 1.0)) * (1.0 - UV2.y * 0.6) * (1.0 - smoothstep(0.2, 0.5, slope));
	float dry = 1.0 - smoothstep(0.04, 0.42, w_green);
	float grow = smoothstep(0.42, 0.92, w_green);
	sea2 = COLOR.a;
	sea.x = grow * open * (1.45 - 0.45 * open);
	sea.y = dry * smoothstep(0.03, 0.16, w_green) * open;
	sea.z = w_wet * (1.0 - smoothstep(0.004, 0.02, slope)) * (1.0 - min(abs(UV.y), 1.0));
	sea.w = w_wet * smoothstep(0.42, 0.55, w_green);
	// الصيف: التربة باهتة ومن غير خضرة
	COLOR.rgb = mix(COLOR.rgb, vec3(0.75, 0.64, 0.50), dry * (1.0 - smoothstep(0.03, 0.25, w_green) * 0.6) * 0.66);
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
	float khor = clamp(UV.y, 0.0, 1.0);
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
	vec3 col = mix(vec3(dot(base, vec3(0.3, 0.59, 0.11))), base, 0.64) * vec3(1.26, 1.24, 1.24);
	col *= mix(vec3(0.84, 0.82, 0.82), vec3(1.14, 1.12, 1.06), smoothstep(0.32, 0.68, big * 0.6 + mid * 0.4));
	float amt = 1.0 - path * 0.35;
	// الصورة الحقيقية: بناخد تفاصيلها (لون ÷ متوسطها) فوق لون المنطقة. والحصى أخف في الحتات الناعمة
	vec4 so = texture(soil_tex, p * 0.43);
	vec3 rel = to_linear(so.rgb) / soil_avg;
	float stony = clamp(smoothstep(0.42, 0.62, mid) * 0.75 + rock + khor * 0.5, 0.25, 1.0) * amt;
	rel = mix(vec3(dot(rel, vec3(0.3333))), rel, 0.7);
	col *= mix(vec3(1.0), rel, stony * 0.68) * (0.94 + (b.r - 0.5) * (1.0 - b.g) * 0.5 * amt);
	// قاع الخور: رمل فاتح وتموج خفيف. لونو هنا ما من الرؤوس، وسطوعو محدود (0.38) عشان الشمس ما تحرقو أبيض
	if (khor > 0.01) {
		float ripple = sin(p.x * 0.55 + p.y * 0.35 + big * 9.0) * 0.5 + 0.5;
		float s = 0.90 + (big - 0.5) * 0.12 + (b.r - 0.5) * 0.35 + (fine - 0.5) * 0.7 * near + (ripple - 0.5) * 0.14 * near;
		col = mix(col, vec3(0.460, 0.395, 0.300) * clamp(s, 0.45, 1.0), smoothstep(0.0, 0.55, khor));
	}
	// حصى: رمادي وبني، أكتر في بقع معيّنة، وفي الخور والجبل
	float where = clamp(smoothstep(0.5, 0.66, mid) + khor * 0.8 + rock * 0.8, 0.0, 1.0) * (1.0 - path * 0.8);
	float peb = a.g * where * near;
	col = mix(col, vec3(0.30, 0.235, 0.18) * (0.55 + fine * 1.1), peb * 0.3);
	float peb2 = b.g * max(khor, rock) * mix(0.4, 1.0, near);
	col = mix(col, vec3(0.33, 0.28, 0.23) * (0.5 + b.r), peb2 * 0.7);

	// حشيش ناشف: قش على الأرض
	vec4 cv = texture(cover_tex, vec2(p.x * 0.94 - p.y * 0.34, p.x * 0.34 + p.y * 0.94) * 0.62);
	float patchy = b.r * 0.55 + mid * 0.45;
	float litter = clamp(smoothstep(0.34, 0.62, patchy) * (0.35 + grass * 0.65) + sea.y * 0.5, 0.0, 1.0) * (1.0 - path * 0.75) * (1.0 - khor) * (1.0 - rock * 0.7) * min(sea2 * 1.6, 1.0);
	col = mix(col, vec3(0.50, 0.37, 0.19) * (0.35 + cv.b * 0.75), cv.a * litter * 0.75);
	// الفصل: خضرة الخريف، وقش الشتا (نفس قراءات الصور الفوق)
	float cov = patchy;
	float gr = smoothstep(0.86 - sea.x * 0.58, 1.02 - sea.x * 0.58, cov) * min(sea.x * 4.0, 1.0);
	// الخلط بعلو العشب: الأطراف بتطلع خُصل، ما تدريج مغبّش
	float gd = gr * 0.85;
	float gm = smoothstep(0.78 - gd, 1.22 - gd, cv.g) * step(0.01, gr);
	vec3 gcol = mix(vec3(0.120, 0.190, 0.048), vec3(0.235, 0.250, 0.085), smoothstep(0.3, 0.7, big * 0.6 + b.r * 0.4));
	col = mix(col, gcol * (0.50 + cv.r * 1.1), gm * 0.9);
	float dd = smoothstep(0.30, 0.66, cov) * sea.y * 0.72;
	float dm = smoothstep(0.78 - dd, 1.22 - dd, cv.g);
	col = mix(col, vec3(0.36, 0.265, 0.13) * (0.55 + cv.r * 1.0), dm * 0.8);

	// الجبال: أغمق ومحببة
	col *= 1.0 - smoothstep(0.15, 0.6, slope) * 0.22 * (0.7 + fine * 0.6);
	col = mix(col, col * vec3(0.95, 0.96, 1.0) * (0.85 + fine * 0.3), rock * 0.5);

	// البلل: التراب بيغمق، والموية بتقيف في الواطي (من غير انعكاس حقيقي: لون السما حسب زاوية النظر)
	col *= 1.0 - w_wet * 0.24;
	float low = 0.30 + 0.09 * sea.z;               // البرك بتكبر وبتنشف مع البلل
	float water = (1.0 - smoothstep(low - 0.03, low, mid * 0.6 + big * 0.4 + gr * 0.03)) * min(sea.z * 4.0, 1.0);
	float run = smoothstep(0.0, 0.14, UV.y - 2.05 + sea.w * 1.2 + (mid - 0.5) * 0.45) * step(1.0 - khor, 0.5) * min(sea.w * 5.0, 1.0);
	water = max(water, run);
	if (UV.y < -0.03) {        // حوض الحفير: طين مبلول جنب الموية، ومشقق في الحتة النشفت
		float up = pond + UV.y;                      // فوق سطح الموية بكم
		float bare = smoothstep(0.38, 0.5, -UV.y);
		col = mix(col, vec3(0.105, 0.070, 0.045) * (0.7 + fine * 0.6), (1.0 - smoothstep(0.0, 0.09, up)) * 0.85);
		float crack = bare * smoothstep(0.05, 0.11, up) * near * (1.0 - w_wet) * smoothstep(0.61, 0.70, pond);
		if (crack > 0.01) {
			vec2 q = p * 1.1 + (fine - 0.5) * 0.18;
			vec2 c = floor(q);
			float d1 = 9.0;
			float d2 = 9.0;
			for (int i = 0; i < 9; i++) {
				vec2 k = c + vec2(float(i % 3) - 1.0, float(i / 3) - 1.0);
				vec2 h = fract(sin(vec2(dot(k, vec2(12.7, 31.1)), dot(k, vec2(26.9, 18.3)))) * 437.58);
				float d = length(k + h - q);
				if (d < d1) { d2 = d1; d1 = d; } else if (d < d2) { d2 = d; }
			}
			col = mix(col, vec3(0.40, 0.30, 0.21) * (0.7 + fine * 0.6), crack * 0.7);
			col *= 1.0 - (1.0 - smoothstep(0.02, 0.10, d2 - d1)) * 0.65 * crack;
		}
	}
	if (water > 0.01) {
		vec3 v = normalize(VERTEX);
		float f = 1.0 - abs(dot(v, (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz));
		float glint = sin(p.x * 2.3 + big * 22.0 - TIME * 2.6) * sin(p.y * 1.9 + mid * 15.0 + TIME * 1.7);
		vec3 wc = mix(vec3(0.26, 0.205, 0.14), sky_tint, clamp(0.08 + f * f * f * 0.88 + glint * 0.09 * run, 0.0, 1.0));
		if (rain * near > 0.05) {       // دواير نقط المطر
			vec2 q = p * 4.0;
			vec2 c = floor(q);
			float h = fract(sin(dot(c, vec2(12.9, 78.2))) * 437.5);
			float t = fract(TIME * 1.3 + h * 7.0);
			wc += (1.0 - smoothstep(0.0, 0.07, abs(length(q - c - 0.5) - t * 0.45))) * (1.0 - t) * 0.22 * near * rain;
		}
		col = mix(col, wc, water * 0.94);
	}
	ALBEDO = col;

	// نورمال من نفس الصورة (من غير قراءة زيادة): الحبيبات والحصى بتمسك الضوء
	near *= 1.0 - water;
	if (near > 0.01) {
		vec2 nb = b.ba - 0.5;
		nb = vec2(nb.x * 0.8 + nb.y * 0.6, -nb.x * 0.6 + nb.y * 0.8);
		vec2 n2 = ((a.ba - 0.5) * (0.7 + where * 0.7) + nb * (1.0 - b.g) * 0.5) * near * (1.0 - path * 0.4);
		NORMAL = normalize((VIEW_MATRIX * vec4(normalize(wnor + vec3(n2.x, 0.0, n2.y)), 0.0)).xyz);
	}
	ROUGHNESS = 1.0;
}
