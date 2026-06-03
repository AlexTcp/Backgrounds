shader_type canvas_item;

// Two seamless noise textures supplied by the GDScript controller.
uniform sampler2D noise_a : repeat_enable, filter_linear;
uniform sampler2D noise_b : repeat_enable, filter_linear;

// 1D color ramp (GradientTexture1D) sampled as a sampler2D on the v=0.5 row.
uniform sampler2D gradient_palette : repeat_disable, filter_linear;

uniform float speed : hint_range(0.0, 2.0) = 0.05;
uniform float distortion_strength : hint_range(0.0, 1.0) = 0.25;
uniform float scale : hint_range(0.1, 8.0) = 1.5;
uniform float line_thickness : hint_range(0.5, 8.0) = 3.0;

void fragment() {
	// `scale` zooms the noise field only — it controls how broad/tight the
	// warp blobs are. The vein band frequency is driven by line_thickness in
	// raw UV space so the two are independently tunable.
	vec2 noise_uv = UV * scale;

	// Layer A scrolls slowly down-right. Used as a warp field.
	vec2 flow_a = vec2(TIME * speed * 0.30, TIME * speed * 0.20);
	float n_a = texture(noise_a, noise_uv + flow_a).r;

	// Layer B scrolls in a different direction; A's noise displaces B's
	// sample point so the two fields beat against each other.
	vec2 warp = (vec2(n_a) - 0.5) * distortion_strength;
	vec2 flow_b = vec2(-TIME * speed * 0.17, TIME * speed * 0.27);
	float n_b = texture(noise_b, noise_uv + flow_b + warp).r;

	// PRIMARY veins — bold cracks running diagonally / with a soft halo.
	float sweep_a = (UV.x + UV.y) * line_thickness * 3.14159
		+ (n_a + n_b - 1.0) * distortion_strength * 6.28318;
	float ridge_a = 1.0 - abs(sin(sweep_a));
	float ridge_a_2  = ridge_a * ridge_a;
	float ridge_a_4  = ridge_a_2 * ridge_a_2;
	float ridge_a_8  = ridge_a_4 * ridge_a_4;
	float core_a = ridge_a_8 * ridge_a_4 * ridge_a_2; // ridge^14
	float halo_a = ridge_a_2 * 0.18;
	float mask_a = smoothstep(0.25, 0.75, n_b);
	float veins_primary = clamp((core_a + halo_a) * mask_a, 0.0, 1.0);

	// SECONDARY hairline cracks — 2× the band frequency, thinner crisp cores,
	// no halo. Different sweep direction (\\) and noise phase so they cross
	// the primary network rather than overlap it. Multiplied by 0.5 so they
	// only darken the surface half as much as primary veins — i.e. twice as
	// bright, reading as faint hatching between the bold cracks.
	float sweep_b = (UV.x - UV.y) * line_thickness * 2.0 * 3.14159
		+ (n_a - n_b) * distortion_strength * 6.28318;
	float ridge_b = 1.0 - abs(sin(sweep_b));
	float ridge_b_2 = ridge_b * ridge_b;
	float ridge_b_4 = ridge_b_2 * ridge_b_2;
	float ridge_b_8 = ridge_b_4 * ridge_b_4;
	float core_b = ridge_b_8 * ridge_b_2;
	float mask_b = smoothstep(0.35, 0.85, n_a);
	float veins_secondary = clamp(core_b * mask_b * 0.5, 0.0, 1.0);

	// TERTIARY micro-cracks — 4× the band frequency, hair-thin cores, 0.25
	// intensity. Horizontal sweep (UV.y only) crosses both diagonals at a
	// third angle; mask gated to the brightest noise regions so they appear
	// as scattered patches of fine cross-hatching rather than a uniform mesh.
	float sweep_c = UV.y * line_thickness * 4.0 * 3.14159
		+ (n_b * 2.0 - 1.0) * distortion_strength * 6.28318;
	float ridge_c = 1.0 - abs(sin(sweep_c));
	float ridge_c_2  = ridge_c * ridge_c;
	float ridge_c_4  = ridge_c_2 * ridge_c_2;
	float ridge_c_8  = ridge_c_4 * ridge_c_4;
	float core_c = ridge_c_8 * ridge_c_4 * ridge_c_2;
	float mask_c = smoothstep(0.45, 0.95, (n_a + n_b) * 0.5);
	float veins_tertiary = clamp(core_c * mask_c * 0.25, 0.0, 1.0);

	float veins = clamp(veins_primary + veins_secondary + veins_tertiary, 0.0, 1.0);

	// Subtle cloudy variation in the white base so empty regions aren't flat.
	float cloud = (n_a - 0.5) * 0.08;

	// 0 = vein core (dark), 1 = marble base (light). Map through the ramp.
	float t = clamp(1.0 - veins + cloud, 0.0, 1.0);
	COLOR = texture(gradient_palette, vec2(t, 0.5));
}
