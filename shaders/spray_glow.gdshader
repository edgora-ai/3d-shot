shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_add;
uniform vec3 tint = vec3(0.55, 0.94, 1.0);
uniform float opacity = 0.34;
void fragment() {
	float f = pow(max(0.0, abs(dot(NORMAL, VIEW))), 1.8);
	ALBEDO = tint;
	ALPHA = f * opacity;
}
