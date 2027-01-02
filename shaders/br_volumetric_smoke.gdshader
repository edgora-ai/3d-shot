shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, unshaded;

// BR-only multi-octave ridged turbulent volumetric tactical smoke (zero smooth sphere rims!)
uniform vec3 smoke_lit : source_color = vec3(0.88, 0.90, 0.93);
uniform vec3 smoke_shadow : source_color = vec3(0.36, 0.42, 0.50);
uniform float density = 0.86;
uniform float noise_scale = 2.35;
uniform float puff_amp = 0.72;
uniform float seed_offset = 0.0;
uniform float qa_time_override = -1.0;

varying vec3 v_world;
varying vec3 v_world_norm;

float smoke_ridge(vec3 p) {
	float s1 = 1.0 - abs(sin(p.x * 1.85 + cos(p.y * 1.65 + p.z * 2.05)));
	float s2 = 1.0 - abs(sin(p.y * 3.55 - cos(p.z * 3.15 + p.x * 2.85)));
	return s1 * s1 * 0.60 + s2 * s2 * 0.40;
}

float smoke_wisp(vec3 p) {
	float a = (sin(p.x * 2.35 + p.z * 1.85) * cos(p.y * 2.65 - p.x * 1.45)) * 0.5 + 0.5;
	float b = (sin(p.z * 4.10 - p.y * 3.30) * cos(p.x * 3.70 + p.z * 2.90)) * 0.5 + 0.5;
	return a * 0.65 + b * 0.35;
}

void vertex() {
	float t = qa_time_override >= 0.0 ? qa_time_override : TIME;
	vec3 sp = VERTEX * noise_scale + vec3(seed_offset, -t * 0.32, seed_offset * 0.7);
	float r = smoke_ridge(sp);
	float w = smoke_wisp(sp * 0.95);
	float disp = (r * 0.62 + w * 0.38 - 0.40) * puff_amp;
	VERTEX += NORMAL * disp;
	VERTEX.y += max(0.0, r - 0.36) * (puff_amp * 0.35);
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_norm = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	float t = qa_time_override >= 0.0 ? qa_time_override : TIME;
	float ndv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	vec3 wp = v_world * 1.45 + vec3(seed_offset, -t * 0.42, seed_offset * 0.5);
	float ridge = smoke_ridge(wp);
	float wisps = smoke_wisp(wp * 1.95 + vec3(ridge * 1.35, -ridge * 0.85, ridge * 0.95));
	// Aggressive high-frequency turbulent silhouette erosion (completely eliminates smooth spherical contours!)
	float cloud_mask = pow(ndv, 1.38) * 0.52 + ridge * 0.54 + wisps * 0.38;
	float alpha = smoothstep(0.54, 0.88, cloud_mask) * density;
	vec3 wn = normalize(v_world_norm);
	float top_lit = clamp(wn.y * 0.36 + 0.52 + (wisps - 0.48) * 0.46 + (ridge - 0.45) * 0.28, 0.0, 1.0);
	float crevice_ao = smoothstep(0.18, 0.82, ridge * 0.55 + wisps * 0.45);
	vec3 col = mix(smoke_shadow, smoke_lit, top_lit) * (0.76 + 0.24 * crevice_ao);
	ALBEDO = col;
	ALPHA = clamp(alpha, 0.0, 0.90);
}
