shader_type canvas_item;

// Op-Art Moiré — concentric-ring fields from slowly moving centers plus a
// rotating line field beat against each other into drifting moiré interference.

uniform sampler2D gradient_palette : repeat_disable, filter_linear;
uniform float freq = 60.0;

const float ASPECT = 1.77778;

void fragment(){
	vec2 uvp = UV; uvp.x *= ASPECT;
	vec2 c1 = vec2(ASPECT * 0.5, 0.5) + 0.15 * vec2(sin(TIME * 0.30), cos(TIME * 0.23));
	vec2 c2 = vec2(ASPECT * 0.5, 0.5) - 0.15 * vec2(sin(TIME * 0.27), cos(TIME * 0.31));

	float r1 = sin(length(uvp - c1) * freq);
	float r2 = sin(length(uvp - c2) * freq);
	float lines = sin((uvp.x * cos(TIME * 0.2) + uvp.y * sin(TIME * 0.2)) * freq);

	float m = r1 * r2 + lines * 0.3;
	float band = smoothstep(-0.1, 0.1, m);
	COLOR = vec4(texture(gradient_palette, vec2(band, 0.5)).rgb, 1.0);
}
