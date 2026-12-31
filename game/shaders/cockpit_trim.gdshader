// الطبلون الأسود والدركسون (cockpit.gd): قراية واحدة من صورة صغيرة، وما في حساب تقيل، فأخف من شادر جسم العربية.
// COLOR.rgb اللون، COLOR.a المعدن. UV2.x الخامة: 0 سادة، 1 جلد، 2 خشب، 3 خياطة. UV2.y الخشونة. القيم من core/cockpit_maker.gd
shader_type spatial;
render_mode diffuse_lambert;
uniform sampler2D trim : filter_linear_mipmap, repeat_enable;      // R حبّة الجلد، G عروق الخشب، B الغرز
varying vec3 hi;
varying vec3 lo;
varying vec3 pick;

void vertex() {
	hi = pow(COLOR.rgb, vec3(2.2));
	float t = floor(UV2.x + 0.5);
	pick = vec3(float(t == 1.0), float(t == 2.0), float(t == 3.0));
	lo = t == 1.0 ? hi * 0.55 : (t == 2.0 ? vec3(0.100, 0.044, 0.020) : (t == 3.0 ? vec3(0.080, 0.075, 0.073) : hi));
}

void fragment() {
	float k = dot(texture(trim, UV).rgb, pick);
	ALBEDO = mix(lo, hi, k);
	ROUGHNESS = UV2.y + (1.0 - k) * pick.x * 0.25;           // الفواصل بين الحبّات ما بتلمع: بيبان إنو جلد
	METALLIC = COLOR.a;
	SPECULAR = 0.4;
}
