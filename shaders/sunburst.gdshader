shader_type canvas_item;

// Pinwheel Sunburst — crisp radial spokes rotate from a bright central hub,
// alternating two palette colors, with a counter-rotating fine shimmer.

uniform sampler2D gradient_palette : repeat_disable, filter_linear;
uniform float spokes = 16.0;
uniform float rot = 0.2;

const float ASPECT = 1.77778;

void fragment(){
	vec2 uv = (UV - 0.5); uv.x *= ASPECT;
	float ang = atan(uv.y, uv.x);
	float r = length(uv);

	float w = fract(ang / (2.0 * PI) * spokes + TIME * rot);
	vec3 a = texture(gradient_palette, vec2(0.85, 0.5)).rgb;
	vec3 b = texture(gradient_palette, vec2(0.25, 0.5)).rgb;
	vec3 col = mix(a, b, step(0.5, w));
	col *= 0.5 + 0.5 * exp(-r * 1.5);

	float w2 = step(0.5, fract(ang / (2.0 * PI) * spokes * 2.0 - TIME * rot * 1.5));
	col *= 0.9 + 0.1 * w2;
	col += texture(gradient_palette, vec2(0.97, 0.5)).rgb * smoothstep(0.08, 0.0, r);
	COLOR = vec4(col, 1.0);
}
