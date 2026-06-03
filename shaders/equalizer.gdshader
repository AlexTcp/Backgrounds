shader_type canvas_item;

// Equalizer Bars — a row of fake-spectrum bars bounce with LED segments and a
// falling peak cap. No real audio: driven by layered sines + per-bar noise.

uniform sampler2D gradient_palette : repeat_disable, filter_linear;
uniform float bars = 24.0;

float hash11(highp float x){ return fract(sin(x*127.1)*43758.5453); }

void fragment(){
	float bi = floor(UV.x * bars);
	float bf = fract(UV.x * bars);
	float ph = hash11(bi) * 6.28;
	float bass = 1.0 - bi / bars;

	float h = 0.2 + 0.6 * (0.5 + 0.5 * sin(TIME * 3.0 + ph)) * (0.4 + 0.6 * bass);
	h *= 0.7 + 0.3 * sin(TIME * 7.0 + bi);
	h = clamp(h, 0.05, 0.95);

	float y = 1.0 - UV.y;                          // measured from the bottom
	float bar = step(bf, 0.85) * step(y, h);
	float seg = step(0.3, fract(y * 20.0));        // LED segments
	float lit = bar * seg;

	float peak = clamp(0.2 + 0.6 * (0.5 + 0.5 * sin(TIME * 0.7 + ph)) * (0.4 + 0.6 * bass), 0.05, 0.95);
	float cap = step(bf, 0.85) * smoothstep(0.01, 0.0, abs(y - max(h, peak)));

	vec3 base = texture(gradient_palette, vec2(0.02, 0.5)).rgb * 0.08;
	vec3 barCol = texture(gradient_palette, vec2(clamp(y * 1.2, 0.0, 1.0), 0.5)).rgb;
	COLOR = vec4(base + barCol * lit + texture(gradient_palette, vec2(0.97, 0.5)).rgb * cap, 1.0);
}
