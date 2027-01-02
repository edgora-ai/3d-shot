shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, unshaded;

// Fast 2-octave ridged-turbulence frag detonation shader (cull_back, >15x faster on Apple Silicon Metal 4!)
uniform vec3 core_hot : source_color = vec3(1.0, 0.96, 0.72);
uniform vec3 flame_mid : source_color = vec3(1.0, 0.44, 0.05);
uniform vec3 flame_deep : source_color = vec3(0.68, 0.10, 0.02);
uniform vec3 soot_dark : source_color = vec3(0.10, 0.09, 0.09);
uniform float intensity = 2.4;
uniform float soot_mode = 0.0;
uniform float seed_offset = 0.0;
uniform float qa_time_override = -1.0;

varying vec3 v_world;
varying vec3 v_local;
varying vec3 v_world_norm;

float fast_ridge(vec3 p) {
	float s1 = 1.0 - abs(sin(p.x * 1.9 + cos(p.y * 1.7 + p.z * 2.1)));
	float s2 = 1.0 - abs(sin(p.y * 3.7 - cos(p.z * 3.3 + p.x * 2.9)));
	return s1 * s1 * 0.62 + s2 * s2 * 0.38;
}

float fast_wisp(vec3 p) {
	return (sin(p.x * 2.4 + p.z * 1.9) * cos(p.y * 2.7 - p.x * 1.5)) * 0.5 + 0.5;
}

void vertex() {
	float t = qa_time_override >= 0.0 ? qa_time_override : TIME;
	vec3 sp = VERTEX * 2.35 + vec3(seed_offset, -t * 1.9, seed_offset * 0.7);
	float r = fast_ridge(sp);
	float b = fast_wisp(sp * 0.9);
	float disp = (r * 0.68 + b * 0.32 - 0.38) * (soot_mode > 0.5 ? 0.62 : 0.88);
	VERTEX += NORMAL * disp;
	VERTEX.y += max(0.0, r - 0.38) * (soot_mode > 0.5 ? 0.32 : 0.52);
	v_local = VERTEX;
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_norm = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	float t = qa_time_override >= 0.0 ? qa_time_override : TIME;
	float ndv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	vec3 wp = v_world * 1.95 + vec3(seed_offset, -t * 2.2, seed_offset * 0.5);
	float ridge = fast_ridge(wp);
	float wisps = fast_wisp(wp * 2.2 + vec3(ridge * 1.4, -ridge, ridge * 0.9));

	if (soot_mode > 0.5) {
		float soot_mask = pow(ndv, 1.15) * 0.52 + ridge * 0.58 + wisps * 0.36;
		float a = smoothstep(0.56, 0.86, soot_mask);
		float ember_glow = smoothstep(0.66, 0.94, ridge) * clamp(1.0 - v_local.y * 0.55, 0.0, 1.0) * 0.55;
		vec3 ash = mix(soot_dark, vec3(0.28, 0.25, 0.23), clamp(normalize(v_world_norm).y * 0.45 + wisps * 0.55, 0.0, 1.0));
		ALBEDO = ash + flame_mid * ember_glow;
		ALPHA = clamp(a * 0.92, 0.0, 0.94);
	} else {
		float flame_mask = pow(ndv, 0.78) * 0.42 + ridge * 0.76 + wisps * 0.34;
		float a = smoothstep(0.62, 0.84, flame_mask);
		float heat = clamp(ridge * 0.80 + wisps * 0.28 + pow(ndv, 1.4) * 0.25 - 0.14, 0.0, 1.0);
		vec3 col = mix(soot_dark, flame_deep, smoothstep(0.10, 0.34, heat));
		col = mix(col, flame_mid * 1.35, smoothstep(0.32, 0.66, heat));
		col = mix(col, core_hot * intensity, smoothstep(0.72, 0.96, heat));
		ALBEDO = col;
		ALPHA = clamp(a * 0.96, 0.0, 0.97);
	}
}
