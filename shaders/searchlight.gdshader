shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

uniform vec4 beam_color : source_color = vec4(0.84, 0.95, 1.0, 0.30);
uniform float intensity = 1.0;

void fragment() {
	// UV.y = 0 at top_radius (heli nose lens), UV.y = 1 at bottom_radius (ground flare)!
	float along = UV.y;
	float edge_fresnel = pow(abs(dot(normalize(NORMAL), normalize(VIEW))), 1.35);
	float len_fade = smoothstep(0.0, 0.08, along) * (1.0 - smoothstep(0.55, 1.0, along));
	float core_boost = mix(1.45, 0.62, along);
	float alpha = beam_color.a * edge_fresnel * len_fade * core_boost * intensity;
	ALBEDO = beam_color.rgb * alpha * 1.6;
	ALPHA = clamp(alpha, 0.0, 0.65);
}
