shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
void fragment() {
	vec2 uv = UV;
	float edge_y = smoothstep(0.0, 0.22, uv.y) * (1.0 - smoothstep(0.72, 1.0, uv.y));
	float _vl = (uv.x - (0.24 + uv.y * 0.14)) * 7.5;
	float v_left = exp(-(_vl * _vl));
	float _vr = (uv.x - (0.76 - uv.y * 0.14)) * 7.5;
	float v_right = exp(-(_vr * _vr));
	float _cf = (uv.x - 0.5) * 4.5;
	float core_foam = exp(-(_cf * _cf)) * 0.48;
	float ripple = 0.72 + 0.28 * sin(uv.y * 26.0 + abs(uv.x - 0.5) * 18.0);
	float mask = clamp((v_left + v_right + core_foam) * edge_y * ripple, 0.0, 1.0);
	ALBEDO = mix(vec3(0.56, 0.96, 1.0), vec3(1.0, 1.0, 1.0), clamp(v_left + v_right, 0.0, 1.0));
	ALPHA = COLOR.a * mask;
}
