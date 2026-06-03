shader_type canvas_item;

// Soap Bubbles — translucent bubbles with iridescent thin-film rims float up and
// jostle, each with a specular highlight. Ringed spheres, not solid orbs.

uniform sampler2D gradient_palette : repeat_disable, filter_linear;

const float ASPECT = 1.77778;

float hash21(highp vec2 p){ p=fract(p*vec2(123.34,345.45)); p+=dot(p,p+34.345); return fract(p.x*p.y); }

void fragment(){
	vec2 uvp = UV; uvp.x *= ASPECT;
	vec3 col = mix(texture(gradient_palette, vec2(0.1, 0.5)).rgb * 0.3,
	               texture(gradient_palette, vec2(0.3, 0.5)).rgb * 0.4, UV.y);

	float cells = 6.0;
	vec2 p = vec2(uvp.x * cells, uvp.y * cells + TIME * 0.6);
	vec2 ip = floor(p);
	for(int oy = -1; oy <= 1; oy++) for(int ox = -1; ox <= 1; ox++){
		vec2 cell = ip + vec2(float(ox), float(oy));
		float h = hash21(cell);
		if(h < 0.45) continue;
		vec2 jit = vec2(0.3 + 0.4 * h + 0.1 * sin(TIME + h * 6.28), 0.5);
		vec2 local = p - cell - jit;
		float rad = 0.22 + 0.12 * h;
		float d = length(local);
		float rim = smoothstep(rad, rad * 0.85, d) * smoothstep(rad * 0.7, rad, d);

		float ang = atan(local.y, local.x);
		vec3 iri = 0.5 + 0.5 * cos(6.2831 * (ang / 6.2831 + d) + vec3(0.0, 2.0, 4.0));
		iri = mix(iri, texture(gradient_palette, vec2(0.85, 0.5)).rgb, 0.4);
		col += iri * rim;
		col += vec3(1.0) * smoothstep(0.04, 0.0, length(local - vec2(-rad * 0.4, -rad * 0.4))) * 0.6;
	}
	COLOR = vec4(col, 1.0);
}
