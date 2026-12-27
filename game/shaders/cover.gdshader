// العشب الكثيف حوالين الكاميرا (GroundCover). بيصغر لحدي ما يختفي في الطرف، فما في قطع ولا «ظهور مفاجئ».
shader_type spatial;
render_mode diffuse_lambert_wrap, specular_disabled, cull_disabled;

uniform sampler2D atlas : source_color, filter_linear_mipmap, repeat_disable;
uniform float reach = 30.0;
uniform vec3 green_col = vec3(0.70, 1.0, 0.34);
uniform vec3 dry_col = vec3(1.30, 1.02, 0.60);
global uniform float w_green;
global uniform float w_wet;
global uniform vec3 w_eye;

varying float dry;
varying float grow;
varying float up;

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float rnd = INSTANCE_CUSTOM.z;
	grow = smoothstep(0.42, 0.92, w_green);
	dry = 1.0 - smoothstep(0.04, 0.55, w_green);
	float d = distance(wp.xz, w_eye.xz) / reach;
	float keep = 1.0 - smoothstep(0.55 + rnd * 0.25, 0.75 + rnd * 0.25, d);
	keep *= 1.0 - smoothstep(0.0, 0.08, dry * 0.75 - rnd * 1.05);          // الصيف: حزم كتيرة بتروح
	VERTEX *= keep * vec3(1.0 + 0.2 * grow, 1.0 + 0.45 * grow - 0.35 * dry, 1.0 + 0.2 * grow);
	up = 1.0 - UV.y;
	float ph = TIME * 1.7 + wp.x * 0.23 + wp.z * 0.19;
	VERTEX.x += (sin(ph) + 0.4 * sin(ph * 2.7 + rnd * 6.0)) * 0.05 * up * up;
	VERTEX.z += cos(ph * 0.8) * 0.03 * up * up;
	UV = INSTANCE_CUSTOM.xy + 0.001 + UV * 0.248;
	COLOR.rgb *= (0.40 + 0.70 * up) * (1.0 - w_wet * 0.14);
}

void fragment() {
	vec4 t = texture(atlas, UV);
	ALPHA = t.a;
	ALPHA_SCISSOR_THRESHOLD = mix(0.5, 0.25, clamp(length(VERTEX) / 40.0, 0.0, 1.0));
	float l = dot(t.rgb, vec3(0.3, 0.59, 0.11));
	vec3 col = mix(t.rgb, l * green_col * 0.95, grow * 0.75);
	ALBEDO = mix(col, l * dry_col * 1.2, dry * 0.75) * COLOR.rgb;
	if (!FRONT_FACING) NORMAL = -NORMAL;
	ROUGHNESS = 0.7;
}
