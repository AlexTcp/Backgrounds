shader_type canvas_item;

// Volumetric God Rays — angular light shafts fanning from an off-screen sun,
// drifting through haze, with a radial falloff so they fade with distance.

uniform sampler2D gradient_palette : repeat_disable, filter_linear;
uniform float speed : hint_range(0.0, 2.0) = 0.3;
uniform float ray_density : hint_range(4.0, 40.0) = 16.0;
uniform vec2 source_uv = vec2(0.15, -0.1);

const float ASPECT = 1.77778;

float hash11(highp float x) { return fract(sin(x * 127.1) * 43758.5453); }
float anoise(float a) { float i = floor(a), f = fract(a); f = f * f * (3.0 - 2.0 * f); return mix(hash11(i), hash11(i + 1.0), f); }
float fbmA(float a) { float v = 0.0, amp = 0.5; for (int i = 0; i < 4; i++) { v += amp * anoise(a); a *= 2.0; amp *= 0.5; } return v; }

void fragment() {
	vec2 d = UV - source_uv; d.x *= ASPECT;
	float ang = atan(d.y, d.x);
	float dist = length(d);

	float rays = pow(fbmA(ang * ray_density + TIME * speed), 1.5);
	float falloff = smoothstep(1.4, 0.0, dist);
	float intensity = clamp(rays * falloff + 0.12 * falloff, 0.0, 1.0);

	vec3 dark = texture(gradient_palette, vec2(0.1, 0.5)).rgb * 0.3;
	vec3 lite = texture(gradient_palette, vec2(0.95, 0.5)).rgb;
	COLOR = vec4(dark + lite * intensity, 1.0);
}
