shader_type spatial;
render_mode cull_front, unshaded;
void vertex() {
	vec3 n = normalize(MODELVIEW_NORMAL_MATRIX * NORMAL);
	vec4 p = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	float dist = abs(p.z);
	float fade = 1.0 - smoothstep(14.0, 48.0, dist);
	p.xyz += n * min(0.0026, 0.00048 * dist) * fade;
	POSITION = PROJECTION_MATRIX * p;
}
void fragment() {
	ALBEDO = vec3(0.065, 0.075, 0.145);
}
