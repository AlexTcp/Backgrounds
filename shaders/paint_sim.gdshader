shader_type canvas_item;

// Liquid Paint Trails — SIM pass (runs in the feedback SubViewport). Reads its
// own previous frame via screen_tex, diffuses + decays, and stamps a brush at
// the cursor scaled by mouse velocity. State = intensity in R.

uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear;
uniform vec2 tex_size = vec2(640.0, 360.0);
uniform vec2 mouse = vec2(0.5);
uniform vec2 mouse_vel = vec2(0.0);

void fragment(){
	vec2 uv = SCREEN_UV;
	vec2 px = 1.0 / tex_size;

	float c = texture(screen_tex, uv).r;
	float s = texture(screen_tex, uv + vec2(px.x, 0.0)).r
		+ texture(screen_tex, uv - vec2(px.x, 0.0)).r
		+ texture(screen_tex, uv + vec2(0.0, px.y)).r
		+ texture(screen_tex, uv - vec2(0.0, px.y)).r;
	float blur = mix(c, s * 0.25, 0.25);
	float state = blur * 0.985;                     // decay

	float aspect = tex_size.x / tex_size.y;
	float d = length((uv - mouse) * vec2(aspect, 1.0));
	float brush = smoothstep(0.05, 0.0, d) * (0.2 + min(length(mouse_vel), 3.0));
	state = clamp(state + brush, 0.0, 1.0);

	COLOR = vec4(vec3(state), 1.0);
}
