// أنوار الليل كلها في رسمة واحدة: وهج اللمبة، بقعة الضوء في الأرض والحيطة، ولهب النار.
// النوع في INSTANCE_CUSTOM.x (0 وهج، 1 بقعة، 2 لهب)، y بذرة، z متين بيولّع مع المغرب، w كم بيرجف.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

global uniform float w_lamps;
uniform vec2 fog = vec2(40.0, 200.0);     // الغبار بيطفّي النور بالبعد (NightLights)
varying flat vec4 v_col;
varying flat vec2 v_k;

void vertex() {
	vec4 cu = INSTANCE_CUSTOM;
	vec3 o = MODEL_MATRIX[3].xyz;
	float d = distance(o, CAMERA_POSITION_WORLD);
	float t = TIME * 1.0 + cu.y * 50.0;
	float fl = 1.0 - cu.w * (0.5 + 0.28 * sin(t * 9.0) + 0.22 * sin(t * 23.0 + 1.3));
	float on = smoothstep(cu.z, cu.z + 0.3, w_lamps) * (1.0 - smoothstep(fog.x, fog.y, d));
	v_col = vec4(COLOR.rgb, on * fl);
	v_k = vec2(cu.x, cu.y);
	vec4 v;
	if (cu.x < 0.5) {                      // وهج: دايماً على الكاميرا، والبعيد ما بيصغر من بكسلين
		float s = max(length(MODEL_MATRIX[0].xyz), d * 0.017);
		v = VIEW_MATRIX * vec4(o, 1.0);
		v.xyz *= 1.0 - min(0.18 / max(-v.z, 0.5), 0.3);
		v.xy += (UV - 0.5) * vec2(1.0, -1.0) * s;
	} else if (cu.x < 1.5) {
		v = VIEW_MATRIX * (MODEL_MATRIX * vec4(VERTEX, 1.0));
		v.xyz *= 0.994;
	} else {                               // لهب: واقف وبيلف على الكاميرا
		vec3 c = CAMERA_POSITION_WORLD - o;
		vec3 r = normalize(vec3(c.z, 0.0, -c.x) + vec3(0.0001, 0.0, 0.0));
		vec3 w = o + r * (UV.x - 0.5) * length(MODEL_MATRIX[0].xyz) + vec3(0.0, (1.0 - UV.y) * length(MODEL_MATRIX[1].xyz) * (0.85 + 0.25 * fl), 0.0);
		v = VIEW_MATRIX * vec4(w, 1.0);
	}
	if (on < 0.004) v = vec4(0.0, 0.0, 10.0, 1.0);
	POSITION = PROJECTION_MATRIX * v;
}

void fragment() {
	vec2 p = UV - 0.5;
	float r = dot(p, p) * 4.0;
	float k = clamp(1.0 - r, 0.0, 1.0);
	vec3 c = v_col.rgb;
	if (v_k.x < 0.5) {
		float core = v_k.x > 0.1 ? 0.0 : smoothstep(0.045, 0.012, r);
		k = k * k * k * k * 0.45 + core;
		c = mix(c, vec3(1.0, 0.9, 0.7), core * 0.7);
	} else if (v_k.x < 1.5) k *= k;
	else {
		float y = 1.0 - UV.y;
		float t = TIME * 5.0 + v_k.y * 40.0;
		float x = p.x + (sin(t + y * 5.0) * 0.10 + sin(t * 2.3 + y * 11.0) * 0.05) * y;
		float tongue = 0.75 + 0.25 * sin(x * 16.0 + t * 1.7);
		float h = y / tongue;
		float w = 0.36 * sqrt(clamp(h * 6.0, 0.0, 1.0)) * (1.0 - h);
		k = smoothstep(0.0, 0.16, w - abs(x)) * smoothstep(0.0, 0.08, y);
		c = mix(vec3(1.0, 0.24, 0.03), vec3(1.0, 0.75, 0.28), clamp(k * 1.3 - h * 0.7, 0.0, 1.0));
	}
	ALBEDO = c;
	ALPHA = clamp(k * v_col.a, 0.0, 1.0);
}
