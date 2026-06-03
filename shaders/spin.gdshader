// =============================================================================
// spin.gdshader  —  "Vadosa Swirl" (Balatro-style paint vortex)  [style: item 1]
// =============================================================================
// A domain-warped paint swirl rotating around screen center, mapped through the
// shared gradient_palette with a hard-ish contrast so colors read as flat paint
// pools rather than smooth gradients. Reads the optional `intensity` mood uniform
// (item 4): higher intensity spins faster and cranks contrast.
// =============================================================================
shader_type canvas_item;

uniform sampler2D gradient_palette : repeat_disable, filter_linear;
uniform float spin_speed = 0.35;
uniform float swirl = 2.0;
uniform float contrast = 1.4;
uniform float scale = 2.0;
uniform float intensity = 0.3; // mood (item 4); 0..1

float hash21(highp vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float amp = 0.5;
	for (int i = 0; i < 5; i++) {
		v += amp * vnoise(p);
		p *= 2.0;
		amp *= 0.5;
	}
	return v;
}

void fragment() {
	float boost = mix(0.7, 1.6, clamp(intensity, 0.0, 1.0));

	// Centered, aspect-corrected (1280x720) polar coords.
	vec2 uv = UV - 0.5;
	uv.x *= 1.77778;
	float r = length(uv);
	float a = atan(uv.y, uv.x);

	// Spin: rotate the angle by time plus a radius-dependent swirl.
	a += TIME * spin_speed * boost + r * swirl;
	vec2 suv = vec2(cos(a), sin(a)) * r * scale;

	// Domain warp the swirled coordinate so the paint flows.
	float t = TIME * spin_speed * 0.3 * boost;
	vec2 warp = vec2(fbm(suv + t), fbm(suv + vec2(5.2, 1.3) + t));
	float n = fbm(suv + warp * 1.5);

	// Flatten toward paint pools.
	n = clamp((n - 0.5) * (contrast * boost) + 0.5, 0.0, 1.0);

	vec3 col = texture(gradient_palette, vec2(n, 0.5)).rgb;
	COLOR = vec4(col, 1.0);
}
