shader_type spatial;
render_mode specular_disabled;

uniform vec4 tint : source_color = vec4(1.);
uniform float glow = 0.;
uniform float rim = 0.;
uniform bool leaf = false;
uniform bool lacquer = false;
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
		float fine = 1.-smoothstep(.12,.56,length(fwidth(world)));
		float lit = smoothstep(-.04,.26,wn.y + tex*.31*fine);
		base *= mix(vec3(.42,.61,.82),vec3(1.22,1.14,.96),lit);
		base += smoothstep(.6,.88,tex)*lit*vec3(.14,.15,.037)*fine;
	}
	vec3 emission = base*(glow*COLOR.a);
	if (rim > 0.) {
		float fill = smoothstep(-.32,.86,dot(NORMAL,normalize(vec3(-.54,.61,.78))));
		emission += base * rim * mix(vec3(.18,.33,.62),vec3(1.65,1.34,1.11),fill);
	}
	if (lacquer) {
		vec3 reflected = (INV_VIEW_MATRIX * vec4(reflect(-VIEW,NORMAL),0.)).xyz;
		float sky = smoothstep(.04,.37,reflected.y);
		float strip = 1.-smoothstep(.018,.092,abs(reflected.y-.22));
		float edge = pow(1.-max(0.,dot(VIEW,NORMAL)),3.);
		base *= .76+.31*sky;
		emission += vec3(.51,.81,1.)*(.16*sky*edge+.21*strip)*(.35+.65*edge);
	}
	if (windows) {
		vec2 wall = vec2(world.x+world.z,world.y);
		vec2 cell = wall/vec2(2.35,3.7);
		vec2 pane = abs(fract(cell)-.5);
		vec2 pixel = max(fwidth(cell),vec2(.003));
		vec2 frame = vec2(.422,.34);
		vec2 mask = 1.-smoothstep(frame-pixel*.5,frame+pixel*.5,pane);
		mask = mix(mask,frame*2.,smoothstep(vec2(.18),vec2(.73),pixel));
		float glass = mask.x*mask.y*(1.-step(.8,abs(wn.y)));
		float seed = fract(sin(dot(floor(cell),vec2(57.33,71.5)))*523.7);
		float distant = smoothstep(.17,.87,max(pixel.x,pixel.y));
		float on = mix(step(.6,seed)*(.62+.38*seed),.37,distant);
		float sky = (INV_VIEW_MATRIX * vec4(reflect(-VIEW,NORMAL),0.)).y;
		vec3 blue = mix(vec3(.021,.065,.14),vec3(.173,.452,.644),smoothstep(-.28,.47,sky));
		float louver = 1.-smoothstep(.02,.11,abs(fract(cell.y)-.31));
		base = mix(base,blue*(.83+.17*on),glass);
		float cool = step(.5,fract(floor(cell.x)*.12));
		vec3 light = mix(vec3(1.53,.682,.21),vec3(.16,.782,1.28),mix(cool,.5,distant));
		emission = glass*night*on*light*(1.-.31*louver*(1.-distant));
	}
	ALBEDO = base;
	EMISSION = emission + rim * pow(1.-max(0.,dot(VIEW,NORMAL)),3.)*vec3(.43,.78,1.);
}
void light() {
	float d = dot(NORMAL,LIGHT);
	float band = .07 + .55*smoothstep(-.1,.075,d) + .31*smoothstep(.52,.65,d);
	DIFFUSE_LIGHT += ALBEDO * (LIGHT_COLOR/PI) * band * ATTENUATION;
}
