// الهبوب: ستارة غبار بنية ماشة مع الريح، على نفس أسطوانة المطر. قرايتين من صورة الضوضاء.
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 tint = vec3(0.6, 0.45, 0.3);
uniform float amount = 0.0;

void fragment() {
	float u = abs(UV.x - 0.5) * 2.0;          // من جهة الريح (0) للجهة التانية (1): الغبار بيعدّي من الجنبين
	float n = texture(noise_tex, vec2(u * 1.6 - TIME * 0.42, UV.y * 0.09 + u * 0.25)).r;
	float s = texture(noise_tex, vec2(u * 0.9 - TIME * 0.85, UV.y * 0.75 - u * 0.5)).r;      // خيوط رمل سريعة
	float a = smoothstep(0.20, 0.85, n) * 0.40 + smoothstep(0.45, 0.90, s) * 0.22;
	ALBEDO = tint * (0.88 + s * 0.24);
	// تحت العين بيخف بالراحة، عشان ما يبان خط محل الأسطوانة بتقطع الأرض
	ALPHA = clamp((a + 0.08) * amount, 0.0, 0.7) * smoothstep(-2.2, 0.4, UV.y) * (1.0 - smoothstep(4.0, 7.9, UV.y) * 0.7);
}
