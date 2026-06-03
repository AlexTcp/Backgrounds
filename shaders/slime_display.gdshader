shader_type canvas_item;

// Slime Mold — DISPLAY pass. Dark substrate with bright palette-tinted veins.

uniform sampler2D buffer : filter_linear;
uniform sampler2D gradient_palette : repeat_disable, filter_linear;

void fragment(){
	float v = texture(buffer, UV).r;
	vec3 sub = texture(gradient_palette, vec2(0.02, 0.5)).rgb * 0.15;
	vec3 vein = texture(gradient_palette, vec2(clamp(0.4 + v * 0.6, 0.0, 1.0), 0.5)).rgb;
	COLOR = vec4(sub + vein * v * 1.2, 1.0);
}
