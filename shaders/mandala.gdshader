shader_type canvas_item;

// Kaleidoscope Mandala — noise folded through radial mirror-symmetry, slowly
// rotating, with a soft focal vignette toward the center.

uniform sampler2D gradient_palette : repeat_disable, filter_linear;
uniform float sectors : hint_range(3.0, 24.0) = 8.0;
uniform float rotate_speed : hint_range(0.0, 1.0) = 0.1;
uniform float scale : hint_range(1.0, 8.0) = 3.0;

const float ASPECT = 1.77778;

float hash21(highp vec2 p) { p = fract(p * vec2(123.34, 345.45)); p += dot(p, p + 34.345); return fract(p.x * p.y); }
float vnoise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
	           mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x), u.y);
}
float fbm(vec2 p) { float v = 0.0, a = 0.5; for (int i = 0; i < 5; i++) { v += a * vnoise(p); p *= 2.0; a *= 0.5; } return v; }

void fragment() {
	vec2 uv = UV - 0.5; uv.x *= ASPECT;          // aspect-correct so it's round
	float ang = atan(uv.y, uv.x) + TIME * rotate_speed;
	float rad = length(uv);

	float sector = 2.0 * PI / sectors;
	float a = mod(ang, sector);
	a = abs(a - sector * 0.5);                    // mirror within the sector

	vec2 p = vec2(cos(a), sin(a)) * rad * scale * 4.0;
	float n = fbm(p + vec2(0.0, TIME * 0.1));
	float ring = 0.5 + 0.5 * sin(rad * 30.0 - TIME * 0.5);
	float t = clamp(n * 0.7 + ring * 0.3, 0.0, 1.0);
	t *= smoothstep(0.9, 0.1, rad);               // focal vignette

	COLOR = vec4(texture(gradient_palette, vec2(t, 0.5)).rgb, 1.0);
}
