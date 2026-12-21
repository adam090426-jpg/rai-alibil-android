// سما كردفان: أزرق فوق، أفق ترابي دافئ، قرص الشمس وهالتها، وسحب خفيفة بتتحرك
shader_type sky;

uniform vec3 top_color : source_color = vec3(0.32, 0.52, 0.78);
uniform vec3 horizon_color : source_color = vec3(0.93, 0.81, 0.64);
uniform vec3 ground_color : source_color = vec3(0.66, 0.45, 0.3);
uniform sampler2D cloud_tex : filter_linear_mipmap, repeat_enable;
uniform float cloud_cover = 0.58;

void sky() {
	vec3 d = normalize(EYEDIR);
	float y = d.y;
	vec3 col = mix(horizon_color, top_color, smoothstep(0.0, 0.55, pow(max(y, 0.0), 0.7)));
	col = mix(col, ground_color, smoothstep(0.0, -0.08, y));
	// غبار قريب الأفق
	col = mix(col, horizon_color * 1.05, exp(-max(y, 0.0) * 14.0) * 0.5);
	float sd = max(dot(d, LIGHT0_DIRECTION), 0.0);
	vec3 sun = LIGHT0_COLOR * LIGHT0_ENERGY;
	if (y > 0.0) {
		vec2 uv = d.xz / (y + 0.12) * 0.22 + vec2(TIME * 0.0025, TIME * 0.001);
		float c = texture(cloud_tex, uv).r * 0.7 + texture(cloud_tex, uv * 2.7 + 0.3).r * 0.3;
		c = smoothstep(cloud_cover, cloud_cover + 0.22, c) * smoothstep(0.02, 0.22, y);
		vec3 cc = mix(vec3(0.95, 0.93, 0.9), vec3(1.0, 0.95, 0.85) * 1.15, pow(sd, 6.0));
		col = mix(col, cc, c * 0.85);
	}
	col += sun * (pow(sd, 900.0) * 18.0 + pow(sd, 12.0) * 0.18 + pow(sd, 3.0) * 0.05);
	COLOR = col;
}
