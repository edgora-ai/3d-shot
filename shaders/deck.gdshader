shader_type spatial;
render_mode specular_disabled;
varying vec2 local;

void vertex() {
	local = VERTEX.xz;
}

float stripe(float x, float width) {
	return 1.0 - smoothstep(width, width + max(fwidth(x), .009), abs(x));
}

void fragment() {
	float r = length(local);
	vec2 tile = abs(mod(local+2.,4.)-2.);
	float seam = stripe(min(tile.x,tile.y), .023);
	vec3 blue = vec3(.06,.78,.92);
	vec3 warm = vec3(1.,.24,.075);
	vec3 hue = mix(warm, blue, smoothstep(-1.,1.,local.y));
	vec3 floor_col = mix(vec3(.052,.093,.155),vec3(.112,.181,.243),smoothstep(2.,18.,r));
	float band = stripe(r-4.,.055) + stripe(r-4.45,.025) + stripe(r-20.9,.085);
	float arc = atan(local.y,local.x);
	band += stripe(r-19.8,.27) * smoothstep(.78,.88,cos(arc*64.));
	band += stripe(r-12.,.032) * smoothstep(.3,.4,cos(arc*8.));
	band += stripe(abs(local.x)-3.45,.025)*smoothstep(7.,9.,abs(local.y))*(1.-smoothstep(16.,17.,r));
	float crest = stripe(abs(local.x)+.64*abs(local.y)-1.42,.083);
	crest += stripe(abs(local.x)-.63*abs(local.y),.053)*(1.-smoothstep(1.,1.1,r));
	ALBEDO = floor_col*(1.-seam*.56) + hue*band*.33 + vec3(.67,.48,.22)*crest;
	EMISSION = hue*band*.77 + vec3(.91,.69,.31)*crest*.92;
	EMISSION += hue*.10*stripe(r-mod(TIME*4.,26.),.21);
}
