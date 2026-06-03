shader_type canvas_item;

// Frost Crystals — branching dendritic frost creeps inward from the screen edges
// (looping growth), with fine secondary branches and a cold sparkle.

uniform sampler2D gradient_palette : repeat_disable, filter_linear;

const float ASPECT = 1.77778;

float hash21(highp vec2 p){ p=fract(p*vec2(123.34,345.45)); p+=dot(p,p+34.345); return fract(p.x*p.y); }
float vnoise(vec2 p){ vec2 i=floor(p),f=fract(p); vec2 u=f*f*(3.0-2.0*f);
	return mix(mix(hash21(i),hash21(i+vec2(1,0)),u.x),mix(hash21(i+vec2(0,1)),hash21(i+vec2(1,1)),u.x),u.y); }
float fbm(vec2 p){ float v=0.0,a=0.5; for(int i=0;i<5;i++){v+=a*vnoise(p);p*=2.0;a*=0.5;} return v; }
float ridged(vec2 p){ return 1.0 - abs(2.0 * fbm(p) - 1.0); }

void fragment(){
	vec2 uv = UV; uv.x *= ASPECT;
	float edge = min(min(UV.x, 1.0 - UV.x), min(UV.y, 1.0 - UV.y));
	float reach = mix(0.0, 0.6, fract(TIME * 0.05));

	float branches = ridged(uv * 6.0) * ridged(uv * 14.0 + 3.0);
	float frost = smoothstep(0.5, 0.9, branches) * smoothstep(reach, reach * 0.5, edge);
	float sparkle = step(0.98, hash21(floor(uv * 200.0))) * frost;

	vec3 glass = texture(gradient_palette, vec2(0.05, 0.5)).rgb * 0.2;
	vec3 ice = texture(gradient_palette, vec2(0.9, 0.5)).rgb;
	COLOR = vec4(mix(glass, ice, frost) + vec3(sparkle), 1.0);
}
