shader_type spatial;
render_mode cull_front, unshaded;
void vertex() {
	vec3 n = normalize(MODELVIEW_NORMAL_MATRIX * NORMAL);
	vec4 p = MODELVIEW_MATRIX * vec4(VERTEX,1.0);
	p.xyz += n * min(.010, .00145 * abs(p.z));
	POSITION = PROJECTION_MATRIX * p;
}
void fragment() {
	ALBEDO = vec3(.011,.014,.037);
}
