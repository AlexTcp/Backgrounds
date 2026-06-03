shader_type canvas_item;

// Flowing Silk Sheen — domain-warped anisotropic highlights running along the
// fabric weave, modulated by low-frequency folds so the cloth gently ripples.

uniform sampler2D gradient_palette : repeat_disable, filter_linear;
uniform float speed : hint_range(0.0, 1.0) = 0.15;
uniform float sheen_freq : hint_range(2.0, 30.0) = 12.0;
uniform float warp : hint_range(0.0, 2.0) = 0.8;
uniform float sharpness : hint_range(1.0, 8.0) = 3.0;

const float ASPECT = 1.77778;

float hash21(highp vec2 p) { p = fract(p * vec2(123.34, 345.45)); p += dot(p, p + 34.345); return fract(p.x * p.y); }
float vnoise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
	           mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x), u.y);
}
float fbm(vec2 p) { float v = 0.0, a = 0.5; for (int i = 0; i < 4; i++) { v += a * vnoise(p); p *= 2.0; a *= 0.5; } return v; }

void fragment() {
	vec2 uv = UV; uv.x *= ASPECT;
	float t = TIME * speed;

	float wx = fbm(uv * 2.0 + vec2(0.0, t));
	float wy = fbm(uv * 2.0 + vec2(3.1, -t));
	vec2 wuv = uv + warp * vec2(wx, wy);

	float sheen = pow(0.5 + 0.5 * sin(wuv.x * sheen_freq + t * 3.0), sharpness);
	float folds = fbm(uv * 3.0 + vec2(t * 0.3, 0.0));
	float bright = clamp(0.3 + 0.5 * folds + 0.6 * sheen, 0.0, 1.0);

	COLOR = vec4(texture(gradient_palette, vec2(bright, 0.5)).rgb, 1.0);
}
