shader_type canvas_item;

// Velocity Wind Streaks — the field smears into directional motion-blur along the
// cursor's movement vector (mouse_vel); fast moves streak, idle settles.

uniform sampler2D gradient_palette : repeat_disable, filter_linear;
uniform vec2 mouse_vel = vec2(0.0);
uniform float streak_strength = 0.5;

const float ASPECT = 1.77778;

float hash21(highp vec2 p){ p=fract(p*vec2(123.34,345.45)); p+=dot(p,p+34.345); return fract(p.x*p.y); }
float vnoise(vec2 p){ vec2 i=floor(p),f=fract(p); vec2 u=f*f*(3.0-2.0*f);
	return mix(mix(hash21(i),hash21(i+vec2(1,0)),u.x),mix(hash21(i+vec2(0,1)),hash21(i+vec2(1,1)),u.x),u.y); }
float fbm(vec2 p){ float v=0.0,a=0.5; for(int i=0;i<4;i++){v+=a*vnoise(p);p*=2.0;a*=0.5;} return v; }

void fragment(){
	vec2 uv = UV;
	float speed = length(mouse_vel);
	vec2 dir = speed > 1e-4 ? mouse_vel / speed : vec2(1.0, 0.0);
	float streak = clamp(speed * streak_strength, 0.0, 0.15);

	float acc = 0.0;
	for(int i = 0; i < 6; i++){
		float k = float(i) / 5.0 - 0.5;
		vec2 sp = uv - dir * streak * k;
		sp.x *= ASPECT;
		acc += fbm(sp * 3.0 + vec2(TIME * 0.05));
	}
	acc /= 6.0;

	float lineCoord = dot(uv * vec2(ASPECT, 1.0), vec2(-dir.y, dir.x)) * 60.0;
	float lineFac = mix(1.0, 0.85 + 0.15 * sin(lineCoord), smoothstep(0.0, 0.01, streak));
	float t = clamp(acc * lineFac, 0.0, 1.0);
	COLOR = vec4(texture(gradient_palette, vec2(t, 0.5)).rgb, 1.0);
}
