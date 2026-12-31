shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
void fragment() {
	float r = length(UV - vec2(0.5)) * 2.0;
	float core = 1.0 - smoothstep(0.18, 0.44, r);
	float ring = smoothstep(0.28, 0.48, r) * (1.0 - smoothstep(0.56, 0.92, r));
	vec3 col = mix(COLOR.rgb * 0.28, COLOR.rgb, ring * 0.85);
	ALBEDO = col;
	ALPHA = clamp(core * 0.88 + ring * 0.46, 0.0, 0.92) * COLOR.a;
}
