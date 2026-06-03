shader_type canvas_item;

// Rain on Glass — SIM pass. R = condensation/fog amount. Starts fully fogged,
// regrows fog slowly, and the cursor wipes it clear (more when dragging fast).

uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear;
uniform vec2 tex_size = vec2(640.0, 360.0);
uniform vec2 mouse = vec2(0.5);
uniform vec2 mouse_vel = vec2(0.0);

void fragment(){
	vec2 uv = SCREEN_UV;
	float fog = texture(screen_tex, uv).r;

	if(fog < 0.001){                                 // seed: start fogged
		COLOR = vec4(vec3(1.0), 1.0);
	} else {
		fog += (1.0 - fog) * 0.01;                   // regrow toward 1

		float aspect = tex_size.x / tex_size.y;
		float d = length((uv - mouse) * vec2(aspect, 1.0));
		float wipe = smoothstep(0.06, 0.0, d) * (0.3 + min(length(mouse_vel) * 0.5, 1.0));
		fog = clamp(fog - wipe, 0.0, 1.0);

		COLOR = vec4(vec3(fog), 1.0);
	}
}
