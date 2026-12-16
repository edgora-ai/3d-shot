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
	for (int i=0;i<4;i++) {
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
	vec3 horizon = mix(vec3(.043,.078,.205),vec3(.76,.88,.94),day);
	horizon = mix(horizon, vec3(1.3,.49,.21), dusk*(.38+.62*s));
	vec3 top = mix(vec3(.004,.008,.046),vec3(.014,.183,.565),day);
	top = mix(top, vec3(.16,.13,.38),dusk*.8);
	vec3 col = mix(horizon,top,1.0-exp(-y*4.65));
	col += vec3(1.35,.69,.24)*pow(s,9.0)*(.21+dusk*.7);
	col += vec3(1.4,1.15,.67)*(pow(s,220.)*.94+smoothstep(.99914,.99931,s)*4.);
	float moon = max(dot(d, -sun_dir),0.);
	col += vec3(.65,.89,1.5)*(pow(moon,149.)*.26 + smoothstep(.99943,.99946,moon)*1.5);
	if (d.y > 0.0) {
		vec2 plane = d.xz/(y+.055);
		vec2 star = d.xz/(y+1.0)*365.0;
		col += (1.0-day)*smoothstep(.06,.4,y)*step(.994,hash(floor(star)))*(1.0-smoothstep(.03,.25,length(fract(star)-.5)));
		vec2 p = plane * vec2(1.13,1.55) + vec2(TIME*.009,2.1);
		vec2 streak = plane*vec2(.66,3.2) - TIME*.006;
		float far_wisp = .7*noise(streak)+.3*noise(streak*2.17);
		col += (.021+.146*day)*smoothstep(.52,.79,far_wisp)*smoothstep(.02,.28,y);
		float n = bank(p);
		float shadow = bank(p - sun_dir.xz*.19 + vec2(.03,.04));
		float edge = clamp(fwidth(n)*.57,.006,.056);
		float clouds = smoothstep(.512-edge,.512+edge,n)*smoothstep(.036,.185,y);
		vec3 shade = mix(vec3(.283,.48,.756),vec3(.41,.208,.32),dusk);
		vec3 white = mix(vec3(1.01,.996,.91),vec3(1.59,.71,.38),dusk);
		float silver = 1.-smoothstep(.51,.565,n);
		float billow = smoothstep(-.058,.085,n-shadow);
		vec3 cloud = mix(shade,white,.17+.59*billow+.24*smoothstep(.54,.66,n));
		cloud += vec3(.39,.31,.18)*silver*(.5+.5*s)*(.45+.55*billow);
		col = mix(col,cloud*mix(vec3(.065,.09,.18),vec3(1.),day),clouds*.94);
	}
	COLOR = col;
}
