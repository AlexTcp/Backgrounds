shader_type canvas_item;

// Ripple Tank — SIM pass. Discrete wave equation; height encoded in R (current)
// and G (previous), remapped to 0..1 for 8-bit storage. Clicks inject impulses.

uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_nearest;
uniform vec2 tex_size = vec2(640.0, 360.0);
uniform vec4 shocks[8];

float H(vec2 uv){ return texture(screen_tex, uv).r * 2.0 - 1.0; }

void fragment(){
	vec2 uv = SCREEN_UV;
	vec2 px = 1.0 / tex_size;

	float h = H(uv);
	float hp = texture(screen_tex, uv).g * 2.0 - 1.0;
	float lap = H(uv + vec2(px.x, 0.0)) + H(uv - vec2(px.x, 0.0))
		+ H(uv + vec2(0.0, px.y)) + H(uv - vec2(0.0, px.y)) - 4.0 * h;

	float nh = (2.0 * h - hp) + 0.25 * lap;          // CFL-safe c^2 = 0.25
	nh *= 0.997;                                     // damping

	float aspect = tex_size.x / tex_size.y;
	for(int i = 0; i < 8; i++){
		vec4 s = shocks[i];
		if(s.w < 0.5 || s.z >= 0.05) continue;       // one-frame impulse on fresh clicks
		float d = length((uv - s.xy) * vec2(aspect, 1.0));
		nh += smoothstep(0.03, 0.0, d) * 0.9;
	}

	nh = clamp(nh, -1.0, 1.0);
	COLOR = vec4(nh * 0.5 + 0.5, h * 0.5 + 0.5, 0.0, 1.0);
}
