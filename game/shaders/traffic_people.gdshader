// ناس فوق الوسايل: نفس موديلات people.gd، ولون القماش مخبوز في لون النقط (أكتر من زول في رسمة واحدة).
shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_disabled;
varying flat vec3 col;

void vertex() {
	int part = int(COLOR.a * 10.0 + 0.5);
	if (part % 2 == 1) part += 1;
	if (part >= 10) col = pow(COLOR.rgb, vec3(2.2));
	else if (part >= 8) col = vec3(0.10, 0.052, 0.024);
	else if (part >= 6) col = vec3(0.80, 0.77, 0.70);
	else if (part >= 4) col = vec3(0.010, 0.007, 0.005);
	else col = vec3(0.21, 0.105, 0.057);
}

void fragment() { ALBEDO = col; ROUGHNESS = 1.0; }
