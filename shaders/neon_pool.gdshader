shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;
uniform vec3 glow_col = vec3(1.0, 0.2, 0.6);
void fragment() {
	vec2 q = (UV - vec2(0.5)) * 2.0;
	float r = length(q);
	float glow = exp(-r * r * 3.2) * (1.0 - smoothstep(0.65, 1.0, r));
	ALBEDO = glow_col;
	ALPHA = glow * 0.58;
}
