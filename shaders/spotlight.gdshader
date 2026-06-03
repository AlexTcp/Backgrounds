shader_type canvas_item;

// Cursor Spotlight Reveal — a near-black screen hiding an animated pattern that's
// only visible inside a soft spotlight tracking the cursor.

uniform sampler2D gradient_palette : repeat_disable, filter_linear;
uniform vec2 mouse = vec2(0.5);
uniform float radius = 0.22;

const float ASPECT = 1.77778;

void fragment(){
	vec2 uvp = UV; uvp.x *= ASPECT;
	vec2 m = mouse; m.x *= ASPECT;

	// Hidden plasma field.
	vec2 p = UV * 6.0;
	float v = sin(p.x + TIME) + sin(p.y * 0.9 + TIME * 0.9)
		+ sin((p.x + p.y) * 0.7 + TIME * 1.1) + sin(length(UV - 0.5) * 8.0 + TIME);
	float t = clamp(0.5 + 0.2 * v, 0.0, 1.0);
	vec3 field = texture(gradient_palette, vec2(t, 0.5)).rgb;

	float mask = smoothstep(radius, radius * 0.3, length(uvp - m));
	vec3 base = texture(gradient_palette, vec2(0.0, 0.5)).rgb * 0.05;
	COLOR = vec4(base + field * mask, 1.0);
}
