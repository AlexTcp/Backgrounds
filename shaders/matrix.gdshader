shader_type canvas_item;

// Matrix Digital Rain — columns of falling glyphs with a near-white head and a
// fading tail behind it; each column at its own speed.

uniform sampler2D gradient_palette : repeat_disable, filter_linear;
uniform float cols = 48.0;

const float ASPECT = 1.77778;

float hash11(highp float x){ return fract(sin(x*127.1)*43758.5453); }
float hash21(highp vec2 p){ p=fract(p*vec2(123.34,345.45)); p+=dot(p,p+34.345); return fract(p.x*p.y); }

void fragment(){
	float rows = cols / ASPECT * 0.5;      // taller glyph cells
	vec2 grid = vec2(floor(UV.x * cols), floor(UV.y * rows));
	float col = grid.x;

	float speed = 0.3 + 0.7 * hash11(col);
	float offset = hash11(col + 13.0);
	float head = fract(TIME * speed + offset) * rows;
	float dist = head - grid.y;            // >0 = tail above the head

	float glyph = step(0.5, hash21(grid + floor(vec2(0.0, TIME * 8.0))));
	float bright = dist < 0.0 ? 0.0 : exp(-dist * 0.25);
	float headGlow = smoothstep(1.0, 0.0, abs(dist));

	vec3 base = texture(gradient_palette, vec2(0.0, 0.5)).rgb * 0.04;
	vec3 rain = texture(gradient_palette, vec2(0.85, 0.5)).rgb;
	COLOR = vec4(base + rain * bright * glyph + vec3(1.0) * headGlow * glyph, 1.0);
}
