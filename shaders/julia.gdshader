shader_type canvas_item;

// Julia Set Morph — a live Julia fractal whose complex seed c is steered by the
// cursor; smooth-iteration coloring through the palette, with a gentle idle drift.

uniform sampler2D gradient_palette : repeat_disable, filter_linear;
uniform vec2 mouse = vec2(0.5);
uniform float zoom = 1.3;

const float ASPECT = 1.77778;

void fragment(){
	vec2 uv = (UV - 0.5); uv.x *= ASPECT; uv *= 3.0 / zoom;
	vec2 c = vec2(-0.8, 0.156) + (mouse - 0.5) * vec2(1.2, 1.2);

	vec2 z = uv;
	float it = 0.0;
	const float MAX = 96.0;
	for(int i = 0; i < 96; i++){
		z = vec2(z.x*z.x - z.y*z.y, 2.0*z.x*z.y) + c;
		if(dot(z, z) > 16.0) break;
		it += 1.0;
	}

	float t;
	if(it >= MAX) t = 0.0;
	else t = (it + 1.0 - log(log(length(z)) + 1e-5) / log(2.0)) / MAX;
	t = clamp(t + 0.05 * sin(TIME * 0.3), 0.0, 1.0);
	COLOR = vec4(texture(gradient_palette, vec2(t, 0.5)).rgb, 1.0);
}
