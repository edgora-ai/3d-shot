shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
void fragment() {
	vec2 uv = UV;
	float edge_x = smoothstep(0.0, 0.14, uv.x) * smoothstep(1.0, 0.86, uv.x);
	float edge_y = smoothstep(0.0, 0.14, uv.y) * smoothstep(1.0, 0.86, uv.y);
	float groove1 = 1.0 - 0.52 * exp(-pow((uv.x - 0.34) * 14.0, 2.0));
	float groove2 = 1.0 - 0.52 * exp(-pow((uv.x - 0.66) * 14.0, 2.0));
	float tread = 0.74 + 0.26 * sin(uv.y * 36.0 + abs(uv.x - 0.5) * 12.0);
	ALBEDO = COLOR.rgb * (0.85 + 0.15 * tread);
	ALPHA = COLOR.a * edge_x * edge_y * groove1 * groove2 * tread;
}
