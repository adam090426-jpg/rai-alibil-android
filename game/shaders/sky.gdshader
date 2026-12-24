// سما كردفان ليل ونهار. الألوان كلها بتجي من day_sky.gd حسب ارتفاع الشمس، وهنا الرسم بس:
// تدرّج، شفق، قرص الشمس وهالتها، قمر بمنازلو، نجوم ودرب التبّانة، وسحب خفيفة بتتحرك.
// مهم: عند الأفق اللون = لون الغبار (fog) بالظبط، عشان آخر الأرض تدوب في السما من غير خط.
shader_type sky;
render_mode disable_fog;              // الغبار محسوب هنا تحت (haze)

uniform sampler2D cloud_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 top = vec3(0.01, 0.133, 0.539);          // كل الألوان خطية (linear)
uniform vec3 horizon = vec3(0.71, 0.62, 0.462);
uniform vec3 glow = vec3(0.0);        // شفق المغرب والفجر ناحية الشمس
uniform vec3 sun_col = vec3(1.2);
uniform vec3 sun_dir = vec3(0.0, 1.0, 0.0);
uniform vec3 moon_dir = vec3(0.0, -1.0, 0.0);
uniform vec3 moon_col = vec3(0.0);
uniform vec3 cloud_lit = vec3(1.12, 1.07, 0.98);
uniform vec3 cloud_dark = vec3(0.60, 0.62, 0.68);
uniform vec3 cloud_sun = vec3(0.25, 0.2, 0.12);
uniform vec3 light_dir = vec3(0.0, 1.0, 0.0);         // الضوء الشغّال هسه (ما LIGHT0: لما الضوء يطفي قيمو بتبقى خربانة)
uniform vec3 light_col = vec3(0.0);
uniform float cloud_cover = 0.58;
uniform float overcast = 0.0;
uniform float stars = 0.0;
uniform float scatter = 0.25;         // زي env.fog_sun_scatter

const float MOON_R = 0.026;           // أكبر من الحقيقي شوية عشان يبان في التلفون

void sky() {
	vec3 d = EYEDIR;
	float y = d.y;
	float hl = max(dot(d, light_dir), 0.0);
	hl *= hl; hl *= hl; hl *= hl;
	vec3 haze = horizon + light_col * hl * scatter;
	vec3 col = haze;
	if (y > 0.0) {
		float sd = max(dot(d, sun_dir), 0.0);
		col = mix(horizon, top, smoothstep(0.0, 0.55, pow(y, 0.7)));
		float az = 0.5 + 0.5 * dot(d.xz, normalize(sun_dir.xz + vec2(0.0001)));
		col += glow * az * az * az * exp2(-y * 5.0);
		vec2 uv = d.xz / (y + 0.12) * 0.22 + vec2(TIME * 0.0025, TIME * 0.001);
		float c = texture(cloud_tex, uv).r;
		float n0 = c;
		c = c * 0.7 + texture(cloud_tex, uv * 2.7 + 0.3).r * 0.3;
		float m = smoothstep(cloud_cover, cloud_cover + 0.2, c) * smoothstep(0.02, 0.22, y) * 0.92;
		m = mix(m, 0.55 + 0.4 * smoothstep(0.35, 0.65, c), overcast);
		float open = 1.0 - m;

		// قرص القمر: الجزء المنوّر بيطلع من مكان الشمس الحقيقي، فالمنازل بتجي براها
		float md = dot(d, moon_dir);
		float disc = 0.0;
		vec3 night = vec3(0.0);
		if (md > 0.9) {
			night += moon_col * (exp2((md - 1.0) * 900.0) * 0.16 + exp2((md - 1.0) * 90.0) * 0.05);
			vec3 q = (d - moon_dir * md) / MOON_R;
			float r2 = dot(q, q);
			disc = 1.0 - smoothstep(0.86, 1.0, r2);
			if (disc > 0.0) {
				vec3 n = q - moon_dir * sqrt(max(1.0 - r2, 0.0));
				float spots = texture(cloud_tex, q.xy * 0.09 + 0.2).r;
				night += moon_col * disc * smoothstep(-0.05, 0.22, dot(n, sun_dir)) * (0.55 + 0.75 * smoothstep(0.3, 0.6, spots));
			}
		}
		if (stars > 0.01) {
			vec2 s = d.xz / (1.0 + y) * 46.0;
			vec2 id = floor(s);
			vec3 h = fract(vec3(id.xyx) * vec3(0.1031, 0.1030, 0.0973));
			h += dot(h, h.yzx + 33.33);
			h = fract((h.xxy + h.yzz) * h.zyx);
			vec2 f = s - id - 0.2 - 0.6 * h.xy;
			float b = h.z * h.z; b *= b * h.z;
			float st = b * smoothstep(0.006 + 0.012 * b, 0.0, dot(f, f)) * 1.9;
			float way = dot(d, vec3(0.58, 0.30, 0.757));                  // درب التبّانة
			way = exp2(-way * way * 22.0) * smoothstep(0.30, 0.75, n0) * 0.030;
			night += (mix(vec3(1.1, 0.95, 0.8), vec3(0.8, 0.92, 1.15), fract(h.x * 7.0)) * st + vec3(0.8, 0.85, 1.1) * way) * stars * (1.0 - disc) * smoothstep(0.02, 0.22, y);
		}
		// ضل السحابة: بنشوف كتافتها ناحية الضوء، فالطرف القريب منوّر والتاني رمادي
		float c2 = texture(cloud_tex, uv + light_dir.xz * 0.02).r;
		float lit = clamp(0.62 + (c - c2) * 2.6, 0.0, 1.0) * (1.0 - 0.6 * overcast);
		float s6 = sd * sd; s6 *= s6 * s6;
		col = mix(col, mix(cloud_dark, cloud_lit, lit) + cloud_sun * s6, m);
		col += sun_col * (pow(sd, 12.0) * 0.18 + sd * sd * sd * 0.05);
		col = mix(col, haze, 1.0 - 0.65 * (1.0 - 0.5 * exp2(-y * 20.0)) * (1.0 - exp2(-y * 110.0)));
		// الأقراص والنجوم فوق الغبار
		float clear = open * smoothstep(0.0, 0.05, y);
		col += sun_col * (pow(sd, 3000.0) * 14.0 + pow(sd, 260.0) * 0.7) * open * smoothstep(-0.012, 0.012, y) + night * clear;
	}
	COLOR = col;
}
