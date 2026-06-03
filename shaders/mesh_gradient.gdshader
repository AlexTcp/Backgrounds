shader_type canvas_item;

// Soft Mesh Gradient — a handful of moving control points, each a palette color,
// blended by smooth inverse-distance weighting. No edges; clean, modern, cheap.

uniform sampler2D gradient_palette : repeat_disable, filter_linear;
uniform float speed : hint_range(0.0, 1.0) = 0.2;

const float ASPECT = 1.77778;

void fragment() {
	vec2 uv = UV; uv.x *= ASPECT;
	float t = TIME * speed;
	vec2 a = vec2(ASPECT, 1.0);

	vec2 p0 = vec2(0.30 + 0.20 * sin(t),       0.30 + 0.20 * cos(t * 0.9)) * a;
	vec2 p1 = vec2(0.70 + 0.20 * cos(t * 1.1), 0.40 + 0.20 * sin(t * 1.3)) * a;
	vec2 p2 = vec2(0.50 + 0.25 * sin(t * 0.7), 0.70 + 0.20 * cos(t * 0.8)) * a;
	vec2 p3 = vec2(0.40 + 0.20 * cos(t * 1.5), 0.60 + 0.25 * sin(t * 0.6)) * a;

	float w0 = 1.0 / (0.02 + dot(uv - p0, uv - p0));
	float w1 = 1.0 / (0.02 + dot(uv - p1, uv - p1));
	float w2 = 1.0 / (0.02 + dot(uv - p2, uv - p2));
	float w3 = 1.0 / (0.02 + dot(uv - p3, uv - p3));
	float sw = w0 + w1 + w2 + w3;

	float tt = (w0 * 0.15 + w1 * 0.50 + w2 * 0.80 + w3 * 0.95) / sw;
	COLOR = vec4(texture(gradient_palette, vec2(clamp(tt, 0.0, 1.0), 0.5)).rgb, 1.0);
}
