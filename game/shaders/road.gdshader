// الطرق: UV.x عبر الطريق (0..1)، UV.y بالمتر على طول الطريق ÷ (2 × العرض) — عشان الخامة ما تتمطط في الطرق العريضة.
// الحواف متكسرة بضوضاء بإحداثيات العالم، والتفاصيل بتختفي بالبعد.
shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_disabled, depth_draw_never;

uniform sampler2D road_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D ground_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D grain_tex : filter_linear_mipmap, repeat_enable;

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec4 t = texture(road_tex, UV);
	float dist = length(VERTEX);
	float near = 1.0 - smoothstep(30.0, 120.0, dist);
	float g = texture(ground_tex, wpos.xz * 0.31).r;
	float edge_n = texture(grain_tex, wpos.xz * 0.13 + 0.4).r;
	// الحافة متعرجة
	float u = abs(UV.x - 0.5) * 2.0;
	float edge = 1.0 - smoothstep(0.62 + (edge_n - 0.5) * 0.35, 1.0, u);
	vec3 col = mix(vec3(dot(t.rgb, vec3(0.3, 0.59, 0.11))), t.rgb, 0.8) * (1.0 + (g - 0.5) * 1.0 * mix(0.35, 1.0, near));
	ALBEDO = col;
	ALPHA = clamp(t.a * 1.4, 0.0, 1.0) * edge * 0.92;
	ROUGHNESS = 1.0;
}
