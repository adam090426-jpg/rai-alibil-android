// موتر الناس: مجسم واحد فيهو كل حاجة، والعجلتين بتلف هنا (UV2.x: 1 = القدّام، 2 = الورا).
shader_type spatial;
render_mode diffuse_lambert;
uniform sampler2D tex : source_color, filter_linear_mipmap;
uniform sampler2D orm : filter_linear_mipmap;
uniform vec4 axles;            // ارتفاع وبُعد محور العجلة القدّام، وبعدها الورا
instance uniform float spin = 0.0;

void vertex() {
	if (UV2.x > 0.5) {
		vec2 c = UV2.x < 1.5 ? axles.xy : axles.zw;
		float s = sin(spin), k = cos(spin);
		mat2 r = mat2(vec2(k, s), vec2(-s, k));      // حوالين محور X
		VERTEX.yz = r * (VERTEX.yz - c) + c;
		NORMAL.yz = r * NORMAL.yz;
	}
}

void fragment() {
	vec3 o = texture(orm, UV).rgb;
	ALBEDO = texture(tex, UV).rgb * COLOR.rgb;
	ROUGHNESS = o.g;
	METALLIC = o.b * 0.35;
	SPECULAR = 0.6;
}
