shader_type spatial;
render_mode cull_disabled;
uniform sampler2D asphalt_diff : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
varying vec2 buv;
void vertex() { buv = UV; }
void fragment() {
	float x_m = buv.x;
	float s_m = buv.y;
	vec3 asp = texture(asphalt_diff, vec2(x_m * 0.24, s_m * 0.24)).rgb * 0.36;
	float dash = abs(fract(s_m / 9.0) - 0.5);
	float center_l = (1.0 - smoothstep(0.12, 0.22, abs(x_m))) * (1.0 - smoothstep(0.22, 0.28, dash));
	float edge_l = 1.0 - smoothstep(0.08, 0.16, abs(abs(x_m) - 6.2));
	float curb = smoothstep(6.65, 6.95, abs(x_m));
	vec3 col = mix(asp, vec3(0.86, 0.64, 0.18), center_l * 0.94);
	col = mix(col, vec3(0.88, 0.92, 0.96), edge_l * 0.88);
	col = mix(col, vec3(0.46, 0.50, 0.54), curb);
	ALBEDO = col;
	ROUGHNESS = mix(0.72, 0.52, curb);
}
