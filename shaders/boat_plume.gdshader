shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_add;
varying float vy;
void vertex() { vy = clamp(VERTEX.y + 0.5, 0.0, 1.0); }
void fragment() {
	float fres = pow(max(0.0, abs(dot(NORMAL, VIEW))), 1.5);
	float pulse = 0.82 + 0.18 * sin(vy * 22.0 - TIME * 32.0);
	ALBEDO = mix(vec3(0.32, 0.90, 1.0), vec3(0.95, 1.0, 1.0), vy);
	ALPHA = smoothstep(0.0, 0.25, vy) * (1.0 - smoothstep(0.72, 1.0, vy)) * fres * pulse * 0.62;
}
