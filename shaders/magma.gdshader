shader_type canvas_item;

// Cooling Magma Cracks — dark Voronoi crust with magma glowing and pulsing in
// the fissures, plus a faint heat shimmer. Distinct from Molten: crust + glow.

uniform sampler2D gradient_palette : repeat_disable, filter_linear;
uniform float cell_scale : hint_range(2.0, 16.0) = 6.0;
uniform float crack_width : hint_range(0.02, 0.3) = 0.12;
uniform float glow : hint_range(0.5, 3.0) = 1.5;
uniform float pulse_speed : hint_range(0.0, 3.0) = 1.0;

const float ASPECT = 1.77778;

vec2 hash22(highp vec2 p) { p = vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3))); return fract(sin(p) * 43758.5453); }
float hash21(highp vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }

void fragment() {
	vec2 uv = UV; uv.x *= ASPECT;
	uv += 0.01 * vec2(sin(uv.y * 40.0 + TIME * 3.0), cos(uv.x * 40.0 + TIME * 2.5)); // heat shimmer

	vec2 g = uv * cell_scale;
	vec2 ip = floor(g), fp = fract(g);
	float f1 = 8.0, f2 = 8.0;
	vec2 cid = vec2(0.0);
	for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
		vec2 o = vec2(float(x), float(y));
		vec2 c = hash22(ip + o);
		vec2 r = o + c - fp;
		float d = dot(r, r);
		if (d < f1) { f2 = f1; f1 = d; cid = ip + o; }
		else if (d < f2) { f2 = d; }
	}

	float edge = sqrt(f2) - sqrt(f1);
	float crack = smoothstep(crack_width, 0.0, edge);          // 1 at crack
	float pulse = 0.6 + 0.4 * sin(TIME * pulse_speed + hash21(cid) * 6.2831);

	vec3 crust = texture(gradient_palette, vec2(0.0, 0.5)).rgb * 0.18;
	vec3 hot   = texture(gradient_palette, vec2(0.95, 0.5)).rgb;
	vec3 col = crust + hot * crack * glow * pulse;
	COLOR = vec4(clamp(col, 0.0, 1.0), 1.0);
}
