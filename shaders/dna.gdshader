shader_type canvas_item;

// DNA Helix — two glowing antiphase backbone strands with depth shading (front
// strand brighter) and base-pair rungs between them, rotating in 3D.

uniform sampler2D gradient_palette : repeat_disable, filter_linear;
uniform float rot = 1.5;
uniform float freq = 11.0;

const float ASPECT = 1.77778;

void fragment(){
	float x = (UV.x - 0.5) * ASPECT + 0.5;
	float y = UV.y;
	float phase = y * freq + TIME * rot;
	float amp = 0.16;

	float x1 = 0.5 + amp * sin(phase);
	float x2 = 0.5 + amp * sin(phase + PI);
	float depth1 = cos(phase);
	float depth2 = cos(phase + PI);

	float s1 = smoothstep(0.014 + 0.006 * depth1, 0.0, abs(x - x1)) * (0.55 + 0.45 * depth1);
	float s2 = smoothstep(0.014 + 0.006 * depth2, 0.0, abs(x - x2)) * (0.55 + 0.45 * depth2);

	float band = smoothstep(0.04, 0.0, abs(fract(y * freq / PI) - 0.5));
	float between = step(min(x1, x2), x) * step(x, max(x1, x2));
	float rung = band * between * abs(sin(phase)) * 0.7;

	vec3 base = texture(gradient_palette, vec2(0.02, 0.5)).rgb * 0.1;
	vec3 strand = texture(gradient_palette, vec2(0.9, 0.5)).rgb;
	vec3 rungc = texture(gradient_palette, vec2(0.5, 0.5)).rgb;
	COLOR = vec4(base + strand * (s1 + s2) + rungc * rung, 1.0);
}
