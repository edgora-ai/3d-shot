shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, diffuse_burley, specular_disabled, shadows_disabled;

// Fast 2-octave volumetric tactical smoke (soft Fresnel wisps, zero 4-octave 3D noise bottleneck!)
uniform vec3 smoke_lit : source_color = vec3(0.92, 0.94, 0.96);
uniform vec3 smoke_shadow : source_color = vec3(0.64, 0.69, 0.75);
uniform float density = 0.88;
uniform float noise_scale = 1.85;
uniform float puff_amp = 0.44;
uniform float seed_offset = 0.0;

varying vec3 v_world;
varying vec3 v_world_norm;

float fast_cloud(vec3 p) {
	float a = sin(p.x * 1.6 + cos(p.y * 1.4 + p.z * 1.7)) * 0.5 + 0.5;
	float b = sin(p.y * 2.9 - sin(p.z * 2.5 + p.x * 2.1)) * 0.5 + 0.5;
	return a * 0.60 + b * 0.40;
}

void vertex() {
	vec3 p = VERTEX * noise_scale + vec3(seed_offset, -TIME * 0.20, seed_offset * 0.7);
	float n = fast_cloud(p);
	VERTEX += NORMAL * (n - 0.42) * puff_amp;
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_norm = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	float ndv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	vec3 wp = v_world * 0.92 + vec3(seed_offset, -TIME * 0.25, seed_offset * 0.4);
	float lo = fast_cloud(wp);
	float hi = fast_cloud(wp * 2.25 + vec3(lo * 1.4, lo * 0.9, -lo * 1.1));
	float fresnel_core = pow(ndv, 1.52);
	float wisp = smoothstep(0.24, 0.76, fresnel_core * (0.48 + lo * 0.52 + hi * 0.52));
	vec3 wn = normalize(v_world_norm);
	float base_ao = smoothstep(-0.75, 0.55, wn.y);
	float top_shade = clamp(wn.y * 0.32 + 0.64 + (hi - 0.5) * 0.38, 0.0, 1.0) * (0.78 + 0.22 * base_ao);
	float sun_rim = pow(1.0 - ndv, 2.2) * max(0.0, wn.y) * 0.22;
	ALBEDO = mix(smoke_shadow, smoke_lit, top_shade) + vec3(1.0, 0.95, 0.86) * sun_rim;
	ROUGHNESS = 0.98;
	ALPHA = clamp(wisp * density * 1.08, 0.0, 0.96);
}
