shader_type spatial;
render_mode cull_disabled, depth_draw_never, unshaded;
uniform float day = 1.0;
uniform float dusk = 0.0;
void fragment() {
	float fres = pow(max(0.0, abs(dot(NORMAL, VIEW))), 1.7);
	float swirl = 0.68 + 0.32 * sin(TIME * 2.1 + VERTEX.x * 0.4 + VERTEX.y * 0.6);
	vec3 c = mix(vec3(0.18, 0.30, 0.48), vec3(0.84, 0.96, 1.0), day);
	c = mix(c, vec3(0.98, 0.72, 0.56), dusk * 0.55);
	ALBEDO = c;
	ALPHA = fres * swirl * mix(0.20, 0.34, day);
}
