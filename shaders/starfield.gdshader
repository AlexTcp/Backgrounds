shader_type canvas_item;

// Starfield & Nebula — palette-tinted FBM nebula clouds behind two parallax
// layers of procedurally twinkling stars, all drifting slowly.

uniform sampler2D gradient_palette : repeat_disable, filter_linear;
uniform float speed : hint_range(0.0, 1.0) = 0.02;
uniform float star_density : hint_range(0.80, 0.99) = 0.96;
uniform float nebula_scale : hint_range(1.0, 6.0) = 2.5;
uniform float twinkle_rate : hint_range(0.0, 6.0) = 3.0;

const float ASPECT = 1.77778;

// Precision-independent hash: integer/bitwise math is exact in GLES3 even when
// the device ignores `highp`, so neighbouring lattice cells get distinct values
// instead of collapsing to a constant plateau (the mediump fract(p.x*p.y)
// overflow that fractured Starfield into vertical bands on Android).
float hash21(vec2 p) {
	uvec2 u = floatBitsToUint(p);
	uint h = (u.x * 73856093u) ^ (u.y * 19349663u);
	h ^= h >> 13u; h *= 0x85ebca6bu; h ^= h >> 16u;
	return float(h & 0x00ffffffu) * (1.0 / 16777216.0); // [0,1)
}
float vnoise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
	           mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x), u.y);
}
float fbm(vec2 p) { float v = 0.0, a = 0.5; for (int i = 0; i < 5; i++) { v += a * vnoise(p); p *= 2.0; a *= 0.5; } return v; }

float starLayer(vec2 uv, float cells, float dens, float drift, float t) {
	uv += vec2(t * drift, 0.0);
	vec2 g = uv * cells;
	vec2 ip = floor(g), fp = fract(g);
	float h = hash21(ip);
	if (h < dens) return 0.0;
	vec2 c = vec2(hash21(ip + 0.3), hash21(ip + 0.7));
	float d = length(fp - c);
	float star = smoothstep(0.08, 0.0, d);
	float tw = 0.5 + 0.5 * sin(t * twinkle_rate + h * 100.0);
	return star * tw;
}

void fragment() {
	vec2 uv = UV; uv.x *= ASPECT;
	float t = TIME;

	float n = fbm(uv * nebula_scale + vec2(t * speed, 0.0));
	n = pow(n, 2.0);
	vec3 neb = texture(gradient_palette, vec2(clamp(n, 0.0, 1.0), 0.5)).rgb * n * 0.6;
	vec3 base = texture(gradient_palette, vec2(0.02, 0.5)).rgb * 0.15;

	float stars = starLayer(uv, 60.0, star_density, 0.005, t)
	            + 0.6 * starLayer(uv + 11.3, 100.0, min(star_density + 0.01, 0.995), 0.012, t);

	COLOR = vec4(base + neb + vec3(stars), 1.0);
}
