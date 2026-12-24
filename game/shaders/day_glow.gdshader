// وهج الفانوس القدّام واللمبة الحمرا ورا: مربعين في رسمة واحدة، دايماً مواجهين الكاميرا.
// UV2.x = نص المقاس، UV2.y = +1 قدّام و -1 ورا (بيبان من جهتو بس)
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform float power = 1.0;
uniform float brake = 0.0;
varying flat vec3 tint;

void vertex() {
	vec4 v = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	float face = dot(normalize(v.xyz), normalize(MODELVIEW_MATRIX[2].xyz)) * -UV2.y;
	tint = COLOR.rgb * power * smoothstep(-0.15, 0.45, face) * (UV2.y < 0.0 ? 0.6 + brake : 1.0);
	v.xy += (UV * 2.0 - 1.0) * UV2.x;
	v.xyz *= 1.0 - 0.12 / max(length(v.xyz), 1.0);
	POSITION = PROJECTION_MATRIX * v;
}

void fragment() {
	vec2 d = UV * 2.0 - 1.0;
	float k = max(1.0 - dot(d, d), 0.0);
	float k4 = k * k; k4 *= k4;
	ALBEDO = tint * (k * k * 0.22 + k4 * k4 * 1.6);
}
