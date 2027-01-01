// ضل الملامسة تحت العربات (actors/traffic.gd): مربع واحد لكل عربية في MultiMesh واحد. INSTANCE_CUSTOM = (نص العرض، نص الطول، القوة)
shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled, shadows_disabled;
global uniform float w_lamps;
varying flat vec3 box;
varying vec2 at;

void vertex() {
	box = INSTANCE_CUSTOM.rgb;
	at = VERTEX.xz * (box.xy + 0.45);
	vec3 p = vec3(at.x, VERTEX.y, at.y);
	// زي road.gdshader: أقرب في العمق حبة، عشان الأرض ما تقطعو
	POSITION = PROJECTION_MATRIX * vec4((MODELVIEW_MATRIX * vec4(p, 1.0)).xyz * 0.988, 1.0);
}

void fragment() {
	vec2 q = abs(at) - box.xy + 0.12;
	float d = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0);
	ALBEDO = vec3(0.045, 0.030, 0.020);
	ALPHA = (1.0 - smoothstep(-0.30, 0.55, d)) * box.z * (1.0 - w_lamps * 0.35);
}
