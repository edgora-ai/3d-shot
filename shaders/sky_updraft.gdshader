shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_add;
uniform float day = 1.0;
uniform int map_id = 0;
varying float vy;
varying vec3 v_lpos;
void vertex() {
	vy = clamp(VERTEX.y + 0.5, 0.0, 1.0);
	v_lpos = VERTEX;
}
void fragment() {
	float fres = pow(max(0.0, abs(dot(NORMAL, VIEW))), 1.4);
	// Local-space cylinder angle (prevents helix from rigidly rotating with camera view!)
	float helix = pow(0.5 + 0.5 * sin(vy * 28.0 - TIME * 5.2 + atan(v_lpos.x, v_lpos.z) * 3.0), 2.0);
	float edge = smoothstep(0.0, 0.08, vy) * (1.0 - smoothstep(0.85, 1.0, vy));
	vec3 c_lo = map_id == 1 ? vec3(0.88, 0.62, 0.28) : (map_id == 2 ? vec3(0.18, 0.66, 0.78) : vec3(0.20, 0.82, 1.0));
	vec3 c_hi = map_id == 1 ? vec3(1.0, 0.88, 0.64) : (map_id == 2 ? vec3(0.52, 0.92, 0.96) : vec3(0.75, 1.0, 0.98));
	float night_atten = mix(0.28, 1.0, day);
	float map_alpha = map_id == 1 ? 0.20 : (map_id == 2 ? 0.28 : 0.42);
	ALBEDO = mix(c_lo, c_hi, helix) * night_atten;
	ALPHA = edge * fres * (0.18 + 0.52 * helix) * map_alpha * mix(0.55, 1.0, day);
}
