shader_type spatial;
render_mode unshaded, cull_disabled;
uniform sampler2D atlas : filter_linear, repeat_disable;
uniform float atlas_half = 4164.0;
uniform float atlas_span = 8328.0;
uniform float day = 1.;
void vertex() {
	vec3 seed = MODEL_MATRIX[3].xyz;
	vec3 flow = vec3(TIME*.84,.41*sin(seed.z+TIME*.86),sin(TIME*.52+seed.x)*1.7);
	vec3 box = vec3(35.,12.,35.);
	vec3 rel = mod(seed + flow - CAMERA_POSITION_WORLD,box) - box*.5;
	vec3 p = rel + CAMERA_POSITION_WORLD;
	float h = textureLod(atlas,(p.xz+atlas_half)/atlas_span,0.).r;
	float size = (1.-smoothstep(12.,17.,length(rel.xz)))*smoothstep(2.,4.,length(rel));
	size *= smoothstep(.25,1.,p.y-h)*(1.-smoothstep(4.,8.,p.y-h));
	size *= .032+.025*(1.-day)+.008*sin(TIME*3.+seed.z);
	VERTEX = VERTEX*size + p-seed;
}
void fragment() {
	ALBEDO = mix(vec3(.45,2.3,1.65),vec3(1.5,1.38,.7),day);
}
