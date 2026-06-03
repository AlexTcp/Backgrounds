shader_type canvas_item;

// Rising Embers — glowing embers drift upward from a warm base, flickering and
// cooling/dimming as they rise into the dark.

uniform sampler2D gradient_palette : repeat_disable, filter_linear;

const float ASPECT = 1.77778;

float hash21(highp vec2 p){ p=fract(p*vec2(123.34,345.45)); p+=dot(p,p+34.345); return fract(p.x*p.y); }

void fragment(){
	vec2 uvp = UV; uvp.x *= ASPECT;
	float cells = 10.0;
	vec2 p = vec2(uvp.x * cells, uvp.y * cells + TIME * 2.0); // scroll up = embers rise
	vec2 ip = floor(p);

	vec3 col = vec3(0.0);
	vec3 hot = texture(gradient_palette, vec2(0.95, 0.5)).rgb;
	for(int oy = -1; oy <= 1; oy++) for(int ox = -1; ox <= 1; ox++){
		vec2 cell = ip + vec2(float(ox), float(oy));
		float h = hash21(cell);
		if(h < 0.5) continue;
		vec2 jit = vec2(0.5 + 0.3 * sin(TIME * 2.0 + h * 6.28), 0.5);
		float flick = 0.6 + 0.4 * sin(TIME * 10.0 + h * 30.0);
		col += hot * smoothstep(0.25, 0.0, length(p - cell - jit)) * flick;
	}
	col *= UV.y * 0.8 + 0.2;                        // cool/dim upward

	vec3 base = texture(gradient_palette, vec2(0.85, 0.5)).rgb * exp(-(1.0 - UV.y) * 4.0) * 0.4;
	vec3 dark = texture(gradient_palette, vec2(0.02, 0.5)).rgb * 0.1;
	COLOR = vec4(dark + base + col, 1.0);
}
