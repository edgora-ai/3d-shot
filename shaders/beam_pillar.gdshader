shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_add;
uniform vec3 col = vec3(1.0, 0.82, 0.28);
uniform float gain = 1.4;
uniform float alpha_mul = 0.48;
uniform float pulse_speed = 0.0;
varying float vy;
void vertex() {
	vy = clamp(VERTEX.y + 0.5, 0.0, 1.0);
}
void fragment() {
	float fres = pow(max(0.0, abs(dot(NORMAL, VIEW))), 1.5);
	float pulse = (pulse_speed > 0.01) ? (0.78 + 0.22 * sin(TIME * pulse_speed - vy * 12.0)) : 1.0;
	ALBEDO = col * gain;
	ALPHA = smoothstep(0.0, 0.06, vy) * pow(1.0 - vy, 1.25) * fres * pulse * alpha_mul;
}
