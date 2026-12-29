// الحمار المربوط (parked.gd). بيهز راسو وأضانو وضنبو. INSTANCE_CUSTOM.x = بذرة، والبذرة بتغيّر لونو شوية.
shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_disabled;

varying vec3 tint;

void vertex() {
	float s = INSTANCE_CUSTOM.x;
	float t = TIME + s * 50.0;
	float w = clamp(UV2.x, 0.0, 1.0);
	// الراس: نازل ياكل من الأرض أو مرفوع، ومرة مرة بيلتفت
	float eat = smoothstep(0.1, 0.7, sin(t * 0.21 + s * 9.0));
	float a = (0.06 * sin(t * 0.7) + eat * (0.42 + 0.05 * sin(t * 3.1))) * w;
	float y = 0.30 * sin(t * 0.33 + 1.0) * (1.0 - eat) * w;
	vec3 o = vec3(0.0, 0.92, 0.36);
	vec3 p = VERTEX - o;
	if (w > 0.0) {
		p.yz = vec2(p.y * cos(a) - p.z * sin(a), p.z * cos(a) + p.y * sin(a));
		p.xz = vec2(p.x * cos(y) + p.z * sin(y), p.z * cos(y) - p.x * sin(y));
		NORMAL.yz = vec2(NORMAL.y * cos(a) - NORMAL.z * sin(a), NORMAL.z * cos(a) + NORMAL.y * sin(a));
	}
	VERTEX = o + p;
	if (UV2.y > 1.5) VERTEX.x += 0.03 * sin(t * 5.0) * smoothstep(0.6, 0.95, sin(t * 0.9)) * step(0.0, sin(t * 0.37));
	else if (UV2.y > 0.5) VERTEX.x += 0.16 * sin(t * 2.6) * smoothstep(0.0, 0.8, sin(t * 0.5)) * clamp(1.0 - VERTEX.y, 0.0, 1.0);
	tint = COLOR.rgb * mix(vec3(0.62, 0.55, 0.50), vec3(1.18, 1.12, 1.06), fract(s * 7.7));
}

void fragment() { ALBEDO = tint; ROUGHNESS = 1.0; }
