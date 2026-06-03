shader_type canvas_item;

// Ink-in-Water Diffusion — looping ink blooms grow from hashed centers, their
// edges curled by domain-warp noise, then fade as they dissipate into clear water.

uniform sampler2D gradient_palette : repeat_disable, filter_linear;
uniform float speed : hint_range(0.0, 1.0) = 0.25;
uniform float bloom_scale : hint_range(0.1, 1.0) = 0.4;
uniform float warp : hint_range(0.0, 1.0) = 0.4;

const float ASPECT = 1.77778;

float hash21(highp vec2 p) { p = fract(p * vec2(123.34, 345.45)); p += dot(p, p + 34.345); return fract(p.x * p.y); }
vec2 hash22(highp vec2 p) { return fract(sin(vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
	           mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x), u.y);
}
float fbm(vec2 p) { float v = 0.0, a = 0.5; for (int i = 0; i < 4; i++) { v += a * vnoise(p); p *= 2.0; a *= 0.5; } return v; }

void fragment() {
	vec2 uv = UV; uv.x *= ASPECT;
	float t = TIME * speed;

	float ink = 0.0;
	for (int i = 0; i < 5; i++) {
		float fi = float(i);
		float cyc = t * 0.3 + fi * 0.2;
		float life = fract(cyc);                       // 0..1 looping lifetime
		vec2 center = hash22(vec2(fi, floor(cyc)));     // new spot each cycle
		center.x *= ASPECT;
		float radius = life * bloom_scale * ASPECT * 1.5;
		float warpn = (fbm(uv * 4.0 + fi) - 0.5) * warp; // curling edge
		float r = length(uv - center) + warpn;
		float bloom = smoothstep(radius, radius * 0.4, r) * (1.0 - life);
		ink += bloom;
	}
	ink = clamp(ink, 0.0, 1.0);

	vec3 water = texture(gradient_palette, vec2(0.95, 0.5)).rgb; // light clear water
	vec3 inkc  = texture(gradient_palette, vec2(0.05, 0.5)).rgb; // dark ink
	COLOR = vec4(mix(water, inkc, ink), 1.0);
}
