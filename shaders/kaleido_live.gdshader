shader_type canvas_item;

// Living Kaleidoscope — mandala recentered on the cursor; the mirror center and
// rotation are steered by mouse position.

uniform sampler2D gradient_palette : repeat_disable, filter_linear;
uniform vec2 mouse = vec2(0.5);
uniform float sectors = 8.0;
uniform float rot = 0.15;

const float ASPECT = 1.77778;

float hash21(highp vec2 p){ p=fract(p*vec2(123.34,345.45)); p+=dot(p,p+34.345); return fract(p.x*p.y); }
float vnoise(vec2 p){ vec2 i=floor(p),f=fract(p); vec2 u=f*f*(3.0-2.0*f);
	return mix(mix(hash21(i),hash21(i+vec2(1,0)),u.x),mix(hash21(i+vec2(0,1)),hash21(i+vec2(1,1)),u.x),u.y); }
float fbm(vec2 p){ float v=0.0,a=0.5; for(int i=0;i<5;i++){v+=a*vnoise(p);p*=2.0;a*=0.5;} return v; }

void fragment(){
	vec2 uvp = (UV - mouse); uvp.x *= ASPECT;
	float ang = atan(uvp.y, uvp.x) + TIME * rot + (mouse.x - 0.5) * 4.0;
	float rad = length(uvp);
	float sec = 2.0 * PI / sectors;
	float a = abs(mod(ang, sec) - sec * 0.5);
	vec2 p = vec2(cos(a), sin(a)) * rad * 8.0;
	float n = fbm(p + vec2(0.0, TIME * 0.1));
	COLOR = vec4(texture(gradient_palette, vec2(clamp(n, 0.0, 1.0), 0.5)).rgb, 1.0);
}
