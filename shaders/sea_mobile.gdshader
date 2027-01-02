shader_type spatial;
render_mode cull_disabled;
// Mobile / OpenGL ES 3.0 optimized ocean shader: eliminates full-screen hint_depth_texture copy stall
// on tile-based mobile GPUs while preserving atlas depth grading, Fresnel sky reflection, sun/moon glint & surf foam.

uniform sampler2D atlas : filter_linear, repeat_disable;
uniform float day = 1.0;
uniform float dusk = 0.2;
uniform float storm = 0.0;
uniform float aurora = 0.0;
uniform int map_id = 0;
uniform float atlas_half = 4164.0;
uniform float atlas_span = 8328.0;
uniform vec3 sun_dir = vec3(0.4, 0.4, -0.73);
uniform vec3 swimmer_pos = vec3(0.0, -999.0, 0.0);
uniform vec2 swimmer_dir = vec2(0.0, -1.0);
uniform float swimmer_active = 0.0;

varying vec3 world_pos;

float hash21(vec2 p) {
	vec3 p3 = fract(p.xyx * vec3(0.1031, 0.11369, 0.13787));
	p3 += dot(p3, p3.yzx + 19.19);
	return fract((p3.x + p3.y) * p3.z);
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

float water_fbm(vec2 p, float t) {
	vec2 q1 = p * 0.095 + vec2(t * 0.18, -t * 0.12);
	vec2 q2 = p * 0.225 + vec2(-t * 0.24, t * 0.19);
	return vnoise(q1) * 0.62 + vnoise(q2) * 0.38;
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world_pos.xz;
	vec3 to_cam = CAMERA_POSITION_WORLD - world_pos;
	float cam_dist = length(to_cam);
	vec3 view_w = to_cam / max(cam_dist, 0.001);

	float atlas_depth = world_pos.y - texture(atlas, clamp((p + atlas_half) / atlas_span, vec2(0.001), vec2(0.999))).r;
	float water_depth = max(0.0, atlas_depth);
	float optical_depth = max(water_depth, 0.02) / max(abs(view_w.y), 0.25);

	float t_anim = TIME * (1.0 + storm * 0.65);
	float h0 = water_fbm(p, t_anim);
	vec3 world_n = vec3(0.0, 1.0, 0.0);
	if (cam_dist < 360.0) {
		float eps = mix(0.35, 1.4, smoothstep(20.0, 260.0, cam_dist));
		float hx = water_fbm(p + vec2(eps, 0.0), t_anim);
		float hz = water_fbm(p + vec2(0.0, eps), t_anim);
		float shore_calm = smoothstep(0.0, 1.8, water_depth);
		float slope_strength = (0.36 + 0.40 * shore_calm + 0.40 * storm) * (1.0 - smoothstep(180.0, 360.0, cam_dist));
		world_n = normalize(vec3((h0 - hx) / eps * slope_strength, 1.0, (h0 - hz) / eps * slope_strength));
	}

	if (!FRONT_FACING) {
		float snell = smoothstep(0.54, 0.78, -view_w.y + h0 * 0.14);
		vec3 under_ceil = mix(vec3(0.015, 0.12, 0.22), vec3(0.32, 0.88, 0.96), snell * (0.28 + 0.72 * day));
		ALBEDO = vec3(0.0);
		EMISSION = under_ceil;
		ROUGHNESS = 0.2;
		ALPHA = mix(0.86, 0.22, snell);
	} else {
		vec3 shallow_col = mix(vec3(0.020, 0.115, 0.175), vec3(0.026, 0.405, 0.435), day);
		vec3 lagoon_col  = mix(vec3(0.012, 0.064, 0.145), vec3(0.014, 0.195, 0.340), day);
		vec3 deep_col    = mix(vec3(0.008, 0.028, 0.088), vec3(0.008, 0.062, 0.180), day);
		if (map_id == 1) {
			shallow_col = mix(vec3(0.020, 0.110, 0.095), vec3(0.055, 0.420, 0.320), day);
			lagoon_col  = mix(vec3(0.012, 0.068, 0.085), vec3(0.025, 0.235, 0.245), day);
			deep_col    = mix(vec3(0.008, 0.032, 0.058), vec3(0.014, 0.095, 0.145), day);
		} else if (map_id == 2) {
			shallow_col = mix(vec3(0.030, 0.135, 0.210), vec3(0.110, 0.440, 0.580), day);
			lagoon_col  = mix(vec3(0.010, 0.058, 0.145), vec3(0.025, 0.165, 0.355), day);
			deep_col    = mix(vec3(0.004, 0.016, 0.058), vec3(0.008, 0.045, 0.155), day);
		}
		shallow_col = mix(shallow_col, vec3(0.14, 0.24, 0.28), dusk * 0.42);
		deep_col    = mix(deep_col, vec3(0.05, 0.068, 0.155), dusk * 0.48);

		vec3 water_tint = mix(shallow_col, lagoon_col, smoothstep(0.8, 5.2, water_depth));
		water_tint = mix(water_tint, deep_col, smoothstep(4.6, 17.5, water_depth));

		vec3 sdir = normalize(sun_dir);
		vec3 half_v = normalize(sdir + view_w);
		float clear_sky = 1.0 - storm * 0.82;
		float sparkle = pow(max(0.0, dot(world_n, half_v)), 180.0) * clear_sky * day;
		float glitter = pow(max(0.0, dot(world_n, half_v)), 36.0) * clear_sky * day * 0.22;
		vec3 spec_col = mix(vec3(1.28, 1.08, 0.82), vec3(1.62, 0.78, 0.38), dusk) * (sparkle * 1.15 + glitter);

		float transmittance = exp(-optical_depth * 0.28) * (1.0 - smoothstep(2.0, 22.0, water_depth));
		vec3 seabed = vec3(0.68, 0.64, 0.52) * (0.24 + 0.76 * day) * (1.0 - storm * 0.42);
		vec3 water_body = mix(water_tint * mix(0.76, 1.24, h0), seabed, transmittance * 0.52);

		float ndotv = max(dot(world_n, view_w), 0.0);
		float fresnel = 0.03 + 0.82 * pow(1.0 - ndotv, 4.2);
		float ry = clamp(reflect(-view_w, world_n).y, 0.0, 1.0);
		float sky_g = pow(ry, 0.55);
		vec3 night_sky = mix(vec3(0.032, 0.068, 0.145), vec3(0.008, 0.018, 0.048), sky_g);
		vec3 day_h = (map_id == 1) ? vec3(0.62, 0.52, 0.38) : ((map_id == 2) ? vec3(0.46, 0.64, 0.78) : vec3(0.42, 0.68, 0.84));
		vec3 day_z = (map_id == 1) ? vec3(0.18, 0.34, 0.58) : ((map_id == 2) ? vec3(0.14, 0.34, 0.58) : vec3(0.12, 0.34, 0.62));
		vec3 sky_refl = mix(night_sky, mix(day_h, day_z, sky_g), day);
		if (dusk > 0.005) {
			vec3 dusk_sky = mix(vec3(0.86, 0.48, 0.28), vec3(0.24, 0.18, 0.38), sky_g);
			sky_refl = mix(sky_refl, dusk_sky, dusk * 0.88);
		}
		if (storm > 0.01) {
			sky_refl = mix(sky_refl, vec3(0.16, 0.22, 0.28) * (0.3 + 0.7 * day), storm * 0.72);
		}

		float foam = 0.0;
		if (water_depth < 5.5) {
			float foam_tex = vnoise(p * 0.72 + vec2(TIME * 0.14, -TIME * 0.10));
			float shore_swash = 0.25 * sin(TIME * 1.45 + foam_tex * 4.0);
			float shore_foam = 1.0 - smoothstep(0.04, 0.52 + foam_tex * 0.42 + shore_swash, water_depth);
			float surf_w1 = sin(water_depth * 3.2 - TIME * 2.0 + foam_tex * 3.2);
			float surf_band1 = smoothstep(0.55, 0.90, surf_w1) * (1.0 - smoothstep(0.25, 3.6, water_depth)) * smoothstep(0.08, 0.35, water_depth);
			foam = clamp(shore_foam * 0.92 + surf_band1 * 0.65, 0.0, 1.0);
		}
		vec3 foam_col = mix(vec3(0.42, 0.58, 0.76), vec3(0.96, 0.98, 1.0), day);

		NORMAL = normalize((VIEW_MATRIX * vec4(world_n, 0.0)).xyz);
		METALLIC = 0.0;
		ROUGHNESS = mix(0.26, 0.82, foam);
		SPECULAR = mix(0.18, 0.14, foam);
		ALBEDO = mix(water_body, foam_col, foam);
		vec3 refl_em = sky_refl * fresnel * 0.52 + spec_col * 0.72 + water_body * 0.18;
		EMISSION = mix(refl_em, vec3(0.0), foam * 0.90);
		ALPHA = clamp(mix(0.42, 0.94, 1.0 - transmittance * 0.65) + fresnel * 0.32 + foam * 0.86, 0.18, 0.98);
	}
}
