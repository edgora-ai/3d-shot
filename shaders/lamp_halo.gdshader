shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;
varying float v_y;
void vertex() {
	v_y = clamp(VERTEX.y / 6.2 + 0.5, 0.0, 1.0);
}
void fragment() {
	float fres = pow(abs(dot(normalize(NORMAL), normalize(VIEW))), 2.1);
	float vert = smoothstep(0.0, 0.58, v_y) * (1.0 - smoothstep(0.92, 1.0, v_y));
	ALBEDO = vec3(1.0, 0.86, 0.56);
	ALPHA = fres * vert * 0.24;
}
