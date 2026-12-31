shader_type spatial;
render_mode cull_disabled, depth_draw_never, unshaded;
uniform float day = 1.0;
uniform float dusk = 0.0;
void fragment() {
	float edge = sin(UV.y * PI);
	float billow = sin(UV.x * 6.283 + TIME * 0.04) * 0.5 + 0.5;
	float puff = sin(UV.x * 18.85 - TIME * 0.07 + UV.y * 2.5) * 0.5 + 0.5;
	float a = smoothstep(0.28, 0.86, edge * (0.55 + 0.45 * billow) * (0.62 + 0.38 * puff));
	vec3 day_c = mix(vec3(0.76, 0.90, 1.0), vec3(1.0, 1.0, 0.99), puff * 0.7 + 0.3);
	vec3 night_c = vec3(0.08, 0.14, 0.28);
	vec3 dusk_c = vec3(0.95, 0.64, 0.50);
	ALBEDO = mix(mix(night_c, day_c, day), dusk_c, dusk * 0.65);
	ALPHA = a * mix(0.22, 0.36, day);
}
