// المطر: أسطوانة واحدة حوالين الكاميرا (weather.gd). قرايتين من صورة صغيرة: نقط قريبة ونقط بعيدة.
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform sampler2D streaks : filter_linear_mipmap, repeat_enable;
uniform vec3 tint = vec3(0.6, 0.65, 0.7);     // لون الأفق (بيغمق بالليل براهو)
uniform float amount = 0.0;
uniform float flash = 0.0;                    // برق

void fragment() {
	float r = texture(streaks, vec2(UV.x * 13.0, UV.y * 0.22 + TIME * 2.1)).r;
	float g = texture(streaks, vec2(UV.x * 23.0 + 0.37, UV.y * 0.34 + TIME * 2.6)).g;
	float ends = 1.0 - smoothstep(4.0, 7.5, abs(UV.y));        // بيختفي في السقف والقاع
	float a = (r * 0.46 + g * 0.30) * amount * ends;
	ALBEDO = mix(tint * 1.45 + 0.012, vec3(0.85, 0.90, 1.0), flash);
	ALPHA = clamp(a + flash * 0.30 * smoothstep(-2.4, 0.5, UV.y), 0.0, 0.75);
}
