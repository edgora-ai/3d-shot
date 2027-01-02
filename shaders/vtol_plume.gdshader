shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_add;
varying float h;
void vertex() {
	h = clamp(VERTEX.y + 0.5, 0.0, 1.0);
}
void fragment() {
	float ndv = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float core = pow(ndv, 2.2);
	float shell = pow(ndv, 0.85);
	float flicker = 0.82 + 0.18 * sin(h * 22.0 - TIME * 34.0);
	float len_fade = smoothstep(0.0, 0.28, h) * (1.0 - smoothstep(0.35, 1.0, h));
	vec3 outer_col = vec3(0.12, 0.68, 1.0);
	vec3 inner_col = vec3(0.76, 0.97, 1.0);
	vec3 col = mix(outer_col, inner_col, core * smoothstep(0.15, 0.85, h));
	ALBEDO = col * (1.25 * flicker);
	ALPHA = len_fade * (0.20 * shell + 0.65 * core) * flicker * 0.72;
}
