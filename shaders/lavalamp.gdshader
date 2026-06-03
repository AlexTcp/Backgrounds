shader_type canvas_item;

// Lava Lamp — buoyant wax metaballs rise/sink on slow sine loops, merging and
// pinching off. Warm wax over dark fluid with a bulb glow top + bottom.

uniform sampler2D gradient_palette : repeat_disable, filter_linear;

const float ASPECT = 1.77778;

float meta(vec2 p, vec2 c, float r){ float d = dot(p - c, p - c); return r * r / (d + 0.0001); }

void fragment(){
	vec2 uvp = UV; uvp.x *= ASPECT;
	float f = 0.0;
	for(int i = 0; i < 5; i++){
		float fi = float(i);
		float ph = fi * 1.3;
		float x = ASPECT * (0.3 + 0.4 * sin(TIME * 0.2 + ph)) + 0.1 * sin(TIME * 0.5 + fi);
		float y = 0.5 + 0.45 * sin(TIME * (0.15 + 0.03 * fi) + ph);
		float rad = 0.10 + 0.04 * sin(TIME * 0.3 + fi * 2.0);
		f += meta(uvp, vec2(x, y), rad);
	}

	float surf = smoothstep(0.8, 1.2, f);
	float rim = smoothstep(1.2, 0.8, f) * smoothstep(0.6, 1.0, f);

	vec3 fluid = texture(gradient_palette, vec2(0.08, 0.5)).rgb * 0.3;
	vec3 wax = texture(gradient_palette, vec2(0.9, 0.5)).rgb;
	vec3 col = mix(fluid, wax, surf) + wax * rim * 0.3;
	col += texture(gradient_palette, vec2(0.97, 0.5)).rgb * (exp(-UV.y * 6.0) + exp(-(1.0 - UV.y) * 6.0)) * 0.15;
	COLOR = vec4(col, 1.0);
}
