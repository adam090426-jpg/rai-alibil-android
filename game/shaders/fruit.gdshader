// زهر وثمار الجناين (art/nature/scripts/orchard_fruit.py)، بتتركّب فوق الشجرة بنفس مكانها ومقاسها.
// CUSTOM0.xyz = نقطة التعليق، و CUSTOM0.w = النوع + رقم عشوائي: 0 زهر، 1 ثمرة، 2 عود، 3 عنقود بعيد، 4 زهر بعيد، 5 ثمرة واقعة.
// cyc من OrchardSeason: عمر الموسم الأساسي (x) والخفيف (y): 0 أول الزهر … 1 آخر ثمرة وقعت.
// بيانات النسخة: r = الشجرة بدري ولا متأخرة، g = بتشيل في الموسم الخفيف (كم من الثمار)، b = لون الصنف.
shader_type spatial;
render_mode diffuse_lambert_wrap, specular_disabled, cull_disabled;

uniform sampler2D atlas : source_color, filter_linear_mipmap, repeat_disable;
uniform vec2 cyc = vec2(-1.0);
uniform float spread = 0.07;                        // فرق التوقيت بين شجرة وشجرة
uniform vec3 raw_col : source_color = vec3(0.36, 0.50, 0.17);
uniform vec3 ripe_a : source_color = vec3(0.93, 0.68, 0.16);
uniform vec3 ripe_b : source_color = vec3(0.86, 0.38, 0.14);
uniform float wind_amp = 0.0022;
uniform int lod = 0;
uniform float lod_at = 50.0;
uniform float near_cut = 0.0;
global uniform vec3 w_eye;

varying flat float kind;
varying flat vec3 tone;

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	kind = floor(CUSTOM0.w);
	float q = fract(CUSTOM0.w);
	vec3 inst = INSTANCE_CUSTOM.rgb;
	float off = (inst.r - 0.5) * 2.0 * spread;
	float u = cyc.x + off;
	float much = 1.0;
	if (u < 0.0 || u > 1.14) { u = cyc.y + off; much = inst.g; }
	float k = 0.0;
	if (kind == 0.0 || kind == 4.0) k = smoothstep(0.0, 0.09, u - q * 0.06) * (1.0 - smoothstep(0.20, 0.32, u - q * 0.05)) * step(q, much);
	else if (kind == 5.0) k = step(0.70 + 0.22 * q, u) * (1.0 - step(1.02 + 0.12 * q, u)) * step(q, much);
	else k = mix(0.12, 1.0, smoothstep(0.20, 0.64, u)) * step(0.20 + q * 0.03, u) * step(u, 0.80 + 0.20 * q) * step(fract(q * 7.31), much);
	if (lod != 0) {
		float d = distance(wp.xz, w_eye.xz);
		k *= (lod > 0) ? step(d, lod_at) : step(lod_at, d);
	}
	vec3 anchor = CUSTOM0.xyz;
	VERTEX = anchor + (VERTEX - anchor) * k;
	float ripe = smoothstep(0.62, 0.82, u + (q - 0.5) * 0.12);
	vec3 r = mix(ripe_a, ripe_b, clamp(inst.b * 0.75 + (q - 0.5) * 0.5, 0.0, 1.0));
	tone = mix(raw_col, r, ripe);
	if (kind == 5.0) tone = mix(r, vec3(0.16, 0.09, 0.05), smoothstep(0.95, 1.10, u));
	if (kind == 2.0) tone = mix(vec3(0.20, 0.26, 0.09), vec3(0.26, 0.20, 0.10), ripe);
	// نفس هزّة الشجرة (foliage.gdshader)
	if (kind != 5.0) {
		float h = max(anchor.y, 0.0);
		float ph = TIME * 1.6 + wp.x * 0.21 + wp.z * 0.17;
		float amp = wind_amp * pow(h, 1.5);
		float swing = sin(TIME * 2.3 + anchor.x * 3.0 + wp.z) * 0.05 * (anchor.y - VERTEX.y);
		VERTEX.x += (sin(ph) + 0.4 * sin(ph * 2.3 + 1.7)) * amp + swing;
		VERTEX.z += cos(ph * 0.8) * amp * 0.5;
	}
}

void fragment() {
	if (near_cut > 0.0 && -VERTEX.z < near_cut && kind < 4.5) {
		float side = length(VERTEX.xy) / max(-VERTEX.z, 0.01);
		float cut = mix(near_cut, near_cut * 0.45, smoothstep(0.25, 0.75, side));
		float dots = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
		if (-VERTEX.z < cut * mix(0.75, 1.0, dots)) discard;
	}
	vec3 col = tone * COLOR.r;
	if (UV.x >= 0.0) {
		vec4 t = texture(atlas, UV);
		ALPHA = t.a;
		ALPHA_SCISSOR_THRESHOLD = mix(0.45, 0.18, clamp(length(VERTEX) / 90.0, 0.0, 1.0));
		col = (kind == 3.0) ? tone * dot(t.rgb, vec3(0.3333)) * 1.5 * COLOR.r : t.rgb * vec3(0.98, 0.84, 0.58) * COLOR.r;
	} else if (kind == 1.0 || kind == 5.0) {
		// الكتف (جنب العود) لسه مخضر، والخد الفوق فاتح والتحت غامق
		float up = UV.y;
		col = mix(col, raw_col * COLOR.r, smoothstep(0.62, 1.0, up) * 0.45 * step(kind, 1.5));
		col *= mix(0.50, 1.05, smoothstep(0.0, 0.75, up));
	}
	if (!FRONT_FACING) NORMAL = -NORMAL;
	ALBEDO = col;
	ROUGHNESS = 0.6;
}
