// الطرق. UV.x عبر الطريق (0..1)، UV.y بالمتر على طول الطريق ÷ (2 × العرض)، UV2.x = نص العرض بالمتر.
//   paved = 0: ردمية (تراب مدقوق بصورة التربة الحقيقية، ودربين عربات).
//   paved = 1: زلط (طريق رئيسي): حواف متاكلة، رمل زاحف، خط أبيض مقطّع باهت، وترقيعات.
// التفاصيل كلها بإحداثيات العالم فما بتتمطط، وبتختفي بالبعد.
shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_disabled, depth_draw_never;

uniform sampler2D soil_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D asphalt_tex : filter_linear_mipmap_anisotropic, repeat_enable;   // أحمر زلط، أخضر آثار لساتك، أزرق حصى
uniform sampler2D grain_tex : filter_linear_mipmap, repeat_enable;
uniform float paved = 0.0;
uniform vec3 sky_tint = vec3(0.50, 0.55, 0.60);
global uniform float w_green;
global uniform float w_wet;

varying vec3 wpos;

vec3 to_linear(vec3 c) {
	return mix(pow((c + 0.055) / 1.055, vec3(2.4)), c / 12.92, step(c, vec3(0.04045)));
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// نفس المكان في الشاشة، أقرب في العمق بـ 0.8%: الأرض ما تطلع فوق الشارع، من غير ما نرفعو من تحت العجل
	POSITION = PROJECTION_MATRIX * vec4((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz * 0.992, 1.0);
}

void fragment() {
	vec2 p = wpos.xz;
	float hw = UV2.x;
	float x = (UV.x - 0.5) * 2.0 * hw;          // متر من نص الطريق
	float s = UV.y * 4.0 * hw;                  // متر على طول الطريق
	float ax = abs(x);
	vec3 as = texture(asphalt_tex, p * 0.26).rgb;
	vec3 so = to_linear(texture(soil_tex, p * 0.37).rgb) / vec3(0.1935, 0.1208, 0.0564);
	float big = texture(grain_tex, p * 0.021).r;
	float edge_n = texture(grain_tex, p * 0.13 + 0.4).r;
	float f = 1.0 - abs(dot(normalize(VERTEX), (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz));
	float dry = 1.0 - smoothstep(0.03, 0.4, w_green);
	// تراب مدقوق فاتح
	vec3 dirt = mix(vec3(0.62, 0.47, 0.31), vec3(0.68, 0.545, 0.39), dry) * mix(vec3(1.0), so, 0.55) * (0.88 + big * 0.24) * (0.80 + as.b * 0.4);
	float alpha;
	vec3 col;
	float pud;
	if (paved > 0.5) {
		float aw = hw - 0.9 + (edge_n - 0.5) * 0.9;                         // حافة الزلط المتاكلة
		float on = 1.0 - smoothstep(aw - 0.12, aw + 0.06, ax);
		vec3 tar = vec3(0.46, 0.45, 0.435) * (0.45 + as.r * 1.0) * (0.70 + as.g * 0.6);
		tar *= 1.0 - 0.14 * (1.0 - smoothstep(0.25, 0.75, abs(ax - 1.55)));  // درب اللساتك
		float patch_m = smoothstep(0.70, 0.73, texture(grain_tex, floor(vec2(s / 3.1, x / 1.7)) * 0.37 + 0.11).r);
		tar *= 1.0 - patch_m * 0.22;                                        // ترقيعة
		float dash = step(fract(s / 9.0), 0.36) * (1.0 - smoothstep(0.055, 0.075, ax));
		tar = mix(tar, vec3(0.82, 0.80, 0.74), dash * smoothstep(0.34, 0.52, as.r * 0.6 + edge_n * 0.4) * 0.85);
		float sand = smoothstep(0.35, 1.0, ax / aw) * smoothstep(0.38, 0.70, big * 0.5 + edge_n * 0.5) + smoothstep(aw - 0.7, aw, ax) * 0.5;
		tar = mix(tar, dirt, clamp(sand * (0.45 + as.b), 0.0, 0.9));
		col = mix(dirt * 0.92, tar, on);
		alpha = mix(1.0 - smoothstep(aw + 0.1, hw, ax + (edge_n - 0.5) * 0.4), 1.0, on);
		pud = (1.0 - smoothstep(0.24, 0.36, edge_n)) * w_wet * mix(1.0, 0.5, on);
		col *= 1.0 - w_wet * 0.42;
		col = mix(col, sky_tint, on * w_wet * f * f * f * 0.45);
	} else {
		float u = ax / hw;
		float rut = 1.0 - smoothstep(0.05, 0.24, abs(u - 0.4));
		col = dirt * (1.0 - rut * 0.13) * (1.0 + (1.0 - smoothstep(0.0, 0.2, u)) * 0.05);
		col = mix(col, col * vec3(0.64, 0.56, 0.49), w_wet);
		alpha = (1.0 - smoothstep(0.55 + (edge_n - 0.5) * 0.45, 0.98, u)) * 0.92;
		pud = (1.0 - smoothstep(0.22, 0.42, edge_n + as.b * 0.12 - rut * 0.14)) * w_wet;
	}
	col = mix(col, mix(vec3(0.28, 0.22, 0.155), sky_tint, 0.12 + f * f * f * 0.8), pud * 0.85);
	ALBEDO = col;
	ALPHA = alpha;
	ROUGHNESS = 1.0;
}
