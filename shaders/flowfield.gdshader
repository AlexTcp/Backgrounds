shader_type canvas_item;

// Flow Field Streamlines — fine streamlines trace a curl-noise vector field,
// drifting and curling like wind on a weather map (non-reactive).

uniform sampler2D gradient_palette : repeat_disable, filter_linear;
uniform float density = 40.0;

const float ASPECT = 1.77778;

float hash21(highp vec2 p){ p=fract(p*vec2(123.34,345.45)); p+=dot(p,p+34.345); return fract(p.x*p.y); }
float vnoise(vec2 p){ vec2 i=floor(p),f=fract(p); vec2 u=f*f*(3.0-2.0*f);
	return mix(mix(hash21(i),hash21(i+vec2(1,0)),u.x),mix(hash21(i+vec2(0,1)),hash21(i+vec2(1,1)),u.x),u.y); }
float fbm(vec2 p){ float v=0.0,a=0.5; for(int i=0;i<4;i++){v+=a*vnoise(p);p*=2.0;a*=0.5;} return v; }

void fragment(){
	vec2 uv = UV; uv.x *= ASPECT;
	float e = 0.01;
	float n = fbm(uv * 2.0 + vec2(TIME * 0.03, 0.0));
	float nx = fbm((uv + vec2(e, 0.0)) * 2.0 + vec2(TIME * 0.03, 0.0)) - n;
	float ny = fbm((uv + vec2(0.0, e)) * 2.0 + vec2(TIME * 0.03, 0.0)) - n;
	vec2 flow = normalize(vec2(-ny, nx) + 1e-5);   // perpendicular to gradient = curl

	float s = 0.0;
	vec2 pos = uv;
	for(int i = 0; i < 8; i++){ s += vnoise(pos * 60.0); pos += flow * 0.01; } // LIC-ish smear
	s /= 8.0;

	float line = smoothstep(0.4, 0.6, s + 0.2 * sin(dot(uv, flow) * density - TIME));
	vec3 base = texture(gradient_palette, vec2(0.1, 0.5)).rgb * 0.3;
	vec3 streak = texture(gradient_palette, vec2(0.9, 0.5)).rgb;
	COLOR = vec4(mix(base, streak, line), 1.0);
}
