shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec3 shallow_col : source_color = vec3(0.14, 0.62, 0.72);
uniform vec3 deep_col : source_color = vec3(0.05, 0.28, 0.48);
uniform vec3 foam_col : source_color = vec3(0.92, 0.96, 0.98);
uniform vec2 island_half = vec2(60.0, 58.0);

varying vec3 v_local;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.5);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x),
		f.y
	);
}

void vertex() {
	v_local = VERTEX;
}

void fragment() {
	vec2 p = v_local.xz;
	float w1 = vnoise(p * 0.09 + vec2(TIME * 0.35, TIME * 0.22));
	float w2 = vnoise(p * 0.24 - vec2(TIME * 0.42, -TIME * 0.31));
	float ripple = w1 * 0.6 + w2 * 0.4;

	// Distance outside the coastal fortress seawall for turquoise shallow shelf & surf foam!
	vec2 d_box = max(abs(p) - island_half, vec2(0.0));
	float coast_d = length(d_box);
	float shallow = 1.0 - smoothstep(0.0, 42.0, coast_d);
	float foam = (1.0 - smoothstep(0.0, 6.5, coast_d)) * smoothstep(0.42, 0.72, ripple + 0.22);
	float glint = smoothstep(0.76, 0.92, ripple) * 0.22;

	vec3 col = mix(deep_col, shallow_col, shallow * 0.85 + ripple * 0.18);
	col = mix(col, foam_col, clamp(foam + glint, 0.0, 0.88));
	ALBEDO = col;
	ROUGHNESS = clamp(0.18 + foam * 0.55 - glint * 0.10, 0.10, 0.85);
	METALLIC = 0.06;
}
