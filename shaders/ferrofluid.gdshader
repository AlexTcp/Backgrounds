shader_type canvas_item;

// Cursor Ferrofluid Spikes — a glossy black metaball fluid that bulges and throws
// angular spikes toward the cursor like a magnet held to ferrofluid.

uniform sampler2D gradient_palette : repeat_disable, filter_linear;
uniform vec2 mouse = vec2(0.5);
uniform float spikes = 10.0;

const float ASPECT = 1.77778;

float metaball(vec2 p, vec2 c, float r){ float d = dot(p - c, p - c); return r * r / (d + 0.0001); }

float field(vec2 p, vec2 m, float spikeR){
	float f = metaball(p, vec2(ASPECT*0.5, 0.7), 0.18);
	f += metaball(p, vec2(ASPECT*0.3, 0.8), 0.12);
	f += metaball(p, vec2(ASPECT*0.7, 0.8), 0.12);
	f += metaball(p, m, spikeR);
	return f;
}

void fragment(){
	vec2 uvp = UV; uvp.x *= ASPECT;
	vec2 m = mouse; m.x *= ASPECT;

	vec2 d = uvp - m;
	float ang = atan(d.y, d.x);
	float spikeR = 0.10 * (0.6 + 0.4 * cos(ang * spikes + TIME * 2.0));

	float f = field(uvp, m, spikeR);
	float surf = smoothstep(0.9, 1.1, f);

	float fx = field(uvp + vec2(0.01, 0.0), m, spikeR) - field(uvp - vec2(0.01, 0.0), m, spikeR);
	float fy = field(uvp + vec2(0.0, 0.01), m, spikeR) - field(uvp - vec2(0.0, 0.01), m, spikeR);
	float rim = pow(clamp(length(vec2(fx, fy)) * 0.5, 0.0, 1.0), 0.5);

	vec3 fluid = texture(gradient_palette, vec2(0.02, 0.5)).rgb * 0.3;
	vec3 sheen = texture(gradient_palette, vec2(0.9, 0.5)).rgb;
	vec3 bg = texture(gradient_palette, vec2(0.5, 0.5)).rgb * 0.25;
	vec3 col = mix(bg, fluid + sheen * rim * surf, surf);
	COLOR = vec4(col, 1.0);
}
