shader_type canvas_item;

// Stained-Glass Cathedral — Voronoi panes colored from the palette, separated
// by dark leaded cames, with a slow light shimmer drifting across the window.

uniform sampler2D gradient_palette : repeat_disable, filter_linear;
uniform float cell_scale : hint_range(2.0, 20.0) = 7.0;
uniform float lead_width : hint_range(0.01, 0.2) = 0.06;
uniform float shimmer_speed : hint_range(0.0, 2.0) = 0.4;

const float ASPECT = 1.77778;

vec2 hash22(highp vec2 p) {
	p = vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)));
	return fract(sin(p) * 43758.5453);
}

void fragment() {
	vec2 uv = UV; uv.x *= ASPECT;
	vec2 g = uv * cell_scale;
	vec2 ip = floor(g), fp = fract(g);

	float f1 = 8.0, f2 = 8.0;
	vec2 cellId = vec2(0.0);
	for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
		vec2 o = vec2(float(x), float(y));
		vec2 c = hash22(ip + o);
		c = 0.5 + 0.4 * sin(TIME * 0.2 + 6.2831 * c); // breathe the panes
		vec2 r = o + c - fp;
		float d = dot(r, r);
		if (d < f1) { f2 = f1; f1 = d; cellId = ip + o; }
		else if (d < f2) { f2 = d; }
	}

	float edge = sqrt(f2) - sqrt(f1);          // 0 at pane borders
	float lead = smoothstep(0.0, lead_width, edge); // 0 on cames, 1 inside panes

	float hue = fract(sin(dot(cellId, vec2(12.9898, 78.233))) * 43758.5453);
	float shimmer = 0.75 + 0.35 * sin(TIME * shimmer_speed + cellId.x * 0.7 + cellId.y * 1.1);

	vec3 pane = texture(gradient_palette, vec2(clamp(0.25 + hue * 0.7, 0.0, 1.0), 0.5)).rgb * shimmer;
	vec3 came = texture(gradient_palette, vec2(0.0, 0.5)).rgb * 0.15;
	COLOR = vec4(mix(came, pane, lead), 1.0);
}
