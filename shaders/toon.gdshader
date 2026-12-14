shader_type spatial;
render_mode specular_disabled;

uniform vec4 tint : source_color = vec4(1.);
uniform float glow = 0.;
uniform float rim = 0.;
uniform bool leaf = false;
uniform bool windows = false;
uniform float night = 0.;
varying vec3 world;
varying vec3 wn;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
	wn = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	if (leaf) {
		VERTEX *= 1.0 + 0.035*sin(dot(world, vec3(7.,11.,17.)));
		VERTEX.x += .026*sin(world.y*.87+world.x*.47+TIME*1.6);
	}
}
void fragment() {
	vec3 base = tint.rgb * COLOR.rgb;
	if (leaf) {
		float tex = sin(dot(world,vec3(3.,7.,-3.))) * sin(dot(world,vec3(4.,-2.,4.)));
		float l = smoothstep(.02,.22,wn.y + tex*.35);
		base *= mix(vec3(.52,.71,.86),vec3(1.25,1.16,.99),l);
		base += step(.73, tex)*l*vec3(.12,.14,.028);
	}
	vec3 emission = base*glow;
	if (rim > 0.) {
		float fill = smoothstep(-.32,.86,dot(NORMAL,normalize(vec3(-.54,.61,.78))));
		emission += base * rim * mix(vec3(.18,.33,.62),vec3(1.65,1.34,1.11),fill);
	}
	if (windows) {
		vec2 wall = vec2(world.x+world.z,world.y);
		vec2 cell = wall/vec2(2.35,3.7);
		vec2 pane = abs(fract(cell)-.5);
		float glass = step(pane.x,.422)*step(pane.y,.34)*(1.-step(.8,abs(wn.y)));
		float on = step(.6,fract(sin(dot(floor(cell),vec2(57.33,71.5)))*523.7));
		vec3 blue = mix(vec3(.025,.124,.19), vec3(.15,.48,.66), smoothstep(-.26,.5,reflect(-VIEW,NORMAL).y));
		base = mix(base,blue*(.8+.2*on),glass);
		emission = glass*night*on*mix(vec3(1.6,.72,.2),vec3(.2,.85,1.4),step(.5,fract(world.x*.05)));
	}
	ALBEDO = base;
	EMISSION = emission + rim * pow(1.-max(0.,dot(VIEW,NORMAL)),3.)*vec3(.43,.78,1.);
}
void light() {
	float d = dot(NORMAL,LIGHT);
	float band = .07 + .55*smoothstep(-.1,.075,d) + .31*smoothstep(.52,.65,d);
	DIFFUSE_LIGHT += ALBEDO * (LIGHT_COLOR/PI) * band * ATTENUATION;
}
