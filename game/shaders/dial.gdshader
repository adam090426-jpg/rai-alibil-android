// عدّاد السرعة في شاشة السواقة (moto_hud.gd): نص دايرة بحد دهبي، 15 خط على الطرف، وقوس بيتملي مع السرعة. رسمة واحدة.
shader_type canvas_item;
render_mode unshaded;
uniform float k = 0.0;                                  // 0..1
uniform vec4 hot : source_color = vec4(0.851, 0.643, 0.255, 1.0);
const vec2 BOX = vec2(190.0, 112.0);                    // زي الرسمة (art/ui/design/car.jpg)
const vec2 MID = vec2(95.0, 98.0);
const vec3 DEEP = vec3(0.141, 0.082, 0.043);
const vec3 GOLD = vec3(0.851, 0.643, 0.255);
const vec3 NAVY = vec3(0.078, 0.137, 0.239);
const vec3 CREAM = vec3(1.0, 0.953, 0.839);

void fragment() {
	vec2 p = UV * BOX - MID;
	float aa = max(fwidth(p.x), 0.001);
	float len = length(p);
	float q = p.y < 0.0 ? len : max(abs(p.x), p.y + 79.0);
	vec3 c = mix(NAVY, GOLD, clamp((q - 89.0) / aa + 0.5, 0.0, 1.0));
	c = mix(c, DEEP, clamp((q - 93.0) / aa + 0.5, 0.0, 1.0));
	// الخطوط: النص الشمال زي اليمين
	vec2 m = vec2(abs(p.x), p.y);
	float i = clamp(round(atan(-m.y, m.x) / PI * 14.0), 0.0, 7.0);
	vec2 d = vec2(cos(i * PI / 14.0), -sin(i * PI / 14.0));
	bool big = mod(i, 2.0) < 0.5;
	float along = dot(m, d);
	float side = abs(dot(m, vec2(-d.y, d.x)));
	float t = clamp(((big ? 2.0 : 1.0) - side) / aa + 0.5, 0.0, 1.0) * clamp((along - (big ? 72.0 : 78.0)) / aa + 0.5, 0.0, 1.0) * clamp((85.0 - along) / aa + 0.5, 0.0, 1.0);
	c = mix(c, CREAM, t);
	// القوس من الشمال لليمين
	float a = atan(-p.y, -p.x) / PI;
	float arc = clamp((4.5 - abs(len - 66.0)) / aa + 0.5, 0.0, 1.0) * clamp(-p.y / aa + 0.5, 0.0, 1.0) * clamp((k - a) * PI * 66.0 / aa + 0.5, 0.0, 1.0) * step(0.004, k);
	c = mix(c, hot.rgb, arc);
	COLOR = vec4(c, clamp((95.0 - q) / aa + 0.5, 0.0, 1.0) * COLOR.a);
}
