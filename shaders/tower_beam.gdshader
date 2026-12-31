shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_add;
uniform vec3 beam_col = vec3(0.32, 0.88, 1.0);
varying float vy;
void vertex() { vy = clamp(VERTEX.y + 0.5, 0.0, 1.0); }
void fragment() {
	float fres = pow(max(0.0, abs(dot(NORMAL, VIEW))), 1.6);
	float pulse = 0.72 + 0.28 * sin(vy * 22.0 - TIME * 4.5);
	ALBEDO = beam_col * 1.35;
	ALPHA = smoothstep(0.0, 0.08, vy) * pow(1.0 - vy, 1.35) * fres * pulse * 0.44;
}
