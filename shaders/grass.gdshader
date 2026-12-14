shader_type spatial;
render_mode cull_disabled, specular_disabled;
uniform sampler2D atlas : filter_linear, repeat_disable;
uniform bool flowers = false;
varying vec3 shade;

void vertex() {
	vec2 cell = MODEL_MATRIX[3].xz;
	float span = flowers ? 69. : 86.;
	vec2 pos = mod(cell - CAMERA_POSITION_WORLD.xz + span*.5,span)-span*.5 + CAMERA_POSITION_WORLD.xz;
	vec2 h = textureLod(atlas,(pos+1282.)/2564.,0.).rg;
	vec2 town = abs(pos-vec2(320.,-210.));
	float range_xz = distance(pos,CAMERA_POSITION_WORLD.xz);
	float fade = smoothstep(.7,2.85,range_xz) * (1.-smoothstep(span*.34,span*.50,range_xz));
	float size = smoothstep(7.35,9.5,h.g) * smoothstep(5.,8.,h.r) * (1.-smoothstep(101.,115.,h.r)) * fade;
	if (max(town.x,town.y)<225.) {size = 0.;}
	float patch = .5+.28*sin(pos.x*.39+pos.y*.47)+.22*sin(pos.y*.78+pos.x*.083);
	float wave = sin(pos.x*.52+pos.y*.29-TIME*2.77)+.4*sin(pos.x*1.4+pos.y*.59-TIME*4.31);
	float tip = UV.y;
	vec3 local = VERTEX * size * (.68+patch*.57);
	local.x += tip*tip*(.07*wave+.082)*size;
	local.z += tip*tip*.038*sin(TIME*2.+cell.y)*size;
	VERTEX = local + vec3(pos.x-cell.x,h.r-.075,pos.y-cell.y);
	NORMAL = vec3(.05,1.,.08);
	vec3 base = mix(vec3(.074,.26,.064),vec3(.25,.46,.061),patch);
	vec3 light = mix(vec3(.38,.66,.074),vec3(.77,.88,.21),patch);
	if (distance(pos,vec2(-420.,197.))<294. || distance(pos,vec2(620.,535.))<362.) {
		base = vec3(.39,.19,.048);
		light = vec3(.95,.60,.11);
	}
	shade = mix(base,light,tip);
	if (flowers && tip>.86) {
		shade = COLOR.rgb;
	}
}
void fragment() {
	ALBEDO = shade;
	if (flowers && UV.y>.86) {EMISSION = shade*.33;}
}
void light() {
	DIFFUSE_LIGHT += ALBEDO*LIGHT_COLOR/PI*ATTENUATION*.82;
}
