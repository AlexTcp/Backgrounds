shader_type canvas_item;

// Jellyfish Drift — translucent bell-shaped jellyfish pulse and drift upward
// through deep water, trailing swaying tentacles. Bioluminescent.

uniform sampler2D gradient_palette : repeat_disable, filter_linear;

const float ASPECT = 1.77778;

float hash21(highp vec2 p){ p=fract(p*vec2(123.34,345.45)); p+=dot(p,p+34.345); return fract(p.x*p.y); }

void fragment(){
	vec2 uvp = UV; uvp.x *= ASPECT;
	vec3 col = mix(texture(gradient_palette, vec2(0.02, 0.5)).rgb * 0.4,
	               texture(gradient_palette, vec2(0.1, 0.5)).rgb * 0.2, UV.y);
	vec3 glow = texture(gradient_palette, vec2(0.9, 0.5)).rgb;

	for(int i = 0; i < 4; i++){
		float fi = float(i);
		float h = hash21(vec2(fi, 1.0));
		float x = (0.2 + 0.6 * h) * ASPECT + 0.1 * sin(TIME * 0.4 + fi);
		float y = fract(0.3 + h - TIME * (0.03 + 0.01 * h));
		float pulse = 0.5 + 0.5 * sin(TIME * 1.5 + fi * 2.0);
		float bellH = 0.06 + 0.02 * pulse;
		vec2 d = uvp - vec2(x, y);

		float bell = 0.0;
		if(d.y < 0.0) bell = smoothstep(1.0, 0.6, length(vec2(d.x / 0.07, d.y / bellH)));

		float tent = 0.0;
		if(d.y > 0.0){
			float wob = 0.02 * sin(d.y * 40.0 + TIME * 3.0 + fi);
			float fall = smoothstep(0.15, 0.0, d.y);
			tent += smoothstep(0.010, 0.0, abs(d.x - wob)) * fall * 0.5;
			tent += smoothstep(0.008, 0.0, abs(d.x - wob - 0.03)) * fall * 0.4;
			tent += smoothstep(0.008, 0.0, abs(d.x - wob + 0.03)) * fall * 0.4;
		}
		col += glow * (bell * (0.5 + 0.5 * pulse) + tent);
	}
	COLOR = vec4(col, 1.0);
}
