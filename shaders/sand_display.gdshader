shader_type canvas_item;

// Falling Sand — DISPLAY pass. Filled cells = bright palette sand, empty = dark.

uniform sampler2D buffer : filter_nearest;
uniform sampler2D gradient_palette : repeat_disable, filter_linear;

void fragment(){
	float v = texture(buffer, UV).r;
	vec3 empty = texture(gradient_palette, vec2(0.0, 0.5)).rgb * 0.08;
	vec3 sand = texture(gradient_palette, vec2(0.85, 0.5)).rgb;
	COLOR = vec4(mix(empty, sand, step(0.5, v)), 1.0);
}
