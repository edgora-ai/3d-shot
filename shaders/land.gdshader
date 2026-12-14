shader_type spatial;
render_mode specular_disabled;
uniform float night = 0.;
varying vec3 pos;
varying vec3 norm;
float hash(vec2 p) {
	vec3 q = fract(p.xyx*vec3(.11369,.13787,.10991));
	q += dot(q,q.yzx+19.19);
	return fract((q.x+q.y)*q.z);
}
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f*f*(3.-2.*f);
	return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+1.),f.x),f.y);
}
void vertex() {
	pos = VERTEX;
	norm = NORMAL;
}
void fragment() {
	vec2 p = pos.xz;
	float small = noise(p*1.25);
	float patch = .54*noise(p*.061)+.29*noise(p*.24)+.17*small;
	float light = noise(p*.012+vec2(TIME*.009,0.));
	float sun = .71+.29*smoothstep(.34,.50,light);
	float dry = smoothstep(.51,.65,patch+.21*(light-.5));
	vec3 meadow = mix(vec3(.089,.318,.102),vec3(.41,.65,.105),patch*.98+.15*light);
	meadow = mix(meadow,vec3(.61,.73,.148),dry*.64);
	float autumn = 1.-smoothstep(190.,382.,length(p-vec2(-420.,197.))+patch*56.);
	meadow = mix(meadow,mix(vec3(.47,.24,.063),vec3(.84,.59,.158),patch),autumn);
	float mesa = 1.-smoothstep(260.,447.,length(p-vec2(620.,535.))+patch*80.);
	meadow = mix(meadow,vec3(.79,.36,.16)*(.66+patch*.6),mesa);
	float face = norm.y + patch*.11;
	vec3 cliff = mix(vec3(.112,.155,.20),vec3(.35,.39,.40),smoothstep(.42,.59,patch));
	cliff = mix(cliff,vec3(.42,.18,.12),mesa);
	vec3 base = mix(cliff,meadow,smoothstep(.82,.9,face));
	base = mix(base,vec3(.9,.794,.46),1.-smoothstep(5.,8.,pos.y+patch*2.));
	float snow = smoothstep(102.,129.,pos.y + (patch-.5)*35. + min(0.,norm.y-.87)*160.);
	base = mix(base,vec3(.74,.84,.94)*(.89+patch*.23),snow);
	float dist = abs(UV.x);
	float arc = UV.y;
	float street = 0.;
	float block = 0.;
	vec2 city = p-vec2(320.,-210.);
	if (max(abs(city.x),abs(city.y)) < 225.) {
		vec2 axis = abs(mod(city+45.,90.)-45.);
		dist = min(axis.x,axis.y);
		block = max(axis.x,axis.y);
		arc = axis.x<axis.y ? city.y : city.x;
		street = 1.;
		base = vec3(.42,.46,.48)*(.89+small*.18);
	}
	float width = 6.6+street*3.;
	if ((UV2.x<16. || street>.5) && dist<width+2.8) {
		float aa = clamp(fwidth(dist),.017,.8);
		vec3 lane = vec3(.103,.139,.176)*(.89+small*.2);
		float center = (1.-smoothstep(.10,.10+aa,dist))*step(.51,fract(arc/7.));
		float edge = 1.-smoothstep(.11,.11+aa,abs(dist-width+.6));
		lane = mix(lane,vec3(.96,.72,.23),center);
		lane = mix(lane,vec3(.87,.92,.96),edge);
		if (street>.5) {
			lane = mix(vec3(.109,.139,.17),lane,smoothstep(9.,9.8,block));
			float crossing = smoothstep(10.,10.14,block)*(1.-smoothstep(12.7,12.87,block));
			lane = mix(lane,vec3(.69,.72,.76),crossing*step(.39,fract(dist*.66)));
			lane += vec3(.038,.046,.058)*smoothstep(2.,9.,dist)*patch;
		}
		base = mix(base,vec3(.52,.444,.31),1.-smoothstep(width+.45,width+1.85,dist+patch*1.15));
		base = mix(base,lane,1.-smoothstep(width-.02,width+aa,dist));
	}
	if (street>.5 && night>0.) {
		vec2 lamp = vec2(dist,block)-vec2(11.5);
		float pool = 1./(1.+.043*dot(lamp,lamp));
		float spill = (1.-smoothstep(.0,9.,abs(dist-9.8))) * (1.-smoothstep(5.,19.,abs(block-25.)));
		vec2 district = floor(city/90.+.5);
		vec3 neon = mix(vec3(.25,.019,.078),vec3(.016,.19,.27),mod(district.x+district.y,2.));
		float sheen = noise(vec2(dist*1.56,arc*.21));
		EMISSION = night * (base*.06 + pool*vec3(.24,.136,.054) + neon*spill*(.16+.76*sheen));
	}
	ALBEDO = base*sun;
}
void light() {
	float d = dot(NORMAL,LIGHT);
	float band = .12+.49*smoothstep(-.12,.13,d)+.32*smoothstep(.37,.82,d);
	DIFFUSE_LIGHT += ALBEDO * (LIGHT_COLOR/PI) * band * ATTENUATION;
}
