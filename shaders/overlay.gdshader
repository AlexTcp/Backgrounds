// =============================================================================
// overlay.gdshader  —  global post-processing stack  [items 2,5,6,7,10,11,12,14,15,16,17,18,19]
// =============================================================================
// A single fullscreen pass that reads the back-buffer (everything rendered below
// it: the active background + foreground motes) and applies a chain of optional
// effects, so all 65+ styles gain them for free. Each effect is gated by a
// strength/flag uniform fed from BackgroundManager; at defaults the chain is a
// gentle vignette + faint grain.
//
// Chain order (matters):
//   CRT warp -> tap-ripple UV offset -> sample(+chroma) -> bloom -> hue-drift ->
//   warm/cool grade -> posterize -> dither -> paper -> depth -> vignette(+tint) ->
//   boss wash -> light leaks -> film grain -> CRT scanlines+mask
// =============================================================================
shader_type canvas_item;

uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear;

// mood (item 4/5/6)
uniform float intensity = 0.3;
uniform float boss = 0.0;
uniform float hue_shift = 0.0;

// vignette + colored tint + depth (items 2,15,16)
uniform float vig_strength = 0.42;
uniform float vig_pow = 2.2;
uniform float vig_tint = 0.0;
uniform vec3 vig_color : source_color = vec3(0.0);
uniform float depth_strength = 0.30;
uniform float depth_bias = 0.5; // 0 = radial, 1 = vertical

// grain + chroma (item 2)
uniform float grain = 0.04;
uniform float chroma = 0.0012;

// bloom (item 10)
uniform float bloom_strength = 0.0;
uniform float bloom_threshold = 0.6;

// light leaks (item 11)
uniform float leak_strength = 0.0;
uniform vec3 leak_color : source_color = vec3(1.0, 0.82, 0.55);

// posterize (item 7) / dither (item 18)
uniform float posterize_levels = 0.0; // 0 = off; else 4..8
uniform float dither = 0.0;           // 0..1 mix
uniform float dither_levels = 6.0;

// paper grain (item 12)
uniform sampler2D paper_tex : repeat_enable, filter_linear;
uniform float paper_strength = 0.0;
uniform float paper_scale = 3.0;

// warm/cool grade (item 19)
uniform float temperature = 0.0; // -1 cool .. +1 warm
uniform float tint = 0.0;        // green <-> magenta

// tap-ripple (item 17)
uniform vec4 shocks[8];
uniform float ripple_strength = 0.0;

// CRT (item 14)
uniform float crt = 0.0;
uniform float crt_curvature = 0.18;
uniform float crt_scan = 0.0;
uniform float crt_lines = 480.0;

const float BAYER[16] = float[](
	0.0,  8.0,  2.0, 10.0,
	12.0, 4.0, 14.0,  6.0,
	3.0, 11.0,  1.0,  9.0,
	15.0, 7.0, 13.0,  5.0
);

float luma(vec3 c) { return dot(c, vec3(0.299, 0.587, 0.114)); }

vec3 hue_rotate(vec3 c, float a) {
	const vec3 k = vec3(0.57735026);
	float ca = cos(a);
	return c * ca + cross(k, c) * sin(a) + k * dot(k, c) * (1.0 - ca);
}

