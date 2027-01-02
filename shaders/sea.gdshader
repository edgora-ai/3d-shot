shader_type spatial;
render_mode cull_disabled;

uniform sampler2D atlas : filter_linear, repeat_disable;
uniform sampler2D depth_tex : hint_depth_texture, filter_linear, repeat_disable;
uniform sampler2D day_hdri : filter_linear, repeat_enable;
uniform sampler2D sunset_hdri : filter_linear, repeat_enable;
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

// Organic FBM water surface height (3-octave fast coastal swell + micro-ripples, zero screen-copy stall!)
float water_fbm(vec2 p, float t, float detail_fade) {
	vec2 q1 = p * 0.095 + vec2(t * 0.18, -t * 0.12);
	vec2 q2 = p * 0.215 + vec2(-t * 0.24, t * 0.19);
	float h = vnoise(q1) * 0.54 + vnoise(q2) * 0.30;
	if (detail_fade > 0.02) {
		vec2 q3 = p * 0.58 + vec2(t * 0.48, t * 0.34);
		h += vnoise(q3) * 0.16 * detail_fade;
	}
	return h;
}

float caustics(vec2 p, float t) {
	vec2 a = p * 0.48 + vec2(t * 0.28, -t * 0.20);
	vec2 b = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * (p * 0.64) + vec2(-t * 0.22, t * 0.34);
	float c1 = abs(sin(a.x + sin(a.y * 1.45)) + cos(a.y - cos(a.x * 1.32)));
	float c2 = abs(sin(b.x - cos(b.y * 1.28)) + cos(b.y + sin(b.x * 1.46)));
	return pow(1.0 - clamp(min(c1, c2) * 0.62, 0.0, 1.0), 3.4);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world_pos.xz;
	vec3 to_cam = CAMERA_POSITION_WORLD - world_pos;
	float cam_dist = length(to_cam);
	vec3 view_w = to_cam / max(cam_dist, 0.001);

	float footprint = length(fwidth(p));
	float detail_fade = 1.0 - smoothstep(0.18, 2.4, footprint);
	float mid_fade = 1.0 - smoothstep(2.0, 18.0, footprint);

	float atlas_depth = world_pos.y - texture(atlas, clamp((p + atlas_half) / atlas_span, vec2(0.001), vec2(0.999))).r;
	float water_depth = max(0.0, atlas_depth);
	float optical_depth = max(water_depth, 0.02) / max(abs(view_w.y), 0.25);

	// Smooth organic non-tiling normal via finite difference on animated FBM waves
	float eps = mix(0.28, 1.35, 1.0 - detail_fade);
	float h0 = water_fbm(p, TIME * (1.0 + storm * 0.65), detail_fade);
	float hx = water_fbm(p + vec2(eps, 0.0), TIME * (1.0 + storm * 0.65), detail_fade);
	float hz = water_fbm(p + vec2(0.0, eps), TIME * (1.0 + storm * 0.65), detail_fade);
	float shore_calm = smoothstep(0.0, 1.8, water_depth);
	float slope_strength = (0.38 + 0.42 * shore_calm + 0.45 * storm) * (0.28 + 0.72 * mid_fade);
	vec3 world_n = normalize(vec3((h0 - hx) / eps * slope_strength, 1.0, (h0 - hz) / eps * slope_strength));

	// When viewed from UNDERWATER (physically accurate 48.6° critical angle Snell's window!), render shimmering backlit aqua dome
	if (!FRONT_FACING) {
		float snell = smoothstep(0.54, 0.78, -view_w.y + h0 * 0.14);
		float rip = caustics(p * 0.35, TIME * 1.15);
		vec3 under_ceil = mix(vec3(0.015, 0.12, 0.22), vec3(0.32, 0.88, 0.96), snell * (0.28 + 0.72 * day));
		under_ceil = mix(under_ceil, vec3(0.76, 0.46, 0.30), dusk * snell * 0.45);
		under_ceil += vec3(0.45, 0.95, 1.0) * rip * snell * 0.48 * (0.20 + 0.80 * day);
		ALBEDO = vec3(0.0);
		EMISSION = under_ceil;
		ROUGHNESS = 0.2;
		ALPHA = mix(0.86, 0.22, snell);
	} else {
		// Fast atlas-depth seabed synthesis + dancing sunlit caustics (ZERO full-screen MSAA copy or mipgen stall!)
		float reef_var = vnoise(p * 0.085) * 0.60 + vnoise(p * 0.28) * 0.40;
		vec3 sand_base = mix(vec3(0.76, 0.70, 0.56), vec3(0.46, 0.56, 0.48), smoothstep(0.45, 0.85, reef_var) * smoothstep(0.6, 4.5, water_depth));
		vec3 seabed = sand_base * (0.24 + 0.76 * day) * (1.0 - storm * 0.42);
		// Dancing sunlit caustics on shallow golden-sand seabed (suppressed during heavy storm overcast!)
		float caustic_mask = exp(-water_depth * 0.20) * smoothstep(0.04, 0.55, water_depth) * (0.25 + 0.75 * detail_fade) * day * (1.0 - storm * 0.88);
		seabed += vec3(0.72, 1.12, 1.02) * caustics(p + world_n.xz * 1.45, TIME * 1.05) * caustic_mask * 0.88;

		// Luminous Jewel Pacific Ocean palette: crystal jade-turquoise shallows -> translucent cerulean -> deep cobalt sapphire!
		vec3 shallow_col = mix(vec3(0.020, 0.115, 0.175), vec3(0.026, 0.405, 0.435), day);
		vec3 lagoon_col  = mix(vec3(0.012, 0.064, 0.145), vec3(0.014, 0.195, 0.340), day);
		vec3 deep_col    = mix(vec3(0.008, 0.028, 0.088), vec3(0.008, 0.062, 0.180), day);
		if (map_id == 1) {
			// Map 1 (赤沙古国): Shimmering Emerald Oasis & Sunlit Golden-Teal Mirage Sea!
			shallow_col = mix(vec3(0.020, 0.110, 0.095), vec3(0.055, 0.420, 0.320), day);
			lagoon_col  = mix(vec3(0.012, 0.068, 0.085), vec3(0.025, 0.235, 0.245), day);
			deep_col    = mix(vec3(0.008, 0.032, 0.058), vec3(0.014, 0.095, 0.145), day);
		} else if (map_id == 2) {
			// Map 2 (霜渊极境): Deep Glacial Fjord Cobalt & Icy Cyan Shallows!
			shallow_col = mix(vec3(0.030, 0.135, 0.210), vec3(0.110, 0.440, 0.580), day);
			lagoon_col  = mix(vec3(0.010, 0.058, 0.145), vec3(0.025, 0.165, 0.355), day);
			deep_col    = mix(vec3(0.004, 0.016, 0.058), vec3(0.008, 0.045, 0.155), day);
		}
		shallow_col = mix(shallow_col, vec3(0.14, 0.24, 0.28), dusk * 0.42);
		deep_col    = mix(deep_col, vec3(0.05, 0.068, 0.155), dusk * 0.48);

		// Organic reef shoal & sandbar color variation in coastal shallows
		float reef = vnoise(p * 0.042) * 0.62 + vnoise(p * 0.135) * 0.38;
		vec3 water_tint = mix(shallow_col, lagoon_col, smoothstep(0.8, 5.2, water_depth));
		water_tint = mix(water_tint, deep_col, smoothstep(4.6, 17.5, water_depth));
		water_tint *= mix(0.82, 1.18, reef * (1.0 - smoothstep(1.2, 15.0, water_depth)));

		// Backlit turquoise wave-crest subsurface scattering + crisp sparkling sun-glint & nighttime moonlight silver path!
		vec3 sdir = normalize(sun_dir);
		float sss = pow(max(0.0, dot(view_w, -sdir + world_n * 0.48)), 2.8) * smoothstep(0.42, 0.84, h0);
		vec3 sss_col = mix(vec3(0.03, 0.22, 0.30), vec3(0.06, 0.48, 0.46), day) * sss * (0.34 + 0.66 * day);
		vec3 half_v = normalize(sdir + view_w);
		float clear_sky = 1.0 - storm * 0.82;
		float sparkle = pow(max(0.0, dot(world_n, half_v)), 240.0) * clear_sky * day;
		float glitter = pow(max(0.0, dot(world_n, half_v)), 44.0) * clear_sky * day * 0.22;
		sss_col += mix(vec3(1.28, 1.08, 0.82), vec3(1.62, 0.78, 0.38), dusk) * (sparkle * 1.25 + glitter);
		float night_m = clamp(1.0 - day, 0.0, 1.0) * clear_sky;
		if (night_m > 0.02) {
			// True moon direction (-sdir) matching sky.gdshader's moon position!
			vec3 moon_half_v = normalize(-sdir + view_w);
			float moon_sparkle = pow(max(0.0, dot(world_n, moon_half_v)), 180.0) * night_m;
			float moon_glitter = pow(max(0.0, dot(world_n, moon_half_v)), 36.0) * night_m * 0.22;
			sss_col += vec3(0.58, 0.82, 1.18) * (moon_sparkle * 1.10 + moon_glitter);
		}

		// Beer-Lambert optical clarity blending refracted seabed + caustics into jewel Pacific waves!
		float transmittance = exp(-optical_depth * 0.28) * (1.0 - smoothstep(2.0, 24.0, water_depth));
		float wave_relief = mix(0.68, 1.32, smoothstep(0.24, 0.78, h0)) * mix(0.84, 1.20, clamp(dot(world_n, normalize(sdir + vec3(0.0, 0.65, 0.0))), 0.0, 1.0));
		float ripple_crest = smoothstep(0.62, 0.88, h0) * (0.28 + 0.72 * detail_fade);
		vec3 water_body = mix(water_tint * wave_relief, seabed, transmittance * 0.56);
		vec3 spec_and_sss = vec3(0.08, 0.28, 0.36) * ripple_crest * day + sss_col * (0.85 + 0.35 * (1.0 - transmittance));

		// Calibrated Schlick Fresnel (preserves jewel turquoise/cobalt color without milky pastel washout!)
		float ndotv = max(dot(world_n, view_w), 0.0);
		float fresnel = 0.03 + 0.86 * pow(1.0 - ndotv, 4.4);
		vec3 refl_d = normalize(reflect(-view_w, world_n));
		refl_d.y = max(0.015, refl_d.y);
		vec2 sky_uv = vec2(fract(atan(refl_d.x, -refl_d.z) / 6.2831853 + 0.5 + TIME * 0.00055), acos(clamp(refl_d.y, -1.0, 1.0)) / 3.14159265);
		vec3 refl_night = mix(vec3(0.025, 0.055, 0.13), vec3(0.006, 0.014, 0.042), pow(refl_d.y, 0.5));
		vec3 sky_refl = refl_night;
		if (day > 0.005) {
			vec3 map_tint = (map_id == 1) ? vec3(0.68, 0.56, 0.44) : ((map_id == 2) ? vec3(0.46, 0.58, 0.72) : vec3(0.44, 0.56, 0.68));
			vec3 refl_day = texture(day_hdri, sky_uv).rgb * map_tint;
			sky_refl = mix(sky_refl, refl_day, day);
		}
		if (dusk > 0.005) {
			vec3 refl_set = texture(sunset_hdri, sky_uv).rgb * vec3(0.88, 0.62, 0.44);
			sky_refl = mix(sky_refl, refl_set, dusk * 0.90);
		}
		sky_refl = mix(sky_refl, vec3(0.11, 0.15, 0.21) * (0.25 + 0.75 * day), storm * 0.80);
		if (aurora > 0.01) {
			float au_wave = sin(refl_d.x * 7.2 + TIME * 0.48 + sin(refl_d.z * 4.5) * 1.4);
			float au_band = smoothstep(0.12, 0.92, au_wave * 0.5 + 0.5) * smoothstep(0.01, 0.34, refl_d.y);
			vec3 au_col = mix(vec3(0.14, 0.96, 0.78), vec3(0.68, 0.28, 1.05), smoothstep(-0.35, 0.45, sin(refl_d.z * 5.0 - TIME * 0.32)));
			sky_refl += au_col * au_band * aurora * (0.38 + 0.78 * (1.0 - day));
		}

		// Close-range scene depth contact foam & true Beer-Lambert clarity for shallow submerged swimmers/hulls/coral!
		float obj_foam = 0.0;
		float scene_dz = 99.0;
		if (cam_dist < 85.0) {
			float raw_d = texture(depth_tex, SCREEN_UV).x;
			vec3 ndc_bg = vec3(SCREEN_UV * 2.0 - 1.0, raw_d);
			vec4 view_bg = INV_PROJECTION_MATRIX * vec4(ndc_bg, 1.0);
			float bg_z = -view_bg.z / max(abs(view_bg.w), 0.0001);
			float surf_z = -VERTEX.z;
			scene_dz = max(0.0, bg_z - surf_z);
			float fade_d = 1.0 - smoothstep(60.0, 85.0, cam_dist);
			// Subtle thin waterline shimmer only (suppress harsh white band over shallow hair/swimmer!)
			obj_foam = (1.0 - smoothstep(0.025, 0.11, scene_dz)) * smoothstep(0.008, 0.032, scene_dz) * fade_d * (1.0 - swimmer_active * 0.82);
		}

		// Multi-ribbon lacy coastal surf foam + crisp refractive swimmer micro-ripples (ZERO blurry milky clouds!)
		float foam_tex = vnoise(p * 0.68 + vec2(TIME * 0.14, -TIME * 0.10)) * 0.56 + vnoise(p * 2.15 - TIME * 0.24) * 0.44;
		float lace = smoothstep(0.28, 0.72, foam_tex);
		float edge_width = clamp(fwidth(water_depth) * 0.65, 0.05, 0.55);
		float shore_swash = 0.28 * sin(TIME * 1.45 + foam_tex * 4.0);
		float shore_foam = 1.0 - smoothstep(0.04, 0.48 + edge_width + foam_tex * 0.46 + shore_swash, water_depth);
		float surf_w1 = sin(water_depth * 3.4 - TIME * 2.15 + foam_tex * 3.4);
		float surf_band1 = smoothstep(0.52, 0.90, surf_w1) * (1.0 - smoothstep(0.25, 3.85, water_depth)) * smoothstep(0.08, 0.35, water_depth);
		float surf_w2 = sin(water_depth * 2.1 - TIME * 1.65 + foam_tex * 2.6 + 1.8);
		float surf_band2 = smoothstep(0.66, 0.95, surf_w2) * (1.0 - smoothstep(1.2, 5.6, water_depth)) * smoothstep(0.55, 1.4, water_depth);
		float swim_foam = 0.0;
		if (swimmer_active > 0.01) {
			vec2 rel_sw = p - swimmer_pos.xz;
			float sw_d = length(rel_sw);
			if (sw_d < 4.5) {
				// Perturb water surface normal with crisp concentric micro-capillary ripples (refractive shimmer, ZERO opaque white smear!)
				vec2 rad_dir = rel_sw / max(sw_d, 0.01);
				float cap_env = smoothstep(0.18, 0.42, sw_d) * (1.0 - smoothstep(1.1, 3.8, sw_d)) * swimmer_active;
				float cap_slope = cos(sw_d * 14.0 - TIME * 6.5) * cap_env * 0.26;
				world_n = normalize(world_n + vec3(rad_dir.x * cap_slope, 0.0, rad_dir.y * cap_slope));
				// Delicate high-frequency broken sea-spray flecks near stroking hands only (max 0.28 subtle alpha!)
				float spray_n = vnoise(p * 7.5 + vec2(TIME * 0.9, -TIME * 0.7)) * vnoise(p * 13.0 - TIME * 1.1);
				float fine_spray = smoothstep(0.32, 0.62, spray_n) * smoothstep(0.15, 0.35, sw_d) * (1.0 - smoothstep(0.65, 1.85, sw_d));
				swim_foam = fine_spray * 0.34 * swimmer_active;
			}
		}
		float foam = clamp(shore_foam * 0.94 + surf_band1 * 0.78 * lace + surf_band2 * 0.50 * lace + obj_foam * (0.55 + 0.45 * lace) + swim_foam, 0.0, 1.0);

		vec3 foam_col = mix(vec3(0.42, 0.58, 0.76), vec3(0.96, 0.98, 1.0), day);
		foam_col = mix(foam_col, vec3(1.06, 0.84, 0.68), dusk * 0.52);

		NORMAL = normalize((VIEW_MATRIX * vec4(world_n, 0.0)).xyz);
		METALLIC = 0.0;
		ROUGHNESS = mix(0.26, 0.82, foam);
		SPECULAR = mix(0.18, 0.14, foam);

		// Keep diffuse water body physically lit in ALBEDO (no flat pastel glow!) & reserve EMISSION for Fresnel sky reflection + sun/moon glints!
		ALBEDO = mix(water_body, foam_col, foam);
		vec3 refl_em = sky_refl * fresnel * (0.52 + aurora * 0.25) + spec_and_sss * 0.72 + water_body * 0.18;
		EMISSION = mix(refl_em, vec3(0.0), foam * 0.90);
		// True optical clarity over shallow submerged swimmers/boats/reefs (scene_dz < 1.8m stays crystal-clear turquoise, NOT milky ghost!)
		float submerged_clarity = exp(-scene_dz * 0.72) * (1.0 - smoothstep(55.0, 85.0, cam_dist));
		float base_alpha = mix(0.42, 0.95, 1.0 - transmittance * 0.68);
		float clear_alpha = mix(base_alpha, mix(0.14, 0.44, smoothstep(0.06, 1.45, scene_dz)), submerged_clarity);
		ALPHA = clamp(clear_alpha + fresnel * mix(0.36, 0.12, submerged_clarity) + foam * 0.88, 0.14, 0.98);
	}
}
