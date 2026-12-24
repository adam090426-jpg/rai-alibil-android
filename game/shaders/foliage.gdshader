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
// الفصول (world_builder.gd بيحددها لكل نوع). كلها صفر = الشجرة ما بتتغيّر
uniform vec3 green_col = vec3(0.45, 0.60, 0.22);   // لون الخريف
uniform vec3 dry_col = vec3(0.78, 0.68, 0.46);     // لون الصيف
uniform float s_green = 0.0;     // كم بتخضر في الخريف
uniform float s_dry = 0.0;       // كم بتنشف في الصيف
uniform float s_size = 0.0;      // كم بتكبر في الخريف وبتقصر في الصيف
uniform float s_drop = 0.0;      // كم من النسخ بتختفي في الصيف
uniform vec3 bare_at = vec3(0.0);   // y > 0: الورق بيقع في الجفاف (بيتلمّ في النقطة دي)
global uniform float w_green;
global uniform float w_wet;

varying float ly;
varying float leafy;

vec3 to_linear(vec3 c) {
	return mix(pow((c + 0.055) / 1.055, vec3(2.4)), c / 12.92, step(c, vec3(0.04045)));
}

void vertex() {
	ly = VERTEX.y;
	leafy = UV.x >= 0.0 ? 1.0 : 0.0;
	vec3 wp = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	// الفصل: عند w_green = 0.42 ما في أي تغيير
	float grow = smoothstep(0.42, 0.92, w_green);
	float dry = 1.0 - smoothstep(0.04, 0.42, w_green);
	float lum = dot(COLOR.rgb, vec3(0.3, 0.59, 0.11));
	COLOR.rgb = mix(COLOR.rgb, green_col * (0.45 + lum * 0.8), grow * s_green * leafy);
	COLOR.rgb = mix(COLOR.rgb, dry_col * (0.45 + lum * 0.8), dry * s_dry * leafy);
	COLOR.rgb *= 1.0 - w_wet * 0.14;
	float keep = smoothstep(-0.06, 0.06, fract(wp.x * 0.731 + wp.z * 0.577) - dry * s_drop + 0.07 * (1.0 - dry));
	float leaf_on = smoothstep(0.17, 0.40, w_green);
	if (bare_at.y > 0.0) VERTEX = mix(bare_at, VERTEX, mix(1.0, leaf_on, leafy));
	VERTEX *= keep * vec3(1.0 + s_size * (0.6 * grow - 0.25 * dry), 1.0 + s_size * (grow - 0.6 * dry), 1.0 + s_size * (0.6 * grow - 0.25 * dry));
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
	col *= mix(leafy > 0.5 ? ao_min : max(ao_min, 0.85), 1.0, clamp(ly / ao_height, 0.0, 1.0));
	if (UV.x > 1.5) {          // قلب التاج: ملمس ورق من غير قص، وغامق شوية (ضل جوّه)
		col *= mix(0.3, 1.0, texture(atlas, UV - vec2(2.0, 0.0)).r);
		if (!FRONT_FACING) NORMAL = -NORMAL;
	} else if (leafy > 0.5) {
		vec4 t = texture(atlas, UV);
		col *= mix(0.62, 1.22, t.r);
		ALPHA = t.a;
		// بالبعد الـ mipmaps بتخفف الألفا → نقلل حد القص عشان الشجرة ما «تتفرتق»
		ALPHA_SCISSOR_THRESHOLD = mix(0.5, 0.3, clamp(length(VERTEX) / 140.0, 0.0, 1.0));
		// النورمال الكروية لازم تفضل لبرّه من الوشين (عشان ما في جنب مظلم)
		if (!FRONT_FACING) NORMAL = -NORMAL;
	} else if (!FRONT_FACING) {
		col *= 0.75;
	}
	ALBEDO = col;
	ROUGHNESS = 1.0;
}
