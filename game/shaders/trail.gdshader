// خط الدرب الأصفر على الأرض. الأسهم بتمشي لقدام عشان توريك الاتجاه.
// UV: x من −1 لـ 1 بالعرض، y = المتر على الدرب. COLOR: r = 1 ماشي صاح و 0 غلط، g = نص العرض، a = بيبهت في الآخر
shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform vec3 good : source_color = vec3(1.0, 0.80, 0.04);
uniform vec3 bad : source_color = vec3(1.0, 0.33, 0.12);
global uniform float w_day;

void fragment() {
	float x = abs(UV.x);
	float m = fract((UV.y + x * COLOR.g * 1.1) / 4.0 - TIME * 0.7);          // سهم كل 4 متر
	float arrow = smoothstep(0.0, 0.05, m) * (1.0 - smoothstep(0.26, 0.32, m)) * (1.0 - smoothstep(0.62, 0.74, x));
	float edge = smoothstep(0.80, 0.90, x);
	vec3 c = mix(bad, good, COLOR.r);
	ALBEDO = mix(mix(c, c * 0.62, edge), mix(c, vec3(1.0), 0.72), arrow) * mix(0.62, 1.0, w_day);
	ALPHA = mix(0.66, 0.95, max(arrow, edge)) * (1.0 - smoothstep(0.94, 1.0, x)) * COLOR.a * smoothstep(1.2, 3.5, length(VERTEX));
}
