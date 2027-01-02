shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;

uniform float intensity = 1.0;
uniform float seed_phase = 0.0;

void fragment() {
	vec2 p = UV * 2.0 - vec2(1.0);
	float r = length(p);
	float mask = 1.0 - smoothstep(0.18, 0.96, r);
	float ring = (1.0 - smoothstep(0.25, 0.85, r)) * (0.75 + 0.25 * sin(TIME * 9.5 + seed_phase + r * 6.0));
	vec3 char_col = vec3(0.08, 0.04, 0.02);
	vec3 coal_col = vec3(1.15, 0.38, 0.06);
	vec3 core_col = vec3(1.55, 0.82, 0.24);
	float core = 1.0 - smoothstep(0.0, 0.42, r);
	vec3 col = mix(char_col, coal_col, ring);
	col = mix(col, core_col, core * 0.72);
	ALBEDO = col * intensity;
	ALPHA = clamp(mask * (0.68 + 0.22 * core) * intensity, 0.0, 0.85);
}
