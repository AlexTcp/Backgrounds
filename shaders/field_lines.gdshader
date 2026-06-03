shader_type canvas_item;

// Magnetic Field Lines — iron-filing dipole field lines between a fixed pole and
// the cursor pole; move the cursor and the whole field re-threads.

uniform sampler2D gradient_palette : repeat_disable, filter_linear;
uniform vec2 mouse = vec2(0.5);
uniform float density = 14.0;

const float ASPECT = 1.77778;

void fragment(){
	vec2 uvp = UV; uvp.x *= ASPECT;
	vec2 m = mouse; m.x *= ASPECT;
	vec2 p2 = vec2(ASPECT * 0.5, 0.5);          // fixed opposite pole

	vec2 d1 = uvp - m;
	vec2 d2 = uvp - p2;
	float pot = atan(d1.y, d1.x) - atan(d2.y, d2.x);  // dipole streamfunction
	pot += 0.15 * sin(TIME * 0.4);                    // shimmer

	float lines = abs(fract(pot / 6.2831 * density) - 0.5);
	float line = smoothstep(0.06, 0.0, lines);

	vec3 base = texture(gradient_palette, vec2(0.08, 0.5)).rgb * 0.4;
	vec3 lit = texture(gradient_palette, vec2(0.95, 0.5)).rgb;
	COLOR = vec4(base + lit * line, 1.0);
}
