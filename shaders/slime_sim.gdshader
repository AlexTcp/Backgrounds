shader_type canvas_item;

// Slime Mold — SIM pass. A trail map that diffuses + decays while bright regions
// reinforce into vein networks; the cursor biases growth with a faint trail.

uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear;
uniform vec2 tex_size = vec2(640.0, 360.0);
uniform vec2 mouse = vec2(0.5);

float hash21(highp vec2 p){ p=fract(p*vec2(123.34,345.45)); p+=dot(p,p+34.345); return fract(p.x*p.y); }

void fragment(){
	vec2 uv = SCREEN_UV;
	vec2 px = 1.0 / tex_size;
	float c = texture(screen_tex, uv).r;

	if(c < 0.0001){                                 // seed sparse noise once
		COLOR = vec4(vec3(step(0.97, hash21(uv * tex_size))), 1.0);
	} else {
		float s = texture(screen_tex, uv + vec2(px.x, 0.0)).r
			+ texture(screen_tex, uv - vec2(px.x, 0.0)).r
			+ texture(screen_tex, uv + vec2(0.0, px.y)).r
			+ texture(screen_tex, uv - vec2(0.0, px.y)).r;
		float blur = mix(c, s * 0.25, 0.4);
		float reinforce = smoothstep(0.3, 0.6, blur) * 0.05;
		float v = blur * 0.97 + reinforce;

		float aspect = tex_size.x / tex_size.y;
		float d = length((uv - mouse) * vec2(aspect, 1.0));
		v += smoothstep(0.08, 0.0, d) * 0.08;

		COLOR = vec4(vec3(clamp(v, 0.0, 1.0)), 1.0);
	}
}
