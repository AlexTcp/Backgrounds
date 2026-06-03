shader_type canvas_item;

// Crack the Glass — each click (shocks[]) fractures the screen: radial cracks
// radiate and grow from the impact, accumulate, flash, then slowly heal.

uniform sampler2D gradient_palette : repeat_disable, filter_linear;
uniform vec4 shocks[8];
uniform float shards = 9.0;

const float ASPECT = 1.77778;

float hash21(highp vec2 p){ p=fract(p*vec2(123.34,345.45)); p+=dot(p,p+34.345); return fract(p.x*p.y); }
float vnoise(vec2 p){ vec2 i=floor(p),f=fract(p); vec2 u=f*f*(3.0-2.0*f);
	return mix(mix(hash21(i),hash21(i+vec2(1,0)),u.x),mix(hash21(i+vec2(0,1)),hash21(i+vec2(1,1)),u.x),u.y); }
float fbm(vec2 p){ float v=0.0,a=0.5; for(int i=0;i<4;i++){v+=a*vnoise(p);p*=2.0;a*=0.5;} return v; }

void fragment(){
	vec2 uvp = UV; uvp.x *= ASPECT;
	float crack = 0.0;
	float flash = 0.0;

	for(int i = 0; i < 8; i++){
		vec4 s = shocks[i];
		if(s.w < 0.5) continue;
		vec2 sp = s.xy; sp.x *= ASPECT;
		vec2 d = uvp - sp;
		float r = length(d);
		float ang = atan(d.y, d.x);
		float heal = clamp(1.0 - s.z / 6.0, 0.0, 1.0);
		float grow = clamp(s.z * 0.8, 0.0, 1.2);
		float radial = abs(fract(ang / 6.2831 * shards) - 0.5);
		float rl = smoothstep(0.03, 0.0, radial) * smoothstep(grow, grow * 0.6, r);
		crack = max(crack, rl * heal);
		flash += smoothstep(0.06, 0.0, r) * exp(-s.z * 6.0);
	}

	float bg = fbm(uvp * 3.0 + vec2(TIME * 0.05));
	vec3 col = texture(gradient_palette, vec2(clamp(bg, 0.0, 1.0), 0.5)).rgb;
	vec3 dark = texture(gradient_palette, vec2(0.0, 0.5)).rgb * 0.1;
	col = mix(col, dark, clamp(crack, 0.0, 1.0));
	col += vec3(flash);
	COLOR = vec4(col, 1.0);
}
