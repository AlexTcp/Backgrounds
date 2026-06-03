shader_type canvas_item;

// Falling Sand — SIM pass. A read-neighbors cellular automaton: each cell decides
// its next filled/empty state from the cells above/below (+ diagonals, randomized
// to break symmetry). Held click pours grains at the cursor. Approximate (single
// pass per frame, mass not perfectly conserved) but reads as falling/piling sand.

uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_nearest;
uniform vec2 tex_size = vec2(640.0, 360.0);
uniform vec2 mouse = vec2(0.5);
uniform float held = 0.0;

float at(vec2 uv){ return step(0.5, texture(screen_tex, uv).r); }
float hash21(highp vec2 p){ p=fract(p*vec2(123.34,345.45)); p+=dot(p,p+34.345); return fract(p.x*p.y); }

void fragment(){
	vec2 uv = SCREEN_UV;
	vec2 px = 1.0 / tex_size;

	float me     = at(uv);
	float below  = at(uv + vec2(0.0, px.y));
	float above  = at(uv - vec2(0.0, px.y));
	float belowL = at(uv + vec2(-px.x, px.y));
	float belowR = at(uv + vec2(px.x, px.y));
	float aboveL = at(uv + vec2(-px.x, -px.y));
	float aboveR = at(uv + vec2(px.x, -px.y));

	float rnd = hash21(floor(uv * tex_size) + floor(TIME * 30.0));
	float next = me;

	if(me > 0.5){
		if(below < 0.5) next = 0.0;                  // fall straight down
		else if(belowL < 0.5 && rnd < 0.5) next = 0.0; // topple left
		else if(belowR < 0.5 && rnd >= 0.5) next = 0.0;// topple right
		else next = 1.0;
	} else {
		if(above > 0.5) next = 1.0;                  // grain falls into me
		else if(aboveL > 0.5 && rnd >= 0.5) next = 1.0;
		else if(aboveR > 0.5 && rnd < 0.5) next = 1.0;
		else next = 0.0;
	}

	if(uv.y > 1.0 - px.y) next = max(next, me);      // floor holds

	float aspect = tex_size.x / tex_size.y;
	float d = length((uv - mouse) * vec2(aspect, 1.0));
	if(held > 0.5 && d < 0.02) next = 1.0;           // pour at cursor

	COLOR = vec4(vec3(next), 1.0);
}
