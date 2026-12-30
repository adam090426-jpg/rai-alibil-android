// وسايل واقفة في المواقف (world/station_yard.gd): نفس ألوان traffic_vehicle.gdshader، بس MultiMesh: لون كل واحدة في INSTANCE_CUSTOM، والعجل ما بيلف.
shader_type spatial;
render_mode diffuse_lambert;
global uniform float w_lamps;
varying flat vec3 paint;
varying vec3 wp;

void vertex() {
	wp = VERTEX;
	paint = INSTANCE_CUSTOM.rgb;
}

void fragment() {
	vec3 c = pow(COLOR.rgb, vec3(2.2)) * mix(vec3(1.0), paint, step(0.6, COLOR.a));
	float d = 0.45 * (1.0 - smoothstep(0.1, 1.15, wp.y)) * (0.75 + 0.25 * sin(wp.z * 5.3 + sin(wp.y * 7.0 + wp.x * 3.0) * 1.7)) + 0.08 * clamp(wp.y, 0.0, 1.0);
	ALBEDO = mix(c, vec3(0.235, 0.120, 0.062) * 1.35, clamp(d, 0.0, 0.85));
	float gl = UV2.y > 1.5 ? 0.7 : UV2.y * (1.0 - d * 0.8);
	ROUGHNESS = 1.0 - 0.72 * gl;
	SPECULAR = 0.12 + 0.5 * gl;
	float fr = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	EMISSION = vec3(0.42, 0.52, 0.64) * (fr * 0.55 + 0.035) * gl * gl * (1.0 - w_lamps);      // لمعة السما
}
