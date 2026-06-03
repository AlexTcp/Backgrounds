shader_type canvas_item;

// Watercolor Wash — a few slow color sources blended by soft distance weighting
// with domain-warped feathered edges, over a faint paper texture.

uniform sampler2D gradient_palette : repeat_disable, filter_linear;
uniform float speed = 0.05;

const float ASPECT = 1.77778;

float hash21(highp vec2 p){ p=fract(p*vec2(123.34,345.45)); p+=dot(p,p+34.345); return fract(p.x*p.y); }
float vnoise(vec2 p){ vec2 i=floor(p),f=fract(p); vec2 u=f*f*(3.0-2.0*f);
	return mix(mix(hash21(i),hash21(i+vec2(1,0)),u.x),mix(hash21(i+vec2(0,1)),hash21(i+vec2(1,1)),u.x),u.y); }
float fbm(vec2 p){ float v=0.0,a=0.5; for(int i=0;i<5;i++){v+=a*vnoise(p);p*=2.0;a*=0.5;} return v; }

void fragment(){
	vec2 uv = UV; uv.x *= ASPECT;
	float t = TIME * speed;
	vec2 w = vec2(fbm(uv * 3.0 + t), fbm(uv * 3.0 + vec2(4.0) - t)) * 0.3;

	vec3 col = vec3(0.0);
	float wsum = 0.0;
	for(int i = 0; i < 4; i++){
		float fi = float(i);
		vec2 c = vec2(0.3 + 0.5 * hash21(vec2(fi, 1.0)), 0.3 + 0.5 * hash21(vec2(fi, 2.0)));
		c.x *= ASPECT;
		c += 0.1 * vec2(sin(t + fi), cos(t * 1.1 + fi));
		float d = length(uv + w - c);
		float wt = 1.0 / (0.05 + d * d);
		col += texture(gradient_palette, vec2(0.3 + hash21(vec2(fi, 3.0)) * 0.6, 0.5)).rgb * wt;
		wsum += wt;
	}
	col /= wsum;
	col *= 0.95 + 0.05 * vnoise(uv * 120.0);     // paper tooth
	COLOR = vec4(col, 1.0);
}
