shader_type canvas_item;

// Topographic Contours — nested elevation contour lines of a slowly evolving
// noise field, with palette-tinted altitude bands between crisp iso-lines.

uniform sampler2D gradient_palette : repeat_disable, filter_linear;
uniform float levels = 12.0;

const float ASPECT = 1.77778;

float hash21(highp vec2 p){ p=fract(p*vec2(123.34,345.45)); p+=dot(p,p+34.345); return fract(p.x*p.y); }
float vnoise(vec2 p){ vec2 i=floor(p),f=fract(p); vec2 u=f*f*(3.0-2.0*f);
	return mix(mix(hash21(i),hash21(i+vec2(1,0)),u.x),mix(hash21(i+vec2(0,1)),hash21(i+vec2(1,1)),u.x),u.y); }
float fbm(vec2 p){ float v=0.0,a=0.5; for(int i=0;i<5;i++){v+=a*vnoise(p);p*=2.0;a*=0.5;} return v; }

void fragment(){
	vec2 uv = UV; uv.x *= ASPECT;
	float elev = fbm(uv * 2.5 + vec2(0.0, TIME * 0.05));

	float line = abs(fract(elev * levels) - 0.5);
	float w = fwidth(elev * levels);
	float contour = smoothstep(w, 0.0, line);

	vec3 fill = texture(gradient_palette, vec2(clamp(elev, 0.0, 1.0), 0.5)).rgb;
	vec3 dark = texture(gradient_palette, vec2(0.0, 0.5)).rgb * 0.2;
	COLOR = vec4(mix(fill, dark, contour), 1.0);
}
