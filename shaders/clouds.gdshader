shader_type canvas_item;

// Volumetric Clouds — drifting puffy cumulus with soft self-shadowing over a sky
// gradient. Distinct from the thin horizontal mist of Fog Banks.

uniform sampler2D gradient_palette : repeat_disable, filter_linear;
uniform float coverage = 0.5;
uniform float speed = 0.02;

const float ASPECT = 1.77778;

float hash21(highp vec2 p){ p=fract(p*vec2(123.34,345.45)); p+=dot(p,p+34.345); return fract(p.x*p.y); }
float vnoise(vec2 p){ vec2 i=floor(p),f=fract(p); vec2 u=f*f*(3.0-2.0*f);
	return mix(mix(hash21(i),hash21(i+vec2(1,0)),u.x),mix(hash21(i+vec2(0,1)),hash21(i+vec2(1,1)),u.x),u.y); }
float fbm(vec2 p){ float v=0.0,a=0.5; for(int i=0;i<6;i++){v+=a*vnoise(p);p*=2.0;a*=0.5;} return v; }

void fragment(){
	vec2 uv = UV; uv.x *= ASPECT;
	vec2 flow = vec2(TIME * speed, 0.0);

	float d = fbm(uv * 2.5 + flow);
	float cloud = smoothstep(coverage, coverage + 0.25, d);
	float above = fbm((uv - vec2(0.0, 0.04)) * 2.5 + flow);
	float shade = clamp(1.0 - (above - d) * 3.0, 0.4, 1.0);

	vec3 sky = mix(texture(gradient_palette, vec2(0.2, 0.5)).rgb,
	               texture(gradient_palette, vec2(0.55, 0.5)).rgb, UV.y);
	vec3 cloudCol = texture(gradient_palette, vec2(0.92, 0.5)).rgb * shade;
	COLOR = vec4(mix(sky, cloudCol, cloud), 1.0);
}
