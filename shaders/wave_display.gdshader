shader_type canvas_item;

// Ripple Tank — DISPLAY pass. Shades the height field with a gradient-normal
// specular for a refractive water look, mapped through the palette.

uniform sampler2D buffer : filter_linear;
uniform sampler2D gradient_palette : repeat_disable, filter_linear;
uniform vec2 tex_size = vec2(640.0, 360.0);

void fragment(){
	vec2 px = 1.0 / tex_size;
	float h  = texture(buffer, UV).r * 2.0 - 1.0;
	float hx = texture(buffer, UV + vec2(px.x, 0.0)).r * 2.0 - 1.0;
	float hy = texture(buffer, UV + vec2(0.0, px.y)).r * 2.0 - 1.0;

	vec3 n = normalize(vec3(h - hx, h - hy, 0.2));
	float spec = pow(max(dot(n, normalize(vec3(0.4, 0.5, 0.7))), 0.0), 16.0);
	float t = clamp(0.5 + h * 0.8, 0.0, 1.0);
	vec3 col = texture(gradient_palette, vec2(t, 0.5)).rgb;
	COLOR = vec4(col + spec * 0.6, 1.0);
}