float hash21(highp vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	float mask = 1.0;

	// --- CRT barrel warp (item 14) ---
	if (crt > 0.5) {
		vec2 cc = uv - 0.5;
		uv = uv + cc * dot(cc, cc) * crt_curvature;
		if (uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) mask = 0.0;
	}

	// --- tap-ripple UV offset (item 17) ---
	if (ripple_strength > 0.001) {
		for (int i = 0; i < 8; i++) {
			if (shocks[i].w > 0.5) {
				vec2 d = uv - shocks[i].xy;
				float r = length(d);
				float age = shocks[i].z;
				float wave = sin(r * 40.0 - age * 6.0);
				float env = exp(-age * 1.2) * exp(-r * 3.0);
				uv += (r > 0.0001 ? d / r : vec2(0.0)) * wave * env * ripple_strength;
			}
		}
	}

	// --- base sample + chromatic aberration (item 2) ---
	vec3 col;
	if (chroma > 0.0001) {
		vec2 dir = uv - 0.5;
		col.r = texture(screen_tex, uv + dir * chroma).r;
		col.g = texture(screen_tex, uv).g;
		col.b = texture(screen_tex, uv - dir * chroma).b;
	} else {
		col = texture(screen_tex, uv).rgb;
	}

	// --- bloom (item 10) ---
	if (bloom_strength > 0.001) {
		vec3 sum = vec3(0.0);
		float tot = 0.0;
		vec2 px = SCREEN_PIXEL_SIZE * 2.0;
		for (int x = -2; x <= 2; x++) {
			for (int y = -2; y <= 2; y++) {
				vec2 o = vec2(float(x), float(y)) * px;
				vec3 s = texture(screen_tex, uv + o).rgb;
				float b = max(luma(s) - bloom_threshold, 0.0);
				float w = 1.0 / (1.0 + float(x * x + y * y));
				sum += s * b * w;
				tot += w;
			}
		}
		col += bloom_strength * sum / max(tot, 0.0001);
	}

	// --- hue drift (item 6) ---
	if (abs(hue_shift) > 0.0001) col = hue_rotate(col, hue_shift);

	// --- warm/cool grade (item 19) ---
	if (abs(temperature) > 0.0001 || abs(tint) > 0.0001) {
		float L = luma(col);
		col.r *= 1.0 + temperature * 0.20;
		col.b *= 1.0 - temperature * 0.20;
		col.g *= 1.0 + tint * 0.15;
		float L2 = luma(col);
		col *= (L2 > 0.0001) ? mix(1.0, L / L2, 0.5) : 1.0;
	}

	// --- posterize (item 7) ---
	if (posterize_levels >= 2.0) {
		col = floor(col * posterize_levels + 0.5) / posterize_levels;
	}

	// --- ordered dither (item 18) ---
	if (dither > 0.001) {
		int bx = int(mod(FRAGCOORD.x, 4.0));
		int by = int(mod(FRAGCOORD.y, 4.0));
		float th = (BAYER[by * 4 + bx] + 0.5) / 16.0 - 0.5;
		vec3 dcol = floor(col * dither_levels + th) / dither_levels;
		col = mix(col, dcol, dither);
	}

	// --- paper grain (item 12) ---
	if (paper_strength > 0.001) {
		float p = texture(paper_tex, SCREEN_UV * paper_scale).r;
		col *= mix(1.0, 0.5 + p, paper_strength);
	}

	// --- depth gradient (item 15) ---
	if (depth_strength > 0.001) {
		float radial = 1.0 - length(SCREEN_UV - 0.5) * 1.2;
		float vert = 1.0 - SCREEN_UV.y;
		float d = clamp(mix(radial, vert, depth_bias), 0.0, 1.0);
		col *= mix(1.0, d, depth_strength);
	}

	// --- vignette + colored tint (items 2,16) ---
	float v = clamp(1.0 - vig_strength * pow(length(SCREEN_UV - 0.5) * 1.41421, vig_pow), 0.0, 1.0);
	col *= v;
	if (vig_tint > 0.001) col = mix(col, vig_color, (1.0 - v) * vig_tint);

	// --- boss wash (item 5) ---
	if (boss > 0.001) {
		float g = luma(col);
		vec3 red = vec3(g) * vec3(1.25, 0.32, 0.28);
		col = mix(col, red, boss * 0.7);
		float throb = 0.85 + 0.15 * sin(TIME * 4.0);
		col *= mix(1.0, throb, boss);
		float ev = clamp(1.0 - 0.5 * pow(length(SCREEN_UV - 0.5) * 1.41421, 2.0), 0.0, 1.0);
		col *= mix(1.0, ev, boss);
	}

	// --- light leaks (item 11) ---
	if (leak_strength > 0.001) {
		float acc = 0.0;
		vec2 d1 = normalize(vec2(0.7, 0.4));
		acc += smoothstep(0.18, 0.0, abs(fract(dot(SCREEN_UV, d1) - TIME * 0.05) - 0.5));
		vec2 d2 = normalize(vec2(-0.5, 0.6));
		acc += 0.7 * smoothstep(0.12, 0.0, abs(fract(dot(SCREEN_UV, d2) - TIME * 0.03 + 0.3) - 0.5));
		col += leak_strength * leak_color * acc * mix(0.6, 1.2, clamp(intensity, 0.0, 1.0));
	}

	// --- film grain (item 2) ---
	if (grain > 0.001) {
		float n = hash21(SCREEN_UV * vec2(1920.0, 1080.0) + fract(TIME) * 100.0);
		col += (n - 0.5) * grain;
	}

	// --- CRT scanlines + tube mask (item 14) ---
	if (crt > 0.5) {
		float scan = 1.0 - crt_scan * 0.5 * (0.5 + 0.5 * sin(uv.y * crt_lines));
		col *= scan;
		col *= mask;
	}

	COLOR = vec4(col, 1.0);
}
