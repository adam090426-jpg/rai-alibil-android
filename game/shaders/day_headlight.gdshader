// نور فانوس الموتر على الأرض: شبكة صغيرة بتاخد ارتفاع الأرض من h وبتنضاف فوقها. ما ضوء حقيقي، فما بتكلّف المشهد شي.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform sampler2D ground_tex : filter_linear_mipmap, repeat_enable;
uniform float h[18];
uniform float power = 1.0;
varying vec2 wp;

void vertex() {
	VERTEX.y = h[int(UV2.x + 0.5)] + 0.07;
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	// بنقرّبها من الكاميرا شعرة عشان الأرض ما تقطعها
	POSITION = PROJECTION_MATRIX * vec4((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz * 0.975, 1.0);
}

void fragment() {
	float x = UV.x * 2.0 - 1.0;
	float side = 1.0 - x * x;
	float far = 1.0 - UV.y;
	float a = side * side * smoothstep(0.0, 0.16, UV.y) * far * far;
	a += 0.55 * exp2(-(x * x * 7.0 + (UV.y - 0.20) * (UV.y - 0.20) * 40.0));      // البقعة القوية في النص
	a *= smoothstep(1.0, 0.75, UV.y) * smoothstep(0.0, 0.10, UV.y) * smoothstep(1.0, 0.8, abs(x));
	ALBEDO = vec3(0.50, 0.37, 0.215) * (0.35 + 1.3 * texture(ground_tex, wp * 0.385).r) * a * power;
}
