shader_type canvas_item;

// Neon Sign Flicker — bent neon tubes (distance-field strokes) buzz and flicker
// with a bright core + soft halo against a dark wall.

uniform sampler2D gradient_palette : repeat_disable, filter_linear;

const float ASPECT = 1.77778;

float hash11(highp float x){ return fract(sin(x*127.1)*43758.5453); }
float segDist(vec2 p, vec2 a, vec2 b){
	vec2 pa = p - a, ba = b - a;
	float h = clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0);
	return length(pa - ba * h);
}

void fragment(){
	vec2 uvp = UV; uvp.x *= ASPECT;
	vec3 col = texture(gradient_palette, vec2(0.02, 0.5)).rgb * 0.1;
	float c = ASPECT * 0.5;

	// Rounded-rect tube (4 strokes).
	float d = 1e3;
	d = min(d, segDist(uvp, vec2(c - 0.25, 0.35), vec2(c + 0.25, 0.35)));
	d = min(d, segDist(uvp, vec2(c + 0.25, 0.35), vec2(c + 0.25, 0.65)));
	d = min(d, segDist(uvp, vec2(c + 0.25, 0.65), vec2(c - 0.25, 0.65)));
	d = min(d, segDist(uvp, vec2(c - 0.25, 0.65), vec2(c - 0.25, 0.35)));

	// Zigzag accent stroke.
	float d2 = 1e3;
	d2 = min(d2, segDist(uvp, vec2(c - 0.15, 0.50), vec2(c - 0.05, 0.45)));
	d2 = min(d2, segDist(uvp, vec2(c - 0.05, 0.45), vec2(c + 0.05, 0.55)));
	d2 = min(d2, segDist(uvp, vec2(c + 0.05, 0.55), vec2(c + 0.15, 0.50)));

	float flick1 = step(0.1, hash11(floor(TIME * 12.0))) * 0.7 + 0.3;
	float buzz = 0.95 + 0.05 * sin(TIME * 120.0);
	float flick2 = step(0.2, hash11(floor(TIME * 9.0) + 5.0)) * 0.7 + 0.3;

	vec3 neon = texture(gradient_palette, vec2(0.92, 0.5)).rgb;
	vec3 neon2 = texture(gradient_palette, vec2(0.5, 0.5)).rgb;
	float glow1 = (0.006 / (d + 0.006) + 0.5 * exp(-d * 30.0)) * flick1 * buzz;
	float glow2 = (0.005 / (d2 + 0.005) + 0.4 * exp(-d2 * 30.0)) * flick2;
	COLOR = vec4(col + neon * glow1 + neon2 * glow2, 1.0);
}
