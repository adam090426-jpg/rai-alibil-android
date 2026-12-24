// عمود نور فوق الوجهة (بيبان من بعيد)
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform vec3 tint : source_color = vec3(1.0, 0.72, 0.28);
global uniform float w_day;
void fragment() {
	float up = 1.0 - UV.y;
	float edge = pow(abs(dot(normalize(NORMAL), normalize(VIEW))), 1.6);
	ALBEDO = tint * mix(0.85, 1.0, w_day);      // بالليل نور هادي
	ALPHA = edge * pow(1.0 - up, 1.4) * (0.42 + 0.1 * sin(TIME * 2.2 - up * 9.0));
}
