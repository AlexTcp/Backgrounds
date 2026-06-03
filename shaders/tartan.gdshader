shader_type canvas_item;

// Tartan Weave — crossing warp/weft colored bands (a plaid "sett") with an
// over-under thread shading, slowly shifting. Cheap (no noise).

uniform sampler2D gradient_palette : repeat_disable, filter_linear;
uniform float scale = 7.0;

const float ASPECT = 1.77778;

vec3 sett(float x){
	float f = fract(x);
	if(f < 0.30) return texture(gradient_palette, vec2(0.20, 0.5)).rgb;
	else if(f < 0.45) return texture(gradient_palette, vec2(0.92, 0.5)).rgb;
	else if(f < 0.72) return texture(gradient_palette, vec2(0.50, 0.5)).rgb;
	return texture(gradient_palette, vec2(0.72, 0.5)).rgb;
}

void fragment(){
	vec2 uvp = UV; uvp.x *= ASPECT;
	float t = TIME * 0.02;
	vec3 warp = sett(uvp.x * scale + t);
	vec3 weft = sett(uvp.y * scale + t);

	float over = mod(floor(uvp.x * scale * 4.0) + floor(uvp.y * scale * 4.0), 2.0);
	vec3 col = mix(warp, weft, 0.5) * (0.82 + 0.18 * over);

	float thread = (0.92 + 0.08 * sin(uvp.y * scale * 48.0)) * (0.92 + 0.08 * sin(uvp.x * scale * 48.0));
	COLOR = vec4(col * thread, 1.0);
}
