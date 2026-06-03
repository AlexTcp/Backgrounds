shader_type canvas_item;

// Fireflies Meadow — soft glowing fireflies wander slowly and blink on/off over
// a dark dusk gradient. Calmer + more organic than the rising Bokeh orbs.

uniform sampler2D gradient_palette : repeat_disable, filter_linear;

const float ASPECT = 1.77778;

float hash21(highp vec2 p){ p=fract(p*vec2(123.34,345.45)); p+=dot(p,p+34.345); return fract(p.x*p.y); }

void fragment(){
	vec2 uvp = UV; uvp.x *= ASPECT;
	vec3 col = mix(texture(gradient_palette, vec2(0.02, 0.5)).rgb * 0.3,
	               texture(gradient_palette, vec2(0.15, 0.5)).rgb * 0.18, UV.y);
	vec3 glow = texture(gradient_palette, vec2(0.95, 0.5)).rgb;

	float cells = 8.0;
	vec2 ip = floor(uvp * cells);
	for(int oy = -1; oy <= 1; oy++) for(int ox = -1; ox <= 1; ox++){
		vec2 cell = ip + vec2(float(ox), float(oy));
		float h = hash21(cell);
		if(h < 0.35) continue;
		vec2 base = (cell + 0.5) / cells;
		vec2 wander = vec2(sin(TIME * 0.5 + h * 6.28), cos(TIME * 0.4 + h * 4.0)) * 0.05;
		float blink = clamp(sin(TIME * 1.5 + h * 20.0), 0.0, 1.0);
		col += glow * smoothstep(0.04, 0.0, length(uvp - base - wander)) * blink;
	}
	COLOR = vec4(col, 1.0);
}
