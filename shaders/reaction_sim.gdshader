shader_type canvas_item;

// Reaction-Diffusion Garden — SIM pass (Gray-Scott). Chemicals A,B in R,G.
// Self-seeds on the cleared first frame; the cursor injects B while held.

uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_nearest;
uniform vec2 tex_size = vec2(640.0, 360.0);
uniform vec2 mouse = vec2(0.5);
uniform float held = 0.0;
uniform float feed = 0.055;
uniform float kill = 0.062;

float hash21(highp vec2 p){ p=fract(p*vec2(123.34,345.45)); p+=dot(p,p+34.345); return fract(p.x*p.y); }

void fragment(){
	vec2 uv = SCREEN_UV;
	vec2 px = 1.0 / tex_size;
	vec2 c = texture(screen_tex, uv).rg;

	if(c.r + c.g < 0.001){                          // seed when uninitialized
		float seed = step(0.85, hash21(floor(uv * tex_size / 4.0)));
		COLOR = vec4(1.0, seed * 0.6, 0.0, 1.0);
	} else {
		vec2 lap = -c;
		lap += texture(screen_tex, uv + vec2(px.x, 0.0)).rg * 0.2;
		lap += texture(screen_tex, uv - vec2(px.x, 0.0)).rg * 0.2;
		lap += texture(screen_tex, uv + vec2(0.0, px.y)).rg * 0.2;
		lap += texture(screen_tex, uv - vec2(0.0, px.y)).rg * 0.2;
		lap += texture(screen_tex, uv + px).rg * 0.05;
		lap += texture(screen_tex, uv - px).rg * 0.05;
		lap += texture(screen_tex, uv + vec2(px.x, -px.y)).rg * 0.05;
		lap += texture(screen_tex, uv + vec2(-px.x, px.y)).rg * 0.05;

		float A = c.r, B = c.g;
		float reaction = A * B * B;
		float nA = A + (1.0 * lap.r - reaction + feed * (1.0 - A));
		float nB = B + (0.5 * lap.g + reaction - (kill + feed) * B);

		float aspect = tex_size.x / tex_size.y;
		float d = length((uv - mouse) * vec2(aspect, 1.0));
		if(held > 0.5) nB += smoothstep(0.03, 0.0, d) * 0.9;

		COLOR = vec4(clamp(nA, 0.0, 1.0), clamp(nB, 0.0, 1.0), 0.0, 1.0);
	}
}
