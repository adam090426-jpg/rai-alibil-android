// راكب الموتر: مجسم ثابت (القعدة مخبوزة). لون التيشيرت أو الجلابية ولون البشرة من كل نسخة.
shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_disabled;
uniform sampler2D tex : source_color, filter_linear_mipmap;
uniform float herder = 0.0;
instance uniform vec4 cloth : source_color = vec4(1.0);
instance uniform float skin = 1.0;

void fragment() {
	vec3 c = texture(tex, UV).rgb;
	if (UV.x < 0.5) {
		// الراعي: الأبيض الناصع عِمّة. الشاب: فوق تيشيرت وتحت جينز
		float t = herder > 0.5 ? 1.0 - smoothstep(0.66, 0.80, c.b) : step(UV.y, 0.424);
		c *= mix(vec3(1.0), cloth.rgb, t);
	} else c *= skin;
	ALBEDO = c;
	ROUGHNESS = 1.0;
}
