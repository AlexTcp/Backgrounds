shader_type canvas_item;

// Rolling Fog Banks — layered soft mist drifting horizontally at different
// depths over a moody vertical gradient. Cheap and minimal.

uniform sampler2D gradient_palette : repeat_disable, filter_linear;
uniform float speed : hint_range(0.0, 1.0) = 0.05;
uniform float fog_density : hint_range(0.0, 2.0) = 1.0;

const float ASPECT = 1.77778;

float hash21(highp vec2 p) { p = fract(p * vec2(123.34, 345.45)); p += dot(p, p + 34.345); return fract(p.x * p.y); }
float vnoise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
	           mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x), u.y);
}
float fbm(vec2 p) { float v = 0.0, a = 0.5; for (int i = 0; i < 5; i++) { v += a * vnoise(p); p *= 2.0; a *= 0.5; } return v; }

float band(vec2 uv, float y, float sc, float sp, float t) {
	float n = fbm(vec2(uv.x * sc + t * sp, y));
	float v = smoothstep(0.4, 0.7, n);
	float vfall = smoothstep(0.5, 0.0, abs(uv.y - (0.3 + 0.4 * n)));
	return v * vfall;
}

void fragment() {
	vec2 uv = UV; uv.x *= ASPECT;
	float t = TIME;

	vec3 base = mix(texture(gradient_palette, vec2(0.15, 0.5)).rgb * 0.5,
	                texture(gradient_palette, vec2(0.40, 0.5)).rgb * 0.7, uv.y);

	float fog = band(uv, 1.3, 2.0, speed * 1.0, t) * 0.6;
	fog += band(uv, 5.7, 3.0, speed * 1.7, t) * 0.5;
	fog += band(uv, 9.1, 4.5, speed * 2.5, t) * 0.4;
	fog = clamp(fog * fog_density, 0.0, 1.0);

	vec3 mist = texture(gradient_palette, vec2(0.9, 0.5)).rgb;
	COLOR = vec4(mix(base, mist, fog), 1.0);
}
