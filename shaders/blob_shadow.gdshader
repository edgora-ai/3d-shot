shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
instance uniform bool chassis = false;
void fragment() {
	vec2 offset = abs(UV - 0.5);
	if (chassis) {
		ALBEDO = vec3(0.003, 0.006, 0.018);
		ALPHA = 0.76 * (1.0 - smoothstep(0.035, 0.244, length(max(offset - vec2(0.19, 0.245), 0.0))));
	} else {
		ALBEDO = vec3(0.014, 0.028, 0.072);
		ALPHA = (1.0 - smoothstep(0.06, 0.49, length(offset))) * 0.53;
	}
}
