shader_type canvas_item;

// Hex Tessellation Pulse — a tiled hex grid (echoing the game's own hex wall)
// whose cells brighten and fade in travelling waves. Thin dark borders between.

uniform sampler2D gradient_palette : repeat_disable, filter_linear;
uniform float hex_scale : hint_range(4.0, 30.0) = 12.0;
uniform float pulse_speed : hint_range(0.0, 3.0) = 1.2;
uniform float border_width : hint_range(0.0, 0.2) = 0.06;

const float ASPECT = 1.77778;

// Returns xy = cell-center id, z = distance to the nearest hex edge (0 at edge).
vec4 hexCoords(vec2 uv) {
	vec2 r = vec2(1.0, 1.73205);
	vec2 h = r * 0.5;
	vec2 a = mod(uv, r) - h;
	vec2 b = mod(uv - h, r) - h;
	vec2 gv = dot(a, a) < dot(b, b) ? a : b;
	vec2 id = uv - gv;
	float edge = 0.5 - max(abs(gv.x), dot(abs(gv), vec2(0.5, 0.86603)));
	return vec4(id, edge, 0.0);
}

void fragment() {
	vec2 uv = UV; uv.x *= ASPECT; uv *= hex_scale;
	vec4 hc = hexCoords(uv);
	vec2 id = hc.xy;
	float edge = hc.z;

	float border = smoothstep(0.0, border_width, edge); // 0 at border, 1 interior

	float wave  = 0.5 + 0.5 * sin(dot(id, vec2(0.6, 0.35)) - TIME * pulse_speed);
	float wave2 = 0.5 + 0.5 * sin(dot(id, vec2(-0.3, 0.55)) - TIME * pulse_speed * 0.8);
	float pulse = clamp(wave * 0.6 + wave2 * 0.6, 0.0, 1.0);

	vec3 cell = texture(gradient_palette, vec2(clamp(0.2 + pulse * 0.7, 0.0, 1.0), 0.5)).rgb;
	vec3 line = texture(gradient_palette, vec2(0.0, 0.5)).rgb * 0.2;
	COLOR = vec4(mix(line, cell, border), 1.0);
}
