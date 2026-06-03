shader_type canvas_item;

// Cursor Black Hole — the cursor gravitationally lenses (bends) the palette field
// around itself, ringed by a swirling, Doppler-brightened accretion disk.

uniform sampler2D gradient_palette : repeat_disable, filter_linear;
uniform vec2 mouse = vec2(0.5);
uniform float schwarz = 0.02;
uniform float horizon = 0.05;
uniform float disk_radius = 0.14;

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

	vec2 bent = uvp - normalize(d + 1e-5) * (schwarz / max(r, 1e-3));
	float field = fbm(bent * 3.0 + vec2(TIME * 0.05));
	vec3 col = texture(gradient_palette, vec2(clamp(field, 0.0, 1.0), 0.5)).rgb * 0.6;

	float ang = atan(d.y, d.x);
	float swirl = 0.5 + 0.5 * sin(ang * 3.0 - TIME * 2.0 - r * 30.0);
	float ring = smoothstep(0.05, 0.0, abs(r - disk_radius)) * swirl;
	float doppler = 0.6 + 0.4 * cos(ang);
	vec3 hot = texture(gradient_palette, vec2(0.97, 0.5)).rgb;
	col += hot * ring * doppler * 1.4;

	col = mix(col, vec3(0.0), smoothstep(horizon * 1.2, horizon, r));
	COLOR = vec4(col, 1.0);
}
