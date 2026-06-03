shader_type canvas_item;

// Parallax Diorama Depth — three layers shift by different amounts with the
// cursor (mouse), so the scene reads as a 3D diorama you peer into.

uniform sampler2D gradient_palette : repeat_disable, filter_linear;
uniform vec2 mouse = vec2(0.5);

const float ASPECT = 1.77778;

float hash21(highp vec2 p){ p=fract(p*vec2(123.34,345.45)); p+=dot(p,p+34.345); return fract(p.x*p.y); }
float vnoise(vec2 p){ vec2 i=floor(p),f=fract(p); vec2 u=f*f*(3.0-2.0*f);
	return mix(mix(hash21(i),hash21(i+vec2(1,0)),u.x),mix(hash21(i+vec2(0,1)),hash21(i+vec2(1,1)),u.x),u.y); }
float fbm(vec2 p){ float v=0.0,a=0.5; for(int i=0;i<4;i++){v+=a*vnoise(p);p*=2.0;a*=0.5;} return v; }
float starsLayer(vec2 uv, float cells, float dens){
	vec2 g=uv*cells; vec2 ip=floor(g),fp=fract(g);
	if(hash21(ip) < dens) return 0.0;
	vec2 c = vec2(hash21(ip+0.3), hash21(ip+0.7));
	return smoothstep(0.08, 0.0, length(fp - c));
}

void fragment(){
	vec2 par = mouse - 0.5;

	vec2 uvf = UV + par * 0.02;
	float neb = fbm(uvf * vec2(ASPECT, 1.0) * 2.0 + vec2(TIME * 0.02));
	vec3 col = texture(gradient_palette, vec2(clamp(neb * 0.6, 0.0, 1.0), 0.5)).rgb * 0.5;

	vec2 uvm = UV + par * 0.06;
	float blobs = fbm(uvm * vec2(ASPECT, 1.0) * 4.0 + vec2(7.0));
	col += texture(gradient_palette, vec2(clamp(blobs, 0.0, 1.0), 0.5)).rgb * smoothstep(0.6, 0.9, blobs) * 0.6;

	vec2 uvn = (UV + par * 0.12) * vec2(ASPECT, 1.0);
	col += vec3(starsLayer(uvn, 40.0, 0.9));
	COLOR = vec4(col, 1.0);
}
