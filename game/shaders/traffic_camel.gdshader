// جمل الناس: خطوة المشي مخبوزة في صورة (gen_traffic_tool)، فما في عضام ولا حساب في المعالج.
// كل عمود نقطة (UV2.y)، الصف 0 واقف، وبعدو 16 وقفة من دورة المشي. UV2.x = 1: السرج.
shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
uniform sampler2D hi : filter_nearest, repeat_disable;
uniform sampler2D lo : filter_nearest, repeat_disable;
uniform sampler2D tex : source_color, filter_linear_mipmap;
uniform sampler2D saddle : source_color, filter_linear_mipmap;
uniform vec4 tint : source_color = vec4(1.0);
instance uniform float phase = 0.0;
instance uniform float walk = 0.0;
varying flat float part;

vec3 octa(vec2 e) {      // عكس Vector3.octahedron_encode
	e = e * 2.0 - 1.0;
	vec3 n = vec3(e, 1.0 - abs(e.x) - abs(e.y));
	float t = clamp(-n.z, 0.0, 1.0);
	n.x += n.x >= 0.0 ? -t : t;
	n.y += n.y >= 0.0 ? -t : t;
	return n;
}

void vertex() {
	int x = int(UV2.y + 0.5);
	float f = fract(phase) * 16.0;
	int a = int(f) % 16;
	int b = (a + 1) % 16;
	float k = fract(f);
	vec4 h0 = texelFetch(hi, ivec2(x, a + 1), 0), l0 = texelFetch(lo, ivec2(x, a + 1), 0);
	vec4 h1 = texelFetch(hi, ivec2(x, b + 1), 0), l1 = texelFetch(lo, ivec2(x, b + 1), 0);
	vec3 p = mix(h0.xyz * 65280.0 + l0.xyz * 255.0, h1.xyz * 65280.0 + l1.xyz * 255.0, k) / 65535.0 * 4.0 - 1.0;
	vec3 n = mix(octa(vec2(h0.a, l0.a)), octa(vec2(h1.a, l1.a)), k);
	VERTEX = mix(VERTEX, p, walk);
	NORMAL = normalize(mix(NORMAL, n, walk));
	part = UV2.x;
}

void fragment() {
	vec3 c = texture(tex, UV).rgb * tint.rgb;
	vec3 s = texture(saddle, UV).rgb;
	ALBEDO = part > 0.5 ? s : c;
	ROUGHNESS = 1.0;
}
