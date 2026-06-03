shader_type canvas_item;

// Click Shockwaves — each click/tap (fed via shocks[]) drops an expanding,
// fading ring that distorts and brightens the field; overlapping waves interfere.

uniform sampler2D gradient_palette : repeat_disable, filter_linear;
uniform vec4 shocks[8];                 // xy = posUV, z = elapsed sec, w = active
uniform float wave_speed = 6.0;
uniform float expand = 0.25;
uniform float decay = 0.6;

const float ASPECT = 1.77778;

float hash21(highp vec2 p){ p=fract(p*vec2(123.34,345.45)); p+=dot(p,p+34.345); return fract(p.x*p.y); }
float vnoise(vec2 p){ vec2 i=floor(p),f=fract(p); vec2 u=f*f*(3.0-2.0*f);
	return mix(mix(hash21(i),hash21(i+vec2(1,0)),u.x),mix(hash21(i+vec2(0,1)),hash21(i+vec2(1,1)),u.x),u.y); }

void fragment(){
	vec2 uvp = UV; uvp.x *= ASPECT;
	vec2 disp = vec2(0.0);
	float bright = 0.0;

	for(int i=0;i<8;i++){
		vec4 s = shocks[i];
		if(s.w < 0.5) continue;
		vec2 sp = s.xy; sp.x *= ASPECT;
		vec2 d = uvp - sp;
		float r = length(d);
		float radius = s.z * expand;
		float ring = sin((r - radius) * wave_speed * 6.2831) * exp(-s.z * decay);
		float band = smoothstep(0.12, 0.0, abs(r - radius));
		disp += normalize(d + 1e-5) * ring * band * 0.02;
		bright += band * max(ring, 0.0) * exp(-s.z * decay);
	}

	float n = vnoise(uvp * 3.0 + disp * 20.0 + vec2(TIME * 0.05));
	float t = clamp(n * 0.7 + bright * 0.6, 0.0, 1.0);
	COLOR = vec4(texture(gradient_palette, vec2(t, 0.5)).rgb, 1.0);
}
