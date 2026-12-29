// قزاز المرايات. live = 1: صورة حقيقية من ورا العربية. 0: قزاز عادي بلون السما والأرض (التلفونات الخفيفة).
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
global uniform float w_day;
uniform sampler2D view : source_color, filter_linear, repeat_disable;
uniform float live = 0.0;

void fragment() {
	vec3 c = mix(vec3(0.42, 0.52, 0.62), vec3(0.30, 0.22, 0.15), smoothstep(0.42, 0.62, UV2.y)) * mix(0.05, 0.75, w_day);
	if (live > 0.5) c = texture(view, UV).rgb * 0.92;
	ALBEDO = c;
}
