shader_type canvas_item;

// Synthwave Horizon — a neon perspective grid receding to a glowing horizon sun
// with scanline gaps. Palette-reskinnable (hot stop = sun + grid lines).

uniform sampler2D gradient_palette : repeat_disable, filter_linear;
uniform float speed : hint_range(0.0, 2.0) = 0.6;
uniform float grid_scale : hint_range(4.0, 40.0) = 16.0;
uniform float horizon : hint_range(0.3, 0.8) = 0.55;

const float ASPECT = 1.77778;

void fragment() {
	vec2 uv = UV;
	vec3 hot  = texture(gradient_palette, vec2(0.95, 0.5)).rgb;
	vec3 sky1 = texture(gradient_palette, vec2(0.05, 0.5)).rgb * 0.4;
	vec3 sky2 = texture(gradient_palette, vec2(0.50, 0.5)).rgb * 0.7;
	vec3 col;

	if (uv.y < horizon) {
		// Sky + setting sun with widening scanline gaps near the horizon.
		float skyt = uv.y / horizon;
		col = mix(sky2, sky1, skyt);
		vec2 d = uv - vec2(0.5, horizon - 0.08); d.x *= ASPECT;
		float sun = smoothstep(0.18, 0.16, length(d));
		float scan = step(0.5, fract(uv.y * 60.0));
		float gap = smoothstep(horizon - 0.25, horizon, uv.y);
		sun *= mix(1.0, scan, gap);
		col = mix(col, hot, sun);
	} else {
		// Perspective floor grid scrolling toward the viewer.
		float persp = (uv.y - horizon) / (1.0 - horizon); // 0 at horizon -> 1 bottom
		float z = 1.0 / max(persp, 0.001);
		float gx = abs(fract((uv.x - 0.5) * grid_scale * persp * 2.0) - 0.5);
		float gz = abs(fract(z * 0.5 + TIME * speed) - 0.5);
		float line = clamp(smoothstep(0.06, 0.0, gx) + smoothstep(0.06, 0.0, gz), 0.0, 1.0) * persp;
		vec3 floorc = texture(gradient_palette, vec2(0.1, 0.5)).rgb * 0.2;
		col = mix(floorc, hot, line);
	}
	COLOR = vec4(col, 1.0);
}
