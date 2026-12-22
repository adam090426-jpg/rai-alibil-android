shader_type spatial;
render_mode cull_disabled, diffuse_burley;
// Standing hair: the lock texture gives the strands, the coat texture (second UV) gives the colour at the root.
uniform sampler2D lock : source_color, filter_linear_mipmap;
uniform sampler2D coat : source_color, filter_linear_mipmap;

uniform vec3 tint : source_color = vec3(1.0);

void fragment() {
	vec4 l = texture(lock, UV);
	ALBEDO = textureLod(coat, UV2, 4.5).rgb * l.rgb * tint * 1.09;
	ALPHA = l.a;
	ALPHA_SCISSOR_THRESHOLD = 0.4;
	ROUGHNESS = 0.95;
	SPECULAR = 0.15;
	// both sides of a lock are lit like the hide under it
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
}
