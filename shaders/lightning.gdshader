shader_type canvas_item;

// Lightning to Cursor — jagged electric bolts arc from fixed sources toward the
// cursor, perturbed by noise, flickering, with occasional forks.

uniform sampler2D gradient_palette : repeat_disable, filter_linear;
uniform vec2 mouse = vec2(0.5);
uniform float jitter = 0.06;

const float ASPECT = 1.77778;

float hash11(highp float x){ return fract(sin(x*127.1)*43758.5453); }
float n1(float x){ float i=floor(x),f=fract(x); f=f*f*(3.0-2.0*f); return mix(hash11(i),hash11(i+1.0),f); }
float fbm1(float x){ float v=0.0,a=0.5; for(int i=0;i<5;i++){v+=a*n1(x);x*=2.0;a*=0.5;} return v; }

// distance from p to a noisy bolt from a->b
float bolt(vec2 p, vec2 a, vec2 b, float seed){
	vec2 ab = b - a; float L = length(ab) + 1e-5; vec2 dir = ab / L;
	vec2 perp = vec2(-dir.y, dir.x);
	float proj = clamp(dot(p - a, dir), 0.0, L);
	float along = proj / L;
	float taper = sin(along * 3.14159);
	float off = (fbm1(along * 8.0 + seed + TIME * 8.0) - 0.5) * 2.0 * jitter * taper * L;
	vec2 onpath = a + dir * proj + perp * off;
	return length(p - onpath);
}

void fragment(){
	vec2 uvp = UV; uvp.x *= ASPECT;
	vec2 m = mouse; m.x *= ASPECT;

	vec2 sources[3];
	sources[0] = vec2(0.0, 0.0);
	sources[1] = vec2(ASPECT, 0.2);
	sources[2] = vec2(ASPECT * 0.5, 1.0);

	float glow = 0.0;
	for(int i = 0; i < 3; i++){
		float fl = step(0.3, fract(TIME * 1.7 + float(i) * 0.37)); // flicker on/off
		glow += fl * (0.004 / (bolt(uvp, sources[i], m, float(i) * 13.0) + 0.004));
		vec2 mid = mix(sources[i], m, 0.6);
		glow += fl * 0.5 * (0.003 / (bolt(uvp, mid, m + vec2(0.1, -0.08), float(i) * 7.0 + 5.0) + 0.003));
	}
	glow = clamp(glow, 0.0, 1.5);

	vec3 base = texture(gradient_palette, vec2(0.05, 0.5)).rgb * 0.15;
	vec3 core = mix(texture(gradient_palette, vec2(0.9, 0.5)).rgb, vec3(1.0), 0.5);
	COLOR = vec4(base + core * glow, 1.0);
}
