// علامة العجل على الأرض: INSTANCE_CUSTOM.x وقت ما اترسمت، y قوتها، z أسفلت (1) ولا تراب (0). بتروح براها بعد FADE ثانية.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform float clock = 0.0;
uniform float dark = 1.0;
varying float a;
varying float tar;

void vertex() {
	float age = clock - INSTANCE_CUSTOM.x;
	tar = INSTANCE_CUSTOM.z;
	vec4 v = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	a = INSTANCE_CUSTOM.y * (1.0 - smoothstep(14.0, 24.0, age)) * (1.0 - smoothstep(45.0, 70.0, -v.z)) * mix(0.42, 0.62, tar);
	POSITION = PROJECTION_MATRIX * vec4(v.xyz * 0.98, 1.0);      // بنقرّبها من الكاميرا شعرة عشان الأرض ما تقطعها
}

void fragment() {
	float x = abs(UV.x * 2.0 - 1.0);
	ALBEDO = mix(vec3(0.14, 0.075, 0.03), vec3(0.012), tar) * dark;
	ALPHA = a * (1.0 - smoothstep(0.7, 1.0, x)) * mix(0.78, 1.0, step(0.34, fract(x * 1.9 + 0.1)));
}
