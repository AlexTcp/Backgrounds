shader_type canvas_item;

// Circuit Board Pulse — Manhattan-routed glowing traces on a dark board with
// solder pads and bright data-pulses traveling across them.

uniform sampler2D gradient_palette : repeat_disable, filter_linear;
uniform float cells = 16.0;

const float ASPECT = 1.77778;

float hash21(highp vec2 p){ p=fract(p*vec2(123.34,345.45)); p+=dot(p,p+34.345); return fract(p.x*p.y); }

void fragment(){
	vec2 uvp = UV; uvp.x *= ASPECT;
	vec2 g = uvp * cells;
	vec2 ip = floor(g);
	vec2 fp = fract(g) - 0.5;
	float h = hash21(ip);

	float trace = 0.0;
	if(fract(h * 2.0) > 0.4) trace = max(trace, smoothstep(0.06, 0.0, abs(fp.y))); // horizontal
	if(fract(h * 5.0) > 0.4) trace = max(trace, smoothstep(0.06, 0.0, abs(fp.x))); // vertical
	float pad = smoothstep(0.18, 0.12, length(fp));

	float pulse = smoothstep(0.9, 1.0, 0.5 + 0.5 * sin(ip.x * 0.6 + ip.y * 0.4 - TIME * 3.0));

	vec3 board = texture(gradient_palette, vec2(0.05, 0.5)).rgb * 0.15;
	vec3 tracec = texture(gradient_palette, vec2(0.45, 0.5)).rgb;
	vec3 hot = texture(gradient_palette, vec2(0.95, 0.5)).rgb;
	COLOR = vec4(board + tracec * trace * 0.6 + hot * pad * 0.5 + hot * trace * pulse, 1.0);
}
