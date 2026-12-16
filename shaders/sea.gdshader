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
	vec2 p = pos.xz;
	float depth = pos.y - texture(atlas,(p+1282.)/2564.).r;
	float footprint = length(fwidth(p));
	float detail = 1.-smoothstep(.24,1.8,footprint);
	vec3 view = normalize(CAMERA_POSITION_WORLD-pos);
	float swell = ripples(p*vec2(.076,.14));
	float chop = ripples(p*vec2(.49,.81))*detail;
	float wave = swell*.66+chop*.34;
	float shoal = smoothstep(.3,13.,depth+wave*1.4);
	vec3 water = mix(vec3(.021,.628,.525),vec3(.009,.145,.347),shoal);
	water += vec3(.008,.076,.068)*wave;
	float grazing = pow(1.-clamp(view.y,0.,1.),3.);
	float swell_detail = 1.-smoothstep(2.,10.,footprint);
	float ribbon = smoothstep(.38,.84,swell)*swell_detail;
	vec3 sky = mix(vec3(.166,.529,.84),vec3(.61,.857,.94),ribbon);
	water = mix(water,sky,grazing*(.6+.07*swell));
	float brush = sin(.232*p.x+.71*p.y+swell*2.7+TIME*.54);
	float breaks = smoothstep(.71,.98,brush)*smoothstep(.27,.67,swell)*swell_detail;
	water += vec3(.23,.35,.32)*breaks;
	float crest = sin(p.y*1.79+sin(p.x*.51+TIME*.66)+TIME*1.52);
	float glint = smoothstep(.84,1.,crest)*smoothstep(.26,.69,wave)*detail;
	float rim = depth-.37-.16*sin(TIME*2.2+p.x*.17+p.y*.18)-wave*.19;
	float width = clamp(fwidth(depth)*.58,.065,1.);
	float foam = 1.-smoothstep(.02,.02+width,rim);
	float lace = 1.-smoothstep(.045,.045+width,abs(rim-.47-.13*swell));
	foam += lace*smoothstep(-.27,.38,wave)*.71;
	water = mix(water,vec3(.74,.99,1.),clamp(foam*(.85+.15*swell)+glint*.66,0.,1.));
	vec3 normal = normalize(vec3(wave*.086,1.,swell*.089+chop*.12));
	float spark = dot(reflect(-view,normal),sun_dir);
	float path = smoothstep(.934,.999,abs(spark));
	vec3 gleam = mix(vec3(.25,.51,.86),vec3(1.35,1.04,.61),day);
	ALBEDO = water*mix(vec3(.063,.145,.31),vec3(1.),day) + gleam*path*(.19+.81*smoothstep(.17,.72,wave));
}
