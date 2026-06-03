shader_type canvas_item;

// Rain on Glass — DISPLAY pass. Shows the crisp scene where the fog buffer is
// clear and a fogged/desaturated version where it's high, plus sliding drops.

uniform sampler2D buffer : filter_linear;
uniform sampler2D gradient_palette : repeat_disable, filter_linear;

const float ASPECT = 1.77778;

float hash21(highp vec2 p){ p=fract(p*vec2(123.34,345.45)); p+=dot(p,p+34.345); return fract(p.x*p.y); }
float vnoise(vec2 p){ vec2 i=floor(p),f=fract(p); vec2 u=f*f*(3.0-2.0*f);
	return mix(mix(hash21(i),hash21(i+vec2(1,0)),u.x),mix(hash21(i+vec2(0,1)),hash21(i+vec2(1,1)),u.x),u.y); }

void fragment(){
	float fog = texture(buffer, UV).r;

	vec2 uvp = UV; uvp.x *= ASPECT;
	float n = vnoise(uvp * 4.0 + vec2(TIME * 0.1));
	vec3 scene = texture(gradient_palette, vec2(clamp(n, 0.0, 1.0), 0.5)).rgb;
	vec3 fogged = mix(scene, vec3(0.8, 0.82, 0.85), 0.7);
	vec3 col = mix(scene, fogged, fog);

	vec2 rp = vec2(UV.x * ASPECT * 8.0, UV.y * 8.0 + TIME * 0.6);
	float drop = step(0.5, hash21(floor(rp)));
	float dd = length(fract(rp) - 0.5);
	col += vec3(drop * smoothstep(0.3, 0.0, dd)) * 0.15 * fog;

	COLOR = vec4(col, 1.0);
}
