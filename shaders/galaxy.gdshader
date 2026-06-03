shader_type canvas_item;

// Spiral Galaxy — a logarithmic-spiral galaxy rotates: bright core, star-dust
// arms, dark space. Real rotational arm structure (unlike the flat Starfield).

uniform sampler2D gradient_palette : repeat_disable, filter_linear;
uniform float arms = 2.0;
uniform float twist = 4.0;
uniform float rot = 0.1;

const float ASPECT = 1.77778;

float hash21(highp vec2 p){ p=fract(p*vec2(123.34,345.45)); p+=dot(p,p+34.345); return fract(p.x*p.y); }

void fragment(){
	vec2 uv = (UV - 0.5); uv.x *= ASPECT;
	float r = length(uv);
	float a = atan(uv.y, uv.x);

	float arm = pow(0.5 + 0.5 * cos(arms * a + twist * log(r + 0.05) - TIME * rot), 3.0);

	float ca = cos(-TIME * rot), sa = sin(-TIME * rot);
	vec2 rotuv = mat2(vec2(ca, -sa), vec2(sa, ca)) * uv;
	float stars = 0.0;
	vec2 g = rotuv * 40.0; vec2 ip = floor(g), fp = fract(g);
	float h = hash21(ip);
	if(h > 0.7) stars = smoothstep(0.1, 0.0, length(fp - 0.5)) * (0.3 + 0.7 * arm) * (0.5 + 0.5 * sin(TIME * 3.0 + h * 30.0));

	float dust = arm * smoothstep(0.7, 0.0, r) * 0.6;
	float core = exp(-r * 7.0);

	vec3 space = texture(gradient_palette, vec2(0.02, 0.5)).rgb * 0.12;
	vec3 armc = texture(gradient_palette, vec2(0.55, 0.5)).rgb;
	vec3 corec = texture(gradient_palette, vec2(0.97, 0.5)).rgb;
	COLOR = vec4(space + armc * (dust + stars) + corec * core, 1.0);
}
