shader_type canvas_item;

// Molten Gold Pour — domain-warped FBM height field lit with a finite-difference
// normal for rolling specular highlights over a warm-to-dark palette sheen.

uniform sampler2D gradient_palette : repeat_disable, filter_linear;
uniform float speed : hint_range(0.0, 1.0) = 0.08;
uniform float warp : hint_range(0.0, 2.0) = 1.0;
uniform float shininess : hint_range(1.0, 64.0) = 24.0;

const float ASPECT = 1.77778;

float hash21(highp vec2 p) { p = fract(p * vec2(123.34, 345.45)); p += dot(p, p + 34.345); return fract(p.x * p.y); }
float vnoise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
	           mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x), u.y);
}
float fbm(vec2 p) { float v = 0.0, a = 0.5; for (int i = 0; i < 5; i++) { v += a * vnoise(p); p *= 2.0; a *= 0.5; } return v; }

float height(vec2 p, float t) {
	vec2 q = vec2(fbm(p + vec2(0.0, t)), fbm(p + vec2(5.2, 1.3 - t)));
	return fbm(p + warp * q + vec2(t * 0.5, 0.0));
}

void fragment() {
	vec2 uv = UV; uv.x *= ASPECT; uv *= 3.0;
	float t = TIME * speed;
	float e = 0.02;

	float h  = height(uv, t);
	float hx = height(uv + vec2(e, 0.0), t);
	float hy = height(uv + vec2(0.0, e), t);
	vec3 n = normalize(vec3(h - hx, h - hy, e * 4.0));
	vec3 L = normalize(vec3(0.5, 0.6, 0.7));

	float spec = pow(max(dot(n, L), 0.0), shininess);
	float roll = pow(max(sin(h * 6.2831 + t * 3.0), 0.0), 6.0); // moving sheen band

	vec3 base = texture(gradient_palette, vec2(clamp(h, 0.0, 1.0), 0.5)).rgb;
	vec3 col = base + vec3(spec) * 0.8 + base * roll * 0.5;
	COLOR = vec4(clamp(col, 0.0, 1.0), 1.0);
}
