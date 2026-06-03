shader_type canvas_item;

// Sand Dunes — perspective-mapped rippling dunes recede to a horizon while low
// raking light grazes the wind ridges, shadows shifting; warm sky + sun.

uniform sampler2D gradient_palette : repeat_disable, filter_linear;
uniform float horizon = 0.45;

const float ASPECT = 1.77778;

float hash21(highp vec2 p){ p=fract(p*vec2(123.34,345.45)); p+=dot(p,p+34.345); return fract(p.x*p.y); }
float vnoise(vec2 p){ vec2 i=floor(p),f=fract(p); vec2 u=f*f*(3.0-2.0*f);
	return mix(mix(hash21(i),hash21(i+vec2(1,0)),u.x),mix(hash21(i+vec2(0,1)),hash21(i+vec2(1,1)),u.x),u.y); }
float fbm(vec2 p){ float v=0.0,a=0.5; for(int i=0;i<5;i++){v+=a*vnoise(p);p*=2.0;a*=0.5;} return v; }
float duneH(vec2 p){ return fbm(p * vec2(1.0, 2.0)) + 0.15 * sin(p.x * 8.0 + fbm(p)); }

void fragment(){
	vec2 uv = UV;
	if(uv.y < horizon){
		float st = uv.y / horizon;
		vec3 sky = mix(texture(gradient_palette, vec2(0.6, 0.5)).rgb,
		               texture(gradient_palette, vec2(0.85, 0.5)).rgb, st);
		float sun = smoothstep(0.12, 0.0, length(vec2((uv.x - 0.5) * ASPECT, uv.y - horizon)));
		COLOR = vec4(mix(sky, texture(gradient_palette, vec2(0.97, 0.5)).rgb, sun), 1.0);
	} else {
		float persp = (uv.y - horizon) / (1.0 - horizon);
		float z = 0.3 / (persp + 0.05);
		vec2 gp = vec2((uv.x - 0.5) * z * 2.0 + 5.0, z);
		float h = duneH(gp);
		float hx = duneH(gp + vec2(0.02, 0.0));
		float light = clamp(0.5 + (h - hx) * 8.0 * (0.6 + 0.4 * sin(TIME * 0.2)), 0.1, 1.0);
		vec3 sand = texture(gradient_palette, vec2(0.55 + light * 0.4, 0.5)).rgb * light;
		COLOR = vec4(sand, 1.0);
	}
}
