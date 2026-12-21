// الشجر والحشيش والشجيرات.
//  • الجذع والأغصان (UV.x < 0): لون الرؤوس × لون النسخة.
//  • «بطاقات» الأوراق (UV حقيقي): شكل الورقة من FoliageAtlas بقص الألفا (alpha scissor) — وظلها متقطع زي الحقيقي.
// الهوا بيحرّك الأطراف أكتر من التحت، والأوراق بترفرف شوية. ظل خفيف تحت (AO مزيّف).
shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_disabled;

uniform sampler2D atlas : filter_linear_mipmap, repeat_disable;
uniform float wind_amp = 0.012;
uniform float ao_height = 6.0;    // الارتفاع اللي فوقه ما في تغميق
uniform float ao_min = 0.55;
uniform float flutter = 0.04;

varying float ly;
varying float leafy;

vec3 to_linear(vec3 c) {
	return mix(pow((c + 0.055) / 1.055, vec3(2.4)), c / 12.92, step(c, vec3(0.04045)));
}

void vertex() {
	ly = VERTEX.y;
	leafy = UV.x >= 0.0 ? 1.0 : 0.0;
	vec3 wp = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float h = max(VERTEX.y, 0.0);
	float ph = TIME * 1.6 + wp.x * 0.21 + wp.z * 0.17;
	float sway = sin(ph) + 0.4 * sin(ph * 2.3 + 1.7);
	VERTEX.x += sway * wind_amp * pow(h, 1.5);
	VERTEX.z += cos(ph * 0.8) * wind_amp * 0.5 * pow(h, 1.5);
	// رفرفة الأوراق (كل ركن بزمن مختلف)
	float f = sin(TIME * 5.3 + VERTEX.x * 2.1 + VERTEX.z * 1.7 + wp.x) * flutter * leafy;
	VERTEX.y += f;
	VERTEX.x += f * 0.6;
}

void fragment() {
	// زي خامة المباني (عشان الشجر ما يطلع أغمق منها)
	vec3 col = mix(to_linear(COLOR.rgb), COLOR.rgb * 0.8, 0.75);
	col *= mix(ao_min, 1.0, clamp(ly / ao_height, 0.0, 1.0));
	if (leafy > 0.5) {
		vec4 t = texture(atlas, UV);
		col *= mix(0.62, 1.22, t.r);
		ALPHA = t.a;
		// بالبعد الـ mipmaps بتخفف الألفا → نقلل حد القص عشان الشجرة ما «تتفرتق»
		ALPHA_SCISSOR_THRESHOLD = mix(0.5, 0.22, clamp(length(VERTEX) / 140.0, 0.0, 1.0));
		// النورمال الكروية لازم تفضل لبرّه من الوشين (عشان ما في جنب مظلم)
		if (!FRONT_FACING) NORMAL = -NORMAL;
	} else if (!FRONT_FACING) {
		col *= 0.75;
	}
	ALBEDO = col;
	ROUGHNESS = 1.0;
}
