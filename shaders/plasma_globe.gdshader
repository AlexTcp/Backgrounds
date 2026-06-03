shader_type canvas_item;

// Plasma Globe (Tesla) — electric tendrils writhe from a central core; one bends
// to "touch the glass" at the cursor, flaring brighter on contact.

uniform sampler2D gradient_palette : repeat_disable, filter_linear;
uniform vec2 mouse = vec2(0.5);
uniform float tendrils = 6.0;

const float ASPECT = 1.77778;

float hash11(highp float x){ return fract(sin(x*127.1)*43758.5453); }
float n1(float x){ float i=floor(x),f=fract(x); f=f*f*(3.0-2.0*f); return mix(hash11(i),hash11(i+1.0),f); }
float fbm1(float x){ float v=0.0,a=0.5; for(int i=0;i<4;i++){v+=a*n1(x);x*=2.0;a*=0.5;} return v; }

void fragment(){
	vec2 uvp = UV; uvp.x *= ASPECT;
	vec2 ctr = vec2(ASPECT * 0.5, 0.5);
	vec2 d = uvp - ctr;
	float r = length(d);
	float ang = atan(d.y, d.x);

	vec2 md = mouse; md.x *= ASPECT;
	float mang = atan((md - ctr).y, (md - ctr).x);

	float glow = 0.0;
	int N = int(tendrils);
	for(int i = 0; i < 8; i++){
		if(i >= N) break;
		float base = float(i) / tendrils * 6.2831;
		float wob = (fbm1(base * 3.0 + TIME * 1.5 + float(i)) - 0.5) * 1.5;
		float target = base + wob;
		if(i == 0) target = mix(target, mang, 0.7);   // lead tendril seeks the cursor
		float da = abs(atan(sin(ang - target), cos(ang - target)));
		glow += 0.015 / (da + 0.015);
	}
	glow *= exp(-r * 1.5);
	glow += 0.05 / (r + 0.05);                         // core
	glow += smoothstep(0.12, 0.0, length(uvp - md)) * 0.6; // touch flare
	glow = clamp(glow, 0.0, 1.5);

	vec3 base = texture(gradient_palette, vec2(0.05, 0.5)).rgb * 0.12;
	vec3 fil = texture(gradient_palette, vec2(0.92, 0.5)).rgb;
	COLOR = vec4(base + fil * glow, 1.0);
}
