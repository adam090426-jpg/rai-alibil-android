shader_type spatial;
// غبار العجلة ودخان العادم: كل نفخة مربع واحد، ومكانها بيتحسب هنا من آخر أماكن الموتر (hist).
// رسمة واحدة ومن غير رفع بيانات للكرت كل فريم، عشان التلفون الضعيف.
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 hist[9];          // المكان (xyz) والقوة (w). 0 = هسه، والباقي كل STEP ثانية
uniform float since = 0.0;     // كم فات من hist[1]
uniform float clock = 0.0;
uniform float life = 1.0;
uniform float size0 = 0.2;
uniform float size1 = 1.5;
uniform float rise = 0.6;
uniform float spread = 0.5;
uniform vec4 tint : source_color = vec4(1.0);
uniform vec3 air = vec3(1.0);     // ضوء الجو هسه (day_sky.gd)، عشان الغبار ما ينوّر بالليل
const float STEP = 0.15;
varying float v_a;

void vertex() {
	float id = UV2.x;
	float r = UV2.y;
	float age = mod(clock + id * life, life);
	float a = age / life;
	vec4 h;
	if (age <= since) h = mix(hist[0], hist[1], age / max(since, 0.001));
	else {
		float k = (age - since) / STEP;
		int i = min(int(k), 6);
		h = mix(hist[i + 1], hist[i + 2], clamp(k - float(i), 0.0, 1.0));
	}
	vec3 p = h.xyz;
	float w = r * 6.283;
	p += vec3(cos(w), 0.0, sin(w)) * spread * (0.3 + a);
	p.y += rise * age * (0.6 + 0.8 * fract(r * 7.3));
	float s = mix(size0, size1, sqrt(a)) * (0.7 + 0.6 * fract(r * 3.7));
	vec4 v = VIEW_MATRIX * vec4(p, 1.0);
	v.xy += (UV - 0.5) * s;
	v_a = h.w * (1.0 - a * a) * (1.0 - a * 0.6) * smoothstep(0.0, 0.06, a) * smoothstep(1.2, 4.5, -v.z);
	if (v_a < 0.004) v.xyz = vec3(0.0, 0.0, 10.0);      // ما بتبان: ما نرسمها
	VERTEX = (inverse(MODELVIEW_MATRIX) * v).xyz;
}

void fragment() {
	vec2 d = UV - 0.5;
	float k = clamp(1.0 - dot(d, d) * 4.0, 0.0, 1.0);
	ALBEDO = tint.rgb * air;
	ALPHA = k * k * v_a * tint.a;
}
