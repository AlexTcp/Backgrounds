shader_type canvas_item;

// Time-of-Day Sky — reads the real clock (day_frac 0..1 = fraction of the day,
// fed by the manager) and renders the matching sky mood with a sun/moon arc.

uniform sampler2D gradient_palette : repeat_disable, filter_linear;
uniform float day_frac = 0.5;

const float ASPECT = 1.77778;

float hash21(highp vec2 p){ p=fract(p*vec2(123.34,345.45)); p+=dot(p,p+34.345); return fract(p.x*p.y); }

void fragment(){
	vec2 uv = UV;
	vec2 uvp = uv; uvp.x *= ASPECT;

	// Sun height: above horizon between ~6am (0.25) and ~6pm (0.75).
	float sunH = sin((day_frac - 0.25) * 2.0 * PI);
	float daylight = clamp(sunH * 1.2 + 0.2, 0.0, 1.0);

	vec3 dayTop = texture(gradient_palette, vec2(0.35, 0.5)).rgb;
	vec3 dayBot = texture(gradient_palette, vec2(0.85, 0.5)).rgb;
	vec3 night = texture(gradient_palette, vec2(0.03, 0.5)).rgb * 0.35;
	vec3 sky = mix(night, mix(dayTop, dayBot, uv.y), daylight);

	// Day body (sun) arcs across the daytime portion.
	float pd = clamp((day_frac - 0.25) / 0.5, 0.0, 1.0);
	vec2 sunPos = vec2(pd * ASPECT, 0.85 - 0.7 * sin(pd * PI));
	float sd = length(uvp - sunPos);
	vec3 sunCol = texture(gradient_palette, vec2(0.97, 0.5)).rgb;
	float sun = smoothstep(0.07, 0.05, sd) * daylight;

	// Night body (moon) arcs on the opposite half + stars.
	float pn = clamp((fract(day_frac + 0.5) - 0.25) / 0.5, 0.0, 1.0);
	vec2 moonPos = vec2(pn * ASPECT, 0.85 - 0.7 * sin(pn * PI));
	float md = length(uvp - moonPos);
	float moon = smoothstep(0.06, 0.045, md) * (1.0 - daylight);
	vec3 moonCol = vec3(0.85, 0.86, 0.90);

	float stars = 0.0;
	vec2 g = uvp * 80.0; vec2 ip = floor(g), fp = fract(g);
	if(hash21(ip) > 0.985) stars = smoothstep(0.12, 0.0, length(fp - 0.5)) * (1.0 - daylight);

	vec3 col = sky + vec3(stars);
	col = mix(col, sunCol, sun);
	col = mix(col, moonCol, moon);
	COLOR = vec4(col, 1.0);
}
