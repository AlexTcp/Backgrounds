shader_type canvas_item;

// Aurora Veil — drifting, braiding northern-lights curtains over a dark sky.
// Palette-driven: the active 6-stop ramp recolors the curtains + sky.

uniform sampler2D gradient_palette : repeat_disable, filter_linear;
uniform float speed : hint_range(0.0, 2.0) = 0.15;
uniform float curtain_count : hint_range(1.0, 12.0) = 5.0;
uniform float warp_strength : hint_range(0.0, 1.0) = 0.35;

float hash21(highp vec2 p) { p = fract(p * vec2(123.34, 345.45)); p += dot(p, p + 34.345); return fract(p.x * p.y); }
float vnoise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
	           mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x), u.y);
}
float fbm(vec2 p) { float v = 0.0, a = 0.5; for (int i = 0; i < 4; i++) { v += a * vnoise(p); p *= 2.0; a *= 0.5; } return v; }

void fragment() {
	vec2 uv = UV;
	float t = TIME * speed;

	// Slow noise warps the horizontal curtain position, more so up high.
	float w = fbm(vec2(uv.x * 3.0, uv.y * 1.5 + t)) - 0.5;
	float x = uv.x + w * warp_strength;

	// Two braided curtain sets at different frequencies/phases.
	float bands = pow(abs(sin((x * curtain_count + w) * 3.14159)), 8.0);
	bands += 0.5 * pow(abs(sin((x * curtain_count * 1.7 + w * 1.3 + 0.5) * 3.14159)), 10.0);

	// Curtains hang from the top: brighter up high, fading toward the floor.
	float vfall = smoothstep(0.0, 1.0, 1.0 - uv.y);
	float intensity = clamp(bands * (0.4 + 0.8 * vfall), 0.0, 1.0);
	intensity *= 0.7 + 0.3 * sin(t * 2.0 + x * 10.0); // gentle shimmer

	vec3 sky = texture(gradient_palette, vec2(0.05, 0.5)).rgb * 0.25;
	vec3 glow = texture(gradient_palette, vec2(clamp(0.4 + intensity * 0.6, 0.0, 1.0), 0.5)).rgb;
	COLOR = vec4(sky + glow * intensity, 1.0);
}
