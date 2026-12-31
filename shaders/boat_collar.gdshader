shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float ring = smoothstep(0.55, 0.80, r) * (1.0 - smoothstep(0.84, 1.0, r));
	float ripples = 0.65 + 0.35 * sin(atan(p.y, p.x) * 14.0 - TIME * 7.5 + r * 12.0);
	ALBEDO = mix(vec3(0.52, 0.94, 1.0), vec3(0.96, 1.0, 1.0), ripples);
	ALPHA = ring * ripples * 0.58;
}
