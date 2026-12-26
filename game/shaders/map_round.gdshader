shader_type canvas_item;
// الخريطة الصغيرة مدوّرة: أي حاجة برّه الدايرة ما بتترسم. (mid, radius) بوحدات الواجهة، و radius = 0 يعني الخريطة الكبيرة
uniform vec2 mid = vec2(0.0);
uniform float radius = 0.0;
varying vec2 at;
void vertex() { at = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy; }
void fragment() {
	if (radius > 0.0) COLOR.a *= 1.0 - smoothstep(radius - 1.0, radius + 0.5, distance(at, mid));
}
