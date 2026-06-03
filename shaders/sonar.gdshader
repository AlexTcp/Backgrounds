shader_type canvas_item;

// Sonar Sweep — each click (shocks[]) drops a sonar origin whose beam rotates;
// the trailing beam lights hashed blips as it passes them, over a dark scope.

uniform sampler2D gradient_palette : repeat_disable, filter_linear;
uniform vec4 shocks[8];
uniform float sweep_speed = 1.5;

const float ASPECT = 1.77778;

float hash21(highp vec2 p){ p=fract(p*vec2(123.34,345.45)); p+=dot(p,p+34.345); return fract(p.x*p.y); }

void fragment(){
	vec2 uvp = UV; uvp.x *= ASPECT;
	vec3 col = texture(gradient_palette, vec2(0.0, 0.5)).rgb * 0.08;
	vec3 beamc = texture(gradient_palette, vec2(0.9, 0.5)).rgb;

	for(int i = 0; i < 8; i++){
		vec4 s = shocks[i];
		if(s.w < 0.5) continue;
		vec2 sp = s.xy; sp.x *= ASPECT;
		vec2 d = uvp - sp;
		float r = length(d);
		float ang = atan(d.y, d.x);
		float sweep = mod(s.z * sweep_speed, 1.0) * 2.0 * PI - PI;
		float da = mod(sweep - ang + PI * 3.0, 2.0 * PI) - PI; // signed angle behind beam

		float beam = smoothstep(1.2, 0.0, da) * step(0.0, da) * smoothstep(0.7, 0.0, r);
		col += beamc * beam * 0.5;
		col += beamc * 0.04 * smoothstep(0.012, 0.0, abs(fract(r * 6.0) - 0.5) * 0.1); // range rings

		// blips: hashed cells flare when the beam crosses their angle
		vec2 g = uvp * 30.0; vec2 ip = floor(g), fp = fract(g);
		float h = hash21(ip + float(i));
		float blip = step(0.97, h) * smoothstep(0.2, 0.0, length(fp - 0.5));
		col += beamc * blip * smoothstep(0.3, 0.0, abs(da)) * smoothstep(0.7, 0.0, r);
	}
	COLOR = vec4(col, 1.0);
}
