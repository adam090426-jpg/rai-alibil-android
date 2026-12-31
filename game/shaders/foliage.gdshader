// الشجر والحشيش والشجيرات (art/nature: بطاقات مرسومة في Blender من نباتات المنطقة).
//  • اللحا: UV.x < 0  → bark_tex × لون الرؤوس.
//  • البطاقات: UV جوه الأطلس، قص بالألفا.   • قلب التاج: UV.x > 1.5 (ورق من غير قص).
//  لون الرؤوس = الظل المخبوز في Blender، ولون النسخة = اختلاف خفيف بين شجرة وشجرة.
//  النورمال جاية جاهزة لبرّه: ما بنقلبها في الوش الوراني.
//  القريب والبعيد (Scatter): lod = 1 بيختفي أبعد من lod_at، و lod = -1 بيختفي أقرب منو.
shader_type spatial;
render_mode diffuse_lambert_wrap, specular_disabled, cull_disabled;

uniform sampler2D atlas : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D bark_tex : filter_linear_mipmap, repeat_enable;
uniform float gain = 1.0;
uniform float bark_gain = 1.0;
uniform float wind_amp = 0.012;
uniform float flutter = 0.03;
uniform int lod = 0;
uniform float lod_at = 50.0;
uniform vec3 green_col = vec3(0.70, 1.0, 0.34);    // الخريف (بيتضرب في نور الورقة)
uniform vec3 dry_col = vec3(1.30, 1.02, 0.60);     // الصيف
uniform float s_green = 0.0;
uniform float s_dry = 0.0;
uniform float s_size = 0.0;
uniform float s_drop = 0.0;
uniform vec3 bare_at = vec3(0.0);
uniform float near_cut = 0.0;      // شجر الجناين: الورق الأقرب من كده في وش الكاميرا بيختفي (منقّط) عشان اللاعب يبان
global uniform float w_green;
global uniform float w_wet;
global uniform vec3 w_eye;

varying float dry;
varying float grow;

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float card = step(0.0, UV.x);
	grow = smoothstep(0.42, 0.92, w_green);
	dry = 1.0 - smoothstep(0.04, 0.55, w_green);
	float keep = smoothstep(-0.06, 0.06, fract(wp.x * 0.731 + wp.z * 0.577) - dry * s_drop + 0.07 * (1.0 - dry));
	if (lod != 0) {
		float d = distance(wp.xz, w_eye.xz);
		keep *= (lod > 0) ? step(d, lod_at) : step(lod_at, d);
	}
	if (bare_at.y > 0.0) VERTEX = mix(bare_at, VERTEX, mix(1.0, smoothstep(0.17, 0.40, w_green), card));
	VERTEX *= keep * vec3(1.0 + s_size * (0.6 * grow - 0.25 * dry), 1.0 + s_size * (grow - 0.6 * dry), 1.0 + s_size * (0.6 * grow - 0.25 * dry));
	float h = max(VERTEX.y, 0.0);
	float ph = TIME * 1.6 + wp.x * 0.21 + wp.z * 0.17;
	float sway = sin(ph) + 0.4 * sin(ph * 2.3 + 1.7);
	float amp = wind_amp * pow(h, 1.5);
	VERTEX.x += sway * amp;
	VERTEX.z += cos(ph * 0.8) * amp * 0.5;
	float f = sin(TIME * 4.1 + VERTEX.x * 2.1 + VERTEX.z * 1.7 + wp.x) * flutter * card * step(0.02, h);
	VERTEX.y += f;
	VERTEX.x += f * 0.6;
	// نور السما: فوق فاتح ودافي، وتحت أغمق وأبرد. وقلب التاج ما أسود
	vec3 wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float sky = wn.y * 0.5 + 0.5;
	if (card > 0.5) COLOR.rgb = (COLOR.rgb * 0.72 + 0.28) * mix(vec3(0.70, 0.84, 0.92), vec3(1.17, 1.14, 0.94), sky);
	COLOR.rgb *= 1.0 - w_wet * 0.14;
}

void fragment() {
	vec3 col;
	if (near_cut > 0.0 && -VERTEX.z < near_cut) {
		float side = length(VERTEX.xy) / max(-VERTEX.z, 0.01);
		float cut = mix(near_cut, near_cut * 0.45, smoothstep(0.25, 0.75, side));
		float dots = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
		if (-VERTEX.z < cut * mix(0.75, 1.0, dots)) discard;
	}
	if (UV.x < -0.5) {
		vec3 bk = mix(COLOR.rgb, vec3(dot(COLOR.rgb, vec3(0.3, 0.59, 0.11))), 0.30);
		col = bk * sqrt(bk) * texture(bark_tex, vec2(-UV.x, UV.y)).r * 1.9 * bark_gain;
	} else {
		bool core = UV.x > 1.5;
		vec4 t = texture(atlas, core ? UV - vec2(2.0, 0.0) : UV);
		if (!core) {
			ALPHA = t.a;
			// بالبعد الـ mipmaps بتخفف الألفا → نقلل حد القص عشان الشجرة ما «تتفرتق»
			ALPHA_SCISSOR_THRESHOLD = mix(0.5, 0.22, clamp(length(VERTEX) / 120.0, 0.0, 1.0));
		}
		float l = dot(t.rgb, vec3(0.3, 0.59, 0.11));
		col = mix(t.rgb, l * green_col * 1.02, grow * s_green);
		col = mix(col, l * dry_col * 1.25, dry * s_dry);
		// خضرة هادية زي شجر السافنا: أقل صراخ وأميل للزيتوني
		col = mix(vec3(dot(col, vec3(0.3, 0.59, 0.11))) * vec3(1.04, 1.03, 0.68), col, 0.70) * 1.02 * COLOR.rgb * gain;
	}
	if (!FRONT_FACING) NORMAL = -NORMAL;
	ALBEDO = col;
	ROUGHNESS = 0.7;
}
