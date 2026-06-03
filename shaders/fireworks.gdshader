shader_type canvas_item;

// Fireworks — shells burst into radial sparks that arc under gravity, fade, and
// twinkle out against a night sky, on per-burst looping timers.

uniform sampler2D gradient_palette : repeat_disable, filter_linear;

const float ASPECT = 1.77778;

float hash21(highp vec2 p){ p=fract(p*vec2(123.34,345.45)); p+=dot(p,p+34.345); return fract(p.x*p.y); }

void fragment(){
	vec2 uvp = UV; uvp.x *= ASPECT;
	vec3 col = texture(gradient_palette, vec2(0.0, 0.5)).rgb * 0.06;

	for(int b = 0; b < 5; b++){
		float seed = float(b) * 7.0;
		float cyc = floor(TIME * 0.4 + float(b) * 0.2);
		float age = fract(TIME * 0.4 + float(b) * 0.2);
		vec2 center = vec2(hash21(vec2(seed, cyc)) * ASPECT, 0.25 + 0.4 * hash21(vec2(seed + 1.0, cyc)));
		vec3 sparkCol = texture(gradient_palette, vec2(0.4 + hash21(vec2(seed + 2.0, cyc)) * 0.55, 0.5)).rgb;

		float spark = 0.0;
		for(int s = 0; s < 24; s++){
			float ang = float(s) / 24.0 * 6.2831 + hash21(vec2(float(s), seed)) * 0.3;
			vec2 pos = center + vec2(cos(ang), sin(ang)) * age * 0.4 + vec2(0.0, age * age * 0.3);
			spark += smoothstep(0.01, 0.0, length(uvp - pos));
		}
		float fade = (1.0 - age) * step(0.05, age);
		col += sparkCol * spark * fade * (0.6 + 0.4 * sin(TIME * 20.0 + float(b)));
	}
	COLOR = vec4(col, 1.0);
}
