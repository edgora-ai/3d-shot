shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
void fragment() {
	vec2 q = (UV - vec2(0.5)) * vec2(2.0, 2.0);
	float sole = 1.0 - smoothstep(0.55, 0.92, length(vec2(q.x * (1.0 + 0.25 * q.y), q.y)));
	float _ar = (q.y - 0.08) * 5.0;
	float arch = 1.0 - 0.35 * exp(-(_ar * _ar));
	ALBEDO = COLOR.rgb;
	ALPHA = COLOR.a * sole * arch;
}
