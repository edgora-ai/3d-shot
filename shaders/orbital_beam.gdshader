shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_add;
varying float vy;
void vertex() { vy = clamp(VERTEX.y + 0.5, 0.0, 1.0); }
void fragment() {
	float fres = pow(max(0.0, abs(dot(NORMAL, VIEW))), 1.85);
	float pulse = 0.74 + 0.26 * sin(vy * 34.0 + TIME * 2.8);
	float edge = smoothstep(0.0, 0.08, vy) * (1.0 - smoothstep(0.88, 1.0, vy));
	ALBEDO = mix(vec3(0.14, 0.72, 0.96), vec3(0.55, 0.96, 1.0), fres);
	ALPHA = edge * fres * pulse * 0.34;
}
