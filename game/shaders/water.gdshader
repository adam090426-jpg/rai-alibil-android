// موية الحفاير: موج صغير بيتحرك، السما منعكسة حسب زاوية النظر، لمعة الشمس، وطين باين في الحافة الضحلة.
shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx, depth_draw_never;

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 sky_tint = vec3(0.50, 0.55, 0.60);
uniform float radius = 30.0;
uniform float murk = 0.0;            // 1 = موية قليلة عكرة (آخر الصيف)
uniform float rain = 0.0;
global uniform float w_day;

varying vec3 wpos;
varying float rim;                   // متر من الحافة

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	rim = (radius - length(VERTEX.xz)) * length(MODEL_MATRIX[0].xyz);
}

float wave(vec2 p) {
	return texture(noise_tex, p * 0.115 + vec2(TIME * 0.021, TIME * 0.013)).r
		+ texture(noise_tex, vec2(p.x * 0.8 - p.y * 0.6, p.x * 0.6 + p.y * 0.8) * 0.29 - vec2(TIME * 0.035, TIME * 0.017)).r * 0.45;
}

void fragment() {
	vec2 p = wpos.xz;
	float d = length(VERTEX);
	float near = 1.0 - smoothstep(25.0, 110.0, d);
	const float e = 0.16;
	float h = wave(p);
	vec2 g = vec2(wave(p + vec2(e, 0.0)) - h, wave(p + vec2(0.0, e)) - h) / e * mix(0.04, 0.17, near);
	if (rain > 0.05) {
		vec2 q = p * 3.0; vec2 c = floor(q); float r = fract(sin(dot(c, vec2(12.9, 78.2))) * 437.5);
		float t = fract(TIME * 1.3 + r * 7.0); vec2 v = q - c - 0.5; float l = length(v);
		g += v / max(l, 0.01) * (1.0 - smoothstep(0.0, 0.09, abs(l - t * 0.45))) * (1.0 - t) * 0.5 * rain * near;
	}
	vec3 n = normalize(vec3(-g.x, 1.0, -g.y));
	NORMAL = normalize(mat3(VIEW_MATRIX) * n);
	float f = 1.0 - max(dot(normalize(-VERTEX), NORMAL), 0.0);
	float fres = 0.05 + 0.72 * f * f * f;
	float shore = rim + (h - 0.7) * 0.9;                       // الحافة ما دايرة مرسومة
	float deep = smoothstep(0.0, 7.0, shore);
	vec3 body = mix(mix(vec3(0.23, 0.165, 0.095), vec3(0.085, 0.105, 0.075), deep), vec3(0.26, 0.185, 0.11), murk * 0.8) * mix(0.35, 1.0, w_day);
	vec3 sky = sky_tint * mix(vec3(0.62, 0.76, 0.95), vec3(0.92, 0.95, 1.0), f);
	vec3 col = mix(body, sky, fres);
	// خط رغوة وقش صغير على الحافة
	float line = smoothstep(0.10, 0.22, shore) * (1.0 - smoothstep(0.22, 0.55, shore));
	col = mix(col, vec3(0.50, 0.44, 0.33) * mix(0.3, 1.0, w_day), line * 0.28);
	ALBEDO = col * 0.55;
	EMISSION = col * 0.35 * mix(0.12, 1.0, w_day);
	SPECULAR = 0.6;
	ROUGHNESS = 0.16;
	ALPHA = clamp(smoothstep(-0.05, 0.35, shore) * mix(0.70, 0.97, deep) + fres * 0.3, 0.0, 0.98) * smoothstep(-0.05, 0.6, shore);
}
