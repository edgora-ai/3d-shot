shader_type spatial;
render_mode cull_disabled, specular_disabled;
uniform sampler2D atlas : filter_linear, repeat_disable;
uniform sampler2D shade_map : filter_linear_mipmap, repeat_disable;
uniform bool flowers = false;
uniform float span = 86.;
uniform float near_fade = .7;
varying vec3 shade;

void vertex() {
	vec2 pos = MODEL_MATRIX[3].xz;
	vec2 h = textureLod(atlas,(pos+1282.)/2564.,0.).rg;
	vec2 town = abs(pos-vec2(320.,-210.));
	float range = distance(vec3(pos.x,h.r,pos.y),CAMERA_POSITION_WORLD);
	float fade = smoothstep(near_fade,near_fade+2.15,distance(pos,CAMERA_POSITION_WORLD.xz)) * (1.-smoothstep(span*.34,span*.50,range));
	float size = smoothstep(7.35,9.5,h.g) * smoothstep(5.,8.,h.r) * (1.-smoothstep(101.,115.,h.r)) * fade;
	if (max(town.x,town.y)<225.) {size = 0.;}
	float patch = .5+.28*sin(pos.x*.39+pos.y*.47)+.22*sin(pos.y*.78+pos.x*.083);
	float breeze = sin(pos.x*.38+pos.y*.21-TIME*2.28);
	float wave = breeze+.4*sin(pos.x*1.4+pos.y*.59-TIME*4.31);
	float tip = UV.y;
	vec3 local = VERTEX * size * (.68+patch*.57);
	vec2 gust = vec2(.07*wave+.082,.038*sin(TIME*2.+pos.y));
	local.xz += gust * mat2(MODEL_MATRIX[0].xz, MODEL_MATRIX[2].xz) * (tip*tip*size);
	VERTEX = local + vec3(0.,h.r-.075,0.);
	NORMAL = vec3(.05,1.,.08);
	vec3 base = mix(vec3(.021,.132,.086),vec3(.126,.316,.052),patch);
	vec3 light = mix(vec3(.156,.492,.163),vec3(.72,.778,.21),patch);
	if (distance(pos,vec2(-420.,197.))<294. || distance(pos,vec2(620.,535.))<362.) {
		base = vec3(.39,.19,.048);
		light = vec3(.95,.60,.11);
	}
	float canopy = textureLod(shade_map,(pos+1281.)/2562.,0.).r;
	shade = mix(base,light,tip)*(.89+.23*smoothstep(.32,.98,breeze)) * mix(vec3(1.),vec3(.42,.56,.72),canopy);
	if (flowers && tip>.86) {
		shade = COLOR.rgb*(.85-.32*canopy);
	}
}
void fragment() {
	ALBEDO = shade;
	if (flowers && UV.y>.86) {EMISSION = shade*.21;}
}
void light() {
	DIFFUSE_LIGHT += ALBEDO*LIGHT_COLOR/PI*ATTENUATION*.82;
}
