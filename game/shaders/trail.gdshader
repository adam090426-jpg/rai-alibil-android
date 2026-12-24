// أثر خُف الجمل على الأرض (خُفين مدوّرين وضفرين). النور بيمشي لقدام عشان يوريك الاتجاه.
// INSTANCE_CUSTOM: x = ترتيب الأثر، y = 1 لو ماشي صاح و 0 لو غلط
shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform vec3 good : source_color = vec3(1.0, 0.80, 0.30);
uniform vec3 bad : source_color = vec3(1.0, 0.36, 0.16);
global uniform float w_day;
varying flat vec2 info;

void vertex() { info = INSTANCE_CUSTOM.xy; }

float pad(vec2 p, vec2 c, vec2 r) { return 1.0 - smoothstep(0.82, 1.0, length((p - c) / r)); }

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float a = max(pad(p, vec2(-0.36, 0.12), vec2(0.36, 0.66)), pad(p, vec2(0.36, 0.12), vec2(0.36, 0.66)));
	a = max(a, max(pad(p, vec2(-0.30, -0.72), vec2(0.12, 0.2)), pad(p, vec2(0.30, -0.72), vec2(0.12, 0.2))));
	float wave = fract(TIME * 0.9 - info.x * 0.075);
	float glow = 0.42 + 0.58 * smoothstep(0.6, 1.0, wave);
	ALBEDO = mix(bad, good, info.y) * mix(0.55, 1.0, w_day);
	ALPHA = a * glow * (1.0 - smoothstep(0.6, 1.0, info.x / 22.0)) * smoothstep(1.5, 4.0, length(VERTEX));
}
