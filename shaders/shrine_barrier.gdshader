shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_add;
void fragment() {
	float scan = 0.55 + 0.45 * sin(UV.y * 46.0 - TIME * 4.8);
	float grid = 0.72 + 0.28 * cos(UV.x * 38.0 + sin(UV.y * 16.0) * 1.6);
	float edge = smoothstep(0.0, 0.12, UV.x) * (1.0 - smoothstep(0.88, 1.0, UV.x)) * smoothstep(0.0, 0.10, UV.y) * (1.0 - smoothstep(0.90, 1.0, UV.y));
	float rim = pow(1.0 - abs(dot(NORMAL, VIEW)), 1.6);
	ALBEDO = mix(vec3(0.18, 0.78, 0.96), vec3(0.62, 0.96, 1.0), rim) * 1.15;
	ALPHA = clamp((0.14 * scan * grid + rim * 0.36 + (1.0 - edge) * 0.24), 0.0, 0.44);
}
