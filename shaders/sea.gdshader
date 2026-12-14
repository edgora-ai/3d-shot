shader_type spatial;
render_mode unshaded, cull_disabled;
uniform sampler2D atlas : filter_linear, repeat_disable;
uniform float day = 1.;
uniform vec3 sun_dir;
varying vec3 pos;
float ripples(vec2 p) {
	return sin(p.x+sin(p.y*.75+TIME*1.6)+TIME)*sin(p.y*2.6+sin(p.x*2.-TIME*.7)+TIME*.67);
}
void vertex() {
	pos = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}
void fragment() {
	float depth = pos.y - texture(atlas,(pos.xz+1282.)/2564.).r;
	vec3 view = normalize(CAMERA_POSITION_WORLD-pos);
	vec2 p = pos.xz;
	float n = ripples(p*.64)+.33*ripples(p*1.8);
	vec3 water = mix(vec3(.027,.69,.63),vec3(.012,.26,.46),smoothstep(.1,12.,depth+n));
	water = mix(water,vec3(.44,.89,.98),pow(1.-max(view.y,0.),4.)*.68);
	float foam = .46+.24*sin(TIME*2.2+p.x*.17+p.y*.18)+n*.21;
	float wave = smoothstep(.89,.96,n)*.55;
	float spark = dot(reflect(-view,normalize(vec3(n*.04,1.,n*.13))),sun_dir);
	water += vec3(1.6,1.3,.95)*smoothstep(.978,.999,spark);
	water = mix(water,vec3(.83,1.,1.08),max(wave,1.-smoothstep(foam,foam+.14,depth)));
	ALBEDO = water * mix(vec3(.09,.17,.33),vec3(1.),day);
}
