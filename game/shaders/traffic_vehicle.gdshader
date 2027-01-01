// وسايل أبو جبيهة (كارو، ركشة، لوري، عربية…): لون النقط هو اللون (والضل مخبوز فيهو)، فما في صور.
// UV2.x من 30 لـ 39: كراتين المانجو بترتيب الشحن، وload بيقول وصلنا وين (0 فاضية، 1 مليانة).
// COLOR.a: 1 = لون النسخة. UV2.x: 1/2 عجل، 11..14 رجول الحمار فوق، 21..24 تحت الركبة. UV2.y: اللمعة، 2 نور، 3 استوب، 4 صفارة
shader_type spatial;
render_mode diffuse_lambert;
global uniform float w_lamps;
uniform vec4 axles;                 // ارتفاع وبُعد محور العجلة القدّام، وبعدها الورا
uniform float track = 0.7;
uniform float dust = 0.5;
instance uniform float spin = 0.0;
instance uniform float steer = 0.0;
instance uniform float walk = 0.0;      // الحمار: 0 واقف، 1 ماشي
instance uniform vec4 paint : source_color = vec4(1.0);
instance uniform float siren = 0.0;
instance uniform float stop = 0.0;      // استوب: بيولّع مع الفرامل
instance uniform float load = 1.0;
instance uniform vec4 drop = vec4(0.0);       // عربية اللاعب: كل عجلة طالعة/نازلة من الجسم (قدام شمال، قدام يمين، ورا شمال، ورا يمين)
varying float hgt;
varying vec3 wp;

vec2 turn(vec2 p, vec2 c, float a) {      // (ارتفاع، قدام) حوالين نقطة. زاوية موجبة = لقدام
	float s = sin(a), k = cos(a);
	p -= c;
	return c + vec2(p.x * k + p.y * s, p.y * k - p.x * s);
}

void vertex() {
	hgt = VERTEX.y;
	wp = VERTEX;
	float t = UV2.x;
	if (t > 29.5) {
		if ((t - 30.0) / 9.0 >= load) VERTEX = vec3(0.0, 0.6, 0.0);      // لسه ما اتشحنت
	} else if (t > 10.0) {
		int leg = int(t + 0.5) % 10;
		bool front = leg < 3;
		float ph = spin * 2.0 + (leg == 3 ? 0.0 : leg == 1 ? 0.25 : leg == 4 ? 0.5 : 0.75) * 6.28319;
		vec2 hip = front ? vec2(0.80, 1.50) : vec2(0.84, 0.70);
		vec2 knee = front ? vec2(0.40, 1.505) : vec2(0.455, 0.64);
		float a = sin(ph) * 0.34 * walk;
		float b = max(0.0, cos(ph)) * (front ? -0.75 : -0.6) * walk;
		if (t > 20.0) { VERTEX.yz = turn(VERTEX.yz, knee, b); NORMAL.yz = turn(NORMAL.yz, vec2(0.0), b); }
		VERTEX.yz = turn(VERTEX.yz, hip, a + b * -0.25);
		NORMAL.yz = turn(NORMAL.yz, vec2(0.0), a);
	} else if (t > 0.5) {
		vec2 c = t < 1.5 ? axles.xy : axles.zw;
		VERTEX.yz = turn(VERTEX.yz, c, -spin);
		NORMAL.yz = turn(NORMAL.yz, vec2(0.0), -spin);
		if (t < 1.5) {
			float s = sin(steer), k = cos(steer);
			vec2 o = vec2(sign(VERTEX.x) * track, c.y);
			vec2 p = VERTEX.xz - o;
			VERTEX.xz = o + vec2(p.x * k + p.y * s, p.y * k - p.x * s);
			NORMAL.xz = vec2(NORMAL.x * k + NORMAL.z * s, NORMAL.z * k - NORMAL.x * s);
		}
		VERTEX.y += t < 1.5 ? (wp.x > 0.0 ? drop.x : drop.y) : (wp.x > 0.0 ? drop.z : drop.w);
	} else if (wp.z > 0.45 && walk > 0.0 && dust < 0.0) VERTEX.y += sin(spin * 4.0) * 0.012 * walk;
}

void fragment() {
	vec3 c = pow(COLOR.rgb, vec3(2.2));
	c *= mix(vec3(1.0), paint.rgb, step(0.6, COLOR.a));
	float g = UV2.y;
	// غبار الطرق: من تحت لفوق، مبقّع
	float d = abs(dust) * (1.0 - smoothstep(0.1, 1.15, hgt)) * (0.75 + 0.25 * sin(wp.z * 5.3 + sin(wp.y * 7.0 + wp.x * 3.0) * 1.7));
	d += abs(dust) * 0.18 * clamp(wp.y, 0.0, 1.0);
	c = mix(c, vec3(0.235, 0.120, 0.062) * 1.35, clamp(d, 0.0, 0.85));
	ALBEDO = c;
	float gl = g > 1.5 ? 0.7 : g * (1.0 - d * 0.8);
	ROUGHNESS = 1.0 - 0.72 * gl;
	SPECULAR = 0.12 + 0.5 * gl;
	float fr = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	// القزاز والبوهية بيعكسو السما والأرض (حساب بس، من غير صورة)
	vec3 rf = (INV_VIEW_MATRIX * vec4(reflect(-VIEW, NORMAL), 0.0)).xyz;
	vec3 env = mix(vec3(0.30, 0.235, 0.165), mix(vec3(0.62, 0.66, 0.66), vec3(0.20, 0.36, 0.60), smoothstep(0.05, 0.75, rf.y)), smoothstep(-0.10, 0.06, rf.y));
	float day = 1.0 - w_lamps * 0.93;
	float pane = step(0.9, g) * step(g, 1.0) * step(dot(COLOR.rgb, vec3(1.0)), 0.9);
	EMISSION = env * day * gl * gl * mix(0.03 + fr * 0.55, 0.16 + fr * 0.75, pane);
	if (g > 3.5) EMISSION += vec3(1.0, 0.06, 0.03) * siren * step(0.5, fract(TIME * 1.6 + (wp.x > 0.0 ? 0.5 : 0.0))) * 1.6;
	else if (g > 2.5) EMISSION += vec3(0.9, 0.04, 0.02) * max(w_lamps * 0.7, stop);
	else if (g > 1.5) EMISSION += vec3(1.0, 0.84, 0.55) * w_lamps * 1.3;
}
