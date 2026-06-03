shader_type canvas_item;

// Plasma Lava-Lamp — classic summed-sine field mapped through the palette ramp.
// Pure trig, no textures: the cheapest style in the set.

uniform sampler2D gradient_palette : repeat_disable, filter_linear;
uniform float speed : hint_range(0.0, 2.0) = 0.4;
uniform float scale : hint_range(1.0, 12.0) = 5.0;

const float ASPECT = 1.77778;

void fragment() {
	vec2 uv = UV; uv.x *= ASPECT;
	vec2 p = uv * scale;
	float t = TIME * speed;

	float v = 0.0;
	v += sin(p.x + t);
	v += sin(p.y * 0.9 + t * 0.9);
	v += sin((p.x + p.y) * 0.7 + t * 1.1);
	v += sin(length(p - vec2(scale * 0.5)) * 0.8 + t * 1.3);

	float tt = 0.5 + 0.25 * v; // v in [-4,4] -> ~[-0.5,1.5]
	COLOR = vec4(texture(gradient_palette, vec2(clamp(tt, 0.0, 1.0), 0.5)).rgb, 1.0);
}
