shader_type canvas_item;

// Cursor Whirlpool — a vortex centered on the cursor winds the palette field into
// a spiral that tightens toward the center and relaxes with distance.

uniform sampler2D gradient_palette : repeat_disable, filter_linear;
uniform vec2 mouse = vec2(0.5);
uniform float swirl = 0.35;
uniform float spin = 1.0;
uniform float soften = 0.05;

const float ASPECT = 1.77778;

float hash21(highp vec2 p){ p=fract(p*vec2(123.34,345.45)); p+=dot(p,p+34.345); return fract(p.x*p.y); }
float vnoise(vec2 p){ vec2 i=floor(p),f=fract(p); vec2 u=f*f*(3.0-2.0*f);
	return mix(mix(hash21(i),hash21(i+vec2(1,0)),u.x),mix(hash21(i+vec2(0,1)),hash21(i+vec2(1,1)),u.x),u.y); }
float fbm(vec2 p){ float v=0.0,a=0.5; for(int i=0;i<4;i++){v+=a*vnoise(p);p*=2.0;a*=0.5;} return v; }

void fragment(){
	vec2 uvp = UV; uvp.x *= ASPECT;
	vec2 m = mouse; m.x *= ASPECT;
	vec2 d = uvp - m;
	float r = length(d);
	float ang = atan(d.y, d.x) + swirl / (r + soften) - TIME * spin;
	vec2 sp = m + r * vec2(cos(ang), sin(ang));
	float n = fbm(sp * 3.0 + vec2(TIME * 0.05));
	COLOR = vec4(texture(gradient_palette, vec2(clamp(n, 0.0, 1.0), 0.5)).rgb, 1.0);
}
