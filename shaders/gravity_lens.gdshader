shader_type canvas_item;

// Cursor Gravity Lens — the palette field bends toward the mouse like a
// gravitational lens, shedding concentric ripples as it moves.

uniform sampler2D gradient_palette : repeat_disable, filter_linear;
uniform vec2 mouse = vec2(0.5);
uniform float strength = 0.06;
uniform float softening = 0.02;

const float ASPECT = 1.77778;

float hash21(highp vec2 p){ p=fract(p*vec2(123.34,345.45)); p+=dot(p,p+34.345); return fract(p.x*p.y); }
float vnoise(vec2 p){ vec2 i=floor(p),f=fract(p); vec2 u=f*f*(3.0-2.0*f);
	return mix(mix(hash21(i),hash21(i+vec2(1,0)),u.x),mix(hash21(i+vec2(0,1)),hash21(i+vec2(1,1)),u.x),u.y); }
float fbm(vec2 p){ float v=0.0,a=0.5; for(int i=0;i<4;i++){v+=a*vnoise(p);p*=2.0;a*=0.5;} return v; }

void fragment(){
	vec2 uvp = UV; uvp.x *= ASPECT;
	vec2 m = mouse; m.x *= ASPECT;
	vec2 d = uvp - m;
	float r2 = dot(d, d);
	float pull = strength / (r2 + softening);
	vec2 warped = uvp - normalize(d + 1e-5) * pull;

	float n = fbm(warped * 3.0 + vec2(TIME * 0.05, TIME * 0.03));
	float ripple = (0.5 + 0.5 * sin(sqrt(r2) * 40.0 - TIME * 3.0)) * exp(-r2 * 6.0);
	float t = clamp(n * 0.8 + ripple * 0.4, 0.0, 1.0);
	COLOR = vec4(texture(gradient_palette, vec2(t, 0.5)).rgb, 1.0);
}
