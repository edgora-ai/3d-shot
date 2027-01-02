shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
void fragment() {
	vec2 uv = UV;
	float edge_x = smoothstep(0.0, 0.14, uv.x) * (1.0 - smoothstep(0.86, 1.0, uv.x));
	float edge_y = smoothstep(0.0, 0.14, uv.y) * (1.0 - smoothstep(0.86, 1.0, uv.y));
	float _g1 = (uv.x - 0.34) * 14.0;
	float groove1 = 1.0 - 0.52 * exp(-(_g1 * _g1));
	float _g2 = (uv.x - 0.66) * 14.0;
	float groove2 = 1.0 - 0.52 * exp(-(_g2 * _g2));
	float tread = 0.74 + 0.26 * sin(uv.y * 36.0 + abs(uv.x - 0.5) * 12.0);
	ALBEDO = COLOR.rgb * (0.85 + 0.15 * tread);
	ALPHA = COLOR.a * edge_x * edge_y * groove1 * groove2 * tread;
}
