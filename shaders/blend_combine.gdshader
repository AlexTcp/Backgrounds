// =============================================================================
// blend_combine.gdshader  —  two-style compositing  [item 9]
// =============================================================================
// Reads the base background from the back-buffer (screen_tex) and a secondary
// style rendered into a SubViewport (src), and composites them with a runtime-
// selectable blend mode. Drawn opaque so it replaces the framebuffer with the
// blended result, which the motes/overlay layers above then post-process.
//   blend_mode: 0 = add, 1 = screen, 2 = multiply.
//   mix_amount: 0 = base only, 1 = full blend.
// =============================================================================
shader_type canvas_item;

uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear;
uniform sampler2D src : repeat_disable, filter_linear;
uniform int blend_mode = 1;
uniform float mix_amount = 1.0;

void fragment() {
	vec3 b = texture(screen_tex, SCREEN_UV).rgb;
	vec3 s = texture(src, UV).rgb;
	vec3 o;
	if (blend_mode == 0) o = b + s;                       // add
	else if (blend_mode == 1) o = 1.0 - (1.0 - b) * (1.0 - s); // screen
	else o = b * s;                                       // multiply
	COLOR = vec4(mix(b, o, mix_amount), 1.0);
}
