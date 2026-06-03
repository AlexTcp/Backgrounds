shader_type canvas_item;

// Reaction-Diffusion Garden — DISPLAY pass. Maps chemical B through the palette.

uniform sampler2D buffer : filter_linear;
uniform sampler2D gradient_palette : repeat_disable, filter_linear;

void fragment(){
	vec2 ab = texture(buffer, UV).rg;
	float v = clamp(ab.g * 3.0, 0.0, 1.0);
	COLOR = vec4(texture(gradient_palette, vec2(v, 0.5)).rgb, 1.0);
}
