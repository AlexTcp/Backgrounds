shader_type canvas_item;

// Liquid Paint Trails — DISPLAY pass. Samples the accumulated buffer and maps
// intensity through the palette (dark base -> bright ink) with a soft glow.

uniform sampler2D buffer : filter_linear;
uniform sampler2D gradient_palette : repeat_disable, filter_linear;

void fragment(){
	float v = texture(buffer, UV).r;
	vec3 dark = texture(gradient_palette, vec2(0.05, 0.5)).rgb * 0.2;
	vec3 ink = texture(gradient_palette, vec2(clamp(0.3 + v * 0.7, 0.0, 1.0), 0.5)).rgb;
	COLOR = vec4(mix(dark, ink, smoothstep(0.0, 0.3, v)) + ink * v * 0.5, 1.0);
}
