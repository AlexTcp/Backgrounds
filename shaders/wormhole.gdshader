shader_type canvas_item;

// Wormhole Tunnel — a first-person plunge through an endless twisting tunnel.
// The 1/radius mapping gives infinite perspective toward the vanishing point.

uniform sampler2D gradient_palette : repeat_disable, filter_linear;
uniform float speed = 0.4;
uniform float twist = 0.5;

const float ASPECT = 1.77778;

float hash21(highp vec2 p){ p=fract(p*vec2(123.34,345.45)); p+=dot(p,p+34.345); return fract(p.x*p.y); }
float vnoise(vec2 p){ vec2 i=floor(p),f=fract(p); vec2 u=f*f*(3.0-2.0*f);
	return mix(mix(hash21(i),hash21(i+vec2(1,0)),u.x),mix(hash21(i+vec2(0,1)),hash21(i+vec2(1,1)),u.x),u.y); }

void fragment(){
	vec2 uv = (UV - 0.5); uv.x *= ASPECT;
	float r = length(uv) + 1e-4;
	float a = atan(uv.y, uv.x);

	float u = a / (2.0 * PI) + twist * r;
	float v = 1.0 / r + TIME * speed;
	float tex = vnoise(vec2(u * 8.0, v * 2.0)) * vnoise(vec2(u * 16.0 + 3.0, v * 4.0));

	float depth = smoothstep(0.0, 0.5, r);
	float glow = exp(-r * 4.0);
	vec3 wall = texture(gradient_palette, vec2(clamp(tex, 0.0, 1.0), 0.5)).rgb;
	COLOR = vec4(wall * depth + texture(gradient_palette, vec2(0.95, 0.5)).rgb * glow, 1.0);
}
