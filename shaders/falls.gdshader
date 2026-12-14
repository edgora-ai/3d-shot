shader_type spatial;
render_mode specular_disabled;
varying vec3 pos;
void vertex() {
	pos = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	VERTEX.x += sin(pos.y*.19+TIME*2.)*.076;
	VERTEX.z += .037*cos(pos.y*.21+TIME*2.2);
}
void fragment() {
	float u = pos.x*.63+pos.z*.42;
	float t = sin(u*16.+sin(pos.y*.09+TIME*2.8))*.4 + .6*sin(pos.y*.47+12.*TIME+sin(7.*u)*3.);
	float white = smoothstep(.39,.51,t);
	vec3 color = mix(vec3(.08,.6,.83),vec3(.87,1.,1.),white*.9);
	ALBEDO = color;
	EMISSION = color*.35;
}
