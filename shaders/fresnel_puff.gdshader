shader_type spatial;
render_mode unshaded, depth_draw_never;
uniform vec3 tint : source_color = vec3(0.92, 0.94, 0.96);
uniform float power_k = 2.0;
uniform float alpha_mul = 0.42;
void fragment() {
	float ndv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	ALBEDO = tint;
	ALPHA = pow(ndv, power_k) * alpha_mul;
}
