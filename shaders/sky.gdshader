shader_type sky;
render_mode use_debanding;

uniform vec3 sun_dir = vec3(0.4,0.4,-0.73);
uniform float day = 1.0;
uniform float dusk = 0.2;

float hash(vec2 p) {
	vec3 p3 = fract(p.xyx * vec3(.1031,.11369,.13787));
	p3 += dot(p3, p3.yzx + 19.19);
	return fract((p3.x + p3.y) * p3.z);
}
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f*f*(3.0-2.0*f);
	return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+1.0),f.x),f.y);
}
float bank(vec2 p) {
	float n = 0.0;
	float a = .53;
	for (int i=0;i<5;i++) {
		n += a * noise(p);
		p = mat2(vec2(1.87,0.77),vec2(-.77,1.87))*p;
		a *= 0.5;
	}
	return n;
}
void sky() {
	vec3 d = EYEDIR;
	float y = max(0.0,d.y);
	float s = clamp(dot(d, sun_dir),0.0,1.0);
	vec3 horizon = mix(vec3(.055,.09,.22),vec3(.74,.94,1.09),day);
	horizon = mix(horizon, vec3(1.5,.52,.23), dusk*(.38+.62*s));
	vec3 top = mix(vec3(.003,.008,.043),vec3(.012,.27,.68),day);
	top = mix(top, vec3(.16,.13,.38),dusk*.8);
	vec3 col = mix(horizon,top,1.0-exp(-y*4.2));
	col += vec3(1.35,.69,.24)*pow(s,9.0)*(.21+dusk*.7);
	col += vec3(1.4,1.15,.67)*(pow(s,220.)*.94+smoothstep(.99914,.99931,s)*4.);
	float moon = max(dot(d, -sun_dir),0.);
	col += vec3(.65,.89,1.5)*(pow(moon,149.)*.26 + smoothstep(.99943,.99946,moon)*1.5);
	if (d.y > 0.0) {
		vec2 plane = d.xz/(y+.055);
		vec2 star = d.xz/(y+1.0)*365.0;
		col += (1.0-day)*smoothstep(.06,.4,y)*step(.994,hash(floor(star)))*(1.0-smoothstep(.03,.25,length(fract(star)-.5)));
		vec2 p = plane * vec2(1.13,1.55) + vec2(TIME*.009,2.1);
		float far_wisp = bank(plane*vec2(.65,3.0) - TIME*.006);
		col += (0.025+.21*day)*smoothstep(.54,.73,far_wisp)*smoothstep(.02,.28,y);
		float n = bank(p);
		float shadow = bank(p*.98 + vec2(-.07,.065));
		float clouds = smoothstep(.508,.532,n)*smoothstep(.018,.22,y);
		vec3 shade = mix(vec3(.46,.71,.89),vec3(.63,.39,.47),dusk);
		vec3 white = mix(vec3(1.25,1.26,1.18),vec3(1.8,.84,.42),dusk);
		vec3 cloud = mix(shade,white,.25+.58*smoothstep(.48,.55,shadow)+.23*smoothstep(.60,.62,n));
		cloud += vec3(.35,.31,.21)*smoothstep(.528,.56,n)*(1.-smoothstep(.555,.60,n));
		col = mix(col,cloud*mix(vec3(.065,.09,.18),vec3(1.),day),clouds*.94);
	}
	COLOR = col;
}
