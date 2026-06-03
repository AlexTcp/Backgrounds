shader_type canvas_item;

// Underwater Caustics — the dancing bright light-web on a pool floor, built from
// layered, warped 1 - abs(sin) filaments. Pure procedural, no textures (cheap).

uniform sampler2D gradient_palette : repeat_disable, filter_linear;
uniform float speed : hint_range(0.0, 2.0) = 0.5;
uniform float scale : hint_range(2.0, 16.0) = 6.0;
uniform float intensity : hint_range(0.5, 4.0) = 1.6;

const float ASPECT = 1.77778;

void fragment() {
	vec2 uv = UV; uv.x *= ASPECT; uv *= scale;
	float t = TIME * speed;

	float c = 1.0;
	for (int i = 0; i < 3; i++) {
		float fi = float(i);
		vec2 p = uv + vec2(sin(t + fi * 1.3), cos(t * 0.9 + fi * 2.1)) * 0.6;
		p += 0.5 * vec2(sin(p.y * 1.3 + t), cos(p.x * 1.1 - t));
		float w  = 1.0 - abs(sin(p.x + p.y * 0.7));
		float w2 = 1.0 - abs(sin(p.x * 0.7 - p.y));
		c *= w * w2;
		uv *= 1.3;
	}

	float caustic = pow(clamp(c * intensity, 0.0, 1.0), 0.6);
	vec3 deep  = texture(gradient_palette, vec2(0.1, 0.5)).rgb * 0.4;
	vec3 light = texture(gradient_palette, vec2(0.95, 0.5)).rgb;
	COLOR = vec4(deep + light * caustic, 1.0);
}
