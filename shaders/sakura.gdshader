shader_type canvas_item;

// Cherry Blossom Drift — petals tumble, sway, and fall in 3 parallax layers.
// Shader-based (no petal sprite asset) — deviation from the "particle" note.

uniform sampler2D gradient_palette : repeat_disable, filter_linear;

const float ASPECT = 1.77778;

float hash21(highp vec2 p){ p=fract(p*vec2(123.34,345.45)); p+=dot(p,p+34.345); return fract(p.x*p.y); }

float petalShape(vec2 p, float rot, float sz){
	float c = cos(rot), s = sin(rot);
	p = mat2(vec2(c, -s), vec2(s, c)) * p;
	p /= sz;
	p.x /= 0.55;                         // squash into a petal
	return smoothstep(1.0, 0.55, length(p));
}

vec3 petalLayer(vec2 uv, float cells, float fallspeed, float sz, float seed, vec3 petalCol){
	vec2 p = vec2(uv.x * cells, uv.y * cells + TIME * fallspeed); // scroll content up = petals fall
	vec2 ip = floor(p);
	vec3 acc = vec3(0.0);
	for(int oy = -1; oy <= 1; oy++) for(int ox = -1; ox <= 1; ox++){
		vec2 cell = ip + vec2(float(ox), float(oy));
		float h = hash21(cell + seed);
		if(h < 0.45) continue;
		vec2 jit = vec2(0.5 + 0.35 * sin(TIME * 1.2 + h * 6.28), 0.5);
		float rot = TIME * (0.6 + h) + h * 6.28;
		acc += petalCol * petalShape(p - cell - jit, rot, sz) * (0.6 + 0.4 * h);
	}
	return acc;
}

void fragment(){
	vec2 uv = UV;
	vec3 sky = mix(texture(gradient_palette, vec2(0.7, 0.5)).rgb,
	               texture(gradient_palette, vec2(0.9, 0.5)).rgb, uv.y);
	vec3 petalCol = texture(gradient_palette, vec2(0.85, 0.5)).rgb;
	vec3 col = sky;
	col += petalLayer(uv, 6.0,  1.0, 0.32, 0.0,  petalCol) * 0.9;
	col += petalLayer(uv, 9.0,  1.6, 0.24, 11.0, petalCol) * 0.7;
	col += petalLayer(uv, 13.0, 2.3, 0.16, 23.0, petalCol) * 0.5;
	COLOR = vec4(col, 1.0);
}
