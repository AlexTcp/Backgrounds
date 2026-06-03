shader_type canvas_item;

// Oil Slick Iridescence — a swirling thin-film interference sheen whose hues
// cycle with film "thickness", tinted toward the active palette to stay on-theme.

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
	vec2 q = vec2(fbm(uv * 3.0 + t), fbm(uv * 3.0 + vec2(5.2, 1.3) - t));
	float thick = fbm(uv * 3.0 + q * 2.0);

	vec3 iri = 0.5 + 0.5 * cos(6.2831 * (thick + vec3(0.0, 0.33, 0.67)) + t * 3.0);
	vec3 tint = texture(gradient_palette, vec2(clamp(thick, 0.0, 1.0), 0.5)).rgb;
	vec3 col = mix(tint, iri, 0.6) * (0.4 + 0.6 * thick);
	COLOR = vec4(col, 1.0);
}
